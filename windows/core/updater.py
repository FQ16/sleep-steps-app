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
import shutil
import subprocess
import sys
import time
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


BACKUP_SUFFIX = ".backup"
STAGED_SUFFIX = ".new"
FAILED_SUFFIX = ".failed"


def _is_lock_error(exc):
    """خطأ قفل ويندوز: الملف مستخدم من عملية أخرى (WinError 32/33/5)."""
    return getattr(exc, "winerror", None) in (5, 32, 33) or isinstance(
        exc, PermissionError)


def rename_with_retry(src, dst, rename=os.rename, attempts=50,
                      delay=0.2, sleep=time.sleep):
    """إعادة تسمية مع إعادة محاولة عند قفل ويندوز المؤقت.

    ويندوز يسمح بإعادة تسمية ملف تنفيذي يعمل، لكنه يمنع الكتابة
    فوقه أو حذفه (WinError 32). لذلك الاستبدال كله بإعادة التسمية
    إلى أسماء غير موجودة، لا بالنسخ فوق الملف العامل.
    """
    last = None
    for attempt in range(max(1, attempts)):
        try:
            rename(src, dst)
            return
        except OSError as exc:
            last = exc
            if not _is_lock_error(exc) or attempt == attempts - 1:
                raise
            sleep(delay)
    raise last  # pragma: no cover


def _clear_path(path, rename=os.rename, attempts=10, delay=0.2,
                sleep=time.sleep):
    """يخلي مسارًا قبل إعادة التسمية إليه دون حذف ملف مقفل.

    إن كان الملف مقفلًا (نسخة قديمة ما تزال تعمل) يُعاد تسميته
    جانبًا، وهو مسموح على ويندوز، ويُحذف في بدء لاحق.
    """
    path = Path(path)
    if not path.exists():
        return
    for attempt in range(max(1, attempts)):
        try:
            path.unlink()
            return
        except OSError as exc:
            if not _is_lock_error(exc):
                raise
            if attempt < attempts - 1:
                sleep(delay)
    aside = path.with_name(
        f"{path.name}.old-{os.getpid()}-{int(time.time() * 1000)}")
    rename_with_retry(path, aside, rename=rename, sleep=sleep)


def _default_launcher(exe):
    return subprocess.Popen([str(exe)], close_fds=True)


def install_update(new_exe, target_exe, launcher=None, rename=os.rename,
                   sleep=time.sleep, attempts=50, delay=0.2,
                   health_wait=2.0):
    """يثبّت الملف الجديد مكان الحالي بإعادة التسمية ثم يعيد التشغيل.

    يعمل والنسخة الحالية ما تزال تعمل، كما على ويندوز الحقيقي:
    الحالي يصبح ENERGY.exe.backup، والجديد يأخذ مكانه، ثم يُشغّل.
    إن مات الجديد فورًا يُستعاد الاحتياطي ويُشغّل. النسخة الاحتياطية
    لا تُحذف هنا لأنها قد تكون العملية العاملة نفسها؛ تُنظّف في
    البدء التالي عبر cleanup_after_update.
    يرجع True عند نجاح الجديد، وFalse بعد تراجع ناجح.
    """
    new_exe = Path(new_exe)
    target = Path(target_exe)
    backup = target.with_name(target.name + BACKUP_SUFFIX)
    staged = target.with_name(target.name + STAGED_SUFFIX)
    failed = target.with_name(target.name + FAILED_SUFFIX)
    launcher = launcher or _default_launcher

    # تجهيز الجديد بجانب الهدف نفسه حتى تكون إعادة التسمية ذرية
    # على القرص نفسه، لا نسخًا عبر أقراص مختلفة وقت الاستبدال.
    _clear_path(staged, rename=rename, sleep=sleep)
    shutil.copyfile(new_exe, staged)
    _clear_path(backup, rename=rename, sleep=sleep)
    rename_with_retry(target, backup, rename=rename, attempts=attempts,
                      delay=delay, sleep=sleep)
    try:
        rename_with_retry(staged, target, rename=rename,
                          attempts=attempts, delay=delay, sleep=sleep)
    except OSError:
        rename_with_retry(backup, target, rename=rename,
                          attempts=attempts, delay=delay, sleep=sleep)
        raise

    try:
        proc = launcher(target)
    except OSError:
        proc = None
        launch_failed = True
    else:
        launch_failed = False
    if proc is not None and hasattr(proc, "poll"):
        waited = 0.0
        while waited < health_wait:
            if proc.poll() is not None:
                launch_failed = proc.returncode not in (0, None)
                break
            sleep(min(0.1, health_wait - waited))
            waited += 0.1
    if not launch_failed:
        return True

    # تراجع: الفاشل جانبًا (إعادة تسمية، لا حذف وهو ربما يعمل)،
    # والاحتياطي يعود مكانه ويُشغّل.
    _clear_path(failed, rename=rename, sleep=sleep)
    if target.exists():
        rename_with_retry(target, failed, rename=rename,
                          attempts=attempts, delay=delay, sleep=sleep)
    rename_with_retry(backup, target, rename=rename, attempts=attempts,
                      delay=delay, sleep=sleep)
    launcher(target)
    return False


def cleanup_after_update(target_exe=None):
    """يحذف بقايا تحديث سابق بعد بدء النسخة الجديدة بنجاح.

    ما يزال مقفلًا يُترك للبدء التالي دون خطأ.
    """
    target = Path(target_exe) if target_exe else current_exe()
    for suffix in (BACKUP_SUFFIX, FAILED_SUFFIX, STAGED_SUFFIX):
        leftover = target.with_name(target.name + suffix)
        try:
            leftover.unlink(missing_ok=True)
        except OSError:
            pass
    for leftover in target.parent.glob(target.name + "*.old-*"):
        try:
            leftover.unlink(missing_ok=True)
        except OSError:
            pass


def build_apply_script(new_exe, target_exe, pid):
    """سكربت ويندوز احتياطي يستبدل بإعادة التسمية مع إعادة محاولة.

    لا نسخ فوق ملف يعمل أبدًا: move للهدف إلى .backup ثم move
    للجديد مكانه، وتراجع بنفس الطريقة، مع حلقات انتظار عند القفل.
    """
    new_exe = str(new_exe).replace('"', "")
    target_exe = str(target_exe).replace('"', "")
    return f"""@echo off
setlocal
set "NEW={new_exe}"
set "TARGET={target_exe}"
set "BACKUP=%TARGET%.backup"
set "FAILED=%TARGET%.failed"
set /a TRIES=0
:wait
tasklist /FI "PID eq {int(pid)}" 2>nul | find "{int(pid)}" >nul
if not errorlevel 1 (
  set /a TRIES+=1
  if %TRIES% GEQ 120 goto done
  timeout /t 1 /nobreak >nul
  goto wait
)
if exist "%BACKUP%" del /f /q "%BACKUP%" 2>nul
set /a TRIES=0
:rename_old
move /y "%TARGET%" "%BACKUP%" >nul 2>&1
if errorlevel 1 (
  set /a TRIES+=1
  if %TRIES% GEQ 60 goto done
  timeout /t 1 /nobreak >nul
  goto rename_old
)
set /a TRIES=0
:rename_new
move /y "%NEW%" "%TARGET%" >nul 2>&1
if errorlevel 1 (
  set /a TRIES+=1
  if %TRIES% GEQ 60 goto rollback
  timeout /t 1 /nobreak >nul
  goto rename_new
)
start "" "%TARGET%"
timeout /t 3 /nobreak >nul
tasklist /FI "IMAGENAME eq ENERGY.exe" 2>nul | find /I "ENERGY.exe" >nul
if errorlevel 1 goto rollback
goto done
:rollback
if exist "%TARGET%" move /y "%TARGET%" "%FAILED%" >nul 2>&1
move /y "%BACKUP%" "%TARGET%" >nul 2>&1
start "" "%TARGET%"
:done
del /f /q "%~f0"
"""


def apply_update(new_exe, store_home=None):
    """يثبّت التحديث ويشغّل النسخة الجديدة. يرجع True عند النجاح.

    يعمل فقط للنسخة المجمعة على ويندوز؛ غيرها يرجع False بصدق.
    الاستبدال بإعادة تسمية الملف العامل نفسه، فلا يحتاج انتظار
    خروج التطبيق ولا سكربت خارجي. على المتصل إغلاق النسخة
    القديمة بعدها، والاحتياطي يُنظّف عند بدء الجديدة.
    """
    if not is_frozen() or os.name != "nt":
        return False
    try:
        return install_update(new_exe, current_exe())
    except OSError:
        return False
