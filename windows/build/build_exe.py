# -*- coding: utf-8 -*-

# وحدة تحكم ويندوز قد تكون cp1252؛ إعادة ضبط الإخراج قبل أي طباعة.
import sys as _sys
for _stream in (_sys.stdout, _sys.stderr):
    try:
        if _stream is not None:
            _stream.reconfigure(encoding="utf-8", errors="replace")
    except Exception:
        pass
"""بناء ENERGY.exe واحد على ويندوز حقيقي.

الخطوات: جلب محرك الوسائط الرسمي إن غاب، تجميع الملف الواحد،
توليد بصمته لملف التحديث. يشغّل من جذر windows:
    python build/build_exe.py

وضع الجلب فقط لجلب المحرك قبل الاختبارات، حتى يرى سجل الأدوات
محرك الوسائط نفسه الذي سيضمّن في الملف التنفيذي:
    python build/build_exe.py --fetch-ffmpeg-only
"""
import hashlib
import shutil
import subprocess
import sys
import urllib.request
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BIN = ROOT / "bin"
DIST = ROOT / "dist"
FFMPEG_URL = "https://www.gyan.dev/ffmpeg/builds/ffmpeg-release-essentials.zip"


def ensure_ffmpeg():
    """جلب محرك الوسائط إلى bin/ إن غاب، والتحقق أنه يعمل فعلًا.

    أدوات الصوت والمقاطع (٤٠٠ أداة) ووصفاتها (٣) لا تدخل سجل
    الأدوات إلا بوجود المحرك، فغيابه قبل الاختبارات يخفض العدد
    من 10046 إلى 9643. لذلك يجلب سير العمل المحرك قبل الاختبارات،
    وهو المحرك نفسه الذي يضمّنه التجميع داخل الملف التنفيذي.
    """
    if not sys.platform.startswith("win"):
        print("not Windows: skipping ffmpeg.exe download")
        return
    if not (BIN / "ffmpeg.exe").exists():
        BIN.mkdir(parents=True, exist_ok=True)
        archive = BIN / "ffmpeg-release-essentials.zip"
        print("downloading media engine:", FFMPEG_URL)
        urllib.request.urlretrieve(FFMPEG_URL, archive)
        try:
            with zipfile.ZipFile(archive) as bundle:
                for name in bundle.namelist():
                    base = Path(name).name
                    if base in ("ffmpeg.exe", "ffprobe.exe") and "/bin/" in name:
                        with bundle.open(name) as src, open(BIN / base, "wb") as dst:
                            shutil.copyfileobj(src, dst)
                        print("extracted", base)
        finally:
            archive.unlink(missing_ok=True)
    if not (BIN / "ffmpeg.exe").exists():
        raise SystemExit("ffmpeg.exe was not extracted")
    proc = subprocess.run([str(BIN / "ffmpeg.exe"), "-version"],
                          capture_output=True, text=True)
    first = (proc.stdout or proc.stderr).strip().splitlines()
    print("media engine ready:", first[0] if first else "ffmpeg.exe")
    if proc.returncode != 0:
        raise SystemExit("ffmpeg.exe downloaded but does not run")


def main():
    if "--fetch-ffmpeg-only" in sys.argv:
        ensure_ffmpeg()
        return 0
    # الأصول الثنائية محفوظة مشفرة نصيًا في المستودع؛ فكّها أولًا
    sys.path.insert(0, str(ROOT / "build"))
    import restore_assets
    restore_assets.main()
    ensure_ffmpeg()
    subprocess.run(
        [sys.executable, "-m", "PyInstaller", "--noconfirm", "--clean",
         "--distpath", str(DIST), "--workpath", str(ROOT / "build" / "work"),
         str(ROOT / "build" / "ENERGY.spec")],
        check=True, cwd=ROOT)
    exe = DIST / ("ENERGY.exe" if sys.platform.startswith("win") else "ENERGY")
    if not exe.exists():
        raise SystemExit(f"build output missing: {exe}")
    digest = hashlib.sha256(exe.read_bytes()).hexdigest()
    sha_file = DIST / "ENERGY.exe.sha256"
    sha_file.write_text(f"{digest}  ENERGY.exe\n", encoding="utf-8")
    print(f"built {exe} ({exe.stat().st_size / 1048576:.1f} MB)")
    print(f"sha256 {digest}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
