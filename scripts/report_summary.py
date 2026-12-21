"""Render a merged Robot output.xml for GitHub Actions or a local terminal."""

import argparse
import html
import json
import os
from pathlib import Path
from urllib.parse import quote, urlsplit

from robot.api import ExecutionResult


def cell(value, limit=200):
    """Keep user input and test messages inside one Markdown table cell."""
    text = " ".join(value.split())
    if len(text) > limit:
        text = text[:limit] + "…"
    return html.escape(text).translate({ord(c): f"&#{ord(c)};" for c in "\\|`*_[]~"})


def link_url(value):
    url = urlsplit(value)
    if url.scheme != "https" or not url.hostname:
        raise argparse.ArgumentTypeError("Expected an HTTPS report URL")
    return quote(value, safe=":/?&=%#")


def duration(seconds):
    if seconds < 1:
        return f"{seconds * 1000:.1f} ms"
    if seconds < 60:
        return f"{seconds:.2f} s"
    minutes, seconds = divmod(round(seconds), 60)
    return f"{minutes} min {seconds:02d} s"


def summary(args):
    suite = ExecutionResult(args.output, include_keywords=False).suite
    counts = suite.statistics
    executed = counts.passed + counts.failed
    rate = f"{counts.passed / executed:.1%}" if executed else "—"
    tests = sorted(suite.all_tests, key=lambda test: (not test.failed, test.passed))
    # Merged suite times can sum work performed in parallel.
    elapsed = suite.elapsed_time.total_seconds()
    if tests and all(test.start_time and test.end_time for test in tests):
        first = min(test.start_time for test in tests)
        last = max(test.end_time for test in tests)
        elapsed = (last - first).total_seconds()
    event = os.getenv("GITHUB_EVENT_NAME", "Local")
    trigger = {"push": "Push", "schedule": "Scheduled", "workflow_dispatch": "Manual"}.get(event, event)
    branch = os.getenv("GITHUB_REF_NAME")
    run = f"{cell(trigger)} run" + (f" · {cell(branch)}" if branch else "")
    shard_label = "shard" if args.shards == 1 else "shards"
    lines = [
        f"## Robot Framework · {cell(args.tag)} · {cell(args.environment)}",
        f"{run} · {cell(args.test_path)} · {args.shards} {shard_label}",
        "",
        "| Total | ✅ Passed | ❌ Failed | ⏭️ Skipped | Pass rate (excl. skips) | Test duration |",
        "| ---: | ---: | ---: | ---: | ---: | ---: |",
        f"| {counts.total} | {counts.passed} | {counts.failed} | {counts.skipped} "
        f"| **{rate}** | {duration(elapsed)} |",
        "",
    ]
    links = [
        (args.dashboard_url, "📊 Open dashboard"),
        (args.allure_url, "📈 Open Allure"),
        (args.artifact_url, "⬇ Download reports"),
    ]
    buttons = [
        f'<th><a href="{html.escape(url)}">{label}</a></th>'
        for url, label in links if url
    ]
    if buttons:
        lines.extend(["<table><tr>" + "".join(buttons) + "</tr></table>", ""])
    manifest = Path(args.output).with_name("videos.json")
    if manifest.is_file():
        videos = json.loads(manifest.read_text(encoding="utf-8"))
        if videos:
            lines.extend([f"🎬 **{len(videos)} recordings** · Select Play on a dashboard row or open the Browser recording attachment in Allure.", ""])
    if any("Intentional demo failure" in t.message for t in tests if t.failed):
        lines.extend(["> A heading assertion failed intentionally for this demo. Clear the demo checkbox to run the normal checks.", ""])

    lines.extend([
        "### Scenarios",
        "",
        "| Status | Scenario | Duration | Details |",
        "| --- | --- | ---: | --- |",
    ])
    single_suite = len({test.parent.full_name for test in tests}) == 1
    for test in tests[:100]:
        message = test.message.removeprefix("*HTML* Test added from merged output.")
        detail = test.doc if test.passed else html.unescape(message.removeprefix("<hr>"))
        name = test.name if single_suite else test.full_name
        lines.append(
            f"| {cell(test.status)} | {cell(name)} | "
            f"{duration(test.elapsed_time.total_seconds())} | {cell(detail or test.doc or '—', 400)} |"
        )
    if len(tests) > 100:
        lines.extend(["", f"Showing 100 of {len(tests)} scenarios, failures first."])
    return "\n".join(lines) + "\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output")
    parser.add_argument("--dashboard-url", type=link_url)
    parser.add_argument("--artifact-url", type=link_url)
    parser.add_argument("--allure-url", type=link_url)
    parser.add_argument("--environment", default="testing")
    parser.add_argument("--tag", default="smoke")
    parser.add_argument("--test-path", default="tests/")
    parser.add_argument("--shards", type=int, default=2)
    markdown = summary(parser.parse_args())
    if destination := os.getenv("GITHUB_STEP_SUMMARY"):
        with open(destination, "a", encoding="utf-8") as stream:
            stream.write(markdown)
    else:
        print(markdown, end="")


if __name__ == "__main__":
    main()
