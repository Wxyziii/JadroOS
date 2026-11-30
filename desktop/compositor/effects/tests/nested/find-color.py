#!/usr/bin/env python3
"""Find a window in a nested-session screenshot. Prints "count x y width height" of the
matching pixels between rows top and bottom, or "0 0 0 0 0" when there are none.

    find-color.py screenshot.png magenta|yellow|red [top bottom]
        Pixels of a test window filled with #ff00ff, #ffff00 or #ff0000, also when it has faded
        to about a third over the wallpaper (light or dark).
    find-color.py screenshot.png diff:reference.png [top bottom]
        Pixels that differ from the reference: with the reference taken after the window was
        minimized, that's where the window is still drawn.

    find-color.py screenshot.png COLOR top bottom except=X,Y,W,H[;X,Y,W,H...]
        Only pixels outside those rectangles count (e.g. a window seen anywhere but where it
        started or ended: it was moving).

Every second pixel in each direction is checked (plenty for window-sized shapes).
With FIND_COLOR_MIN_RUN=n, rows and columns with fewer than n matching samples don't count
toward the box (keeps small specks of the same color, like a traffic light, out of it).
"""
import os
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
excluded = []
if len(sys.argv) > 5 and sys.argv[5].startswith("except="):
    for part in sys.argv[5][7:].split(";"):
        x, y, w, h = (float(v) for v in part.split(","))
        excluded.append((x, y, x + w, y + h))
width, height, raw = load(path)

if what == "magenta":
    match = lambda i: raw[i] - raw[i + 1] > 50 and raw[i + 2] - raw[i + 1] > 30
elif what == "yellow":
    match = lambda i: raw[i] - raw[i + 2] > 50 and raw[i + 1] - raw[i + 2] > 50
elif what == "red":
    match = lambda i: raw[i] - raw[i + 1] > 120 and raw[i] - raw[i + 2] > 120
elif what.startswith("diff:"):
    ref_width, ref_height, ref = load(what[5:])
    if (ref_width, ref_height) != (width, height):
        sys.exit("reference size differs")
    match = lambda i: abs(raw[i] - ref[i]) + abs(raw[i + 1] - ref[i + 1]) + abs(raw[i + 2] - ref[i + 2]) > 30
else:
    sys.exit("expected magenta, yellow, red or diff:<reference.png>")

min_run = int(os.environ.get("FIND_COLOR_MIN_RUN", "1"))
count = 0
rows, cols = {}, {}
for y in range(top - top % 2, min(height, bottom), 2):
    row = y * width * 3
    for x in range(0, width, 2):
        if match(row + x * 3) and not any(x0_ <= x < x1_ and y0_ <= y < y1_ for x0_, y0_, x1_, y1_ in excluded):
            count += 1
            rows[y] = rows.get(y, 0) + 1
            cols[x] = cols.get(x, 0) + 1
ys = [y for y, n in rows.items() if n >= min_run]
xs = [x for x, n in cols.items() if n >= min_run]
if count == 0 or not ys or not xs:
    print(f"{count} 0 0 0 0")
else:
    print(f"{count} {min(xs)} {min(ys)} {max(xs) - min(xs) + 2} {max(ys) - min(ys) + 2}")
