# -*- coding: utf-8 -*-
"""أدوات المستندات: إنشاء وتحرير وتحويل وحماية وتعليقات."""
import os, io, csv, html, datetime
from pathlib import Path
import pymupdf
from .common import out_path, result, require_file, parse_pages, human_size, font_path, shape, find_tesseract

PAGE_SIZES = {"A4": (595, 842), "A5": (420, 595), "Letter": (612, 792), "Legal": (612, 1008)}

def _open(path, password=""):
    doc = pymupdf.open(str(require_file(path)))
    if doc.needs_pass:
        if not password or not doc.authenticate(password):
            doc.close()
            raise ValueError("كلمة المرور غير صحيحة أو مفقودة")
    return doc

def _save(doc, out_dir, name, **kw):
    p = out_path(out_dir, name)
    doc.save(str(p), garbage=kw.pop("garbage", 3), deflate=kw.pop("deflate", True), **kw)
    doc.close()
    return p

def _insert(page, point, text, size=14, color=(0, 0, 0), rotate=0):
    fp = font_path()
    kw = dict(fontsize=size, color=color, rotate=rotate)
    if fp:
        kw["fontfile"] = fp
        kw["fontname"] = "arfont"
    page.insert_text(point, shape(text), **kw)

def _textbox(page, rect, text, size=12, color=(0, 0, 0), align=2):
    fp = font_path()
    kw = dict(fontsize=size, color=color, align=align)
    if fp:
        kw["fontfile"] = fp
        kw["fontname"] = "arfont"
    return page.insert_textbox(rect, shape(text), **kw)

# ---------- إنشاء ----------
def images_to_pdf(files, out_dir, page_size="A4", fit="contain"):
    if not files:
        raise ValueError("اختر صورة واحدة على الأقل")
    doc = pymupdf.open()
    w, h = PAGE_SIZES.get(page_size, PAGE_SIZES["A4"])
    for f in files:
        require_file(f)
        img = pymupdf.open(str(f))
        pix = img[0].get_pixmap()
        page = doc.new_page(width=w, height=h)
        if fit == "full":
            rect = page.rect
        else:
            scale = min((w - 40) / pix.width, (h - 40) / pix.height)
            iw, ih = pix.width * scale, pix.height * scale
            rect = pymupdf.Rect((w - iw) / 2, (h - ih) / 2, (w + iw) / 2, (h + ih) / 2)
        page.insert_image(rect, filename=str(f))
        img.close()
    p = _save(doc, out_dir, "صور.pdf")
    return result([p], f"تم إنشاء مستند من {len(files)} صورة")

def text_to_pdf(text, out_dir, title="", size=14):
    if not str(text).strip():
        raise ValueError("النص فارغ")
    doc = pymupdf.open()
    lines = []
    if title:
        lines.append(title); lines.append("")
    lines.extend(str(text).splitlines())
    per = max(10, int(740 / (size * 1.7)))
    for i in range(0, len(lines), per):
        page = doc.new_page(width=595, height=842)
        y = 60
        for line in lines[i:i + per]:
            if line.strip():
                _insert(page, (545, y), line, size=size)
            y += size * 1.7
    p = _save(doc, out_dir, "نص.pdf")
    return result([p], "تم إنشاء المستند من النص")

def txt_file_to_pdf(file, out_dir, encoding="utf-8"):
    text = require_file(file).read_text(encoding=encoding, errors="replace")
    return text_to_pdf(text, out_dir, title=Path(file).stem)

def csv_to_pdf(file, out_dir):
    rows = list(csv.reader(open(require_file(file), encoding="utf-8-sig", newline="")))
    if not rows:
        raise ValueError("الملف فارغ")
    doc = pymupdf.open()
    cols = max(len(r) for r in rows)
    per = 32
    for i in range(0, len(rows), per):
        page = doc.new_page(width=842, height=595)
        cw = 782 / cols
        y = 50
        for row in rows[i:i + per]:
            for j, cell in enumerate(row):
                x = 30 + j * cw
                page.draw_rect(pymupdf.Rect(x, y - 14, x + cw, y + 6), color=(0.7, 0.7, 0.7))
                _insert(page, (x + cw - 6, y), str(cell)[:40], size=10)
            y += 22
    p = _save(doc, out_dir, "جدول.pdf")
    return result([p], f"تم تحويل {len(rows)} صف")

def html_to_pdf(file, out_dir):
    import re
    raw = require_file(file).read_text(encoding="utf-8", errors="replace")
    raw = re.sub(r"(?is)<(script|style).*?</\1>", "", raw)
    raw = re.sub(r"(?i)<br\s*/?>|</p>|</div>|</li>|</h[1-6]>", "\n", raw)
    text = html.unescape(re.sub(r"<[^>]+>", " ", raw))
    text = "\n".join(l.strip() for l in text.splitlines() if l.strip())
    if not text:
        raise ValueError("لا يوجد نص قابل للتحويل")
    return text_to_pdf(text, out_dir, title=Path(file).stem)

def word_to_pdf(file, out_dir):
    from docx import Document
    d = Document(str(require_file(file)))
    lines = []
    for para in d.paragraphs:
        lines.append(para.text)
    for table in d.tables:
        lines.append("")
        for row in table.rows:
            lines.append(" | ".join(c.text for c in row.cells))
    return text_to_pdf("\n".join(lines), out_dir, title=Path(file).stem)

def excel_to_pdf(file, out_dir):
    from openpyxl import load_workbook
    wb = load_workbook(str(require_file(file)), data_only=True, read_only=True)
    try:
        # قراءة كل شيء أولًا ثم إغلاق المصنف؛ وضع القراءة فقط يبقي
        # ملف xlsx مفتوحًا، وعلى ويندوز يمنع ذلك حذف الملف أو نقله
        # (WinError 32) ما دام المصنف غير مغلق.
        sheets = []
        for ws in wb.worksheets:
            rows = [["" if c is None else str(c) for c in row]
                    for row in ws.iter_rows(values_only=True)]
            rows = [r for r in rows if any(r)]
            if rows:
                sheets.append((ws.title, rows))
    finally:
        wb.close()
    doc = pymupdf.open()
    total = 0
    for title, rows in sheets:
        total += len(rows)
        cols = max(len(r) for r in rows)
        per = 30
        for i in range(0, len(rows), per):
            page = doc.new_page(width=842, height=595)
            _insert(page, (812, 32), title, size=13)
            cw = 782 / cols; y = 62
            for row in rows[i:i + per]:
                for j, cell in enumerate(row):
                    x = 30 + j * cw
                    page.draw_rect(pymupdf.Rect(x, y - 14, x + cw, y + 6), color=(0.7, 0.7, 0.7))
                    _insert(page, (x + cw - 6, y), cell[:40], size=10)
                y += 22
    if len(doc) == 0:
        doc.new_page()
    p = _save(doc, out_dir, "جدول-اكسل.pdf")
    return result([p], f"تم تحويل {total} صف")

def pptx_to_pdf(file, out_dir):
    from pptx import Presentation
    prs = Presentation(str(require_file(file)))
    doc = pymupdf.open()
    for slide in prs.slides:
        page = doc.new_page(width=842, height=474)
        y = 60
        for shp in slide.shapes:
            if shp.has_text_frame and shp.text.strip():
                for line in shp.text.splitlines():
                    if line.strip():
                        _insert(page, (800, y), line, size=16); y += 30
            if shp.shape_type == 13:  # صورة
                try:
                    blob = shp.image.blob
                    page.insert_image(pymupdf.Rect(40, y, 300, y + 180), stream=blob)
                    y += 195
                except Exception:
                    pass
    if len(doc) == 0:
        doc.new_page()
    p = _save(doc, out_dir, "عرض.pdf")
    return result([p], f"تم تحويل {len(prs.slides.__iter__.__self__._sldIdLst)} شريحة")

# ---------- صفحات ----------
def merge(files, out_dir, password=""):
    if len(files) < 2:
        raise ValueError("اختر ملفين على الأقل للدمج")
    doc = pymupdf.open()
    for f in files:
        src = _open(f, password)
        doc.insert_pdf(src); src.close()
    p = _save(doc, out_dir, "مدمج.pdf")
    return result([p], f"تم دمج {len(files)} ملفات")

def split_each(file, out_dir, password=""):
    doc = _open(file, password); outs = []
    for i in range(len(doc)):
        d = pymupdf.open(); d.insert_pdf(doc, from_page=i, to_page=i)
        outs.append(_save(d, out_dir, f"صفحة-{i+1}.pdf"))
    doc.close()
    return result(outs, f"تم تقسيم المستند إلى {len(outs)} ملف")

def split_ranges(file, out_dir, ranges="1-2", password=""):
    doc = _open(file, password); outs = []
    for spec in str(ranges).split(";"):
        spec = spec.strip()
        if not spec:
            continue
        pages = parse_pages(spec, len(doc))
        d = pymupdf.open()
        for i in pages:
            d.insert_pdf(doc, from_page=i, to_page=i)
        outs.append(_save(d, out_dir, f"جزء-{spec.replace(',', '-')}.pdf"))
    doc.close()
    if not outs:
        raise ValueError("حدد نطاقات صحيحة")
    return result(outs, f"تم إنشاء {len(outs)} جزء")

def split_by_size(file, out_dir, max_mb=5.0, password=""):
    doc = _open(file, password)
    limit = max(0.05, float(max_mb)) * 1024 * 1024
    outs, current = [], pymupdf.open()
    for i in range(len(doc)):
        trial = pymupdf.open(); trial.insert_pdf(current) if len(current) else None
        trial.insert_pdf(doc, from_page=i, to_page=i)
        size = len(trial.tobytes(garbage=3, deflate=True)); trial.close()
        if size > limit and len(current):
            outs.append(_save(current, out_dir, f"جزء-{len(outs)+1}.pdf"))
            current = pymupdf.open()
        current.insert_pdf(doc, from_page=i, to_page=i)
    if len(current):
        outs.append(_save(current, out_dir, f"جزء-{len(outs)+1}.pdf"))
    doc.close()
    return result(outs, f"تم التقسيم إلى {len(outs)} جزء تقريبًا بالحجم المطلوب")

def extract_pages(file, out_dir, pages="1", password=""):
    doc = _open(file, password)
    idx = parse_pages(pages, len(doc))
    d = pymupdf.open()
    for i in idx:
        d.insert_pdf(doc, from_page=i, to_page=i)
    doc.close()
    p = _save(d, out_dir, "صفحات-مستخرجة.pdf")
    return result([p], f"تم استخراج {len(idx)} صفحة")

def delete_pages(file, out_dir, pages="1", password=""):
    doc = _open(file, password)
    idx = sorted(set(parse_pages(pages, len(doc))), reverse=True)
    if len(idx) >= len(doc):
        raise ValueError("لا يمكن حذف كل الصفحات")
    for i in idx:
        doc.delete_page(i)
    p = _save(doc, out_dir, "بعد-الحذف.pdf")
    return result([p], f"تم حذف {len(idx)} صفحة")

def reorder_pages(file, out_dir, order="1", password=""):
    doc = _open(file, password)
    idx = parse_pages(order, len(doc))
    doc.select(idx)
    p = _save(doc, out_dir, "مرتب.pdf")
    return result([p], "تم ترتيب الصفحات")

def reverse_pages(file, out_dir, password=""):
    doc = _open(file, password)
    doc.select(list(reversed(range(len(doc)))))
    p = _save(doc, out_dir, "معكوس.pdf")
    return result([p], "تم عكس ترتيب الصفحات")

def rotate_pages(file, out_dir, angle=90, pages="", password=""):
    doc = _open(file, password)
    for i in parse_pages(pages, len(doc)):
        doc[i].set_rotation((doc[i].rotation + int(angle)) % 360)
    p = _save(doc, out_dir, "مدور.pdf")
    return result([p], "تم تدوير الصفحات")

def add_blank_pages(file, out_dir, count=1, position="end", password=""):
    doc = _open(file, password)
    w, h = doc[0].rect.width, doc[0].rect.height
    at = 0 if position == "start" else len(doc)
    for i in range(int(count)):
        doc.new_page(pno=at + i, width=w, height=h)
    p = _save(doc, out_dir, "مع-صفحات-فارغة.pdf")
    return result([p], f"تمت إضافة {count} صفحة فارغة")

def crop_margins(file, out_dir, margin=36, pages="", password=""):
    doc = _open(file, password)
    m = float(margin)
    for i in parse_pages(pages, len(doc)):
        r = doc[i].rect
        if r.width - 2 * m < 50 or r.height - 2 * m < 50:
            raise ValueError("الهامش أكبر من الصفحة")
        doc[i].set_cropbox(pymupdf.Rect(r.x0 + m, r.y0 + m, r.x1 - m, r.y1 - m))
    p = _save(doc, out_dir, "مقصوص-الهوامش.pdf")
    return result([p], "تم قص الهوامش")

def resize_pages(file, out_dir, page_size="A4", password=""):
    doc = _open(file, password)
    w, h = PAGE_SIZES.get(page_size, PAGE_SIZES["A4"])
    new = pymupdf.open()
    for page in doc:
        np_ = new.new_page(width=w, height=h)
        np_.show_pdf_page(np_.rect, doc, page.number)
    doc.close()
    p = _save(new, out_dir, "مقاس-جديد.pdf")
    return result([p], "تم تغيير مقاس الصفحات")

# ---------- ضغط وتحويل للخارج ----------
def compress(file, out_dir, level="medium", password=""):
    doc = _open(file, password)
    before = os.path.getsize(file)
    settings = {"light": (200, 82), "medium": (150, 68), "strong": (100, 50), "extreme": (72, 38)}
    dpi, quality = settings.get(level, settings["medium"])
    for page in doc:
        for img in page.get_images(full=True):
            xref = img[0]
            try:
                pix = pymupdf.Pixmap(doc, xref)
                if pix.n > 4:
                    pix = pymupdf.Pixmap(pymupdf.csRGB, pix)
                scale = dpi / 150.0
                if scale < 1:
                    pix = pymupdf.Pixmap(pix, int(pix.width * scale), int(pix.height * scale))
                buf = io.BytesIO()
                from PIL import Image
                mode = "RGB" if pix.n >= 3 else "L"
                Image.frombytes(mode, (pix.width, pix.height), pix.samples).save(buf, "JPEG", quality=quality)
                doc.update_stream(xref, buf.getvalue())
            except Exception:
                continue
    p = _save(doc, out_dir, "مضغوط.pdf", garbage=4)
    after = os.path.getsize(p)
    pct = (1 - after / before) * 100 if before else 0
    return result([p], f"الحجم قبل {human_size(before)} وبعد {human_size(after)} بنسبة توفير {pct:.0f} بالمئة",
                  {"before": before, "after": after})

def compress_to_target(file, out_dir, target_mb=5.0, password=""):
    """قالب الضغط للإرسال: تجربة مستويات حتى بلوغ الحد."""
    last = None
    for level in ["light", "medium", "strong", "extreme"]:
        last = compress(file, out_dir, level=level, password=password)
        if last["after"] <= float(target_mb) * 1024 * 1024:
            last["message"] += " وتم بلوغ الحد المطلوب"
            return last
    last["message"] += " ولم يمكن بلوغ الحد دون إتلاف الجودة أكثر"
    return last

def to_images(file, out_dir, fmt="jpg", dpi=150, pages="", password=""):
    doc = _open(file, password); outs = []
    for i in parse_pages(pages, len(doc)):
        pix = doc[i].get_pixmap(dpi=int(dpi))
        p = out_path(out_dir, f"صفحة-{i+1}.{fmt}")
        pix.save(str(p)); outs.append(p)
    doc.close()
    return result(outs, f"تم إنشاء {len(outs)} صورة")

def extract_images(file, out_dir, password=""):
    doc = _open(file, password); outs = []; seen = set()
    for page in doc:
        for img in page.get_images(full=True):
            xref = img[0]
            if xref in seen:
                continue
            seen.add(xref)
            try:
                data = doc.extract_image(xref)
                p = out_path(out_dir, f"صورة-{xref}.{data['ext']}")
                p.write_bytes(data["image"]); outs.append(p)
            except Exception:
                continue
    doc.close()
    if not outs:
        raise ValueError("لا توجد صور داخل المستند")
    return result(outs, f"تم استخراج {len(outs)} صورة")

def extract_text(file, out_dir, password=""):
    doc = _open(file, password)
    parts = [f"--- صفحة {i+1} ---\n{page.get_text()}" for i, page in enumerate(doc)]
    doc.close()
    p = out_path(out_dir, "النص-المستخرج.txt")
    p.write_text("\n".join(parts), encoding="utf-8")
    return result([p], "تم استخراج النص")

def to_word(file, out_dir, password=""):
    from docx import Document
    doc = _open(file, password); d = Document()
    for i, page in enumerate(doc):
        if i:
            d.add_page_break()
        for block in page.get_text("blocks"):
            txt = block[4].strip()
            if txt:
                d.add_paragraph(txt)
        for img in page.get_images(full=True):
            try:
                data = doc.extract_image(img[0])
                d.add_picture(io.BytesIO(data["image"]))
            except Exception:
                pass
    doc.close()
    p = out_path(out_dir, "محول.docx"); d.save(str(p))
    return result([p], "تم التحويل مع الحفاظ على النص والصور قدر الإمكان")

def to_excel(file, out_dir, password=""):
    from openpyxl import Workbook
    doc = _open(file, password); wb = Workbook(); ws = wb.active; ws.title = "البيانات"
    row = 1; tables_found = 0
    for page in doc:
        try:
            tables = page.find_tables().tables
        except Exception:
            tables = []
        if tables:
            for t in tables:
                tables_found += 1
                for r in t.extract():
                    for j, cell in enumerate(r, 1):
                        ws.cell(row=row, column=j, value=cell)
                    row += 1
                row += 1
        else:
            for line in page.get_text().splitlines():
                if line.strip():
                    ws.cell(row=row, column=1, value=line.strip()); row += 1
    doc.close()
    p = out_path(out_dir, "محول.xlsx"); wb.save(str(p))
    return result([p], f"تم التحويل وتم العثور على {tables_found} جدول")

def to_pptx(file, out_dir, password=""):
    from pptx import Presentation
    from pptx.util import Inches
    doc = _open(file, password); prs = Presentation()
    blank = prs.slide_layouts[6]
    for page in doc:
        pix = page.get_pixmap(dpi=130)
        slide = prs.slides.add_slide(blank)
        slide.shapes.add_picture(io.BytesIO(pix.tobytes("png")), 0, 0,
                                 width=prs.slide_width, height=prs.slide_height)
    doc.close()
    p = out_path(out_dir, "محول.pptx"); prs.save(str(p))
    return result([p], "تم التحويل كصور شرائح مطابقة للمظهر")

def to_html(file, out_dir, password=""):
    doc = _open(file, password); parts = []
    for i, page in enumerate(doc):
        parts.append(f"<h2>صفحة {i+1}</h2>")
        for line in page.get_text().splitlines():
            if line.strip():
                parts.append(f"<p>{html.escape(line)}</p>")
    doc.close()
    p = out_path(out_dir, "محول.html")
    p.write_text('<!DOCTYPE html><html dir="rtl" lang="ar"><meta charset="utf-8"><body>'
                 + "\n".join(parts) + "</body></html>", encoding="utf-8")
    return result([p], "تم التحويل إلى صفحة ويب")

# ---------- تعليقات وختم ----------
def annotate_text(file, out_dir, text="ملاحظة", page_no=1, x=60, y=60, size=16, password=""):
    doc = _open(file, password)
    page = doc[int(page_no) - 1]
    _insert(page, (float(x), float(y)), text, size=int(size), color=(0.8, 0, 0))
    p = _save(doc, out_dir, "مع-نص.pdf")
    return result([p], "تمت إضافة النص")

def annotate_lines(file, out_dir, points="60,60;200,60;200,160", page_no=1, password=""):
    doc = _open(file, password); page = doc[int(page_no) - 1]
    pts = []
    for pair in str(points).split(";"):
        a, b = pair.split(","); pts.append(pymupdf.Point(float(a), float(b)))
    shape_obj = page.new_shape()
    for a, b in zip(pts, pts[1:]):
        shape_obj.draw_line(a, b)
    shape_obj.finish(color=(0.8, 0, 0), width=2); shape_obj.commit()
    p = _save(doc, out_dir, "مع-رسم.pdf")
    return result([p], "تم رسم الخطوط")

def highlight_text(file, out_dir, term="", password=""):
    if not str(term).strip():
        raise ValueError("اكتب الكلمة المطلوب تمييزها")
    doc = _open(file, password); count = 0
    for page in doc:
        for rect in page.search_for(term):
            page.add_highlight_annot(rect); count += 1
    if count == 0:
        doc.close(); raise ValueError("لم يتم العثور على الكلمة")
    p = _save(doc, out_dir, "مميز.pdf")
    return result([p], f"تم تمييز {count} موضع")

def add_shape(file, out_dir, shape_kind="rect", page_no=1, x=60, y=60, w=180, h=100, password=""):
    doc = _open(file, password); page = doc[int(page_no) - 1]
    rect = pymupdf.Rect(float(x), float(y), float(x) + float(w), float(y) + float(h))
    s = page.new_shape()
    if shape_kind == "circle":
        s.draw_circle(rect.tl + (rect.width / 2, rect.height / 2), rect.width / 2)
    elif shape_kind == "line":
        s.draw_line(rect.tl, rect.br)
    elif shape_kind == "arrow":
        s.draw_line(rect.tl, rect.br)
        s.draw_line(rect.br, rect.br + (-18, -4)); s.draw_line(rect.br, rect.br + (-4, -18))
    else:
        s.draw_rect(rect)
    s.finish(color=(0, 0.3, 0.8), width=2); s.commit()
    p = _save(doc, out_dir, "مع-شكل.pdf")
    return result([p], "تمت إضافة الشكل")

def sticky_note(file, out_dir, text="ملاحظة", page_no=1, x=60, y=60, password=""):
    doc = _open(file, password); page = doc[int(page_no) - 1]
    page.add_text_annot(pymupdf.Point(float(x), float(y)), text)
    p = _save(doc, out_dir, "مع-ملاحظة.pdf")
    return result([p], "تمت إضافة الملاحظة اللاصقة")

def sign_with_image(file, out_dir, signature, page_no=1, x=60, y=650, w=180, password=""):
    doc = _open(file, password); page = doc[int(page_no) - 1]
    rect = pymupdf.Rect(float(x), float(y), float(x) + float(w), float(y) + float(w) * 0.45)
    page.insert_image(rect, filename=str(require_file(signature)))
    p = _save(doc, out_dir, "موقع.pdf")
    return result([p], "تم وضع التوقيع")

def watermark_text(file, out_dir, text="نسخة", opacity=0.25, size=48, position="center", password=""):
    doc = _open(file, password)
    for page in doc:
        r = page.rect
        if position == "top":
            point = (r.width / 2 - 80, 90)
        elif position == "bottom":
            point = (r.width / 2 - 80, r.height - 60)
        else:
            point = (r.width / 2 - 80, r.height / 2)
        fp = font_path(); kw = dict(fontsize=int(size), color=(0.6, 0.6, 0.6), render_mode=0)
        if position == "center":
            import math
            angle = math.radians(30)
            kw["morph"] = (pymupdf.Point(point),
                           pymupdf.Matrix(math.cos(angle), math.sin(angle),
                                          -math.sin(angle), math.cos(angle), 0, 0))
        if fp:
            kw["fontfile"] = fp; kw["fontname"] = "arfont"
        page.insert_text(point, shape(text), **kw)
    p = _save(doc, out_dir, "مع-علامة-مائية.pdf")
    return result([p], "تمت إضافة العلامة المائية")

def watermark_image(file, out_dir, image, opacity=0.3, width=220, password=""):
    from PIL import Image
    img = Image.open(require_file(image)).convert("RGBA")
    alpha = img.getchannel("A").point(lambda v: int(v * max(0.0, min(1.0, float(opacity)))))
    img.putalpha(alpha)
    buf = io.BytesIO(); img.save(buf, "PNG")
    doc = _open(file, password)
    for page in doc:
        r = page.rect; w = float(width); h = w * 0.6
        rect = pymupdf.Rect((r.width - w) / 2, (r.height - h) / 2, (r.width + w) / 2, (r.height + h) / 2)
        page.insert_image(rect, stream=buf.getvalue())
    p = _save(doc, out_dir, "مع-علامة-صورة.pdf")
    return result([p], "تمت إضافة علامة الصورة")

def page_numbers(file, out_dir, start=1, position="bottom", fmt="plain", password=""):
    doc = _open(file, password); total = len(doc)
    for i, page in enumerate(doc):
        n = int(start) + i
        label = f"{n} / {total}" if fmt == "of_total" else (f"صفحة {n}" if fmt == "word" else str(n))
        y = page.rect.height - 28 if position == "bottom" else 36
        _insert(page, (page.rect.width / 2 - 20, y), label, size=12)
    p = _save(doc, out_dir, "مرقم.pdf")
    return result([p], "تم ترقيم الصفحات")

def header_footer(file, out_dir, header="", footer="", password=""):
    doc = _open(file, password)
    for page in doc:
        if header:
            _insert(page, (page.rect.width - 60, 36), header, size=12)
        if footer:
            _insert(page, (page.rect.width - 60, page.rect.height - 28), footer, size=12)
    p = _save(doc, out_dir, "مع-رأس-وتذييل.pdf")
    return result([p], "تمت إضافة الرأس والتذييل")

def stamp(file, out_dir, text="", with_date=True, password=""):
    label = text or "تم الاستلام"
    if with_date:
        label += " " + datetime.date.today().isoformat()
    doc = _open(file, password)
    for page in doc:
        r = page.rect
        rect = pymupdf.Rect(r.width - 230, 36, r.width - 36, 86)
        page.draw_rect(rect, color=(0.8, 0, 0), width=2)
        _insert(page, (rect.x1 - 12, 68), label, size=13, color=(0.8, 0, 0))
    p = _save(doc, out_dir, "مختوم.pdf")
    return result([p], "تم وضع الختم")

# ---------- حماية وبيانات ----------
def protect(file, out_dir, user_password, owner_password="", allow_print=True, allow_copy=False, password=""):
    if not user_password:
        raise ValueError("اكتب كلمة مرور")
    doc = _open(file, password)
    perms = 0
    if allow_print:
        perms |= pymupdf.PDF_PERM_PRINT
    if allow_copy:
        perms |= pymupdf.PDF_PERM_COPY
    p = out_path(out_dir, "محمي.pdf")
    doc.save(str(p), encryption=pymupdf.PDF_ENCRYPT_AES_256, user_pw=user_password,
             owner_pw=owner_password or user_password, permissions=perms)
    doc.close()
    return result([p], "تمت حماية المستند")

def unlock(file, out_dir, password):
    doc = _open(file, password)
    p = _save(doc, out_dir, "بدون-حماية.pdf")
    return result([p], "تم فك الحماية بكلمتك المعروفة")

def repair(file, out_dir, password=""):
    doc = _open(file, password)
    new = pymupdf.open()
    for page in doc:
        np_ = new.new_page(width=page.rect.width, height=page.rect.height)
        np_.show_pdf_page(np_.rect, doc, page.number)
    new.set_metadata(doc.metadata); doc.close()
    p = _save(new, out_dir, "مصلح.pdf", garbage=4)
    return result([p], "تمت إعادة بناء المستند")

def metadata_read(file, out_dir, password=""):
    doc = _open(file, password)
    lines = [f"{k}: {v}" for k, v in doc.metadata.items()]
    lines.append(f"pages: {len(doc)}"); doc.close()
    p = out_path(out_dir, "بيانات-المستند.txt")
    p.write_text("\n".join(lines), encoding="utf-8")
    return result([p], "\n".join(lines))

def metadata_edit(file, out_dir, title="", author="", subject="", keywords="", password=""):
    doc = _open(file, password)
    md = dict(doc.metadata)
    for k, v in [("title", title), ("author", author), ("subject", subject), ("keywords", keywords)]:
        if v:
            md[k] = v
    doc.set_metadata(md)
    p = _save(doc, out_dir, "بيانات-معدلة.pdf")
    return result([p], "تم تعديل البيانات الوصفية")

def metadata_remove(file, out_dir, password=""):
    doc = _open(file, password)
    doc.set_metadata({k: "" for k in doc.metadata})
    p = _save(doc, out_dir, "بدون-بيانات.pdf", garbage=4)
    return result([p], "تمت إزالة البيانات الوصفية")

def flatten(file, out_dir, password=""):
    doc = _open(file, password)
    new = pymupdf.open()
    for page in doc:
        pix = page.get_pixmap(dpi=170)
        np_ = new.new_page(width=page.rect.width, height=page.rect.height)
        np_.insert_image(np_.rect, stream=pix.tobytes("png"))
    doc.close()
    p = _save(new, out_dir, "مسطح.pdf")
    return result([p], "تم تسطيح التعليقات والنماذج كصور ثابتة")

def fill_form(file, out_dir, values="", password=""):
    """القيم بصيغة اسم=قيمة في كل سطر."""
    doc = _open(file, password)
    pairs = {}
    for line in str(values).splitlines():
        if "=" in line:
            k, v = line.split("=", 1); pairs[k.strip()] = v.strip()
    filled = 0; fields = []
    for page in doc:
        for widget in page.widgets() or []:
            fields.append(widget.field_name)
            if widget.field_name in pairs:
                widget.field_value = pairs[widget.field_name]
                widget.update(); filled += 1
    if not fields:
        doc.close(); raise ValueError("لا توجد حقول نموذج في هذا المستند")
    p = _save(doc, out_dir, "نموذج-معبأ.pdf")
    return result([p], f"تمت تعبئة {filled} حقل من أصل {len(fields)}")

def form_fields(file, out_dir, password=""):
    doc = _open(file, password); names = []
    for page in doc:
        for widget in page.widgets() or []:
            names.append(widget.field_name)
    doc.close()
    p = out_path(out_dir, "حقول-النموذج.txt")
    p.write_text("\n".join(names), encoding="utf-8")
    return result([p], f"عدد الحقول {len(names)}")

def compare(file_a, file_b, out_dir, password=""):
    a, b = _open(file_a, password), _open(file_b, password)
    lines = [f"صفحات الأول {len(a)}", f"صفحات الثاني {len(b)}"]
    import difflib
    for i in range(max(len(a), len(b))):
        ta = a[i].get_text() if i < len(a) else ""
        tb = b[i].get_text() if i < len(b) else ""
        if ta == tb:
            lines.append(f"صفحة {i+1}: متطابقة نصيًا")
        else:
            diff = list(difflib.unified_diff(ta.splitlines(), tb.splitlines(), lineterm=""))
            lines.append(f"صفحة {i+1}: مختلفة")
            lines.extend(diff[:60])
    a.close(); b.close()
    p = out_path(out_dir, "مقارنة.txt")
    p.write_text("\n".join(lines), encoding="utf-8")
    return result([p], "\n".join(lines[:12]))

def search_replace(file, out_dir, find="", replace="", password=""):
    if not find:
        raise ValueError("اكتب النص المطلوب استبداله")
    doc = _open(file, password); count = 0
    for page in doc:
        for rect in page.search_for(find):
            page.add_redact_annot(rect, text=replace, fontsize=11, fill=(1, 1, 1))
            count += 1
        if count:
            page.apply_redactions()
    if count == 0:
        doc.close(); raise ValueError("لم يتم العثور على النص")
    p = _save(doc, out_dir, "مستبدل.pdf")
    return result([p], f"تم استبدال {count} موضع وقد يختلف الخط عن الأصلي")

def enhance_scan(file, out_dir, mode="contrast", password=""):
    from PIL import Image, ImageOps, ImageEnhance
    doc = _open(file, password); new = pymupdf.open()
    for page in doc:
        pix = page.get_pixmap(dpi=200)
        img = Image.frombytes("RGB", (pix.width, pix.height), pix.samples)
        if mode == "gray":
            img = ImageOps.grayscale(img).convert("RGB")
        elif mode == "bw":
            img = ImageOps.grayscale(img).point(lambda v: 255 if v > 165 else 0).convert("RGB")
        else:
            img = ImageEnhance.Contrast(ImageOps.autocontrast(img)).enhance(1.35)
        buf = io.BytesIO(); img.save(buf, "JPEG", quality=88)
        np_ = new.new_page(width=page.rect.width, height=page.rect.height)
        np_.insert_image(np_.rect, stream=buf.getvalue())
    doc.close()
    p = _save(new, out_dir, "مسح-محسن.pdf")
    return result([p], "تم تحسين المسح")

def info(file, out_dir, password=""):
    doc = _open(file, password)
    fonts, images = set(), 0
    lines = [f"عدد الصفحات: {len(doc)}", f"الحجم: {human_size(os.path.getsize(file))}",
             f"محمي: {'نعم' if doc.is_encrypted else 'لا'}"]
    for i, page in enumerate(doc):
        lines.append(f"صفحة {i+1}: {page.rect.width:.0f} في {page.rect.height:.0f} نقطة")
        for f in page.get_fonts():
            fonts.add(f[3])
        images += len(page.get_images())
    lines.append(f"عدد الصور: {images}")
    lines.append("الخطوط: " + "، ".join(sorted(fonts)))
    for k, v in doc.metadata.items():
        if v:
            lines.append(f"{k}: {v}")
    doc.close()
    p = out_path(out_dir, "معلومات-المستند.txt")
    p.write_text("\n".join(lines), encoding="utf-8")
    return result([p], "\n".join(lines[:8]))

def ocr_pdf(file, out_dir, lang="ara+eng"):
    """يعمل فقط عند توفر محرك التعرف على الجهاز."""
    import subprocess
    tesseract = find_tesseract()
    if not tesseract:
        raise RuntimeError("محرك التعرف على النص غير متوفر على هذا الجهاز")
    doc = _open(file); texts = []
    for page in doc:
        pix = page.get_pixmap(dpi=250)
        proc = subprocess.run([tesseract, "stdin", "stdout", "-l", lang],
                              input=pix.tobytes("png"), capture_output=True)
        texts.append(proc.stdout.decode("utf-8", "replace"))
    doc.close()
    p = out_path(out_dir, "نص-متعرف.txt")
    p.write_text("\n".join(texts), encoding="utf-8")
    return result([p], "تم التعرف على النص")
