# -*- coding: utf-8 -*-
"""أدوات مشتركة: مسارات، أسماء آمنة، تشكيل عربي، نتائج موحدة."""
import os, re, shutil, datetime
from pathlib import Path

ASSETS = Path(__file__).resolve().parent.parent / "assets"
ARABIC_FONT = ASSETS / "NotoSansArabic-Regular.ttf"

def font_path():
    if ARABIC_FONT.exists():
        return str(ARABIC_FONT)
    for p in [r"C:\Windows\Fonts\tahoma.ttf", r"C:\Windows\Fonts\arial.ttf",
              "/usr/share/fonts/truetype/noto/NotoSansArabic-Regular.ttf",
              "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"]:
        if os.path.exists(p):
            return p
    return None

def shape(text):
    """تشكيل النص العربي للرسم في الصور والمستندات."""
    if not text:
        return text
    try:
        import arabic_reshaper
        from bidi.algorithm import get_display
        return get_display(arabic_reshaper.reshape(str(text)))
    except Exception:
        return str(text)

def ensure_dir(p):
    Path(p).mkdir(parents=True, exist_ok=True)
    return Path(p)

def out_path(out_dir, name):
    """مسار إخراج لا يدهس ملفًا موجودًا."""
    d = ensure_dir(out_dir)
    p = d / name
    if not p.exists():
        return p
    stem, suf = p.stem, p.suffix
    i = 2
    while (d / f"{stem}-{i}{suf}").exists():
        i += 1
    return d / f"{stem}-{i}{suf}"

def human_size(n):
    n = float(n)
    for u in ["بايت", "كيلوبايت", "ميجابايت", "جيجابايت", "تيرابايت"]:
        if n < 1024 or u == "تيرابايت":
            return f"{n:.1f} {u}" if u != "بايت" else f"{int(n)} {u}"
        n /= 1024

def smart_name(base, ext):
    stamp = datetime.datetime.now().strftime("%Y-%m-%d-%H%M")
    safe = re.sub(r'[\\/:*?"<>|]', "-", str(base)).strip() or "ملف"
    return f"{safe}-{stamp}.{ext.lstrip('.')}"

def parse_pages(spec, total):
    """تحويل نص مثل 1-3,5 إلى قائمة فهارس صفرية. فارغ يعني الكل."""
    spec = str(spec or "").strip()
    if not spec:
        return list(range(total))
    pages = []
    for part in spec.replace("،", ",").split(","):
        part = part.strip()
        if not part:
            continue
        if "-" in part:
            a, b = part.split("-", 1)
            a, b = int(a), int(b)
            step = 1 if b >= a else -1
            pages.extend(range(a, b + step, step))
        else:
            pages.append(int(part))
    result = []
    for p in pages:
        if p < 1 or p > total:
            raise ValueError(f"رقم الصفحة {p} خارج النطاق")
        result.append(p - 1)
    return result

def result(outputs, message, extra=None):
    r = {"outputs": [str(o) for o in outputs], "message": message}
    if extra:
        r.update(extra)
    return r

def require_file(p):
    if not p or not os.path.isfile(p):
        raise FileNotFoundError(f"الملف غير موجود: {p}")
    return Path(p)

def find_ffmpeg():
    """البحث عن محرك الوسائط بجانب التطبيق أولًا ثم في النظام."""
    here = Path(__file__).resolve().parent.parent
    for cand in [here / "ffmpeg.exe", here / "bin" / "ffmpeg.exe", here / "ffmpeg", here / "bin" / "ffmpeg"]:
        if cand.exists():
            return str(cand)
    return shutil.which("ffmpeg")

def find_ffprobe():
    ff = find_ffmpeg()
    if ff:
        probe = Path(ff).with_name("ffprobe" + Path(ff).suffix)
        if probe.exists():
            return str(probe)
    return shutil.which("ffprobe")

def ffmpeg_available():
    return find_ffmpeg() is not None

def tesseract_available():
    return shutil.which("tesseract") is not None
