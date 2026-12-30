#!/usr/bin/env python3
"""أيقونة ENERGY الأصلية: مجلد مفتوح تخرج منه أوراق وشارة طاقة.

مكتبة بايثون القياسية فقط (zlib وstruct ورسم برمجي)، دون أي اعتماد خارجي،
لأن أجهزة البناء قد لا تحمل مكتبة صور. تولّد كل مقاسات كتالوج الأصول بنفس
أسماء Contents.json تمامًا، إضافة إلى نسخ حرة في جذر التطبيق لأن بعض أدوات
التوقيع تحذف Assets.car.
الاستخدام: python3 scripts/generate-icon.py
"""
import math
import os
import shutil
import struct
import zlib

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

MASTER = 2048  # رسم بضعف المقاس الأكبر لتنعيم الحواف عند التصغير


class Canvas:
    def __init__(self, size):
        self.size = size
        self.px = bytearray(size * size * 3)

    def span(self, y, x0, x1, color, alpha=255):
        if y < 0 or y >= self.size:
            return
        x0 = max(0, int(math.floor(x0)))
        x1 = min(self.size - 1, int(math.ceil(x1)))
        if x1 < x0:
            return
        base = (y * self.size + x0) * 3
        r, g, b = color
        if alpha >= 255:
            row = bytes((r, g, b)) * (x1 - x0 + 1)
            self.px[base:base + len(row)] = row
        else:
            inv = 255 - alpha
            for i in range(base, base + (x1 - x0 + 1) * 3, 3):
                self.px[i] = (r * alpha + self.px[i] * inv) // 255
                self.px[i + 1] = (g * alpha + self.px[i + 1] * inv) // 255
                self.px[i + 2] = (b * alpha + self.px[i + 2] * inv) // 255

    def rounded_rect(self, x0, y0, x1, y1, radius, color, alpha=255):
        r = min(radius, (x1 - x0) / 2, (y1 - y0) / 2)
        for y in range(int(math.floor(y0)), int(math.ceil(y1)) + 1):
            cy = min(max(y, y0 + r), y1 - r)
            dy = y - cy
            inset = r - math.sqrt(max(0.0, r * r - dy * dy)) if abs(dy) <= r else 0
            self.span(y, x0 + inset, x1 - inset, color, alpha)

    def ellipse(self, cx, cy, rx, ry, color, alpha=255):
        for y in range(int(math.floor(cy - ry)), int(math.ceil(cy + ry)) + 1):
            t = (y - cy) / ry
            if abs(t) > 1:
                continue
            half = rx * math.sqrt(1 - t * t)
            self.span(y, cx - half, cx + half, color, alpha)

    def polygon(self, points, color, alpha=255):
        ys = [p[1] for p in points]
        for y in range(int(math.floor(min(ys))), int(math.ceil(max(ys))) + 1):
            nodes = []
            for i in range(len(points)):
                x_a, y_a = points[i]
                x_b, y_b = points[(i + 1) % len(points)]
                if (y_a <= y < y_b) or (y_b <= y < y_a):
                    nodes.append(x_a + (y - y_a) * (x_b - x_a) / (y_b - y_a))
            nodes.sort()
            for i in range(0, len(nodes) - 1, 2):
                self.span(y, nodes[i], nodes[i + 1], color, alpha)

    def thick_line(self, x0, y0, x1, y1, width, color, alpha=255):
        steps = max(2, int(math.hypot(x1 - x0, y1 - y0) / 2))
        for i in range(steps + 1):
            t = i / steps
            self.ellipse(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t,
                         width / 2, width / 2, color, alpha)


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def rotated_rect_points(cx, cy, w, h, degrees):
    rad = math.radians(degrees)
    cos_v, sin_v = math.cos(rad), math.sin(rad)
    points = []
    for dx, dy in [(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)]:
        points.append((cx + dx * cos_v - dy * sin_v, cy + dx * sin_v + dy * cos_v))
    return points


def render_master():
    n = MASTER
    s = n / 1024.0
    img = Canvas(n)
    # خلفية متدرجة قطرية: أخضر زمردي غامق إلى سماوي
    top, bottom = (6, 78, 72), (8, 145, 178)
    for y in range(n):
        img.span(y, 0, n - 1, lerp(top, bottom, y / n))
    # هالة ضوئية خلف المجلد
    img.ellipse(512 * s, 490 * s, 342 * s, 340 * s, (255, 255, 255), 26)
    # ورقة خلفية مائلة يمينًا مع أسطر
    img.polygon(rotated_rect_points(630 * s, 428 * s, 320 * s, 425 * s, -9), (224, 242, 254))
    for i, w in enumerate([230, 260, 190]):
        y = (320 + i * 78) * s
        img.polygon(rotated_rect_points((530 + w / 2) * s, y + 15 * s, w * s, 30 * s, -9),
                    (56, 150, 190))
    # ورقة أمامية بيضاء مع عنوان وأسطر
    img.polygon(rotated_rect_points(432 * s, 455 * s, 355 * s, 430 * s, 6), (255, 255, 255))
    img.polygon(rotated_rect_points(432 * s, 351 * s, 225 * s, 42 * s, 6), (16, 150, 130))
    for i, w in enumerate([225, 180, 205]):
        y = (430 + i * 72) * s
        img.polygon(rotated_rect_points((320 + w / 2) * s, y + 14 * s, w * s, 28 * s, 6),
                    (148, 184, 196))
    # لسان المجلد ثم جسمه الأمامي
    img.rounded_rect(150 * s, 470 * s, 470 * s, 570 * s, 40 * s, (217, 138, 33))
    img.rounded_rect(150 * s, 520 * s, 874 * s, 850 * s, 56 * s, (245, 176, 65))
    img.rounded_rect(150 * s, 520 * s, 874 * s, 640 * s, 56 * s, (252, 199, 102))
    img.span(int(610 * s), 150 * s, 874 * s, (252, 199, 102))
    # شريط سفلي أغمق للعمق
    img.rounded_rect(150 * s, 770 * s, 874 * s, 850 * s, 56 * s, (222, 146, 40))
    for y in range(int(770 * s), int(812 * s)):
        img.span(y, 150 * s, 874 * s, (222, 146, 40))
    # شارة طاقة ENERGY: دائرة زمردية بإطار أبيض وصاعقة بيضاء
    cx, cy, rad = 700 * s, 700 * s, 118 * s
    img.ellipse(cx, cy, rad, rad, (255, 255, 255))
    img.ellipse(cx, cy, rad - 16 * s, rad - 16 * s, (13, 122, 110))
    bolt = [(cx + 22 * s, cy - 68 * s), (cx - 42 * s, cy + 14 * s),
            (cx - 2 * s, cy + 14 * s), (cx - 22 * s, cy + 68 * s),
            (cx + 44 * s, cy - 16 * s), (cx + 2 * s, cy - 16 * s)]
    img.polygon(bolt, (255, 255, 255))
    # لمعة علوية خفيفة
    img.polygon([(0, 0), (n * 0.72, 0), (0, n * 0.5)], (255, 255, 255), 22)
    return img


def halve(pixels, size):
    """تنصيف بمتوسط كل أربعة بكسلات."""
    half = size // 2
    out = bytearray(half * half * 3)
    stride = size * 3
    for y in range(half):
        row0 = (2 * y) * stride
        row1 = row0 + stride
        for x in range(half):
            i0 = row0 + 6 * x
            i1 = row1 + 6 * x
            o = (y * half + x) * 3
            out[o] = (pixels[i0] + pixels[i0 + 3] + pixels[i1] + pixels[i1 + 3]) // 4
            out[o + 1] = (pixels[i0 + 1] + pixels[i0 + 4] + pixels[i1 + 1] + pixels[i1 + 4]) // 4
            out[o + 2] = (pixels[i0 + 2] + pixels[i0 + 5] + pixels[i1 + 2] + pixels[i1 + 5]) // 4
    return out


def mip_chain(master):
    chain = [(master.size, master.px)]
    size, pixels = master.size, master.px
    while size > 32:
        pixels = halve(pixels, size)
        size //= 2
        chain.append((size, pixels))
    return chain


def downscale(chain, size):
    """تصغير من أقرب مستوى أكبر بمتوسط منطقة."""
    src_size, src = chain[-1]
    for level_size, level_px in chain:
        if level_size >= size:
            src_size, src = level_size, level_px
    if src_size == size:
        return bytes(src)
    out = bytearray(size * size * 3)
    scale = src_size / size
    for y in range(size):
        y0 = int(y * scale)
        y1 = max(y0 + 1, int((y + 1) * scale))
        for x in range(size):
            x0 = int(x * scale)
            x1 = max(x0 + 1, int((x + 1) * scale))
            r = g = b = count = 0
            for yy in range(y0, y1):
                base = (yy * src_size + x0) * 3
                for xx in range(x0, x1):
                    i = base + (xx - x0) * 3
                    r += src[i]
                    g += src[i + 1]
                    b += src[i + 2]
                    count += 1
            o = (y * size + x) * 3
            out[o] = r // count
            out[o + 1] = g // count
            out[o + 2] = b // count
    return out


def write_png(path, size, pixels):
    def chunk(tag, data):
        return (struct.pack(">I", len(data)) + tag + data
                + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF))

    raw = bytearray()
    stride = size * 3
    for y in range(size):
        raw.append(0)
        raw.extend(pixels[y * stride:(y + 1) * stride])
    png = (b"\x89PNG\r\n\x1a\n"
           + chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 2, 0, 0, 0))
           + chunk(b"IDAT", zlib.compress(bytes(raw), 9))
           + chunk(b"IEND", b""))
    with open(path, "wb") as handle:
        handle.write(png)


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    out = os.path.join(here, "..", "FileWorkshop", "Assets.xcassets", "AppIcon.appiconset")
    os.makedirs(out, exist_ok=True)
    chain = mip_chain(render_master())
    cache = {}
    for name, size in SLOTS.items():
        if size not in cache:
            cache[size] = downscale(chain, size)
        write_png(os.path.join(out, name), size, cache[size])
        print("wrote", name, size)
    app_dir = os.path.join(here, "..", "FileWorkshop")
    for src, dst in [("icon-60@2x.png", "AppIcon60x60@2x.png"),
                     ("icon-60@3x.png", "AppIcon60x60@3x.png"),
                     ("icon-76@2x-ipad.png", "AppIcon76x76@2x~ipad.png"),
                     ("icon-83.5@2x-ipad.png", "AppIcon83.5x83.5@2x~ipad.png")]:
        shutil.copyfile(os.path.join(out, src), os.path.join(app_dir, dst))
        print("loose", dst)


if __name__ == "__main__":
    main()
