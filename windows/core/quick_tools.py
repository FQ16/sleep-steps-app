# -*- coding: utf-8 -*-
"""أدوات سريعة: رموز وكلمات مرور ووحدات وألوان وتواريخ ومعلومات جهاز."""
import os, secrets, string, json, datetime, platform, shutil, uuid, colorsys, hashlib
from pathlib import Path
from .common import out_path, result, human_size

def make_qr(text, out_dir, size=12, dark="#000000", light="#ffffff"):
    if not str(text).strip():
        raise ValueError("اكتب النص أو الرابط")
    import qrcode
    qr = qrcode.QRCode(box_size=int(size), border=3)
    qr.add_data(text); qr.make(fit=True)
    img = qr.make_image(fill_color=dark, back_color=light)
    p = out_path(out_dir, "رمز-سريع.png"); img.save(str(p))
    return result([p], "تم إنشاء الرمز")

def make_barcode(text, out_dir):
    if not str(text).strip():
        raise ValueError("اكتب الرقم أو النص")
    import barcode
    from barcode.writer import ImageWriter
    code = barcode.get("code128", str(text), writer=ImageWriter())
    p = out_path(out_dir, "باركود.png")
    code.save(str(p.with_suffix("")))
    return result([p], "تم إنشاء الباركود")

def password_gen(out_dir, length=16, count=5, symbols=True, digits=True, upper=True):
    alphabet = string.ascii_lowercase
    if upper:
        alphabet += string.ascii_uppercase
    if digits:
        alphabet += string.digits
    if symbols:
        alphabet += "!@#$%^&*()-_=+"
    passwords = ["".join(secrets.choice(alphabet) for _ in range(int(length)))
                 for _ in range(int(count))]
    p = out_path(out_dir, "كلمات-مرور.txt")
    p.write_text("\n".join(passwords), encoding="utf-8")
    return result([p], "\n".join(passwords))

WORDS = ("شمس قمر نجم بحر نهر جبل صحراء وادي نخلة تمر قهوة سيف درع حصان صقر غيمة مطر "
         "رمل حجر باب مفتاح كتاب قلم ورق نور ظل ريح موج شاطئ جزيرة مدينة قرية طريق جسر "
         "حديقة زهرة شجرة ثمرة عسل لبن خبز ملح سكر ذهب فضة نحاس حديد خشب زجاج").split()

def passphrase_gen(out_dir, words=4, count=5, separator="-"):
    phrases = [separator.join(secrets.choice(WORDS) for _ in range(int(words)))
               + separator + str(secrets.randbelow(90) + 10) for _ in range(int(count))]
    p = out_path(out_dir, "عبارات-مرور.txt")
    p.write_text("\n".join(phrases), encoding="utf-8")
    return result([p], "\n".join(phrases))

def secure_note_save(title, body, password, notes_dir):
    if not password:
        raise ValueError("اكتب كلمة مرور للملاحظات")
    Path(notes_dir).mkdir(parents=True, exist_ok=True)
    tmp = Path(notes_dir) / "ملاحظة-مؤقتة.txt"
    tmp.write_text(f"{title}\n\n{body}", encoding="utf-8")
    from .file_tools import encrypt_file
    r = encrypt_file(str(tmp), notes_dir, password)
    tmp.unlink(missing_ok=True)
    return r

def secure_note_open(file, out_dir, password):
    from .file_tools import decrypt_file
    return decrypt_file(file, out_dir, password)

UNITS = {
    "length": {"متر": 1, "كيلومتر": 1000, "سنتيمتر": 0.01, "مليمتر": 0.001,
               "ميل": 1609.344, "ياردة": 0.9144, "قدم": 0.3048, "بوصة": 0.0254},
    "weight": {"كيلوجرام": 1, "جرام": 0.001, "طن": 1000, "رطل": 0.453592, "أوقية": 0.0283495},
    "data": {"بايت": 1, "كيلوبايت": 1024, "ميجابايت": 1024**2, "جيجابايت": 1024**3, "تيرابايت": 1024**4},
    "speed": {"كيلومتر-ساعة": 1, "ميل-ساعة": 1.609344, "متر-ثانية": 3.6, "عقدة": 1.852},
    "time": {"ثانية": 1, "دقيقة": 60, "ساعة": 3600, "يوم": 86400, "أسبوع": 604800},
    "area": {"متر-مربع": 1, "كيلومتر-مربع": 1e6, "هكتار": 1e4, "فدان": 4200.83},
}

def convert_unit(value, kind, from_unit, to_unit, out_dir):
    v = float(value)
    if kind == "temperature":
        if from_unit not in ("مئوية", "فهرنهايت", "كلفن") or to_unit not in ("مئوية", "فهرنهايت", "كلفن"):
            raise ValueError("الوحدات المتاحة: مئوية، فهرنهايت، كلفن")
        celsius = {"مئوية": v, "فهرنهايت": (v - 32) * 5 / 9, "كلفن": v - 273.15}[from_unit]
        out = {"مئوية": celsius, "فهرنهايت": celsius * 9 / 5 + 32, "كلفن": celsius + 273.15}[to_unit]
    else:
        table = UNITS[kind]
        if from_unit not in table or to_unit not in table:
            raise ValueError("الوحدات المتاحة: " + "، ".join(table.keys()))
        out = v * table[from_unit] / table[to_unit]
    msg = f"{v} {from_unit} تساوي {out:.6g} {to_unit}"
    p = out_path(out_dir, "تحويل-وحدات.txt"); p.write_text(msg, encoding="utf-8")
    return result([p], msg, {"value": out})

def storage_calc(files_count, size_mb, out_dir, daily=0):
    total = int(files_count) * float(size_mb)
    lines = [f"الحجم الكلي: {human_size(total * 1024 * 1024)}"]
    if daily:
        lines.append(f"يكفي لمدة {total / float(daily):.1f} يوم بمعدل الاستهلاك اليومي")
    p = out_path(out_dir, "حاسبة-تخزين.txt"); p.write_text("\n".join(lines), encoding="utf-8")
    return result([p], "\n".join(lines))

def download_time_calc(size_mb, speed_mbps, out_dir):
    seconds = float(size_mb) * 8 / float(speed_mbps)
    msg = f"وقت التحميل التقديري {seconds:.0f} ثانية أي {seconds/60:.1f} دقيقة"
    p = out_path(out_dir, "وقت-التحميل.txt"); p.write_text(msg, encoding="utf-8")
    return result([p], msg)

def device_info(out_dir):
    total, used, free = shutil.disk_usage(Path.home())
    lines = [f"النظام: {platform.system()} {platform.release()}",
             f"المعالج: {platform.processor() or platform.machine()}",
             f"الجهاز: {platform.node()}",
             f"قرص النظام الكلي: {human_size(total)}",
             f"المستخدم: {human_size(used)}", f"المتاح: {human_size(free)}"]
    try:
        import psutil
        lines.append(f"الذاكرة الكلية: {human_size(psutil.virtual_memory().total)}")
        lines.append(f"الذاكرة المتاحة: {human_size(psutil.virtual_memory().available)}")
        lines.append(f"أنوية المعالج: {psutil.cpu_count()}")
    except Exception:
        pass
    p = out_path(out_dir, "معلومات-الجهاز.txt"); p.write_text("\n".join(lines), encoding="utf-8")
    return result([p], "\n".join(lines))

def disk_info(folder, out_dir):
    target = folder or str(Path.home())
    total, used, free = shutil.disk_usage(target)
    msg = (f"الكلي {human_size(total)}\nالمستخدم {human_size(used)} "
           f"بنسبة {used/total*100:.0f} بالمئة\nالمتاح {human_size(free)}")
    p = out_path(out_dir, "معلومات-القرص.txt"); p.write_text(msg, encoding="utf-8")
    return result([p], msg)

def color_convert(value, out_dir):
    v = str(value).strip().lstrip("#")
    if len(v) == 3:
        v = "".join(c * 2 for c in v)
    if len(v) != 6:
        raise ValueError("اكتب لونًا سداسيًا صحيحًا")
    r, g, b = int(v[0:2], 16), int(v[2:4], 16), int(v[4:6], 16)
    h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
    msg = (f"السداسي: #{v.upper()}\nالأحمر والأخضر والأزرق: {r} و{g} و{b}\n"
           f"الدرجة والتشبع والإضاءة: {h*360:.0f} و{s*100:.0f} بالمئة و{l*100:.0f} بالمئة")
    from PIL import Image
    img = Image.new("RGB", (400, 240), (r, g, b))
    p = out_path(out_dir, "لون.png"); img.save(p)
    t = out_path(out_dir, "اللون.txt"); t.write_text(msg, encoding="utf-8")
    return result([p, t], msg)

def date_calc(birth, out_dir, target=""):
    b = datetime.date.fromisoformat(str(birth))
    t = datetime.date.fromisoformat(str(target)) if target else datetime.date.today()
    days = (t - b).days
    years = days // 365; months = (days % 365) // 30
    msg = (f"الفرق {days} يوم\nتقريبًا {years} سنة و{months} شهر\n"
           f"يوم البداية: {b.strftime('%A')}\nيوم النهاية: {t.strftime('%A')}")
    p = out_path(out_dir, "حساب-التاريخ.txt"); p.write_text(msg, encoding="utf-8")
    return result([p], msg)

def hash_text(text, out_dir, algo="sha256"):
    digest = hashlib.new(algo, str(text).encode()).hexdigest()
    p = out_path(out_dir, "بصمة-نص.txt"); p.write_text(digest, encoding="utf-8")
    return result([p], digest)

def make_uuid(out_dir, count=5):
    ids = [str(uuid.uuid4()) for _ in range(int(count))]
    p = out_path(out_dir, "معرفات.txt"); p.write_text("\n".join(ids), encoding="utf-8")
    return result([p], "\n".join(ids))

def random_numbers(out_dir, low=1, high=100, count=10):
    nums = [str(secrets.randbelow(int(high) - int(low) + 1) + int(low)) for _ in range(int(count))]
    p = out_path(out_dir, "أرقام-عشوائية.txt"); p.write_text("\n".join(nums), encoding="utf-8")
    return result([p], "، ".join(nums))

def timer_plan(minutes, out_dir):
    end = datetime.datetime.now() + datetime.timedelta(minutes=float(minutes))
    msg = f"ينتهي المؤقت عند {end:%H:%M:%S}"
    p = out_path(out_dir, "مؤقت.txt"); p.write_text(msg, encoding="utf-8")
    return result([p], msg)
