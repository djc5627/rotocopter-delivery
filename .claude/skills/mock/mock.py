"""Puts a mock's pictures inside its page, so it's one file that opens anywhere.

    uv run mock.py <page.html> <pictures folder> <out.html>

Each picture is named in the page by its file name without the ending. PNGs
become JPEGs when ffmpeg is there, to keep the page small.
"""
import base64
import json
import pathlib
import subprocess
import sys

TYPES = {".jpg": "jpeg", ".jpeg": "jpeg", ".png": "png", ".webp": "webp", ".gif": "gif"}
MARK = "/*PICTURES*/{}"


def load(path):
    if path.suffix.lower() == ".png":
        try:
            done = subprocess.run(
                ["ffmpeg", "-v", "error", "-i", str(path), "-q:v", "3", "-f", "mjpeg", "-"],
                capture_output=True)
            if done.returncode == 0 and done.stdout:
                return "jpeg", done.stdout
        except FileNotFoundError:
            pass
    return TYPES[path.suffix.lower()], path.read_bytes()


def main():
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    page, folder, out = map(pathlib.Path, sys.argv[1:])
    text = page.read_text(encoding="utf-8")
    if MARK not in text:
        sys.exit(f"{page} has no {MARK} for the pictures. Build from the page, not from a built one.")
    pictures = {}
    for path in sorted(folder.iterdir()):
        if path.suffix.lower() in TYPES:
            kind, data = load(path)
            pictures[path.stem] = f"data:image/{kind};base64," + base64.b64encode(data).decode()
    out.write_text(text.replace(MARK, json.dumps(pictures), 1), encoding="utf-8")
    print(f"{out}: {len(pictures)} pictures, {out.stat().st_size // 1024} KB")


main()
