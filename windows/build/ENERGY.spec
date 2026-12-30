# -*- mode: python ; coding: utf-8 -*-
"""مواصفات تجميع ENERGY ملفًا تنفيذيًا ويندوز واحدًا.

يبنى على ويندوز حقيقي فقط؛ التجميع المتقاطع من لينكس غير مدعوم.
الناتج: dist/ENERGY.exe يعمل بالنقر المزدوج دون تثبيت، ويضم
الواجهة وكل الأدوات والذكاء المدمج ومحرك الوسائط والأصول والخط.
بيانات المستخدم خارج الملف في مجلد ويندوز المعتاد.
"""
import os
import sys
from pathlib import Path

from PyInstaller.utils.hooks import collect_all, collect_submodules

ROOT = Path(SPECPATH).parent
IS_WINDOWS = sys.platform.startswith("win")

datas = [(str(ROOT / "assets"), "assets")]
binaries = []
hiddenimports = collect_submodules("core") + [
    "yt_dlp", "pymupdf", "fitz", "docx", "openpyxl", "pptx",
    "cryptography", "pyzipper", "qrcode", "barcode",
    "arabic_reshaper", "bidi", "bidi.algorithm", "psutil",
    "PIL", "PIL.Image", "lxml", "lxml.etree",
]
for package in ("yt_dlp", "pymupdf", "barcode", "qrcode", "pptx", "docx"):
    pkg_datas, pkg_binaries, pkg_hidden = collect_all(package)
    datas += pkg_datas
    binaries += pkg_binaries
    hiddenimports += pkg_hidden

# محرك الوسائط داخل الملف الواحد؛ build_exe.py يجلبه قبل التجميع
# ffprobe وحده اختياري في الكود وله بديل، فلا يضمّن توفيرًا للحجم
for name in ("ffmpeg.exe", "ffmpeg"):
    candidate = ROOT / "bin" / name
    if candidate.exists():
        binaries.append((str(candidate), "bin"))
if IS_WINDOWS and not (ROOT / "bin" / "ffmpeg.exe").exists():
    raise SystemExit("bin/ffmpeg.exe missing; run build/build_exe.py")

a = Analysis(
    [str(ROOT / "app.py")],
    pathex=[str(ROOT)],
    binaries=binaries,
    datas=datas,
    hiddenimports=sorted(set(hiddenimports)),
    hookspath=[],
    runtime_hooks=[],
    excludes=[
        "tkinter", "matplotlib", "numpy", "onnxruntime", "pytest",
        "PySide6.QtWebEngineCore", "PySide6.QtWebEngineWidgets",
        "PySide6.QtMultimedia", "PySide6.Qt3DCore", "PySide6.QtCharts",
    ],
    noarchive=False,
)
pyz = PYZ(a.pure)

exe = EXE(
    pyz,
    a.scripts,
    a.binaries,
    a.datas,
    [],
    name="ENERGY",
    debug=False,
    bootloader_ignore_signals=False,
    strip=False,
    upx=False,  # بلا ضغط تنفيذي: يقلل إنذارات الحماية الكاذبة
    console=False,  # تطبيق نافذة أصلي بلا نافذة سوداء
    disable_windowed_traceback=False,
    argv_emulation=False,
    target_arch=None,
    codesign_identity=None,
    entitlements_file=None,
    icon=str(ROOT / "assets" / "icon.ico") if IS_WINDOWS else None,
    version=str(ROOT / "build" / "version_info.txt") if IS_WINDOWS else None,
)
