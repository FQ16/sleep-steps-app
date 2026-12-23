#!/usr/bin/env python3
"""Dawwar icon (stdlib only): light-gray ground, diagonal walls, black revolving-door
blades in isometric squash, white hub, tiny visitor. Unique filename per slot."""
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

def render(size):
    s = size / 1024.0
    cx, cy, r = 512 * s, 520 * s, 330 * s
    rows = []
    blade_angles = [math.radians(a) for a in (38, 128, 218, 308)]
    for y in range(size):
        row = bytearray()
        for x in range(size):
            # light gray ground
            shade = 237 - int(10 * y / size)
            cr = cg = cb = shade
            # diagonal walls NW-SE
            d_wall = abs((y - cy) - 0.34 * (x - cx))
            dist_center = math.hypot(x - cx, (y - cy) / 0.78)
            if d_wall < 26 * s and dist_center > r * 0.92:
                cr = cg = cb = 205
                if d_wall > 20 * s:
                    cr = cg = cb = 40
            # enclosure ring (ellipse)
            if abs(dist_center - r) < 13 * s:
                cr = cg = cb = 216
                if abs(dist_center - r) > 9 * s:
                    cr = cg = cb = 45
            # blades: thick black panels from hub to rim
            dx, dy = x - cx, (y - cy) / 0.78
            dist = math.hypot(dx, dy)
            if 26 * s < dist < r * 0.97:
                ang = math.atan2(dy, dx)
                for ba in blade_angles:
                    diff = abs((ang - ba + math.pi) % (2 * math.pi) - math.pi)
                    if diff * dist < 34 * s:
                        cr = cg = cb = 12
            # hub
            if math.hypot(x - cx, y - (cy - 30 * s)) < 42 * s:
                cr = cg = cb = 250
                if math.hypot(x - cx, y - (cy - 30 * s)) > 36 * s:
                    cr = cg = cb = 30
            # tiny visitor below the door
            vx, vy = cx - 90 * s, cy + 360 * s
            if math.hypot(x - vx, y - vy) < 30 * s:            # head
                cr = cg = cb = 10
            if abs(x - vx) < 17 * s and vy < y < vy + 78 * s:  # body
                cr = cg = cb = 10
            row += bytes((cr, cg, cb))
        rows.append(b'\x00' + bytes(row))
    raw = b''.join(rows)
    def chunk(typ, data):
        return struct.pack('>I', len(data)) + typ + data + struct.pack('>I', zlib.crc32(typ + data) & 0xffffffff)
    return (b'\x89PNG\r\n\x1a\n'
            + chunk(b'IHDR', struct.pack('>IIBBBBB', size, size, 8, 2, 0, 0, 0))
            + chunk(b'IDAT', zlib.compress(raw, 6)) + chunk(b'IEND', b''))

out = os.path.join(os.path.dirname(__file__), '..', 'Dawwar', 'Assets.xcassets', 'AppIcon.appiconset')
os.makedirs(out, exist_ok=True)
for name, size in SLOTS.items():
    with open(os.path.join(out, name), 'wb') as f:
        f.write(render(size))
    print(name, size)
