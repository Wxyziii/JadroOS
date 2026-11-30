#!/usr/bin/env python3
"""Find a window in a nested-session screenshot. Prints "count x y width height" of the
matching pixels between rows top and bottom, or "0 0 0 0 0" when there are none.

    find-color.py screenshot.png magenta|yellow [top bottom]
        Pixels of a test window filled with #ff00ff or #ffff00, also when it has faded to
        about a third over the wallpaper (light or dark).
    find-color.py screenshot.png diff:reference.png [top bottom]
        Pixels that differ from the reference: with the reference taken after the window was
        minimized, that's where the window is still drawn.

Every second pixel in each direction is checked (plenty for window-sized shapes).
"""
import subprocess
import sys


def load(path):
    size = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries",
                           "stream=width,height", "-of", "csv=p=0", path],
                          check=True, capture_output=True, text=True).stdout.strip().split(",")
    raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", path, "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
                         check=True, capture_output=True).stdout
    return int(size[0]), int(size[1]), raw


path, what = sys.argv[1], sys.argv[2]
top = int(sys.argv[3]) if len(sys.argv) > 3 else 0
bottom = int(sys.argv[4]) if len(sys.argv) > 4 else 10**9
width, height, raw = load(path)

if what == "magenta":
    match = lambda i: raw[i] - raw[i + 1] > 50 and raw[i + 2] - raw[i + 1] > 30
elif what == "yellow":
    match = lambda i: raw[i] - raw[i + 2] > 50 and raw[i + 1] - raw[i + 2] > 50
elif what.startswith("diff:"):
    ref_width, ref_height, ref = load(what[5:])
    if (ref_width, ref_height) != (width, height):
        sys.exit("reference size differs")
    match = lambda i: abs(raw[i] - ref[i]) + abs(raw[i + 1] - ref[i + 1]) + abs(raw[i + 2] - ref[i + 2]) > 30
else:
    sys.exit("expected magenta, yellow or diff:<reference.png>")

count, x0, y0, x1, y1 = 0, width, height, -1, -1
for y in range(top - top % 2, min(height, bottom), 2):
    row = y * width * 3
    for x in range(0, width, 2):
        if match(row + x * 3):
            count += 1
            x0, y0, x1, y1 = min(x0, x), min(y0, y), max(x1, x), max(y1, y)
print("0 0 0 0 0" if count == 0 else f"{count} {x0} {y0} {x1 - x0 + 2} {y1 - y0 + 2}")
