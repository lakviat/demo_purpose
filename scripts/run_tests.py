"""Run the suite in PyCharm, a terminal or either GitHub Actions shard."""

import argparse
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

from robot import rebot
from robot.api import ExecutionResult

root = Path(__file__).resolve().parents[1]
results = root / "results"
recorder = root / ".github/actions/dashboard_report/recordings.py"


def fresh_directory(name):
    directory = results / name
    if directory.exists():
        shutil.rmtree(directory)
    directory.mkdir(parents=True)
    return directory


def run(args):
    shard = args.shard
    directory = fresh_directory(f"shard_{shard[0]}" if shard else "local")
    command = [
        sys.executable, "-m", "pabot.pabot", "--testlevelsplit",
        "--processes", str(args.processes), "--no-pabotlib",
    ]
    if shard:
        command.extend(["--shard", shard])
    if args.demo_failures:
        command.extend(["--variable", "demo_failures:True"])
    if args.video:
        subprocess.run([sys.executable, recorder, "install"], check=True)
        command.extend(["--variable", f"recording_dir:{directory / 'recordings'}"])
    command.extend([
        "--outputdir", str(directory),
        "--listener", f"allure_robotframework:{directory / 'allure_results'}",
        "--variable", f"environment:{args.environment}",
        "--include", args.tag,
        "--xunit", "xunit.xml",
        args.test_path,
    ])
    code = subprocess.run(command).returncode
    output = directory / "output.xml"
    if not output.is_file():
        sys.exit("Pabot did not produce output.xml. Check the test path and tag.")
    if args.video:
        subprocess.run([sys.executable, recorder, "attach", directory], check=True)
        if not shard:
            report_code = rebot(str(output), outputdir=str(directory), log="log.html",
                                report="report.html", statusrc=False)
            if report_code:
                return report_code
    if code or args.report_only:
        result = ExecutionResult(str(output), include_keywords=False)
        for test in result.suite.all_tests:
            if test.failed:
                print(f"\n{test.full_name}\n{test.message}", file=sys.stderr)
        if args.report_only:
            if any(message.level == "ERROR" for message in result.errors):
                sys.exit(str(result.errors))
            total = result.suite.statistics.total
            if not total or len(list((directory / "allure_results").glob("*-result.json"))) != total:
                sys.exit("Empty run or incomplete Allure results.")
            # Only the failure count reported by Robot is non-blocking in CI.
            # Preserve Pabot errors such as missing worker output (252).
            if code == result.return_code:
                return 0
    return code


def merge(report_only=False):
    """Combine disjoint shards. Fail if a shard or its Allure results are missing."""
    directory = fresh_directory("combined")
    shards = [results / "shard_1", results / "shard_2"]
    inputs = [shard / "output.xml" for shard in shards]
    expected = 0
    for path in inputs:
        if not path.is_file():
            sys.exit(f"Missing shard output: {path}")
        expected += ExecutionResult(str(path), include_keywords=False).suite.statistics.total
    code = rebot(
        *(str(path) for path in inputs), merge=True, outputdir=str(directory), statusrc=not report_only,
        output="output.xml", report="report.html", log="log.html", xunit="xunit.xml",
    )
    if not (directory / "output.xml").is_file():
        sys.exit(f"Robot did not write the combined report (Rebot exit code {code}).")
    suite = ExecutionResult(str(directory / "output.xml"), include_keywords=False).suite
    if not expected or suite.statistics.total != expected:
        sys.exit("Empty or overlapping shards. Check the test selection.")
    videos = {}
    for shard in shards:
        shutil.copytree(shard / "allure_results", directory / "allure_results", dirs_exist_ok=True)
        manifest = shard / "videos.json"
        if manifest.is_file():
            clips = json.loads(manifest.read_text(encoding="utf-8"))
            if videos.keys() & clips.keys():
                sys.exit("Duplicate recorded scenario names across shards.")
            videos.update(clips)
    if videos:
        (directory / "videos.json").write_text(json.dumps(videos, indent=2), encoding="utf-8")
        print(f"Merged {len(videos)} browser recordings")
    if len(list((directory / "allure_results").glob("*-result.json"))) != expected:
        sys.exit("Allure and Robot have different test counts.")
    return code


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--environment", choices=["dev", "testing", "staging"], default="testing")
    parser.add_argument("--tag", default="smoke", help="Robot tag or tag expression")
    parser.add_argument("--test-path", default="tests", help="Directory or .robot file under tests/")
    parser.add_argument("--processes", type=int, choices=range(1, 5), default=2)
    parser.add_argument("--demo-failures", action="store_true", help="Show a deliberate UI assertion failure per tag")
    parser.add_argument("--video", action="store_true", help="Record Playwright cases for Allure and the dashboard")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--shard", choices=["1/2", "2/2"])
    mode.add_argument("--merge", action="store_true", help="Merge both completed shards")
    parser.add_argument("--report-only", action="store_true", help="Report failed tests without failing the CI job")
    args = parser.parse_args()
    os.chdir(root)
    if args.merge:
        return merge(args.report_only)
    path = Path(args.test_path).resolve()
    if not path.is_relative_to(root / "tests") or not (path.is_dir() or (path.is_file() and path.suffix == ".robot")):
        parser.error("--test-path must be an existing directory or .robot file under tests/")
    args.test_path = str(path.relative_to(root))
    return run(args)


if __name__ == "__main__":
    sys.exit(main())
