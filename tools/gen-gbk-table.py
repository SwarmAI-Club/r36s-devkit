#!/usr/bin/env python3
"""Generate assets/gbk.bin: compact GBK -> Unicode BMP table.
Layout: 126*191 little-endian uint16 entries, index = (b1-0x81)*191 + (b2-0x40)
b1 in 0x81..0xFE, b2 in 0x40..0xFE; 0 means unmapped."""
import os
W, H = 191, 126
table = [0] * (W * H)
for b1 in range(0x81, 0xFF):
    for b2 in range(0x40, 0xFF):
        try:
            ch = bytes([b1, b2]).decode("gbk")
        except Exception:
            continue
        if len(ch) == 1:
            table[(b1 - 0x81) * W + (b2 - 0x40)] = ord(ch)
out = bytearray()
for v in table:
    out += v.to_bytes(2, "little")
path = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "gbk.bin")
open(path, "wb").write(out)
print("wrote", path, len(out), "bytes; mapped", sum(1 for v in table if v))
