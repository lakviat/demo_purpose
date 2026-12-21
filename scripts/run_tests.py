"""Run the suite in PyCharm, a terminal or either GitHub Actions shard."""

import argparse
import os
import shutil
import subprocess
import sys
from pathlib import Path

from robot import rebot
from robot.api import ExecutionResult

root = Path(__file__).resolve().parents[1]
results = root / "results"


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
    if code:
        suite = ExecutionResult(str(output), include_keywords=False).suite
        for test in suite.all_tests:
            if test.failed:
                print(f"\n{test.full_name}\n{test.message}", file=sys.stderr)
    return code


def merge():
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
        *(str(path) for path in inputs), merge=True, outputdir=str(directory),
        output="output.xml", report="report.html", log="log.html", xunit="xunit.xml",
    )
    suite = ExecutionResult(str(directory / "output.xml"), include_keywords=False).suite
    if not expected or suite.statistics.total != expected:
        sys.exit("Empty or overlapping shards. Check the test selection.")
    for shard in shards:
        shutil.copytree(shard / "allure_results", directory / "allure_results", dirs_exist_ok=True)
    if len(list((directory / "allure_results").glob("*-result.json"))) != expected:
        sys.exit("Allure and Robot have different test counts.")
    return code


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--environment", choices=["dev", "testing", "staging"], default="testing")
    parser.add_argument("--tag", default="smoke", help="Robot tag or tag expression")
    parser.add_argument("--test-path", default="tests", help="Directory or .robot file under tests/")
    parser.add_argument("--processes", type=int, choices=range(1, 5), default=2)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--shard", choices=["1/2", "2/2"])
    mode.add_argument("--merge", action="store_true", help="Merge both completed shards")
    args = parser.parse_args()
    os.chdir(root)
    if args.merge:
        return merge()
    path = Path(args.test_path).resolve()
    if not path.is_relative_to(root / "tests") or not (path.is_dir() or (path.is_file() and path.suffix == ".robot")):
        parser.error("--test-path must be an existing directory or .robot file under tests/")
    args.test_path = str(path.relative_to(root))
    return run(args)


if __name__ == "__main__":
    sys.exit(main())
