#!/usr/bin/env python3
"""أيقونة ENERGY من شعار الهوية نفسه، بمكتبة بايثون القياسية فقط.

سير البناء يشغّل هذا السكربت قبل التجميع، فلا يجوز أن يكتب فوق أيقونات
الشعار برسم مختلف. لذلك يقرأ المصدر الوحيد للهوية:
    FileWorkshop/Assets.xcassets/BrandLogo.imageset/logo.png
ويفك ترميز PNG بنفسه (zlib وstruct فقط، دون PIL أو أي مكتبة صور لأن
أجهزة البناء قد لا تحملها)، ثم يصغّر بمتوسط منطقة صحيح ويكتب كل مقاسات
كتالوج الأصول بنفس أسماء Contents.json، إضافة إلى النسخ الحرة في جذر
التطبيق لأن بعض أدوات التوقيع تحذف Assets.car.

فك الترميز يدعم أنواع الألوان 0 و2 و3 و4 و6، وأعماق 1 و2 و4 و8 و16،
والفلاتر الخمسة كلها، والتشابك Adam7. أي شفافية تُركّب على خلفية الهوية
الداكنة العميقة لأن أيقونات iOS بلا قناة ألفا.
الاستخدام: python3 scripts/generate-icon.py
"""
import base64
import os
import shutil
import struct
import zlib

# أصول الهوية الخمسة محفوظة نصيًا في scripts/brand-assets لأن دفع
# الملفات النصي لا يقبل صورًا ثنائية؛ هذا السكربت يفكها إلى كتالوج
# الأصول قبل توليد الأيقونة، فتصل الشعار والبنر إلى البناء كاملين.
BRAND_ASSETS = {
    "logo.png": "BrandLogo.imageset",
    "logo-mark.png": "BrandLogoMark.imageset",
    "banner.png": "BrandBanner.imageset",
    "banner-fade.png": "BrandBannerFade.imageset",
    "banner-hero.png": "BrandBannerHero.imageset",
}


def materialize_brand_assets(here, app_dir):
    assets_dir = os.path.join(here, "brand-assets")
    for name, imageset in BRAND_ASSETS.items():
        encoded_path = os.path.join(assets_dir, name + ".b64")
        if not os.path.isfile(encoded_path):
            continue
        with open(encoded_path, "rb") as handle:
            data = base64.b64decode(handle.read())
        target_dir = os.path.join(app_dir, "Assets.xcassets", imageset)
        os.makedirs(target_dir, exist_ok=True)
        target = os.path.join(target_dir, name)
        existing = None
        if os.path.isfile(target):
            with open(target, "rb") as handle:
                existing = handle.read()
        if existing != data:
            with open(target, "wb") as handle:
                handle.write(data)
            print("brand", name, len(data))
    # خط المستندات المضمّن محفوظ نصيًا للسبب نفسه، ويُفك إلى جذر
    # التطبيق حتى يصل موردًا في الحزمة ويُضمّن داخل المستندات المنشأة.
    encoded_font = os.path.join(assets_dir, "ENERGY-Sans.ttf.b64")
    if os.path.isfile(encoded_font):
        with open(encoded_font, "rb") as handle:
            font_data = base64.b64decode(handle.read())
        font_target = os.path.join(app_dir, "ENERGY-Sans.ttf")
        existing_font = None
        if os.path.isfile(font_target):
            with open(font_target, "rb") as handle:
                existing_font = handle.read()
        if existing_font != font_data:
            with open(font_target, "wb") as handle:
                handle.write(font_data)
            print("font", "ENERGY-Sans.ttf", len(font_data))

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

LOOSE = [
    ("icon-60@2x.png", "AppIcon60x60@2x.png"),
    ("icon-60@3x.png", "AppIcon60x60@3x.png"),
    ("icon-76@2x-ipad.png", "AppIcon76x76@2x~ipad.png"),
    ("icon-83.5@2x-ipad.png", "AppIcon83.5x83.5@2x~ipad.png"),
]

BACKGROUND = (5, 7, 10)
CHANNELS = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}
ADAM7 = [(0, 0, 8, 8), (4, 0, 8, 8), (0, 4, 4, 8), (2, 0, 4, 4),
         (0, 2, 2, 4), (1, 0, 2, 2), (0, 1, 1, 2)]


def _paeth(a, b, c):
    p = a + b - c
    pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
    if pa <= pb and pa <= pc:
        return a
    return b if pb <= pc else c


def _unfilter(raw, width, height, channels, bit_depth):
    bits_per_pixel = channels * bit_depth
    row_bytes = (width * bits_per_pixel + 7) // 8
    step = max(1, bits_per_pixel // 8)
    out = bytearray(row_bytes * height)
    pos = 0
    prev = bytearray(row_bytes)
    for y in range(height):
        if pos >= len(raw):
            raise ValueError("بيانات PNG ناقصة")
        kind = raw[pos]
        pos += 1
        row = bytearray(raw[pos:pos + row_bytes])
        pos += row_bytes
        if len(row) < row_bytes:
            raise ValueError("صف PNG ناقص")
        if kind == 1:
            for i in range(step, row_bytes):
                row[i] = (row[i] + row[i - step]) & 0xFF
        elif kind == 2:
            for i in range(row_bytes):
                row[i] = (row[i] + prev[i]) & 0xFF
        elif kind == 3:
            for i in range(row_bytes):
                left = row[i - step] if i >= step else 0
                row[i] = (row[i] + ((left + prev[i]) >> 1)) & 0xFF
        elif kind == 4:
            for i in range(row_bytes):
                left = row[i - step] if i >= step else 0
                upper_left = prev[i - step] if i >= step else 0
                row[i] = (row[i] + _paeth(left, prev[i], upper_left)) & 0xFF
        elif kind != 0:
            raise ValueError("فلتر PNG غير معروف: %d" % kind)
        out[y * row_bytes:(y + 1) * row_bytes] = row
        prev = row
    return out


def _samples(row_data, width, channels, bit_depth):
    if bit_depth == 8:
        return list(row_data[:width * channels])
    if bit_depth == 16:
        return [row_data[i] for i in range(0, width * channels * 2, 2)]
    values = []
    mask = (1 << bit_depth) - 1
    scale = 255 // mask
    for byte in row_data:
        for shift in range(8 - bit_depth, -1, -bit_depth):
            values.append(((byte >> shift) & mask) * scale)
            if len(values) >= width:
                return values
    while len(values) < width:
        values.append(0)
    return values


def decode_png(path):
    """يفك PNG إلى (عرض، ارتفاع، بايتات RGB مركبة على خلفية الهوية)."""
    with open(path, "rb") as handle:
        data = handle.read()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("المصدر ليس ملف PNG: %s" % path)
    pos = 8
    width = height = bit_depth = color_type = interlace = None
    palette = []
    transparency = b""
    idat = bytearray()
    while pos + 8 <= len(data):
        length = struct.unpack(">I", data[pos:pos + 4])[0]
        tag = data[pos + 4:pos + 8]
        chunk = data[pos + 8:pos + 8 + length]
        if len(chunk) < length:
            raise ValueError("جزء PNG ناقص")
        if tag == b"IHDR":
            (width, height, bit_depth, color_type,
             _c, _f, interlace) = struct.unpack(">IIBBBBB", chunk)
        elif tag == b"PLTE":
            palette = [tuple(chunk[i:i + 3]) for i in range(0, len(chunk) - 2, 3)]
        elif tag == b"tRNS":
            transparency = chunk
        elif tag == b"IDAT":
            idat.extend(chunk)
        elif tag == b"IEND":
            break
        pos += 12 + length
    if width is None or color_type not in CHANNELS:
        raise ValueError("ترويسة PNG غير صالحة")
    if bit_depth not in (1, 2, 4, 8, 16):
        raise ValueError("عمق بت غير مدعوم: %d" % bit_depth)
    channels = CHANNELS[color_type]
    raw = zlib.decompress(bytes(idat))
    grid = [None] * (width * height)
    passes = ADAM7 if interlace == 1 else [(0, 0, 1, 1)]
    offset = 0
    for start_x, start_y, step_x, step_y in passes:
        pass_w = max(0, (width - start_x + step_x - 1) // step_x)
        pass_h = max(0, (height - start_y + step_y - 1) // step_y)
        if pass_w == 0 or pass_h == 0:
            continue
        row_bytes = (pass_w * channels * bit_depth + 7) // 8
        needed = (row_bytes + 1) * pass_h
        rows = _unfilter(raw[offset:offset + needed], pass_w, pass_h,
                         channels, bit_depth)
        offset += needed
        for py in range(pass_h):
            row = rows[py * row_bytes:(py + 1) * row_bytes]
            values = _samples(row, pass_w, channels, bit_depth)
            y = start_y + py * step_y
            for px in range(pass_w):
                x = start_x + px * step_x
                grid[y * width + x] = values[px * channels:(px + 1) * channels]
    if any(cell is None for cell in grid):
        raise ValueError("بكسلات مفقودة بعد فك PNG")
    out = bytearray(width * height * 3)
    bg_r, bg_g, bg_b = BACKGROUND
    for index, values in enumerate(grid):
        if color_type == 0:
            r = g = b = values[0]
            alpha = 255
            if len(transparency) >= 2:
                key = transparency[1] if bit_depth == 8 else transparency[0]
                if values[0] == key:
                    alpha = 0
        elif color_type == 2:
            r, g, b = values[0], values[1], values[2]
            alpha = 255
            if len(transparency) >= 6 and values == [transparency[1],
                                                      transparency[3],
                                                      transparency[5]]:
                alpha = 0
        elif color_type == 3:
            idx = values[0] * ((1 << bit_depth) - 1) // 255 \
                if bit_depth < 8 else values[0]
            if idx >= len(palette):
                raise ValueError("فهرس لوحة ألوان خارج النطاق")
            r, g, b = palette[idx]
            alpha = transparency[idx] if idx < len(transparency) else 255
        elif color_type == 4:
            r = g = b = values[0]
            alpha = values[1]
        else:
            r, g, b, alpha = values[0], values[1], values[2], values[3]
        o = index * 3
        if alpha >= 255:
            out[o], out[o + 1], out[o + 2] = r, g, b
        elif alpha <= 0:
            out[o], out[o + 1], out[o + 2] = bg_r, bg_g, bg_b
        else:
            inv = 255 - alpha
            out[o] = (r * alpha + bg_r * inv) // 255
            out[o + 1] = (g * alpha + bg_g * inv) // 255
            out[o + 2] = (b * alpha + bg_b * inv) // 255
    return width, height, bytes(out)


def crop_square(width, height, pixels):
    side = min(width, height)
    if width == height:
        return side, pixels
    x0 = (width - side) // 2
    y0 = (height - side) // 2
    out = bytearray(side * side * 3)
    for y in range(side):
        src = ((y0 + y) * width + x0) * 3
        out[y * side * 3:(y + 1) * side * 3] = pixels[src:src + side * 3]
    return side, bytes(out)


def resize_square(pixels, src_size, dst_size):
    """تصغير بمتوسط منطقة موزون، وتكبير باستيفاء ثنائي الخطية."""
    if src_size == dst_size:
        return bytes(pixels)
    out = bytearray(dst_size * dst_size * 3)
    if dst_size < src_size:
        scale = src_size / dst_size
        for y in range(dst_size):
            y0, y1 = y * scale, (y + 1) * scale
            iy0 = int(y0)
            iy1 = min(src_size, int(y1) + (1 if y1 % 1 else 0))
            for x in range(dst_size):
                x0, x1 = x * scale, (x + 1) * scale
                ix0 = int(x0)
                ix1 = min(src_size, int(x1) + (1 if x1 % 1 else 0))
                r = g = b = weight_sum = 0.0
                for sy in range(iy0, iy1):
                    wy = min(y1, sy + 1) - max(y0, sy)
                    if wy <= 0:
                        continue
                    base = sy * src_size * 3
                    for sx in range(ix0, ix1):
                        wx = min(x1, sx + 1) - max(x0, sx)
                        if wx <= 0:
                            continue
                        w = wx * wy
                        i = base + sx * 3
                        r += pixels[i] * w
                        g += pixels[i + 1] * w
                        b += pixels[i + 2] * w
                        weight_sum += w
                o = (y * dst_size + x) * 3
                out[o] = int(r / weight_sum + 0.5)
                out[o + 1] = int(g / weight_sum + 0.5)
                out[o + 2] = int(b / weight_sum + 0.5)
        return bytes(out)
    scale = src_size / dst_size
    for y in range(dst_size):
        fy = min(src_size - 1.0, max(0.0, (y + 0.5) * scale - 0.5))
        y0 = int(fy)
        y1 = min(src_size - 1, y0 + 1)
        ty = fy - y0
        for x in range(dst_size):
            fx = min(src_size - 1.0, max(0.0, (x + 0.5) * scale - 0.5))
            x0 = int(fx)
            x1 = min(src_size - 1, x0 + 1)
            tx = fx - x0
            o = (y * dst_size + x) * 3
            for channel in range(3):
                top = pixels[(y0 * src_size + x0) * 3 + channel] * (1 - tx) \
                    + pixels[(y0 * src_size + x1) * 3 + channel] * tx
                bottom = pixels[(y1 * src_size + x0) * 3 + channel] * (1 - tx) \
                    + pixels[(y1 * src_size + x1) * 3 + channel] * tx
                out[o + channel] = int(top * (1 - ty) + bottom * ty + 0.5)
    return bytes(out)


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
    app_dir = os.path.join(here, "..", "FileWorkshop")
    materialize_brand_assets(here, app_dir)
    source = os.path.join(app_dir, "Assets.xcassets",
                          "BrandLogo.imageset", "logo.png")
    if not os.path.isfile(source):
        raise SystemExit("شعار الهوية مفقود: %s" % source)
    width, height, pixels = decode_png(source)
    side, square = crop_square(width, height, pixels)
    print("source", source, width, "x", height)
    out = os.path.join(app_dir, "Assets.xcassets", "AppIcon.appiconset")
    os.makedirs(out, exist_ok=True)
    cache = {}
    for name, size in SLOTS.items():
        if size not in cache:
            cache[size] = resize_square(square, side, size)
        write_png(os.path.join(out, name), size, cache[size])
        print("wrote", name, size)
    for src, dst in LOOSE:
        shutil.copyfile(os.path.join(out, src), os.path.join(app_dir, dst))
        print("loose", dst)


if __name__ == "__main__":
    main()
