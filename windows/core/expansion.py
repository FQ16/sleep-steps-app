# -*- coding: utf-8 -*-
"""بناء آلاف الأدوات الحقيقية من مصفوفات وإعدادات جاهزة.

كل مدخل هنا أداة مستقلة بضغطة واحدة: زوج تحويل محدد، أو إعداد
جاهز محدد، أو قالب محدد، وينفذ عملية حقيقية مختلفة أو مهيأة
لاستخدام مختلف. لا مدخل بلا دالة، ولا دالة بلا اختبار.
"""
import os

from .tooldef import (Tool, F, FS, DIR, T, ML, I, FL, B, PW,
                      CAT_ARCHIVE, CAT_PDF, CAT_DL, CAT_IMG, CAT_MEDIA,
                      CAT_TEXT, CAT_FILES, CAT_QUICK, CAT_TPL, CAT_CALC, CAT_AI)
from . import cheap_tools as cheap
from . import preset_tools as preset
from . import ai_tools as ai
from .common import ffmpeg_available, tesseract_available

PDF_FILT = "مستندات (*.pdf)"
IMG_FILT = "صور (*.jpg *.jpeg *.png *.webp *.bmp *.tiff *.gif)"
VID_FILT = "مقاطع (*.mp4 *.mkv *.mov *.avi *.webm)"
AUD_FILT = "صوت (*.mp3 *.wav *.m4a *.ogg *.flac *.aac *.opus)"
ARC_FILT = "أرشيف (*.zip *.tar *.gz *.bz2 *.xz *.tgz)"
DOC_FILT = "مستندات (*.pdf *.docx *.xlsx *.pptx *.txt *.md *.html *.csv *.json)"

def _add(tools, tool_id, title, title_en, category, desc, desc_en, func,
         params, family, tags, **kw):
    func.spec = {"family": family, "id": tool_id}
    tools.append(Tool(tool_id, title, category, desc, func, params,
                      tags=tags, family=family, title_en=title_en,
                      desc_en=desc_en, **kw))

def _value_fn(fn, slug, **bound):
    def run(value, out_dir):
        return fn(value=value, out_dir=out_dir, slug=slug, **bound)
    return run

def _text_fn(fn, slug, **bound):
    def run(text, out_dir):
        return fn(text=text, out_dir=out_dir, slug=slug, **bound)
    return run

def _file_fn(fn, slug, **bound):
    def run(file, out_dir):
        return fn(file=file, out_dir=out_dir, slug=slug, **bound)
    return run

def _files_fn(fn, slug, **bound):
    def run(files, out_dir):
        return fn(files=files, out_dir=out_dir, slug=slug, **bound)
    return run

def _folder_fn(fn, slug, **bound):
    def run(folder, out_dir):
        return fn(folder=folder, out_dir=out_dir, slug=slug, **bound)
    return run

VALUE_PARAM = [FL("value", "القيمة", 1.0, label_en="Value")]
TEXT_PARAM = [ML("text", "النص", "", label_en="Text")]

def build_expansion():
    tools = []
    _build_units(tools)
    _build_bases_colors_codecs(tools)
    _build_currency_timezone(tools)
    _build_calculators(tools)
    _build_generators(tools)
    _build_text(tools)
    _build_images(tools)
    _build_pdf(tools)
    _build_documents(tools)
    _build_archive_files(tools)
    if ffmpeg_available():
        _build_media(tools)
    _build_downloads(tools)
    _build_templates_recipes(tools)
    _build_ai(tools)
    return tools

# --------------------------------------------------------------- الوحدات
def _build_units(tools):
    for cat_key, (cat_ar, cat_en, units) in cheap.UNIT_CATEGORIES.items():
        for from_key, from_ar, from_en, _ in units:
            for to_key, to_ar, to_en, _ in units:
                if from_key == to_key:
                    continue
                slug = f"unit-{cat_key}-{from_key}-{to_key}"
                def run(value, out_dir, c=cat_key, a=from_key, b=to_key, s=slug):
                    return cheap.convert_units(c, a, b, value, out_dir, slug=s)
                _add(tools, slug,
                     f"تحويل {from_ar} إلى {to_ar}",
                     f"Convert {from_en} to {to_en}",
                     CAT_CALC,
                     f"محول {cat_ar} جاهز من {from_ar} إلى {to_ar} بضغطة واحدة",
                     f"Ready {cat_en} converter from {from_en} to {to_en}",
                     run, list(VALUE_PARAM), f"وحدات {cat_ar}",
                     f"unit convert {cat_key} {from_key} {to_key} {from_en} {to_en} تحويل وحدات {cat_ar}")
    for group, units, cat_ar, cat_en in [
            ("temperature", cheap.TEMPERATURE_UNITS, "حرارة", "Temperature"),
            ("fuel", cheap.FUEL_UNITS, "استهلاك وقود", "Fuel economy")]:
        for from_key, from_ar, from_en in units:
            for to_key, to_ar, to_en in units:
                if from_key == to_key:
                    continue
                slug = f"unit-{group}-{from_key}-{to_key}"
                def run(value, out_dir, c=group, a=from_key, b=to_key, s=slug):
                    return cheap.convert_units(c, a, b, value, out_dir, slug=s)
                _add(tools, slug,
                     f"تحويل {from_ar} إلى {to_ar}",
                     f"Convert {from_en} to {to_en}",
                     CAT_CALC,
                     f"محول {cat_ar} جاهز بضغطة واحدة",
                     f"Ready {cat_en} converter",
                     run, list(VALUE_PARAM), f"وحدات {cat_ar}",
                     f"unit convert {group} {from_key} {to_key} تحويل {cat_ar}")

BASE_NAMES_AR = {2: "الثنائي", 3: "الثلاثي", 4: "الرباعي", 5: "الخماسي", 6: "السداسي",
                 7: "السباعي", 8: "الثماني", 9: "التساعي", 10: "العشري",
                 11: "الأحد عشري", 12: "الاثنا عشري", 16: "الست عشري",
                 20: "العشريني", 32: "الاثنان والثلاثيني", 36: "الستة والثلاثيني"}

def _base_name_ar(b):
    return BASE_NAMES_AR.get(b, f"أساس {b}")

def _build_bases_colors_codecs(tools):
    for from_base in range(2, 37):
        for to_base in range(2, 37):
            if from_base == to_base:
                continue
            slug = f"base-{from_base}-{to_base}"
            def run(text, out_dir, a=from_base, b=to_base, s=slug):
                return cheap.convert_base(a, b, text, out_dir, slug=s)
            _add(tools, slug,
                 f"تحويل من النظام {_base_name_ar(from_base)} إلى {_base_name_ar(to_base)}",
                 f"Convert base {from_base} to base {to_base}",
                 CAT_CALC,
                 "محول أنظمة عد جاهز لهذا الزوج تحديدًا",
                 "Ready number base converter for this exact pair",
                 run, [T("text", "الرقم", "1010", label_en="Number")],
                 "أنظمة العد",
                 f"number base convert {from_base} {to_base} binary hex octal أنظمة عد")
    for from_fmt, from_ar, from_en in cheap.COLOR_FORMATS:
        for to_fmt, to_ar, to_en in cheap.COLOR_FORMATS:
            if from_fmt == to_fmt:
                continue
            slug = f"color-{from_fmt}-{to_fmt}"
            def run(text, out_dir, a=from_fmt, b=to_fmt, s=slug):
                return cheap.convert_color(a, b, text, out_dir, slug=s)
            sample = {"hex": "#2e7d6b", "rgb": "46, 125, 107", "rgba": "46, 125, 107, 1",
                      "hsl": "168, 46%, 34%", "hsv": "168, 63%, 49%", "hwb": "168, 18%, 51%",
                      "cmyk": "63%, 0%, 14%, 51%", "lab": "47, -32, 4",
                      "xyz": "13, 17, 15", "yiq": "0.42, -0.08, -0.02",
                      "gray": "107", "int": "3045483"}[from_fmt]
            _add(tools, slug,
                 f"لون من {from_ar} إلى {to_ar}",
                 f"Color {from_en} to {to_en}",
                 CAT_CALC,
                 "محول ألوان جاهز لهذا الزوج مع معاينة",
                 "Ready color converter for this pair with preview",
                 run, [T("text", "قيمة اللون", sample, label_en="Color value")],
                 "ألوان", f"color convert {from_fmt} {to_fmt} لون ألوان")
    shade_kinds = [("shade", "تدرج نحو الأسود", "Shades"), ("tint", "تدرج نحو الأبيض", "Tints"),
                   ("tone", "تدرج نحو الرمادي", "Tones"), ("hue", "دوران درجات اللون", "Hue rotation"),
                   ("complement_mix", "مزج مع اللون المكمل", "Complement mix")]
    for kind, kind_ar, kind_en in shade_kinds:
        for steps in (3, 5, 7, 9, 11, 15):
            slug = f"palette-{kind}-{steps}"
            def run(text, out_dir, k=kind, n=steps, s=slug):
                return cheap.color_shades(k, n, text, out_dir, slug=s)
            _add(tools, slug, f"لوحة {kind_ar} بعدد {steps}",
                 f"{kind_en} palette of {steps}", CAT_CALC,
                 "توليد لوحة ألوان جاهزة بعدد محدد مع صورة معاينة",
                 "Generate a ready color palette with preview",
                 run, [T("text", "اللون الأساسي", "#2e7d6b", label_en="Base color")],
                 "ألوان", f"palette {kind} لوحة ألوان تدرج")
    for kind, kind_ar, kind_en in [("complement", "لون مكمل", "Complementary"),
                                   ("triad", "ثلاثي متناسق", "Triadic"),
                                   ("analogous", "متجاورة متناسقة", "Analogous"),
                                   ("split", "مكمل منقسم", "Split complementary"),
                                   ("tetrad", "رباعي متناسق", "Tetradic")]:
        slug = f"harmony-{kind}"
        def run(text, out_dir, k=kind, s=slug):
            return cheap.color_harmony(k, text, out_dir, slug=s)
        _add(tools, slug, f"تناسق ألوان {kind_ar}", f"{kind_en} harmony", CAT_CALC,
             "توليد ألوان متناسقة من لونك مع معاينة",
             "Generate harmonious colors with preview",
             run, [T("text", "اللون الأساسي", "#2e7d6b", label_en="Base color")],
             "ألوان", f"harmony {kind} تناسق ألوان")
    def contrast_run(text_a, text_b, out_dir):
        return cheap.color_contrast(text_a, text_b, out_dir, slug="contrast")
    _add(tools, "color_contrast_pair", "فحص تباين لونين", "Color contrast check",
         CAT_CALC, "نسبة التباين وصلاحيتها للنصوص", "Contrast ratio and text suitability",
         contrast_run,
         [T("text_a", "اللون الأول", "#1c242c", label_en="First color"),
          T("text_b", "اللون الثاني", "#ffffff", label_en="Second color")],
         "ألوان", "contrast accessibility تباين وصول")
    # الترميز
    for kind, kind_ar, kind_en in cheap.ENCODINGS:
        for mode, mode_ar, mode_en in [("encode", "ترميز إلى", "Encode to"),
                                       ("decode", "فك ترميز", "Decode")]:
            slug = f"codec-{mode}-{kind}"
            def run(text, out_dir, m=mode, k=kind, s=slug):
                return cheap.codec_tool(m, k, text, out_dir, slug=s)
            sample = "مرحبا بالعالم" if mode == "encode" else cheap.encode_text(kind, "hello")
            _add(tools, slug, f"{mode_ar} {kind_ar}", f"{mode_en} {kind_en}",
                 CAT_TEXT, "أداة ترميز جاهزة لهذا النوع تحديدًا",
                 "Ready codec tool for this exact type",
                 run, [ML("text", "النص", sample, label_en="Text")],
                 "ترميز", f"codec {kind} {mode} ترميز فك")
    for from_kind, from_ar, from_en in cheap.ENCODINGS:
        for to_kind, to_ar, to_en in cheap.ENCODINGS:
            if from_kind == to_kind:
                continue
            slug = f"codec-convert-{from_kind}-{to_kind}"
            def run(text, out_dir, a=from_kind, b=to_kind, s=slug):
                return cheap.codec_convert(a, b, text, out_dir, slug=s)
            _add(tools, slug,
                 f"تحويل ترميز من {from_ar} إلى {to_ar}",
                 f"Convert encoding {from_en} to {to_en}",
                 CAT_TEXT, "فك الترميز الأول ثم إعادة الترميز بالثاني بضغطة",
                 "Decode then re-encode in one click",
                 run, [ML("text", "النص المرمز", cheap.encode_text(from_kind, "hello"),
                          label_en="Encoded text")],
                 "ترميز", f"codec convert {from_kind} {to_kind} تحويل ترميز")
    for shift in range(1, 26):
        for mode, mode_ar, mode_en in [("encode", "تشفير قيصر بإزاحة", "Caesar encode shift"),
                                       ("decode", "فك قيصر بإزاحة", "Caesar decode shift")]:
            slug = f"caesar-{mode}-{shift}"
            def run(text, out_dir, sh=shift, m=mode, s=slug):
                return cheap.caesar_tool(sh, m, text, out_dir, slug=s)
            _add(tools, slug, f"{mode_ar} {shift}", f"{mode_en} {shift}",
                 CAT_TEXT, "تشفير إزاحة جاهز بهذا المقدار",
                 "Ready shift cipher with this amount",
                 run, [ML("text", "النص", "hello world", label_en="Text")],
                 "ترميز", f"caesar cipher {shift} قيصر تشفير")
    # البصمات
    for algo in cheap.HASH_ALGOS:
        slug = f"hash-text-{algo}"
        def run(text, out_dir, a=algo, s=slug):
            return cheap.hash_text_algo(a, text, out_dir, slug=s)
        _add(tools, slug, f"بصمة نص بخوارزمية {algo.upper()}",
             f"Text hash {algo.upper()}", CAT_QUICK,
             "بصمة رقمية للنص بهذه الخوارزمية تحديدًا",
             "Text fingerprint with this exact algorithm",
             run, list(TEXT_PARAM), "بصمات", f"hash {algo} بصمة نص")
        slug = f"hash-file-{algo}"
        def run_file(file, out_dir, a=algo, s=slug):
            return cheap.hash_file_algo(a, file, out_dir, slug=s)
        _add(tools, slug, f"بصمة ملف بخوارزمية {algo.upper()}",
             f"File hash {algo.upper()}", CAT_FILES,
             "بصمة رقمية للملف للتحقق من سلامته",
             "File fingerprint to verify integrity",
             run_file, [F()], "بصمات", f"hash file {algo} بصمة ملف")
    for algo in ("md5", "sha1", "sha256", "sha384", "sha512", "sha3_256", "blake2b"):
        slug = f"hmac-{algo}"
        def run(text, key, out_dir, a=algo, s=slug):
            return cheap.hmac_tool(a, text, key, out_dir, slug=s)
        _add(tools, slug, f"توقيع نص بمفتاح {algo.upper()}", f"HMAC {algo.upper()}",
             CAT_QUICK, "توقيع بمفتاح سري للتحقق من الأصالة",
             "Keyed signature to verify authenticity",
             run, [ML("text", "النص", "", label_en="Text"),
                   T("key", "مفتاح التوقيع", "", label_en="Signing key")],
             "بصمات", f"hmac {algo} توقيع مفتاح")
        slug = f"verify-hash-{algo}"
        def run_verify(text, expected, out_dir, a=algo, s=slug):
            return cheap.verify_hash(a, text, expected, out_dir, slug=s)
        _add(tools, slug, f"التحقق من بصمة {algo.upper()}", f"Verify {algo.upper()} hash",
             CAT_QUICK, "مقارنة بصمة متوقعة بنصك", "Compare an expected hash with your text",
             run_verify, [ML("text", "النص", "", label_en="Text"),
                          T("expected", "البصمة المتوقعة", "", label_en="Expected hash")],
             "بصمات", f"verify hash {algo} تحقق بصمة")
    for kind, kind_ar, kind_en in [("crc32", "مجموع تدقيق دوري", "CRC32"),
                                   ("adler32", "مجموع أدلر", "Adler32"),
                                   ("sum8", "مجموع بسيط", "Simple sum"),
                                   ("xor8", "مجموع حصري", "XOR checksum")]:
        slug = f"checksum-{kind}"
        def run(text, out_dir, k=kind, s=slug):
            return cheap.checksum_text(k, text, out_dir, slug=s)
        _add(tools, slug, f"حساب {kind_ar} لنص", f"{kind_en} checksum",
             CAT_QUICK, "قيمة تدقيق سريعة للنص", "Quick checksum value for text",
             run, list(TEXT_PARAM), "بصمات", f"checksum {kind} مجموع تدقيق")

def _build_currency_timezone(tools):
    for from_code, from_ar, from_en in cheap.CURRENCIES:
        for to_code, to_ar, to_en in cheap.CURRENCIES:
            if from_code == to_code:
                continue
            slug = f"currency-{from_code.lower()}-{to_code.lower()}"
            def run(amount, rate, out_dir, a=from_code, b=to_code, s=slug):
                return cheap.currency_convert(a, b, amount, rate, out_dir, slug=s)
            _add(tools, slug,
                 f"تحويل {from_ar} إلى {to_ar}",
                 f"Convert {from_en} to {to_en}",
                 CAT_CALC,
                 "محول عملة جاهز بسعر صرف تدخله أنت من مصدرك، دون أي سعر مخترع",
                 "Ready currency converter using a rate you enter, never invented",
                 run, [FL("amount", "المبلغ", 100.0, label_en="Amount"),
                       FL("rate", "سعر الصرف الذي تعرفه", 1.0, label_en="Exchange rate you know")],
                 "عملات", f"currency {from_code} {to_code} عملة صرف تحويل")
    for from_key, from_ar, from_en, _ in cheap.TIMEZONES:
        for to_key, to_ar, to_en, _ in cheap.TIMEZONES:
            if from_key == to_key:
                continue
            slug = f"timezone-{from_key}-{to_key}"
            def run(text, out_dir, a=from_key, b=to_key, s=slug):
                return cheap.timezone_convert(a, b, text, out_dir, slug=s)
            _add(tools, slug,
                 f"وقت {from_ar} إلى وقت {to_ar}",
                 f"Time {from_en} to {to_en}",
                 CAT_CALC,
                 "تحويل وقت بين مدينتين بفروق قياسية ثابتة دون توقيت صيفي",
                 "Convert time between cities using standard offsets, no daylight saving",
                 run, [T("text", "الوقت", "14:30", label_en="Time")],
                 "مناطق زمنية", f"timezone {from_key} {to_key} وقت مدينة تحويل")

def _build_calculators(tools):
    for kind, title_ar, title_en, fields in cheap.CALC_DEFS:
        slug = f"calc-{kind}"
        params = [FL(name, label, float(default), label_en=label)
                  for name, label, default in fields]
        names = [f[0] for f in fields]
        def make_run(k=kind, s=slug, ns=names):
            def run(out_dir, **kw):
                return cheap.calc_tool(k, kw.get("a", 0), kw.get("b", 0),
                                       kw.get("c", 0), out_dir, slug=s)
            # توقيع صريح بمعلمات الحاسبة حتى يطابق السجل
            import inspect
            sig_params = [inspect.Parameter(n, inspect.Parameter.POSITIONAL_OR_KEYWORD)
                          for n in ns]
            sig_params.append(inspect.Parameter("out_dir", inspect.Parameter.POSITIONAL_OR_KEYWORD))
            run.__signature__ = inspect.Signature(sig_params)
            return run
        _add(tools, slug, f"حاسبة {title_ar}", f"{title_en} calculator",
             CAT_CALC, "حاسبة متخصصة جاهزة بمعلماتها فقط",
             "Specialized calculator with only its own inputs",
             make_run(), params, "حاسبات", f"calculator {kind} حاسبة {title_ar}")
    # نسب جاهزة: خصم وضريبة وإكرامية بمعدلات شائعة
    for rate in (5, 10, 15, 20, 25, 30, 40, 50, 60, 70, 75, 90):
        slug = f"discount-{rate}"
        def run(value, out_dir, r=rate, s=slug):
            return cheap.calc_tool("discount", value, r, 0, out_dir, slug=s)
        _add(tools, slug, f"خصم {rate} بالمئة جاهز", f"{rate} percent discount",
             CAT_CALC, "حساب السعر بعد خصم بهذه النسبة بضغطة",
             "Price after this exact discount",
             run, [FL("value", "السعر قبل الخصم", 200.0, label_en="Price before discount")],
             "حاسبات", f"discount {rate} خصم سعر")
    for rate in (5, 10, 15, 20, 25):
        for kind, kind_ar, kind_en in [("vat_add", "إضافة ضريبة", "Add tax"),
                                       ("vat_remove", "استخراج سعر قبل ضريبة", "Remove tax")]:
            slug = f"{kind}-{rate}"
            def run(value, out_dir, r=rate, k=kind, s=slug):
                return cheap.calc_tool(k, value, r, 0, out_dir, slug=s)
            _add(tools, slug, f"{kind_ar} {rate} بالمئة جاهزة", f"{kind_en} {rate} percent",
                 CAT_CALC, "حساب ضريبة بهذه النسبة بضغطة",
                 "Tax calculation at this exact rate",
                 run, [FL("value", "السعر", 115.0, label_en="Price")],
                 "حاسبات", f"tax vat {rate} ضريبة")
    for kind, kind_ar, kind_en in [
            ("mean", "متوسط", "Mean"), ("median", "وسيط", "Median"), ("mode", "منوال", "Mode"),
            ("range", "مدى", "Range"), ("sum", "مجموع", "Sum"), ("product", "حاصل ضرب", "Product"),
            ("min", "أصغر قيمة", "Minimum"), ("max", "أكبر قيمة", "Maximum"),
            ("variance", "تباين", "Variance"), ("stdev", "انحراف معياري", "Standard deviation"),
            ("q1", "ربيع أول", "First quartile"), ("q3", "ربيع ثالث", "Third quartile"),
            ("geometric_mean", "متوسط هندسي", "Geometric mean"),
            ("harmonic_mean", "متوسط توافقي", "Harmonic mean"),
            ("rms", "جذر متوسط مربعات", "Root mean square"), ("count", "عدد القيم", "Count")]:
        slug = f"stats-{kind}"
        def run(text, out_dir, k=kind, s=slug):
            return cheap.stats_tool(k, text, out_dir, slug=s)
        _add(tools, slug, f"حساب {kind_ar} لقائمة أرقام", f"{kind_en} of numbers",
             CAT_CALC, "إحصائية جاهزة لقائمة أرقام تكتبها",
             "Ready statistic for a list of numbers",
             run, [ML("text", "الأرقام مفصولة بمسافات", "10 20 30 40", label_en="Numbers")],
             "حاسبات", f"statistics {kind} إحصاء أرقام")
    number_defs = [
        ("factorial", "مضروب عدد", "Factorial", [("a", "العدد", 10)]),
        ("fibonacci", "عدد فيبوناتشي", "Fibonacci number", [("a", "الترتيب", 20)]),
        ("gcd", "قاسم مشترك أكبر", "Greatest common divisor", [("a", "العدد الأول", 48), ("b", "العدد الثاني", 36)]),
        ("lcm", "مضاعف مشترك أصغر", "Least common multiple", [("a", "العدد الأول", 12), ("b", "العدد الثاني", 18)]),
        ("is_prime", "فحص عدد أولي", "Prime check", [("a", "العدد", 97)]),
        ("next_prime", "العدد الأولي التالي", "Next prime", [("a", "ابدأ بعد", 100)]),
        ("divisors", "قواسم عدد", "Divisors", [("a", "العدد", 60)]),
        ("prime_factors", "عوامل أولية", "Prime factors", [("a", "العدد", 360)]),
        ("power", "رفع لأس", "Power", [("a", "الأساس", 2), ("b", "الأس", 10)]),
        ("sqrt", "جذر تربيعي", "Square root", [("a", "العدد", 144)]),
        ("cbrt", "جذر تكعيبي", "Cube root", [("a", "العدد", 27)]),
        ("log10", "لوغاريتم عشري", "Log base 10", [("a", "العدد", 1000)]),
        ("ln", "لوغاريتم طبيعي", "Natural log", [("a", "العدد", 10)]),
        ("sin_deg", "جيب زاوية", "Sine", [("a", "الزاوية بالدرجات", 30)]),
        ("cos_deg", "جيب تمام زاوية", "Cosine", [("a", "الزاوية بالدرجات", 60)]),
        ("tan_deg", "ظل زاوية", "Tangent", [("a", "الزاوية بالدرجات", 45)]),
        ("fraction_simplify", "تبسيط كسر", "Simplify fraction", [("a", "البسط", 12), ("b", "المقام", 18)]),
        ("fraction_decimal", "كسر إلى عشري", "Fraction to decimal", [("a", "البسط", 3), ("b", "المقام", 4)]),
        ("roman", "عدد إلى روماني", "Number to Roman", [("a", "العدد", 2026)]),
        ("combination", "توافيق", "Combinations", [("a", "المجموع", 10), ("b", "الاختيار", 3)]),
        ("permutation", "تباديل", "Permutations", [("a", "المجموع", 10), ("b", "الاختيار", 3)]),
    ]
    for kind, title_ar, title_en, fields in number_defs:
        slug = f"number-{kind}"
        params = [FL(name, label, float(default), label_en=label)
                  for name, label, default in fields]
        names = [f[0] for f in fields]
        def make_run(k=kind, s=slug, ns=names):
            def run(out_dir, **kw):
                return cheap.number_tool(k, kw.get("a", 0), kw.get("b", 0), out_dir, slug=s)
            import inspect
            sig = [inspect.Parameter(n, inspect.Parameter.POSITIONAL_OR_KEYWORD) for n in ns]
            sig.append(inspect.Parameter("out_dir", inspect.Parameter.POSITIONAL_OR_KEYWORD))
            run.__signature__ = inspect.Signature(sig)
            return run
        _add(tools, slug, f"حاسبة {title_ar}", f"{title_en} calculator",
             CAT_CALC, "أداة أرقام متخصصة جاهزة", "Specialized number tool",
             make_run(), params, "حاسبات", f"number {kind} أرقام رياضيات")
    for lang, lang_ar, lang_en in [("ar", "بالعربية", "in Arabic"), ("en", "بالإنجليزية", "in English")]:
        slug = f"number-words-{lang}"
        def run(value, out_dir, lg=lang, s=slug):
            return cheap.number_words_tool(lg, value, out_dir, slug=s)
        _add(tools, slug, f"كتابة عدد بالحروف {lang_ar}", f"Number to words {lang_en}",
             CAT_CALC, "تحويل الرقم إلى كلمات مكتوبة",
             "Convert a number to written words",
             run, [I("value", "العدد", 1234, label_en="Number")],
             "حاسبات", f"number words {lang} عدد حروف تفقيط")
    date_presets = []
    for days in (1, 3, 7, 14, 30, 60, 90, 180, 365):
        date_presets.append(("add_days", days, f"تاريخ بعد {days} يوم", f"Date in {days} days"))
        date_presets.append(("sub_days", days, f"تاريخ قبل {days} يوم", f"Date {days} days ago"))
    for weeks in (1, 2, 4, 8, 12, 26, 52):
        date_presets.append(("add_weeks", weeks, f"تاريخ بعد {weeks} أسبوع", f"Date in {weeks} weeks"))
    for months in (1, 3, 6, 9, 12, 24):
        date_presets.append(("add_months", months, f"تاريخ بعد {months} شهر", f"Date in {months} months"))
    for years in (1, 2, 5, 10):
        date_presets.append(("add_years", years, f"تاريخ بعد {years} سنة", f"Date in {years} years"))
    for kind, days, title_ar, title_en in date_presets:
        slug = f"date-{kind}-{days}"
        def run(text, out_dir, k=kind, d=days, s=slug):
            return cheap.date_tool(k, text, d, out_dir, slug=s)
        _add(tools, slug, title_ar, title_en, CAT_CALC,
             "حساب تاريخ جاهز بهذه المدة وفارغ يعني اليوم",
             "Ready date calculation, empty means today",
             run, [T("text", "تاريخ البداية وفارغ يعني اليوم", "", label_en="Start date, empty is today")],
             "تواريخ", f"date {kind} {days} تاريخ أيام")
    for kind, title_ar, title_en, sample in [
            ("weekday", "يوم الأسبوع لتاريخ", "Weekday of a date", "2026-01-15"),
            ("day_of_year", "ترتيب اليوم في السنة", "Day of year", "2026-01-15"),
            ("week_number", "رقم أسبوع تاريخ", "Week number", "2026-01-15"),
            ("days_until", "أيام متبقية لتاريخ", "Days until a date", "2027-01-01"),
            ("age", "عمر من تاريخ ميلاد", "Age from birth date", "2000-01-01"),
            ("unix", "تاريخ إلى طابع زمني", "Date to timestamp", "2026-01-15"),
            ("hijri_approx", "ميلادي إلى هجري تقريبي", "Gregorian to Hijri approx", "2026-01-15")]:
        slug = f"date-{kind}"
        def run(text, out_dir, k=kind, s=slug):
            return cheap.date_tool(k, text, 0, out_dir, slug=s)
        _add(tools, slug, title_ar, title_en, CAT_CALC,
             "أداة تاريخ متخصصة جاهزة", "Specialized date tool",
             run, [T("text", "التاريخ", sample, label_en="Date")],
             "تواريخ", f"date {kind} تاريخ")
    def from_unix_run(value, out_dir):
        return cheap.date_tool("from_unix", "", int(value), out_dir, slug="date-from-unix")
    _add(tools, "date-from-unix", "طابع زمني إلى تاريخ", "Timestamp to date",
         CAT_CALC, "تحويل الطابع الزمني إلى تاريخ مقروء",
         "Convert a timestamp to a readable date",
         from_unix_run, [I("value", "الطابع الزمني", 1768435200, label_en="Timestamp")],
         "تواريخ", "date unix timestamp طابع زمني")

def _build_generators(tools):
    charsets = [("lower", "أحرف صغيرة", "lowercase"), ("letters", "أحرف", "letters"),
                ("alnum", "أحرف وأرقام", "letters and digits"),
                ("full", "أحرف وأرقام ورموز", "full symbols"),
                ("digits", "أرقام فقط", "digits only"), ("hex", "ست عشري", "hex"),
                ("base32", "أساسي اثنان وثلاثون", "base32"),
                ("no_ambiguous", "دون أحرف ملتبسة", "no ambiguous")]
    for length in (8, 10, 12, 14, 16, 20, 24, 32, 48, 64):
        for charset, charset_ar, charset_en in charsets:
            slug = f"password-{length}-{charset}"
            def run(out_dir, ln=length, cs=charset, s=slug):
                return cheap.password_preset(ln, cs, 5, out_dir, slug=s)
            _add(tools, slug,
                 f"كلمات مرور بطول {length} من {charset_ar}",
                 f"Passwords length {length} {charset_en}",
                 CAT_QUICK, "مولد كلمات مرور قوية بإعداد جاهز",
                 "Strong password generator with ready settings",
                 run, [], "مولدات", f"password generator {length} {charset} كلمة مرور")
    for length in (4, 5, 6, 7, 8, 10):
        slug = f"pin-{length}"
        def run(out_dir, ln=length, s=slug):
            return cheap.pin_preset(ln, 10, out_dir, slug=s)
        _add(tools, slug, f"أرقام سرية بطول {length}", f"PIN codes length {length}",
             CAT_QUICK, "مولد أرقام سرية عشوائية", "Random PIN generator",
             run, [], "مولدات", f"pin {length} رقم سري")
    for version in (1, 3, 4, 5):
        for count in (1, 5, 10, 25, 50):
            slug = f"uuid-v{version}-{count}"
            if version in (3, 5):
                def run(text, out_dir, v=version, n=count, s=slug):
                    return cheap.uuid_preset(v, n, text, out_dir, slug=s)
                params = [T("text", "الاسم الأساسي", "example.com", label_en="Namespace name")]
            else:
                def run(out_dir, v=version, n=count, s=slug):
                    return cheap.uuid_preset(v, n, "", out_dir, slug=s)
                params = []
            _add(tools, slug, f"معرفات فريدة إصدار {version} بعدد {count}",
                 f"UUID version {version} count {count}",
                 CAT_QUICK, "مولد معرفات فريدة للمشاريع",
                 "Unique identifier generator",
                 run, params, "مولدات", f"uuid {version} معرف فريد")
    for low, high in [(1, 6), (1, 10), (1, 49), (1, 100), (1, 1000), (0, 1),
                      (1, 20), (1, 52), (1, 90), (100, 999), (1000, 9999)]:
        for unique in (False, True):
            slug = f"random-{low}-{high}-{'unique' if unique else 'any'}"
            def run(out_dir, lo=low, hi=high, u=unique, s=slug):
                return cheap.random_preset(lo, hi, min(10, hi - lo + 1) if u else 10, u, out_dir, slug=s)
            _add(tools, slug,
                 f"أرقام عشوائية من {low} إلى {high}" + (" دون تكرار" if unique else ""),
                 f"Random numbers {low} to {high}" + (" unique" if unique else ""),
                 CAT_QUICK, "سحب أرقام عشوائية بنطاق جاهز",
                 "Random numbers in a ready range",
                 run, [], "مولدات", f"random numbers {low} {high} عشوائي سحب")
    for sides in (4, 6, 8, 10, 12, 20, 100):
        for count in (1, 2, 3, 5):
            slug = f"dice-{sides}-{count}"
            def run(out_dir, sd=sides, n=count, s=slug):
                return cheap.dice_preset(sd, n, out_dir, slug=s)
            _add(tools, slug, f"رمي {count} نرد بوجوه {sides}",
                 f"Roll {count} dice with {sides} sides",
                 CAT_QUICK, "محاكاة رمي نرد مع المجموع", "Dice roll simulation with total",
                 run, [], "مولدات", f"dice {sides} نرد")
    for count in (1, 3, 5, 10):
        slug = f"coin-{count}"
        def run(out_dir, n=count, s=slug):
            return cheap.coin_preset(n, out_dir, slug=s)
        _add(tools, slug, f"رمي عملة {count} مرة", f"Flip a coin {count} times",
             CAT_QUICK, "صورة أو كتابة عشوائيًا", "Heads or tails at random",
             run, [], "مولدات", "coin flip عملة صورة كتابة")
    for lang, lang_ar, lang_en in [("ar", "عربي", "Arabic"), ("en", "إنجليزي", "English")]:
        for paragraphs in (1, 2, 3, 5, 10):
            slug = f"lorem-{lang}-{paragraphs}"
            def run(out_dir, lg=lang, n=paragraphs, s=slug):
                return cheap.lorem_preset(lg, n, out_dir, slug=s)
            _add(tools, slug, f"نص تجريبي {lang_ar} بعدد {paragraphs} فقرة",
                 f"{lang_en} placeholder text {paragraphs} paragraphs",
                 CAT_TEXT, "نص حشو للتصميم والتجربة", "Placeholder text for design",
                 run, [], "مولدات", f"lorem placeholder {lang} نص تجريبي")
    qr_kinds = [("text", "نص أو رابط", "text or link", "https://example.com"),
                ("wifi", "شبكة لاسلكية", "Wi-Fi network", "اسم-الشبكة|كلمة-المرور"),
                ("email", "بريد إلكتروني", "email", "name@example.com"),
                ("sms", "رسالة نصية", "SMS", "+966500000000"),
                ("tel", "رقم هاتف", "phone number", "+966500000000"),
                ("geo", "موقع جغرافي", "geo location", "24.7136,46.6753"),
                ("whatsapp", "محادثة واتساب", "WhatsApp chat", "966500000000"),
                ("vcard", "بطاقة تعريف", "contact card", "الاسم|0500000000|name@example.com")]
    qr_colors = [("#000000", "#ffffff", "أسود على أبيض", "black on white"),
                 ("#ffffff", "#1c242c", "أبيض على داكن", "white on dark"),
                 ("#14532d", "#ffffff", "أخضر على أبيض", "green on white"),
                 ("#1e3a8a", "#ffffff", "أزرق على أبيض", "blue on white"),
                 ("#7c2d12", "#fff7ed", "بني على كريمي", "brown on cream"),
                 ("#581c87", "#ffffff", "بنفسجي على أبيض", "purple on white")]
    for kind, kind_ar, kind_en, sample in qr_kinds:
        for size in (8, 12, 16, 20):
            slug = f"qr-{kind}-{size}"
            def run(text, out_dir, k=kind, sz=size, s=slug):
                return cheap.qr_preset(k, text, sz, "#000000", "#ffffff", out_dir, slug=s)
            _add(tools, slug, f"رمز سريع ل{kind_ar} بحجم {size}",
                 f"QR code for {kind_en} size {size}",
                 CAT_QUICK, "إنشاء رمز سريع جاهز لهذا الاستخدام",
                 "Ready QR code for this use",
                 run, [ML("text", "المحتوى", sample, label_en="Content")],
                 "مولدات", f"qr code {kind} رمز سريع")
        for dark, light, color_ar, color_en in qr_colors[1:]:
            slug = f"qr-{kind}-{dark[1:]}"
            def run(text, out_dir, k=kind, d=dark, l=light, s=slug):
                return cheap.qr_preset(k, text, 12, d, l, out_dir, slug=s)
            _add(tools, slug, f"رمز سريع ل{kind_ar} بلون {color_ar}",
                 f"QR code for {kind_en} {color_en}",
                 CAT_QUICK, "إنشاء رمز سريع ملون جاهز",
                 "Ready colored QR code",
                 run, [ML("text", "المحتوى", sample, label_en="Content")],
                 "مولدات", f"qr code {kind} color رمز سريع ملون")
    barcode_samples = {"code128": "ABC-12345", "code39": "ABC123", "ean13": "590123412345",
                       "ean8": "9638507", "upca": "03600029145", "isbn13": "978316148410",
                       "isbn10": "316148410", "issn": "20493630", "itf": "12345670",
                       "codabar": "A12345B", "pzn": "123456", "jan": "490123456789"}
    for kind in cheap.BARCODE_TYPES:
        slug = f"barcode-{kind}"
        def run(text, out_dir, k=kind, s=slug):
            return cheap.barcode_preset(k, text, out_dir, slug=s)
        _add(tools, slug, f"باركود نوع {kind.upper()}", f"Barcode {kind.upper()}",
             CAT_QUICK, "إنشاء باركود قياسي بهذا النوع",
             "Create a standard barcode of this type",
             run, [T("text", "الرقم أو النص", barcode_samples.get(kind, "12345"),
                     label_en="Number or text")],
             "مولدات", f"barcode {kind} باركود")

def _build_text(tools):
    sample = ("مرحبا بالعالم. هذا نص تجريبي للتحويل والتنظيف والاستخراج.\n"
              "سطر ثان فيه رقم 123 ورابط https://example.com وبريد name@example.com\n"
              "Hello World from ENERGY tools")
    for kind, kind_ar, kind_en in cheap.TEXT_TRANSFORMS:
        slug = f"text-{kind}"
        def run(text, out_dir, k=kind, s=slug):
            return cheap.text_transform(k, text, "", out_dir, slug=s)
        _add(tools, slug, kind_ar, kind_en, CAT_TEXT,
             "تحويل نص جاهز بضغطة واحدة", "Ready one-click text transform",
             run, [ML("text", "النص",
                      '{"name": "Sara", "score": 95}' if kind.startswith("json") else sample,
                      label_en="Text")],
             "تحويل نصوص", f"text {kind} نص تحويل")
    for width in (30, 40, 50, 60, 72, 80, 100, 120):
        slug = f"text-wrap-{width}"
        def run(text, out_dir, w=width, s=slug):
            return cheap.text_transform("wrap_width", text, str(w), out_dir, slug=s)
        _add(tools, slug, f"لف نص بعرض {width} حرف", f"Wrap text at {width} chars",
             CAT_TEXT, "تقسيم الأسطر الطويلة بعرض جاهز", "Wrap long lines at a ready width",
             run, [ML("text", "النص", sample, label_en="Text")],
             "تحويل نصوص", f"text wrap {width} لف نص")
    for kind, kind_ar, kind_en, values in [
            ("truncate_chars", "قص نص إلى أحرف", "Truncate to chars", [50, 100, 160, 280, 500, 1000]),
            ("truncate_words", "قص نص إلى كلمات", "Truncate to words", [5, 10, 20, 50, 100]),
            ("truncate_lines", "قص نص إلى أسطر", "Truncate to lines", [3, 5, 10, 20, 50]),
            ("repeat_text", "تكرار نص مرات", "Repeat text times", [2, 3, 5, 10]),
            ("word_frequency", "أكثر كلمات تكرارًا بعدد", "Top words count", [10, 20, 30, 50, 100])]:
        for value in values:
            slug = f"text-{kind}-{value}"
            def run(text, out_dir, k=kind, v=value, s=slug):
                return cheap.text_transform(k, text, str(v), out_dir, slug=s)
            _add(tools, slug, f"{kind_ar} {value}", f"{kind_en} {value}",
                 CAT_TEXT, "أداة نص بإعداد جاهز", "Text tool with ready setting",
                 run, [ML("text", "النص", sample, label_en="Text")],
                 "تحويل نصوص", f"text {kind} {value} نص")
    for kind, kind_ar, kind_en, arg in [
            ("prefix_lines", "بادئة شرطة لكل سطر", "Dash prefix lines", "- "),
            ("prefix_lines", "بادئة نجمة لكل سطر", "Star prefix lines", "* "),
            ("suffix_lines", "نقطة نهاية كل سطر جاهزة", "Period suffix lines", "."),
            ("suffix_lines", "فاصلة نهاية كل سطر", "Comma suffix lines", "،")]:
        slug = f"text-{kind}-{sum(arg.encode())}"
        def run(text, out_dir, k=kind, a=arg, s=slug):
            return cheap.text_transform(k, text, a, out_dir, slug=s)
        _add(tools, slug, kind_ar, kind_en, CAT_TEXT,
             "تنسيق أسطر جاهز", "Ready line formatting",
             run, [ML("text", "النص", sample, label_en="Text")],
             "تحويل نصوص", f"text {kind} أسطر تنسيق")

IMAGE_FORMATS = [("jpg", "صورة مضغوطة", "JPEG"), ("png", "صورة شفافة", "PNG"),
                 ("webp", "صورة ويب حديثة", "WEBP"), ("bmp", "صورة نقطية", "BMP"),
                 ("tiff", "صورة طباعة", "TIFF"), ("gif", "صورة متحركة بسيطة", "GIF"),
                 ("ico", "أيقونة ويندوز", "ICO")]
IMAGE_SIZES = [
    ("instagram-square", "إنستغرام مربع", "Instagram square", 1080, 1080),
    ("instagram-portrait", "إنستغرام طولي", "Instagram portrait", 1080, 1350),
    ("instagram-landscape", "إنستغرام عرضي", "Instagram landscape", 1080, 566),
    ("instagram-story", "قصة إنستغرام", "Instagram story", 1080, 1920),
    ("facebook-post", "منشور فيسبوك", "Facebook post", 1200, 630),
    ("facebook-cover", "غلاف فيسبوك", "Facebook cover", 1640, 924),
    ("x-post", "منشور إكس", "X post", 1600, 900),
    ("x-header", "ترويسة إكس", "X header", 1500, 500),
    ("youtube-thumb", "مصغرة يوتيوب", "YouTube thumbnail", 1280, 720),
    ("youtube-banner", "بنر يوتيوب", "YouTube banner", 2560, 1440),
    ("tiktok", "تيك توك", "TikTok", 1080, 1920),
    ("snapchat", "سناب شات", "Snapchat", 1080, 1920),
    ("whatsapp", "واتساب", "WhatsApp", 1600, 1600),
    ("whatsapp-status", "حالة واتساب", "WhatsApp status", 1080, 1920),
    ("linkedin-post", "منشور لينكدإن", "LinkedIn post", 1200, 627),
    ("linkedin-banner", "بنر لينكدإن", "LinkedIn banner", 1584, 396),
    ("pinterest-pin", "دبوس بنترست", "Pinterest pin", 1000, 1500),
    ("telegram", "تيليجرام", "Telegram", 1280, 1280),
    ("profile-square", "صورة ملف مربعة", "Square profile", 800, 800),
    ("profile-small", "صورة ملف صغيرة", "Small profile", 400, 400),
    ("phone-wallpaper", "خلفية جوال", "Phone wallpaper", 1170, 2532),
    ("phone-wallpaper-android", "خلفية أندرويد", "Android wallpaper", 1080, 2400),
    ("desktop-hd", "خلفية شاشة عالية", "HD desktop", 1920, 1080),
    ("desktop-2k", "خلفية شاشة فائقة", "2K desktop", 2560, 1440),
    ("desktop-4k", "خلفية شاشة رباعية", "4K desktop", 3840, 2160),
    ("laptop", "شاشة لابتوب", "Laptop screen", 1366, 768),
    ("tablet", "شاشة لوحي", "Tablet screen", 2048, 1536),
    ("print-a4-300", "طباعة ورقة كبيرة", "A4 print 300dpi", 2480, 3508),
    ("print-a5-300", "طباعة ورقة صغيرة", "A5 print 300dpi", 1748, 2480),
    ("print-photo-4x6", "صورة مطبوعة صغيرة", "4x6 photo print", 1200, 1800),
    ("print-photo-5x7", "صورة مطبوعة متوسطة", "5x7 photo print", 1500, 2100),
    ("print-photo-8x10", "صورة مطبوعة كبيرة", "8x10 photo print", 2400, 3000),
    ("passport", "صورة جواز", "Passport photo", 600, 600),
    ("id-photo", "صورة هوية", "ID photo", 413, 531),
    ("favicon-16", "أيقونة موقع صغيرة", "Favicon 16", 16, 16),
    ("favicon-32", "أيقونة موقع", "Favicon 32", 32, 32),
    ("favicon-64", "أيقونة موقع كبيرة", "Favicon 64", 64, 64),
    ("app-icon-512", "أيقونة تطبيق متجر", "Store app icon", 512, 512),
    ("app-icon-1024", "أيقونة تطبيق كبيرة", "Large app icon", 1024, 1024),
    ("web-hero", "صورة رئيسية لموقع", "Website hero", 1920, 800),
    ("web-card", "بطاقة موقع", "Website card", 800, 600),
    ("blog-header", "ترويسة مدونة", "Blog header", 1200, 628),
    ("presentation-16x9", "شريحة عرض عريضة", "16:9 slide", 1920, 1080),
    ("presentation-4x3", "شريحة عرض تقليدية", "4:3 slide", 1600, 1200),
    ("square-500", "مربع خمسمئة", "Square 500", 500, 500),
    ("square-1000", "مربع ألف", "Square 1000", 1000, 1000),
    ("wide-banner", "بنر عريض", "Wide banner", 1920, 480),
    ("tall-banner", "بنر طولي", "Tall banner", 600, 1200),
    ("story-wide", "قصة عريضة", "Wide story", 1920, 1080),
    ("reels-cover", "غلاف مقطع قصير", "Reels cover", 1080, 1350),
    ("shop-product", "منتج متجر", "Shop product", 1500, 1500),
    ("shop-banner", "بنر متجر", "Shop banner", 1920, 600),
    ("email-header", "ترويسة بريد", "Email header", 1200, 400),
    ("book-cover", "غلاف كتاب", "Book cover", 1600, 2560),
    ("album-cover", "غلاف ألبوم", "Album cover", 3000, 3000),
    ("podcast-cover", "غلاف بودكاست", "Podcast cover", 1400, 1400),
    ("certificate", "شهادة", "Certificate", 3508, 2480),
    ("poster-a3", "ملصق كبير", "A3 poster", 3508, 4961),
    ("flyer", "منشور إعلاني", "Flyer", 1748, 2480),
    ("business-card", "بطاقة أعمال", "Business card", 1050, 600),
]

def _build_images(tools):
    for from_fmt, from_ar, from_en in IMAGE_FORMATS:
        for to_fmt, to_ar, to_en in IMAGE_FORMATS:
            if from_fmt == to_fmt:
                continue
            slug = f"img-convert-{from_fmt}-{to_fmt}"
            def run(files, out_dir, tf=to_fmt, s=slug):
                return preset.image_convert_preset(files, out_dir, fmt=tf, slug=s)
            _add(tools, slug,
                 f"تحويل {from_ar} إلى {to_ar}",
                 f"Convert {from_en} to {to_en}",
                 CAT_IMG, "تحويل صيغة صورة جاهز لهذا الزوج",
                 "Ready image format conversion for this pair",
                 run, [FS(filt=f"صور (*.{from_fmt})")],
                 "تحويل صور", f"image convert {from_fmt} {to_fmt} صورة تحويل")
    for to_fmt, to_ar, to_en in [("jpg", "صورة مضغوطة", "JPEG"), ("webp", "صورة ويب حديثة", "WEBP")]:
        for quality in (30, 45, 60, 75, 85, 92, 98):
            slug = f"img-convert-{to_fmt}-q{quality}"
            def run(files, out_dir, tf=to_fmt, q=quality, s=slug):
                return preset.image_convert_preset(files, out_dir, fmt=tf, quality=q, slug=s)
            _add(tools, slug,
                 f"تحويل إلى {to_ar} بجودة {quality}",
                 f"Convert to {to_en} quality {quality}",
                 CAT_IMG, "تحويل صورة بجودة محددة جاهزة",
                 "Convert image at a ready quality",
                 run, [FS(filt=IMG_FILT)],
                 "تحويل صور", f"image convert {to_fmt} quality {quality} جودة صورة")
    for key, name_ar, name_en, width, height in IMAGE_SIZES:
        for mode, mode_ar, mode_en in [("crop", "قص ممتلئ", "fill crop"),
                                       ("fit", "احتواء كامل", "fit inside"),
                                       ("pad", "حشو أبيض", "white pad")]:
            slug = f"img-size-{key}-{mode}"
            def run(files, out_dir, w=width, h=height, m=mode, s=slug):
                return preset.image_resize_exact(files, out_dir, width=w, height=h, mode=m, slug=s)
            _add(tools, slug,
                 f"مقاس {name_ar} {width} في {height} {mode_ar}",
                 f"{name_en} size {width}x{height} {mode_en}",
                 CAT_IMG, "مقاس جاهز لمنصة أو طباعة أو شاشة بضغطة",
                 "Ready size for a platform, print or screen",
                 run, [FS(filt=IMG_FILT)],
                 "مقاسات صور", f"image resize {key} {width}x{height} {mode} مقاس صورة")
    for percent in (10, 20, 25, 33, 40, 50, 60, 66, 75, 80, 90, 110, 125, 150, 200, 300, 400):
        slug = f"img-scale-{percent}"
        def run(files, out_dir, p=percent, s=slug):
            return preset.image_scale_percent(files, out_dir, percent=p, slug=s)
        _add(tools, slug, f"تغيير مقاس صورة إلى {percent} بالمئة",
             f"Scale image to {percent} percent", CAT_IMG,
             "تكبير أو تصغير نسبي جاهز", "Ready relative scaling",
             run, [FS(filt=IMG_FILT)], "مقاسات صور",
             f"image scale {percent} مقاس نسبة صورة")
    for width in (160, 240, 320, 480, 640, 800, 1024, 1280, 1600, 1920, 2560, 3840):
        slug = f"img-width-{width}"
        def run(files, out_dir, w=width, s=slug):
            return preset.image_width_preset(files, out_dir, width=w, slug=s)
        _add(tools, slug, f"ضبط عرض صورة إلى {width}", f"Set image width {width}",
             CAT_IMG, "عرض جاهز مع الحفاظ على النسبة", "Ready width keeping ratio",
             run, [FS(filt=IMG_FILT)], "مقاسات صور", f"image width {width} عرض صورة")
        slug = f"img-height-{width}"
        def run_h(files, out_dir, h=width, s=slug):
            return preset.image_height_preset(files, out_dir, height=h, slug=s)
        _add(tools, slug, f"ضبط ارتفاع صورة إلى {width}", f"Set image height {width}",
             CAT_IMG, "ارتفاع جاهز مع الحفاظ على النسبة", "Ready height keeping ratio",
             run_h, [FS(filt=IMG_FILT)], "مقاسات صور", f"image height {width} ارتفاع صورة")
    amount_filters = [("sharpen", "حدة", "Sharpen"), ("blur", "تمويه", "Blur"),
                      ("contrast", "تباين", "Contrast"), ("brightness", "سطوع", "Brightness"),
                      ("saturation", "تشبع ألوان", "Saturation"),
                      ("posterize", "تدرج لوني محدود", "Posterize"),
                      ("solarize", "انعكاس ضوئي", "Solarize"),
                      ("warm", "دفء ألوان", "Warm"), ("cool", "برودة ألوان", "Cool"),
                      ("vignette", "تعتيم حواف", "Vignette"),
                      ("bw_threshold", "أبيض وأسود حاد", "Threshold black white"),
                      ("fade", "بهتان ناعم", "Fade"), ("gamma", "تصحيح جاما", "Gamma")]
    for kind, kind_ar, kind_en in amount_filters:
        for amount in (20, 35, 50, 65, 80, 100):
            slug = f"img-filter-{kind}-{amount}"
            def run(files, out_dir, k=kind, a=amount, s=slug):
                return preset.image_filter_preset(files, out_dir, kind=k, amount=a, slug=s)
            _add(tools, slug, f"فلتر {kind_ar} بقوة {amount}",
                 f"{kind_en} filter strength {amount}", CAT_IMG,
                 "فلتر صورة جاهز بهذه القوة", "Ready image filter at this strength",
                 run, [FS(filt=IMG_FILT)], "فلاتر صور",
                 f"image filter {kind} {amount} فلتر صورة")
    fixed_filters = [("gray", "رمادي", "Grayscale"), ("sepia", "سيبيا قديم", "Sepia"),
                     ("invert", "عكس ألوان", "Invert"), ("autocontrast", "تباين تلقائي", "Auto contrast"),
                     ("equalize", "موازنة إضاءة", "Equalize"), ("edge", "إبراز حواف", "Find edges"),
                     ("emboss", "نقش بارز", "Emboss"), ("contour", "خطوط محيط", "Contour"),
                     ("detail", "تفاصيل", "Detail"), ("smooth", "تنعيم", "Smooth"),
                     ("median", "إزالة ضجيج وسيطي", "Median denoise"),
                     ("min_filter", "تعتيم نقطي", "Min filter"), ("max_filter", "إضاءة نقطية", "Max filter"),
                     ("channel_red", "قناة حمراء فقط", "Red channel"),
                     ("channel_green", "قناة خضراء فقط", "Green channel"),
                     ("channel_blue", "قناة زرقاء فقط", "Blue channel"),
                     ("duotone", "ثنائي اللون", "Duotone")]
    for kind, kind_ar, kind_en in fixed_filters:
        slug = f"img-filter-{kind}"
        def run(files, out_dir, k=kind, s=slug):
            return preset.image_filter_preset(files, out_dir, kind=k, amount=50, slug=s)
        _add(tools, slug, f"فلتر {kind_ar}", f"{kind_en} filter", CAT_IMG,
             "فلتر صورة جاهز بضغطة", "Ready one-click image filter",
             run, [FS(filt=IMG_FILT)], "فلاتر صور", f"image filter {kind} فلتر صورة")
    for angle in (45, 90, 135, 180, 225, 270, 315):
        slug = f"img-rotate-{angle}"
        def run(files, out_dir, a=angle, s=slug):
            return preset.image_rotate_preset(files, out_dir, angle=a, slug=s)
        _add(tools, slug, f"تدوير صورة {angle} درجة", f"Rotate image {angle} degrees",
             CAT_IMG, "تدوير جاهز بهذه الزاوية", "Ready rotation at this angle",
             run, [FS(filt=IMG_FILT)], "تدوير صور", f"image rotate {angle} تدوير صورة")
    for flip, flip_ar, flip_en in [("horizontal", "أفقيًا", "horizontally"),
                                   ("vertical", "عموديًا", "vertically")]:
        slug = f"img-flip-{flip}"
        def run(files, out_dir, fl=flip, s=slug):
            return preset.image_rotate_preset(files, out_dir, angle=0, flip=fl, slug=s)
        _add(tools, slug, f"عكس صورة {flip_ar}", f"Flip image {flip_en}",
             CAT_IMG, "انعكاس جاهز بضغطة", "Ready flip in one click",
             run, [FS(filt=IMG_FILT)], "تدوير صور", f"image flip {flip} عكس صورة")
    ratios = [(1, 1), (4, 3), (3, 4), (16, 9), (9, 16), (3, 2), (2, 3), (5, 4),
              (4, 5), (21, 9), (9, 21), (2, 1), (1, 2), (3, 1), (1, 3),
              (5, 7), (7, 5), (8, 10), (10, 8), (4, 6), (6, 4)]
    anchors = [("center", "من الوسط", "center"), ("top", "من الأعلى", "top"),
               ("bottom", "من الأسفل", "bottom"), ("left", "من اليسار", "left"),
               ("right", "من اليمين", "right"), ("top_left", "من أعلى اليسار", "top left"),
               ("top_right", "من أعلى اليمين", "top right"),
               ("bottom_left", "من أسفل اليسار", "bottom left"),
               ("bottom_right", "من أسفل اليمين", "bottom right")]
    for rw, rh in ratios:
        for anchor, anchor_ar, anchor_en in anchors:
            slug = f"img-crop-{rw}x{rh}-{anchor}"
            def run(files, out_dir, a=rw, b=rh, an=anchor, s=slug):
                return preset.image_crop_ratio(files, out_dir, ratio_w=a, ratio_h=b,
                                               anchor=an, slug=s)
            _add(tools, slug,
                 f"قص صورة بنسبة {rw} إلى {rh} {anchor_ar}",
                 f"Crop image {rw}:{rh} {anchor_en}",
                 CAT_IMG, "قص نسبي جاهز من موضع محدد",
                 "Ready ratio crop from a fixed anchor",
                 run, [FS(filt=IMG_FILT)], "قص صور",
                 f"image crop {rw}:{rh} {anchor} قص صورة نسبة")
    for thickness in (8, 16, 24, 40, 64, 100):
        for color, color_ar, color_en in [("#222222", "داكن", "dark"), ("#ffffff", "أبيض", "white"),
                                          ("#b07d2b", "ذهبي", "gold"), ("#2e7d6b", "أخضر", "green"),
                                          ("#1e3a8a", "أزرق", "blue"), ("#7f1d1d", "عنابي", "maroon")]:
            slug = f"img-frame-{thickness}-{color[1:]}"
            def run(files, out_dir, t=thickness, c=color, s=slug):
                return preset.image_frame_preset(files, out_dir, thickness=t, color=c, slug=s)
            _add(tools, slug, f"إطار {color_ar} بسماكة {thickness}",
                 f"{color_en} frame thickness {thickness}", CAT_IMG,
                 "إطار جاهز بلون وسماكة محددين", "Ready frame with fixed color and thickness",
                 run, [FS(filt=IMG_FILT)], "إطارات صور", f"image frame {thickness} إطار صورة")
    for position, pos_ar, pos_en in [("bottom", "الأسفل", "bottom"), ("top", "الأعلى", "top"),
                                     ("center", "الوسط", "center")]:
        for size in (24, 36, 48, 72, 96, 128):
            slug = f"img-text-{position}-{size}"
            def run(file, text, out_dir, p=position, sz=size, s=slug):
                return preset.image_text_preset(file, out_dir, text=text or "نص",
                                                size=sz, position=p, slug=s)
            _add(tools, slug, f"نص على صورة في {pos_ar} بحجم {size}",
                 f"Text on image {pos_en} size {size}", CAT_IMG,
                 "كتابة عربية جاهزة الموضع والحجم", "Ready Arabic text placement and size",
                 run, [F(filt=IMG_FILT), T("text", "النص", "عنوان", label_en="Text")],
                 "نص على صور", f"image text {position} {size} نص صورة")
    for opacity in (40, 70, 90, 120, 160, 200):
        for size in (24, 40, 64, 96):
            slug = f"img-watermark-{opacity}-{size}"
            def run(file, text, out_dir, o=opacity, sz=size, s=slug):
                return preset.image_watermark_preset(file, out_dir, text=text or "علامة",
                                                     opacity=o, size=sz, slug=s)
            _add(tools, slug, f"علامة مائية شفافية {opacity} وحجم {size}",
                 f"Watermark opacity {opacity} size {size}", CAT_IMG,
                 "علامة مائية مكررة جاهزة الإعداد", "Ready repeated watermark",
                 run, [F(filt=IMG_FILT), T("text", "نص العلامة", "علامة", label_en="Watermark text")],
                 "علامات صور", f"image watermark {opacity} علامة مائية")
    for layout, layout_ar, layout_en in [("grid", "شبكة", "grid"), ("horizontal", "أفقي", "horizontal"),
                                         ("vertical", "عمودي", "vertical")]:
        for columns in (2, 3, 4, 5):
            for gap in (0, 8, 20):
                if layout != "grid" and columns != 3:
                    continue
                slug = f"img-collage-{layout}-{columns}-{gap}"
                def run(files, out_dir, lay=layout, col=columns, g=gap, s=slug):
                    return preset.image_collage_preset(files, out_dir, layout=lay,
                                                       columns=col, gap=g, slug=s)
                _add(tools, slug,
                     f"دمج صور {layout_ar} بأعمدة {columns} ومسافة {gap}",
                     f"Collage {layout_en} columns {columns} gap {gap}",
                     CAT_IMG, "دمج صور جاهز الترتيب", "Ready image collage layout",
                     run, [FS(filt=IMG_FILT)], "دمج صور", f"collage {layout} دمج صور")
    for quality in (25, 35, 45, 55, 65, 75, 85):
        for max_width in (0, 800, 1280, 1920):
            slug = f"img-compress-q{quality}-w{max_width}"
            def run(files, out_dir, q=quality, mw=max_width, s=slug):
                return preset.image_compress_preset(files, out_dir, quality=q,
                                                    max_width=mw, slug=s)
            _add(tools, slug,
                 f"ضغط صور بجودة {quality}" + (f" وعرض أقصى {max_width}" if max_width else ""),
                 f"Compress images quality {quality}" + (f" max width {max_width}" if max_width else ""),
                 CAT_IMG, "ضغط جاهز مع تقرير الحجم قبل وبعد",
                 "Ready compression with size report",
                 run, [FS(filt=IMG_FILT)], "ضغط صور", f"image compress {quality} ضغط صورة")
    for target in (25, 50, 100, 200, 350, 500, 750, 1000, 2000, 5000):
        slug = f"img-target-{target}kb"
        def run(file, out_dir, t=target, s=slug):
            return preset.image_target_preset(file, out_dir, target_kb=t, slug=s)
        _add(tools, slug, f"ضغط صورة إلى {target} كيلوبايت",
             f"Compress image to {target} KB", CAT_IMG,
             "بلوغ حجم إرسال محدد تلقائيًا", "Reach a fixed sending size automatically",
             run, [F(filt=IMG_FILT)], "ضغط صور", f"image target {target}kb ضغط حجم")
    for dpi in (72, 96, 150, 200, 300, 450, 600):
        slug = f"img-dpi-{dpi}"
        def run(files, out_dir, d=dpi, s=slug):
            return preset.image_dpi_preset(files, out_dir, dpi=d, slug=s)
        _add(tools, slug, f"ضبط دقة طباعة صورة {dpi}", f"Set image print DPI {dpi}",
             CAT_IMG, "دقة طباعة جاهزة داخل الملف", "Ready print resolution in file",
             run, [FS(filt=IMG_FILT)], "طباعة صور", f"image dpi {dpi} طباعة دقة")
    for mode, mode_ar, mode_en in [("corner", "من لون الزوايا", "corner color"),
                                   ("white", "بيضاء", "white"), ("black", "سوداء", "black")]:
        for tolerance in (10, 20, 30, 45, 60, 90):
            slug = f"img-bg-{mode}-{tolerance}"
            def run(file, out_dir, m=mode, t=tolerance, s=slug):
                return preset.image_remove_bg(file, out_dir, mode=m, tolerance=t, slug=s)
            _add(tools, slug, f"إزالة خلفية {mode_ar} بسماحية {tolerance}",
                 f"Remove {mode_en} background tolerance {tolerance}", CAT_IMG,
                 "إزالة خلفية بلون موحد محليًا لصور المنتجات والشعارات",
                 "Local solid-color background removal for products and logos",
                 run, [F(filt=IMG_FILT)], "خلفيات صور",
                 f"remove background {mode} إزالة خلفية شفافة")
    for mode, mode_ar, mode_en in [("contrast", "تباين وحدة", "contrast and sharpen"),
                                   ("gray", "رمادي نظيف", "clean grayscale"),
                                   ("bw", "أبيض وأسود", "black and white"),
                                   ("brighten", "تفتيح", "brighten"),
                                   ("denoise", "إزالة ضجيج", "denoise")]:
        slug = f"img-scan-{mode}"
        def run(files, out_dir, m=mode, s=slug):
            return preset.image_enhance_scan_preset(files, out_dir, mode=m, slug=s)
        _add(tools, slug, f"تحسين مسح صورة {mode_ar}", f"Enhance scan {mode_en}",
             CAT_IMG, "تحسين صورة ممسوحة محليًا", "Local scanned image enhancement",
             run, [FS(filt=IMG_FILT)], "تحسين مسح", f"scan enhance {mode} مسح تحسين")
    for rows, cols in [(2, 2), (3, 3), (2, 3), (3, 2), (4, 4), (1, 3), (3, 1)]:
        slug = f"img-split-{rows}x{cols}"
        def run(file, out_dir, r=rows, c=cols, s=slug):
            return preset.image_split_grid(file, out_dir, rows=r, cols=c, slug=s)
        _add(tools, slug, f"تقسيم صورة شبكة {rows} في {cols}",
             f"Split image grid {rows}x{cols}", CAT_IMG,
             "تقطيع صورة لأجزاء متساوية", "Split an image into equal parts",
             run, [F(filt=IMG_FILT)], "تقسيم صور", f"image split grid تقسيم صورة")
    for percent in (2, 5, 8, 10, 15, 20, 25):
        slug = f"img-trim-{percent}"
        def run(files, out_dir, p=percent, s=slug):
            return preset.image_border_crop(files, out_dir, percent=p, slug=s)
        _add(tools, slug, f"قص حواف صورة بنسبة {percent} بالمئة",
             f"Trim image borders {percent} percent", CAT_IMG,
             "قص حواف متناسق جاهز", "Ready symmetric border trim",
             run, [FS(filt=IMG_FILT)], "قص صور", f"image trim {percent} قص حواف")

def _build_pdf(tools):
    for size in preset.PAGE_SIZES_EXTRA:
        slug = f"pdf-resize-{size.lower()}"
        def run(file, out_dir, sz=size, s=slug):
            return preset.pdf_resize_preset(file, out_dir, page_size=sz, slug=s)
        _add(tools, slug, f"تغيير مقاس صفحات إلى {size}",
             f"Resize pages to {size}", CAT_PDF,
             "توحيد مقاس كل الصفحات بضغطة", "Unify every page size in one click",
             run, [F(filt=PDF_FILT)], "مقاسات مستندات",
             f"pdf resize page {size} مقاس صفحة مستند")
        for fit, fit_ar, fit_en in [("contain", "احتواء كامل", "fit"),
                                    ("full", "ملء الصفحة", "full page")]:
            slug = f"images-pdf-{size.lower()}-{fit}"
            def run_imgs(files, out_dir, sz=size, ft=fit, s=slug):
                return preset.pdf_images_preset(files, out_dir, page_size=sz, fit=ft, slug=s)
            _add(tools, slug, f"صور إلى مستند مقاس {size} {fit_ar}",
                 f"Images to {size} document {fit_en}", CAT_PDF,
                 "جمع صور في مستند بمقاس جاهز", "Collect images into a ready-size document",
                 run_imgs, [FS(filt=IMG_FILT)], "إنشاء مستندات",
                 f"images to pdf {size} صور مستند")
    for scope, scope_ar, scope_en in [("odd", "الفردية", "odd"), ("even", "الزوجية", "even"),
                                      ("first", "الأولى", "first"), ("last", "الأخيرة", "last"),
                                      ("first_half", "النصف الأول", "first half"),
                                      ("second_half", "النصف الثاني", "second half"),
                                      ("all", "كل الصفحات", "all pages")]:
        slug = f"pdf-extract-{scope}"
        def run(file, out_dir, sc=scope, s=slug):
            return preset.pdf_extract_scope(file, out_dir, scope=sc, slug=s)
        _add(tools, slug, f"استخراج الصفحات {scope_ar}",
             f"Extract {scope_en} pages", CAT_PDF,
             "استخراج نطاق صفحات جاهز", "Extract a ready page scope",
             run, [F(filt=PDF_FILT)], "صفحات مستندات",
             f"pdf extract {scope} استخراج صفحات")
        if scope != "all":
            slug = f"pdf-delete-{scope}"
            def run_del(file, out_dir, sc=scope, s=slug):
                return preset.pdf_delete_scope(file, out_dir, scope=sc, slug=s)
            _add(tools, slug, f"حذف الصفحات {scope_ar}",
                 f"Delete {scope_en} pages", CAT_PDF,
                 "حذف نطاق صفحات جاهز مع بقاء الباقي",
                 "Delete a ready page scope keeping the rest",
                 run_del, [F(filt=PDF_FILT)], "صفحات مستندات",
                 f"pdf delete {scope} حذف صفحات", destructive=True)
    for angle in (90, 180, 270):
        for scope, scope_ar, scope_en in [("all", "كل الصفحات", "all pages"),
                                          ("odd", "الفردية", "odd"),
                                          ("even", "الزوجية", "even"),
                                          ("first", "الأولى", "first")]:
            slug = f"pdf-rotate-{angle}-{scope}"
            def run(file, out_dir, a=angle, sc=scope, s=slug):
                return preset.pdf_rotate_scope(file, out_dir, angle=a, scope=sc, slug=s)
            _add(tools, slug, f"تدوير {scope_ar} {angle} درجة",
                 f"Rotate {scope_en} {angle} degrees", CAT_PDF,
                 "تدوير جاهز لنطاق صفحات", "Ready rotation for a page scope",
                 run, [F(filt=PDF_FILT)], "صفحات مستندات",
                 f"pdf rotate {angle} {scope} تدوير صفحات")
    for every in (1, 2, 3, 4, 5, 10, 20):
        slug = f"pdf-split-every-{every}"
        def run(file, out_dir, e=every, s=slug):
            return preset.pdf_split_every(file, out_dir, every=e, slug=s)
        _add(tools, slug, f"تقسيم مستند كل {every} صفحة",
             f"Split document every {every} pages", CAT_PDF,
             "تقسيم منتظم جاهز", "Ready regular splitting",
             run, [F(filt=PDF_FILT)], "صفحات مستندات",
             f"pdf split every {every} تقسيم مستند")
    for word_idx, word in enumerate(("نسخة", "مسودة", "سري", "عاجل", "معتمد", "للمراجعة", "نهائي", "أصلي")):
        for position, pos_ar, pos_en in [("center", "الوسط", "center"),
                                         ("top", "الأعلى", "top"),
                                         ("bottom", "الأسفل", "bottom")]:
            for size in (32, 48, 72):
                slug = f"pdf-watermark-{word_idx}-{position}-{size}"
                def run(file, out_dir, w=word, p=position, sz=size, s=slug):
                    return preset.pdf_watermark_preset(file, out_dir, text=w,
                                                       position=p, size=sz, slug=s)
                _add(tools, slug, f"علامة مائية {word} في {pos_ar} بحجم {size}",
                     f"Watermark {word} {pos_en} size {size}", CAT_PDF,
                     "علامة مائية نصية جاهزة فوق كل صفحة",
                     "Ready text watermark on every page",
                     run, [F(filt=PDF_FILT)], "علامات مستندات",
                     f"pdf watermark {position} علامة مائية مستند")
    for position, pos_ar, pos_en in [("bottom", "الأسفل", "bottom"), ("top", "الأعلى", "top")]:
        for fmt, fmt_ar, fmt_en in [("plain", "رقم فقط", "number only"),
                                    ("of_total", "رقم من مجموع", "number of total"),
                                    ("word", "كلمة صفحة ورقم", "page word and number")]:
            for start in (0, 1, 2, 10):
                slug = f"pdf-numbers-{position}-{fmt}-{start}"
                def run(file, out_dir, p=position, f=fmt, st=start, s=slug):
                    return preset.pdf_numbers_preset(file, out_dir, start=st,
                                                     position=p, fmt=f, slug=s)
                _add(tools, slug, f"ترقيم صفحات في {pos_ar} بصيغة {fmt_ar} من {start}",
                     f"Page numbers {pos_en} {fmt_en} from {start}", CAT_PDF,
                     "ترقيم جاهز الموضع والصيغة والبداية",
                     "Ready page numbering position, format and start",
                     run, [F(filt=PDF_FILT)], "ترقيم مستندات",
                     f"pdf page numbers {position} {fmt} ترقيم صفحات")
    hf_templates = [
        ("", "صفحة من مستند رسمي", "تذييل رسمي"), ("مستند رسمي", "", "رأس رسمي"),
        ("محاضرات المقرر", "نسخة للطالب", "محاضرات"), ("تقرير عمل", "سري داخلي", "تقرير"),
        ("واجب جامعي", "اسم الطالب", "واجب"), ("", "شكرًا لتعاملكم", "شكر"),
        ("عرض سعر", "صالح لمدة محددة", "عرض سعر"), ("فاتورة", "شكرًا لثقتكم", "فاتورة"),
        ("مسودة للمراجعة", "لا تعتمد بعد", "مسودة"), ("نسخة نهائية", "معتمد", "نهائية"),
    ]
    for idx, (header, footer, label) in enumerate(hf_templates):
        slug = f"pdf-hf-{idx}"
        def run(file, out_dir, h=header, f=footer, s=slug):
            return preset.pdf_header_footer_preset(file, out_dir, header=h, footer=f, slug=s)
        _add(tools, slug, f"رأس وتذييل قالب {label}",
             f"Header footer template {idx + 1}", CAT_PDF,
             "قالب رأس وتذييل جاهز للجامعة والشغل",
             "Ready header and footer template",
             run, [F(filt=PDF_FILT)], "رأس وتذييل",
             "pdf header footer رأس تذييل قالب")
    for word_idx, word in enumerate(("تم الاستلام", "معتمد", "مدفوع", "عاجل", "سري", "تمت المراجعة", "مقبول", "مرفوض")):
        for with_date, date_ar, date_en in [(True, "مع التاريخ", "with date"),
                                            (False, "دون تاريخ", "without date")]:
            slug = f"pdf-stamp-{word_idx}-{'date' if with_date else 'nodate'}"
            def run(file, out_dir, w=word, d=with_date, s=slug):
                return preset.pdf_stamp_preset(file, out_dir, text=w, with_date=d, slug=s)
            _add(tools, slug, f"ختم {word} {date_ar}", f"Stamp {word} {date_en}",
                 CAT_PDF, "ختم جاهز على المستند", "Ready document stamp",
                 run, [F(filt=PDF_FILT)], "أختام مستندات", "pdf stamp ختم مستند")
    for count in (1, 2, 3, 5, 10):
        for position, pos_ar, pos_en in [("end", "النهاية", "end"), ("start", "البداية", "start")]:
            slug = f"pdf-blank-{count}-{position}"
            def run(file, out_dir, n=count, p=position, s=slug):
                return preset.pdf_blank_preset(file, out_dir, count=n, position=p, slug=s)
            _add(tools, slug, f"إضافة {count} صفحة فارغة في {pos_ar}",
                 f"Add {count} blank pages at {pos_en}", CAT_PDF,
                 "صفحات فارغة جاهزة العدد والموضع", "Ready blank pages count and place",
                 run, [F(filt=PDF_FILT)], "صفحات مستندات", "pdf blank pages صفحات فارغة")
    for margin in (12, 18, 24, 36, 54, 72, 108):
        slug = f"pdf-crop-{margin}"
        def run(file, out_dir, m=margin, s=slug):
            return preset.pdf_crop_preset(file, out_dir, margin=m, slug=s)
        _add(tools, slug, f"قص هوامش مستند {margin} نقطة",
             f"Crop document margins {margin} points", CAT_PDF,
             "قص هوامش جاهز المقدار", "Ready margin crop amount",
             run, [F(filt=PDF_FILT)], "قص مستندات", f"pdf crop margins {margin} قص هوامش")
    for level, level_ar, level_en in [("light", "خفيف", "light"), ("medium", "متوسط", "medium"),
                                      ("strong", "قوي", "strong"), ("extreme", "أقصى", "extreme")]:
        slug = f"pdf-compress-{level}"
        def run(file, out_dir, lv=level, s=slug):
            return preset.pdf_compress_preset(file, out_dir, level=lv, slug=s)
        _add(tools, slug, f"ضغط مستند بمستوى {level_ar}",
             f"Compress document {level_en}", CAT_PDF,
             "ضغط جاهز مع تقرير قبل وبعد", "Ready compression with before and after report",
             run, [F(filt=PDF_FILT)], "ضغط مستندات", f"pdf compress {level} ضغط مستند")
    for target in (0.5, 1, 2, 3, 5, 10, 16, 25, 50):
        slug = f"pdf-target-{target}mb"
        def run(file, out_dir, t=target, s=slug):
            return preset.pdf_target_preset(file, out_dir, target_mb=t, slug=s)
        _add(tools, slug, f"ضغط مستند لحد {target} ميجابايت",
             f"Compress document to {target} MB", CAT_PDF,
             "بلوغ حد حجم الإرسال تلقائيًا", "Reach a sending size limit automatically",
             run, [F(filt=PDF_FILT)], "ضغط مستندات", f"pdf compress target {target} ضغط حد")
    for fmt, fmt_ar, fmt_en in [("jpg", "صورة مضغوطة", "JPEG"), ("png", "صورة شفافة", "PNG")]:
        for dpi in (72, 100, 150, 200, 300, 450, 600):
            slug = f"pdf-images-{fmt}-{dpi}"
            def run(file, out_dir, f=fmt, d=dpi, s=slug):
                return preset.pdf_to_images_preset(file, out_dir, fmt=f, dpi=d, slug=s)
            _add(tools, slug, f"مستند إلى {fmt_ar} بدقة {dpi}",
                 f"Document to {fmt_en} at {dpi} DPI", CAT_PDF,
                 "كل صفحة صورة بدقة جاهزة", "Every page as an image at ready resolution",
                 run, [F(filt=PDF_FILT)], "تحويل مستندات",
                 f"pdf to images {fmt} {dpi} مستند صور")
    for allow_print, allow_copy, label_ar, label_en in [
            (True, False, "طباعة فقط", "print only"), (False, False, "فتح فقط", "open only"),
            (True, True, "طباعة ونسخ", "print and copy"), (False, True, "نسخ فقط", "copy only")]:
        slug = f"pdf-protect-{'p' if allow_print else 'np'}-{'c' if allow_copy else 'nc'}"
        def run(file, password, out_dir, ap=allow_print, ac=allow_copy, s=slug):
            return preset.pdf_protect_preset(file, out_dir, password=password,
                                             allow_print=ap, allow_copy=ac, slug=s)
        _add(tools, slug, f"حماية مستند بأذونات {label_ar}",
             f"Protect document {label_en}", CAT_PDF,
             "تشفير مع أذونات جاهزة", "Encryption with ready permissions",
             run, [F(filt=PDF_FILT), PW()], "حماية مستندات",
             "pdf protect password حماية كلمة مرور")
    for shape_kind, shape_ar, shape_en in [("rect", "مستطيل", "rectangle"),
                                           ("circle", "دائرة", "circle"),
                                           ("line", "خط", "line"), ("arrow", "سهم", "arrow")]:
        for position, pos_ar, pos_en in [("center", "الوسط", "center"),
                                         ("top_right", "أعلى اليمين", "top right"),
                                         ("top_left", "أعلى اليسار", "top left"),
                                         ("bottom_right", "أسفل اليمين", "bottom right"),
                                         ("bottom_left", "أسفل اليسار", "bottom left")]:
            for size, size_ar, size_en in [("small", "صغير", "small"),
                                           ("medium", "متوسط", "medium"),
                                           ("large", "كبير", "large")]:
                slug = f"pdf-shape-{shape_kind}-{position}-{size}"
                def run(file, out_dir, k=shape_kind, p=position, sz=size, s=slug):
                    return preset.pdf_shape_preset(file, out_dir, shape_kind=k,
                                                   position=p, size=sz, slug=s)
                _add(tools, slug, f"رسم {shape_ar} {size_ar} في {pos_ar}",
                     f"Draw {size_en} {shape_en} at {pos_en}", CAT_PDF,
                     "شكل جاهز الموضع والحجم على الصفحة الأولى",
                     "Ready shape place and size on first page",
                     run, [F(filt=PDF_FILT)], "رسم مستندات",
                     f"pdf shape {shape_kind} رسم شكل")
    for position, pos_ar, pos_en in [("top", "الأعلى", "top"), ("center", "الوسط", "center"),
                                     ("bottom", "الأسفل", "bottom"),
                                     ("top_right", "أعلى اليمين", "top right"),
                                     ("bottom_right", "أسفل اليمين", "bottom right")]:
        for size in (12, 16, 20, 28, 36):
            slug = f"pdf-note-{position}-{size}"
            def run(file, text, out_dir, p=position, sz=size, s=slug):
                return preset.pdf_annotate_preset(file, out_dir, text=text or "ملاحظة",
                                                  position=p, size=sz, slug=s)
            _add(tools, slug, f"ملاحظة نصية في {pos_ar} بحجم {size}",
                 f"Text note at {pos_en} size {size}", CAT_PDF,
                 "كتابة ملاحظة جاهزة الموضع والحجم",
                 "Ready note place and size",
                 run, [F(filt=PDF_FILT), T("text", "نص الملاحظة", "ملاحظة", label_en="Note text")],
                 "تعليقات مستندات", f"pdf annotate note {position} ملاحظة")
    for mode, mode_ar, mode_en in [("contrast", "تباين", "contrast"),
                                   ("gray", "رمادي", "grayscale"),
                                   ("bw", "أبيض وأسود", "black and white")]:
        slug = f"pdf-enhance-{mode}"
        def run(file, out_dir, m=mode, s=slug):
            return preset.pdf_enhance_preset(file, out_dir, mode=m, slug=s)
        _add(tools, slug, f"تحسين مسح مستند {mode_ar}",
             f"Enhance scanned document {mode_en}", CAT_PDF,
             "تحسين صفحات ممسوحة محليًا", "Local scanned page enhancement",
             run, [F(filt=PDF_FILT)], "تحسين مسح", f"pdf scan enhance {mode} مسح مستند")

def _build_documents(tools):
    for from_fmt, from_ar, from_en in preset.DOC_FORMATS:
        for to_fmt, to_ar, to_en in preset.DOC_FORMATS:
            if from_fmt == to_fmt:
                continue
            slug = f"doc-convert-{from_fmt}-{to_fmt}"
            def run(file, out_dir, tf=to_fmt, s=slug):
                return preset.document_convert(file, out_dir, to_fmt=tf, slug=s)
            _add(tools, slug,
                 f"تحويل {from_ar} إلى {to_ar}",
                 f"Convert {from_en} to {to_en}",
                 CAT_PDF, "تحويل مستند مع الحفاظ على النص والجداول قدر الإمكان",
                 "Convert document keeping text and tables where possible",
                 run, [F(filt=f"ملفات (*.{from_fmt})")],
                 "مصفوفة مستندات", f"document convert {from_fmt} {to_fmt} تحويل مستند")
    for to_fmt, to_ar, to_en in preset.DOC_FORMATS:
        slug = f"text-to-{to_fmt}"
        def run(text, out_dir, tf=to_fmt, s=slug):
            return preset.text_file_convert(text, out_dir, to_fmt=tf, slug="نص-محول-" + s)
        _add(tools, slug, f"نص مكتوب إلى {to_ar}", f"Typed text to {to_en}",
             CAT_TEXT, "إنشاء ملف من نص تكتبه بضغطة", "Create a file from typed text",
             run, [ML("text", "النص", "عنوان\nسطر أول\nسطر ثان", label_en="Text")],
             "إنشاء ملفات", f"text to {to_fmt} نص ملف إنشاء")
    encodings = [("utf-8", "يونيكود حديث", "UTF-8"), ("cp1256", "عربي ويندوز", "Windows Arabic"),
                 ("iso-8859-6", "عربي قياسي", "ISO Arabic"), ("utf-16", "يونيكود واسع", "UTF-16"),
                 ("cp1252", "غربي ويندوز", "Windows Western"), ("iso-8859-1", "لاتيني", "Latin")]
    for from_enc, from_ar, from_en in encodings:
        for to_enc, to_ar, to_en in encodings:
            if from_enc == to_enc:
                continue
            slug = f"encoding-{from_enc}-{to_enc}"
            def run(file, out_dir, a=from_enc, b=to_enc, s=slug):
                return preset.encoding_convert_preset(file, out_dir, from_enc=a, to_enc=b, slug=s)
            _add(tools, slug,
                 f"ترميز ملف من {from_ar} إلى {to_ar}",
                 f"File encoding {from_en} to {to_en}",
                 CAT_TEXT, "إصلاح ترميز نص مشوه بزوج جاهز",
                 "Fix garbled text encoding with a ready pair",
                 run, [F(filt="نص (*.txt)")], "ترميز ملفات",
                 f"encoding convert {from_enc} {to_enc} ترميز ملف")
    delimiters = [(",", "فواصل", "comma"), ("\t", "جدولة", "tab"),
                  (";", "فاصلة منقوطة", "semicolon"), ("|", "خط عمودي", "pipe")]
    for from_delim, from_ar, from_en in delimiters:
        for to_delim, to_ar, to_en in delimiters:
            if from_delim == to_delim:
                continue
            slug = f"delimiter-{ord(from_delim)}-{ord(to_delim)}"
            def run(file, out_dir, a=from_delim, b=to_delim, s=slug):
                return preset.delimiter_convert(file, out_dir, from_delim=a, to_delim=b, slug=s)
            _add(tools, slug,
                 f"جدول من {from_ar} إلى {to_ar}",
                 f"Table {from_en} to {to_en}",
                 CAT_TEXT, "تحويل فاصل أعمدة جدول جاهز",
                 "Ready table delimiter conversion",
                 run, [F(filt="جداول (*.csv *.tsv *.txt)")], "جداول",
                 "csv tsv delimiter جدول فواصل")

def _build_archive_files(tools):
    for fmt, fmt_ar, fmt_en in [("zip", "مضغوط شائع", "ZIP"), ("gz", "مضغوط خفيف", "TAR.GZ"),
                                ("bz2", "مضغوط قوي", "TAR.BZ2"), ("xz", "مضغوط أقصى", "TAR.XZ")]:
        for level in (0, 1, 3, 6, 9):
            slug = f"archive-create-{fmt}-l{level}"
            def run(files, out_dir, f=fmt, lv=level, s=slug):
                return preset.archive_create_preset(files, out_dir, fmt=f, level=lv, slug=s)
            _add(tools, slug, f"إنشاء أرشيف {fmt_ar} بمستوى {level}",
                 f"Create {fmt_en} archive level {level}", CAT_ARCHIVE,
                 "ضغط ملفات بصيغة ومستوى جاهزين", "Compress files with ready format and level",
                 run, [FS()], "إنشاء أرشيف", f"archive create {fmt} {level} ضغط أرشيف")
    def tar_run(files, out_dir):
        return preset.archive_create_preset(files, out_dir, fmt="tar", level=6, slug="archive-tar")
    _add(tools, "archive-create-tar", "إنشاء أرشيف تجميع دون ضغط",
         "Create uncompressed TAR archive", CAT_ARCHIVE,
         "تجميع ملفات في أرشيف واحد دون ضغط", "Bundle files without compression",
         tar_run, [FS()], "إنشاء أرشيف", "archive tar تجميع أرشيف")
    for fmt, fmt_ar, fmt_en in [("gz", "خفيف", "GZ"), ("bz2", "قوي", "BZ2"), ("xz", "أقصى", "XZ")]:
        for level in (0, 1, 3, 6, 9):
            slug = f"archive-single-{fmt}-l{level}"
            def run(file, out_dir, f=fmt, lv=level, s=slug):
                return preset.archive_single_preset(file, out_dir, fmt=f, level=lv, slug=s)
            _add(tools, slug, f"ضغط ملف واحد {fmt_ar} بمستوى {level}",
                 f"Compress single file {fmt_en} level {level}", CAT_ARCHIVE,
                 "ضغط مفرد جاهز الصيغة والمستوى", "Ready single file compression",
                 run, [F()], "ضغط مفرد", f"compress single {fmt} {level} ضغط ملف")
    for action, action_ar, action_en in [("extract", "فك ضغط", "Extract"),
                                         ("list", "معاينة محتوى", "List contents"),
                                         ("test", "اختبار سلامة", "Test integrity")]:
        for fmt, fmt_ar, fmt_en in [("zip", "شائع", "ZIP"), ("tar", "تجميع", "TAR"),
                                    ("gz", "خفيف", "GZ"), ("bz2", "قوي", "BZ2"),
                                    ("xz", "أقصى", "XZ")]:
            slug = f"archive-{action}-{fmt}"
            def run(file, password, out_dir, a=action, s=slug):
                return preset.archive_action_preset(file, out_dir, action=a,
                                                    password=password, slug=s)
            _add(tools, slug, f"{action_ar} أرشيف {fmt_ar}",
                 f"{action_en} {fmt_en} archive", CAT_ARCHIVE,
                 "إجراء أرشيف جاهز بأمان من المسارات الهاربة",
                 "Ready archive action safe from path escapes",
                 run, [F(filt=f"أرشيف (*.{fmt} *.tar.{fmt})"),
                       PW(label="كلمة المرور إن وجدت", label_en="Password if any")],
                 "فك أرشيف", f"archive {action} {fmt} أرشيف فك")
    for part in (1, 2, 5, 10, 25, 50, 100, 250, 500, 1000):
        slug = f"archive-split-{part}mb"
        def run(file, out_dir, p=part, s=slug):
            return preset.archive_split_preset(file, out_dir, part_mb=float(p), slug=s)
        _add(tools, slug, f"تقسيم أرشيف لأجزاء {part} ميجابايت",
             f"Split archive into {part} MB parts", CAT_ARCHIVE,
             "تقطيع للإرسال على دفعات بحجم جاهز", "Split for sending in ready-size parts",
             run, [F(filt=ARC_FILT)], "تقسيم أرشيف", f"archive split {part} تقسيم أرشيف")
    def protected_run(files, password, out_dir):
        return preset.archive_password_preset(files, out_dir, password=password,
                                              slug="أرشيف-محمي")
    _add(tools, "archive-password-ready", "أرشيف محمي بتشفير قوي",
         "Password protected archive", CAT_ARCHIVE,
         "تشفير قوي لا يفتح إلا بكلمتك", "Strong encryption opened only by your password",
         protected_run, [FS(), PW()], "إنشاء أرشيف",
         "archive password protected أرشيف محمي كلمة مرور")
    # ملفات
    for algo in cheap.HASH_ALGOS:
        slug = f"file-hash-ready-{algo}"
        def run(file, out_dir, a=algo, s=slug):
            return preset.file_hash_preset(file, out_dir, algo=a, slug=s)
        _add(tools, slug, f"تحقق سلامة ملف {algo.upper()}",
             f"Verify file integrity {algo.upper()}", CAT_FILES,
             "بصمة ملف جاهزة الخوارزمية", "Ready file fingerprint algorithm",
             run, [F()], "بصمات ملفات", f"file hash {algo} بصمة سلامة")
    rename_patterns = [
        ("{name}-{n}", "الاسم ورقم"), ("{n}-{name}", "رقم والاسم"),
        ("ملف-{n}", "ملف ورقم"), ("صورة-{n}", "صورة ورقم"),
        ("مستند-{n}", "مستند ورقم"), ("{name}-{date}", "الاسم والتاريخ"),
        ("{date}-{name}", "التاريخ والاسم"), ("نسخة-{name}", "نسخة والاسم"),
        ("نهائي-{name}", "نهائي والاسم"), ("مسودة-{name}", "مسودة والاسم"),
        ("{name}-جديد", "الاسم وجديد"), ("{name}-معدل", "الاسم ومعدل"),
        ("مشروع-{n}", "مشروع ورقم"), ("محاضرة-{n}", "محاضرة ورقم"),
        ("واجب-{n}", "واجب ورقم"), ("فاتورة-{n}", "فاتورة ورقم"),
        ("تقرير-{n}", "تقرير ورقم"), ("{n}", "رقم فقط"),
        ("{name}_{n}", "الاسم وشرطة سفلية ورقم"), ("{name} ({n})", "الاسم ورقم بين قوسين"),
    ]
    for idx, (pattern, label) in enumerate(rename_patterns):
        for start in (1, 0, 100):
            slug = f"file-rename-{idx}-{start}"
            def run(files, out_dir, p=pattern, st=start, s=slug):
                return preset.file_rename_preset(files, out_dir, pattern=p, start=st, slug=s)
            _add(tools, slug, f"إعادة تسمية نمط {label} من {start}",
                 f"Rename pattern {idx + 1} from {start}", CAT_FILES,
                 "تسمية دفعات بنمط جاهز مع نسخ آمن",
                 "Batch rename with a ready pattern, safe copy",
                 run, [FS()], "إعادة تسمية", "batch rename pattern إعادة تسمية نمط")
    for sort_by, sort_ar, sort_en in [("name", "الاسم", "name"), ("size", "الحجم", "size"),
                                      ("date", "التاريخ", "date"), ("type", "النوع", "type")]:
        for days in (0, 1, 7, 30, 90, 365):
            slug = f"file-list-{sort_by}-{days}"
            def run(folder, out_dir, sb=sort_by, d=days, s=slug):
                return preset.file_list_preset(folder, out_dir, sort_by=sb, days=d, slug=s)
            _add(tools, slug,
                 f"قائمة مجلد مرتبة حسب {sort_ar}" + (f" خلال {days} يوم" if days else ""),
                 f"Folder list sorted by {sort_en}" + (f" last {days} days" if days else ""),
                 CAT_FILES, "مدير ملفات مجلد بإعداد جاهز",
                 "Folder file manager with ready settings",
                 run, [DIR()], "مدير ملفات", f"list folder {sort_by} قائمة مجلد")
    for ext, ext_ar, ext_en in [(".pdf", "مستندات", "documents"), (".jpg", "صور مضغوطة", "JPEG images"),
                                (".png", "صور شفافة", "PNG images"), (".mp4", "مقاطع", "videos"),
                                (".mp3", "صوتيات", "audio"), (".zip", "أرشيفات", "archives"),
                                (".docx", "وورد", "Word files"), (".xlsx", "اكسل", "Excel files"),
                                (".txt", "نصوص", "text files"), (".pptx", "عروض", "presentations")]:
        slug = f"file-list-ext-{ext[1:]}"
        def run(folder, out_dir, e=ext, s=slug):
            return preset.file_list_preset(folder, out_dir, ext=e, slug=s)
        _add(tools, slug, f"قائمة {ext_ar} في مجلد", f"List {ext_en} in folder",
             CAT_FILES, "تصفية مجلد بنوع جاهز", "Filter a folder by a ready type",
             run, [DIR()], "مدير ملفات", f"list folder {ext} قائمة نوع")
    for min_mb in (1, 5, 10, 25, 50, 100, 250, 500, 1000):
        for limit in (20, 50, 100):
            slug = f"file-large-{min_mb}-{limit}"
            def run(folder, out_dir, m=min_mb, lim=limit, s=slug):
                return preset.file_large_preset(folder, out_dir, min_mb=float(m),
                                                limit=lim, slug=s)
            _add(tools, slug, f"ملفات أكبر من {min_mb} ميجابايت بعدد {limit}",
                 f"Files larger than {min_mb} MB top {limit}", CAT_FILES,
                 "العثور على ما يستهلك المساحة", "Find what eats your space",
                 run, [DIR()], "تنظيف ملفات", f"large files {min_mb} ملفات كبيرة")
    for part in (1, 2, 5, 10, 25, 50, 100, 500):
        slug = f"file-split-{part}mb"
        def run(file, out_dir, p=part, s=slug):
            return preset.file_split_preset(file, out_dir, part_mb=float(p), slug=s)
        _add(tools, slug, f"تقسيم ملف لأجزاء {part} ميجابايت",
             f"Split file into {part} MB parts", CAT_FILES,
             "تقسيم مع ملف تحقق للبصمة", "Split with a checksum file",
             run, [F()], "تقسيم ملفات", f"split file {part} تقسيم ملف")
    for mode, mode_ar, mode_en in [("type", "النوع", "type"), ("extension", "الامتداد", "extension"),
                                   ("month", "الشهر", "month"), ("year", "السنة", "year"),
                                   ("size", "الحجم", "size"),
                                   ("first_letter", "الحرف الأول", "first letter")]:
        slug = f"file-organize-{mode}"
        def run(folder, out_dir, m=mode, s=slug):
            return preset.file_organize_preset(folder, out_dir, mode=m, slug="منظم-" + s)
        _add(tools, slug, f"تنظيم مجلد حسب {mode_ar}",
             f"Organize folder by {mode_en}", CAT_FILES,
             "فرز نسخ آمن في مجلدات مرتبة دون نقل الأصل",
             "Safe copy sorting into tidy folders, originals untouched",
             run, [DIR()], "تنظيم ملفات", f"organize folder {mode} تنظيم مجلد")

def _media_tool(tools, slug, title, title_en, desc, desc_en, kind, preset_dict,
                family, tags, filt=VID_FILT, extra_file=False):
    if extra_file:
        def run(file, audio, out_dir, k=kind, p=preset_dict, s=slug):
            return preset.run_media_preset(k, p, file, out_dir, slug=s, extra_file=audio)
        params = [F(filt=filt), F("audio", "الصوت الجديد", AUD_FILT, label_en="New audio")]
    else:
        def run(file, out_dir, k=kind, p=preset_dict, s=slug):
            return preset.run_media_preset(k, p, file, out_dir, slug=s)
        params = [F(filt=filt)]
    run.media_spec = (kind, dict(preset_dict))
    _add(tools, slug, title, title_en, CAT_MEDIA, desc, desc_en, run, params,
         family, tags)

def _build_media(tools):
    for from_fmt in preset.VIDEO_FORMATS:
        for to_fmt in preset.VIDEO_FORMATS:
            if from_fmt == to_fmt:
                continue
            for crf in (18, 23, 28, 33):
                slug = f"video-convert-{from_fmt}-{to_fmt}-crf{crf}"
                _media_tool(tools, slug,
                            f"تحويل مقطع {from_fmt.upper()} إلى {to_fmt.upper()} بجودة {crf}",
                            f"Convert video {from_fmt.upper()} to {to_fmt.upper()} quality {crf}",
                            "تحويل صيغة مقطع جاهز الجودة", "Ready video format conversion",
                            "video_convert", {"fmt": to_fmt, "crf": crf},
                            "تحويل مقاطع", f"video convert {from_fmt} {to_fmt} تحويل مقطع",
                            filt=f"مقاطع (*.{from_fmt})")
    for height in (144, 240, 360, 480, 720, 1080, 1440, 2160):
        for fmt in ("mp4", "webm", "mkv"):
            slug = f"video-height-{height}-{fmt}"
            _media_tool(tools, slug,
                        f"مقطع بارتفاع {height} بصيغة {fmt.upper()}",
                        f"Video height {height} as {fmt.upper()}",
                        "تغيير دقة مقطع جاهز", "Ready video resolution change",
                        "video_convert", {"fmt": fmt, "crf": 23, "height": height},
                        "دقة مقاطع", f"video resize {height} {fmt} دقة مقطع")
    for fps in (12, 15, 24, 30, 60):
        for fmt in ("mp4", "webm"):
            slug = f"video-fps-{fps}-{fmt}"
            _media_tool(tools, slug,
                        f"مقطع بمعدل {fps} إطار بصيغة {fmt.upper()}",
                        f"Video {fps} fps as {fmt.upper()}",
                        "ضبط معدل إطارات جاهز", "Ready frame rate setting",
                        "video_convert", {"fmt": fmt, "crf": 23, "fps": fps},
                        "دقة مقاطع", f"video fps {fps} إطارات مقطع")
    for from_fmt in preset.AUDIO_FORMATS:
        for to_fmt in preset.AUDIO_FORMATS:
            if from_fmt == to_fmt:
                continue
            slug = f"audio-convert-{from_fmt}-{to_fmt}"
            _media_tool(tools, slug,
                        f"تحويل صوت {from_fmt.upper()} إلى {to_fmt.upper()}",
                        f"Convert audio {from_fmt.upper()} to {to_fmt.upper()}",
                        "تحويل صيغة صوت جاهز", "Ready audio format conversion",
                        "audio_convert", {"fmt": to_fmt, "bitrate": "192k"},
                        "تحويل صوت", f"audio convert {from_fmt} {to_fmt} تحويل صوت",
                        filt=f"صوت (*.{from_fmt})")
    for to_fmt in ("mp3", "m4a", "ogg", "aac", "opus"):
        for bitrate in (64, 96, 128, 160, 192, 256, 320):
            slug = f"audio-{to_fmt}-{bitrate}k"
            _media_tool(tools, slug,
                        f"صوت {to_fmt.upper()} بجودة {bitrate}",
                        f"Audio {to_fmt.upper()} at {bitrate}k",
                        "تحويل صوت بجودة محددة جاهزة", "Audio conversion at a ready quality",
                        "audio_convert", {"fmt": to_fmt, "bitrate": f"{bitrate}k"},
                        "تحويل صوت", f"audio {to_fmt} {bitrate} جودة صوت", filt=AUD_FILT)
    for sample_rate in (8000, 16000, 22050, 44100, 48000, 96000):
        slug = f"audio-rate-{sample_rate}"
        _media_tool(tools, slug,
                    f"معدل عينة صوت {sample_rate}",
                    f"Audio sample rate {sample_rate}",
                    "ضبط معدل عينة جاهز", "Ready sample rate setting",
                    "audio_convert", {"fmt": "wav", "sample_rate": sample_rate},
                    "تحويل صوت", f"audio sample rate {sample_rate} عينة صوت", filt=AUD_FILT)
    for channels, label_ar, label_en in [(1, "أحادي", "mono"), (2, "ثنائي", "stereo")]:
        slug = f"audio-channels-{channels}"
        _media_tool(tools, slug, f"صوت {label_ar} القنوات", f"{label_en} audio",
                    "ضبط قنوات صوت جاهز", "Ready audio channel setting",
                    "audio_convert", {"fmt": "mp3", "bitrate": "192k", "channels": channels},
                    "تحويل صوت", f"audio channels {channels} قنوات صوت", filt=AUD_FILT)
    for fmt in ("mp3", "m4a", "ogg", "aac", "opus"):
        for bitrate in (64, 128, 192, 320):
            slug = f"extract-audio-{fmt}-{bitrate}k"
            _media_tool(tools, slug,
                        f"استخراج صوت {fmt.upper()} بجودة {bitrate}",
                        f"Extract audio {fmt.upper()} at {bitrate}k",
                        "أخذ صوت المقطع وحده بجودة جاهزة",
                        "Take only the video audio at ready quality",
                        "extract_audio", {"fmt": fmt, "bitrate": f"{bitrate}k"},
                        "استخراج صوت", f"extract audio {fmt} استخراج صوت")
    for fmt in ("wav", "flac"):
        slug = f"extract-audio-{fmt}-lossless"
        _media_tool(tools, slug, f"استخراج صوت {fmt.upper()} دون فقد",
                    f"Extract lossless audio {fmt.upper()}",
                    "أخذ صوت المقطع بجودة كاملة", "Take video audio at full quality",
                    "extract_audio", {"fmt": fmt},
                    "استخراج صوت", f"extract audio {fmt} استخراج صوت")
    for width, crf, label_ar, label_en in [
            (1920, 20, "خفيف عالي", "light high"), (1280, 23, "متوسط", "medium"),
            (960, 26, "متوازن", "balanced"), (854, 28, "إرسال سريع", "fast sending"),
            (640, 30, "قوي", "strong"), (480, 33, "أقصى", "extreme"),
            (426, 36, "أصغر حجم", "smallest"), (2560, 18, "حفظ جودة", "keep quality")]:
        slug = f"video-compress-w{width}-crf{crf}"
        _media_tool(tools, slug, f"ضغط مقطع {label_ar} بعرض {width}",
                    f"Compress video {label_en} width {width}",
                    "ضغط مقطع جاهز الإعداد", "Ready video compression preset",
                    "compress_video", {"width": width, "crf": crf},
                    "ضغط مقاطع", f"video compress {width} ضغط مقطع")
    for factor in (0.25, 0.5, 0.75, 1.25, 1.5, 2, 2.5, 3, 4):
        slug = f"media-speed-{factor}"
        _media_tool(tools, slug, f"سرعة مقطع {factor} ضعف",
                    f"Video speed {factor}x",
                    "تسريع أو إبطاء مع الصوت", "Speed up or slow down with audio",
                    "speed", {"factor": factor, "fmt": "mp4"},
                    "سرعة وسائط", f"video speed {factor} سرعة مقطع")
    for percent in (10, 25, 50, 75, 90, 110, 125, 150, 200, 300, 400):
        slug = f"media-volume-{percent}"
        _media_tool(tools, slug, f"مستوى صوت {percent} بالمئة",
                    f"Volume {percent} percent",
                    "رفع أو خفض صوت جاهز", "Ready volume change",
                    "volume", {"percent": percent},
                    "صوت وسائط", f"volume {percent} مستوى صوت")
    for fmt in ("mp4", "mkv", "mov"):
        slug = f"video-mute-{fmt}"
        _media_tool(tools, slug, f"كتم مقطع بصيغة {fmt.upper()}",
                    f"Mute video as {fmt.upper()}",
                    "إزالة الصوت مع بقاء الصورة", "Remove audio keeping picture",
                    "mute", {"fmt": fmt}, "صوت وسائط", f"mute video {fmt} كتم مقطع")
    for width in (240, 320, 480, 640, 800):
        for fps in (8, 12, 15, 24):
            slug = f"gif-w{width}-fps{fps}"
            _media_tool(tools, slug, f"صورة متحركة بعرض {width} وإطارات {fps}",
                        f"GIF width {width} fps {fps}",
                        "جزء قصير بصيغة متحركة جاهزة", "Short clip as a ready GIF",
                        "gif", {"width": width, "fps": fps, "duration": 4},
                        "صور متحركة", f"gif {width} {fps} صورة متحركة")
    for duration in (2, 3, 5, 8, 10, 15):
        slug = f"gif-duration-{duration}"
        _media_tool(tools, slug, f"صورة متحركة لمدة {duration} ثانية",
                    f"GIF duration {duration} seconds",
                    "صورة متحركة بمدة جاهزة", "GIF with a ready duration",
                    "gif", {"width": 480, "fps": 12, "duration": duration},
                    "صور متحركة", f"gif duration {duration} صورة متحركة مدة")
    for every in (1, 2, 3, 5, 10, 15, 30, 60):
        for fmt in ("jpg", "png"):
            slug = f"frames-every-{every}-{fmt}"
            _media_tool(tools, slug, f"لقطة كل {every} ثانية بصيغة {fmt.upper()}",
                        f"Frame every {every} seconds as {fmt.upper()}",
                        "استخراج لقطات منتظمة جاهز", "Extract regular frames",
                        "frames", {"every": every, "fmt": fmt},
                        "لقطات مقاطع", f"extract frames {every} لقطات مقطع")
    for at in (0, 1, 2, 3, 5, 10, 20, 30, 60):
        slug = f"frame-at-{at}"
        _media_tool(tools, slug, f"لقطة عند ثانية {at}", f"Frame at second {at}",
                    "صورة واحدة من لحظة جاهزة", "One image from a ready moment",
                    "frame_at", {"at": at}, "لقطات مقاطع", f"frame at {at} لقطة ثانية")
    for start, duration in [(0, 5), (0, 10), (0, 15), (0, 30), (0, 60),
                            (5, 10), (10, 10), (10, 30), (30, 30), (60, 60)]:
        slug = f"trim-{start}-{duration}"
        _media_tool(tools, slug, f"قص مقطع من {start} لمدة {duration} ثانية",
                    f"Trim video from {start} for {duration} seconds",
                    "قص جاهز البداية والمدة", "Ready trim start and duration",
                    "trim", {"start": start, "duration": duration, "fmt": "mp4"},
                    "قص وسائط", f"trim video {start} {duration} قص مقطع")
        slug = f"audio-trim-{start}-{duration}"
        _media_tool(tools, slug, f"قص صوت من {start} لمدة {duration} ثانية",
                    f"Trim audio from {start} for {duration} seconds",
                    "قص صوتي جاهز البداية والمدة", "Ready audio trim",
                    "trim", {"start": start, "duration": duration, "fmt": "mp3"},
                    "قص وسائط", f"trim audio {start} {duration} قص صوت", filt=AUD_FILT)
    for fmt in ("mp3", "wav", "m4a"):
        slug = f"normalize-{fmt}"
        _media_tool(tools, slug, f"توازن صوت بصيغة {fmt.upper()}",
                    f"Normalize audio as {fmt.upper()}",
                    "ضبط مستوى صوت موحد", "Even out loudness",
                    "normalize", {"fmt": fmt}, "صوت وسائط",
                    f"normalize audio {fmt} توازن صوت", filt=AUD_FILT)
    _media_tool(tools, "video-reverse", "عكس مقطع", "Reverse video",
                "تشغيل المقطع والصوت بالعكس", "Play video and audio backwards",
                "reverse", {"fmt": "mp4"}, "مؤثرات مقاطع", "reverse video عكس مقطع")
    for angle in (90, 180, 270):
        slug = f"video-rotate-{angle}"
        _media_tool(tools, slug, f"تدوير مقطع {angle} درجة",
                    f"Rotate video {angle} degrees",
                    "إصلاح اتجاه مقطع جاهز", "Fix video orientation",
                    "rotate_video", {"angle": angle, "fmt": "mp4"},
                    "مؤثرات مقاطع", f"rotate video {angle} تدوير مقطع")
    for rw, rh in [(16, 9), (9, 16), (1, 1), (4, 3), (3, 4), (21, 9)]:
        slug = f"video-crop-{rw}x{rh}"
        _media_tool(tools, slug, f"قص مقطع بنسبة {rw} إلى {rh}",
                    f"Crop video {rw}:{rh}",
                    "قص نسبي جاهز للمنصات", "Ready ratio crop for platforms",
                    "crop_aspect", {"ratio_w": rw, "ratio_h": rh, "fmt": "mp4"},
                    "قص وسائط", f"crop video {rw}:{rh} قص مقطع نسبة")
    for where, where_ar, where_en in [("in", "دخول", "in"), ("out", "خروج", "out")]:
        for duration in (0.5, 1, 2, 3):
            slug = f"fade-{where}-{duration}"
            _media_tool(tools, slug, f"تلاشي {where_ar} لمدة {duration} ثانية",
                        f"Fade {where_en} {duration} seconds",
                        "تلاشي صورة وصوت جاهز", "Ready picture and audio fade",
                        "fade", {"where": where, "duration": duration, "start": 3, "fmt": "mp4"},
                        "مؤثرات مقاطع", f"fade {where} تلاشي مقطع")
    for factor in (0.7, 0.85, 1.15, 1.3, 1.5):
        slug = f"audio-pitch-{factor}"
        _media_tool(tools, slug, f"طبقة صوت بمعامل {factor}",
                    f"Audio pitch factor {factor}",
                    "رفع أو خفض طبقة الصوت", "Raise or lower voice pitch",
                    "pitch", {"factor": factor, "fmt": "mp3"},
                    "مؤثرات صوت", f"pitch {factor} طبقة صوت", filt=AUD_FILT)
    for gain in (-12, -6, 3, 6, 10, 15):
        slug = f"audio-bass-{gain}"
        _media_tool(tools, slug, f"جهير صوت بمقدار {gain}",
                    f"Bass gain {gain}", "ضبط الجهير جاهز", "Ready bass adjustment",
                    "bass", {"gain": gain, "fmt": "mp3"},
                    "مؤثرات صوت", f"bass {gain} جهير صوت", filt=AUD_FILT)
        slug = f"audio-treble-{gain}"
        _media_tool(tools, slug, f"حدة صوت بمقدار {gain}",
                    f"Treble gain {gain}", "ضبط الحدة جاهز", "Ready treble adjustment",
                    "treble", {"gain": gain, "fmt": "mp3"},
                    "مؤثرات صوت", f"treble {gain} حدة صوت", filt=AUD_FILT)
    for kind, title_ar, title_en, filt in [
            ("echo", "صدى صوت", "Audio echo", AUD_FILT),
            ("denoise_audio", "إزالة ضجيج صوت", "Audio denoise", AUD_FILT),
            ("silence_remove", "حذف صمت بداية صوت", "Remove leading silence", AUD_FILT),
            ("grayscale_video", "مقطع رمادي", "Grayscale video", VID_FILT),
            ("sharpen_video", "حدة مقطع", "Sharpen video", VID_FILT),
            ("waveform", "رسم موجة صوت", "Audio waveform image", AUD_FILT),
            ("spectrogram", "رسم طيف صوت", "Audio spectrogram", AUD_FILT)]:
        slug = f"media-{kind}"
        fmt = "mp3" if filt == AUD_FILT and kind not in ("waveform", "spectrogram") else \
            "png" if kind in ("waveform", "spectrogram") else "mp4"
        _media_tool(tools, slug, title_ar, title_en,
                    "مؤثر وسائط جاهز بضغطة", "Ready media effect in one click",
                    kind, {"fmt": fmt}, "مؤثرات وسائط", f"{kind} مؤثر وسائط", filt=filt)
    for radius in (4, 8, 16, 32):
        slug = f"video-blur-{radius}"
        _media_tool(tools, slug, f"تمويه مقطع بنصف قطر {radius}",
                    f"Blur video radius {radius}",
                    "تمويه جاهز لإخفاء التفاصيل", "Ready blur to hide details",
                    "blur_video", {"radius": radius, "fmt": "mp4"},
                    "مؤثرات مقاطع", f"blur video {radius} تمويه مقطع")
    for value, label_ar, label_en in [(-0.2, "تعتيم", "darken"), (-0.1, "تعتيم خفيف", "slight darken"),
                                      (0.1, "تفتيح خفيف", "slight brighten"),
                                      (0.2, "تفتيح", "brighten"), (0.35, "تفتيح قوي", "strong brighten")]:
        slug = f"video-brightness-{value}"
        _media_tool(tools, slug, f"{label_ar} مقطع", f"{label_en} video",
                    "ضبط سطوع مقطع جاهز", "Ready video brightness",
                    "brightness_video", {"value": value, "contrast": 1.05, "fmt": "mp4"},
                    "مؤثرات مقاطع", f"brightness video {value} سطوع مقطع")
    for cols, rows in [(2, 2), (3, 3), (4, 3), (5, 4)]:
        slug = f"video-thumbs-{cols}x{rows}"
        _media_tool(tools, slug, f"شبكة لقطات مقطع {cols} في {rows}",
                    f"Video thumbnail grid {cols}x{rows}",
                    "معاينة مصغرة للمقطع في صورة", "Video preview sheet in one image",
                    "thumbnail_grid", {"cols": cols, "rows": rows, "every": 2},
                    "لقطات مقاطع", f"thumbnail grid شبكة لقطات")
    _media_tool(tools, "video-replace-audio-ready", "استبدال صوت مقطع جاهز",
                "Replace video audio",
                "تركيب صوت جديد على مقطعك", "Put new audio on your video",
                "replace_audio", {}, "صوت وسائط", "replace audio استبدال صوت",
                extra_file=True)
    for fmt in ("mp4", "mkv", "webm"):
        slug = f"video-merge-{fmt}"
        def run(files, out_dir, f=fmt, s=slug):
            return preset.media_merge_preset(files, out_dir, fmt=f, slug=s)
        run.media_spec = ("merge", {"fmt": fmt})
        _add(tools, slug, f"دمج مقاطع بصيغة {fmt.upper()}",
             f"Merge videos as {fmt.upper()}", CAT_MEDIA,
             "جمع مقاطع متتالية في ملف واحد", "Join clips into one file",
             run, [FS(filt=VID_FILT)], "دمج مقاطع", f"merge video {fmt} دمج مقاطع")

def _build_downloads(tools):
    from . import download_tools as dl
    for quality in ("best", "2160p", "1440p", "1080p", "720p", "480p", "360p", "240p"):
        for fmt in ("mp4", "mkv", "webm"):
            slug = f"download-video-{quality}-{fmt}"
            def run(url, out_dir, q=quality, f=fmt):
                return dl.download(url, out_dir, quality=q, fmt=f)
            _add(tools, slug,
                 f"تحميل مقطع بجودة {quality} بصيغة {fmt.upper()}",
                 f"Download video {quality} as {fmt.upper()}",
                 CAT_DL, "تحميل جاهز الجودة والصيغة للروابط العامة فقط",
                 "Ready quality and format download for public links only",
                 run, [T("url", "الصق الرابط", "", label_en="Paste link")],
                 "تحميل مقاطع", f"download video {quality} {fmt} تحميل مقطع",
                 needs_net=True, note="للروابط العامة فقط ودون تجاوز حماية أو اشتراكات")
    for fmt in ("mp3", "m4a", "wav"):
        for quality in ("320", "256", "192", "128", "96"):
            slug = f"download-audio-{fmt}-{quality}"
            def run(url, out_dir, f=fmt, q=quality):
                return dl.download_audio(url, out_dir, fmt=f, quality=q)
            _add(tools, slug,
                 f"تحميل صوت {fmt.upper()} بجودة {quality}",
                 f"Download audio {fmt.upper()} quality {quality}",
                 CAT_DL, "استخراج صوت الرابط مباشرة بجودة جاهزة",
                 "Download link audio at ready quality",
                 run, [T("url", "الصق الرابط", "", label_en="Paste link")],
                 "تحميل صوت", f"download audio {fmt} {quality} تحميل صوت",
                 needs_net=True, note="للروابط العامة فقط ودون تجاوز حماية أو اشتراكات")
    for extra, label_ar, label_en, kwargs in [
            ("subs", "مع ترجمة", "with subtitles", {"subtitles": True}),
            ("thumb", "مع صورة مصغرة", "with thumbnail", {"thumbnail": True}),
            ("both", "مع ترجمة ومصغرة", "with subtitles and thumbnail",
             {"subtitles": True, "thumbnail": True}),
            ("playlist", "قائمة كاملة", "full playlist", {"playlist": True})]:
        slug = f"download-video-{extra}"
        def run(url, out_dir, kw=kwargs):
            return dl.download(url, out_dir, quality="best", fmt="mp4", **kw)
        _add(tools, slug, f"تحميل مقطع {label_ar}", f"Download video {label_en}",
             CAT_DL, "تحميل جاهز بخيارات إضافية محددة",
             "Download with fixed extra options",
             run, [T("url", "الصق الرابط", "", label_en="Paste link")],
             "تحميل مقاطع", f"download video {extra} تحميل مقطع ترجمة",
             needs_net=True, note="للروابط العامة فقط ودون تجاوز حماية أو اشتراكات")

def _build_templates_recipes(tools):
    for key, (title_ar, title_en, sections) in preset.TEMPLATES.items():
        for fmt, fmt_ar, fmt_en in [("docx", "وورد", "Word"), ("pdf", "مستند محمول", "PDF"),
                                    ("txt", "نص عادي", "plain text"),
                                    ("md", "نص منسق خفيف", "Markdown"),
                                    ("html", "صفحة ويب", "web page")]:
            slug = f"template-{key}-{fmt}"
            def run(text, out_dir, k=key, f=fmt, s=slug):
                return preset.template_tool(k, f, text, out_dir, slug=s)
            _add(tools, slug, f"قالب {title_ar} بصيغة {fmt_ar}",
                 f"{title_en} template as {fmt_en}", CAT_TPL,
                 "قالب جاهز للجامعة والشغل يعبأ مباشرة",
                 "Ready template for study and work, fill it in directly",
                 run, [T("text", "عنوان اختياري", "", label_en="Optional title")],
                 "قوالب جاهزة", f"template {key} {fmt} قالب {title_ar}")
    recipes = [
        ("images_pdf_compress", "صور إلى مستند مضغوط", "Images to compressed document", IMG_FILT),
        ("images_resize_zip", "تصغير صور ثم أرشفة", "Resize images then archive", IMG_FILT),
        ("images_convert_pdf", "تحويل صور ثم مستند", "Convert images then document", IMG_FILT),
        ("pdf_merge_number", "دمج مستندات وترقيمها", "Merge and number documents", PDF_FILT),
        ("pdf_merge_compress", "دمج مستندات وضغطها", "Merge and compress documents", PDF_FILT),
        ("pdf_merge_watermark", "دمج مستندات وعلامة مائية", "Merge with watermark", PDF_FILT),
        ("pdf_images_zip", "مستند إلى صور مؤرشفة", "Document to archived images", PDF_FILT),
        ("pdf_text_zip", "نص مستند مؤرشف", "Archived document text", PDF_FILT),
        ("files_zip_hash", "أرشفة ملفات مع بصمة", "Archive files with hash", ""),
        ("images_filter_pdf", "تحسين صور ثم مستند", "Enhance images then document", IMG_FILT),
        ("images_clean_pdf_compress", "تنظيف صور ومستند مضغوط", "Clean images compressed document", IMG_FILT),
        ("text_clean_pdf", "تنظيف نص إلى مستند", "Clean text to document", DOC_FILT),
        ("doc_convert_zip", "تحويل مستند وأرشفته", "Convert and archive document", DOC_FILT),
    ]
    if ffmpeg_available():
        recipes += [
            ("video_compress_audio", "ضغط مقطع واستخراج صوته", "Compress video and extract audio", VID_FILT),
            ("video_gif_frames", "صورة متحركة ولقطات مقطع", "GIF and frames from video", VID_FILT),
            ("audio_normalize_convert", "توازن صوت وتحويله", "Normalize and convert audio", AUD_FILT),
        ]
    for kind, title_ar, title_en, filt in recipes:
        slug = f"recipe-{kind}"
        def run(files, out_dir, k=kind, s=slug):
            return preset.recipe_tool(k, files, out_dir, slug=s)
        _add(tools, slug, f"وصفة {title_ar}", f"Recipe {title_en}", CAT_TPL,
             "وصفة مركبة من خطوتين أو ثلاث تنفذ كاملة بضغطة",
             "Two or three step recipe executed fully in one click",
             run, [FS(filt=filt)], "وصفات مركبة", f"recipe {kind} وصفة مركبة")

AI_TEXT_SAMPLE = ("التعلم العميق هو فرع من الذكاء الاصطناعي يعتمد على الشبكات العصبية. "
                  "الشبكة العصبية هي نموذج حسابي مستوحى من الدماغ البشري. "
                  "تستخدم النماذج الحديثة في الترجمة والتعرف على الصور وتلخيص النصوص. "
                  "كلما زادت البيانات تحسنت دقة النموذج غالبًا. "
                  "التدريب هو عملية ضبط أوزان الشبكة لتقليل الخطأ. "
                  "التقييم يقيس أداء النموذج على بيانات لم يرها من قبل.")

def _build_ai(tools):
    def status_run(out_dir):
        return ai.ene_status_tool(out_dir, slug="ai-status")
    _add(tools, "ai_status", "ENE مدمج يعمل الآن", "ENE built-in, working now",
         CAT_AI, "ذكاء ENE مدمج داخل التطبيق ويعمل فورًا",
         "ENE intelligence is built into the app and works instantly, zero setup",
         status_run, [], "ذكاء مدمج", "ai status ene built-in حالة ذكاء مدمج يعمل")
    for lang, lang_ar, lang_en in [("ar", "بالعربية", "Arabic"), ("en", "بالإنجليزية", "English")]:
        slug = f"ai-guide-{lang}"
        def run(out_dir, lg=lang, s=slug):
            return ai.ene_guide(out_dir, lang=lg, slug=s)
        _add(tools, slug, f"دليل ذكاء ENE المدمج {lang_ar}",
             f"Built-in ENE guide in {lang_en}", CAT_AI,
             "وش يقدر ENE المدمج يسوي لك فورًا دون إعداد",
             "What built-in ENE can do for you instantly, no download or setup",
             run, [], "ذكاء مدمج", "ai guide ene built-in دليل ذكاء مدمج")
    # أدوات نص مدمجة بإعدادات جاهزة، للنص المكتوب وللملف
    variants = []
    for ratio in (0.1, 0.2, 0.3, 0.5, 0.7):
        variants.append(("summarize", f"تلخيص بنسبة {int(ratio * 100)} بالمئة",
                         f"Summarize to {int(ratio * 100)} percent",
                         {"ratio": ratio, "count": 12}, f"ratio{int(ratio * 100)}"))
    for count in (3, 5, 7, 10, 15, 20):
        variants.append(("key_points", f"أهم {count} نقطة", f"Top {count} key points",
                         {"count": count}, f"n{count}"))
        variants.append(("keywords", f"أهم {count} كلمة مفتاحية", f"Top {count} keywords",
                         {"count": count}, f"n{count}"))
        variants.append(("outline", f"مخطط من {count} محور", f"Outline of {count} parts",
                         {"count": count}, f"n{count}"))
    for kind, kind_ar, kind_en in [("quiz_cloze", "أسئلة إكمال فراغ", "Fill in blank quiz"),
                                   ("quiz_mcq", "أسئلة اختيار من متعدد", "Multiple choice quiz"),
                                   ("quiz_true_false", "أسئلة صح وخطأ", "True false quiz"),
                                   ("flashcards", "بطاقات مراجعة", "Flashcards")]:
        for count in (5, 8, 10, 15, 20):
            variants.append((kind, f"{kind_ar} بعدد {count}", f"{kind_en} count {count}",
                             {"count": count}, f"n{count}"))
    for kind, title_ar, title_en in [
            ("definitions", "استخراج التعاريف", "Extract definitions"),
            ("simplify", "شرح مبسط نقطة نقطة", "Simple explanation"),
            ("classify", "تصنيف المحتوى بالمعنى", "Classify content by meaning"),
            ("smart_title", "عنوان ذكي مقترح", "Smart title suggestion"),
            ("study_notes", "مذكرة مذاكرة كاملة", "Complete study notes")]:
        variants.append((kind, title_ar, title_en, {"count": 7}, "ready"))
    for kind, title_ar, title_en, kwargs, suffix in variants:
        slug = f"ai-{kind}-text-{suffix}"
        def run_text(text, out_dir, k=kind, kw=kwargs, s=slug):
            return ai.ai_text_tool(k, text, out_dir, slug=s, **kw)
        _add(tools, slug, f"{title_ar} من نص", f"{title_en} from text", CAT_AI,
             "يعمل مدمجًا داخل التطبيق دون إنترنت",
             "Runs built-in inside the app, no internet",
             run_text, [ML("text", "النص", AI_TEXT_SAMPLE, label_en="Text")],
             "ذكاء مدمج", f"ai {kind} ene ذكاء تلخيص أسئلة")
        slug = f"ai-{kind}-file-{suffix}"
        def run_file(file, out_dir, k=kind, kw=kwargs, s=slug):
            return ai.ai_file_tool(k, file, out_dir, slug=s, **kw)
        _add(tools, slug, f"{title_ar} من ملف", f"{title_en} from file", CAT_AI,
             "يقرأ المستند ويعمل مدمجًا على جهازك",
             "Reads the document and runs built-in on your device",
             run_file, [F(filt=DOC_FILT)], "ذكاء مدمج",
             f"ai {kind} file ene ذكاء مستند")
    # أسماء ثابتة يعتمد عليها موجه ENE
    fixed = [("ai_summarize_file", "summarize", "لخص ملفًا", "Summarize a file"),
             ("ai_key_points_file", "key_points", "نقاط ملف الرئيسية", "File key points"),
             ("ai_definitions_file", "definitions", "تعاريف ملف", "File definitions"),
             ("ai_quiz_file", "quiz_mcq", "أسئلة من ملف", "Quiz from file"),
             ("ai_simplify_file", "simplify", "اشرح ملفًا ببساطة", "Explain file simply")]
    for tool_id, kind, title_ar, title_en in fixed:
        def run(file, out_dir, k=kind, s=tool_id):
            return ai.ai_file_tool(k, file, out_dir, slug=s, count=8, ratio=0.3)
        _add(tools, tool_id, title_ar, title_en, CAT_AI,
             "أداة ENE الأساسية لهذا الطلب، تعمل مدمجة على جهازك",
             "Core ENE tool for this request, built-in on your device",
             run, [F(filt=DOC_FILT)], "ذكاء مدمج", f"ai {kind} ene ذكاء")
    def organize_run(text, out_dir):
        return ai.ai_text_tool("organize_ocr", text, out_dir, slug="ai-organize-ocr")
    _add(tools, "ai_organize_ocr_text", "تنظيم نص مقروء من صورة",
         "Organize text read from an image", CAT_AI,
         "ترتيب نص التعرف الضوئي بعناوين وفقرات نظيفة",
         "Clean OCR text into headings and paragraphs",
         organize_run, [ML("text", "النص المقروء", "", label_en="Read text")],
         "ذكاء مدمج", "ai ocr organize نص صورة تنظيم")
    def chat_file_run(text, file, out_dir):
        return ai.ai_chat_about_file(text, file, out_dir, slug="ai-chat-file")
    _add(tools, "ai_chat_file", "اسأل ENE عن ملفك", "Ask ENE about your file",
         CAT_AI, "إجابة ENE المدمجة من داخل نص ملفك نفسه فورًا",
         "Built-in ENE answer from inside your file text, instantly",
         chat_file_run,
         [ML("text", "سؤالك عن الملف", "ما أهم ما في هذا الملف؟", label_en="Your question"),
          F(filt=DOC_FILT)],
         "ذكاء مدمج", "ai chat file ask ene سؤال ملف محادثة")
    for top in (5, 10, 20, 30):
        slug = f"ai-semantic-search-{top}"
        def run(folder, text, out_dir, n=top, s=slug):
            return ai.semantic_search(folder, text, out_dir, slug=s, top=n)
        _add(tools, slug, f"بحث دلالي في مكتبتك بعدد {top} نتيجة",
             f"Semantic search top {top}", CAT_AI,
             "بحث بالمعنى داخل مستندات مجلدك محليًا",
             "Search by meaning inside your folder documents locally",
             run, [DIR(), T("text", "عبارة البحث بالمعنى", "الذكاء الاصطناعي",
                            label_en="Meaning search phrase")],
             "ذكاء مدمج", "ai semantic search بحث دلالي مكتبة")
    for threshold in (0.5, 0.65, 0.75, 0.85, 0.95):
        slug = f"ai-meaning-dupes-{threshold}"
        def run(folder, out_dir, t=threshold, s=slug):
            return ai.meaning_duplicates(folder, out_dir, slug=s, threshold=t)
        _add(tools, slug, f"كشف مكررات بالمعنى فوق {threshold}",
             f"Meaning duplicates above {threshold}", CAT_AI,
             "ملفات متشابهة المحتوى ولو اختلفت أسماؤها",
             "Similar content files even with different names",
             run, [DIR()], "ذكاء مدمج", "ai duplicates meaning مكررات معنى")
    def rename_run(files, out_dir):
        return ai.smart_rename_ai(files, out_dir, slug="ai-smart-names")
    _add(tools, "ai_smart_rename", "تسمية ذكية حسب المحتوى",
         "Smart naming by content", CAT_AI,
         "أسماء مقترحة من معنى كل ملف ونسخ بها دون مس الأصل",
         "Names suggested from each file meaning, copied safely",
         rename_run, [FS(filt=DOC_FILT)], "ذكاء مدمج",
         "ai smart rename تسمية ذكية محتوى")
    def classify_run(folder, out_dir):
        return ai.smart_classify_folder(folder, out_dir, slug="مصنف-ذكيًا")
    _add(tools, "ai_classify_folder", "تصنيف وتنظيم مجلد بالمعنى",
         "Classify and organize folder by meaning", CAT_AI,
         "فرز نسخ آمن حسب موضوع كل ملف",
         "Safe copy sorting by each file topic",
         classify_run, [DIR()], "ذكاء مدمج",
         "ai classify organize folder تصنيف تنظيم معنى")
    # كتابة ENE المدمجة: تعمل فورًا عند أول فتح دون أي إعداد
    for tone_idx, tone in enumerate(("رسمية", "ودودة", "مختصرة", "مفصلة", "تسويقية", "أكاديمية", "بسيطة", "احترافية")):
        slug = f"ai-rewrite-{tone_idx}"
        def run(text, out_dir, t=tone, s=slug):
            return ai.builtin_tool("rewrite", text, out_dir, slug=s, tone=t)
        _add(tools, slug, f"إعادة صياغة {tone} مدمجة",
             f"Built-in {tone} rewrite", CAT_AI,
             "صياغة ENE المدمجة بقواعد لغوية تعمل فورًا على جهازك",
             "Built-in ENE rewriting with language rules, instant on your device",
             run, [ML("text", "النص", "ابي أكتب طلب رسمي عشان الموضوع مهم جدا", label_en="Text")],
             "ذكاء مدمج", "ai rewrite ene صياغة مدمجة")
    builtin_fixed = [
        ("ai_rewrite", "rewrite", "إعادة صياغة مدمجة", "Built-in rewrite"),
        ("ai_correct", "correct", "تصحيح لغوي مدمج", "Built-in language correction"),
        ("ai_explain_simple_model", "explain_simple", "شرح بسيط مدمج", "Built-in simple explanation"),
        ("ai_explain_deep_model", "explain_deep", "شرح مفصل مدمج", "Built-in detailed explanation"),
        ("ai_summarize_model", "summarize_model", "تلخيص منظم مدمج", "Built-in structured summary"),
        ("ai_chat_model", "chat", "محادثة مع ENE", "Chat with ENE"),
        ("ai_email_draft", "email_draft", "صياغة بريد مدمجة", "Built-in email drafting"),
        ("ai_title_ideas", "title_ideas", "أفكار عناوين مدمجة", "Built-in title ideas"),
        ("ai_continue_writing", "continue_writing", "إكمال كتابة مدمج", "Built-in writing continuation"),
    ]
    for tool_id, kind, title_ar, title_en in builtin_fixed:
        def run(text, out_dir, k=kind, s=tool_id):
            return ai.builtin_tool(k, text, out_dir, slug=s)
        desc_ar, desc_en = {
            "rewrite": ("إعادة صياغة نصك بأسلوب أنظف مع الحفاظ على المعنى",
                        "Rewrite your text more cleanly, keeping the meaning"),
            "correct": ("تصحيح الإملاء والترقيم والمسافات في نصك",
                        "Fix spelling, punctuation, and spacing in your text"),
            "explain_simple": ("شرح أي نص نقطة نقطة بلغة بسيطة",
                               "Explain any text point by point in simple language"),
            "explain_deep": ("شرح منظم بالخلاصة والنقاط والمصطلحات والأسئلة",
                             "Structured explanation with summary, points, terms, questions"),
            "summarize_model": ("ملخص منظم مع النقاط الرئيسية من نصك",
                                "Structured summary with key points from your text"),
            "chat": ("اطلب من ENE بلغة طبيعية فينفذ أو يوجهك",
                     "Ask ENE in natural language and it does it or guides you"),
            "email_draft": ("تحويل نقاطك إلى بريد مهني جاهز للإرسال",
                            "Turn your notes into a professional ready email"),
            "title_ideas": ("عشرة عناوين مقترحة من محتوى نصك",
                            "Ten title ideas from your content"),
            "continue_writing": ("إكمال مقترح لنصك مبني على كلماته ونقاطه",
                                 "Suggested continuation built from your words and points"),
        }[kind]
        _add(tools, tool_id, title_ar, title_en, CAT_AI, desc_ar, desc_en,
             run, [ML("text", "النص أو الطلب", AI_TEXT_SAMPLE, label_en="Text or request")],
             "ذكاء مدمج", f"ai builtin {kind} ene ذكاء مدمج")
    # موجه الطلبات: اكتب وش تبي وENE ينفذ
    def ask_run(text, files, out_dir):
        assistant = ai.ENEAssistant()
        outcome = assistant.handle(text, files=files, out_dir=out_dir, confirm=False)
        if outcome["needs_confirm"]:
            raise ValueError(outcome["reply"])
        if outcome["result"] is None:
            raise ValueError(outcome["reply"])
        result_obj = outcome["result"]
        result_obj["message"] = outcome["reply"]
        return result_obj
    _add(tools, "ai_ask_ene", "اطلب من ENE وينفذ لك", "Ask ENE and it does it",
         CAT_AI, "اكتب طلبك بلغة طبيعية عربية أو إنجليزية وأرفق ملفًا، وENE يخطط وينفذ",
         "Type your request in Arabic or English, attach a file, ENE plans and executes",
         ask_run,
         [ML("text", "وش تبي ENE يسوي لك؟", "اضغط هذا المستند", label_en="What should ENE do?"),
          FS()],
         "موجه ENE", "ai ask ene assistant request اطلب ذكاء نفذ")
