# -*- coding: utf-8 -*-
"""الصور: تحويل ومقاس وضغط وقص وفلاتر ونص وعلامة ودمج وأيقونات."""
import os, io, math
from pathlib import Path
from PIL import Image, ImageOps, ImageFilter, ImageEnhance, ImageDraw, ImageFont
from .common import out_path, result, require_file, human_size, font_path, shape, find_tesseract

PRESETS = {"واتساب": (1600, 1600), "انستقرام-مربع": (1080, 1080), "انستقرام-طولي": (1080, 1350),
           "يوتيوب-مصغرة": (1280, 720), "خلفية-جوال": (1170, 2532), "طباعة": (2480, 3508)}

def _open(file):
    img = Image.open(require_file(file))
    img.load()
    return ImageOps.exif_transpose(img)

def _save(img, out_dir, name, quality=90):
    p = out_path(out_dir, name)
    ext = p.suffix.lower()
    if ext in (".jpg", ".jpeg"):
        img.convert("RGB").save(p, quality=int(quality))
    elif ext == ".webp":
        img.save(p, quality=int(quality))
    elif ext == ".gif":
        img.convert("P", palette=Image.ADAPTIVE).save(p)
    else:
        img.save(p)
    return p

def convert(files, out_dir, fmt="jpg", quality=90):
    outs = []
    for f in files:
        img = _open(f)
        outs.append(_save(img, out_dir, Path(f).stem + "." + fmt, quality))
    return result(outs, f"تم تحويل {len(outs)} صورة")

def resize(files, out_dir, width=0, height=0, percent=0):
    outs = []
    for f in files:
        img = _open(f)
        if percent:
            w, h = int(img.width * percent / 100), int(img.height * percent / 100)
        elif width and height:
            w, h = int(width), int(height)
        elif width:
            w = int(width); h = int(img.height * w / img.width)
        elif height:
            h = int(height); w = int(img.width * h / img.height)
        else:
            raise ValueError("حدد العرض أو الارتفاع أو النسبة")
        outs.append(_save(img.resize((max(1, w), max(1, h)), Image.LANCZOS),
                          out_dir, Path(f).stem + "-مقاس" + Path(f).suffix))
    return result(outs, f"تم تغيير مقاس {len(outs)} صورة")

def resize_preset(files, out_dir, preset="واتساب"):
    w, h = PRESETS[preset]; outs = []
    for f in files:
        img = _open(f)
        img.thumbnail((w, h), Image.LANCZOS)
        outs.append(_save(img, out_dir, Path(f).stem + "-" + preset + ".jpg"))
    return result(outs, f"تم تجهيز {len(outs)} صورة بمقاس {preset}")

def compress_quality(files, out_dir, quality=70, max_width=0):
    outs = []; before = after = 0
    for f in files:
        before += os.path.getsize(f)
        img = _open(f)
        if max_width and img.width > int(max_width):
            img = img.resize((int(max_width), int(img.height * int(max_width) / img.width)), Image.LANCZOS)
        p = _save(img, out_dir, Path(f).stem + "-مضغوطة.jpg", quality)
        after += os.path.getsize(p); outs.append(p)
    return result(outs, f"الحجم قبل {human_size(before)} وبعد {human_size(after)}")

def compress_target(file, out_dir, target_kb=500):
    img = _open(file).convert("RGB")
    limit = int(target_kb) * 1024
    for scale in [1.0, 0.85, 0.7, 0.55, 0.4, 0.3]:
        work = img.resize((int(img.width * scale), int(img.height * scale)), Image.LANCZOS) if scale < 1 else img
        for q in [88, 76, 64, 52, 40, 30]:
            buf = io.BytesIO(); work.save(buf, "JPEG", quality=q)
            if buf.tell() <= limit:
                p = out_path(out_dir, Path(file).stem + "-بحجم-مطلوب.jpg")
                p.write_bytes(buf.getvalue())
                return result([p], f"تم الضغط إلى {human_size(buf.tell())}")
    buf = io.BytesIO(); work.save(buf, "JPEG", quality=22)
    p = out_path(out_dir, Path(file).stem + "-بحجم-مطلوب.jpg"); p.write_bytes(buf.getvalue())
    return result([p], f"أصغر حجم ممكن {human_size(buf.tell())} ولم يبلغ الهدف")

def crop(files, out_dir, left=0, top=0, right=0, bottom=0, ratio=""):
    outs = []
    for f in files:
        img = _open(f)
        if ratio:
            rw, rh = [float(x) for x in ratio.split(":")]
            target = rw / rh; cur = img.width / img.height
            if cur > target:
                w = int(img.height * target); x = (img.width - w) // 2
                box = (x, 0, x + w, img.height)
            else:
                h = int(img.width / target); y = (img.height - h) // 2
                box = (0, y, img.width, y + h)
        else:
            box = (int(left), int(top), img.width - int(right), img.height - int(bottom))
            if box[2] <= box[0] or box[3] <= box[1]:
                raise ValueError("قيم القص غير صحيحة")
        outs.append(_save(img.crop(box), out_dir, Path(f).stem + "-مقصوصة" + Path(f).suffix))
    return result(outs, f"تم قص {len(outs)} صورة")

def rotate_flip(files, out_dir, angle=90, flip="none"):
    outs = []
    for f in files:
        img = _open(f)
        if angle:
            img = img.rotate(-int(angle), expand=True)
        if flip == "horizontal":
            img = ImageOps.mirror(img)
        elif flip == "vertical":
            img = ImageOps.flip(img)
        outs.append(_save(img, out_dir, Path(f).stem + "-مدورة" + Path(f).suffix))
    return result(outs, f"تم تدوير {len(outs)} صورة")

def apply_filter(files, out_dir, kind="gray", amount=50):
    outs = []; a = max(0, min(100, int(amount))) / 50.0
    for f in files:
        img = _open(f).convert("RGB")
        if kind == "gray":
            img = ImageOps.grayscale(img).convert("RGB")
        elif kind == "sepia":
            gray = ImageOps.grayscale(img)
            img = Image.merge("RGB", (gray.point(lambda v: min(255, int(v * 1.07))),
                                      gray.point(lambda v: int(v * 0.85)),
                                      gray.point(lambda v: int(v * 0.62))))
        elif kind == "invert":
            img = ImageOps.invert(img)
        elif kind == "sharpen":
            img = img.filter(ImageFilter.UnsharpMask(radius=2, percent=int(120 * a)))
        elif kind == "blur":
            img = img.filter(ImageFilter.GaussianBlur(radius=2 * a))
        elif kind == "contrast":
            img = ImageEnhance.Contrast(img).enhance(a)
        elif kind == "brightness":
            img = ImageEnhance.Brightness(img).enhance(a)
        elif kind == "saturation":
            img = ImageEnhance.Color(img).enhance(a)
        elif kind == "autocontrast":
            img = ImageOps.autocontrast(img)
        outs.append(_save(img, out_dir, Path(f).stem + "-فلتر.jpg"))
    return result(outs, f"تم تطبيق الفلتر على {len(outs)} صورة")

def _font(size):
    fp = font_path()
    return ImageFont.truetype(fp, int(size)) if fp else ImageFont.load_default()

def add_text(file, out_dir, text="نص", size=48, position="bottom", color="#ffffff"):
    img = _open(file).convert("RGB"); draw = ImageDraw.Draw(img)
    shown = shape(text); font = _font(size)
    bbox = draw.textbbox((0, 0), shown, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    x = (img.width - tw) / 2
    y = {"top": 24, "center": (img.height - th) / 2}.get(position, img.height - th - 36)
    draw.rectangle([x - 14, y - 8, x + tw + 14, y + th + 14], fill=(0, 0, 0))
    draw.text((x, y), shown, font=font, fill=color)
    p = _save(img, out_dir, Path(file).stem + "-مع-نص.jpg")
    return result([p], "تمت إضافة النص")

def watermark(file, out_dir, text="علامة", opacity=90, size=40):
    img = _open(file).convert("RGBA")
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer); shown = shape(text); font = _font(size)
    bbox = draw.textbbox((0, 0), shown, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    alpha = max(10, min(255, int(opacity)))
    for y in range(0, img.height, max(120, th * 4)):
        for x in range(0, img.width, max(200, tw + 120)):
            draw.text((x, y), shown, font=font, fill=(255, 255, 255, alpha))
    out = Image.alpha_composite(img, layer).convert("RGB")
    p = _save(out, out_dir, Path(file).stem + "-علامة.jpg")
    return result([p], "تمت إضافة العلامة المائية")

def collage(files, out_dir, layout="grid", columns=3, gap=8, background="#ffffff"):
    if len(files) < 2:
        raise ValueError("اختر صورتين على الأقل")
    imgs = [_open(f).convert("RGB") for f in files]
    g = int(gap)
    if layout == "horizontal":
        h = min(i.height for i in imgs)
        imgs = [i.resize((int(i.width * h / i.height), h), Image.LANCZOS) for i in imgs]
        canvas = Image.new("RGB", (sum(i.width for i in imgs) + g * (len(imgs) + 1), h + 2 * g), background)
        x = g
        for i in imgs:
            canvas.paste(i, (x, g)); x += i.width + g
    elif layout == "vertical":
        w = min(i.width for i in imgs)
        imgs = [i.resize((w, int(i.height * w / i.width)), Image.LANCZOS) for i in imgs]
        canvas = Image.new("RGB", (w + 2 * g, sum(i.height for i in imgs) + g * (len(imgs) + 1)), background)
        y = g
        for i in imgs:
            canvas.paste(i, (g, y)); y += i.height + g
    else:
        cols = max(1, int(columns)); rows = math.ceil(len(imgs) / cols)
        cell = 480
        canvas = Image.new("RGB", (cols * cell + g * (cols + 1), rows * cell + g * (rows + 1)), background)
        for idx, i in enumerate(imgs):
            thumb = ImageOps.fit(i, (cell, cell), Image.LANCZOS)
            canvas.paste(thumb, (g + (idx % cols) * (cell + g), g + (idx // cols) * (cell + g)))
    p = _save(canvas, out_dir, "دمج-صور.jpg")
    return result([p], f"تم دمج {len(imgs)} صورة")

def exif_read(file, out_dir):
    img = Image.open(require_file(file))
    lines = [f"المقاس: {img.width} في {img.height}", f"الصيغة: {img.format}", f"النمط: {img.mode}"]
    try:
        exif = img.getexif()
        for k, v in exif.items():
            lines.append(f"{k}: {v}")
        if not exif:
            lines.append("لا توجد بيانات وصفية")
    except Exception:
        lines.append("لا توجد بيانات وصفية")
    p = out_path(out_dir, "بيانات-الصورة.txt")
    p.write_text("\n".join(lines), encoding="utf-8")
    return result([p], "\n".join(lines[:10]))

def exif_remove(files, out_dir):
    outs = []
    for f in files:
        img = _open(f)
        clean = Image.new(img.mode, img.size)
        clean.putdata(list(img.getdata()))
        outs.append(_save(clean, out_dir, Path(f).stem + "-بدون-بيانات" + Path(f).suffix))
    return result(outs, f"تمت إزالة البيانات من {len(outs)} صورة")

def frame(files, out_dir, thickness=30, color="#222222", rounded=False):
    outs = []
    for f in files:
        img = _open(f).convert("RGB")
        t = int(thickness)
        canvas = Image.new("RGB", (img.width + 2 * t, img.height + 2 * t), color)
        canvas.paste(img, (t, t))
        if rounded:
            mask = Image.new("L", canvas.size, 0)
            ImageDraw.Draw(mask).rounded_rectangle([0, 0, canvas.width, canvas.height], radius=60, fill=255)
            canvas.putalpha(mask)
            outs.append(_save(canvas, out_dir, Path(f).stem + "-إطار.png"))
        else:
            outs.append(_save(canvas, out_dir, Path(f).stem + "-إطار.jpg"))
    return result(outs, f"تمت إضافة إطار إلى {len(outs)} صورة")

def make_ico(file, out_dir):
    img = _open(file).convert("RGBA")
    sizes = [(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)]
    p = out_path(out_dir, Path(file).stem + ".ico")
    img.save(p, format="ICO", sizes=sizes)
    return result([p], "تم إنشاء أيقونة بعدة مقاسات")

def image_info(files, out_dir):
    lines = []
    for f in files:
        img = Image.open(require_file(f))
        lines.append(f"{Path(f).name}: {img.width} في {img.height} - {img.format} - {human_size(os.path.getsize(f))}")
    p = out_path(out_dir, "معلومات-الصور.txt")
    p.write_text("\n".join(lines), encoding="utf-8")
    return result([p], "\n".join(lines[:10]))

def ocr_image(file, out_dir, lang="ara+eng"):
    import subprocess
    tesseract = find_tesseract()
    if not tesseract:
        raise RuntimeError("محرك التعرف على النص غير متوفر على هذا الجهاز")
    proc = subprocess.run([tesseract, str(require_file(file)), "stdout", "-l", lang], capture_output=True)
    text = proc.stdout.decode("utf-8", "replace")
    p = out_path(out_dir, "نص-الصورة.txt"); p.write_text(text, encoding="utf-8")
    return result([p], text[:300] or "لم يتم العثور على نص")
