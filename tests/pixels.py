# Looks whether a chessboard of single pixels, 320 x 200, is drawn with pixels that are all equally large, and nothing of it is missing.
# usage: pixels.py PICTURE WIDTH HEIGHT [dark]    a pixel's size on the screen; dark: its lowest line is darker
import subprocess
import sys

picture, wide, high, dark = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), len(sys.argv) > 4
size = subprocess.run(["identify", "-format", "%w %h", picture], capture_output=True, check=True, text=True).stdout.split()
across, down = map(int, size)
seen = subprocess.run(["convert", picture, "-colorspace", "gray", "-depth", "8", "gray:-"], capture_output=True, check=True).stdout
if len(seen) != across * down:
    sys.exit(f"{len(seen)} bytes for {across} x {down}")
left, top = (across - 320 * wide) // 2, (down - 200 * high) // 2
wrong = 0
for y in range(down):
    row = (y - top) // high
    low = dark and (y - top) % high == high - 1
    for x in range(across):
        column = (x - left) // wide
        white = 0 <= row < 200 and 0 <= column < 320 and (row ^ column) & 1
        value = seen[y * across + x]
        wrong += not (80 < value < 130 if white and low else value > 240 if white else value < 15)
if wrong:
    sys.exit(f"{wrong} of {across * down} points of the screen are wrong")
