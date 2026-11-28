#!/usr/bin/env python3
"""Generate assets/font8x8.png from dhepper/font8x8 (public domain).
Usage: curl -sO https://raw.githubusercontent.com/dhepper/font8x8/master/font8x8_basic.h && python3 tools/gen_font.py font8x8_basic.h
"""
import re, sys, os
from PIL import Image

src = sys.argv[1] if len(sys.argv) > 1 else 'font8x8_basic.h'
text = open(src).read()
body = text[text.index('{', text.index('font8x8_basic')):]
rows = re.findall(r'\{([^{}]*)\}', body)
glyphs = []
for r in rows:
    vals = [int(v, 16) for v in re.findall(r'0x([0-9a-fA-F]{2})', r)]
    if len(vals) == 8:
        glyphs.append(vals)
assert len(glyphs) >= 128, len(glyphs)
img = Image.new('RGBA', (16*8, 8*8), (0, 0, 0, 0))
px = img.load()
for g, rows8 in enumerate(glyphs[:128]):
    gx, gy = (g % 16) * 8, (g // 16) * 8
    for y, b in enumerate(rows8):
        for x in range(8):
            if b & (1 << x):
                px[gx + x, gy + y] = (255, 255, 255, 255)
out = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'assets', 'font8x8.png')
os.makedirs(os.path.dirname(out), exist_ok=True)
img.save(out)
print('wrote', out, img.size)
