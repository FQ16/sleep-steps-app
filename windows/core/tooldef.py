# -*- coding: utf-8 -*-
"""تعريف الأداة ومعلماتها: عقد واحد بين السجل والواجهة والاختبارات."""
from dataclasses import dataclass, field

@dataclass
class Tool:
    id: str
    title: str
    category: str
    desc: str
    func: object
    params: list = field(default_factory=list)
    advanced: bool = False
    needs_net: bool = False
    note: str = ""
    tags: str = ""
    family: str = ""
    title_en: str = ""
    desc_en: str = ""
    destructive: bool = False

    def title_for(self, lang="ar"):
        return self.title_en if lang == "en" and self.title_en else self.title

    def desc_for(self, lang="ar"):
        return self.desc_en if lang == "en" and self.desc_en else self.desc

def P(name, label, kind="text", default="", choices=None, filt="", label_en=""):
    return {"name": name, "label": label, "kind": kind, "default": default,
            "choices": choices or [], "filter": filt, "label_en": label_en}

def F(name="file", label="اختر الملف", filt="", label_en="Choose file"):
    return P(name, label, "file", "", filt=filt, label_en=label_en)
def FS(name="files", label="اختر الملفات", filt="", label_en="Choose files"):
    return P(name, label, "files", [], filt=filt, label_en=label_en)
def DIR(name="folder", label="اختر المجلد", label_en="Choose folder"):
    return P(name, label, "dir", "", label_en=label_en)
def T(name, label, default="", label_en=""):
    return P(name, label, "text", default, label_en=label_en)
def ML(name, label, default="", label_en=""):
    return P(name, label, "multiline", default, label_en=label_en)
def I(name, label, default=1, label_en=""):
    return P(name, label, "int", default, label_en=label_en)
def FL(name, label, default=1.0, label_en=""):
    return P(name, label, "float", default, label_en=label_en)
def B(name, label, default=False, label_en=""):
    return P(name, label, "bool", default, label_en=label_en)
def PW(name="password", label="كلمة المرور", label_en="Password"):
    return P(name, label, "password", "", label_en=label_en)
def CH(name, label, choices, default=None, label_en=""):
    return P(name, label, "choice", default if default is not None else choices[0][0],
             choices, label_en=label_en)

CAT_ARCHIVE = "ضغط وفك الضغط"
CAT_PDF = "مستندات"
CAT_DL = "تحميل مقاطع"
CAT_IMG = "صور"
CAT_MEDIA = "صوت ومقاطع"
CAT_TEXT = "نصوص"
CAT_FILES = "ملفات"
CAT_QUICK = "أدوات سريعة"
CAT_TPL = "قوالب ووصفات"
CAT_CALC = "حاسبات ومحولات"
CAT_AI = "ذكاء ENE"
CATEGORIES = [CAT_AI, CAT_PDF, CAT_IMG, CAT_MEDIA, CAT_ARCHIVE, CAT_DL,
              CAT_TEXT, CAT_FILES, CAT_CALC, CAT_QUICK, CAT_TPL]
CATEGORY_EN = {
    CAT_AI: "ENE Intelligence", CAT_PDF: "Documents", CAT_IMG: "Images",
    CAT_MEDIA: "Audio and video", CAT_ARCHIVE: "Archive", CAT_DL: "Downloads",
    CAT_TEXT: "Text", CAT_FILES: "Files", CAT_CALC: "Calculators and converters",
    CAT_QUICK: "Quick tools", CAT_TPL: "Templates and recipes",
}
