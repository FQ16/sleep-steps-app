# -*- coding: utf-8 -*-
"""عمليات جاهزة الإعداد: صور ومستندات وأرشيف وملفات ووسائط وقوالب.

كل عملية هنا حقيقية وتستقبل إعدادًا جاهزًا محددًا من سجل الأدوات،
بحيث تكون كل أداة في الكتالوج ضغطة واحدة بنتيجة مختلفة أو مهيأة
لاستخدام مختلف، دون أن يكتب المستخدم المعلمات بنفسه.
"""
import csv, datetime, html, io, json, math, os, re, shutil, subprocess
from pathlib import Path

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageOps

from .common import out_path, result, require_file, human_size, find_ffmpeg, shape, font_path
from . import image_tools as img_tools
from . import pdf_tools as pdf
from . import archive_tools as arc
from . import file_tools as fil

# ------------------------------------------------------------------- الصور
def _open_img(file):
    im = Image.open(require_file(file))
    im.load()
    return ImageOps.exif_transpose(im)

def _save_img(im, out_dir, stem, fmt, quality=90):
    ext = "." + fmt.lower().lstrip(".")
    p = out_path(out_dir, stem + ext)
    fmt_u = {"JPG": "JPEG", "TIF": "TIFF"}.get(fmt.upper(), fmt.upper())
    work = im
    if fmt_u == "JPEG":
        work = im.convert("RGB")
        work.save(p, "JPEG", quality=int(quality))
    elif fmt_u == "WEBP":
        work.save(p, "WEBP", quality=int(quality))
    elif fmt_u == "GIF":
        im.convert("P", palette=Image.ADAPTIVE).save(p, "GIF")
    elif fmt_u == "ICO":
        im.convert("RGBA").save(p, "ICO",
                                sizes=[(16, 16), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    elif fmt_u == "BMP":
        im.convert("RGB").save(p, "BMP")
    else:
        work.save(p, fmt_u)
    return p

def image_convert_preset(files, out_dir, fmt="jpg", quality=90, slug="converted"):
    outs = []
    for f in files:
        outs.append(_save_img(_open_img(f), out_dir, Path(f).stem + "-" + slug, fmt, quality))
    return result(outs, f"تم تحويل {len(outs)} صورة")

def image_resize_exact(files, out_dir, width=1080, height=1080, mode="fit", fmt="jpg", slug="sized"):
    outs = []
    for f in files:
        im = _open_img(f)
        if mode == "crop":
            work = ImageOps.fit(im, (int(width), int(height)), Image.LANCZOS)
        elif mode == "pad":
            work = ImageOps.pad(im.convert("RGB"), (int(width), int(height)),
                                color=(255, 255, 255), method=Image.LANCZOS)
        elif mode == "stretch":
            work = im.resize((int(width), int(height)), Image.LANCZOS)
        else:  # fit inside, keep ratio
            work = im.copy()
            work.thumbnail((int(width), int(height)), Image.LANCZOS)
        outs.append(_save_img(work, out_dir, Path(f).stem + "-" + slug, fmt))
    return result(outs, f"تم تجهيز {len(outs)} صورة بمقاس {width} في {height}")

def image_scale_percent(files, out_dir, percent=50, slug="scaled"):
    outs = []
    for f in files:
        im = _open_img(f)
        w = max(1, int(im.width * percent / 100)); h = max(1, int(im.height * percent / 100))
        outs.append(_save_img(im.resize((w, h), Image.LANCZOS), out_dir,
                              Path(f).stem + "-" + slug, Path(f).suffix.lstrip(".") or "jpg"))
    return result(outs, f"تم تصغير أو تكبير {len(outs)} صورة إلى {percent} بالمئة")

def image_width_preset(files, out_dir, width=1024, slug="width"):
    outs = []
    for f in files:
        im = _open_img(f)
        h = max(1, int(im.height * width / im.width))
        outs.append(_save_img(im.resize((int(width), h), Image.LANCZOS), out_dir,
                              Path(f).stem + "-" + slug, "jpg"))
    return result(outs, f"تم ضبط عرض {len(outs)} صورة إلى {width}")

def image_height_preset(files, out_dir, height=1024, slug="height"):
    outs = []
    for f in files:
        im = _open_img(f)
        w = max(1, int(im.width * height / im.height))
        outs.append(_save_img(im.resize((w, int(height)), Image.LANCZOS), out_dir,
                              Path(f).stem + "-" + slug, "jpg"))
    return result(outs, f"تم ضبط ارتفاع {len(outs)} صورة إلى {height}")

def image_filter_preset(files, out_dir, kind="gray", amount=50, slug="filter"):
    outs = []
    a = max(0, min(100, int(amount))) / 50.0
    for f in files:
        im = _open_img(f).convert("RGB")
        if kind in ("gray", "sepia", "invert", "sharpen", "blur", "contrast",
                    "brightness", "saturation", "autocontrast"):
            r = img_tools.apply_filter([f], out_dir, kind=kind, amount=amount)
            outs.extend(r["outputs"]); continue
        if kind == "posterize":
            bits = max(1, min(8, int(amount) // 12 or 1))
            im = ImageOps.posterize(im, bits)
        elif kind == "solarize":
            im = ImageOps.solarize(im, threshold=int(amount) * 255 // 100)
        elif kind == "equalize":
            im = ImageOps.equalize(im)
        elif kind == "edge":
            im = im.filter(ImageFilter.FIND_EDGES)
        elif kind == "emboss":
            im = im.filter(ImageFilter.EMBOSS)
        elif kind == "contour":
            im = im.filter(ImageFilter.CONTOUR)
        elif kind == "detail":
            im = im.filter(ImageFilter.DETAIL)
        elif kind == "smooth":
            im = im.filter(ImageFilter.SMOOTH_MORE)
        elif kind == "median":
            im = im.filter(ImageFilter.MedianFilter(size=3 if amount < 60 else 5))
        elif kind == "min_filter":
            im = im.filter(ImageFilter.MinFilter(size=3))
        elif kind == "max_filter":
            im = im.filter(ImageFilter.MaxFilter(size=3))
        elif kind == "warm":
            r, g, b = im.split()
            im = Image.merge("RGB", (r.point(lambda v: min(255, int(v * (1 + 0.15 * a)))),
                                     g, b.point(lambda v: int(v * (1 - 0.12 * a)))))
        elif kind == "cool":
            r, g, b = im.split()
            im = Image.merge("RGB", (r.point(lambda v: int(v * (1 - 0.12 * a))),
                                     g, b.point(lambda v: min(255, int(v * (1 + 0.15 * a))))))
        elif kind == "vignette":
            mask = Image.new("L", im.size, 0)
            draw = ImageDraw.Draw(mask)
            draw.ellipse([-im.width * 0.25, -im.height * 0.25,
                          im.width * 1.25, im.height * 1.25], fill=255)
            mask = mask.filter(ImageFilter.GaussianBlur(radius=max(10, im.width // 8)))
            dark = ImageEnhance.Brightness(im).enhance(1 - 0.45 * a)
            im = Image.composite(im, dark, mask)
        elif kind == "bw_threshold":
            im = ImageOps.grayscale(im).point(lambda v: 255 if v > int(amount) * 255 // 100 else 0).convert("RGB")
        elif kind == "channel_red":
            r, g, b = im.split(); im = Image.merge("RGB", (r, Image.new("L", im.size), Image.new("L", im.size)))
        elif kind == "channel_green":
            r, g, b = im.split(); im = Image.merge("RGB", (Image.new("L", im.size), g, Image.new("L", im.size)))
        elif kind == "channel_blue":
            r, g, b = im.split(); im = Image.merge("RGB", (Image.new("L", im.size), Image.new("L", im.size), b))
        elif kind == "duotone":
            gray = ImageOps.grayscale(im)
            im = ImageOps.colorize(gray, black=(20, 24, 60), white=(240, 220, 180))
        elif kind == "fade":
            im = Image.blend(im, Image.new("RGB", im.size, (240, 240, 240)), 0.18 * a)
        elif kind == "gamma":
            gamma = 0.5 + a
            lut = [min(255, int((i / 255) ** gamma * 255)) for i in range(256)]
            im = im.point(lut * 3)
        else:
            raise ValueError("فلتر غير معروف")
        outs.append(_save_img(im, out_dir, Path(f).stem + "-" + slug, "jpg"))
    return result(outs, f"تم تطبيق الفلتر على {len(outs)} صورة")

def image_rotate_preset(files, out_dir, angle=90, flip="none", slug="rotated"):
    return img_tools.rotate_flip(files, out_dir, angle=angle, flip=flip)

def image_crop_ratio(files, out_dir, ratio_w=16, ratio_h=9, anchor="center", slug="crop"):
    outs = []
    for f in files:
        im = _open_img(f)
        target = ratio_w / ratio_h
        cur = im.width / im.height
        if cur > target:
            w = int(im.height * target); h = im.height
        else:
            w = im.width; h = int(im.width / target)
        x_map = {"left": 0, "center": (im.width - w) // 2, "right": im.width - w}
        y_map = {"top": 0, "center": (im.height - h) // 2, "bottom": im.height - h}
        ax = "left" if "left" in anchor else "right" if "right" in anchor else "center"
        ay = "top" if "top" in anchor else "bottom" if "bottom" in anchor else "center"
        x, y = x_map[ax], y_map[ay]
        outs.append(_save_img(im.crop((x, y, x + w, y + h)), out_dir,
                              Path(f).stem + "-" + slug, "jpg"))
    return result(outs, f"تم قص {len(outs)} صورة بالنسبة المطلوبة")

def image_frame_preset(files, out_dir, thickness=30, color="#222222", rounded=False, slug="frame"):
    return img_tools.frame(files, out_dir, thickness=thickness, color=color, rounded=rounded)

def image_text_preset(file, out_dir, text="نص", size=48, position="bottom", color="#ffffff", slug="text"):
    return img_tools.add_text(file, out_dir, text=text, size=size, position=position, color=color)

def image_watermark_preset(file, out_dir, text="علامة", opacity=90, size=40, slug="watermark"):
    return img_tools.watermark(file, out_dir, text=text, opacity=opacity, size=size)

def image_collage_preset(files, out_dir, layout="grid", columns=3, gap=8, background="#ffffff", slug="collage"):
    return img_tools.collage(files, out_dir, layout=layout, columns=columns, gap=gap, background=background)

def image_compress_preset(files, out_dir, quality=70, max_width=0, slug="compressed"):
    return img_tools.compress_quality(files, out_dir, quality=quality, max_width=max_width)

def image_target_preset(file, out_dir, target_kb=500, slug="target"):
    return img_tools.compress_target(file, out_dir, target_kb=target_kb)

def image_dpi_preset(files, out_dir, dpi=300, slug="dpi"):
    outs = []
    for f in files:
        im = _open_img(f).convert("RGB")
        p = out_path(out_dir, Path(f).stem + "-" + slug + ".jpg")
        im.save(p, "JPEG", quality=95, dpi=(int(dpi), int(dpi)))
        outs.append(p)
    return result(outs, f"تم ضبط دقة الطباعة إلى {dpi} نقطة لكل بوصة")

def image_remove_bg(file, out_dir, mode="corner", tolerance=30, slug="no-bg"):
    """إزالة خلفية بلون موحد: من لون الزوايا أو الأبيض أو الأسود."""
    im = _open_img(file).convert("RGBA")
    w, h = im.size
    px = im.load()
    if mode == "white":
        target = (255, 255, 255)
    elif mode == "black":
        target = (0, 0, 0)
    else:
        corners = [px[0, 0], px[w - 1, 0], px[0, h - 1], px[w - 1, h - 1]]
        target = tuple(sum(c[i] for c in corners) // 4 for i in range(3))
    tol = int(tolerance)
    data = []
    removed = 0
    for r, g, b, a in im.getdata():
        dist = max(abs(r - target[0]), abs(g - target[1]), abs(b - target[2]))
        if dist <= tol:
            data.append((r, g, b, 0)); removed += 1
        elif dist <= tol * 2:
            alpha = int(255 * (dist - tol) / max(1, tol))
            data.append((r, g, b, alpha))
        else:
            data.append((r, g, b, a))
    im.putdata(data)
    p = out_path(out_dir, Path(file).stem + "-" + slug + ".png")
    im.save(p, "PNG")
    pct = removed * 100 // max(1, w * h)
    return result([p], f"أزيلت الخلفية الموحدة من نحو {pct} بالمئة من الصورة",
                  {"removed_percent": pct})

def image_enhance_scan_preset(files, out_dir, mode="contrast", slug="scan"):
    outs = []
    for f in files:
        im = _open_img(f).convert("RGB")
        if mode == "contrast":
            im = ImageOps.autocontrast(im)
            im = ImageEnhance.Sharpness(im).enhance(1.6)
        elif mode == "gray":
            im = ImageOps.grayscale(im).convert("RGB")
            im = ImageOps.autocontrast(im)
        elif mode == "bw":
            im = ImageOps.grayscale(im).point(lambda v: 255 if v > 170 else 0).convert("RGB")
        elif mode == "brighten":
            im = ImageEnhance.Brightness(im).enhance(1.25)
            im = ImageOps.autocontrast(im)
        elif mode == "denoise":
            im = im.filter(ImageFilter.MedianFilter(size=3))
            im = ImageEnhance.Sharpness(im).enhance(1.4)
        outs.append(_save_img(im, out_dir, Path(f).stem + "-" + slug, "jpg", 92))
    return result(outs, f"تم تحسين {len(outs)} صورة ممسوحة")

def image_split_grid(file, out_dir, rows=2, cols=2, slug="part"):
    im = _open_img(file)
    outs = []
    cw, ch = im.width // cols, im.height // rows
    for r in range(rows):
        for c in range(cols):
            box = (c * cw, r * ch, (c + 1) * cw if c < cols - 1 else im.width,
                   (r + 1) * ch if r < rows - 1 else im.height)
            outs.append(_save_img(im.crop(box), out_dir, f"{Path(file).stem}-{slug}-{r+1}-{c+1}", "jpg"))
    return result(outs, f"قسمت الصورة إلى {len(outs)} جزء")

def image_border_crop(files, out_dir, percent=5, slug="trim"):
    outs = []
    for f in files:
        im = _open_img(f)
        x = int(im.width * percent / 100); y = int(im.height * percent / 100)
        outs.append(_save_img(im.crop((x, y, im.width - x, im.height - y)), out_dir,
                              Path(f).stem + "-" + slug, "jpg"))
    return result(outs, f"قصت حواف {len(outs)} صورة بنسبة {percent} بالمئة")

# --------------------------------------------------------------- المستندات
PAGE_SIZES_EXTRA = {
    "A0": (2384, 3370), "A1": (1684, 2384), "A2": (1191, 1684), "A3": (842, 1191),
    "A4": (595, 842), "A5": (420, 595), "A6": (298, 420), "A7": (210, 298),
    "B4": (709, 1001), "B5": (499, 709), "Letter": (612, 792), "Legal": (612, 1008),
    "Tabloid": (792, 1224), "Executive": (522, 756), "Foolscap": (612, 936),
    "Square": (595, 595), "Slide16x9": (960, 540), "Slide4x3": (720, 540),
}

def pdf_resize_preset(file, out_dir, page_size="A4", slug="resized"):
    import pymupdf
    if page_size in pdf.PAGE_SIZES:
        return pdf.resize_pages(file, out_dir, page_size=page_size)
    doc = pdf._open(file)
    w, h = PAGE_SIZES_EXTRA[page_size]
    new = pymupdf.open()
    for page in doc:
        np = new.new_page(width=w, height=h)
        np.show_pdf_page(np.rect, doc, page.number)
    p = pdf._save(new, out_dir, "مقاس-" + slug + ".pdf")
    doc.close()
    return result([p], "تم تغيير مقاس الصفحات")

def pdf_images_preset(files, out_dir, page_size="A4", fit="contain", slug="images"):
    if page_size in pdf.PAGE_SIZES:
        return pdf.images_to_pdf(files, out_dir, page_size=page_size, fit=fit)
    import pymupdf
    w, h = PAGE_SIZES_EXTRA[page_size]
    doc = pymupdf.open()
    for f in files:
        require_file(f)
        page = doc.new_page(width=w, height=h)
        if fit == "full":
            rect = page.rect
        else:
            im = Image.open(f)
            scale = min((w - 40) / im.width, (h - 40) / im.height)
            iw, ih = im.width * scale, im.height * scale
            rect = pymupdf.Rect((w - iw) / 2, (h - ih) / 2, (w + iw) / 2, (h + ih) / 2)
        page.insert_image(rect, filename=str(f))
    p = pdf._save(doc, out_dir, "صور-" + slug + ".pdf")
    return result([p], f"تم إنشاء مستند من {len(files)} صورة")

def pdf_scope_pages(file, scope):
    import pymupdf
    doc = pymupdf.open(str(require_file(file)))
    n = len(doc); doc.close()
    if scope == "all":
        return list(range(n))
    if scope == "odd":
        return list(range(0, n, 2))
    if scope == "even":
        return list(range(1, n, 2))
    if scope == "first":
        return [0]
    if scope == "last":
        return [n - 1]
    if scope == "first_half":
        return list(range(max(1, n // 2)))
    if scope == "second_half":
        return list(range(n // 2, n))
    return list(range(n))

def pdf_extract_scope(file, out_dir, scope="odd", slug="pages"):
    import pymupdf
    pages = pdf_scope_pages(file, scope)
    if not pages:
        raise ValueError("لا توجد صفحات مطابقة")
    doc = pdf._open(file)
    new = pymupdf.open()
    for i in pages:
        new.insert_pdf(doc, from_page=i, to_page=i)
    p = pdf._save(new, out_dir, "صفحات-" + slug + ".pdf")
    doc.close()
    return result([p], f"تم استخراج {len(pages)} صفحة")

def pdf_delete_scope(file, out_dir, scope="even", slug="deleted"):
    import pymupdf
    pages = set(pdf_scope_pages(file, scope))
    doc = pdf._open(file)
    keep = [i for i in range(len(doc)) if i not in pages]
    if not keep:
        doc.close()
        raise ValueError("لا يمكن حذف كل الصفحات")
    new = pymupdf.open()
    for i in keep:
        new.insert_pdf(doc, from_page=i, to_page=i)
    p = pdf._save(new, out_dir, "بعد-الحذف-" + slug + ".pdf")
    doc.close()
    return result([p], f"حذفت {len(pages)} صفحة وبقي {len(keep)}")

def pdf_rotate_scope(file, out_dir, angle=90, scope="all", slug="rotated"):
    doc = pdf._open(file)
    pages = set(pdf_scope_pages(file, scope))
    for i, page in enumerate(doc):
        if i in pages:
            page.set_rotation((page.rotation + int(angle)) % 360)
    p = pdf._save(doc, out_dir, "مدور-" + slug + ".pdf")
    return result([p], f"دورت {len(pages)} صفحة")

def pdf_split_every(file, out_dir, every=2, slug="part"):
    import pymupdf
    doc = pdf._open(file)
    outs = []
    for start in range(0, len(doc), int(every)):
        new = pymupdf.open()
        new.insert_pdf(doc, from_page=start, to_page=min(len(doc) - 1, start + int(every) - 1))
        outs.append(pdf._save(new, out_dir, f"{slug}-{start // int(every) + 1}.pdf"))
    doc.close()
    return result(outs, f"قسم المستند إلى {len(outs)} ملف")

def pdf_watermark_preset(file, out_dir, text="نسخة", size=48, position="center", slug="watermark"):
    return pdf.watermark_text(file, out_dir, text=text, size=size, position=position)

def pdf_numbers_preset(file, out_dir, start=1, position="bottom", fmt="plain", slug="numbers"):
    return pdf.page_numbers(file, out_dir, start=start, position=position, fmt=fmt)

def pdf_header_footer_preset(file, out_dir, header="", footer="", slug="hf"):
    return pdf.header_footer(file, out_dir, header=header, footer=footer)

def pdf_stamp_preset(file, out_dir, text="تم الاستلام", with_date=True, slug="stamp"):
    return pdf.stamp(file, out_dir, text=text, with_date=with_date)

def pdf_blank_preset(file, out_dir, count=1, position="end", slug="blank"):
    return pdf.add_blank_pages(file, out_dir, count=count, position=position)

def pdf_crop_preset(file, out_dir, margin=36, slug="crop"):
    return pdf.crop_margins(file, out_dir, margin=margin)

def pdf_compress_preset(file, out_dir, level="medium", slug="compressed"):
    return pdf.compress(file, out_dir, level=level)

def pdf_target_preset(file, out_dir, target_mb=5.0, slug="target"):
    return pdf.compress_to_target(file, out_dir, target_mb=target_mb)

def pdf_to_images_preset(file, out_dir, fmt="jpg", dpi=150, slug="pages"):
    return pdf.to_images(file, out_dir, fmt=fmt, dpi=dpi)

def pdf_protect_preset(file, out_dir, password="", allow_print=True, allow_copy=False, slug="protected"):
    if not password:
        raise ValueError("اكتب كلمة مرور الحماية")
    return pdf.protect(file, out_dir, user_password=password, owner_password="",
                       allow_print=allow_print, allow_copy=allow_copy)

def pdf_shape_preset(file, out_dir, shape_kind="rect", position="center", size="medium", slug="shape"):
    dims = {"small": (90, 60), "medium": (180, 100), "large": (320, 180)}[size]
    pos = {"top_right": (360, 50), "top_left": (50, 50), "center": (200, 350),
           "bottom_right": (360, 680), "bottom_left": (50, 680)}[position]
    return pdf.add_shape(file, out_dir, shape_kind=shape_kind, page_no=1,
                         x=pos[0], y=pos[1], w=dims[0], h=dims[1])

def pdf_annotate_preset(file, out_dir, text="ملاحظة", position="top", size=16, slug="note"):
    pos = {"top": (60, 60), "center": (220, 400), "bottom": (60, 760),
           "top_right": (420, 60), "bottom_right": (420, 760)}[position]
    return pdf.annotate_text(file, out_dir, text=text, page_no=1, x=pos[0], y=pos[1], size=size)

def pdf_enhance_preset(file, out_dir, mode="contrast", slug="enhanced"):
    return pdf.enhance_scan(file, out_dir, mode=mode)

def pdf_metadata_preset(file, out_dir, title="", author="", subject="", keywords="", slug="meta"):
    return pdf.metadata_edit(file, out_dir, title=title, author=author,
                             subject=subject, keywords=keywords)

# ------------------------------------------------------ مصفوفة المستندات
def read_document_text(file):
    src = require_file(file)
    ext = src.suffix.lower()
    if ext == ".pdf":
        import pymupdf
        doc = pymupdf.open(str(src))
        text = "\n".join(page.get_text() for page in doc)
        doc.close()
        return text
    if ext == ".docx":
        from docx import Document
        d = Document(str(src))
        lines = [p.text for p in d.paragraphs]
        for table in d.tables:
            for row in table.rows:
                lines.append("\t".join(c.text for c in row.cells))
        return "\n".join(lines)
    if ext == ".xlsx":
        from openpyxl import load_workbook
        wb = load_workbook(str(src), read_only=True, data_only=True)
        try:
            lines = []
            for ws in wb.worksheets:
                for row in ws.iter_rows(values_only=True):
                    lines.append("\t".join("" if c is None else str(c) for c in row))
        finally:
            # إغلاق المصنف يحرر ملف xlsx؛ بدونه يمنع ويندوز حذفه
            wb.close()
        return "\n".join(lines)
    if ext == ".pptx":
        from pptx import Presentation
        prs = Presentation(str(src))
        lines = []
        for slide in prs.slides:
            for shape_obj in slide.shapes:
                if shape_obj.has_text_frame:
                    lines.append(shape_obj.text)
            lines.append("")
        return "\n".join(lines)
    if ext in (".html", ".htm"):
        raw = src.read_text(encoding="utf-8", errors="replace")
        raw = re.sub(r"(?is)<(script|style).*?</\1>", "", raw)
        raw = re.sub(r"(?i)<br\s*/?>|</p>|</div>|</li>|</h[1-6]>", "\n", raw)
        text = html.unescape(re.sub(r"<[^>]+>", " ", raw))
        return "\n".join(l.strip() for l in text.splitlines() if l.strip())
    if ext == ".json":
        data = json.loads(src.read_text(encoding="utf-8"))
        if isinstance(data, list) and data and isinstance(data[0], dict):
            keys = list(data[0].keys())
            lines = ["\t".join(keys)]
            lines += ["\t".join(str(row.get(k, "")) for k in keys) for row in data]
            return "\n".join(lines)
        return json.dumps(data, ensure_ascii=False, indent=2)
    if ext in (".csv", ".tsv"):
        delim = "\t" if ext == ".tsv" else ","
        rows = list(csv.reader(open(src, encoding="utf-8-sig", newline=""), delimiter=delim))
        return "\n".join("\t".join(r) for r in rows)
    if ext == ".md":
        text = src.read_text(encoding="utf-8", errors="replace")
        text = re.sub(r"^#{1,6}\s*", "", text, flags=re.M)
        text = re.sub(r"\*\*(.+?)\*\*", r"\1", text)
        return text
    return src.read_text(encoding="utf-8", errors="replace")

def write_document(text, fmt, out_dir, stem):
    lines = [l for l in str(text).splitlines()]
    if fmt == "txt":
        p = out_path(out_dir, stem + ".txt"); p.write_text(text, encoding="utf-8"); return p
    if fmt == "md":
        body = []
        for i, line in enumerate(lines):
            if i == 0 and line.strip():
                body.append("# " + line.strip())
            else:
                body.append(line)
        p = out_path(out_dir, stem + ".md"); p.write_text("\n".join(body), encoding="utf-8"); return p
    if fmt == "html":
        parts = []
        for i, line in enumerate(lines):
            if not line.strip():
                continue
            tag = "h1" if i == 0 else "p"
            parts.append(f"<{tag}>{html.escape(line)}</{tag}>")
        doc = ('<!DOCTYPE html><html dir="rtl" lang="ar"><meta charset="utf-8"><body>'
               + "\n".join(parts) + "</body></html>")
        p = out_path(out_dir, stem + ".html"); p.write_text(doc, encoding="utf-8"); return p
    if fmt == "docx":
        from docx import Document
        d = Document()
        for i, line in enumerate(lines):
            if i == 0 and line.strip():
                d.add_heading(line.strip(), level=1)
            elif line.strip():
                d.add_paragraph(line)
        p = out_path(out_dir, stem + ".docx"); d.save(str(p)); return p
    if fmt == "pdf":
        r = pdf.text_to_pdf(text if text.strip() else " ", out_dir, title=stem)
        return Path(r["outputs"][0])
    if fmt in ("csv", "tsv"):
        delim = "\t" if fmt == "tsv" else ","
        p = out_path(out_dir, stem + "." + fmt)
        with open(p, "w", encoding="utf-8-sig", newline="") as fh:
            w = csv.writer(fh, delimiter=delim)
            for line in lines:
                w.writerow(re.split(r"\t| {2,}", line) if line.strip() else [])
        return p
    if fmt == "json":
        rows = [re.split(r"\t", l) for l in lines if l.strip()]
        if len(rows) > 1 and len(rows[0]) > 1:
            keys = rows[0]
            data = [dict(zip(keys, r + [""] * (len(keys) - len(r)))) for r in rows[1:]]
        else:
            data = {"lines": [l for l in lines if l.strip()]}
        p = out_path(out_dir, stem + ".json")
        p.write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")
        return p
    if fmt == "xlsx":
        from openpyxl import Workbook
        wb = Workbook(); ws = wb.active
        for i, line in enumerate(lines, 1):
            for j, cell in enumerate(re.split(r"\t", line), 1):
                ws.cell(row=i, column=j, value=cell)
        p = out_path(out_dir, stem + ".xlsx"); wb.save(str(p)); return p
    if fmt == "pptx":
        from pptx import Presentation
        from pptx.util import Inches
        prs = Presentation()
        chunks = [lines[i:i + 8] for i in range(0, max(1, len(lines)), 8)]
        for chunk in chunks:
            slide = prs.slides.add_slide(prs.slide_layouts[6])
            box = slide.shapes.add_textbox(Inches(0.6), Inches(0.5), Inches(8.8), Inches(6.5))
            box.text_frame.text = "\n".join(chunk)
            box.text_frame.word_wrap = True
        p = out_path(out_dir, stem + ".pptx"); prs.save(str(p)); return p
    raise ValueError("صيغة مستند غير مدعومة")

DOC_FORMATS = [
    ("pdf", "مستند محمول", "PDF document"), ("docx", "وورد", "Word document"),
    ("xlsx", "اكسل", "Excel sheet"), ("pptx", "عرض تقديمي", "PowerPoint"),
    ("txt", "نص عادي", "Plain text"), ("md", "نص منسق خفيف", "Markdown"),
    ("html", "صفحة ويب", "Web page"), ("csv", "جدول بفواصل", "CSV table"),
    ("tsv", "جدول بجدولة", "TSV table"), ("json", "بيانات منظمة", "JSON data"),
]

def document_convert(file, out_dir, to_fmt="txt", slug="converted"):
    text = read_document_text(file)
    if not text.strip():
        raise ValueError("لا يوجد نص قابل للتحويل في هذا الملف")
    p = write_document(text, to_fmt, out_dir, Path(file).stem + "-" + slug)
    return result([p], "تم تحويل المستند مع الحفاظ على النص")

def text_file_convert(text, out_dir, to_fmt="txt", slug="document"):
    if not str(text).strip():
        raise ValueError("اكتب النص")
    p = write_document(str(text), to_fmt, out_dir, slug)
    return result([p], "تم إنشاء الملف من النص")

def encoding_convert_preset(file, out_dir, from_enc="utf-8", to_enc="utf-8", slug="encoding"):
    raw = require_file(file).read_bytes()
    text = raw.decode(from_enc, errors="replace")
    p = out_path(out_dir, Path(file).stem + "-" + slug + ".txt")
    p.write_bytes(text.encode(to_enc, errors="replace"))
    return result([p], "تم تحويل ترميز الملف")

def delimiter_convert(file, out_dir, from_delim=",", to_delim="\t", slug="table"):
    src = require_file(file)
    rows = list(csv.reader(open(src, encoding="utf-8-sig", newline=""), delimiter=from_delim))
    ext = {",": "csv", "\t": "tsv", ";": "csv", "|": "txt"}[to_delim]
    p = out_path(out_dir, Path(file).stem + "-" + slug + "." + ext)
    with open(p, "w", encoding="utf-8-sig", newline="") as fh:
        csv.writer(fh, delimiter=to_delim).writerows(rows)
    return result([p], f"تم تحويل {len(rows)} صف")

# ----------------------------------------------------------------- الأرشيف
def archive_create_preset(files, out_dir, fmt="zip", level=6, slug="archive"):
    if fmt == "zip":
        return arc.create_zip(files, out_dir, level=level, name=slug)
    return arc.create_tar(files, out_dir, fmt=fmt, level=level, name=slug)

def archive_single_preset(file, out_dir, fmt="gz", level=6, slug="single"):
    return arc.compress_single(file, out_dir, fmt=fmt, level=level)

def archive_action_preset(file, out_dir, action="extract", password="", slug="archive"):
    if action == "extract":
        return arc.extract(file, out_dir, password=password)
    if action == "list":
        return arc.list_contents(file, out_dir, password=password)
    if action == "test":
        return arc.test_integrity(file, out_dir, password=password)
    raise ValueError("إجراء أرشيف غير معروف")

def archive_split_preset(file, out_dir, part_mb=10.0, slug="split"):
    return arc.split_archive(file, out_dir, part_mb=part_mb)

def archive_password_preset(files, out_dir, password="", slug="protected"):
    if not password:
        raise ValueError("اكتب كلمة مرور الأرشيف")
    return arc.create_zip_password(files, out_dir, password=password, name=slug)

# ------------------------------------------------------------------ الملفات
def file_hash_preset(file, out_dir, algo="sha256", slug="hash"):
    return fil.hash_file(file, out_dir, algo=algo)

def file_rename_preset(files, out_dir, pattern="{name}-{n}", start=1, slug="rename"):
    return fil.batch_rename(files, out_dir, pattern=pattern, start=start, copy=True)

def file_list_preset(folder, out_dir, sort_by="name", ext="", min_mb=0.0, max_mb=0.0,
                     days=0, slug="list"):
    return fil.list_folder(folder, out_dir, sort_by=sort_by, ext=ext,
                           min_mb=min_mb, max_mb=max_mb, days=days)

def file_large_preset(folder, out_dir, min_mb=10.0, limit=50, slug="large"):
    return fil.large_files(folder, out_dir, min_mb=min_mb, limit=limit)

def file_split_preset(file, out_dir, part_mb=5.0, slug="split"):
    return fil.split_file(file, out_dir, part_mb=part_mb)

def file_organize_preset(folder, out_dir, mode="type", slug="organized"):
    dest = Path(out_dir) / slug
    dest.mkdir(parents=True, exist_ok=True)
    if mode == "type":
        return fil.organize_folder(folder, str(dest), move=False)
    groups = {}
    for p in Path(folder).rglob("*"):
        if not p.is_file():
            continue
        if mode == "extension":
            key = p.suffix.lower().lstrip(".") or "دون-امتداد"
        elif mode == "month":
            key = datetime.datetime.fromtimestamp(p.stat().st_mtime).strftime("%Y-%m")
        elif mode == "year":
            key = datetime.datetime.fromtimestamp(p.stat().st_mtime).strftime("%Y")
        elif mode == "size":
            mb = p.stat().st_size / (1024 * 1024)
            key = "صغيرة" if mb < 1 else "متوسطة" if mb < 50 else "كبيرة"
        elif mode == "first_letter":
            key = (p.stem[:1] or "أخرى")
        else:
            key = "أخرى"
        groups.setdefault(key, []).append(p)
    outs = []
    for key, items in groups.items():
        target_dir = dest / re.sub(r'[\\/:*?"<>|]', "-", str(key))
        target_dir.mkdir(parents=True, exist_ok=True)
        for p in items:
            target = out_path(str(target_dir), p.name)
            shutil.copy2(p, target)
            outs.append(target)
    if not outs:
        raise ValueError("لا توجد ملفات في المجلد")
    return result(outs, f"نظمت {len(outs)} ملف في {len(groups)} مجموعة")

def file_copy_preset(files, out_dir, move=False, slug="copy"):
    return fil.copy_or_move(files, out_dir, move=move)

def file_encrypt_preset(file, out_dir, password="", slug="encrypted"):
    if not password:
        raise ValueError("اكتب كلمة مرور التشفير")
    return fil.encrypt_file(file, out_dir, password=password)

# ------------------------------------------------------------------ الوسائط
def _ffmpeg():
    ff = find_ffmpeg()
    if not ff:
        raise RuntimeError("محرك الوسائط غير متوفر في هذه الحزمة")
    return ff

VIDEO_FORMATS = ["mp4", "mkv", "webm", "mov", "avi"]
AUDIO_FORMATS = ["mp3", "m4a", "wav", "ogg", "flac", "aac", "opus"]

def build_media_command(kind, preset, src, dst, extra_src=""):
    """بناء أمر محرك الوسائط لأي إعداد جاهز دون تشغيله.

    الاختبارات تتحقق من الأمر لكل أداة وسائط، والتشغيل الفعلي يتم
    لعينة ممثلة واسعة حتى لا نشغل آلاف العمليات الثقيلة.
    """
    ff = find_ffmpeg() or "ffmpeg"
    p = dict(preset or {})
    src, dst = str(src), str(dst)
    if kind == "video_convert":
        args = [ff, "-y", "-i", src, "-crf", str(p.get("crf", 23))]
        if p.get("height"):
            args += ["-vf", f"scale=-2:{p['height']}"]
        if p.get("fps"):
            args += ["-r", str(p["fps"])]
        if dst.endswith(".webm"):
            args += ["-c:v", "libvpx-vp9", "-b:v", "0", "-c:a", "libopus"]
        elif dst.endswith(".avi"):
            args += ["-c:v", "mpeg4", "-c:a", "mp3"]
        args.append(dst)
        return args
    if kind == "audio_convert":
        args = [ff, "-y", "-i", src, "-vn"]
        if not dst.endswith((".wav", ".flac")):
            args += ["-b:a", str(p.get("bitrate", "192k"))]
        if p.get("sample_rate"):
            args += ["-ar", str(p["sample_rate"])]
        if p.get("channels"):
            args += ["-ac", str(p["channels"])]
        args.append(dst)
        return args
    if kind == "extract_audio":
        return [ff, "-y", "-i", src, "-vn", "-b:a", str(p.get("bitrate", "192k")), dst] \
            if not dst.endswith((".wav", ".flac")) else [ff, "-y", "-i", src, "-vn", dst]
    if kind == "compress_video":
        return [ff, "-y", "-i", src, "-vf", f"scale='min({p.get('width', 960)},iw)':-2",
                "-c:v", "libx264", "-crf", str(p.get("crf", 26)), "-preset", "fast",
                "-c:a", "aac", "-b:a", str(p.get("audio_bitrate", "96k")), dst]
    if kind == "speed":
        f = float(p.get("factor", 1.5))
        chain, rest = [], f
        while rest > 2:
            chain.append("atempo=2.0"); rest /= 2
        while rest < 0.5:
            chain.append("atempo=0.5"); rest /= 0.5
        chain.append(f"atempo={rest}")
        return [ff, "-y", "-i", src, "-filter:v", f"setpts={1/f}*PTS",
                "-filter:a", ",".join(chain), dst]
    if kind == "volume":
        return [ff, "-y", "-i", src, "-filter:a", f"volume={float(p.get('percent', 150)) / 100}",
                "-c:v", "copy", dst]
    if kind == "mute":
        return [ff, "-y", "-i", src, "-an", "-c:v", "copy", dst]
    if kind == "gif":
        return [ff, "-y", "-ss", str(p.get("start", 0)), "-t", str(p.get("duration", 4)),
                "-i", src, "-vf",
                f"fps={p.get('fps', 12)},scale={p.get('width', 480)}:-1:flags=lanczos", dst]
    if kind == "frames":
        return [ff, "-y", "-i", src, "-vf", f"fps=1/{p.get('every', 2)}", dst]
    if kind == "frame_at":
        return [ff, "-y", "-ss", str(p.get("at", 1)), "-i", src, "-frames:v", "1", dst]
    if kind == "trim":
        args = [ff, "-y", "-ss", str(p.get("start", 0)), "-i", src]
        if p.get("duration"):
            args += ["-t", str(p["duration"])]
        args.append(dst)
        return args
    if kind == "normalize":
        return [ff, "-y", "-i", src, "-filter:a", "loudnorm", dst]
    if kind == "reverse":
        return [ff, "-y", "-i", src, "-vf", "reverse", "-af", "areverse", dst]
    if kind == "rotate_video":
        transpose = {90: "transpose=1", 180: "transpose=1,transpose=1", 270: "transpose=2"}[int(p.get("angle", 90))]
        return [ff, "-y", "-i", src, "-vf", transpose, "-c:a", "copy", dst]
    if kind == "crop_aspect":
        w, h = p.get("ratio_w", 16), p.get("ratio_h", 9)
        return [ff, "-y", "-i", src, "-vf",
                f"crop='min(iw,ih*{w}/{h})':'min(ih,iw*{h}/{w})'", "-c:a", "copy", dst]
    if kind == "fade":
        dur = float(p.get("duration", 1))
        if p.get("where") == "out":
            vf = f"fade=t=out:st={p.get('start', 3)}:d={dur}"
            af = f"afade=t=out:st={p.get('start', 3)}:d={dur}"
        else:
            vf = f"fade=t=in:st=0:d={dur}"; af = f"afade=t=in:st=0:d={dur}"
        return [ff, "-y", "-i", src, "-vf", vf, "-af", af, dst]
    if kind == "pitch":
        factor = float(p.get("factor", 1.2))
        return [ff, "-y", "-i", src, "-filter:a",
                f"asetrate=44100*{factor},aresample=44100,atempo={1/factor}", dst]
    if kind == "bass":
        return [ff, "-y", "-i", src, "-filter:a", f"bass=g={p.get('gain', 6)}", dst]
    if kind == "treble":
        return [ff, "-y", "-i", src, "-filter:a", f"treble=g={p.get('gain', 6)}", dst]
    if kind == "echo":
        return [ff, "-y", "-i", src, "-filter:a", "aecho=0.8:0.9:1000:0.3", dst]
    if kind == "denoise_audio":
        return [ff, "-y", "-i", src, "-filter:a", "afftdn=nf=-25", dst]
    if kind == "silence_remove":
        return [ff, "-y", "-i", src, "-filter:a",
                "silenceremove=start_periods=1:start_threshold=-50dB:detection=peak", dst]
    if kind == "grayscale_video":
        return [ff, "-y", "-i", src, "-vf", "hue=s=0", "-c:a", "copy", dst]
    if kind == "blur_video":
        return [ff, "-y", "-i", src, "-vf", f"boxblur={p.get('radius', 8)}", "-c:a", "copy", dst]
    if kind == "sharpen_video":
        return [ff, "-y", "-i", src, "-vf", "unsharp=5:5:1.0", "-c:a", "copy", dst]
    if kind == "brightness_video":
        return [ff, "-y", "-i", src, "-vf",
                f"eq=brightness={p.get('value', 0.1)}:contrast={p.get('contrast', 1.0)}",
                "-c:a", "copy", dst]
    if kind == "thumbnail_grid":
        return [ff, "-y", "-i", src, "-vf",
                f"fps=1/{p.get('every', 2)},scale=320:-1,tile={p.get('cols', 3)}x{p.get('rows', 3)}",
                "-frames:v", "1", dst]
    if kind == "waveform":
        return [ff, "-y", "-i", src, "-filter_complex",
                "[0:a]showwavespic=s=1200x300", "-frames:v", "1", dst]
    if kind == "spectrogram":
        return [ff, "-y", "-i", src, "-lavfi", "showspectrumpic=s=1200x400", dst]
    if kind == "replace_audio":
        return [ff, "-y", "-i", src, "-i", str(extra_src), "-map", "0:v", "-map", "1:a",
                "-c:v", "copy", "-c:a", "aac", "-shortest", dst]
    if kind == "merge":
        return [ff, "-y", "-f", "concat", "-safe", "0", "-i", src, dst]
    raise ValueError("عملية وسائط غير معروفة")

MEDIA_EXT = {
    "video_convert": None, "audio_convert": None, "extract_audio": None,
    "compress_video": "mp4", "speed": None, "volume": None, "mute": None,
    "gif": "gif", "frames": None, "frame_at": "jpg", "trim": None,
    "normalize": None, "reverse": None, "rotate_video": None, "crop_aspect": None,
    "fade": None, "pitch": None, "bass": None, "treble": None, "echo": None,
    "denoise_audio": None, "silence_remove": None, "grayscale_video": None,
    "blur_video": None, "sharpen_video": None, "brightness_video": None,
    "thumbnail_grid": "jpg", "waveform": "png", "spectrogram": "png",
    "replace_audio": "mp4",
}

def run_media_preset(kind, preset, file, out_dir, slug="media", extra_file=""):
    src = require_file(file)
    preset = dict(preset or {})
    if kind == "frames":
        fmt = preset.get("fmt", "jpg")
        pattern = str(Path(out_dir) / (slug + "-%04d." + fmt))
        Path(out_dir).mkdir(parents=True, exist_ok=True)
        args = build_media_command(kind, preset, src, pattern)
        _run_ff(args)
        outs = sorted(Path(out_dir).glob(slug + "-*." + fmt))
        if not outs:
            raise RuntimeError("لم يتم استخراج لقطات")
        return result(outs, f"تم استخراج {len(outs)} لقطة")
    ext = preset.get("fmt") or MEDIA_EXT.get(kind) or src.suffix.lstrip(".") or "mp4"
    dst = out_path(out_dir, src.stem + "-" + slug + "." + ext)
    args = build_media_command(kind, preset, src, dst, extra_src=extra_file)
    _run_ff(args)
    if not dst.exists() or dst.stat().st_size == 0:
        raise RuntimeError("لم ينتج محرك الوسائط ملفًا صالحًا")
    return result([dst], f"اكتملت المعالجة بحجم {human_size(dst.stat().st_size)}")

def _run_ff(args):
    proc = subprocess.run(args, capture_output=True, text=True)
    if proc.returncode != 0:
        tail = "\n".join(proc.stderr.strip().splitlines()[-4:])
        raise RuntimeError(f"فشلت معالجة الوسائط: {tail}")
    return proc

def media_merge_preset(files, out_dir, fmt="mp4", slug="merged"):
    if len(files) < 2:
        raise ValueError("اختر ملفين على الأقل")
    listing = out_path(out_dir, "قائمة-دمج-" + slug + ".txt")
    listing.write_text("\n".join(f"file '{Path(f).resolve()}'" for f in files), encoding="utf-8")
    dst = out_path(out_dir, slug + "." + fmt)
    try:
        _run_ff(build_media_command("merge", {}, listing, dst))
    except RuntimeError:
        args = [_ffmpeg(), "-y", "-f", "concat", "-safe", "0", "-i", str(listing),
                "-c:v", "libx264", "-c:a", "aac", str(dst)]
        _run_ff(args)
    listing.unlink(missing_ok=True)
    return result([dst], f"تم دمج {len(files)} ملف")

# ----------------------------------------------------------------- القوالب
TEMPLATES = {
    "cv": ("سيرة ذاتية", "Curriculum vitae",
           ["الاسم الكامل", "المسمى المهني", "نبذة مختصرة", "الخبرة العملية",
            "التعليم", "المهارات", "اللغات", "بيانات التواصل"]),
    "cover_letter": ("خطاب تقديم", "Cover letter",
                     ["التاريخ", "إلى إدارة التوظيف", "الموضوع", "المقدمة",
                      "لماذا أنا مناسب", "الخاتمة", "الاسم والتوقيع"]),
    "formal_letter": ("خطاب رسمي", "Formal letter",
                      ["التاريخ", "المرسل إليه", "الموضوع", "التحية",
                       "نص الخطاب", "الخاتمة", "الاسم والتوقيع"]),
    "report": ("تقرير عمل", "Work report",
               ["عنوان التقرير", "الملخص التنفيذي", "الأهداف", "ما تم إنجازه",
                "النتائج", "التحديات", "التوصيات", "الخطوات التالية"]),
    "university_report": ("تقرير جامعي", "University report",
                          ["عنوان البحث", "اسم الطالب", "المقرر", "المقدمة",
                           "المحاور الرئيسية", "النتائج", "الخاتمة", "المراجع"]),
    "assignment": ("واجب جامعي", "University assignment",
                   ["اسم الطالب", "الرقم الجامعي", "المقرر", "عنوان الواجب",
                    "الإجابة", "المراجع"]),
    "lecture_notes": ("ملخص محاضرة", "Lecture notes",
                      ["عنوان المحاضرة", "التاريخ", "الأفكار الرئيسية",
                       "التعاريف المهمة", "أمثلة", "أسئلة للمراجعة"]),
    "study_plan": ("خطة مذاكرة", "Study plan",
                   ["المادة", "موعد الاختبار", "الأهداف", "جدول الأيام",
                    "مصادر المذاكرة", "نقاط الضعف", "مراجعة أخيرة"]),
    "invoice": ("فاتورة", "Invoice",
                ["رقم الفاتورة", "التاريخ", "بيانات العميل", "البنود",
                 "المجموع قبل الضريبة", "الضريبة", "المجموع الكلي", "طريقة الدفع"]),
    "quotation": ("عرض سعر", "Quotation",
                  ["رقم العرض", "التاريخ", "بيانات العميل", "بنود العرض",
                   "المجموع", "مدة الصلاحية", "الشروط"]),
    "meeting_minutes": ("محضر اجتماع", "Meeting minutes",
                        ["عنوان الاجتماع", "التاريخ والوقت", "الحضور",
                         "جدول الأعمال", "القرارات", "المهام والمسؤولون", "الاجتماع القادم"]),
    "project_plan": ("خطة مشروع", "Project plan",
                     ["اسم المشروع", "الأهداف", "النطاق", "المراحل",
                      "الجدول الزمني", "المخاطر", "معايير النجاح"]),
    "business_plan": ("خطة عمل", "Business plan",
                      ["اسم المشروع", "فكرة العمل", "السوق المستهدف",
                       "المنتج أو الخدمة", "التسويق", "التكاليف", "الإيرادات المتوقعة"]),
    "resume_summary": ("نبذة مهنية", "Professional summary",
                       ["المسمى", "سنوات الخبرة", "أبرز الإنجازات", "المهارات الأساسية"]),
    "leave_request": ("طلب إجازة", "Leave request",
                      ["الاسم", "القسم", "تاريخ البداية", "تاريخ النهاية",
                       "سبب الإجازة", "من يغطي العمل", "التوقيع"]),
    "complaint": ("خطاب شكوى", "Complaint letter",
                  ["التاريخ", "الجهة", "الموضوع", "وصف المشكلة",
                   "الأثر", "الحل المطلوب", "بيانات التواصل"]),
    "thank_you": ("رسالة شكر", "Thank you letter",
                  ["التاريخ", "المرسل إليه", "سبب الشكر", "أثر المساعدة", "الخاتمة"]),
    "invitation": ("دعوة مناسبة", "Event invitation",
                   ["اسم المناسبة", "التاريخ والوقت", "المكان",
                    "برنامج المناسبة", "تأكيد الحضور"]),
    "certificate": ("شهادة تقدير", "Certificate",
                    ["عنوان الشهادة", "اسم المكرم", "سبب التكريم", "التاريخ", "التوقيع"]),
    "timetable": ("جدول أسبوعي", "Weekly timetable",
                  ["الأحد", "الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت"]),
    "todo": ("قائمة مهام", "To-do list",
             ["مهام اليوم", "أولوية عالية", "أولوية متوسطة", "أولوية منخفضة", "تم إنجازه"]),
    "budget": ("ميزانية شهرية", "Monthly budget",
               ["الدخل", "السكن", "الطعام", "المواصلات", "الفواتير",
                "الادخار", "الترفيه", "المتبقي"]),
    "expense_tracker": ("متابعة مصروفات", "Expense tracker",
                        ["التاريخ", "البند", "الفئة", "المبلغ", "ملاحظات"]),
    "habit_tracker": ("متابعة عادات", "Habit tracker",
                      ["العادة", "الهدف اليومي", "أيام الأسبوع", "نسبة الإنجاز"]),
    "book_review": ("مراجعة كتاب", "Book review",
                    ["عنوان الكتاب", "المؤلف", "ملخص", "أهم الأفكار",
                     "ما أعجبني", "التقييم"]),
    "research_proposal": ("مقترح بحث", "Research proposal",
                          ["عنوان البحث", "مشكلة البحث", "الأهداف", "المنهجية",
                           "الدراسات السابقة", "الجدول الزمني", "المراجع"]),
    "lab_report": ("تقرير مختبر", "Lab report",
                   ["عنوان التجربة", "الهدف", "الأدوات", "الخطوات",
                    "النتائج", "المناقشة", "الاستنتاج"]),
    "incident_report": ("تقرير حادثة", "Incident report",
                        ["التاريخ والوقت", "المكان", "وصف الحادثة",
                         "الأشخاص المعنيون", "الإجراءات المتخذة", "التوصيات"]),
    "handover": ("محضر تسليم", "Handover note",
                 ["ما تم تسليمه", "الحالة الحالية", "مهام مفتوحة",
                  "ملفات مهمة", "جهات التواصل"]),
    "goal_plan": ("خطة أهداف", "Goal plan",
                  ["الهدف", "لماذا هو مهم", "خطوات عملية",
                   "موعد الإنجاز", "قياس التقدم", "المكافأة"]),
}

def template_tool(template_key, fmt, title, out_dir, slug="template"):
    title_ar, title_en, sections = TEMPLATES[template_key]
    heading = str(title).strip() or title_ar
    lines = [heading, ""]
    for section in sections:
        lines.append(section)
        lines.append("")
        lines.append("")
    text = "\n".join(lines)
    p = write_document(text, fmt, out_dir, slug)
    return result([p], f"تم إنشاء قالب {title_ar} جاهز للتعبئة")

# ------------------------------------------------------------- وصفات مركبة
def recipe_tool(kind, files, out_dir, slug="recipe"):
    """وصفات من خطوتين أو ثلاث تنفذ فعليًا على الملفات المختارة."""
    if not files:
        raise ValueError("اختر ملفات البداية")
    stage = Path(out_dir) / ("مرحلة-" + slug)
    stage.mkdir(parents=True, exist_ok=True)
    if kind == "images_pdf_compress":
        r = pdf.images_to_pdf(files, str(stage))
        return pdf.compress(r["outputs"][0], out_dir, level="medium")
    if kind == "images_resize_zip":
        r = image_width_preset(files, str(stage), width=1280)
        return arc.create_zip(r["outputs"], out_dir, name=slug)
    if kind == "images_convert_pdf":
        r = image_convert_preset(files, str(stage), fmt="jpg", quality=85)
        return pdf.images_to_pdf(r["outputs"], out_dir)
    if kind == "pdf_merge_number":
        r = pdf.merge(files, str(stage))
        return pdf.page_numbers(r["outputs"][0], out_dir, fmt="of_total")
    if kind == "pdf_merge_compress":
        r = pdf.merge(files, str(stage))
        return pdf.compress(r["outputs"][0], out_dir, level="strong")
    if kind == "pdf_merge_watermark":
        r = pdf.merge(files, str(stage))
        return pdf.watermark_text(r["outputs"][0], out_dir, text="نسخة")
    if kind == "pdf_images_zip":
        r = pdf.to_images(files[0], str(stage), fmt="jpg", dpi=150)
        return arc.create_zip(r["outputs"], out_dir, name=slug)
    if kind == "pdf_text_zip":
        r = pdf.extract_text(files[0], str(stage))
        return arc.create_zip(r["outputs"], out_dir, name=slug)
    if kind == "files_zip_hash":
        r = arc.create_zip(files, str(stage), name=slug)
        h = fil.hash_file(r["outputs"][0], out_dir, algo="sha256")
        return result(r["outputs"] + h["outputs"], "تم الضغط وحساب البصمة")
    if kind == "images_filter_pdf":
        r = image_filter_preset(files, str(stage), kind="autocontrast", amount=50)
        return pdf.images_to_pdf(r["outputs"], out_dir)
    if kind == "images_clean_pdf_compress":
        r = image_enhance_scan_preset(files, str(stage), mode="contrast")
        r2 = pdf.images_to_pdf(r["outputs"], str(stage))
        return pdf.compress(r2["outputs"][0], out_dir, level="medium")
    if kind == "video_compress_audio":
        r = run_media_preset("compress_video", {"width": 854, "crf": 28}, files[0], str(stage), slug="small")
        a = run_media_preset("extract_audio", {"fmt": "mp3", "bitrate": "128k"},
                             files[0], out_dir, slug="audio")
        return result(r["outputs"] + a["outputs"], "تم ضغط المقطع واستخراج صوته")
    if kind == "video_gif_frames":
        g = run_media_preset("gif", {"duration": 4, "width": 480, "fps": 12}, files[0], out_dir, slug="anim")
        fr = run_media_preset("frames", {"every": 2, "fmt": "jpg"}, files[0], out_dir, slug="shots")
        return result(g["outputs"] + fr["outputs"], "تم إنشاء الصورة المتحركة واللقطات")
    if kind == "audio_normalize_convert":
        r = run_media_preset("normalize", {"fmt": "wav"}, files[0], str(stage), slug="norm")
        return run_media_preset("audio_convert", {"fmt": "mp3", "bitrate": "192k"},
                                r["outputs"][0], out_dir, slug="final")
    if kind == "text_clean_pdf":
        text = read_document_text(files[0])
        cleaned = "\n".join(l.strip() for l in text.splitlines() if l.strip())
        return pdf.text_to_pdf(cleaned, out_dir, title=Path(files[0]).stem)
    if kind == "doc_convert_zip":
        r = document_convert(files[0], str(stage), to_fmt="pdf")
        return arc.create_zip(r["outputs"], out_dir, name=slug)
    raise ValueError("وصفة غير معروفة")
