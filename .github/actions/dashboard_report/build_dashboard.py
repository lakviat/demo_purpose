"""Build a public, read-only dashboard from completed main-branch Robot runs."""

import argparse
import html
import io
import json
import math
import os
import re
import shutil
import subprocess
import xml.etree.ElementTree as ET
import zipfile
import zlib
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
mib = 1024 * 1024
max_archive = 128 * mib
public_suites = {
    "tests/absence_now.robot", "tests/demo_purposes.robot",
    "tests/guidance_now.robot", "tests/nmirovich_demo.robot",
}
video_name = re.compile(r"[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}-attachment\.webm")
bad_member = (KeyError, ValueError, RuntimeError, zipfile.BadZipFile, zlib.error, EOFError)
# Only these exact, simulated failures may display a fictional Jira key on Pages.
demo_bugs = {
    "NM-003": ("And the portfolio heading matches the demonstration expectation",
               "PLT-1001", 'Intentional demo failure. Expected "My Portfolio", saw "Portfolio".'),
    "NM-020": ("And the archive heading matches the demonstration expectation",
               "PLT-1002", 'Intentional demo failure. Expected "Writing Archive", saw "Archives".'),
}


def github(endpoint, *, archive=False):
    repo = os.environ["GITHUB_REPOSITORY"]
    limit = max_archive if archive else 32 * mib
    request = Request(f"https://api.github.com/repos/{repo}/actions/{endpoint}")
    # Artifact downloads redirect to a signed storage URL. Never forward the token.
    request.add_unredirected_header("Authorization", f"Bearer {os.environ['GH_TOKEN']}")
    with urlopen(request, timeout=30) as response:
        data = response.read(limit + 1)
    if len(data) > limit:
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


def read_member(bundle, name, limit):
    """Read one exact, unambiguous ZIP member without extracting any paths."""
    info = bundle.getinfo(name)
    if info.orig_filename != name or info.file_size > limit or bundle.namelist().count(name) != 1:
        raise ValueError("Oversized or ambiguous ZIP member")
    with bundle.open(info) as stream:
        data = stream.read(limit + 1)
    if len(data) != info.file_size:
        raise ValueError("Incorrect ZIP member size")
    return data


def robot_xml(bundle):
    xml = read_member(bundle, "output.xml", 32 * mib).decode("utf-8")
    if "<!DOCTYPE" in xml:
        raise ValueError("Unexpected XML document type")
    return ET.fromstring(xml)


def log_evidence(bundle, run_id, manifest, tests):
    """Check Allure against Robot and the manifest without printing artifact content."""
    files = set(bundle.namelist())
    names = {test["name"] for test in tests}
    statuses, matched = Counter(), set()
    attached = invalid = 0
    for path in islice((p for p in files if re.fullmatch(r"allure_results/[^/]+-result\.json", p)), 1000):
        try:
            result = json.loads(read_member(bundle, path, 2 * mib))
            name = result["name"]
            statuses[result["status"]] += 1
            for item in result.get("attachments", []):
                if item.get("type") != "video/webm":
                    continue
                attached += 1
                source = item["source"]
                if (name in names and manifest.get(name) == source and video_name.fullmatch(source)
                        and f"allure_results/{source}" in files):
                    matched.add(name)
        except bad_member + (TypeError, AttributeError):
            invalid += 1
    try:
        # Single-file Allure embeds binary assets as base64. Count EBML header prefixes.
        signatures = read_member(bundle, "allure.html", max_archive).count(b"GkXfo")
    except bad_member:
        signatures = "unavailable"
    published = sum(bool(test.get("video_url")) for test in tests)
    print(f"Run {run_id} Allure passed={statuses['passed']} failed={statuses['failed']} "
          f"broken={statuses['broken']} invalid={invalid} videos={attached} "
          f"matched_files={len(matched)}/{len(manifest)} published={published} html_ebml={signatures}")


class Recordings:
    """Give the newest runs priority. Older results still work without video."""

    def __init__(self, output):
        self.output = output
        self.remaining = 384 * mib

    def publish(self, bundle, run_id, sha, tests):
        if "videos.json" not in bundle.namelist():
            return
        try:
            manifest = json.loads(read_member(bundle, "videos.json", 128 * 1024))
        except bad_member:
            print(f"::warning::Invalid recording manifest for run {run_id}")
            return
        if not isinstance(manifest, dict):
            return
        names = Counter(test["name"] for test in tests)
        for index, test in enumerate(tests, 1):
            if not self.remaining:
                break
            name, path = test["name"], test["source_path"]
            filename = manifest.get(name)
            if (path not in public_suites or names[name] != 1
                    or not isinstance(filename, str) or not video_name.fullmatch(filename)
                    or name not in public_source(sha, path).splitlines()):
                continue
            try:
                data = read_member(bundle, f"allure_results/{filename}", min(16 * mib, self.remaining))
            except bad_member:
                print(f"::warning::Skipping recording {index} in run {run_id}")
                continue
            # EBML header and WebM document type, excluding other Matroska files.
            if not data.startswith(b"\x1a\x45\xdf\xa3") or b"\x42\x82\x84webm" not in data[:128]:
                continue
            relative = f"videos/{int(run_id)}/{index}.webm"
            target = self.output / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(data)
            self.remaining -= len(data)
            test["video_url"] = relative
        log_evidence(bundle, run_id, manifest, tests)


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


def demo_issue(path, name, failed_steps, message):
    bug = demo_bugs.get(name.partition(" ")[0])
    if path != "tests/nmirovich_demo.robot" or not bug:
        return None
    step, issue, expected_message = bug
    plain = html.unescape(message.removeprefix("*HTML* Test added from merged output.<hr>")).strip()
    if failed_steps == [step] and plain == expected_message:
        return issue, expected_message
    return None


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


def scenario(test, source, path, blob_url, index):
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
    failed_steps = [step["name"] for step in steps if step["status"] == "FAIL"]
    name = published(test.get("name"), f"Scenario {index}")
    bug = demo_issue(path, name, failed_steps, message) if failed else None
    if bug:
        result["demo_issue"], error = bug
        category = "Bug"
        guidance = ("The real heading check passed. This demo deliberately expects a different heading. "
                    "Clear the demo checkbox on a manual run to check only the real heading.")
    else:
        category, error, guidance = classify(message) if failed else ("", "", "")
    retry = "has been re-executed and results merged" in message and 'Old status:</span> <span class="fail">' in message
    line = int(test.get("line", 0))
    if not source or line < 1:
        line = None
    return {
        **result,
        "name": name,
        "doc": published(test.findtext("doc")),
        "category": category,
        "error": error,
        "guidance": guidance,
        "failed_at": failed_steps[0] if failed_steps else "",
        "line": line,
        "source_url": f"{blob_url}#L{line}" if line else blob_url,
        "video_url": None,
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
            entry = scenario(test, source, path if source else None, blob_url, len(tests) + 1)
            entry["source_path"] = path if source else None
            # Match runs from before numbering and those with the original slash IDs.
            title = re.sub(r"^(?:AN|DM|GN|NM)[-/][0-9]{3} +", "", entry["name"])
            identity = f"{path if source else ''}::{title}"
            occurrences[identity] += 1
            entry["key"] = f"{identity}::{occurrences[identity]}"
            start = datetime.fromisoformat(test.find("status").get("start"))
            starts.append(start)
            ends.append(start + timedelta(seconds=entry["duration"]))
            tests.append(entry)
    if not tests:
        raise ValueError("No test cases found")
    return tests, (max(ends) - min(starts)).total_seconds()


def report(run, recordings):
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
    artifact = files[name]
    if artifact.get("size_in_bytes", 0) > max_archive:
        raise ValueError("Oversized report ZIP")
    data = github(f"artifacts/{artifact['id']}/zip", archive=True)
    with zipfile.ZipFile(io.BytesIO(data)) as bundle:
        tests, duration = parse_results(robot_xml(bundle), repo_url, run["head_sha"])
        recordings.publish(bundle, run_id, run["head_sha"], tests)
    started = run["run_started_at"] or run["created_at"]
    return {
        "id": run_id, "number": run["run_number"], "started_at": started, "trigger": triggers[run["event"]],
        "completed_at": run.get("updated_at") or started,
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
    recordings = Recordings(output)
    runs = []
    for run in islice(recent_runs(), 64):
        try:
            entry = report(run, recordings)
            if entry:
                runs.append(entry)
        except bad_member + (OSError, TypeError, OverflowError, ET.ParseError) as exc:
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
