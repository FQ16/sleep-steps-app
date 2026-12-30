# -*- coding: utf-8 -*-
"""أدوات حسابية ونصية خفيفة: وحدات، أنظمة عد، ألوان، ترميز، حاسبات، مولدات.

كل دالة هنا تنفذ عملية حقيقية وتكتب نتيجتها في ملف داخل مجلد الإخراج،
وتعيد رسالة عربية واضحة. المصفوفات في سجل الأدوات تبني أداة مستقلة
لكل زوج تحويل أو إعداد جاهز، وكلها تمر بهذه الدوال نفسها.
"""
import base64, binascii, colorsys, datetime, hashlib, hmac, html, json, math
import quopri, re, secrets, string, unicodedata, uuid, zlib
from collections import Counter
from pathlib import Path
from urllib.parse import quote, unquote

from .common import out_path, result, require_file

def _write(out_dir, slug, content, message=None, extra=None):
    p = out_path(out_dir, slug + ".txt")
    p.write_text(str(content), encoding="utf-8")
    return result([p], message if message is not None else str(content), extra or {})

def fmt_num(v):
    if isinstance(v, float):
        if v == int(v) and abs(v) < 1e15:
            return str(int(v))
        return f"{v:.10g}"
    return str(v)

# ---------------------------------------------------------------- الوحدات
# كل وحدة: (المفتاح، الاسم العربي، الاسم الإنجليزي، المعامل نحو وحدة الأساس)
UNIT_CATEGORIES = {
    "length": ("طول", "Length", [
        ("mm", "مليمتر", "millimeter", 0.001), ("cm", "سنتيمتر", "centimeter", 0.01),
        ("m", "متر", "meter", 1), ("km", "كيلومتر", "kilometer", 1000),
        ("in", "بوصة", "inch", 0.0254), ("ft", "قدم", "foot", 0.3048),
        ("yd", "ياردة", "yard", 0.9144), ("mi", "ميل", "mile", 1609.344),
        ("nmi", "ميل بحري", "nautical mile", 1852), ("um", "ميكرومتر", "micrometer", 1e-6),
        ("nm", "نانومتر", "nanometer", 1e-9), ("dm", "ديسيمتر", "decimeter", 0.1),
        ("hm", "هكتومتر", "hectometer", 100), ("dam", "ديكامتر", "decameter", 10),
        ("fathom", "قامة بحرية", "fathom", 1.8288), ("chain", "سلسلة قياس", "chain", 20.1168),
        ("furlong", "فيرلونج", "furlong", 201.168), ("league", "فرسخ", "league", 4828.032),
        ("pt", "نقطة طباعة", "point", 0.0254 / 72), ("pica", "بيكا", "pica", 0.0254 / 6),
        ("hand", "قبضة حصان", "hand", 0.1016), ("span", "شبر", "span", 0.2286),
        ("cubit", "ذراع", "cubit", 0.4572), ("au", "وحدة فلكية", "astronomical unit", 149597870700),
        ("ly", "سنة ضوئية", "light year", 9460730472580800), ("pc", "فرسخ فلكي", "parsec", 3.0856775814913673e16),
    ]),
    "mass": ("وزن وكتلة", "Mass", [
        ("mg", "مليجرام", "milligram", 1e-6), ("g", "جرام", "gram", 0.001),
        ("kg", "كيلوجرام", "kilogram", 1), ("t", "طن", "tonne", 1000),
        ("lb", "رطل", "pound", 0.45359237), ("oz", "أوقية", "ounce", 0.028349523125),
        ("stone", "حجر بريطاني", "stone", 6.35029318), ("uston", "طن أمريكي", "US ton", 907.18474),
        ("ukton", "طن بريطاني", "UK ton", 1016.0469088), ("carat", "قيراط", "carat", 0.0002),
        ("grain", "حبة قمح", "grain", 6.479891e-5), ("dram", "درهم إنجليزي", "dram", 0.0017718451953125),
        ("quintal", "قنطار", "quintal", 100), ("ug", "ميكروجرام", "microgram", 1e-9),
        ("troyoz", "أوقية تروي", "troy ounce", 0.0311034768), ("slug", "سلج", "slug", 14.59390294),
    ]),
    "area": ("مساحة", "Area", [
        ("mm2", "مليمتر مربع", "square millimeter", 1e-6), ("cm2", "سنتيمتر مربع", "square centimeter", 1e-4),
        ("m2", "متر مربع", "square meter", 1), ("km2", "كيلومتر مربع", "square kilometer", 1e6),
        ("ha", "هكتار", "hectare", 1e4), ("acre", "أكر", "acre", 4046.8564224),
        ("ft2", "قدم مربعة", "square foot", 0.09290304), ("in2", "بوصة مربعة", "square inch", 0.00064516),
        ("yd2", "ياردة مربعة", "square yard", 0.83612736), ("mi2", "ميل مربع", "square mile", 2589988.110336),
        ("feddan", "فدان", "feddan", 4200.83), ("dunum", "دونم", "dunum", 1000),
        ("are", "آر", "are", 100), ("barn", "بارن", "barn", 1e-28),
    ]),
    "volume": ("حجم وسعة", "Volume", [
        ("ml", "مليلتر", "milliliter", 0.001), ("l", "لتر", "liter", 1),
        ("m3", "متر مكعب", "cubic meter", 1000), ("cm3", "سنتيمتر مكعب", "cubic centimeter", 0.001),
        ("gal_us", "جالون أمريكي", "US gallon", 3.785411784), ("gal_uk", "جالون بريطاني", "UK gallon", 4.54609),
        ("cup_us", "كوب أمريكي", "US cup", 0.2365882365), ("tbsp", "ملعقة كبيرة", "tablespoon", 0.01478676478125),
        ("tsp", "ملعقة صغيرة", "teaspoon", 0.00492892159375), ("floz_us", "أوقية سائلة أمريكية", "US fluid ounce", 0.0295735295625),
        ("floz_uk", "أوقية سائلة بريطانية", "UK fluid ounce", 0.0284130625),
        ("pt_us", "باينت أمريكي", "US pint", 0.473176473), ("qt_us", "كوارت أمريكي", "US quart", 0.946352946),
        ("bbl", "برميل نفط", "oil barrel", 158.987294928), ("ft3", "قدم مكعبة", "cubic foot", 28.316846592),
        ("in3", "بوصة مكعبة", "cubic inch", 0.016387064), ("yd3", "ياردة مكعبة", "cubic yard", 764.554857984),
        ("dl", "ديسيلتر", "deciliter", 0.1), ("cl", "سنتيلتر", "centiliter", 0.01),
        ("hl", "هكتولتر", "hectoliter", 100),
    ]),
    "speed": ("سرعة", "Speed", [
        ("mps", "متر بالثانية", "meter per second", 1), ("kmh", "كيلومتر بالساعة", "kilometer per hour", 1000 / 3600),
        ("mph", "ميل بالساعة", "mile per hour", 0.44704), ("knot", "عقدة", "knot", 1852 / 3600),
        ("fps", "قدم بالثانية", "foot per second", 0.3048), ("mach", "ماخ", "mach", 343),
        ("cms", "سنتيمتر بالثانية", "centimeter per second", 0.01),
        ("mpm", "متر بالدقيقة", "meter per minute", 1 / 60),
        ("kmm", "كيلومتر بالدقيقة", "kilometer per minute", 1000 / 60),
        ("lightspeed", "سرعة الضوء", "speed of light", 299792458),
    ]),
    "time": ("زمن", "Time", [
        ("ns", "نانوثانية", "nanosecond", 1e-9), ("us", "ميكروثانية", "microsecond", 1e-6),
        ("ms", "ملي ثانية", "millisecond", 0.001), ("s", "ثانية", "second", 1),
        ("min", "دقيقة", "minute", 60), ("h", "ساعة", "hour", 3600),
        ("day", "يوم", "day", 86400), ("week", "أسبوع", "week", 604800),
        ("month", "شهر تقريبي", "month (approx)", 2629800), ("year", "سنة", "year", 31557600),
        ("decade", "عقد", "decade", 315576000), ("century", "قرن", "century", 3155760000),
        ("fortnight", "أسبوعان", "fortnight", 1209600), ("quarter", "ربع سنة", "quarter year", 7889400),
    ]),
    "data": ("بيانات رقمية", "Digital data", [
        ("bit", "بت", "bit", 1), ("nibble", "نصف بايت", "nibble", 4),
        ("byte", "بايت", "byte", 8), ("kb", "كيلوبايت عشري", "kilobyte", 8000),
        ("kib", "كيبي بايت", "kibibyte", 8192), ("mb", "ميجابايت عشري", "megabyte", 8e6),
        ("mib", "ميبي بايت", "mebibyte", 8388608), ("gb", "جيجابايت عشري", "gigabyte", 8e9),
        ("gib", "جيبي بايت", "gibibyte", 8589934592), ("tb", "تيرابايت عشري", "terabyte", 8e12),
        ("tib", "تيبي بايت", "tebibyte", 8796093022208), ("pb", "بيتابايت", "petabyte", 8e15),
        ("pib", "بيبي بايت", "pebibyte", 9007199254740992), ("eb", "إكسابايت", "exabyte", 8e18),
        ("kbit", "كيلوبت", "kilobit", 1000), ("mbit", "ميجابت", "megabit", 1e6),
        ("gbit", "جيجابت", "gigabit", 1e9),
    ]),
    "datarate": ("معدل نقل بيانات", "Data rate", [
        ("bps", "بت بالثانية", "bit per second", 1), ("kbps", "كيلوبت بالثانية", "kilobit per second", 1000),
        ("mbps", "ميجابت بالثانية", "megabit per second", 1e6), ("gbps", "جيجابت بالثانية", "gigabit per second", 1e9),
        ("kBps", "كيلوبايت بالثانية", "kilobyte per second", 8000),
        ("mBps", "ميجابايت بالثانية", "megabyte per second", 8e6),
        ("gBps", "جيجابايت بالثانية", "gigabyte per second", 8e9),
        ("kibps", "كيبي بت بالثانية", "kibibit per second", 1024),
        ("mibps", "ميبي بت بالثانية", "mebibit per second", 1048576),
    ]),
    "pressure": ("ضغط", "Pressure", [
        ("pa", "باسكال", "pascal", 1), ("kpa", "كيلوباسكال", "kilopascal", 1000),
        ("mpa", "ميجاباسكال", "megapascal", 1e6), ("bar", "بار", "bar", 1e5),
        ("mbar", "ملي بار", "millibar", 100), ("atm", "ضغط جوي", "atmosphere", 101325),
        ("psi", "رطل لكل بوصة مربعة", "psi", 6894.757293168), ("torr", "تور", "torr", 101325 / 760),
        ("mmhg", "مليمتر زئبق", "millimeter of mercury", 133.322387415),
        ("inhg", "بوصة زئبق", "inch of mercury", 3386.389), ("hpa", "هكتوباسكال", "hectopascal", 100),
        ("kgfcm2", "كيلوجرام قوة لكل سنتيمتر مربع", "kgf per cm2", 98066.5),
    ]),
    "energy": ("طاقة", "Energy", [
        ("j", "جول", "joule", 1), ("kj", "كيلوجول", "kilojoule", 1000),
        ("mj", "ميجاجول", "megajoule", 1e6), ("cal", "سعرة حرارية", "calorie", 4.184),
        ("kcal", "كيلوسعرة", "kilocalorie", 4184), ("wh", "واط ساعة", "watt hour", 3600),
        ("kwh", "كيلوواط ساعة", "kilowatt hour", 3.6e6), ("mwh", "ميجاواط ساعة", "megawatt hour", 3.6e9),
        ("btu", "وحدة حرارية بريطانية", "BTU", 1055.05585262), ("ev", "إلكترون فولت", "electron volt", 1.602176634e-19),
        ("ftlb", "قدم رطل", "foot pound", 1.3558179483314004), ("therm", "ثيرم", "therm", 105505585.262),
        ("erg", "إرج", "erg", 1e-7), ("toe", "طن مكافئ نفطي", "tonne of oil equivalent", 4.1868e10),
    ]),
    "power": ("قدرة", "Power", [
        ("w", "واط", "watt", 1), ("kw", "كيلوواط", "kilowatt", 1000),
        ("mw", "ميجاواط", "megawatt", 1e6), ("gw", "جيجاواط", "gigawatt", 1e9),
        ("hp", "حصان", "horsepower", 745.6998715822702), ("ps", "حصان متري", "metric horsepower", 735.49875),
        ("btuh", "وحدة حرارية بالساعة", "BTU per hour", 0.29307107),
        ("calps", "سعرة بالثانية", "calorie per second", 4.184),
        ("tonref", "طن تبريد", "ton of refrigeration", 3516.852842066667),
    ]),
    "angle": ("زاوية", "Angle", [
        ("deg", "درجة", "degree", 1), ("rad", "راديان", "radian", 180 / math.pi),
        ("grad", "جراديان", "gradian", 0.9), ("turn", "دورة كاملة", "turn", 360),
        ("arcmin", "دقيقة قوسية", "arcminute", 1 / 60), ("arcsec", "ثانية قوسية", "arcsecond", 1 / 3600),
        ("quadrant", "ربع دورة", "quadrant", 90), ("sextant", "سدس دورة", "sextant", 60),
        ("octant", "ثمن دورة", "octant", 45), ("mrad", "ملي راديان", "milliradian", 180 / math.pi / 1000),
    ]),
    "frequency": ("تردد", "Frequency", [
        ("hz", "هرتز", "hertz", 1), ("khz", "كيلوهرتز", "kilohertz", 1000),
        ("mhz", "ميجاهرتز", "megahertz", 1e6), ("ghz", "جيجاهرتز", "gigahertz", 1e9),
        ("thz", "تيراهرتز", "terahertz", 1e12), ("rpm", "دورة بالدقيقة", "revolution per minute", 1 / 60),
        ("rps", "دورة بالثانية", "revolution per second", 1), ("radps", "راديان بالثانية", "radian per second", 1 / (2 * math.pi)),
        ("permin", "مرة بالدقيقة", "per minute", 1 / 60), ("perhour", "مرة بالساعة", "per hour", 1 / 3600),
    ]),
    "force": ("قوة", "Force", [
        ("n", "نيوتن", "newton", 1), ("kn", "كيلونيوتن", "kilonewton", 1000),
        ("lbf", "رطل قوة", "pound force", 4.4482216152605), ("kgf", "كيلوجرام قوة", "kilogram force", 9.80665),
        ("dyn", "داين", "dyne", 1e-5), ("kip", "كيلورطل", "kip", 4448.2216152605),
        ("ozf", "أوقية قوة", "ounce force", 0.27801385095378125), ("tf", "طن قوة", "tonne force", 9806.65),
    ]),
    "torque": ("عزم", "Torque", [
        ("nm", "نيوتن متر", "newton meter", 1), ("knm", "كيلونيوتن متر", "kilonewton meter", 1000),
        ("lbft", "رطل قدم", "pound foot", 1.3558179483314004), ("lbin", "رطل بوصة", "pound inch", 0.1129848290276167),
        ("kgfm", "كيلوجرام قوة متر", "kgf meter", 9.80665), ("ozfin", "أوقية قوة بوصة", "ounce force inch", 0.00706155181422604),
        ("dyncm", "داين سنتيمتر", "dyne centimeter", 1e-7), ("ncm", "نيوتن سنتيمتر", "newton centimeter", 0.01),
    ]),
    "density": ("كثافة", "Density", [
        ("kgm3", "كيلوجرام لكل متر مكعب", "kg per cubic meter", 1),
        ("gcm3", "جرام لكل سنتيمتر مكعب", "g per cubic centimeter", 1000),
        ("gl", "جرام لكل لتر", "g per liter", 1), ("kgl", "كيلوجرام لكل لتر", "kg per liter", 1000),
        ("lbft3", "رطل لكل قدم مكعبة", "lb per cubic foot", 16.01846337396014),
        ("lbin3", "رطل لكل بوصة مكعبة", "lb per cubic inch", 27679.90471020313),
        ("ozin3", "أوقية لكل بوصة مكعبة", "oz per cubic inch", 1729.9940443876956),
        ("tperm3", "طن لكل متر مكعب", "tonne per cubic meter", 1000),
    ]),
    "flow": ("تدفق حجمي", "Volumetric flow", [
        ("lps", "لتر بالثانية", "liter per second", 1), ("lpm", "لتر بالدقيقة", "liter per minute", 1 / 60),
        ("m3ps", "متر مكعب بالثانية", "cubic meter per second", 1000),
        ("m3ph", "متر مكعب بالساعة", "cubic meter per hour", 1000 / 3600),
        ("galpm_us", "جالون أمريكي بالدقيقة", "US gallon per minute", 3.785411784 / 60),
        ("galph_us", "جالون أمريكي بالساعة", "US gallon per hour", 3.785411784 / 3600),
        ("ft3ps", "قدم مكعبة بالثانية", "cubic foot per second", 28.316846592),
        ("ft3pm", "قدم مكعبة بالدقيقة", "cubic foot per minute", 28.316846592 / 60),
        ("mlps", "مليلتر بالثانية", "milliliter per second", 0.001),
        ("bblpd", "برميل باليوم", "barrel per day", 158.987294928 / 86400),
    ]),
    "illuminance": ("إضاءة", "Illuminance", [
        ("lux", "لوكس", "lux", 1), ("fc", "شمعة قدم", "foot candle", 10.763910416709722),
        ("phot", "فوت", "phot", 10000), ("nox", "نوكس", "nox", 0.001),
        ("klux", "كيلولوكس", "kilolux", 1000), ("mlux", "ملي لوكس", "millilux", 0.001),
        ("flambert", "قدم لامبرت", "foot lambert", 3.4262590996350466),
    ]),
    "acceleration": ("تسارع", "Acceleration", [
        ("mps2", "متر بالثانية المربعة", "meter per second squared", 1),
        ("gforce", "تسارع الجاذبية", "standard gravity", 9.80665),
        ("ftps2", "قدم بالثانية المربعة", "foot per second squared", 0.3048),
        ("kmhps", "كيلومتر بالساعة لكل ثانية", "km/h per second", 1000 / 3600),
        ("mphps", "ميل بالساعة لكل ثانية", "mph per second", 0.44704),
        ("gal", "جال", "gal", 0.01), ("cms2", "سنتيمتر بالثانية المربعة", "cm per second squared", 0.01),
    ]),
    "voltage": ("جهد كهربائي", "Voltage", [
        ("uv", "ميكروفولت", "microvolt", 1e-6), ("mv", "ملي فولت", "millivolt", 0.001),
        ("v", "فولت", "volt", 1), ("kv", "كيلوفولت", "kilovolt", 1000),
        ("mv_big", "ميجافولت", "megavolt", 1e6), ("gv", "جيجافولت", "gigavolt", 1e9),
        ("abvolt", "أب فولت", "abvolt", 1e-8), ("statvolt", "ستات فولت", "statvolt", 299.792458),
    ]),
    "current": ("تيار كهربائي", "Electric current", [
        ("ua", "ميكروأمبير", "microampere", 1e-6), ("ma", "ملي أمبير", "milliampere", 0.001),
        ("a", "أمبير", "ampere", 1), ("ka", "كيلوأمبير", "kiloampere", 1000),
        ("ma_big", "ميجاأمبير", "megaampere", 1e6), ("na", "نانوأمبير", "nanoampere", 1e-9),
        ("abamp", "أب أمبير", "abampere", 10), ("statamp", "ستات أمبير", "statampere", 3.335641e-10),
    ]),
    "resistance": ("مقاومة كهربائية", "Resistance", [
        ("uohm", "ميكروأوم", "microohm", 1e-6), ("mohm", "ملي أوم", "milliohm", 0.001),
        ("ohm", "أوم", "ohm", 1), ("kohm", "كيلوأوم", "kiloohm", 1000),
        ("mohm_big", "ميجاأوم", "megaohm", 1e6), ("gohm", "جيجاأوم", "gigaohm", 1e9),
        ("abohm", "أب أوم", "abohm", 1e-9), ("statohm", "ستات أوم", "statohm", 8.987551787368176e11),
    ]),
    "capacitance": ("سعة كهربائية", "Capacitance", [
        ("pf", "بيكوفاراد", "picofarad", 1e-12), ("nf", "نانوفاراد", "nanofarad", 1e-9),
        ("uf", "ميكروفاراد", "microfarad", 1e-6), ("mf", "ملي فاراد", "millifarad", 0.001),
        ("f", "فاراد", "farad", 1), ("kf", "كيلوفاراد", "kilofarad", 1000),
        ("abfarad", "أب فاراد", "abfarad", 1e9), ("statfarad", "ستات فاراد", "statfarad", 1.11265e-12),
    ]),
    "inductance": ("حث كهربائي", "Inductance", [
        ("nh", "نانوهنري", "nanohenry", 1e-9), ("uh", "ميكروهنري", "microhenry", 1e-6),
        ("mh", "ملي هنري", "millihenry", 0.001), ("h_ind", "هنري", "henry", 1),
        ("kh", "كيلوهنري", "kilohenry", 1000), ("abhenry", "أب هنري", "abhenry", 1e-9),
        ("stathenry", "ستات هنري", "stathenry", 8.987551787368176e11),
    ]),
    "magnetic": ("تدفق مغناطيسي", "Magnetic flux", [
        ("wb", "ويبر", "weber", 1), ("mwb", "ملي ويبر", "milliweber", 0.001),
        ("uwb", "ميكروويبر", "microweber", 1e-6), ("maxwell", "ماكسويل", "maxwell", 1e-8),
        ("kwb", "كيلوويبر", "kiloweber", 1000), ("megawb", "ميجا ويبر", "megaweber", 1e6),
    ]),
    "radiation": ("جرعة إشعاع", "Radiation dose", [
        ("gy", "جراي", "gray", 1), ("mgy", "ملي جراي", "milligray", 0.001),
        ("ugy", "ميكروجراي", "microgray", 1e-6), ("rad_dose", "راد", "rad", 0.01),
        ("sv", "سيفرت", "sievert", 1), ("msv", "ملي سيفرت", "millisievert", 0.001),
        ("usv", "ميكروسيفرت", "microsievert", 1e-6), ("rem", "ريم", "rem", 0.01),
    ]),
    "sound": ("مستوى صوت لوغاريتمي", "Sound level note", [
        ("db", "ديسيبل", "decibel", 1), ("bel", "بل", "bel", 10),
        ("np", "نيبر", "neper", 8.685889638065037), ("cdb", "سنتيديسيبل", "centidecibel", 0.01),
    ]),
    "viscosity": ("لزوجة ديناميكية", "Dynamic viscosity", [
        ("pas", "باسكال ثانية", "pascal second", 1), ("mpas", "ملي باسكال ثانية", "millipascal second", 0.001),
        ("poise", "بواز", "poise", 0.1), ("cpoise", "سنتي بواز", "centipoise", 0.001),
        ("lbfts", "رطل لكل قدم ثانية", "pound per foot second", 1.4881639435695542),
        ("kgms", "كيلوجرام لكل متر ثانية", "kg per meter second", 1),
    ]),
    "thermal_cond": ("توصيل حراري", "Thermal conductivity", [
        ("wmk", "واط لكل متر كلفن", "W per meter kelvin", 1),
        ("btuhftf", "وحدة حرارية لكل ساعة قدم فهرنهايت", "BTU per hour foot F", 1.73073466637139),
        ("calcmsc", "سعرة لكل سنتيمتر ثانية مئوية", "cal per cm second C", 418.4),
        ("kwmk", "كيلوواط لكل متر كلفن", "kW per meter kelvin", 1000),
        ("mwmk", "ملي واط لكل متر كلفن", "mW per meter kelvin", 0.001),
    ]),
    "specific_heat": ("حرارة نوعية", "Specific heat", [
        ("jkgk", "جول لكل كيلوجرام كلفن", "J per kg kelvin", 1),
        ("kjkgk", "كيلوجول لكل كيلوجرام كلفن", "kJ per kg kelvin", 1000),
        ("calgc", "سعرة لكل جرام مئوية", "cal per gram C", 4184),
        ("btulbf", "وحدة حرارية لكل رطل فهرنهايت", "BTU per pound F", 4186.8),
        ("jgk", "جول لكل جرام كلفن", "J per gram kelvin", 1000),
    ]),
    "concentration": ("تركيز كتلي", "Mass concentration", [
        ("kgl_c", "كيلوجرام لكل لتر", "kg per liter", 1), ("gl_c", "جرام لكل لتر", "g per liter", 0.001),
        ("mgl", "مليجرام لكل لتر", "mg per liter", 1e-6), ("ugl", "ميكروجرام لكل لتر", "ug per liter", 1e-9),
        ("ppm_mg", "جزء بالمليون تقريبًا للماء", "ppm approx for water", 1e-6),
        ("ozgal", "أوقية لكل جالون أمريكي", "oz per US gallon", 0.007489151707306038),
        ("lbgal", "رطل لكل جالون أمريكي", "lb per US gallon", 0.11982642731689663),
    ]),
    "paper_weight": ("وزن ورق", "Paper weight", [
        ("gsm", "جرام لكل متر مربع", "grams per square meter", 1),
        ("lb_bond", "رطل ورق مكتب", "pound bond", 3.7597037),
        ("lb_cover", "رطل ورق غلاف", "pound cover", 2.707),
        ("oz_yd2", "أوقية لكل ياردة مربعة", "oz per square yard", 33.9057474549),
        ("kg_m2", "كيلوجرام لكل متر مربع", "kg per square meter", 1000),
    ]),
    "shoe_size_note": ("مقاس طولي للقدم", "Foot length", [
        ("foot_cm", "سنتيمتر قدم", "centimeter foot", 1), ("foot_in", "بوصة قدم", "inch foot", 2.54),
        ("foot_mm", "مليمتر قدم", "millimeter foot", 0.1), ("foot_m", "متر قدم", "meter foot", 100),
    ]),
    "charge": ("شحنة كهربائية", "Electric charge", [
        ("c_charge", "كولوم", "coulomb", 1), ("mc", "ملي كولوم", "millicoulomb", 0.001),
        ("uc", "ميكروكولوم", "microcoulomb", 1e-6), ("nc", "نانوكولوم", "nanocoulomb", 1e-9),
        ("ah", "أمبير ساعة", "ampere hour", 3600), ("mah", "ملي أمبير ساعة", "milliampere hour", 3.6),
        ("kwh_charge", "كيلوواط ساعة شحنة مكافئة", "kilowatt hour equivalent", 3.6e6),
        ("faraday", "فاراداي", "faraday", 96485.33212),
    ]),
    "magnetic_field": ("مجال مغناطيسي", "Magnetic field", [
        ("tesla", "تسلا", "tesla", 1), ("mt", "ملي تسلا", "millitesla", 0.001),
        ("ut", "ميكروتسلا", "microtesla", 1e-6), ("nt", "نانوتسلا", "nanotesla", 1e-9),
        ("gauss", "جاوس", "gauss", 1e-4), ("kgauss", "كيلوجاوس", "kilogauss", 0.1),
        ("gamma_mag", "جاما مغناطيسية", "gamma", 1e-9),
    ]),
    "luminous_flux": ("تدفق ضوئي", "Luminous flux", [
        ("lm", "لومن", "lumen", 1), ("mlm", "ملي لومن", "millilumen", 0.001),
        ("klm", "كيلولومن", "kilolumen", 1000), ("megalm", "ميجالومن", "megalumen", 1e6),
        ("candlepower_flux", "قوة شمعة تدفق", "candlepower flux", 12.566370614359172),
    ]),
    "luminance": ("سطوع سطحي", "Luminance", [
        ("cdm2", "شمعة لكل متر مربع", "candela per square meter", 1),
        ("nit", "نت", "nit", 1), ("stilb", "ستيلب", "stilb", 10000),
        ("lambert", "لامبرت", "lambert", 3183.098861837907),
        ("flambert_lum", "قدم لامبرت سطوع", "foot lambert", 3.4262590996350466),
        ("cdft2", "شمعة لكل قدم مربعة", "candela per square foot", 10.763910416709722),
    ]),
    "mass_flow": ("تدفق كتلي", "Mass flow", [
        ("kgps", "كيلوجرام بالثانية", "kg per second", 1),
        ("kgpm", "كيلوجرام بالدقيقة", "kg per minute", 1 / 60),
        ("kgph", "كيلوجرام بالساعة", "kg per hour", 1 / 3600),
        ("gps", "جرام بالثانية", "g per second", 0.001),
        ("tph", "طن بالساعة", "tonne per hour", 1000 / 3600),
        ("lbps", "رطل بالثانية", "lb per second", 0.45359237),
        ("lbph", "رطل بالساعة", "lb per hour", 0.45359237 / 3600),
        ("ozps", "أوقية بالثانية", "oz per second", 0.028349523125),
    ]),
    "kinematic_viscosity": ("لزوجة حركية", "Kinematic viscosity", [
        ("m2ps", "متر مربع بالثانية", "square meter per second", 1),
        ("cst", "سنتي ستوك", "centistoke", 1e-6), ("st", "ستوك", "stoke", 1e-4),
        ("mm2ps", "مليمتر مربع بالثانية", "square millimeter per second", 1e-6),
        ("ft2ps", "قدم مربعة بالثانية", "square foot per second", 0.09290304),
        ("in2ps", "بوصة مربعة بالثانية", "square inch per second", 0.00064516),
    ]),
    "surface_tension": ("توتر سطحي", "Surface tension", [
        ("npm", "نيوتن لكل متر", "newton per meter", 1),
        ("mnpm", "ملي نيوتن لكل متر", "millinewton per meter", 0.001),
        ("dyncm_st", "داين لكل سنتيمتر", "dyne per centimeter", 0.001),
        ("ergcm2", "إرج لكل سنتيمتر مربع", "erg per square centimeter", 0.001),
        ("lbf_ft_st", "رطل قوة لكل قدم", "pound force per foot", 14.5939029372064),
    ]),
    "heat_flux": ("تدفق حراري", "Heat flux", [
        ("wpm2", "واط لكل متر مربع", "watt per square meter", 1),
        ("kwpm2", "كيلوواط لكل متر مربع", "kilowatt per square meter", 1000),
        ("btuhft2", "وحدة حرارية لكل ساعة قدم مربعة", "BTU per hour square foot", 3.15459075),
        ("calcm2s", "سعرة لكل سنتيمتر مربع ثانية", "cal per cm2 second", 41840),
        ("mwpm2", "ملي واط لكل متر مربع", "milliwatt per square meter", 0.001),
    ]),
    "electric_field": ("مجال كهربائي", "Electric field", [
        ("vpm", "فولت لكل متر", "volt per meter", 1),
        ("kvpm", "كيلوفولت لكل متر", "kilovolt per meter", 1000),
        ("vpcm", "فولت لكل سنتيمتر", "volt per centimeter", 100),
        ("mvpm", "ملي فولت لكل متر", "millivolt per meter", 0.001),
        ("uvpm", "ميكروفولت لكل متر", "microvolt per meter", 1e-6),
        ("statvpcm", "ستات فولت لكل سنتيمتر", "statvolt per centimeter", 29979.2458),
    ]),
    "specific_energy": ("طاقة نوعية", "Specific energy", [
        ("jpkg", "جول لكل كيلوجرام", "joule per kg", 1),
        ("kjpkg", "كيلوجول لكل كيلوجرام", "kilojoule per kg", 1000),
        ("mjpkg", "ميجاجول لكل كيلوجرام", "megajoule per kg", 1e6),
        ("whpkg", "واط ساعة لكل كيلوجرام", "watt hour per kg", 3600),
        ("kwhpkg", "كيلوواط ساعة لكل كيلوجرام", "kilowatt hour per kg", 3.6e6),
        ("calpg", "سعرة لكل جرام", "calorie per gram", 4184),
    ]),
}

TEMPERATURE_UNITS = [
    ("c", "درجة مئوية", "Celsius"), ("f", "درجة فهرنهايت", "Fahrenheit"),
    ("k", "كلفن", "Kelvin"), ("r", "درجة رانكن", "Rankine"),
    ("re", "درجة ريومور", "Réaumur"), ("de", "درجة دليسل", "Delisle"),
    ("n", "درجة نيوتن للحرارة", "Newton temperature"), ("ro", "درجة رومر", "Rømer"),
]

def _to_celsius(v, key):
    return {"c": v, "f": (v - 32) * 5 / 9, "k": v - 273.15, "r": (v - 491.67) * 5 / 9,
            "re": v * 5 / 4, "de": 100 - v * 2 / 3, "n": v * 100 / 33,
            "ro": (v - 7.5) * 40 / 21}[key]

def _from_celsius(c, key):
    return {"c": c, "f": c * 9 / 5 + 32, "k": c + 273.15, "r": (c + 273.15) * 9 / 5,
            "re": c * 4 / 5, "de": (100 - c) * 3 / 2, "n": c * 33 / 100,
            "ro": c * 21 / 40 + 7.5}[key]

FUEL_UNITS = [
    ("kml", "كيلومتر لكل لتر", "kilometers per liter"),
    ("l100", "لتر لكل مئة كيلومتر", "liters per 100 km"),
    ("mpg_us", "ميل لكل جالون أمريكي", "miles per US gallon"),
    ("mpg_uk", "ميل لكل جالون بريطاني", "miles per UK gallon"),
    ("mil", "ميل لكل لتر", "miles per liter"),
    ("kmgal_us", "كيلومتر لكل جالون أمريكي", "kilometers per US gallon"),
    ("kmgal_uk", "كيلومتر لكل جالون بريطاني", "kilometers per UK gallon"),
    ("lmi", "لتر لكل ميل", "liters per mile"),
]

def _fuel_to_kml(v, key):
    if v == 0:
        raise ValueError("القيمة لا تكون صفرًا في استهلاك الوقود")
    return {"kml": v, "l100": 100 / v, "mpg_us": v * 1.609344 / 3.785411784,
            "mpg_uk": v * 1.609344 / 4.54609, "mil": v * 1.609344,
            "kmgal_us": v / 3.785411784, "kmgal_uk": v / 4.54609,
            "lmi": 1.609344 / v}[key]

def _fuel_from_kml(kml, key):
    if kml == 0:
        raise ValueError("القيمة لا تكون صفرًا في استهلاك الوقود")
    return {"kml": kml, "l100": 100 / kml, "mpg_us": kml * 3.785411784 / 1.609344,
            "mpg_uk": kml * 4.54609 / 1.609344, "mil": kml / 1.609344,
            "kmgal_us": kml * 3.785411784, "kmgal_uk": kml * 4.54609,
            "lmi": 1.609344 / kml}[key]

def convert_units(category, from_key, to_key, value, out_dir, slug="unit"):
    v = float(value)
    if category == "temperature":
        names = {k: (ar, en) for k, ar, en in TEMPERATURE_UNITS}
        out = _from_celsius(_to_celsius(v, from_key), to_key)
        cat_ar, cat_en = "حرارة", "Temperature"
    elif category == "fuel":
        names = {k: (ar, en) for k, ar, en in FUEL_UNITS}
        out = _fuel_from_kml(_fuel_to_kml(v, from_key), to_key)
        cat_ar, cat_en = "استهلاك وقود", "Fuel economy"
    else:
        cat_ar, cat_en, units = UNIT_CATEGORIES[category]
        table = {k: f for k, ar, en, f in units}
        names = {k: (ar, en) for k, ar, en, f in units}
        out = v * table[from_key] / table[to_key]
    msg = f"{fmt_num(v)} {names[from_key][0]} تساوي {fmt_num(out)} {names[to_key][0]}"
    msg_en = f"{fmt_num(v)} {names[from_key][1]} = {fmt_num(out)} {names[to_key][1]}"
    return _write(out_dir, slug, msg + "\n" + msg_en, msg,
                  {"value": out, "category": category, "category_en": cat_en})

# ------------------------------------------------------------- أنظمة العد
DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"

def convert_base(from_base, to_base, text, out_dir, slug="base"):
    s = str(text).strip().lower().replace("_", "").replace(" ", "")
    if not s:
        raise ValueError("اكتب الرقم")
    sign = -1 if s.startswith("-") else 1
    if s[0] in "+-":
        s = s[1:]
    if "." in s:
        int_part, frac_part = s.split(".", 1)
    else:
        int_part, frac_part = s, ""
    value = int(int_part or "0", from_base) if int_part else 0
    frac = 0.0
    for i, ch in enumerate(frac_part):
        d = DIGITS.index(ch)
        if d >= from_base:
            raise ValueError("رقم غير صالح لهذا الأساس")
        frac += d * (from_base ** -(i + 1))
    total = sign * (value + frac)
    n = abs(int(total))
    if n == 0:
        out_int = "0"
    else:
        chars = []
        while n:
            n, r = divmod(n, to_base)
            chars.append(DIGITS[r])
        out_int = "".join(reversed(chars))
    rest = abs(total) - int(abs(total))
    out = ("-" if total < 0 else "") + out_int
    if rest > 1e-12:
        digits = []
        for _ in range(12):
            rest *= to_base
            d = int(rest)
            digits.append(DIGITS[d])
            rest -= d
            if rest < 1e-12:
                break
        out += "." + "".join(digits)
    msg = f"النتيجة: {out}"
    return _write(out_dir, slug, out, msg, {"value": out})

# ------------------------------------------------------------------ الألوان
def _parse_color(text):
    s = str(text).strip()
    m = re.fullmatch(r"#?([0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})", s)
    if m:
        h = m.group(1)
        if len(h) == 3:
            h = "".join(c * 2 for c in h)
        return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))
    nums = [float(x) for x in re.findall(r"-?\d+(?:\.\d+)?", s)]
    if len(nums) >= 3:
        return tuple(max(0, min(255, round(x))) for x in nums[:3])
    raise ValueError("اكتب لونًا سداسيًا مثل 2e7d6b أو ثلاثة أرقام مفصولة بفواصل")

def _rgb_to_lab(r, g, b):
    def pivot(v):
        v /= 255
        return ((v + 0.055) / 1.055) ** 2.4 if v > 0.04045 else v / 12.92
    r, g, b = pivot(r), pivot(g), pivot(b)
    x = (r * 0.4124 + g * 0.3576 + b * 0.1805) / 0.95047
    y = (r * 0.2126 + g * 0.7152 + b * 0.0722) / 1.0
    z = (r * 0.0193 + g * 0.1192 + b * 0.9505) / 1.08883
    def f(t):
        return t ** (1 / 3) if t > 0.008856 else 7.787 * t + 16 / 116
    fx, fy, fz = f(x), f(y), f(z)
    return (116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz))

def _lab_to_rgb(L, a, bb):
    fy = (L + 16) / 116; fx = fy + a / 500; fz = fy - bb / 200
    def inv(t):
        return t ** 3 if t ** 3 > 0.008856 else (t - 16 / 116) / 7.787
    x, y, z = inv(fx) * 0.95047, inv(fy), inv(fz) * 1.08883
    r = x * 3.2406 + y * -1.5372 + z * -0.4986
    g = x * -0.9689 + y * 1.8758 + z * 0.0415
    b = x * 0.0557 + y * -0.2040 + z * 1.0570
    def enc(v):
        v = 12.92 * v if v <= 0.0031308 else 1.055 * (v ** (1 / 2.4)) - 0.055
        return max(0, min(255, round(v * 255)))
    return (enc(r), enc(g), enc(b))

COLOR_FORMATS = [
    ("hex", "سداسي", "HEX"), ("rgb", "أحمر أخضر أزرق", "RGB"),
    ("rgba", "أحمر أخضر أزرق شفافية", "RGBA"), ("hsl", "درجة تشبع إضاءة", "HSL"),
    ("hsv", "درجة تشبع قيمة", "HSV"), ("hwb", "درجة بياض سواد", "HWB"),
    ("cmyk", "سماوي أرجواني أصفر أسود", "CMYK"), ("lab", "إضاءة ومحوران", "CIELAB"),
    ("xyz", "ثلاثي الإضاءة", "XYZ"), ("yiq", "إضاءة ولونان", "YIQ"),
    ("gray", "رمادي", "Grayscale"), ("int", "رقم صحيح واحد", "Integer"),
]

def _color_repr(fmt, rgb):
    r, g, b = rgb
    if fmt == "hex":
        return f"#{r:02X}{g:02X}{b:02X}"
    if fmt == "rgb":
        return f"{r}, {g}, {b}"
    if fmt == "rgba":
        return f"{r}, {g}, {b}, 1"
    if fmt == "hsl":
        h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
        return f"{h * 360:.1f}, {s * 100:.1f}%, {l * 100:.1f}%"
    if fmt == "hsv":
        h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
        return f"{h * 360:.1f}, {s * 100:.1f}%, {v * 100:.1f}%"
    if fmt == "hwb":
        h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
        return f"{h * 360:.1f}, {min(rgb) / 255 * 100:.1f}%, {(1 - max(rgb) / 255) * 100:.1f}%"
    if fmt == "cmyk":
        k = 1 - max(rgb) / 255
        if k >= 1:
            return "0%, 0%, 0%, 100%"
        c = (1 - r / 255 - k) / (1 - k); m = (1 - g / 255 - k) / (1 - k); y = (1 - b / 255 - k) / (1 - k)
        return f"{c * 100:.1f}%, {m * 100:.1f}%, {y * 100:.1f}%, {k * 100:.1f}%"
    if fmt == "lab":
        L, a, bb = _rgb_to_lab(r, g, b)
        return f"{L:.2f}, {a:.2f}, {bb:.2f}"
    if fmt == "xyz":
        def pivot(v):
            v /= 255
            return ((v + 0.055) / 1.055) ** 2.4 if v > 0.04045 else v / 12.92
        rr, gg, bb = pivot(r), pivot(g), pivot(b)
        x = rr * 0.4124 + gg * 0.3576 + bb * 0.1805
        y = rr * 0.2126 + gg * 0.7152 + bb * 0.0722
        z = rr * 0.0193 + gg * 0.1192 + bb * 0.9505
        return f"{x * 100:.2f}, {y * 100:.2f}, {z * 100:.2f}"
    if fmt == "yiq":
        y, i, q = colorsys.rgb_to_yiq(r / 255, g / 255, b / 255)
        return f"{y:.4f}, {i:.4f}, {q:.4f}"
    if fmt == "gray":
        return str(round(0.299 * r + 0.587 * g + 0.114 * b))
    if fmt == "int":
        return str((r << 16) | (g << 8) | b)
    raise ValueError("صيغة لون غير معروفة")

def _parse_color_as(fmt, text):
    s = str(text).strip()
    if fmt in ("hex", "rgb", "rgba"):
        return _parse_color(s)
    nums = [float(x) for x in re.findall(r"-?\d+(?:\.\d+)?", s)]
    if fmt == "int":
        n = int(float(s))
        return ((n >> 16) & 255, (n >> 8) & 255, n & 255)
    if fmt == "gray":
        v = max(0, min(255, round(nums[0])))
        return (v, v, v)
    if len(nums) < 3:
        raise ValueError("اكتب ثلاث قيم مفصولة بفواصل")
    a, b, c = nums[:3]
    if fmt == "hsl":
        r, g, bb = colorsys.hls_to_rgb((a % 360) / 360, c / 100, b / 100)
        return tuple(round(x * 255) for x in (r, g, bb))
    if fmt == "hsv":
        r, g, bb = colorsys.hsv_to_rgb((a % 360) / 360, b / 100, c / 100)
        return tuple(round(x * 255) for x in (r, g, bb))
    if fmt == "hwb":
        w, bl = b / 100, c / 100
        if w + bl >= 1:
            v = round(w / (w + bl) * 255)
            return (v, v, v)
        r, g, bb = colorsys.hsv_to_rgb((a % 360) / 360, 1, 1)
        return tuple(round((x * (1 - w - bl) + w) * 255) for x in (r, g, bb))
    if fmt == "cmyk":
        if len(nums) < 4:
            raise ValueError("اكتب أربع قيم مفصولة بفواصل")
        cc, m, y, k = [x / 100 for x in nums[:4]]
        return tuple(round(255 * (1 - x) * (1 - k)) for x in (cc, m, y))
    if fmt == "lab":
        return _lab_to_rgb(a, b, c)
    if fmt == "xyz":
        x, y, z = a / 100, b / 100, c / 100
        r = x * 3.2406 + y * -1.5372 + z * -0.4986
        g = x * -0.9689 + y * 1.8758 + z * 0.0415
        bb = x * 0.0557 + y * -0.2040 + z * 1.0570
        def enc(v):
            v = 12.92 * v if v <= 0.0031308 else 1.055 * (max(v, 0) ** (1 / 2.4)) - 0.055
            return max(0, min(255, round(v * 255)))
        return (enc(r), enc(g), enc(bb))
    if fmt == "yiq":
        r, g, bb = colorsys.yiq_to_rgb(a, b, c)
        return tuple(max(0, min(255, round(x * 255))) for x in (r, g, bb))
    raise ValueError("صيغة لون غير معروفة")

def convert_color(from_fmt, to_fmt, text, out_dir, slug="color"):
    rgb = _parse_color_as(from_fmt, text)
    out = _color_repr(to_fmt, rgb)
    from PIL import Image
    img = Image.new("RGB", (480, 280), rgb)
    p = out_path(out_dir, slug + ".png"); img.save(p)
    t = out_path(out_dir, slug + ".txt"); t.write_text(out, encoding="utf-8")
    return result([p, t], f"النتيجة: {out}", {"value": out, "rgb": rgb})

def color_shades(kind, steps, text, out_dir, slug="palette"):
    rgb = _parse_color(text)
    rows = []
    for i in range(steps):
        f = i / max(1, steps - 1)
        if kind == "shade":
            c = tuple(round(x * (1 - f)) for x in rgb)
        elif kind == "tint":
            c = tuple(round(x + (255 - x) * f) for x in rgb)
        elif kind == "tone":
            c = tuple(round(x + (128 - x) * f) for x in rgb)
        elif kind == "hue":
            h, s, v = colorsys.rgb_to_hsv(rgb[0] / 255, rgb[1] / 255, rgb[2] / 255)
            c = tuple(round(x * 255) for x in colorsys.hsv_to_rgb((h + f) % 1, s, v))
        elif kind == "complement_mix":
            comp = tuple(255 - x for x in rgb)
            c = tuple(round(rgb[j] + (comp[j] - rgb[j]) * f) for j in range(3))
        else:
            raise ValueError("نوع لوحة غير معروف")
        rows.append(_color_repr("hex", c))
    from PIL import Image, ImageDraw
    img = Image.new("RGB", (steps * 90, 220), (255, 255, 255))
    draw = ImageDraw.Draw(img)
    for i, hx in enumerate(rows):
        draw.rectangle([i * 90, 0, (i + 1) * 90, 220], fill=_parse_color(hx))
    p = out_path(out_dir, slug + ".png"); img.save(p)
    t = out_path(out_dir, slug + ".txt"); t.write_text("\n".join(rows), encoding="utf-8")
    return result([p, t], "، ".join(rows), {"colors": rows})

def color_harmony(kind, text, out_dir, slug="harmony"):
    rgb = _parse_color(text)
    h, s, v = colorsys.rgb_to_hsv(rgb[0] / 255, rgb[1] / 255, rgb[2] / 255)
    offsets = {"complement": [0, 0.5], "triad": [0, 1 / 3, 2 / 3],
               "analogous": [-1 / 12, 0, 1 / 12], "split": [0, 5 / 12, 7 / 12],
               "tetrad": [0, 0.25, 0.5, 0.75], "square": [0, 0.25, 0.5, 0.75]}[kind]
    if kind == "square":
        offsets = [0, 0.25, 0.5, 0.75]
    rows = []
    for off in offsets:
        c = tuple(round(x * 255) for x in colorsys.hsv_to_rgb((h + off) % 1, s, v))
        rows.append(_color_repr("hex", c))
    return color_shades_from_list(rows, out_dir, slug)

def color_shades_from_list(rows, out_dir, slug):
    from PIL import Image, ImageDraw
    img = Image.new("RGB", (len(rows) * 110, 220), (255, 255, 255))
    draw = ImageDraw.Draw(img)
    for i, hx in enumerate(rows):
        draw.rectangle([i * 110, 0, (i + 1) * 110, 220], fill=_parse_color(hx))
    p = out_path(out_dir, slug + ".png"); img.save(p)
    t = out_path(out_dir, slug + ".txt"); t.write_text("\n".join(rows), encoding="utf-8")
    return result([p, t], "، ".join(rows), {"colors": rows})

def color_contrast(text_a, text_b, out_dir, slug="contrast"):
    def lum(rgb):
        def f(v):
            v /= 255
            return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4
        r, g, b = [f(x) for x in rgb]
        return 0.2126 * r + 0.7152 * g + 0.0722 * b
    la, lb = lum(_parse_color(text_a)), lum(_parse_color(text_b))
    ratio = (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    verdict = "ممتاز للنصوص الصغيرة" if ratio >= 7 else "جيد للنصوص الصغيرة" if ratio >= 4.5 else \
        "مناسب للنصوص الكبيرة فقط" if ratio >= 3 else "ضعيف وغير مناسب للنصوص"
    msg = f"نسبة التباين {ratio:.2f} إلى واحد\n{verdict}"
    return _write(out_dir, slug, msg, msg, {"ratio": ratio})

# ---------------------------------------------------------------- الترميز
ENCODINGS = [
    ("base64", "أساسي أربعة وستون", "Base64"), ("base32", "أساسي اثنان وثلاثون", "Base32"),
    ("base16", "ست عشري", "Base16"), ("base85", "أساسي خمسة وثمانون", "Base85"),
    ("url", "ترميز روابط", "URL encoding"), ("html", "كيانات صفحة ويب", "HTML entities"),
    ("quoted", "مقتبس قابل للطباعة", "Quoted-printable"), ("binary", "ثنائي", "Binary"),
    ("octal", "ثماني", "Octal"), ("decimal", "عشري للأحرف", "Decimal code points"),
    ("unicode_escape", "هروب يونيكود", "Unicode escape"), ("rot13", "تدوير ثلاثة عشر", "ROT13"),
    ("atbash", "عكس الأبجدية", "Atbash"), ("reverse", "عكس النص", "Reversed text"),
    ("morse", "مورس", "Morse code"),
]

MORSE = {c: code for c, code in zip(
    "abcdefghijklmnopqrstuvwxyz0123456789",
    [".-", "-...", "-.-.", "-..", ".", "..-.", "--.", "....", "..", ".---", "-.-", ".-..",
     "--", "-.", "---", ".--.", "--.-", ".-.", "...", "-", "..-", "...-", ".--", "-..-",
     "-.--", "--..", "-----", ".----", "..---", "...--", "....-", ".....", "-....",
     "--...", "---..", "----."])}
MORSE_REV = {v: k for k, v in MORSE.items()}

def encode_text(kind, text):
    t = str(text)
    raw = t.encode("utf-8")
    if kind == "base64":
        return base64.b64encode(raw).decode()
    if kind == "base32":
        return base64.b32encode(raw).decode()
    if kind == "base16":
        return base64.b16encode(raw).decode().lower()
    if kind == "base85":
        return base64.b85encode(raw).decode()
    if kind == "url":
        return quote(t, safe="")
    if kind == "html":
        return html.escape(t, quote=True).encode("ascii", "xmlcharrefreplace").decode()
    if kind == "quoted":
        return quopri.encodestring(raw).decode("ascii")
    if kind == "binary":
        return " ".join(format(b, "08b") for b in raw)
    if kind == "octal":
        return " ".join(format(b, "03o") for b in raw)
    if kind == "decimal":
        return " ".join(str(ord(c)) for c in t)
    if kind == "unicode_escape":
        return t.encode("unicode_escape").decode("ascii")
    if kind == "rot13":
        return _caesar(t, 13)
    if kind == "atbash":
        out = []
        for c in t:
            if "a" <= c <= "z":
                out.append(chr(ord("z") - (ord(c) - ord("a"))))
            elif "A" <= c <= "Z":
                out.append(chr(ord("Z") - (ord(c) - ord("A"))))
            else:
                out.append(c)
        return "".join(out)
    if kind == "reverse":
        return t[::-1]
    if kind == "morse":
        words = []
        for word in t.lower().split():
            words.append(" ".join(MORSE.get(c, "?") for c in word))
        return " / ".join(words)
    raise ValueError("ترميز غير معروف")

def decode_text(kind, text):
    t = str(text).strip()
    if kind == "base64":
        return base64.b64decode(t, validate=False).decode("utf-8", "replace")
    if kind == "base32":
        return base64.b32decode(t.upper()).decode("utf-8", "replace")
    if kind == "base16":
        return base64.b16decode(t.upper()).decode("utf-8", "replace")
    if kind == "base85":
        return base64.b85decode(t).decode("utf-8", "replace")
    if kind == "url":
        return unquote(t)
    if kind == "html":
        return html.unescape(t)
    if kind == "quoted":
        return quopri.decodestring(t.encode()).decode("utf-8", "replace")
    if kind == "binary":
        parts = t.split()
        return bytes(int(p, 2) for p in parts).decode("utf-8", "replace")
    if kind == "octal":
        return bytes(int(p, 8) for p in t.split()).decode("utf-8", "replace")
    if kind == "decimal":
        return "".join(chr(int(p)) for p in t.split())
    if kind == "unicode_escape":
        return t.encode("ascii", "ignore").decode("unicode_escape")
    if kind == "rot13":
        return _caesar(t, 13)
    if kind == "atbash":
        return encode_text("atbash", t)
    if kind == "reverse":
        return t[::-1]
    if kind == "morse":
        words = []
        for word in t.split("/"):
            words.append("".join(MORSE_REV.get(p, "?") for p in word.split()))
        return " ".join(words)
    raise ValueError("ترميز غير معروف")

def _caesar(t, shift):
    out = []
    for c in str(t):
        if "a" <= c <= "z":
            out.append(chr((ord(c) - 97 + shift) % 26 + 97))
        elif "A" <= c <= "Z":
            out.append(chr((ord(c) - 65 + shift) % 26 + 65))
        else:
            out.append(c)
    return "".join(out)

def codec_tool(mode, kind, text, out_dir, slug="codec"):
    if not str(text).strip():
        raise ValueError("اكتب النص")
    out = encode_text(kind, text) if mode == "encode" else decode_text(kind, text)
    return _write(out_dir, slug, out, out[:400], {"value": out})

def codec_convert(from_kind, to_kind, text, out_dir, slug="codec-convert"):
    plain = decode_text(from_kind, text)
    out = encode_text(to_kind, plain)
    return _write(out_dir, slug, out, out[:400], {"value": out, "plain": plain})

def caesar_tool(shift, mode, text, out_dir, slug="caesar"):
    s = int(shift) if mode == "encode" else -int(shift)
    out = _caesar(text, s)
    return _write(out_dir, slug, out, out[:400], {"value": out})

# ---------------------------------------------------------------- البصمات
HASH_ALGOS = ["md5", "sha1", "sha224", "sha256", "sha384", "sha512",
              "sha3_224", "sha3_256", "sha3_384", "sha3_512", "blake2b", "blake2s",
              "sha512_224", "sha512_256"]

def hash_text_algo(algo, text, out_dir, slug="hash"):
    digest = hashlib.new(algo, str(text).encode("utf-8")).hexdigest()
    return _write(out_dir, slug, digest, digest, {"value": digest})

def hash_file_algo(algo, file, out_dir, slug="file-hash"):
    src = require_file(file)
    h = hashlib.new(algo)
    with open(src, "rb") as fh:
        for chunk in iter(lambda: fh.read(1024 * 256), b""):
            h.update(chunk)
    digest = h.hexdigest()
    msg = f"{src.name}\n{digest}"
    return _write(out_dir, slug, msg, msg, {"value": digest})

def hmac_tool(algo, text, key, out_dir, slug="hmac"):
    if not str(key):
        raise ValueError("اكتب مفتاح التوقيع")
    digest = hmac.new(str(key).encode(), str(text).encode(), getattr(hashlib, algo)).hexdigest()
    return _write(out_dir, slug, digest, digest, {"value": digest})

def verify_hash(algo, text, expected, out_dir, slug="verify-hash"):
    digest = hashlib.new(algo, str(text).encode("utf-8")).hexdigest()
    ok = hmac.compare_digest(digest.lower(), str(expected).strip().lower())
    msg = "البصمة مطابقة" if ok else "البصمة غير مطابقة"
    return _write(out_dir, slug, f"{msg}\n{digest}", msg, {"match": ok, "value": digest})

def checksum_text(kind, text, out_dir, slug="checksum"):
    raw = str(text).encode("utf-8")
    if kind == "crc32":
        value = format(binascii.crc32(raw) & 0xFFFFFFFF, "08x")
    elif kind == "adler32":
        value = format(zlib.adler32(raw) & 0xFFFFFFFF, "08x")
    elif kind == "sum8":
        value = str(sum(raw) % 256)
    elif kind == "xor8":
        v = 0
        for b in raw:
            v ^= b
        value = str(v)
    else:
        raise ValueError("نوع مجموع غير معروف")
    return _write(out_dir, slug, value, value, {"value": value})

# --------------------------------------------------------------- العملات
CURRENCIES = [
    ("SAR", "ريال سعودي", "Saudi riyal"), ("USD", "دولار أمريكي", "US dollar"),
    ("EUR", "يورو", "euro"), ("GBP", "جنيه إسترليني", "British pound"),
    ("AED", "درهم إماراتي", "UAE dirham"), ("KWD", "دينار كويتي", "Kuwaiti dinar"),
    ("QAR", "ريال قطري", "Qatari riyal"), ("BHD", "دينار بحريني", "Bahraini dinar"),
    ("OMR", "ريال عماني", "Omani rial"), ("EGP", "جنيه مصري", "Egyptian pound"),
    ("JOD", "دينار أردني", "Jordanian dinar"), ("MAD", "درهم مغربي", "Moroccan dirham"),
    ("TRY", "ليرة تركية", "Turkish lira"), ("INR", "روبية هندية", "Indian rupee"),
    ("PKR", "روبية باكستانية", "Pakistani rupee"), ("PHP", "بيزو فلبيني", "Philippine peso"),
    ("IDR", "روبية إندونيسية", "Indonesian rupiah"), ("JPY", "ين ياباني", "Japanese yen"),
    ("CNY", "يوان صيني", "Chinese yuan"), ("AUD", "دولار أسترالي", "Australian dollar"),
    ("CAD", "دولار كندي", "Canadian dollar"), ("CHF", "فرنك سويسري", "Swiss franc"),
    ("SEK", "كرونة سويدية", "Swedish krona"), ("NZD", "دولار نيوزيلندي", "New Zealand dollar"),
]

def currency_convert(from_code, to_code, amount, rate, out_dir, slug="currency"):
    a, r = float(amount), float(rate)
    if r <= 0:
        raise ValueError("اكتب سعر صرف موجبًا تعرفه من مصدرك")
    out = a * r
    names = {c: ar for c, ar, en in CURRENCIES}
    msg = (f"{fmt_num(a)} {names[from_code]} تساوي {out:.2f} {names[to_code]}"
           f"\nبسعر صرف أدخلته أنت: {fmt_num(r)}")
    return _write(out_dir, slug, msg, msg, {"value": out})

# ------------------------------------------------------------ المناطق الزمنية
TIMEZONES = [
    ("riyadh", "الرياض", "Riyadh", 3), ("dubai", "دبي", "Dubai", 4),
    ("kuwait", "الكويت", "Kuwait City", 3), ("doha", "الدوحة", "Doha", 3),
    ("cairo", "القاهرة", "Cairo", 2), ("amman", "عمان", "Amman", 3),
    ("baghdad", "بغداد", "Baghdad", 3), ("muscat", "مسقط", "Muscat", 4),
    ("manama", "المنامة", "Manama", 3), ("beirut", "بيروت", "Beirut", 2),
    ("london", "لندن", "London", 0), ("paris", "باريس", "Paris", 1),
    ("berlin", "برلين", "Berlin", 1), ("moscow", "موسكو", "Moscow", 3),
    ("istanbul", "إسطنبول", "Istanbul", 3), ("karachi", "كراتشي", "Karachi", 5),
    ("delhi", "نيودلهي", "New Delhi", 5.5), ("dhaka", "دكا", "Dhaka", 6),
    ("bangkok", "بانكوك", "Bangkok", 7), ("singapore", "سنغافورة", "Singapore", 8),
    ("beijing", "بكين", "Beijing", 8), ("tokyo", "طوكيو", "Tokyo", 9),
    ("sydney", "سيدني", "Sydney", 10), ("auckland", "أوكلاند", "Auckland", 12),
    ("newyork", "نيويورك", "New York", -5), ("chicago", "شيكاغو", "Chicago", -6),
    ("denver", "دنفر", "Denver", -7), ("losangeles", "لوس أنجلوس", "Los Angeles", -8),
    ("toronto", "تورونتو", "Toronto", -5), ("mexico", "مكسيكو سيتي", "Mexico City", -6),
    ("saopaulo", "ساو باولو", "Sao Paulo", -3), ("utc", "التوقيت العالمي", "UTC", 0),
]

def timezone_convert(from_key, to_key, time_text, out_dir, slug="timezone"):
    table = {k: (ar, en, off) for k, ar, en, off in TIMEZONES}
    s = str(time_text).strip()
    try:
        hh, mm = [int(x) for x in s.split(":")[:2]]
    except Exception:
        raise ValueError("اكتب الوقت بصيغة ساعة ودقيقة مثل 14:30")
    total = hh * 60 + mm + int(round((table[to_key][2] - table[from_key][2]) * 60))
    day_shift, mins = divmod(total, 1440)
    out = f"{mins // 60:02d}:{mins % 60:02d}"
    note = "في اليوم نفسه" if day_shift == 0 else "في اليوم التالي" if day_shift > 0 else "في اليوم السابق"
    msg = (f"الساعة {s} في {table[from_key][0]} تساوي {out} في {table[to_key][0]} {note}"
           "\nالحساب بفروق قياسية ثابتة دون توقيت صيفي")
    return _write(out_dir, slug, msg, msg, {"value": out, "day_shift": day_shift})

# ---------------------------------------------------------------- الحاسبات
def calc_tool(kind, a, b, c, out_dir, slug="calc"):
    a, b, c = float(a), float(b), float(c)
    pi = math.pi
    def need_positive(*vals):
        if any(v <= 0 for v in vals):
            raise ValueError("القيم يجب أن تكون موجبة لهذه الحاسبة")
    table = {}
    if kind == "circle_area":
        need_positive(a); value = pi * a * a; label = "مساحة الدائرة"
    elif kind == "circle_circumference":
        need_positive(a); value = 2 * pi * a; label = "محيط الدائرة"
    elif kind == "sphere_volume":
        need_positive(a); value = 4 / 3 * pi * a ** 3; label = "حجم الكرة"
    elif kind == "sphere_surface":
        need_positive(a); value = 4 * pi * a * a; label = "مساحة سطح الكرة"
    elif kind == "cylinder_volume":
        need_positive(a, b); value = pi * a * a * b; label = "حجم الأسطوانة"
    elif kind == "cone_volume":
        need_positive(a, b); value = pi * a * a * b / 3; label = "حجم المخروط"
    elif kind == "cube_volume":
        need_positive(a); value = a ** 3; label = "حجم المكعب"
    elif kind == "cube_surface":
        need_positive(a); value = 6 * a * a; label = "مساحة سطح المكعب"
    elif kind == "box_volume":
        need_positive(a, b, c); value = a * b * c; label = "حجم الصندوق"
    elif kind == "box_surface":
        need_positive(a, b, c); value = 2 * (a * b + a * c + b * c); label = "مساحة سطح الصندوق"
    elif kind == "triangle_area":
        need_positive(a, b); value = a * b / 2; label = "مساحة المثلث"
    elif kind == "triangle_heron":
        need_positive(a, b, c)
        s = (a + b + c) / 2
        if s <= max(a, b, c):
            raise ValueError("الأطوال لا تصنع مثلثًا")
        value = math.sqrt(s * (s - a) * (s - b) * (s - c)); label = "مساحة المثلث بأضلاعه"
    elif kind == "rectangle_area":
        need_positive(a, b); value = a * b; label = "مساحة المستطيل"
    elif kind == "rectangle_perimeter":
        need_positive(a, b); value = 2 * (a + b); label = "محيط المستطيل"
    elif kind == "square_area":
        need_positive(a); value = a * a; label = "مساحة المربع"
    elif kind == "trapezoid_area":
        need_positive(a, b, c); value = (a + b) / 2 * c; label = "مساحة شبه المنحرف"
    elif kind == "ellipse_area":
        need_positive(a, b); value = pi * a * b; label = "مساحة القطع الناقص"
    elif kind == "pyramid_volume":
        need_positive(a, b); value = a * b / 3; label = "حجم الهرم"
    elif kind == "hypotenuse":
        need_positive(a, b); value = math.hypot(a, b); label = "طول الوتر"
    elif kind == "leg":
        need_positive(a, b)
        if a <= b:
            raise ValueError("الوتر أكبر من الضلع المعروف")
        value = math.sqrt(a * a - b * b); label = "طول الضلع المجهول"
    elif kind == "percent_of":
        value = a * b / 100; label = f"{fmt_num(b)} بالمئة من {fmt_num(a)}"
    elif kind == "percent_change":
        if a == 0:
            raise ValueError("القيمة الأولى لا تكون صفرًا")
        value = (b - a) / abs(a) * 100; label = "نسبة التغير بالمئة"
    elif kind == "percent_what":
        if b == 0:
            raise ValueError("المجموع لا يكون صفرًا")
        value = a / b * 100; label = "النسبة بالمئة"
    elif kind == "discount":
        value = a * (1 - b / 100); label = "السعر بعد الخصم"
    elif kind == "discount_amount":
        value = a * b / 100; label = "قيمة الخصم"
    elif kind == "vat_add":
        value = a * (1 + b / 100); label = "السعر شامل الضريبة"
    elif kind == "vat_remove":
        value = a / (1 + b / 100); label = "السعر قبل الضريبة"
    elif kind == "vat_amount":
        value = a - a / (1 + b / 100); label = "قيمة الضريبة داخل السعر"
    elif kind == "tip":
        value = a * (1 + b / 100); label = "المجموع مع الإكرامية"
    elif kind == "split_bill":
        need_positive(b); value = a / b; label = "نصيب الشخص الواحد"
    elif kind == "simple_interest":
        value = a * b / 100 * c; label = "الفائدة البسيطة"
    elif kind == "compound":
        value = a * (1 + b / 100) ** c; label = "المبلغ بعد الفائدة المركبة"
    elif kind == "loan_payment":
        need_positive(a, c)
        r = b / 100 / 12
        value = a / c if r == 0 else a * r / (1 - (1 + r) ** -c)
        label = "القسط الشهري"
    elif kind == "loan_total":
        need_positive(a, c)
        r = b / 100 / 12
        pay = a / c if r == 0 else a * r / (1 - (1 + r) ** -c)
        value = pay * c; label = "إجمالي ما يدفع للقرض"
    elif kind == "bmi":
        need_positive(a, b); value = a / (b * b); label = "مؤشر كتلة الجسم"
    elif kind == "bmr_male":
        need_positive(a, b, c); value = 10 * a + 6.25 * b - 5 * c + 5; label = "معدل الأيض الأساسي للرجل بالسعرات"
    elif kind == "bmr_female":
        need_positive(a, b, c); value = 10 * a + 6.25 * b - 5 * c - 161; label = "معدل الأيض الأساسي للمرأة بالسعرات"
    elif kind == "water_intake":
        need_positive(a); value = a * 35; label = "الماء اليومي التقريبي بالمليلتر"
    elif kind == "ideal_weight_devine_male":
        need_positive(a); value = 50 + 2.3 * max(0, (a / 2.54) - 60); label = "الوزن المثالي التقريبي للرجل"
    elif kind == "ideal_weight_devine_female":
        need_positive(a); value = 45.5 + 2.3 * max(0, (a / 2.54) - 60); label = "الوزن المثالي التقريبي للمرأة"
    elif kind == "max_heart_rate":
        need_positive(a); value = 220 - a; label = "أقصى نبض تقريبي"
    elif kind == "pace":
        need_positive(a, b); value = b / a; label = "الوقت لكل كيلومتر بالدقائق"
    elif kind == "fuel_cost":
        need_positive(a, b); value = a / 100 * b * c; label = "تكلفة الوقود للرحلة"
    elif kind == "fuel_needed":
        need_positive(a, b); value = a / 100 * b; label = "الوقود اللازم باللتر"
    elif kind == "trip_time":
        need_positive(a, b); value = a / b; label = "زمن الرحلة بالساعات"
    elif kind == "electricity_cost":
        value = a * b * c; label = "تكلفة الكهرباء"
    elif kind == "electricity_kwh":
        value = a * b / 1000; label = "الاستهلاك بالكيلوواط ساعة"
    elif kind == "ohms_voltage":
        value = a * b; label = "الجهد بالفولت"
    elif kind == "ohms_current":
        if b == 0:
            raise ValueError("المقاومة لا تكون صفرًا")
        value = a / b; label = "التيار بالأمبير"
    elif kind == "ohms_resistance":
        if b == 0:
            raise ValueError("التيار لا يكون صفرًا")
        value = a / b; label = "المقاومة بالأوم"
    elif kind == "electric_power":
        value = a * b; label = "القدرة بالواط"
    elif kind == "aspect_height":
        need_positive(a, b, c); value = c * b / a; label = "الارتفاع المناسب للعرض"
    elif kind == "aspect_width":
        need_positive(a, b, c); value = c * a / b; label = "العرض المناسب للارتفاع"
    elif kind == "dpi_pixels":
        value = a / 2.54 * b; label = "عدد النقاط على الطول"
    elif kind == "print_cm":
        if b == 0:
            raise ValueError("الدقة لا تكون صفرًا")
        value = a / b * 2.54; label = "طول الطباعة بالسنتيمتر"
    elif kind == "gpa_percent":
        if b == 0:
            raise ValueError("المجموع الكلي لا يكون صفرًا")
        value = a / b * 100; label = "النسبة المئوية للدرجات"
    elif kind == "grade_needed":
        need_positive(c)
        value = (a * (b + c) - 0) / c if False else a
        label = "درجة مطلوبة تقريبية"
        # أ: الهدف، ب: مجموع ما حصل، ج: المتبقي من المجموع الكلي مئة
        value = (a - b) / c * 100 if c else a
    elif kind == "average_speed":
        need_positive(b); value = a / b; label = "متوسط السرعة"
    elif kind == "work_hours_pay":
        value = a * b; label = "الأجر قبل البدلات"
    elif kind == "overtime_pay":
        value = a * b * 1.5; label = "أجر الساعات الإضافية بمعدل مرة ونصف"
    elif kind == "rent_per_day":
        need_positive(b); value = a / b; label = "الإيجار اليومي"
    elif kind == "paint_liters":
        need_positive(b); value = a / b * max(1, c); label = "الدهان اللازم باللتر"
    elif kind == "tiles_count":
        need_positive(b, c); value = math.ceil(a / (b * c)); label = "عدد البلاطات التقريبي"
    elif kind == "concrete_volume":
        need_positive(a, b, c); value = a * b * c; label = "حجم الخرسانة بالمتر المكعب"
    elif kind == "bricks_count":
        need_positive(b); value = math.ceil(a * b); label = "عدد الطوب التقريبي"
    elif kind == "savings_goal_monthly":
        need_positive(b); value = a / b; label = "الادخار الشهري اللازم"
    elif kind == "inflation_future":
        value = a * (1 + b / 100) ** c; label = "السعر المستقبلي بعد التضخم"
    elif kind == "present_value":
        value = a / (1 + b / 100) ** c; label = "القيمة الحالية"
    elif kind == "markup":
        value = a * (1 + b / 100); label = "سعر البيع بعد هامش الربح"
    elif kind == "margin_amount":
        value = a * b / 100; label = "قيمة هامش الربح"
    elif kind == "break_even_units":
        if b <= c:
            raise ValueError("سعر البيع أكبر من تكلفة الوحدة")
        value = a / (b - c); label = "عدد الوحدات لنقطة التعادل"
    elif kind == "conversion_rate":
        if b == 0:
            raise ValueError("عدد الزوار لا يكون صفرًا")
        value = a / b * 100; label = "معدل التحويل بالمئة"
    elif kind == "click_cost":
        if b == 0:
            raise ValueError("عدد النقرات لا يكون صفرًا")
        value = a / b; label = "تكلفة النقرة"
    elif kind == "roas":
        if b == 0:
            raise ValueError("تكلفة الإعلان لا تكون صفرًا")
        value = a / b; label = "العائد على الإنفاق الإعلاني"
    else:
        raise ValueError("حاسبة غير معروفة")
    msg = f"{label}: {fmt_num(value)}"
    return _write(out_dir, slug, msg, msg, {"value": value})

CALC_DEFS = [
    ("circle_area", "مساحة دائرة", "Circle area", [("a", "نصف القطر", 5)]),
    ("circle_circumference", "محيط دائرة", "Circle circumference", [("a", "نصف القطر", 5)]),
    ("sphere_volume", "حجم كرة", "Sphere volume", [("a", "نصف القطر", 5)]),
    ("sphere_surface", "مساحة سطح كرة", "Sphere surface", [("a", "نصف القطر", 5)]),
    ("cylinder_volume", "حجم أسطوانة", "Cylinder volume", [("a", "نصف القطر", 3), ("b", "الارتفاع", 10)]),
    ("cone_volume", "حجم مخروط", "Cone volume", [("a", "نصف القطر", 3), ("b", "الارتفاع", 10)]),
    ("cube_volume", "حجم مكعب", "Cube volume", [("a", "طول الضلع", 4)]),
    ("cube_surface", "مساحة سطح مكعب", "Cube surface", [("a", "طول الضلع", 4)]),
    ("box_volume", "حجم صندوق", "Box volume", [("a", "الطول", 4), ("b", "العرض", 3), ("c", "الارتفاع", 2)]),
    ("box_surface", "مساحة سطح صندوق", "Box surface", [("a", "الطول", 4), ("b", "العرض", 3), ("c", "الارتفاع", 2)]),
    ("triangle_area", "مساحة مثلث", "Triangle area", [("a", "القاعدة", 6), ("b", "الارتفاع", 4)]),
    ("triangle_heron", "مساحة مثلث بأضلاعه", "Triangle area by sides", [("a", "الضلع الأول", 3), ("b", "الضلع الثاني", 4), ("c", "الضلع الثالث", 5)]),
    ("rectangle_area", "مساحة مستطيل", "Rectangle area", [("a", "الطول", 6), ("b", "العرض", 4)]),
    ("rectangle_perimeter", "محيط مستطيل", "Rectangle perimeter", [("a", "الطول", 6), ("b", "العرض", 4)]),
    ("square_area", "مساحة مربع", "Square area", [("a", "طول الضلع", 5)]),
    ("trapezoid_area", "مساحة شبه منحرف", "Trapezoid area", [("a", "القاعدة الأولى", 8), ("b", "القاعدة الثانية", 5), ("c", "الارتفاع", 4)]),
    ("ellipse_area", "مساحة قطع ناقص", "Ellipse area", [("a", "نصف المحور الأول", 5), ("b", "نصف المحور الثاني", 3)]),
    ("pyramid_volume", "حجم هرم", "Pyramid volume", [("a", "مساحة القاعدة", 36), ("b", "الارتفاع", 9)]),
    ("hypotenuse", "طول الوتر", "Hypotenuse", [("a", "الضلع الأول", 3), ("b", "الضلع الثاني", 4)]),
    ("leg", "ضلع مثلث مجهول", "Missing triangle leg", [("a", "الوتر", 5), ("b", "الضلع المعروف", 3)]),
    ("percent_of", "نسبة من عدد", "Percent of a number", [("a", "العدد", 200), ("b", "النسبة بالمئة", 15)]),
    ("percent_change", "نسبة التغير", "Percent change", [("a", "القيمة القديمة", 80), ("b", "القيمة الجديدة", 100)]),
    ("percent_what", "كم النسبة", "What percent", [("a", "الجزء", 30), ("b", "المجموع", 120)]),
    ("discount", "سعر بعد خصم", "Price after discount", [("a", "السعر", 200), ("b", "الخصم بالمئة", 25)]),
    ("discount_amount", "قيمة خصم", "Discount amount", [("a", "السعر", 200), ("b", "الخصم بالمئة", 25)]),
    ("vat_add", "إضافة ضريبة", "Add tax", [("a", "السعر قبل الضريبة", 100), ("b", "الضريبة بالمئة", 15)]),
    ("vat_remove", "استخراج سعر قبل ضريبة", "Remove tax", [("a", "السعر شامل الضريبة", 115), ("b", "الضريبة بالمئة", 15)]),
    ("vat_amount", "قيمة ضريبة داخل سعر", "Tax inside price", [("a", "السعر شامل الضريبة", 115), ("b", "الضريبة بالمئة", 15)]),
    ("tip", "مجموع مع إكرامية", "Total with tip", [("a", "قيمة الفاتورة", 200), ("b", "الإكرامية بالمئة", 10)]),
    ("split_bill", "تقسيم فاتورة", "Split a bill", [("a", "قيمة الفاتورة", 300), ("b", "عدد الأشخاص", 4)]),
    ("simple_interest", "فائدة بسيطة", "Simple interest", [("a", "المبلغ", 10000), ("b", "النسبة السنوية بالمئة", 5), ("c", "السنوات", 3)]),
    ("compound", "فائدة مركبة", "Compound growth", [("a", "المبلغ", 10000), ("b", "النسبة السنوية بالمئة", 5), ("c", "السنوات", 3)]),
    ("loan_payment", "قسط قرض شهري", "Loan monthly payment", [("a", "مبلغ القرض", 50000), ("b", "النسبة السنوية بالمئة", 6), ("c", "عدد الأشهر", 36)]),
    ("loan_total", "إجمالي دفع قرض", "Loan total paid", [("a", "مبلغ القرض", 50000), ("b", "النسبة السنوية بالمئة", 6), ("c", "عدد الأشهر", 36)]),
    ("bmi", "مؤشر كتلة الجسم", "Body mass index", [("a", "الوزن بالكيلوجرام", 70), ("b", "الطول بالمتر", 1.75)]),
    ("bmr_male", "أيض أساسي للرجل", "Male basal metabolic rate", [("a", "الوزن بالكيلوجرام", 70), ("b", "الطول بالسنتيمتر", 175), ("c", "العمر", 30)]),
    ("bmr_female", "أيض أساسي للمرأة", "Female basal metabolic rate", [("a", "الوزن بالكيلوجرام", 60), ("b", "الطول بالسنتيمتر", 165), ("c", "العمر", 30)]),
    ("water_intake", "ماء يومي تقريبي", "Daily water estimate", [("a", "الوزن بالكيلوجرام", 70)]),
    ("ideal_weight_devine_male", "وزن مثالي للرجل", "Ideal weight male", [("a", "الطول بالسنتيمتر", 175)]),
    ("ideal_weight_devine_female", "وزن مثالي للمرأة", "Ideal weight female", [("a", "الطول بالسنتيمتر", 165)]),
    ("max_heart_rate", "أقصى نبض تقريبي", "Max heart rate estimate", [("a", "العمر", 30)]),
    ("pace", "إيقاع جري", "Running pace", [("a", "المسافة بالكيلومتر", 10), ("b", "الوقت بالدقائق", 55)]),
    ("fuel_cost", "تكلفة وقود رحلة", "Trip fuel cost", [("a", "المسافة بالكيلومتر", 400), ("b", "الاستهلاك لتر لكل مئة", 8), ("c", "سعر اللتر", 2.2)]),
    ("fuel_needed", "وقود لازم لرحلة", "Fuel needed", [("a", "المسافة بالكيلومتر", 400), ("b", "الاستهلاك لتر لكل مئة", 8)]),
    ("trip_time", "زمن رحلة", "Trip time", [("a", "المسافة بالكيلومتر", 400), ("b", "السرعة بالكيلومتر ساعة", 100)]),
    ("electricity_cost", "تكلفة كهرباء", "Electricity cost", [("a", "الاستهلاك بالكيلوواط ساعة", 500), ("b", "سعر الكيلوواط ساعة", 0.3), ("c", "عدد الفترات", 1)]),
    ("electricity_kwh", "استهلاك جهاز", "Device energy use", [("a", "قدرة الجهاز بالواط", 1500), ("b", "ساعات التشغيل", 5)]),
    ("ohms_voltage", "جهد من تيار ومقاومة", "Voltage from current", [("a", "التيار بالأمبير", 2), ("b", "المقاومة بالأوم", 12)]),
    ("ohms_current", "تيار من جهد ومقاومة", "Current from voltage", [("a", "الجهد بالفولت", 12), ("b", "المقاومة بالأوم", 6)]),
    ("ohms_resistance", "مقاومة من جهد وتيار", "Resistance", [("a", "الجهد بالفولت", 12), ("b", "التيار بالأمبير", 2)]),
    ("electric_power", "قدرة كهربائية", "Electric power", [("a", "الجهد بالفولت", 220), ("b", "التيار بالأمبير", 5)]),
    ("aspect_height", "ارتفاع بنسبة أبعاد", "Aspect height", [("a", "عرض النسبة", 16), ("b", "ارتفاع النسبة", 9), ("c", "العرض الفعلي", 1920)]),
    ("aspect_width", "عرض بنسبة أبعاد", "Aspect width", [("a", "عرض النسبة", 16), ("b", "ارتفاع النسبة", 9), ("c", "الارتفاع الفعلي", 1080)]),
    ("dpi_pixels", "نقاط طباعة لطول", "Print pixels", [("a", "الطول بالسنتيمتر", 10), ("b", "الدقة بالنقطة لكل بوصة", 300)]),
    ("print_cm", "طول طباعة من نقاط", "Print length", [("a", "عدد النقاط", 3000), ("b", "الدقة بالنقطة لكل بوصة", 300)]),
    ("gpa_percent", "نسبة درجات", "Grade percent", [("a", "ما حصلت عليه", 85), ("b", "المجموع الكلي", 100)]),
    ("grade_needed", "درجة لازمة لهدف", "Grade needed", [("a", "الهدف من مئة", 90), ("b", "ما جمعته حتى الآن", 60), ("c", "المتبقي من المجموع", 40)]),
    ("average_speed", "متوسط سرعة", "Average speed", [("a", "المسافة", 300), ("b", "الوقت بالساعات", 3)]),
    ("work_hours_pay", "أجر ساعات عمل", "Work pay", [("a", "الساعات", 40), ("b", "أجر الساعة", 50)]),
    ("overtime_pay", "أجر إضافي", "Overtime pay", [("a", "ساعات الإضافي", 10), ("b", "أجر الساعة", 50)]),
    ("rent_per_day", "إيجار يومي", "Rent per day", [("a", "الإيجار للفترة", 30000), ("b", "أيام الفترة", 365)]),
    ("paint_liters", "دهان لازم", "Paint needed", [("a", "مساحة الجدران بالمتر المربع", 80), ("b", "تغطية اللتر بالمتر المربع", 10), ("c", "عدد الطبقات", 2)]),
    ("tiles_count", "عدد بلاط", "Tiles needed", [("a", "مساحة الأرض بالمتر المربع", 30), ("b", "طول البلاطة بالمتر", 0.6), ("c", "عرض البلاطة بالمتر", 0.6)]),
    ("concrete_volume", "حجم خرسانة", "Concrete volume", [("a", "الطول بالمتر", 10), ("b", "العرض بالمتر", 5), ("c", "السماكة بالمتر", 0.2)]),
    ("bricks_count", "عدد طوب", "Bricks needed", [("a", "مساحة الجدار بالمتر المربع", 20), ("b", "طوبة لكل متر مربع", 50)]),
    ("savings_goal_monthly", "ادخار شهري لهدف", "Monthly saving goal", [("a", "المبلغ الهدف", 60000), ("b", "عدد الأشهر", 24)]),
    ("inflation_future", "سعر بعد تضخم", "Future price", [("a", "السعر الحالي", 100), ("b", "التضخم السنوي بالمئة", 3), ("c", "السنوات", 5)]),
    ("present_value", "قيمة حالية", "Present value", [("a", "المبلغ المستقبلي", 10000), ("b", "النسبة السنوية بالمئة", 5), ("c", "السنوات", 3)]),
    ("markup", "سعر بيع بهامش", "Price with markup", [("a", "التكلفة", 80), ("b", "الهامش بالمئة", 25)]),
    ("margin_amount", "قيمة هامش ربح", "Margin amount", [("a", "التكلفة", 80), ("b", "الهامش بالمئة", 25)]),
    ("break_even_units", "نقطة تعادل", "Break even units", [("a", "التكاليف الثابتة", 10000), ("b", "سعر بيع الوحدة", 50), ("c", "تكلفة الوحدة", 30)]),
    ("conversion_rate", "معدل تحويل", "Conversion rate", [("a", "عدد المشترين", 50), ("b", "عدد الزوار", 2000)]),
    ("click_cost", "تكلفة نقرة", "Cost per click", [("a", "تكلفة الحملة", 1000), ("b", "عدد النقرات", 250)]),
    ("roas", "عائد إعلان", "Return on ad spend", [("a", "الإيراد من الإعلان", 5000), ("b", "تكلفة الإعلان", 1000)]),
]

def stats_tool(kind, text, out_dir, slug="stats"):
    nums = [float(x) for x in re.findall(r"-?\d+(?:\.\d+)?", str(text))]
    if not nums:
        raise ValueError("اكتب أرقامًا مفصولة بمسافات أو فواصل")
    s = sorted(nums)
    n = len(nums)
    if kind == "mean":
        value = sum(nums) / n; label = "المتوسط"
    elif kind == "median":
        value = s[n // 2] if n % 2 else (s[n // 2 - 1] + s[n // 2]) / 2; label = "الوسيط"
    elif kind == "mode":
        value = Counter(nums).most_common(1)[0][0]; label = "المنوال"
    elif kind == "range":
        value = max(nums) - min(nums); label = "المدى"
    elif kind == "sum":
        value = sum(nums); label = "المجموع"
    elif kind == "product":
        value = math.prod(nums); label = "حاصل الضرب"
    elif kind == "min":
        value = min(nums); label = "الأصغر"
    elif kind == "max":
        value = max(nums); label = "الأكبر"
    elif kind == "variance":
        m = sum(nums) / n; value = sum((x - m) ** 2 for x in nums) / n; label = "التباين"
    elif kind == "stdev":
        m = sum(nums) / n; value = math.sqrt(sum((x - m) ** 2 for x in nums) / n); label = "الانحراف المعياري"
    elif kind == "q1":
        value = s[max(0, (n - 1) // 4)]; label = "الربيع الأول تقريبًا"
    elif kind == "q3":
        value = s[min(n - 1, 3 * (n - 1) // 4)]; label = "الربيع الثالث تقريبًا"
    elif kind == "geometric_mean":
        if any(x <= 0 for x in nums):
            raise ValueError("المتوسط الهندسي يحتاج أرقامًا موجبة")
        value = math.exp(sum(math.log(x) for x in nums) / n); label = "المتوسط الهندسي"
    elif kind == "harmonic_mean":
        if any(x == 0 for x in nums):
            raise ValueError("المتوسط التوافقي لا يقبل صفرًا")
        value = n / sum(1 / x for x in nums); label = "المتوسط التوافقي"
    elif kind == "rms":
        value = math.sqrt(sum(x * x for x in nums) / n); label = "جذر متوسط المربعات"
    elif kind == "count":
        value = n; label = "عدد الأرقام"
    else:
        raise ValueError("إحصائية غير معروفة")
    msg = f"{label}: {fmt_num(value)}"
    return _write(out_dir, slug, msg, msg, {"value": value})

def number_tool(kind, a, b, out_dir, slug="number"):
    a_i, b_i = int(a), int(b)
    if kind == "factorial":
        if a_i < 0 or a_i > 500:
            raise ValueError("العدد بين صفر وخمس مئة")
        value = math.factorial(a_i); label = "المضروب"
    elif kind == "fibonacci":
        if a_i < 0 or a_i > 500:
            raise ValueError("العدد بين صفر وخمس مئة")
        x, y = 0, 1
        for _ in range(a_i):
            x, y = y, x + y
        value = x; label = "عدد فيبوناتشي"
    elif kind == "gcd":
        value = math.gcd(a_i, b_i); label = "القاسم المشترك الأكبر"
    elif kind == "lcm":
        value = math.lcm(a_i, b_i) if a_i and b_i else 0; label = "المضاعف المشترك الأصغر"
    elif kind == "is_prime":
        n = abs(a_i)
        value = 1 if n > 1 and all(n % i for i in range(2, int(n ** 0.5) + 1)) else 0
        label = "أولي نعم واحد لا صفر"
    elif kind == "next_prime":
        n = max(2, a_i + 1)
        while not all(n % i for i in range(2, int(n ** 0.5) + 1)):
            n += 1
        value = n; label = "العدد الأولي التالي"
    elif kind == "divisors":
        n = abs(a_i)
        if n == 0:
            raise ValueError("اكتب عددًا غير صفر")
        divs = [i for i in range(1, int(n ** 0.5) + 1) if n % i == 0]
        divs += [n // i for i in reversed(divs) if i * i != n]
        msg = "القواسم: " + "، ".join(str(x) for x in divs)
        return _write(out_dir, slug, msg, msg, {"value": divs})
    elif kind == "prime_factors":
        n = abs(a_i)
        if n < 2:
            raise ValueError("اكتب عددًا أكبر من واحد")
        factors = []
        d = 2
        while d * d <= n:
            while n % d == 0:
                factors.append(d); n //= d
            d += 1
        if n > 1:
            factors.append(n)
        msg = "العوامل الأولية: " + " × ".join(str(x) for x in factors)
        return _write(out_dir, slug, msg, msg, {"value": factors})
    elif kind == "power":
        value = a ** b; label = "نتيجة الأس"
    elif kind == "sqrt":
        if a < 0:
            raise ValueError("لا جذر حقيقي لعدد سالب")
        value = math.sqrt(a); label = "الجذر التربيعي"
    elif kind == "cbrt":
        value = math.copysign(abs(a) ** (1 / 3), a); label = "الجذر التكعيبي"
    elif kind == "log10":
        if a <= 0:
            raise ValueError("اللوغاريتم يحتاج عددًا موجبًا")
        value = math.log10(a); label = "اللوغاريتم العشري"
    elif kind == "ln":
        if a <= 0:
            raise ValueError("اللوغاريتم يحتاج عددًا موجبًا")
        value = math.log(a); label = "اللوغاريتم الطبيعي"
    elif kind == "sin_deg":
        value = math.sin(math.radians(a)); label = "جيب الزاوية"
    elif kind == "cos_deg":
        value = math.cos(math.radians(a)); label = "جيب تمام الزاوية"
    elif kind == "tan_deg":
        value = math.tan(math.radians(a)); label = "ظل الزاوية"
    elif kind == "fraction_simplify":
        if b_i == 0:
            raise ValueError("المقام لا يكون صفرًا")
        g = math.gcd(a_i, b_i)
        msg = f"الكسر المبسط: {a_i // g}/{b_i // g}"
        return _write(out_dir, slug, msg, msg, {"value": (a_i // g, b_i // g)})
    elif kind == "fraction_decimal":
        if b == 0:
            raise ValueError("المقام لا يكون صفرًا")
        value = a / b; label = "قيمة الكسر العشرية"
    elif kind == "roman":
        if not 1 <= a_i <= 3999:
            raise ValueError("العدد بين واحد وثلاثة آلاف وتسع مئة وتسعة وتسعين")
        table = [(1000, "M"), (900, "CM"), (500, "D"), (400, "CD"), (100, "C"), (90, "XC"),
                 (50, "L"), (40, "XL"), (10, "X"), (9, "IX"), (5, "V"), (4, "IV"), (1, "I")]
        n, out = a_i, ""
        for v, s in table:
            while n >= v:
                out += s; n -= v
        return _write(out_dir, slug, out, out, {"value": out})
    elif kind == "combination":
        if b_i < 0 or b_i > a_i:
            raise ValueError("عدد الاختيار لا يتجاوز المجموع")
        value = math.comb(a_i, b_i); label = "عدد التوافيق"
    elif kind == "permutation":
        if b_i < 0 or b_i > a_i:
            raise ValueError("عدد الاختيار لا يتجاوز المجموع")
        value = math.perm(a_i, b_i); label = "عدد التباديل"
    else:
        raise ValueError("أداة أرقام غير معروفة")
    msg = f"{label}: {fmt_num(value)}"
    return _write(out_dir, slug, msg, msg, {"value": value})

AR_ONES = ["صفر", "واحد", "اثنان", "ثلاثة", "أربعة", "خمسة", "ستة", "سبعة", "ثمانية", "تسعة",
           "عشرة", "أحد عشر", "اثنا عشر", "ثلاثة عشر", "أربعة عشر", "خمسة عشر", "ستة عشر",
           "سبعة عشر", "ثمانية عشر", "تسعة عشر"]
AR_TENS = ["", "", "عشرون", "ثلاثون", "أربعون", "خمسون", "ستون", "سبعون", "ثمانون", "تسعون"]
AR_HUNDREDS = ["", "مئة", "مئتان", "ثلاث مئة", "أربع مئة", "خمس مئة", "ست مئة", "سبع مئة", "ثماني مئة", "تسع مئة"]
EN_ONES = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine",
           "ten", "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen",
           "seventeen", "eighteen", "nineteen"]
EN_TENS = ["", "", "twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety"]

def _ar_under_1000(n):
    parts = []
    if n >= 100:
        parts.append(AR_HUNDREDS[n // 100]); n %= 100
    if n:
        if n < 20:
            parts.append(AR_ONES[n])
        else:
            ones, tens = n % 10, n // 10
            parts.append((AR_ONES[ones] + " و" if ones else "") + AR_TENS[tens])
    return " و".join(parts)

def number_words_ar(n):
    n = int(n)
    if n == 0:
        return "صفر"
    if n < 0:
        return "سالب " + number_words_ar(-n)
    scales = [(10 ** 9, "مليار", "ملياران", "مليارات"), (10 ** 6, "مليون", "مليونان", "ملايين"),
              (1000, "ألف", "ألفان", "آلاف")]
    parts = []
    for scale, one, two, many in scales:
        if n >= scale:
            q, n = divmod(n, scale)
            if q == 1:
                parts.append(one)
            elif q == 2:
                parts.append(two)
            elif q <= 10:
                parts.append(_ar_under_1000(q) + " " + many)
            else:
                parts.append(_ar_under_1000(q) + " " + one)
    if n:
        parts.append(_ar_under_1000(n))
    return " و".join(parts)

def _en_under_1000(n):
    parts = []
    if n >= 100:
        parts.append(EN_ONES[n // 100] + " hundred"); n %= 100
    if n:
        if n < 20:
            parts.append(EN_ONES[n])
        else:
            parts.append(EN_TENS[n // 10] + ("-" + EN_ONES[n % 10] if n % 10 else ""))
    return " ".join(parts)

def number_words_en(n):
    n = int(n)
    if n == 0:
        return "zero"
    if n < 0:
        return "minus " + number_words_en(-n)
    scales = [(10 ** 9, "billion"), (10 ** 6, "million"), (1000, "thousand")]
    parts = []
    for scale, name in scales:
        if n >= scale:
            q, n = divmod(n, scale)
            parts.append(_en_under_1000(q) + " " + name)
    if n:
        parts.append(_en_under_1000(n))
    return " ".join(parts)

def number_words_tool(lang, value, out_dir, slug="number-words"):
    n = int(value)
    out = number_words_ar(n) if lang == "ar" else number_words_en(n)
    return _write(out_dir, slug, out, out, {"value": out})

# ----------------------------------------------------------------- التواريخ
def date_tool(kind, date_text, days, out_dir, slug="date"):
    s = str(date_text).strip()
    try:
        d = datetime.date.fromisoformat(s) if s else datetime.date.today()
    except ValueError:
        raise ValueError("اكتب التاريخ بصيغة سنة شهر يوم مثل 2026-01-15")
    days = int(days)
    ar_days = ["الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت", "الأحد"]
    if kind == "add_days":
        out = d + datetime.timedelta(days=days); msg = f"التاريخ بعد {days} يوم: {out.isoformat()}"
        value = out.isoformat()
    elif kind == "sub_days":
        out = d - datetime.timedelta(days=days); msg = f"التاريخ قبل {days} يوم: {out.isoformat()}"
        value = out.isoformat()
    elif kind == "add_weeks":
        out = d + datetime.timedelta(weeks=days); msg = f"التاريخ بعد {days} أسبوع: {out.isoformat()}"
        value = out.isoformat()
    elif kind == "add_months":
        month = d.month - 1 + days
        year = d.year + month // 12; month = month % 12 + 1
        day = min(d.day, [31, 29 if year % 4 == 0 and (year % 100 != 0 or year % 400 == 0) else 28,
                          31, 30, 31, 30, 31, 31, 30, 31, 30, 31][month - 1])
        out = datetime.date(year, month, day)
        msg = f"التاريخ بعد {days} شهر: {out.isoformat()}"; value = out.isoformat()
    elif kind == "add_years":
        try:
            out = d.replace(year=d.year + days)
        except ValueError:
            out = d.replace(year=d.year + days, day=28)
        msg = f"التاريخ بعد {days} سنة: {out.isoformat()}"; value = out.isoformat()
    elif kind == "weekday":
        msg = f"يوم {d.isoformat()} هو {ar_days[d.weekday()]}"; value = ar_days[d.weekday()]
    elif kind == "day_of_year":
        value = d.timetuple().tm_yday; msg = f"ترتيب اليوم في السنة: {value}"
    elif kind == "week_number":
        value = d.isocalendar()[1]; msg = f"رقم الأسبوع: {value}"
    elif kind == "days_until":
        value = (d - datetime.date.today()).days; msg = f"المتبقي حتى {d.isoformat()}: {value} يوم"
    elif kind == "age":
        today = datetime.date.today()
        years = today.year - d.year - ((today.month, today.day) < (d.month, d.day))
        value = years; msg = f"العمر: {years} سنة"
    elif kind == "unix":
        value = int(datetime.datetime(d.year, d.month, d.day,
                                      tzinfo=datetime.timezone.utc).timestamp())
        msg = f"الطابع الزمني: {value}"
    elif kind == "from_unix":
        out = datetime.datetime.fromtimestamp(days, tz=datetime.timezone.utc)
        value = out.isoformat(); msg = f"التاريخ: {value}"
    elif kind == "hijri_approx":
        # تحويل تقريبي موثق الصيغة، موسوم بأنه تقريبي
        jd = d.toordinal() + 1721425
        l = jd - 1948440 + 10632
        n = (l - 1) // 10631
        l = l - 10631 * n + 354
        j = ((10985 - l) // 5316) * ((50 * l) // 17719) + (l // 5670) * ((43 * l) // 15238)
        l = l - ((30 - j) // 15) * ((17719 * j) // 50) - (j // 16) * ((15238 * j) // 43) + 29
        month = (24 * l) // 709
        day = l - (709 * month) // 24
        year = 30 * n + j - 30
        value = f"{year}-{month:02d}-{day:02d}"
        msg = f"التاريخ الهجري التقريبي: {value}\nقد يختلف بيوم عن التقويم الرسمي"
    else:
        raise ValueError("أداة تاريخ غير معروفة")
    return _write(out_dir, slug, msg, msg, {"value": value})

# ---------------------------------------------------------------- المولدات
def password_preset(length, charset, count, out_dir, slug="passwords"):
    pools = {
        "lower": string.ascii_lowercase,
        "letters": string.ascii_letters,
        "alnum": string.ascii_letters + string.digits,
        "full": string.ascii_letters + string.digits + "!@#$%^&*()-_=+[]{}",
        "digits": string.digits,
        "hex": "0123456789abcdef",
        "base32": "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567",
        "no_ambiguous": "abcdefghjkmnpqrstuvwxyzABCDEFGHJKMNPQRSTUVWXYZ23456789",
    }
    pool = pools[charset]
    rows = ["".join(secrets.choice(pool) for _ in range(int(length))) for _ in range(int(count))]
    return _write(out_dir, slug, "\n".join(rows), "\n".join(rows), {"values": rows})

def pin_preset(length, count, out_dir, slug="pins"):
    rows = ["".join(secrets.choice(string.digits) for _ in range(int(length)))
            for _ in range(int(count))]
    return _write(out_dir, slug, "\n".join(rows), "\n".join(rows), {"values": rows})

def uuid_preset(version, count, namespace_text, out_dir, slug="uuids"):
    rows = []
    for _ in range(int(count)):
        if version == 1:
            rows.append(str(uuid.uuid1()))
        elif version == 3:
            rows.append(str(uuid.uuid3(uuid.NAMESPACE_DNS, str(namespace_text or "example.com"))))
        elif version == 5:
            rows.append(str(uuid.uuid5(uuid.NAMESPACE_DNS, str(namespace_text or "example.com"))))
        else:
            rows.append(str(uuid.uuid4()))
    return _write(out_dir, slug, "\n".join(rows), "\n".join(rows), {"values": rows})

def random_preset(low, high, count, unique, out_dir, slug="random"):
    low, high, count = int(low), int(high), int(count)
    if unique:
        if count > high - low + 1:
            raise ValueError("العدد أكبر من النطاق")
        rows = []
        seen = set()
        while len(rows) < count:
            v = secrets.randbelow(high - low + 1) + low
            if v not in seen:
                seen.add(v); rows.append(v)
    else:
        rows = [secrets.randbelow(high - low + 1) + low for _ in range(count)]
    msg = "، ".join(str(x) for x in rows)
    return _write(out_dir, slug, "\n".join(str(x) for x in rows), msg, {"values": rows})

def dice_preset(sides, count, out_dir, slug="dice"):
    rows = [secrets.randbelow(int(sides)) + 1 for _ in range(int(count))]
    msg = f"النرد: {'، '.join(str(x) for x in rows)}\nالمجموع: {sum(rows)}"
    return _write(out_dir, slug, msg, msg, {"values": rows, "total": sum(rows)})

def coin_preset(count, out_dir, slug="coin"):
    rows = ["صورة" if secrets.randbelow(2) else "كتابة" for _ in range(int(count))]
    msg = "، ".join(rows)
    return _write(out_dir, slug, msg, msg, {"values": rows})

LOREM_AR = ("المعرفة قوة والتنظيم أساس النجاح في كل عمل. حين ترتب ملفاتك وأفكارك "
            "تختصر وقتك وتصل إلى هدفك بثقة. التجربة تعلم الإنسان ما لا تعلمه الكتب وحدها. "
            "كل مشروع كبير يبدأ بخطوة صغيرة واضحة ثم يكبر بالصبر والمثابرة.")
LOREM_EN = ("Knowledge grows when it is organized and shared with care. "
            "A clear plan turns hard work into steady progress every day. "
            "Good tools save time and let people focus on what matters most. "
            "Every large project begins with one small and clear step.")

def lorem_preset(lang, paragraphs, out_dir, slug="lorem"):
    base = LOREM_AR if lang == "ar" else LOREM_EN
    rows = [base for _ in range(int(paragraphs))]
    text = "\n\n".join(rows)
    return _write(out_dir, slug, text, text[:300], {"value": text})

def qr_preset(kind, text, size, dark, light, out_dir, slug="qr"):
    t = str(text).strip()
    if not t:
        raise ValueError("اكتب المحتوى")
    if kind == "wifi":
        # الصيغة: الاسم وكلمة المرور مفصولة بخط عمودي
        parts = t.split("|")
        ssid = parts[0].strip()
        password = parts[1].strip() if len(parts) > 1 else ""
        payload = f"WIFI:T:WPA;S:{ssid};P:{password};;"
    elif kind == "email":
        payload = "mailto:" + t
    elif kind == "sms":
        payload = "sms:" + t
    elif kind == "tel":
        payload = "tel:" + t
    elif kind == "geo":
        payload = "geo:" + t.replace(" ", "")
    elif kind == "whatsapp":
        digits = re.sub(r"\D", "", t)
        payload = "https://wa.me/" + digits
    elif kind == "vcard":
        parts = [p.strip() for p in t.split("|")]
        name = parts[0]
        phone = parts[1] if len(parts) > 1 else ""
        email = parts[2] if len(parts) > 2 else ""
        payload = f"BEGIN:VCARD\nVERSION:3.0\nFN:{name}\nTEL:{phone}\nEMAIL:{email}\nEND:VCARD"
    else:
        payload = t
    import qrcode
    qr = qrcode.QRCode(box_size=int(size), border=3)
    qr.add_data(payload); qr.make(fit=True)
    img = qr.make_image(fill_color=dark, back_color=light)
    p = out_path(out_dir, slug + ".png"); img.save(str(p))
    return result([p], "تم إنشاء الرمز", {"payload": payload})

BARCODE_TYPES = ["code128", "code39", "ean13", "ean8", "upca", "isbn13", "isbn10",
                 "issn", "itf", "codabar", "pzn", "jan"]

def barcode_preset(kind, text, out_dir, slug="barcode"):
    import barcode
    from barcode.writer import ImageWriter
    t = str(text).strip()
    if not t:
        raise ValueError("اكتب الرقم أو النص")
    code = barcode.get(kind, t, writer=ImageWriter())
    p = out_path(out_dir, slug + ".png")
    code.save(str(p.with_suffix("")))
    return result([p], f"تم إنشاء الباركود {code.get_fullcode()}", {"value": code.get_fullcode()})

# ------------------------------------------------------------------- النصوص
def _need_text(text):
    if not str(text).strip():
        raise ValueError("اكتب النص")
    return str(text)

AR_DIACRITICS = re.compile(r"[\u064b-\u065f\u0670]")
AR_TATWEEL = "\u0640"

def text_transform(kind, text, arg, out_dir, slug="text"):
    t = _need_text(text)
    arg = str(arg or "")
    lines = t.splitlines()
    words = t.split()
    if kind == "upper":
        out = t.upper()
    elif kind == "lower":
        out = t.lower()
    elif kind == "title":
        out = t.title()
    elif kind == "capitalize":
        out = t.capitalize()
    elif kind == "swapcase":
        out = t.swapcase()
    elif kind == "sentence_case":
        out = ". ".join(p.strip().capitalize() for p in t.split("."))
    elif kind == "camel":
        parts = re.findall(r"[A-Za-z0-9]+", t)
        out = (parts[0].lower() + "".join(p.title() for p in parts[1:])) if parts else ""
    elif kind == "pascal":
        out = "".join(p.title() for p in re.findall(r"[A-Za-z0-9]+", t))
    elif kind == "snake":
        out = "_".join(re.findall(r"[A-Za-z0-9]+", t.lower()))
    elif kind == "kebab":
        out = "-".join(re.findall(r"[A-Za-z0-9]+", t.lower()))
    elif kind == "constant":
        out = "_".join(re.findall(r"[A-Za-z0-9]+", t.upper()))
    elif kind == "slug":
        s = unicodedata.normalize("NFKD", t).encode("ascii", "ignore").decode()
        out = re.sub(r"[^a-z0-9]+", "-", s.lower()).strip("-")
    elif kind == "strip_diacritics":
        out = AR_DIACRITICS.sub("", t)
    elif kind == "strip_tatweel":
        out = t.replace(AR_TATWEEL, "")
    elif kind == "normalize_arabic":
        out = (t.replace("إ", "ا").replace("أ", "ا").replace("آ", "ا")
               .replace("ة", "ه").replace("ى", "ي").replace(AR_TATWEEL, ""))
        out = AR_DIACRITICS.sub("", out)
    elif kind == "arabic_digits_to_western":
        table = str.maketrans("٠١٢٣٤٥٦٧٨٩۰۱۲۳۴۵۶۷۸۹", "01234567890123456789")
        out = t.translate(table)
    elif kind == "western_digits_to_arabic":
        out = t.translate(str.maketrans("0123456789", "٠١٢٣٤٥٦٧٨٩"))
    elif kind == "remove_digits":
        out = re.sub(r"\d", "", t)
    elif kind == "remove_punctuation":
        out = "".join(c for c in t if not unicodedata.category(c).startswith("P"))
    elif kind == "remove_spaces":
        out = re.sub(r"\s+", "", t)
    elif kind == "collapse_spaces":
        out = re.sub(r"[ \t]+", " ", t)
    elif kind == "trim_lines":
        out = "\n".join(l.strip() for l in lines)
    elif kind == "remove_empty_lines":
        out = "\n".join(l for l in lines if l.strip())
    elif kind == "sort_lines_asc":
        out = "\n".join(sorted([l for l in lines if l.strip()]))
    elif kind == "sort_lines_desc":
        out = "\n".join(sorted([l for l in lines if l.strip()], reverse=True))
    elif kind == "sort_lines_length":
        out = "\n".join(sorted([l for l in lines if l.strip()], key=len))
    elif kind == "sort_lines_numeric":
        def numkey(l):
            m = re.search(r"-?\d+(?:\.\d+)?", l)
            return float(m.group()) if m else float("inf")
        out = "\n".join(sorted([l for l in lines if l.strip()], key=numkey))
    elif kind == "dedupe_lines":
        seen, rows = set(), []
        for l in lines:
            if l not in seen:
                seen.add(l); rows.append(l)
        out = "\n".join(rows)
    elif kind == "dedupe_lines_last":
        seen, rows = set(), []
        for l in reversed(lines):
            if l not in seen:
                seen.add(l); rows.append(l)
        out = "\n".join(reversed(rows))
    elif kind == "reverse_lines":
        out = "\n".join(reversed(lines))
    elif kind == "reverse_words":
        out = " ".join(reversed(words))
    elif kind == "reverse_chars":
        out = t[::-1]
    elif kind == "shuffle_lines_seed":
        import random
        rows = [l for l in lines if l.strip()]
        random.Random(42).shuffle(rows)
        out = "\n".join(rows)
    elif kind == "number_lines":
        out = "\n".join(f"{i}. {l}" for i, l in enumerate(lines, 1))
    elif kind == "bullet_lines":
        out = "\n".join("- " + l for l in lines if l.strip())
    elif kind == "quote_lines":
        out = "\n".join("> " + l for l in lines)
    elif kind == "indent_lines":
        out = "\n".join("    " + l for l in lines)
    elif kind == "prefix_lines":
        out = "\n".join(arg + l for l in lines)
    elif kind == "suffix_lines":
        out = "\n".join(l + arg for l in lines)
    elif kind == "join_lines_space":
        out = " ".join(l.strip() for l in lines if l.strip())
    elif kind == "join_lines_comma":
        out = "، ".join(l.strip() for l in lines if l.strip())
    elif kind == "split_sentences":
        out = "\n".join(s.strip() for s in re.split(r"(?<=[.!؟?])\s+", t) if s.strip())
    elif kind == "split_words_lines":
        out = "\n".join(words)
    elif kind == "wrap_width":
        import textwrap
        width = max(10, int(float(arg or 60)))
        out = "\n".join(textwrap.fill(p, width=width) for p in t.split("\n"))
    elif kind == "truncate_chars":
        n = int(float(arg or 100)); out = t[:n]
    elif kind == "truncate_words":
        n = int(float(arg or 20)); out = " ".join(words[:n])
    elif kind == "truncate_lines":
        n = int(float(arg or 10)); out = "\n".join(lines[:n])
    elif kind == "repeat_text":
        n = max(1, min(100, int(float(arg or 3)))); out = "\n".join([t] * n)
    elif kind == "extract_emails":
        out = "\n".join(sorted(set(re.findall(r"[\w.+-]+@[\w-]+\.[\w.]+", t))))
    elif kind == "extract_urls":
        out = "\n".join(sorted(set(re.findall(r"https?://[^\s\"'<>]+", t))))
    elif kind == "extract_phones_sa":
        out = "\n".join(sorted(set(re.findall(r"(?:\+?966|0)?5\d{8}", t))))
    elif kind == "extract_numbers":
        out = "\n".join(re.findall(r"-?\d+(?:\.\d+)?", t))
    elif kind == "extract_hashtags":
        out = "\n".join(sorted(set(re.findall(r"#[\w\u0600-\u06FF]+", t))))
    elif kind == "extract_mentions":
        out = "\n".join(sorted(set(re.findall(r"@[\w.]+", t))))
    elif kind == "extract_dates":
        out = "\n".join(re.findall(r"\d{4}[-/]\d{1,2}[-/]\d{1,2}|\d{1,2}[-/]\d{1,2}[-/]\d{4}", t))
    elif kind == "extract_ips":
        out = "\n".join(sorted(set(re.findall(r"\b(?:\d{1,3}\.){3}\d{1,3}\b", t))))
    elif kind == "extract_hex_colors":
        out = "\n".join(sorted(set(re.findall(r"#[0-9a-fA-F]{6}\b", t))))
    elif kind == "extract_arabic_words":
        out = "\n".join(re.findall(r"[\u0621-\u064A]+", t))
    elif kind == "extract_english_words":
        out = "\n".join(re.findall(r"[A-Za-z]+", t))
    elif kind == "extract_quoted":
        out = "\n".join(re.findall(r'"([^"]+)"|«([^»]+)»', t) and
                        [a or b for a, b in re.findall(r'"([^"]+)"|«([^»]+)»', t)])
    elif kind == "word_frequency":
        top = int(float(arg or 30))
        found = re.findall(r"[\w\u0600-\u06FF]+", t.lower())
        out = "\n".join(f"{w}: {c}" for w, c in Counter(found).most_common(top))
    elif kind == "char_frequency":
        out = "\n".join(f"{c}: {n}" for c, n in Counter(t).most_common(40) if not c.isspace())
    elif kind == "count_words":
        out = f"الكلمات: {len(words)}"
    elif kind == "count_chars":
        out = f"الأحرف: {len(t)}\nدون مسافات: {len(re.sub(chr(92)+'s', '', t))}"
    elif kind == "count_lines":
        out = f"الأسطر: {len(lines)}"
    elif kind == "count_sentences":
        out = f"الجمل التقريبية: {len(re.findall(r'[.!؟?]+', t))}"
    elif kind == "reading_time":
        out = f"وقت القراءة التقريبي: {len(words) / 180:.1f} دقيقة"
    elif kind == "speaking_time":
        out = f"وقت الإلقاء التقريبي: {len(words) / 130:.1f} دقيقة"
    elif kind == "longest_word":
        out = max(words, key=len) if words else ""
    elif kind == "shortest_word":
        out = min(words, key=len) if words else ""
    elif kind == "unique_words":
        out = "\n".join(sorted(set(w.lower() for w in words)))
    elif kind == "json_pretty":
        out = json.dumps(json.loads(t), ensure_ascii=False, indent=2)
    elif kind == "json_minify":
        out = json.dumps(json.loads(t), ensure_ascii=False, separators=(",", ":"))
    elif kind == "json_validate":
        json.loads(t); out = "النص صالح كبنية بيانات منظمة"
    elif kind == "csv_to_tsv":
        out = t.replace(",", "\t")
    elif kind == "tsv_to_csv":
        out = t.replace("\t", ",")
    elif kind == "semicolon_to_comma":
        out = t.replace(";", ",")
    elif kind == "comma_to_semicolon":
        out = t.replace(",", ";")
    elif kind == "pipe_to_comma":
        out = t.replace("|", ",")
    elif kind == "lines_to_csv_column":
        out = "\n".join('"' + l.replace('"', '""') + '"' for l in lines if l.strip())
    elif kind == "strip_html":
        out = re.sub(r"<[^>]+>", "", t)
        out = html.unescape(out)
    elif kind == "escape_html":
        out = html.escape(t)
    elif kind == "unescape_html":
        out = html.unescape(t)
    elif kind == "add_periods":
        out = "\n".join(l if l.rstrip().endswith((".", "!", "؟", "?")) else l.rstrip() + "."
                        for l in lines if l.strip())
    elif kind == "capitalize_sentences":
        out = re.sub(r"(^|[.!؟?]\s+)([a-z])", lambda m: m.group(1) + m.group(2).upper(), t)
    elif kind == "fix_double_spaces":
        out = re.sub(r" {2,}", " ", t)
    elif kind == "fix_arabic_punctuation":
        out = t.replace("?", "؟").replace(",", "،").replace(";", "؛")
    elif kind == "western_punctuation":
        out = t.replace("؟", "?").replace("،", ",").replace("؛", ";")
    else:
        raise ValueError("تحويل نص غير معروف")
    if out == "":
        out = "لا توجد نتائج مطابقة في النص"
    return _write(out_dir, slug, out, out[:400], {"value": out})

TEXT_TRANSFORMS = [
    ("upper", "أحرف كبيرة", "Uppercase"), ("lower", "أحرف صغيرة", "Lowercase"),
    ("title", "حالة عنوان", "Title case"), ("capitalize", "حرف أول كبير", "Capitalize"),
    ("swapcase", "عكس حالة الأحرف", "Swap case"), ("sentence_case", "حالة جمل", "Sentence case"),
    ("camel", "أسلوب جمل برمجي", "camelCase"), ("pascal", "أسلوب باسكال", "PascalCase"),
    ("snake", "أسلوب ثعبان", "snake_case"), ("kebab", "أسلوب شرطة", "kebab-case"),
    ("constant", "أسلوب ثابت", "CONSTANT_CASE"), ("slug", "رابط مختصر من عنوان", "URL slug"),
    ("strip_diacritics", "إزالة التشكيل", "Strip diacritics"),
    ("strip_tatweel", "إزالة التطويل", "Strip tatweel"),
    ("normalize_arabic", "توحيد حروف عربية", "Normalize Arabic letters"),
    ("arabic_digits_to_western", "أرقام عربية إلى غربية", "Arabic digits to western"),
    ("western_digits_to_arabic", "أرقام غربية إلى عربية", "Western digits to Arabic"),
    ("remove_digits", "حذف الأرقام من نص", "Remove digits"),
    ("remove_punctuation", "حذف علامات الترقيم", "Remove punctuation"),
    ("remove_spaces", "حذف كل المسافات", "Remove all spaces"),
    ("collapse_spaces", "ضغط المسافات الزائدة", "Collapse spaces"),
    ("trim_lines", "قص أطراف الأسطر", "Trim lines"),
    ("remove_empty_lines", "حذف الأسطر الفارغة", "Remove empty lines"),
    ("sort_lines_asc", "فرز أسطر تصاعديًا", "Sort lines ascending"),
    ("sort_lines_desc", "فرز أسطر تنازليًا", "Sort lines descending"),
    ("sort_lines_length", "فرز أسطر بالطول", "Sort lines by length"),
    ("sort_lines_numeric", "فرز أسطر بالأرقام", "Sort lines numerically"),
    ("dedupe_lines", "حذف أسطر مكررة", "Dedupe lines"),
    ("dedupe_lines_last", "حذف مكرر بإبقاء الأخير", "Dedupe keep last"),
    ("reverse_lines", "عكس ترتيب الأسطر", "Reverse lines"),
    ("reverse_words", "عكس ترتيب الكلمات", "Reverse words"),
    ("reverse_chars", "عكس الأحرف", "Reverse characters"),
    ("shuffle_lines_seed", "خلط أسطر ثابت البذرة", "Shuffle lines fixed seed"),
    ("number_lines", "ترقيم الأسطر", "Number lines"),
    ("bullet_lines", "أسطر نقطية", "Bullet lines"),
    ("quote_lines", "أسطر اقتباس", "Quote lines"),
    ("indent_lines", "إزاحة الأسطر", "Indent lines"),
    ("join_lines_space", "دمج أسطر بمسافة", "Join lines with space"),
    ("join_lines_comma", "دمج أسطر بفاصلة", "Join lines with comma"),
    ("split_sentences", "تقسيم إلى جمل", "Split sentences"),
    ("split_words_lines", "كل كلمة في سطر", "Words to lines"),
    ("extract_emails", "استخراج إيميلات", "Extract emails"),
    ("extract_urls", "استخراج روابط", "Extract URLs"),
    ("extract_phones_sa", "استخراج أرقام جوال سعودية", "Extract Saudi mobiles"),
    ("extract_numbers", "استخراج كل الأرقام", "Extract numbers"),
    ("extract_hashtags", "استخراج وسوم", "Extract hashtags"),
    ("extract_mentions", "استخراج إشارات حسابات", "Extract mentions"),
    ("extract_dates", "استخراج تواريخ", "Extract dates"),
    ("extract_ips", "استخراج عناوين شبكة", "Extract IP addresses"),
    ("extract_hex_colors", "استخراج ألوان سداسية", "Extract hex colors"),
    ("extract_arabic_words", "استخراج كلمات عربية", "Extract Arabic words"),
    ("extract_english_words", "استخراج كلمات إنجليزية", "Extract English words"),
    ("extract_quoted", "استخراج نصوص مقتبسة", "Extract quoted text"),
    ("char_frequency", "تكرار الأحرف", "Character frequency"),
    ("count_words", "عد الكلمات", "Count words"),
    ("count_chars", "عد الأحرف", "Count characters"),
    ("count_lines", "عد الأسطر", "Count lines"),
    ("count_sentences", "عد الجمل", "Count sentences"),
    ("reading_time", "وقت قراءة تقديري", "Reading time"),
    ("speaking_time", "وقت إلقاء تقديري", "Speaking time"),
    ("longest_word", "أطول كلمة", "Longest word"),
    ("shortest_word", "أقصر كلمة", "Shortest word"),
    ("unique_words", "كلمات فريدة مرتبة", "Unique words"),
    ("json_pretty", "تنسيق بيانات منظمة", "Pretty JSON"),
    ("json_minify", "ضغط بيانات منظمة", "Minify JSON"),
    ("json_validate", "فحص بيانات منظمة", "Validate JSON"),
    ("csv_to_tsv", "فواصل إلى جدولة", "CSV to TSV"),
    ("tsv_to_csv", "جدولة إلى فواصل", "TSV to CSV"),
    ("semicolon_to_comma", "فاصلة منقوطة إلى فاصلة", "Semicolon to comma"),
    ("comma_to_semicolon", "فاصلة إلى منقوطة", "Comma to semicolon"),
    ("pipe_to_comma", "خط عمودي إلى فاصلة", "Pipe to comma"),
    ("lines_to_csv_column", "أسطر إلى عمود جدول", "Lines to CSV column"),
    ("strip_html", "إزالة وسوم صفحة ويب", "Strip HTML tags"),
    ("escape_html", "تهريب وسوم ويب", "Escape HTML"),
    ("unescape_html", "فك تهريب ويب", "Unescape HTML"),
    ("add_periods", "نقطة نهاية كل سطر", "Add periods"),
    ("capitalize_sentences", "تكبير أول الجمل", "Capitalize sentences"),
    ("fix_double_spaces", "إصلاح مسافات مزدوجة", "Fix double spaces"),
    ("fix_arabic_punctuation", "ترقيم عربي", "Arabic punctuation"),
    ("western_punctuation", "ترقيم غربي", "Western punctuation"),
]
