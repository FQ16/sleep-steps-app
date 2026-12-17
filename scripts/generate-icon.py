#!/usr/bin/env python3
"""Generate all AppIcon sizes (stdlib only): dark night gradient, moon + steps bars."""
import math, struct, zlib, os

SIZES = [20, 29, 40, 58, 60, 76, 80, 87, 120, 152, 167, 180, 1024]

def render(size):
    W = H = size
    s = size / 1024.0
    rows = []
    for y in range(H):
        row = bytearray()
        t = y / H
        for x in range(W):
            r = int(10 + 30 * t); g = int(16 + 24 * t); b = int(48 + 70 * t)
            dx, dy = x - 512 * s, y - 400 * s
            d1 = math.hypot(dx, dy); d2 = math.hypot(x - 620 * s, y - 340 * s)
            if d1 < 230 * s and d2 > 200 * s:
                r, g, b = 250, 214, 120
            if size >= 120 and (x * 73856093 ^ y * 19349663) % 9973 < 3 and y < 650 * s:
                r, g, b = 220, 230, 255
            for bx, top in [(180, 760), (330, 700), (480, 640), (630, 580)]:
                if bx * s <= x < (bx + 110) * s and top * s <= y < 880 * s:
                    r, g, b = 64, 196, 255
            row += bytes((r, g, b))
        rows.append(b'\x00' + bytes(row))
    raw = b''.join(rows)
    def chunk(typ, data):
        c = struct.pack('>I', len(data)) + typ + data
        return c + struct.pack('>I', zlib.crc32(typ + data) & 0xffffffff)
    png = b'\x89PNG\r\n\x1a\n'
    png += chunk(b'IHDR', struct.pack('>IIBBBBB', W, H, 8, 2, 0, 0, 0))
    png += chunk(b'IDAT', zlib.compress(raw, 6))
    png += chunk(b'IEND', b'')
    return png

out_dir = os.path.join(os.path.dirname(__file__), '..', 'SleepSteps',
                       'Assets.xcassets', 'AppIcon.appiconset')
os.makedirs(out_dir, exist_ok=True)
for size in SIZES:
    png = render(size)
    path = os.path.join(out_dir, f'icon-{size}.png')
    open(path, 'wb').write(png)
    print('wrote', path, len(png))
