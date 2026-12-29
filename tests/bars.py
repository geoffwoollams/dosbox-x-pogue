# Looks whether BARS.COM's sixteen bars, one in each colour of text, are on the screen: in their order, equally wide, from the top of
# DOS's picture to its bottom, and nothing beside them.
# usage: bars.py PICTURE
import subprocess
import sys

colours = [(170 * (n >> 2 & 1) + 85 * (n >> 3), 170 * (n >> 1 & 1) + 85 * (n >> 3), 170 * (n & 1) + 85 * (n >> 3)) for n in range(16)]
colours[6] = 170, 85, 0
picture = sys.argv[1]
across, down = map(int, subprocess.run(["identify", "-format", "%w %h", picture], capture_output=True, check=True, text=True).stdout.split())
seen = subprocess.run(["convert", picture, "-depth", "8", "rgb:-"], capture_output=True, check=True).stdout
if len(seen) != across * down * 3:
    sys.exit(f"{len(seen)} bytes for {across} x {down}")


def at(x, y):
    start = (y * across + x) * 3
    return seen[start : start + 3]


# where it is: the first bar is black, so it begins with the second
lit = [(x, y) for y in range(down) for x in range(across) if max(at(x, y)) > 60]
if not lit:
    sys.exit("the screen is black")
second, right = min(x for x, y in lit), max(x for x, y in lit) + 1
top, bottom = min(y for x, y in lit), max(y for x, y in lit) + 1
wide = (right - second) / 15
if wide < 20 or bottom - top < 200:
    sys.exit(f"the bars are {wide:.1f} wide and {bottom - top} high")
wrong = []
for n, colour in enumerate(colours):
    for part in range(4):
        left, high = second + (n - 1) * wide, (bottom - top) / 4
        points = [at(x, y) for y in range(round(top + part * high), round(top + (part + 1) * high)) for x in range(round(left + wide * 0.2), round(left + wide * 0.8))]
        is_ = tuple(round(sum(p[c] for p in points) / len(points)) for c in range(3))
        if max(abs(a - b) for a, b in zip(is_, colour)) > 40:
            wrong.append(f"bar {n}, part {part}: {is_}, not {colour}")
if wrong:
    sys.exit("\n".join(wrong))
