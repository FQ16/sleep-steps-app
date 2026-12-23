#!/usr/bin/env python3
"""Cube Out icon (stdlib only): deep navy board, glossy studded blocks and an
orange exit door on the left with an arrow. Unique filename per slot."""
import math, struct, zlib, os

SLOTS = {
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

# (light, main, dark) per color: orange, purple, blue, green, yellow, red
COLORS = [
    ((255, 184, 89), (250, 133, 26), (199, 87, 5)),
    ((199, 140, 255), (148, 77, 242), (102, 41, 191)),
    ((102, 184, 255), (26, 122, 250), (8, 77, 199)),
    ((115, 242, 166), (20, 199, 115), (5, 140, 77)),
    ((255, 230, 115), (253, 199, 20), (209, 148, 5)),
    ((255, 140, 115), (242, 56, 41), (184, 20, 20)),
]

def render(size):
    s = size / 1024.0
    px = [[(20, 15, 61)] * size for _ in range(size)]
    # background vertical gradient + stars
    for y in range(size):
        t = y / max(1, size - 1)
        c = (int(41 - 26 * t), int(33 - 23 * t), int(97 - 56 * t))
        for x in range(size):
            px[y][x] = c
    import random
    rng = random.Random(42)
    for _ in range(70):
        x, y = rng.randrange(size), rng.randrange(size)
        r = max(1, int(3 * s))
        for dy in range(-r, r + 1):
            for dx in range(-r, r + 1):
                if 0 <= x + dx < size and 0 <= y + dy < size:
                    px[y + dy][x + dx] = (200, 205, 255)
    # board backing
    def rect(x0, y0, x1, y1, color, radius=0):
        x0, y0, x1, y1 = int(x0 * s), int(y0 * s), int(x1 * s), int(y1 * s)
        r = int(radius * s)
        for y in range(max(0, y0), min(size, y1)):
            for x in range(max(0, x0), min(size, x1)):
                if r > 0:
                    cx = min(max(x, x0 + r), x1 - r - 1)
                    cy = min(max(y, y0 + r), y1 - r - 1)
                    if (x - cx) ** 2 + (y - cy) ** 2 > r * r:
                        continue
                px[y][x] = color
    def circle(cx, cy, r, color):
        cx, cy, r = cx * s, cy * s, r * s
        for y in range(max(0, int(cy - r)), min(size, int(cy + r) + 1)):
            for x in range(max(0, int(cx - r)), min(size, int(cx + r) + 1)):
                if (x - cx) ** 2 + (y - cy) ** 2 <= r * r:
                    px[y][x] = color
    rect(96, 120, 928, 904, (77, 64, 158), 70)
    rect(112, 136, 912, 888, (56, 44, 128), 58)
    # exit door (orange) on left
    rect(52, 330, 150, 694, COLORS[0][1], 42)
    rect(66, 344, 136, 680, COLORS[0][0], 34)
    # arrow pointing left out of the door
    for i in range(int(90 * s)):
        y = int(512 * s) - int(60 * s) + i
        half = int((60 - abs(60 - i / max(s, 0.001))) * s) if s > 0 else 0
        for x in range(int(124 * s) - max(1, half), int(124 * s)):
            if 0 <= y < size and 0 <= x < size:
                px[y][x] = (255, 255, 255)
    # studded blocks: (color, cells) on a grid, cell=190, origin (190,180)
    cell = 190
    ox, oy = 205, 185
    blocks = [
        (1, [(1, 0), (2, 0), (1, 1)]),          # purple L
        (2, [(3, 0), (3, 1)]),                  # blue domino
        (3, [(2, 1), (3, 2), (2, 2)]),          # green
        (0, [(0, 1), (1, 2), (0, 2)]),          # orange near door
        (4, [(1, 3), (2, 3), (3, 3)]),          # yellow row
        (5, [(0, 3)]),                          # red single
    ]
    for color, cells in blocks:
        light, main, dark = COLORS[color]
        for (gx, gy) in cells:
            x0, y0 = ox + gx * cell, oy + gy * cell
            rect(x0 + 4, y0 + 8, x0 + cell - 4, y0 + cell - 2, dark, 34)
            rect(x0 + 4, y0 + 2, x0 + cell - 4, y0 + cell - 12, main, 34)
            rect(x0 + 14, y0 + 10, x0 + cell - 14, y0 + 58, light, 26)
            circle(x0 + cell / 2, y0 + cell / 2 - 4, 42, light)
            circle(x0 + cell / 2, y0 + cell / 2 - 10, 34, main)
            circle(x0 + cell / 2 - 12, y0 + cell / 2 - 24, 13, (255, 255, 255))
    rows = []
    for y in range(size):
        row = bytearray(b"\x00")
        for x in range(size):
            row += bytes(px[y][x])
        rows.append(bytes(row))
    raw = b"".join(rows)
    def chunk(typ, data):
        return struct.pack(">I", len(data)) + typ + data + struct.pack(">I", zlib.crc32(typ + data) & 0xffffffff)
    return (b"\x89PNG\r\n\x1a\n"
            + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b""))

out = os.path.join(os.path.dirname(__file__), "..", "Dawwar", "Assets.xcassets", "AppIcon.appiconset")
os.makedirs(out, exist_ok=True)
for name, size in SLOTS.items():
    with open(os.path.join(out, name), "wb") as f:
        f.write(render(size))
    print(name, size)
