"""Build a public, read-only dashboard from completed main-branch Robot runs."""

import argparse
import io
import json
import math
import os
import re
import shutil
import subprocess
import xml.etree.ElementTree as ET
import zipfile
from collections import Counter
from datetime import UTC, datetime, timedelta
from functools import lru_cache
from itertools import islice
from pathlib import Path
from urllib.request import Request, urlopen
from zoneinfo import ZoneInfo

assets = Path(__file__).resolve().parent
root = assets.parents[2]
eastern = ZoneInfo("America/New_York")
workflows = {f".github/workflows/{name}.yml": name for name in ("smoke", "regression", "build_image")}
triggers = {"schedule": "Scheduled", "workflow_dispatch": "Manual", "push": "Push"}
max_bytes = 32 * 1024 * 1024


def github(endpoint, *, archive=False):
    repo = os.environ["GITHUB_REPOSITORY"]
    request = Request(f"https://api.github.com/repos/{repo}/actions/{endpoint}")
    # Artifact downloads redirect to a signed storage URL. Never forward the token.
    request.add_unredirected_header("Authorization", f"Bearer {os.environ['GH_TOKEN']}")
    with urlopen(request, timeout=30) as response:
        data = response.read(max_bytes + 1)
    if len(data) > max_bytes:
        raise ValueError("Response exceeds size limit")
    return data if archive else json.loads(data)


def recent_runs():
    cutoff = datetime.now(UTC) - timedelta(days=14)
    for page in range(1, 5):
        runs = github(f"runs?branch=main&per_page=100&page={page}")["workflow_runs"]
        for run in runs:
            if datetime.fromisoformat(run["created_at"]) < cutoff:
                return
            if (run["path"] in workflows and run["head_branch"] == "main"
                    and run["event"] in triggers
                    and run["status"] == "completed"
                    and run["conclusion"] in {"success", "failure"}
                    and (run.get("head_repository") or {}).get("full_name") == os.environ["GITHUB_REPOSITORY"]):
                yield run
        if len(runs) < 100:
            return


def robot_xml(artifact):
    data = github(f"artifacts/{artifact['id']}/zip", archive=True)
    with zipfile.ZipFile(io.BytesIO(data)) as bundle:
        # Never extract an uploaded archive or load arbitrary files inside it.
        if bundle.getinfo("output.xml").file_size > max_bytes:
            raise ValueError("Robot result exceeds size limit")
        xml = bundle.read("output.xml").decode("utf-8")
    if "<!DOCTYPE" in xml:
        raise ValueError("Unexpected XML document type")
    return ET.fromstring(xml)


@lru_cache(maxsize=128)
def public_source(sha, path):
    """Only publish names and descriptions present in the committed test file."""
    if not re.fullmatch(r"[0-9a-f]{40}", sha):
        return ""
    if not re.fullmatch(r"tests/(?:[\w.-]+/)*[\w.-]+\.robot", path) or ".." in path.split("/"):
        return ""
    result = subprocess.run(
        ["git", "show", f"{sha}:{path}"], cwd=root, capture_output=True, text=True
    )
    return result.stdout if result.returncode == 0 else ""


def classify(message):
    """Recognize common signals without exposing stack traces or payloads."""
    text = message.lower()
    if "browsertype.launch" in text and "timeout" in text:
        return ("Timeout", "The browser did not launch within the configured time limit.",
                "Verify the configured browser starts headlessly, then retry with one worker to isolate startup delays.")
    if "timeout" in text or "timed out" in text:
        return ("Timeout", "The test or action exceeded its time limit.",
                "Compare the step durations with the test deadline. Check slow setup and waits before increasing it.")
    if "playwright process exited" in text:
        return ("Browser", "Playwright exited before the browser connection was ready.",
                "Check the Playwright process log for missing runtime libraries in the runner or container.")
    if any(word in text for word in ("browser", "playwright", "webdriver", "locator")):
        return ("Browser", "A browser operation failed.",
                "Check the failing action and page state in the Robot log. Verify the locator still matches the intended element.")
    if any(word in text for word in ("connection", "permission", "module", "import", "not found")):
        return ("Environment", "A connection, permission or dependency error prevented execution.",
                "Review the first setup error. Verify the selected environment, installed dependencies and service access.")
    if any(word in text for word in ("assert", "expected", "!=", "should", "does not contain")):
        return ("Assertion", "The observed result did not match the expected value.",
                "Compare the expected and observed values in the Robot log, then check the fixture data for this run.")
    return ("Other", "The scenario failed without a recognized error pattern.",
            "Open the first failed step in the Robot log and compare it with the last passing run.")


def outcome(node):
    status = node.find("status")
    if status is None:
        raise ValueError("Missing Robot status")
    elapsed = float(status.get("elapsed", 0))
    if not math.isfinite(elapsed) or elapsed < 0:
        raise ValueError("Invalid duration")
    state = status.get("status")
    if state not in {"PASS", "FAIL", "SKIP", "NOT RUN"}:
        raise ValueError("Unexpected status")
    return {"status": state, "duration": elapsed}


def scenario(test, source, blob_url, index):
    def published(value, fallback=""):
        return value[:300] if value and value in source else fallback

    steps = []
    for keyword in test.findall("kw"):
        step = outcome(keyword)
        if keyword.get("type") in {"SETUP", "TEARDOWN"} and step["status"] == "PASS":
            continue
        title = published(keyword.get("name"), f"Step {len(steps) + 1}")
        steps.append({"name": title, **step})
    result = outcome(test)
    message = test.findtext("status", "")
    failed = result["status"] == "FAIL"
    category, error, guidance = classify(message) if failed else ("", "", "")
    retry = "has been re-executed and results merged" in message and 'Old status:</span> <span class="fail">' in message
    line = int(test.get("line", 0))
    if not source or line < 1:
        line = None
    return {
        **result,
        "name": published(test.get("name"), f"Scenario {index}"),
        "doc": published(test.findtext("doc")),
        "category": category,
        "error": error,
        "guidance": guidance,
        "failed_at": next((step["name"] for step in steps if step["status"] == "FAIL"), ""),
        "line": line,
        "source_url": f"{blob_url}#L{line}" if line else blob_url,
        "steps": steps,
        "retried": result["status"] == "PASS" and retry,
    }


def parse_results(xml, repo_url, sha):
    tests, starts, ends = [], [], []
    occurrences = Counter()
    for suite in xml.iter("suite"):
        if not suite.findall("test"):
            continue
        source_path = "/" + suite.get("source", "").replace("\\", "/")
        path = "tests/" + source_path.rsplit("/tests/", 1)[-1]
        source = public_source(sha, path)
        blob_url = f"{repo_url}/blob/{sha}/{path}" if source else None
        for test in suite.findall("test"):
            entry = scenario(test, source, blob_url, len(tests) + 1)
            entry["source_path"] = path if source else None
            # Line numbers change between commits. Separate duplicates by occurrence.
            identity = f"{path if source else ''}::{entry['name']}"
            occurrences[identity] += 1
            entry["key"] = f"{identity}::{occurrences[identity]}"
            start = datetime.fromisoformat(test.find("status").get("start"))
            starts.append(start)
            ends.append(start + timedelta(seconds=entry["duration"]))
            tests.append(entry)
    if not tests:
        raise ValueError("No test cases found")
    return tests, (max(ends) - min(starts)).total_seconds()


def report(run):
    run_id = str(run["id"])
    repo_url = f"https://github.com/{os.environ['GITHUB_REPOSITORY']}"
    url = f"{repo_url}/actions/runs/{run_id}"
    artifacts = github(f"runs/{run_id}/artifacts?per_page=100")["artifacts"]
    files = {item["name"]: item for item in artifacts if not item["expired"]}
    name = next((n for n in files if re.fullmatch(r"(smoke|regression)_(dev|testing|staging)_reports", n)), None)
    if name:
        tag, environment, _ = name.split("_")
    elif "container_reports" in files:
        # Earlier image builds used a fixed artifact name.
        name = "container_reports"
        _, environment, tag = run["display_title"].split(" · ")
        if environment not in ("dev", "testing", "staging") or tag not in ("smoke", "regression"):
            return None
    else:
        return None
    tests, duration = parse_results(robot_xml(files[name]), repo_url, run["head_sha"])
    started = run["run_started_at"] or run["created_at"]
    return {
        "id": run_id, "number": run["run_number"], "started_at": started, "trigger": triggers[run["event"]],
        "date": datetime.fromisoformat(started).astimezone(eastern).date().isoformat(),
        "suite": workflows[run["path"]], "tag": tag, "environment": environment,
        "branch": "main", "sha": run["head_sha"], "duration": duration, "url": url,
        "allure_url": f"{url}/artifacts/{files['allure.html']['id']}" if "allure.html" in files else None,
        "download_url": f"{url}/artifacts/{files[name]['id']}", "tests": tests,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    output = parser.parse_args().output
    runs = []
    for run in islice(recent_runs(), 64):
        try:
            entry = report(run)
            if entry:
                runs.append(entry)
        except (OSError, ValueError, KeyError, TypeError, OverflowError, ET.ParseError, zipfile.BadZipFile) as exc:
            print(f"::warning::Skipping run {run['id']} ({type(exc).__name__})")
    if not runs:
        raise SystemExit("No readable Robot reports available. Preserving the previous site.")
    runs.sort(key=lambda run: run["started_at"], reverse=True)
    output.mkdir(parents=True, exist_ok=True)
    for name in ("index.html", "dashboard.css", "dashboard.js"):
        shutil.copyfile(assets / name, output / name)
    (output / "runs.json").write_text(json.dumps({"runs": runs}, ensure_ascii=False), encoding="utf-8")
    print(f"Published data for {len(runs)} runs, latest #{runs[0]['id']}")


if __name__ == "__main__":
    main()
