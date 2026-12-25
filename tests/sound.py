# Looks whether a recording has a note, then complete silence (samples that stay as they are: the synthesizer rests, and does not
# even make its dither), then a note again.
# usage: sound.py FILE RATE    16 bits, two channels
import array
import sys

samples = array.array("h")
with open(sys.argv[1], "rb") as file:
    data = file.read()
samples.frombytes(data[:len(data) // 4 * 4])
step = int(sys.argv[2]) // 10 * 2
line = ""
for at in range(0, len(samples) - step, step):
    low, high = min(samples[at:at + step]), max(samples[at:at + step])
    line += "#" if high - low > 600 else "." if low != high else "_"
print(line)
notes = line.strip("_.")
if notes[:1] != "#" or "_" * 5 not in notes:
    sys.exit("not a note, silence and a note")
