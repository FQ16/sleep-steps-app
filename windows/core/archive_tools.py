# -*- coding: utf-8 -*-
"""الأرشيف: ضغط وفك ومعاينة واختبار سلامة مع منع الخروج عن المجلد."""
import os, zipfile, tarfile, gzip, bz2, lzma, shutil
from pathlib import Path
from .common import out_path, result, require_file, human_size, ensure_dir

def _collect(files):
    items = []
    for f in files:
        p = Path(f)
        if p.is_dir():
            for sub in sorted(p.rglob("*")):
                if sub.is_file():
                    items.append((sub, str(Path(p.name) / sub.relative_to(p))))
        elif p.is_file():
            items.append((p, p.name))
        else:
            raise FileNotFoundError(f"غير موجود: {f}")
    if not items:
        raise ValueError("لا توجد ملفات للضغط")
    return items

def create_zip(files, out_dir, level=6, name="أرشيف"):
    items = _collect(files)
    p = out_path(out_dir, f"{name}.zip")
    with zipfile.ZipFile(p, "w", zipfile.ZIP_DEFLATED, compresslevel=int(level)) as z:
        for src, arc in items:
            z.write(src, arc)
    return result([p], f"تم ضغط {len(items)} ملف بحجم {human_size(os.path.getsize(p))}")

def create_tar(files, out_dir, fmt="gz", level=6, name="أرشيف"):
    items = _collect(files)
    mode = {"tar": "w", "gz": "w:gz", "bz2": "w:bz2", "xz": "w:xz"}[fmt]
    ext = "tar" if fmt == "tar" else f"tar.{fmt}"
    p = out_path(out_dir, f"{name}.{ext}")
    kw = {}
    if fmt == "gz":
        kw["compresslevel"] = int(level)
    elif fmt == "xz":
        kw["preset"] = int(level)
    with tarfile.open(p, mode, **kw) as t:
        for src, arc in items:
            t.add(src, arcname=arc)
    return result([p], f"تم ضغط {len(items)} ملف بحجم {human_size(os.path.getsize(p))}")

def create_zip_password(files, out_dir, password, name="أرشيف-محمي"):
    if not password:
        raise ValueError("اكتب كلمة مرور")
    import pyzipper
    items = _collect(files)
    p = out_path(out_dir, f"{name}.zip")
    with pyzipper.AESZipFile(p, "w", compression=pyzipper.ZIP_DEFLATED,
                             encryption=pyzipper.WZ_AES) as z:
        z.setpassword(password.encode("utf-8"))
        for src, arc in items:
            z.write(src, arc)
    return result([p], "تم إنشاء أرشيف محمي بتشفير قوي")

def compress_single(file, out_dir, fmt="gz", level=6):
    src = require_file(file)
    p = out_path(out_dir, src.name + "." + fmt)
    opener = {"gz": gzip.open, "bz2": bz2.open, "xz": lzma.open}[fmt]
    kw = {"preset": int(level)} if fmt == "xz" else {"compresslevel": int(level)}
    with open(src, "rb") as fin, opener(p, "wb", **kw) as fout:
        shutil.copyfileobj(fin, fout)
    return result([p], f"الحجم قبل {human_size(os.path.getsize(src))} وبعد {human_size(os.path.getsize(p))}")

def _is_zip(p):
    return zipfile.is_zipfile(p)

def list_contents(file, out_dir, password=""):
    src = require_file(file); lines = []
    if _is_zip(src):
        with zipfile.ZipFile(src) as z:
            for i in z.infolist():
                lines.append(f"{i.filename}\t{human_size(i.file_size)}")
    elif tarfile.is_tarfile(src):
        with tarfile.open(src) as t:
            for m in t.getmembers():
                lines.append(f"{m.name}\t{human_size(m.size)}")
    else:
        raise ValueError("صيغة أرشيف غير مدعومة للمعاينة")
    p = out_path(out_dir, "محتوى-الأرشيف.txt")
    p.write_text("\n".join(lines), encoding="utf-8")
    return result([p], f"يحتوي الأرشيف على {len(lines)} عنصر\n" + "\n".join(lines[:15]))

def _safe_target(base, name):
    target = (Path(base) / name).resolve()
    if not str(target).startswith(str(Path(base).resolve())):
        raise ValueError("الأرشيف يحتوي مسارًا خطيرًا وتم إيقاف الفك")
    return target

def extract(file, out_dir, password="", selected=""):
    src = require_file(file)
    dest = ensure_dir(Path(out_dir) / (src.stem.replace(".tar", "") + "-مفكوك"))
    wanted = [s.strip() for s in str(selected).split(",") if s.strip()]
    outs = []
    name_lower = src.name.lower()
    if name_lower.endswith((".gz", ".bz2", ".xz")) and not name_lower.endswith(
            (".tar.gz", ".tar.bz2", ".tar.xz", ".tgz")) and not tarfile.is_tarfile(src):
        opener = gzip.open if name_lower.endswith(".gz") else bz2.open if name_lower.endswith(".bz2") else lzma.open
        target = dest / src.name.rsplit(".", 1)[0]
        with opener(src, "rb") as fin, open(target, "wb") as fout:
            shutil.copyfileobj(fin, fout)
        return result([target], "تم فك الملف")
    if _is_zip(src):
        try:
            import pyzipper
            zf = pyzipper.AESZipFile(src)
        except Exception:
            zf = zipfile.ZipFile(src)
        with zf as z:
            if password:
                z.setpassword(password.encode("utf-8"))
            for info in z.infolist():
                if wanted and info.filename not in wanted:
                    continue
                target = _safe_target(dest, info.filename)
                if info.is_dir():
                    target.mkdir(parents=True, exist_ok=True); continue
                target.parent.mkdir(parents=True, exist_ok=True)
                try:
                    data = z.read(info.filename)
                except RuntimeError:
                    raise ValueError("كلمة مرور الأرشيف غير صحيحة أو مفقودة")
                target.write_bytes(data); outs.append(target)
    elif tarfile.is_tarfile(src):
        with tarfile.open(src) as t:
            for m in t.getmembers():
                if wanted and m.name not in wanted:
                    continue
                target = _safe_target(dest, m.name)
                if m.isdir():
                    target.mkdir(parents=True, exist_ok=True); continue
                if not m.isfile():
                    continue
                target.parent.mkdir(parents=True, exist_ok=True)
                f = t.extractfile(m)
                if f:
                    target.write_bytes(f.read()); outs.append(target)
    else:
        raise ValueError("صيغة أرشيف غير مدعومة")
    if not outs:
        raise ValueError("لم يتم استخراج أي ملف")
    return result(outs, f"تم استخراج {len(outs)} ملف")

def extract_selected(file, out_dir, selected="", password=""):
    if not str(selected).strip():
        raise ValueError("اكتب أسماء الملفات المطلوبة مفصولة بفواصل")
    return extract(file, out_dir, password=password, selected=selected)

def test_integrity(file, out_dir, password=""):
    src = require_file(file)
    if _is_zip(src):
        with zipfile.ZipFile(src) as z:
            if password:
                z.setpassword(password.encode("utf-8"))
            bad = z.testzip()
        msg = "الأرشيف سليم" if bad is None else f"يوجد ملف تالف: {bad}"
    elif tarfile.is_tarfile(src):
        with tarfile.open(src) as t:
            count = 0
            for m in t.getmembers():
                if m.isfile():
                    f = t.extractfile(m)
                    while f.read(65536):
                        pass
                    count += 1
        msg = f"الأرشيف سليم ويحتوي {count} ملف"
    else:
        raise ValueError("صيغة غير مدعومة للاختبار")
    p = out_path(out_dir, "نتيجة-الفحص.txt"); p.write_text(msg, encoding="utf-8")
    return result([p], msg)

def split_archive(file, out_dir, part_mb=10.0):
    src = require_file(file)
    size = max(0.01, float(part_mb)) * 1024 * 1024
    outs = []; idx = 1
    with open(src, "rb") as fin:
        while True:
            chunk = fin.read(int(size))
            if not chunk:
                break
            p = out_path(out_dir, f"{src.name}.{idx:03d}")
            p.write_bytes(chunk); outs.append(p); idx += 1
    return result(outs, f"تم تقسيم الأرشيف إلى {len(outs)} جزء وتجمع بالأداة نفسها")
