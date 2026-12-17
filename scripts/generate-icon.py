#!/usr/bin/env python3
"""LunaSteps icon (stdlib only): night gradient, golden crescent, footprint steps, glass shine.
Unique filename per asset-catalog slot so actool emits every size incl. 60pt@3x (180)."""
import math, struct, zlib, os

SLOTS = {  # filename -> pixel size
    "icon-20@2x.png": 40, "icon-20@3x.png": 60,
    "icon-29@2x.png": 58, "icon-29@3x.png": 87,
    "icon-40@2x.png": 80, "icon-40@3x.png": 120,
    "icon-60@2x.png": 120, "icon-60@3x.png": 180,
    "icon-20@1x-ipad.png": 20, "icon-20@2x-ipad.png": 40,
    "icon-29@1x-ipad.png": 29, "icon-29@2x-ipad.png": 58,
    "icon-40@1x-ipad.png": 40, "icon-40@2x-ipad.png": 80,
    "icon-76@1x-ipad.png": 76, "icon-76@2x-ipad.png": 152,
    "icon-83.5@2x-ipad.png": 167, "icon-1024.png": 1024,
}

def render(size):
    s = size / 1024.0
    rows = []
    for y in range(size):
        row = bytearray(); t = y / size
        for x in range(size):
            # diagonal night gradient indigo -> teal
            u = (x + y) / (2 * size)
            r = int(24 + 30 * u); g = int(18 + 70 * u); b = int(90 + 90 * (1 - u))
            # soft glow behind moon
            dglow = math.hypot(x - 430 * s, y - 380 * s)
            if dglow < 420 * s:
                f = (1 - dglow / (420 * s)) * 0.35
                r = int(r + (120 - r) * f); g = int(g + (90 - g) * f); b = int(b + (200 - b) * f)
            # crescent moon
            d1 = math.hypot(x - 430 * s, y - 380 * s)
            d2 = math.hypot(x - 545 * s, y - 320 * s)
            if d1 < 235 * s and d2 > 205 * s:
                shade = 0.85 + 0.15 * (1 - d1 / (235 * s))
                r, g, b = int(255 * shade), int(214 * shade), int(110 * shade)
            # stars
            if size >= 120 and (x * 73856093 ^ y * 19349663) % 8191 < 3 and y < 620 * s:
                r, g, b = 235, 242, 255
            # footprint steps ascending (ellipses)
            for cx, cy, rx, ry, col in [
                (250, 820, 62, 92, (64, 210, 255)), (420, 760, 62, 92, (80, 225, 200)),
                (590, 700, 62, 92, (120, 235, 160)), (760, 640, 62, 92, (170, 240, 130))]:
                if ((x - cx * s) / (rx * s)) ** 2 + ((y - cy * s) / (ry * s)) ** 2 < 1:
                    r, g, b = col
            # glass shine diagonal
            if x + y < size * 0.55:
                f = 0.16 * (1 - (x + y) / (size * 0.55))
                r = int(r + (255 - r) * f); g = int(g + (255 - g) * f); b = int(b + (255 - b) * f)
            row += bytes((min(255, r), min(255, g), min(255, b)))
        rows.append(b'\x00' + bytes(row))
    raw = b''.join(rows)
    def chunk(typ, data):
        return struct.pack('>I', len(data)) + typ + data + struct.pack('>I', zlib.crc32(typ + data) & 0xffffffff)
    return (b'\x89PNG\r\n\x1a\n'
            + chunk(b'IHDR', struct.pack('>IIBBBBB', size, size, 8, 2, 0, 0, 0))
            + chunk(b'IDAT', zlib.compress(raw, 6)) + chunk(b'IEND', b''))

out = os.path.join(os.path.dirname(__file__), '..', 'SleepSteps',
                   'Assets.xcassets', 'AppIcon.appiconset')
os.makedirs(out, exist_ok=True)
cache = {}
for name, size in SLOTS.items():
    if size not in cache: cache[size] = render(size)
    open(os.path.join(out, name), 'wb').write(cache[size])
    print('wrote', name, size)

# Loose icon files at bundle root: some signing tools strip Assets.car,
# and 3x devices need AppIcon60x60@3x.png present as a real file.
import shutil
app_dir = os.path.join(os.path.dirname(__file__), '..', 'SleepSteps')
for src, dst in [("icon-60@2x.png", "AppIcon60x60@2x.png"),
                 ("icon-60@3x.png", "AppIcon60x60@3x.png"),
                 ("icon-76@2x-ipad.png", "AppIcon76x76@2x~ipad.png"),
                 ("icon-83.5@2x-ipad.png", "AppIcon83.5x83.5@2x~ipad.png")]:
    shutil.copyfile(os.path.join(out, src), os.path.join(app_dir, dst))
    print('loose', dst)
