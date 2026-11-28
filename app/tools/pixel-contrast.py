#!/usr/bin/env python3
# Worst text contrast per screenshot, measured on real pixels (antislop-human: test the rendered page, not the palette).
# Usage: tools/pixel-contrast.py <png...> [--x0 N --x1 N]. Per pixel row: background = most common colour, ink = the pixel
# farthest from it. Rows under 1.3:1 are blank or hairlines and are skipped; prints the lowest rows under 4.5:1.
# shortcut: button fills, raised boxes and card edges also show up (their bar is 3:1, not 4.5:1), so LOW is a list to look at,
# not a verdict: crop the y it names. A text-only detector (OCR boxes) would make it a gate.
import struct, subprocess, sys, tempfile, os
from collections import Counter
args = sys.argv[1:]; x0 = x1 = None
if "--x0" in args: i = args.index("--x0"); x0 = int(args[i + 1]); del args[i:i + 2]
if "--x1" in args: i = args.index("--x1"); x1 = int(args[i + 1]); del args[i:i + 2]
def lum(c):
    f = lambda v: (v / 255) / 12.92 if v / 255 <= 0.03928 else ((v / 255 + 0.055) / 1.055) ** 2.4
    return 0.2126 * f(c[0]) + 0.7152 * f(c[1]) + 0.0722 * f(c[2])
def ratio(a, b): x, y = sorted([lum(a), lum(b)], reverse=True); return (x + 0.05) / (y + 0.05)
assert round(ratio((255, 255, 255), (0x77, 0x77, 0x77)), 2) == 4.48  # same table as contrast-check.py
bad = 0
for f in args:
    bmp = os.path.join(tempfile.gettempdir(), "pc.bmp")
    subprocess.run(["sips", "-s", "format", "bmp", f, "--out", bmp], capture_output=True, check=True)
    d = open(bmp, "rb").read()
    off = struct.unpack("<I", d[10:14])[0]; w = struct.unpack("<i", d[18:22])[0]; h = struct.unpack("<i", d[22:26])[0]
    bpp = struct.unpack("<H", d[28:30])[0] // 8; st = (w * bpp + 3) // 4 * 4; H = abs(h)
    def px(x, y): o = off + ((H - 1 - y) if h > 0 else y) * st + x * bpp; return (d[o + 2], d[o + 1], d[o])
    low = []
    for y in range(32, H - 4):  # skip the title bar
        row = [px(x, y) for x in range(x0 or 0, min(x1 or w, w))]
        bg = Counter(row).most_common(1)[0][0]
        c = max(ratio(p, bg) for p in row)
        if 1.3 < c < 4.5: low.append((round(c, 2), y))
    # a text line spans many rows; report the best row of each band (its stem pixels), not anti-aliased edges
    bands, cur = [], []
    for c, y in sorted(low, key=lambda t: t[1]):
        if cur and y - cur[-1][1] > 1: bands.append(cur); cur = []
        cur.append((c, y))
    if cur: bands.append(cur)
    real = [max(b) for b in bands if len(b) >= 4]   # >= 4 px tall at its best = text, not a hairline or anti-aliasing
    bad += len(real)
    print(f"{os.path.basename(f)}: " + ("ok" if not real else "LOW " + ", ".join(f"y={y} {c}:1" for c, y in real)))
sys.exit(1 if bad else 0)
