# -*- coding: utf-8 -*-
"""محدّث ENERGY الداخلي لنسخة الكمبيوتر.

يفحص إصدارات المشروع الرسمية، وينزّل الملف التنفيذي الجديد في
الخلفية، ويتحقق من بصمته قبل أي تطبيق، ثم يستبدل النسخة الحالية
ويعيد التشغيل. بيانات المستخدم في مجلد ويندوز المعتاد خارج الملف
التنفيذي، فلا يمسها التحديث. إن فشل الاستبدال يتراجع للنسخة
السابقة تلقائيًا.

مصدر الإصدارات: إصدارات مستودع المشروع على GitHub بوسم يبدأ بـ
energy-windows-v ويحمل ملفين: ENERGY.exe و ENERGY.exe.sha256
"""
import hashlib
import json
import os
import re
import subprocess
import sys
import urllib.request
from pathlib import Path

REPO = "FQ16/sleep-steps-app"
TAG_PREFIX = "energy-windows-v"
ASSET_EXE = "ENERGY.exe"
ASSET_SHA = "ENERGY.exe.sha256"
API_URL = f"https://api.github.com/repos/{REPO}/releases?per_page=30"
USER_AGENT = "ENERGY-Updater"


def parse_version(text):
    """'2.3.0' أو 'energy-windows-v2.3.0' إلى (2, 3, 0)، أو None."""
    if not text:
        return None
    match = re.search(r"(\d+)\.(\d+)\.(\d+)", str(text))
    if not match:
        return None
    return tuple(int(part) for part in match.groups())


def is_newer(candidate, current):
    cand = parse_version(candidate)
    cur = parse_version(current)
    if cand is None or cur is None:
        return False
    return cand > cur


def _fetch_json(url, opener=None):
    request = urllib.request.Request(
        url, headers={"User-Agent": USER_AGENT,
                      "Accept": "application/vnd.github+json"})
    open_fn = opener or urllib.request.urlopen
    with open_fn(request, timeout=20) as response:
        return json.loads(response.read().decode("utf-8"))


def pick_release(releases, current_version):
    """أحدث إصدار ويندوز أجدد من الحالي ويحمل الملف وبصمته، أو None."""
    best = None
    for release in releases or []:
        if release.get("draft") or release.get("prerelease"):
            continue
        tag = release.get("tag_name", "")
        if not tag.startswith(TAG_PREFIX):
            continue
        version = parse_version(tag)
        if version is None or not is_newer(tag, current_version):
            continue
        assets = {a.get("name"): a.get("browser_download_url")
                  for a in release.get("assets", [])}
        if not assets.get(ASSET_EXE) or not assets.get(ASSET_SHA):
            continue
        if best is None or version > best[0]:
            best = (version, {
                "version": ".".join(str(p) for p in version),
                "tag": tag,
                "exe_url": assets[ASSET_EXE],
                "sha_url": assets[ASSET_SHA],
                "notes": (release.get("body") or "").strip(),
            })
    return best[1] if best else None


def check_for_update(current_version, opener=None, api_url=API_URL):
    """يرجع معلومات الإصدار الأحدث أو None إن لا تحديث.

    يرفع استثناء عند فشل الاتصال ليعرض التطبيق رسالة صادقة.
    """
    releases = _fetch_json(api_url, opener=opener)
    return pick_release(releases, current_version)


def sha256_of(path):
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def _download(url, dest, opener=None, progress=None):
    request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    open_fn = opener or urllib.request.urlopen
    dest = Path(dest)
    dest.parent.mkdir(parents=True, exist_ok=True)
    tmp = dest.with_suffix(dest.suffix + ".part")
    with open_fn(request, timeout=60) as response, open(tmp, "wb") as out:
        total = int(response.headers.get("Content-Length") or 0)
        done = 0
        while True:
            chunk = response.read(1024 * 256)
            if not chunk:
                break
            out.write(chunk)
            done += len(chunk)
            if progress and total:
                progress(done, total)
    tmp.replace(dest)
    return dest


def download_and_verify(info, dest_dir, opener=None, progress=None):
    """ينزّل الإصدار الجديد ويتحقق من بصمته. يرفع ValueError عند عدم التطابق."""
    dest_dir = Path(dest_dir)
    sha_file = _download(info["sha_url"], dest_dir / ASSET_SHA, opener=opener)
    expected = sha_file.read_text(encoding="utf-8", errors="ignore").split()
    if not expected or not re.fullmatch(r"[0-9a-fA-F]{64}", expected[0]):
        raise ValueError("ملف البصمة غير صالح")
    expected = expected[0].lower()
    exe_file = _download(info["exe_url"], dest_dir / ASSET_EXE,
                         opener=opener, progress=progress)
    actual = sha256_of(exe_file)
    if actual != expected:
        exe_file.unlink(missing_ok=True)
        raise ValueError("بصمة الملف المنزّل لا تطابق البصمة الرسمية")
    return exe_file


def is_frozen():
    return bool(getattr(sys, "frozen", False))


def current_exe():
    return Path(sys.executable).resolve()


def update_dir(store_home=None):
    if store_home:
        base = Path(store_home)
    else:
        base = Path(os.environ.get("APPDATA") or Path.home()) / "ENERGY"
    folder = base / "update"
    folder.mkdir(parents=True, exist_ok=True)
    return folder


def build_apply_script(new_exe, target_exe, pid):
    """سكربت ويندوز يستبدل الملف بعد خروج التطبيق مع تراجع آمن."""
    new_exe = str(new_exe).replace('"', "")
    target_exe = str(target_exe).replace('"', "")
    return f"""@echo off
setlocal
set "NEW={new_exe}"
set "TARGET={target_exe}"
set "BACKUP=%TARGET%.bak"
:wait
tasklist /FI "PID eq {int(pid)}" 2>nul | find "{int(pid)}" >nul
if not errorlevel 1 (
  timeout /t 1 /nobreak >nul
  goto wait
)
if exist "%BACKUP%" del /f /q "%BACKUP%"
copy /y "%TARGET%" "%BACKUP%" >nul
copy /y "%NEW%" "%TARGET%" >nul
if errorlevel 1 goto rollback
start "" "%TARGET%"
timeout /t 3 /nobreak >nul
tasklist /FI "IMAGENAME eq ENERGY.exe" 2>nul | find /I "ENERGY.exe" >nul
if errorlevel 1 goto rollback
del /f /q "%BACKUP%" 2>nul
del /f /q "%NEW%" 2>nul
goto done
:rollback
copy /y "%BACKUP%" "%TARGET%" >nul
start "" "%TARGET%"
:done
del /f /q "%~f0"
"""


def apply_update(new_exe, store_home=None):
    """يجهّز الاستبدال وإعادة التشغيل. يرجع True إن بدأ سكربت التحديث.

    يعمل فقط للنسخة المجمعة على ويندوز؛ غيرها يرجع False بصدق.
    على المتصل إغلاق التطبيق بعدها ليكتمل الاستبدال.
    """
    if not is_frozen() or os.name != "nt":
        return False
    folder = update_dir(store_home)
    script = folder / "apply-update.bat"
    script.write_text(
        build_apply_script(new_exe, current_exe(), os.getpid()),
        encoding="utf-8")
    subprocess.Popen(
        ["cmd", "/c", str(script)],
        creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0)
        | getattr(subprocess, "DETACHED_PROCESS", 0),
        close_fds=True)
    return True
