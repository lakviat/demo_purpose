"""Install Playwright's recorder or attach completed WebM files to Allure results."""

import argparse
import json
import os
import re
import shutil
import subprocess
import xml.etree.ElementTree as ET
from pathlib import Path
from uuid import uuid4


def install():
    # Use the exact Playwright revision and browser cache used by Robot Browser.
    import BrowserBatteries
    from Browser.entry.constant import ensure_playwright_browsers_path

    ensure_playwright_browsers_path()
    binaries = Path(BrowserBatteries.__file__).parent / "bin"
    node = binaries / ("node.exe" if os.name == "nt" else "node")
    cli = binaries / "wrapper/node_modules/playwright/cli.js"
    subprocess.run([node, cli, "install", "--no-remove", "ffmpeg"], check=True)


def check_video(path):
    with path.open("rb") as stream:
        header = stream.read(32768)
    if (not header.startswith(b"\x1a\x45\xdf\xa3") or b"\x42\x82\x84webm" not in header[:128]
            or b"\x1f\x43\xb6\x75" not in header):
        raise ValueError(f"Missing WebM header or video cluster in {path}")


def attach(directory):
    allure = directory / "allure_results"
    recordings = directory / "recordings"
    files = set(recordings.glob("*.webm"))
    labels = {label.with_suffix("") for label in recordings.glob("*.webm.txt")}
    if files != labels:
        raise ValueError(f"Unpaired recording or test name in {recordings}: {files ^ labels}")

    videos = {}
    for source in sorted(files):
        name = source.with_suffix(".webm.txt").read_text(encoding="utf-8").rstrip("\r\n")
        if not name or name in videos:
            raise ValueError(f"Empty or duplicate recording name: {name!r}")
        check_video(source)
        videos[name] = source

    matches = {}
    for path in allure.glob("*-result.json"):
        result = json.loads(path.read_text(encoding="utf-8"))
        name = result["name"]
        if name in videos:
            if name in matches:
                raise ValueError(f"Multiple Allure results for recording {name!r}")
            matches[name] = (path, result)
    if videos.keys() != matches.keys():
        raise ValueError(f"No Allure result for {videos.keys() - matches.keys()}")

    manifest = {}
    ffmpeg = shutil.which("ffmpeg")
    for name, source in videos.items():
        path, result = matches[name]
        target = allure / f"{uuid4()}-attachment.webm"
        if ffmpeg:
            # Rebuild the seek index and duration of Playwright's streaming output.
            subprocess.run([ffmpeg, "-nostdin", "-loglevel", "error", "-xerror", "-i", source,
                            "-map", "0:v:0", "-c", "copy", target], check=True)
        else:
            shutil.copyfile(source, target)
        check_video(target)
        result.setdefault("attachments", []).append({
            "name": "Browser recording", "source": target.name, "type": "video/webm",
        })
        path.write_text(json.dumps(result, ensure_ascii=False), encoding="utf-8")
        manifest[name] = target.name

    (directory / "videos.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    if manifest:
        # Shard-local browser paths no longer exist once both shards are merged.
        xml = directory / "output.xml"
        tree = ET.parse(xml)
        for test in tree.iter("test"):
            filename = manifest.get(test.get("name"))
            if not filename:
                continue
            for message in test.iterfind('.//msg[@html="true"]'):
                if message.text and '<video ' in message.text:
                    message.text = re.sub(
                        r'<source src="[^"]+\.webm" type="video/[^"]*">',
                        f'<source src="allure_results/{filename}" type="video/webm">', message.text,
                    )
        tree.write(xml, encoding="utf-8", xml_declaration=True)
    print(f"Attached {len(manifest)} browser recording(s) in {directory}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("install")
    commands.add_parser("attach").add_argument("directory", type=Path)
    args = parser.parse_args()
    if args.command == "install":
        install()
    else:
        attach(args.directory)
