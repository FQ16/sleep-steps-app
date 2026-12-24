#!/usr/bin/env python3
"""PhoneGps icon (stdlib only): dark dial, green arc, red needle."""
import math, os, struct, zlib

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

def render(size):
    s = size / 1024.0
    cx = cy = 512.0
    rows = []
    for y in range(size):
        row = bytearray(b"\x00")
        for x in range(size):
            px, py = x / s, y / s
            t = py / 1024.0
            color = (int(11 + 6 * t), int(21 + 10 * t), int(18 + 8 * t))
            dx, dy = px - cx, py - cy
            dist = math.hypot(dx, dy)
            angle = (math.degrees(math.atan2(-dy, dx)) + 360) % 360
            # dial face
            if dist < 400:
                color = (16, 27, 23)
            # chrome ring
            if 392 < dist < 412:
                color = (190, 200, 195)
            # green arc from 210deg sweeping to -30deg (240deg span)
            rel = (210 - angle) % 360
            if 318 < dist < 368 and rel <= 240:
                color = (15, 164, 122) if rel > 60 else (217, 164, 65)
            # tick marks
            if 372 < dist < 392 and rel <= 240 and rel % 30 < 3:
                color = (244, 241, 230)
            # needle pointing up-right (~65% speed)
            needle = math.radians(55)
            nx, ny = math.cos(needle), -math.sin(needle)
            along = dx * nx + dy * ny
            across = abs(-dx * ny + dy * nx)
            if 0 < along < 330 and across < 14 - along * 0.03:
                color = (230, 60, 50)
            if dist < 46:
                color = (244, 241, 230)
            if dist < 26:
                color = (16, 27, 23)
            row += bytes(color)
        rows.append(bytes(row))
    raw = b"".join(rows)
    def chunk(typ, data):
        return (struct.pack(">I", len(data)) + typ + data
                + struct.pack(">I", zlib.crc32(typ + data) & 0xffffffff))
    return (b"\x89PNG\r\n\x1a\n"
            + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b""))

out = os.path.join(os.path.dirname(__file__), "..", "PhoneGps",
                   "Assets.xcassets", "AppIcon.appiconset")
os.makedirs(out, exist_ok=True)
for name, size in SLOTS.items():
    with open(os.path.join(out, name), "wb") as f:
        f.write(render(size))
    print(name, size)
