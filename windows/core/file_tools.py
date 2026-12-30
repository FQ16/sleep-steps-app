# -*- coding: utf-8 -*-
"""الملفات: إدارة وبصمات ومكررات وتقسيم وتشفير وتنظيم ومراقبة."""
import os, hashlib, shutil, json, time, threading, datetime, re
from pathlib import Path
from .common import out_path, result, require_file, human_size, ensure_dir

def _hash(path, algo="sha256"):
    h = hashlib.new(algo)
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()

def hash_file(file, out_dir, algo="sha256"):
    src = require_file(file); digest = _hash(src, algo)
    p = out_path(out_dir, "البصمة.txt")
    p.write_text(f"{src.name}\n{algo}\n{digest}\n", encoding="utf-8")
    return result([p], f"البصمة: {digest}", {"digest": digest})

def compare_files(file_a, file_b, out_dir):
    a, b = require_file(file_a), require_file(file_b)
    same = os.path.getsize(a) == os.path.getsize(b) and _hash(a) == _hash(b)
    msg = "الملفان متطابقان تمامًا" if same else "الملفان مختلفان"
    p = out_path(out_dir, "نتيجة-المقارنة.txt"); p.write_text(msg, encoding="utf-8")
    return result([p], msg, {"same": same})

def list_folder(folder, out_dir, search="", sort_by="name", ext="", min_mb=0.0, max_mb=0.0, days=0):
    base = Path(folder)
    if not base.is_dir():
        raise ValueError("المجلد غير موجود")
    items = []
    now = time.time()
    for p in base.rglob("*"):
        if not p.is_file():
            continue
        if search and search.lower() not in p.name.lower():
            continue
        if ext and p.suffix.lower().lstrip(".") != ext.lower().lstrip("."):
            continue
        size = p.stat().st_size
        if min_mb and size < float(min_mb) * 1024 * 1024:
            continue
        if max_mb and size > float(max_mb) * 1024 * 1024:
            continue
        if days and now - p.stat().st_mtime > int(days) * 86400:
            continue
        items.append(p)
    key = {"name": lambda p: p.name.lower(), "size": lambda p: -p.stat().st_size,
           "date": lambda p: -p.stat().st_mtime, "type": lambda p: p.suffix.lower()}[sort_by]
    items.sort(key=key)
    lines = [f"{p.relative_to(base)}\t{human_size(p.stat().st_size)}\t"
             f"{datetime.datetime.fromtimestamp(p.stat().st_mtime):%Y-%m-%d}" for p in items]
    out = out_path(out_dir, "قائمة-الملفات.txt")
    out.write_text("\n".join(lines), encoding="utf-8")
    return result([out], f"تم العثور على {len(items)} ملف\n" + "\n".join(lines[:15]))

def batch_rename(files, out_dir, pattern="{name}-{n}", start=1, find="", replace="", copy=True):
    if not files:
        raise ValueError("اختر ملفات")
    outs = []
    for i, f in enumerate(files):
        src = require_file(f)
        stem = src.stem.replace(find, replace) if find else src.stem
        new_stem = pattern.replace("{name}", stem).replace("{n}", str(int(start) + i)) \
                          .replace("{date}", datetime.date.today().isoformat())
        new_stem = re.sub(r'[\\/:*?"<>|]', "-", new_stem)
        dest = out_path(out_dir, new_stem + src.suffix)
        if copy:
            shutil.copy2(src, dest)
        else:
            shutil.move(str(src), str(dest))
        outs.append(dest)
    return result(outs, f"تمت إعادة تسمية {len(outs)} ملف")

def copy_or_move(files, out_dir, move=False):
    outs = []
    for f in files:
        src = require_file(f)
        dest = out_path(out_dir, src.name)
        if move:
            shutil.move(str(src), str(dest))
        else:
            shutil.copy2(src, dest)
        outs.append(dest)
    return result(outs, f"تم {'نقل' if move else 'نسخ'} {len(outs)} ملف")

def trash_delete(files, trash_dir):
    """حذف آمن إلى سلة محلية مع سجل للاستعادة."""
    trash = ensure_dir(trash_dir)
    log_path = trash / "سجل-السلة.json"
    log = json.loads(log_path.read_text(encoding="utf-8")) if log_path.exists() else []
    outs = []
    for f in files:
        src = require_file(f)
        dest = out_path(trash, src.name)
        log.append({"original": str(src.resolve()), "stored": str(dest),
                    "when": datetime.datetime.now().isoformat()})
        shutil.move(str(src), str(dest)); outs.append(dest)
    log_path.write_text(json.dumps(log, ensure_ascii=False, indent=1), encoding="utf-8")
    return result(outs, f"تم نقل {len(outs)} ملف إلى السلة المحلية")

def trash_restore(trash_dir, out_dir=""):
    trash = Path(trash_dir)
    log_path = trash / "سجل-السلة.json"
    if not log_path.exists():
        raise ValueError("السلة فارغة")
    log = json.loads(log_path.read_text(encoding="utf-8"))
    if not log:
        raise ValueError("السلة فارغة")
    outs = []
    for entry in log:
        stored = Path(entry["stored"])
        if not stored.exists():
            continue
        dest = Path(out_dir) / stored.name if out_dir else Path(entry["original"])
        dest.parent.mkdir(parents=True, exist_ok=True)
        if dest.exists():
            dest = out_path(dest.parent, dest.name)
        shutil.move(str(stored), str(dest)); outs.append(dest)
    log_path.write_text("[]", encoding="utf-8")
    return result(outs, f"تمت استعادة {len(outs)} ملف")

def find_duplicates(folder, out_dir, delete_to_trash=False):
    base = Path(folder)
    by_size = {}
    for p in base.rglob("*"):
        if p.is_file() and p.stat().st_size > 0:
            by_size.setdefault(p.stat().st_size, []).append(p)
    groups = []
    for size, paths in by_size.items():
        if len(paths) < 2:
            continue
        by_hash = {}
        for p in paths:
            by_hash.setdefault(_hash(p), []).append(p)
        for digest, ps in by_hash.items():
            if len(ps) > 1:
                groups.append((digest, ps))
    lines = []; wasted = 0
    for digest, ps in groups:
        wasted += ps[0].stat().st_size * (len(ps) - 1)
        lines.append(f"مجموعة مكررة بحجم {human_size(ps[0].stat().st_size)}:")
        lines.extend(f"  {p}" for p in ps)
    out = out_path(out_dir, "المكررات.txt")
    out.write_text("\n".join(lines) or "لا توجد مكررات", encoding="utf-8")
    msg = f"تم العثور على {len(groups)} مجموعة مكررة تهدر {human_size(wasted)}"
    if delete_to_trash and groups:
        extras = [str(p) for _, ps in groups for p in ps[1:]]
        trash_delete(extras, Path(out_dir) / "سلة-المكررات")
        msg += f" وتم نقل {len(extras)} نسخة زائدة إلى سلة قابلة للاستعادة"
    return result([out], msg, {"groups": len(groups)})

def large_files(folder, out_dir, min_mb=10.0, limit=50):
    base = Path(folder); items = []
    for p in base.rglob("*"):
        if p.is_file() and p.stat().st_size >= float(min_mb) * 1024 * 1024:
            items.append(p)
    items.sort(key=lambda p: -p.stat().st_size)
    lines = [f"{human_size(p.stat().st_size)}\t{p}" for p in items[:int(limit)]]
    out = out_path(out_dir, "الملفات-الكبيرة.txt")
    out.write_text("\n".join(lines) or "لا توجد ملفات كبيرة", encoding="utf-8")
    return result([out], f"تم العثور على {len(items)} ملف كبير\n" + "\n".join(lines[:10]))

def split_file(file, out_dir, part_mb=5.0):
    src = require_file(file)
    size = max(1024, int(float(part_mb) * 1024 * 1024))
    outs = []; idx = 1
    with open(src, "rb") as fin:
        while True:
            chunk = fin.read(size)
            if not chunk:
                break
            p = out_path(out_dir, f"{src.name}.{idx:03d}")
            p.write_bytes(chunk); outs.append(p); idx += 1
    manifest = out_path(out_dir, src.name + ".تحقق.json")
    manifest.write_text(json.dumps({"name": src.name, "size": os.path.getsize(src),
                                    "sha256": _hash(src), "parts": len(outs)},
                                   ensure_ascii=False), encoding="utf-8")
    outs.append(manifest)
    return result(outs, f"تم تقسيم الملف إلى {len(outs)-1} جزء مع ملف تحقق")

def join_parts(first_part, out_dir):
    src = require_file(first_part)
    base_name = re.sub(r"\.\d{3}$", "", src.name)
    folder = src.parent
    parts = sorted(folder.glob(base_name + ".[0-9][0-9][0-9]"))
    if not parts:
        raise ValueError("لم يتم العثور على الأجزاء")
    dest = out_path(out_dir, base_name)
    with open(dest, "wb") as fout:
        for part in parts:
            fout.write(part.read_bytes())
    manifest = folder / (base_name + ".تحقق.json")
    msg = f"تم جمع {len(parts)} جزء"
    if manifest.exists():
        info = json.loads(manifest.read_text(encoding="utf-8"))
        ok = _hash(dest) == info.get("sha256")
        msg += " والبصمة مطابقة" if ok else " لكن البصمة غير مطابقة"
        if not ok:
            raise ValueError(msg)
    return result([dest], msg)

# صيغة التشفير الخاصة: ترويسة ثم ملح ثم نونص ثم بيانات مشفرة
MAGIC = b"FWENC1\n"

def encrypt_file(file, out_dir, password):
    if not password:
        raise ValueError("اكتب كلمة مرور")
    from cryptography.hazmat.primitives.kdf.pbkdf2 import PBKDF2HMAC
    from cryptography.hazmat.primitives import hashes
    from cryptography.hazmat.primitives.ciphers.aead import AESGCM
    src = require_file(file)
    salt, nonce = os.urandom(16), os.urandom(12)
    key = PBKDF2HMAC(hashes.SHA256(), 32, salt, 200_000).derive(password.encode("utf-8"))
    data = AESGCM(key).encrypt(nonce, src.read_bytes(), MAGIC)
    p = out_path(out_dir, src.name + ".مشفر")
    p.write_bytes(MAGIC + salt + nonce + data)
    return result([p], "تم تشفير الملف ولا يفتح إلا بهذه الأداة وكلمتك")

def decrypt_file(file, out_dir, password):
    from cryptography.hazmat.primitives.kdf.pbkdf2 import PBKDF2HMAC
    from cryptography.hazmat.primitives import hashes
    from cryptography.hazmat.primitives.ciphers.aead import AESGCM
    from cryptography.exceptions import InvalidTag
    src = require_file(file); raw = src.read_bytes()
    if not raw.startswith(MAGIC):
        raise ValueError("هذا الملف ليس مشفرًا بهذه الأداة")
    salt, nonce, data = raw[len(MAGIC):len(MAGIC)+16], raw[len(MAGIC)+16:len(MAGIC)+28], raw[len(MAGIC)+28:]
    key = PBKDF2HMAC(hashes.SHA256(), 32, salt, 200_000).derive(password.encode("utf-8"))
    try:
        plain = AESGCM(key).decrypt(nonce, data, MAGIC)
    except InvalidTag:
        raise ValueError("كلمة المرور غير صحيحة")
    name = src.name[:-len(".مشفر")] if src.name.endswith(".مشفر") else src.stem
    p = out_path(out_dir, name); p.write_bytes(plain)
    return result([p], "تم فك تشفير الملف")

def file_info(file, out_dir):
    src = require_file(file); st = src.stat()
    lines = [f"الاسم: {src.name}", f"المسار: {src}", f"الحجم: {human_size(st.st_size)}",
             f"الامتداد: {src.suffix or 'بدون'}",
             f"آخر تعديل: {datetime.datetime.fromtimestamp(st.st_mtime)}",
             f"تاريخ الإنشاء: {datetime.datetime.fromtimestamp(st.st_ctime)}",
             f"البصمة: {_hash(src)}"]
    p = out_path(out_dir, "معلومات-الملف.txt")
    p.write_text("\n".join(lines), encoding="utf-8")
    return result([p], "\n".join(lines))

def cleanup_suggest(folder, out_dir):
    base = Path(folder); junk_ext = {".tmp", ".temp", ".log", ".bak", ".old", ".cache"}
    found = []
    for p in base.rglob("*"):
        if p.is_file() and (p.suffix.lower() in junk_ext or p.stat().st_size == 0):
            found.append(p)
    total = sum(p.stat().st_size for p in found)
    lines = [f"{human_size(p.stat().st_size)}\t{p}" for p in found]
    out = out_path(out_dir, "اقتراح-التنظيف.txt")
    out.write_text("\n".join(lines) or "لا توجد ملفات مقترحة للحذف", encoding="utf-8")
    return result([out], f"تم اقتراح {len(found)} ملف بحجم {human_size(total)} دون حذف أي شيء")

CATEGORIES = {"صور": {".jpg", ".jpeg", ".png", ".gif", ".webp", ".bmp", ".tiff"},
              "مستندات": {".pdf", ".docx", ".xlsx", ".pptx", ".txt", ".md", ".csv"},
              "مقاطع": {".mp4", ".mkv", ".mov", ".avi", ".webm"},
              "صوت": {".mp3", ".wav", ".m4a", ".ogg", ".flac"},
              "أرشيف": {".zip", ".tar", ".gz", ".bz2", ".xz", ".rar", ".7z"}}

def organize_folder(folder, out_dir, move=False):
    base = Path(folder)
    if not base.is_dir():
        raise ValueError("المجلد غير موجود")
    outs = []; counts = {}
    for p in sorted(base.iterdir()):
        if not p.is_file():
            continue
        cat = next((c for c, exts in CATEGORIES.items() if p.suffix.lower() in exts), "أخرى")
        dest_dir = ensure_dir(Path(out_dir) / cat)
        dest = out_path(dest_dir, p.name)
        if move:
            shutil.move(str(p), str(dest))
        else:
            shutil.copy2(p, dest)
        outs.append(dest); counts[cat] = counts.get(cat, 0) + 1
    summary = "، ".join(f"{k}: {v}" for k, v in counts.items())
    return result(outs, f"تم تنظيم {len(outs)} ملف ({summary})")

class FolderWatcher:
    """مراقبة مجلد وتحويل الصور الجديدة أو نسخها تلقائيًا."""
    def __init__(self, folder, out_dir, action="organize", interval=3.0):
        self.folder, self.out_dir, self.action = Path(folder), Path(out_dir), action
        self.interval = interval; self.seen = set(); self.stop_flag = threading.Event()
        self.thread = None; self.processed = []

    def scan_once(self):
        done = []
        for p in sorted(self.folder.iterdir()):
            if not p.is_file() or str(p) in self.seen:
                continue
            self.seen.add(str(p))
            try:
                if self.action == "images_pdf" and p.suffix.lower() in CATEGORIES["صور"]:
                    from .pdf_tools import images_to_pdf
                    r = images_to_pdf([str(p)], str(self.out_dir))
                elif self.action == "zip":
                    from .archive_tools import create_zip
                    r = create_zip([str(p)], str(self.out_dir), name=p.stem)
                else:
                    cat = next((c for c, e in CATEGORIES.items() if p.suffix.lower() in e), "أخرى")
                    dest = out_path(ensure_dir(self.out_dir / cat), p.name)
                    shutil.copy2(p, dest); r = {"outputs": [str(dest)]}
                done.extend(r["outputs"]); self.processed.extend(r["outputs"])
            except Exception:
                continue
        return done

    def start(self):
        def loop():
            while not self.stop_flag.wait(self.interval):
                self.scan_once()
        self.thread = threading.Thread(target=loop, daemon=True); self.thread.start()

    def stop(self):
        self.stop_flag.set()

def watch_folder(folder, out_dir, action="organize", seconds=10):
    watcher = FolderWatcher(folder, out_dir, action=action, interval=1.0)
    watcher.scan_once()
    watcher.start()
    time.sleep(max(1, min(int(seconds), 3600)))
    watcher.stop(); watcher.scan_once()
    return result(watcher.processed, f"تمت معالجة {len(watcher.processed)} ملف أثناء المراقبة")

def smart_rename(files, out_dir):
    outs = []
    for f in files:
        src = require_file(f)
        stamp = datetime.datetime.fromtimestamp(src.stat().st_mtime).strftime("%Y-%m-%d")
        dest = out_path(out_dir, f"{src.stem}-{stamp}{src.suffix}")
        shutil.copy2(src, dest); outs.append(dest)
    return result(outs, f"تمت تسمية {len(outs)} ملف بالتاريخ")
