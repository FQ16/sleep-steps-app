# -*- coding: utf-8 -*-
"""النصوص: عد وتنظيف وتحويل وترميز واستخراج وتنسيق."""
import re, json, csv, io, base64, html, difflib
from collections import Counter
from pathlib import Path
from .common import out_path, result, require_file

def _text_input(text, file):
    if file:
        return require_file(file).read_text(encoding="utf-8", errors="replace")
    if not str(text).strip():
        raise ValueError("اكتب نصًا أو اختر ملفًا")
    return str(text)

def _write(out_dir, name, content, msg):
    p = out_path(out_dir, name); p.write_text(content, encoding="utf-8")
    return result([p], msg)

def count(text, out_dir, file=""):
    t = _text_input(text, file)
    words = len(t.split()); chars = len(t); lines = len(t.splitlines())
    sentences = len(re.findall(r"[.!؟?]+", t))
    minutes = words / 180 if words else 0
    report = (f"الكلمات: {words}\nالأحرف: {chars}\nالأحرف دون مسافات: {len(t.replace(' ', ''))}\n"
              f"الأسطر: {lines}\nالجمل التقريبية: {sentences}\n"
              f"وقت القراءة التقديري: {minutes:.1f} دقيقة")
    return _write(out_dir, "عد-النص.txt", report, report)

def clean(text, out_dir, file="", remove_empty=True, trim=True):
    t = _text_input(text, file)
    lines = []
    for line in t.splitlines():
        line = re.sub(r"[ \t]+", " ", line)
        if trim:
            line = line.strip()
        if remove_empty and not line:
            continue
        lines.append(line)
    return _write(out_dir, "نص-نظيف.txt", "\n".join(lines), "تم تنظيف النص")

def change_case(text, out_dir, mode="upper", file=""):
    t = _text_input(text, file)
    fn = {"upper": str.upper, "lower": str.lower, "title": str.title,
          "sentence": lambda s: ". ".join(p.strip().capitalize() for p in s.split(".")),
          "swap": str.swapcase}[mode]
    return _write(out_dir, "نص-محول.txt", fn(t), "تم تحويل حالة الأحرف")

def dedupe_sort(text, out_dir, file="", sort=True, remove_dupes=True):
    lines = [l.strip() for l in _text_input(text, file).splitlines() if l.strip()]
    before = len(lines)
    if remove_dupes:
        seen = set(); uniq = []
        for l in lines:
            if l not in seen:
                seen.add(l); uniq.append(l)
        lines = uniq
    if sort:
        lines.sort()
    return _write(out_dir, "أسطر-مرتبة.txt", "\n".join(lines),
                  f"من {before} سطر إلى {len(lines)} سطر")

def diff_texts(text_a, text_b, out_dir, file_a="", file_b=""):
    a = _text_input(text_a, file_a); b = _text_input(text_b, file_b)
    diff = "\n".join(difflib.unified_diff(a.splitlines(), b.splitlines(),
                                           fromfile="الأول", tofile="الثاني", lineterm=""))
    return _write(out_dir, "الفرق.txt", diff or "النصان متطابقان",
                  "النصان متطابقان" if not diff else "تم العثور على فروقات")

def codec(text, out_dir, kind="base64_encode", file=""):
    t = _text_input(text, file)
    from urllib.parse import quote, unquote
    if kind == "base64_encode":
        out = base64.b64encode(t.encode()).decode()
    elif kind == "base64_decode":
        out = base64.b64decode(t.strip()).decode("utf-8", "replace")
    elif kind == "url_encode":
        out = quote(t)
    elif kind == "url_decode":
        out = unquote(t)
    elif kind == "hex_encode":
        out = t.encode().hex()
    elif kind == "hex_decode":
        out = bytes.fromhex(t.strip()).decode("utf-8", "replace")
    else:
        raise ValueError("نوع ترميز غير معروف")
    return _write(out_dir, "نتيجة-الترميز.txt", out, out[:200])

def convert_encoding(file, out_dir, from_enc="utf-8", to_enc="utf-8"):
    raw = require_file(file).read_bytes()
    text = raw.decode(from_enc, errors="replace")
    p = out_path(out_dir, Path(file).stem + "-ترميز-جديد.txt")
    p.write_bytes(text.encode(to_enc, errors="replace"))
    return result([p], f"تم التحويل من {from_enc} إلى {to_enc}")

def extract_contacts(text, out_dir, file=""):
    t = _text_input(text, file)
    emails = sorted(set(re.findall(r"[\w.+-]+@[\w-]+\.[\w.]+", t)))
    links = sorted(set(re.findall(r"https?://[^\s\"'<>]+", t)))
    phones = sorted(set(re.findall(r"(?:\+?966|0)?5\d{8}", t)))
    numbers = sorted(set(re.findall(r"\b\d+(?:\.\d+)?\b", t)))
    report = ("الروابط:\n" + "\n".join(links) + "\n\nالإيميلات:\n" + "\n".join(emails)
              + "\n\nأرقام الجوال:\n" + "\n".join(phones) + "\n\nكل الأرقام:\n" + "\n".join(numbers))
    return _write(out_dir, "المستخرج.txt", report,
                  f"روابط {len(links)} وإيميلات {len(emails)} وأرقام جوال {len(phones)}")

def json_tool(text, out_dir, file="", minify=False):
    t = _text_input(text, file)
    try:
        data = json.loads(t)
    except json.JSONDecodeError as e:
        raise ValueError(f"النص غير صالح: {e.msg} عند الموضع {e.pos}")
    out = json.dumps(data, ensure_ascii=False, separators=(",", ":")) if minify \
        else json.dumps(data, ensure_ascii=False, indent=2)
    return _write(out_dir, "منسق.json", out, "النص صالح وتم تنسيقه")

def csv_to_json(file, out_dir):
    rows = list(csv.DictReader(open(require_file(file), encoding="utf-8-sig", newline="")))
    p = out_path(out_dir, Path(file).stem + ".json")
    p.write_text(json.dumps(rows, ensure_ascii=False, indent=2), encoding="utf-8")
    return result([p], f"تم تحويل {len(rows)} صف")

def json_to_csv(file, out_dir):
    data = json.loads(require_file(file).read_text(encoding="utf-8"))
    if isinstance(data, dict):
        data = [data]
    if not data:
        raise ValueError("البيانات فارغة")
    keys = []
    for row in data:
        for k in row:
            if k not in keys:
                keys.append(k)
    p = out_path(out_dir, Path(file).stem + ".csv")
    with open(p, "w", encoding="utf-8-sig", newline="") as f:
        w = csv.DictWriter(f, fieldnames=keys); w.writeheader(); w.writerows(data)
    return result([p], f"تم تحويل {len(data)} صف")

def csv_preview(file, out_dir):
    rows = list(csv.reader(open(require_file(file), encoding="utf-8-sig", newline="")))
    widths = [max(len(r[i]) if i < len(r) else 0 for r in rows) for i in range(max(len(r) for r in rows))]
    lines = [" | ".join((c.ljust(widths[i])) for i, c in enumerate(r)) for r in rows]
    return _write(out_dir, "جدول-نصي.txt", "\n".join(lines), f"{len(rows)} صف في الجدول")

def markdown_to_html(text, out_dir, file=""):
    t = _text_input(text, file); parts = []
    for line in t.splitlines():
        s = line.strip()
        if s.startswith("### "):
            parts.append(f"<h3>{html.escape(s[4:])}</h3>")
        elif s.startswith("## "):
            parts.append(f"<h2>{html.escape(s[3:])}</h2>")
        elif s.startswith("# "):
            parts.append(f"<h1>{html.escape(s[2:])}</h1>")
        elif s.startswith(("- ", "* ")):
            parts.append(f"<li>{html.escape(s[2:])}</li>")
        elif s:
            s = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", html.escape(s))
            parts.append(f"<p>{s}</p>")
    doc = '<!DOCTYPE html><html dir="rtl" lang="ar"><meta charset="utf-8"><body>' + "\n".join(parts) + "</body></html>"
    return _write(out_dir, "محول.html", doc, "تم التحويل إلى صفحة ويب")

def markdown_to_text(text, out_dir, file=""):
    t = _text_input(text, file)
    t = re.sub(r"^#{1,6}\s*", "", t, flags=re.M)
    t = re.sub(r"\*\*(.+?)\*\*", r"\1", t)
    t = re.sub(r"\[(.+?)\]\(.+?\)", r"\1", t)
    t = re.sub(r"^[-*]\s+", "", t, flags=re.M)
    return _write(out_dir, "نص-عادي.txt", t, "تم التحويل إلى نص عادي")

def word_frequency(text, out_dir, file="", top=30):
    words = re.findall(r"[\w\u0600-\u06FF]+", _text_input(text, file).lower())
    common = Counter(words).most_common(int(top))
    report = "\n".join(f"{w}: {c}" for w, c in common)
    return _write(out_dir, "تكرار-الكلمات.txt", report, report[:300])

def find_replace_text(text, out_dir, find="", replace="", file="", use_regex=False):
    t = _text_input(text, file)
    if not find:
        raise ValueError("اكتب النص المطلوب")
    if use_regex:
        out, n = re.subn(find, replace, t)
    else:
        n = t.count(find); out = t.replace(find, replace)
    return _write(out_dir, "بعد-الاستبدال.txt", out, f"تم استبدال {n} موضع")

def reverse_lines(text, out_dir, file=""):
    lines = _text_input(text, file).splitlines()
    return _write(out_dir, "أسطر-معكوسة.txt", "\n".join(reversed(lines)), "تم عكس ترتيب الأسطر")

def merge_text_files(files, out_dir, separator="\n"):
    if not files:
        raise ValueError("اختر ملفات نصية")
    parts = [require_file(f).read_text(encoding="utf-8", errors="replace") for f in files]
    return _write(out_dir, "نصوص-مدمجة.txt", separator.join(parts), f"تم دمج {len(files)} ملف")

def split_text(text, out_dir, lines_per=50, file=""):
    lines = _text_input(text, file).splitlines()
    outs = []
    for i in range(0, len(lines), int(lines_per)):
        p = out_path(out_dir, f"جزء-{i//int(lines_per)+1}.txt")
        p.write_text("\n".join(lines[i:i + int(lines_per)]), encoding="utf-8")
        outs.append(p)
    return result(outs, f"تم التقسيم إلى {len(outs)} ملف")
