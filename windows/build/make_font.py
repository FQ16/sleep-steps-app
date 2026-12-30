# -*- coding: utf-8 -*-
"""بناء خط ENERGY المدمج: عربي ولاتيني ورموز في ملف واحد.

العيب الذي يصلحه: الخط العربي وحده لا يحوي حروفًا لاتينية، فظهر
اسم التطبيق وكل نص إنجليزي مربعات فارغة على ويندوز الحقيقي،
وسلسلة البدائل في ورقة الأنماط لم تنقذ العناوين ذات الخط الصريح.

المصادر خطوط Noto مفتوحة الرخصة (OFL): العربي المضمّن أصلًا في
assets، واللاتيني والرموز من خطوط النظام وقت البناء. الناتج
assets/ENERGY-Sans.ttf بعائلة واحدة اسمها ENERGY Sans.

يشغّل يدويًا عند الحاجة فقط، لا في خط البناء:
    python windows/build/make_font.py
"""
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ARABIC = ROOT / "assets" / "NotoSansArabic-Regular.ttf"
OUTPUT = ROOT / "assets" / "ENERGY-Sans.ttf"
SYSTEM_FONTS = [
    Path("/usr/share/fonts/truetype/noto"),
    Path("C:/Windows/Fonts"),
]
LATIN_RANGES = ("U+0020-007E,U+00A0-00FF,U+2010-2027,U+2030-205E,"
                "U+2190-21FF,U+25A0-25FF,U+2600-27BF")
SYMBOL_RANGES = "U+2190-21FF,U+2300-23FF,U+25A0-25FF,U+2600-27BF,U+2B00-2BFF"


def find_font(name):
    for folder in SYSTEM_FONTS:
        candidate = folder / name
        if candidate.exists():
            return candidate
    raise SystemExit(f"missing source font: {name}")


def subset(source, ranges, target):
    subprocess.run(
        [sys.executable, "-m", "fontTools.subset", str(source),
         f"--output-file={target}", f"--unicodes={ranges}",
         "--layout-features=*"],
        check=True)


def rename(font_path):
    from fontTools.ttLib import TTFont
    font = TTFont(str(font_path))
    names = {1: "ENERGY Sans", 2: "Regular", 3: "ENERGY Sans Regular",
             4: "ENERGY Sans Regular", 6: "ENERGY-Sans-Regular",
             16: "ENERGY Sans", 17: "Regular"}
    for name_id, value in names.items():
        font["name"].setName(value, name_id, 3, 1, 0x409)
        font["name"].setName(value, name_id, 1, 0, 0)
    font.save(str(font_path))


def main():
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        parts = [ARABIC]
        latin = tmp / "latin.ttf"
        subset(find_font("NotoSans-Regular.ttf"), LATIN_RANGES, latin)
        parts.append(latin)
        for index, name in enumerate(
                ("NotoSansSymbols-Regular.ttf",
                 "NotoSansSymbols2-Regular.ttf")):
            part = tmp / f"symbols{index}.ttf"
            subset(find_font(name), SYMBOL_RANGES, part)
            parts.append(part)
        subprocess.run(
            [sys.executable, "-m", "fontTools.merge",
             *[str(p) for p in parts], f"--output-file={OUTPUT}"],
            check=True)
    rename(OUTPUT)
    print("wrote", OUTPUT, OUTPUT.stat().st_size)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
