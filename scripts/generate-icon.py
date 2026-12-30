#!/usr/bin/env python3
"""أيقونة أصلية لتطبيق ورشة الملفات: مجلد مفتوح تخرج منه أوراق وأدوات.
تولّد كل مقاسات كتالوج الأصول بنفس أسماء Contents.json تمامًا،
إضافة إلى نسخ حرة في جذر التطبيق لأن بعض أدوات التوقيع تحذف Assets.car.
الاستخدام: python3 scripts/generate-icon.py
"""
import os
from PIL import Image, ImageDraw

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


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def render(size):
    ss = 4  # تنعيم الحواف برسم أكبر ثم تصغير
    n = size * ss
    img = Image.new("RGB", (n, n))
    d = ImageDraw.Draw(img, "RGBA")
    # خلفية متدرجة قطرية: أخضر زمردي غامق إلى سماوي
    top, bottom = (6, 78, 72), (8, 145, 178)
    for y in range(n):
        d.line([(0, y), (n, y)], fill=lerp(top, bottom, y / n))
    s = n / 1024.0

    def R(x0, y0, x1, y1, r, fill):
        d.rounded_rectangle([x0 * s, y0 * s, x1 * s, y1 * s], radius=r * s, fill=fill)

    # هالة ضوئية خلف المجلد
    d.ellipse([170 * s, 150 * s, 854 * s, 830 * s], fill=(255, 255, 255, 26))
    # ورقة خلفية مائلة يمينًا
    sheet = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    sd = ImageDraw.Draw(sheet)
    sd.rounded_rectangle([470 * s, 215 * s, 790 * s, 640 * s], radius=34 * s, fill=(224, 242, 254, 255))
    for i, w in enumerate([230, 260, 190]):
        y = 320 + i * 78
        sd.rounded_rectangle([530 * s, y * s, (530 + w) * s, (y + 30) * s], radius=12 * s, fill=(56, 150, 190, 255))
    sheet = sheet.rotate(-9, resample=Image.BICUBIC, center=(630 * s, 430 * s))
    img.paste(sheet, (0, 0), sheet)
    d = ImageDraw.Draw(img, "RGBA")
    # ورقة أمامية بيضاء
    sheet2 = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    sd2 = ImageDraw.Draw(sheet2)
    sd2.rounded_rectangle([255 * s, 240 * s, 610 * s, 670 * s], radius=34 * s, fill=(255, 255, 255, 255))
    sd2.rounded_rectangle([320 * s, 330 * s, 545 * s, 372 * s], radius=16 * s, fill=(16, 150, 130, 255))
    for i, w in enumerate([225, 180, 205]):
        y = 430 + i * 72
        sd2.rounded_rectangle([320 * s, y * s, (320 + w) * s, (y + 28) * s], radius=11 * s, fill=(148, 184, 196, 255))
    sheet2 = sheet2.rotate(6, resample=Image.BICUBIC, center=(430 * s, 460 * s))
    img.paste(sheet2, (0, 0), sheet2)
    d = ImageDraw.Draw(img, "RGBA")
    # جسم المجلد الأمامي
    R(150, 520, 874, 850, 56, (245, 176, 65, 255))
    R(150, 520, 874, 610, 56, (252, 199, 102, 255))
    d.rectangle([150 * s, 580 * s, 874 * s, 640 * s], fill=(252, 199, 102, 255))
    # لسان المجلد
    R(150, 470, 470, 560, 40, (217, 138, 33, 255))
    # شريط سفلي أغمق للعمق
    R(150, 770, 874, 850, 56, (222, 146, 40, 255))
    d.rectangle([150 * s, 770 * s, 874 * s, 812 * s], fill=(222, 146, 40, 255))
    # مفتاح ربط دائري الشعار فوق المجلد
    cx, cy, rad = 700, 700, 118
    d.ellipse([(cx - rad) * s, (cy - rad) * s, (cx + rad) * s, (cy + rad) * s], fill=(255, 255, 255, 255))
    d.ellipse([(cx - rad + 16) * s, (cy - rad + 16) * s, (cx + rad - 16) * s, (cy + rad - 16) * s],
              fill=(13, 122, 110, 255))
    # علامة صح عريضة داخل الدائرة
    d.line([(cx - 52) * s, cy * s, (cx - 14) * s, (cy + 42) * s], fill=(255, 255, 255, 255), width=int(34 * s))
    d.line([(cx - 14) * s, (cy + 42) * s, (cx + 58) * s, (cy - 46) * s], fill=(255, 255, 255, 255), width=int(34 * s))
    for px, py in [(cx - 52, cy), (cx - 14, cy + 42), (cx + 58, cy - 46)]:
        d.ellipse([(px - 17) * s, (py - 17) * s, (px + 17) * s, (py + 17) * s], fill=(255, 255, 255, 255))
    # لمعة علوية خفيفة
    d.polygon([(0, 0), (n * 0.72, 0), (0, n * 0.5)], fill=(255, 255, 255, 22))
    return img.resize((size, size), Image.LANCZOS)


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    out = os.path.join(here, "..", "FileWorkshop", "Assets.xcassets", "AppIcon.appiconset")
    os.makedirs(out, exist_ok=True)
    cache = {}
    for name, size in SLOTS.items():
        if size not in cache:
            cache[size] = render(size)
        cache[size].save(os.path.join(out, name))
        print("wrote", name, size)
    import shutil
    app_dir = os.path.join(here, "..", "FileWorkshop")
    for src, dst in [("icon-60@2x.png", "AppIcon60x60@2x.png"),
                     ("icon-60@3x.png", "AppIcon60x60@3x.png"),
                     ("icon-76@2x-ipad.png", "AppIcon76x76@2x~ipad.png"),
                     ("icon-83.5@2x-ipad.png", "AppIcon83.5x83.5@2x~ipad.png")]:
        shutil.copyfile(os.path.join(out, src), os.path.join(app_dir, dst))
        print("loose", dst)


if __name__ == "__main__":
    main()
