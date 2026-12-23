#!/usr/bin/env python3
"""Mob Rush icon (stdlib only): green arena, blue x2 / red divide gates,
a crowd of blue stickmen rushing up and a cannon at the bottom.
Unique filename per slot; run inside the build before xcodegen."""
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

BLUE = (30, 110, 250)
DARK_BLUE = (15, 60, 170)
RED = (240, 60, 55)
DARK_RED = (175, 30, 30)
WHITE = (255, 255, 255)
YELLOW = (255, 205, 40)


def render(size):
    s = size / 1024.0
    px = [[(70, 185, 80)] * size for _ in range(size)]

    def put(x, y, color):
        if 0 <= x < size and 0 <= y < size:
            px[y][x] = color

    # background gradient + lane
    for y in range(size):
        t = y / max(1, size - 1)
        c = (int(95 - 40 * t), int(205 - 45 * t), int(95 - 30 * t))
        for x in range(size):
            px[y][x] = c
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

    def thick_line(x0, y0, x1, y1, width, color):
        steps = max(2, int(math.hypot(x1 - x0, y1 - y0) * s))
        for i in range(steps + 1):
            t = i / steps
            circle(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, width / 2, color)

    rect(90, 60, 934, 964, (140, 220, 130), 60)
    # lane stripes
    for i in range(6):
        rect(492, 110 + i * 140, 532, 180 + i * 140, (255, 255, 255), 18)

    # gates: blue left, red right
    rect(110, 300, 490, 470, BLUE, 36)
    rect(534, 300, 914, 470, RED, 36)
    rect(110, 300, 490, 340, DARK_BLUE, 18)
    rect(534, 300, 914, 340, DARK_RED, 18)
    # "x2" glyphs (white strokes)
    thick_line(190, 360, 270, 440, 34, WHITE)
    thick_line(270, 360, 190, 440, 34, WHITE)
    thick_line(335, 368, 398, 368, 30, WHITE)
    thick_line(398, 368, 398, 402, 30, WHITE)
    thick_line(398, 402, 335, 438, 30, WHITE)
    thick_line(330, 440, 405, 440, 30, WHITE)
    # divide glyph
    circle(724, 365, 22, WHITE)
    rect(640, 392, 808, 420, WHITE, 14)
    circle(724, 448, 22, WHITE)

    def stickman(cx, cy, scale, color):
        circle(cx, cy - 62 * scale, 30 * scale, color)
        thick_line(cx, cy - 34 * scale, cx, cy + 34 * scale, 24 * scale, color)
        thick_line(cx - 42 * scale, cy - 6 * scale, cx + 42 * scale, cy - 22 * scale, 18 * scale, color)
        thick_line(cx, cy + 34 * scale, cx - 34 * scale, cy + 88 * scale, 20 * scale, color)
        thick_line(cx, cy + 34 * scale, cx + 36 * scale, cy + 84 * scale, 20 * scale, color)

    # blue mob rushing through the blue gate
    for (x, y, sc) in [(230, 620, 1.0), (350, 660, 1.1), (150, 720, 0.95),
                       (290, 790, 1.15), (430, 740, 1.0), (520, 640, 0.9)]:
        stickman(x, y, sc, BLUE)
    # a couple of reds up top
    stickman(700, 180, 0.9, RED)
    stickman(830, 210, 0.8, RED)
    # cannon bottom centre
    rect(452, 800, 572, 920, DARK_BLUE, 26)
    rect(402, 900, 622, 990, BLUE, 36)
    circle(512, 945, 30, YELLOW)
    circle(430, 985, 34, (35, 35, 45))
    circle(594, 985, 34, (35, 35, 45))

    rows = []
    for y in range(size):
        row = bytearray(b"\x00")
        for x in range(size):
            row += bytes(px[y][x])
        rows.append(bytes(row))
    raw = b"".join(rows)

    def chunk(typ, data):
        return struct.pack(">I", len(data)) + typ + data + struct.pack(
            ">I", zlib.crc32(typ + data) & 0xffffffff)

    return (b"\x89PNG\r\n\x1a\n"
            + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b""))


out = os.path.join(os.path.dirname(__file__), "..", "Dawwar",
                   "Assets.xcassets", "AppIcon.appiconset")
os.makedirs(out, exist_ok=True)
for name, size in SLOTS.items():
    with open(os.path.join(out, name), "wb") as f:
        f.write(render(size))
    print(name, size)
