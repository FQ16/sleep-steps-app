# -*- coding: utf-8 -*-
"""اسم بديل لحزمة core حتى تعمل الاستيرادات بأي من الاسمين.

بعض الاختبارات والأدوات تستورد energy_core وأخرى core؛ هذا الغلاف
يمرر كل وحدة فرعية إلى مقابلتها في core دون نسخ الكود.
"""
import importlib as _importlib
import sys as _sys
from pathlib import Path as _Path

_root = str(_Path(__file__).resolve().parent.parent)
if _root not in _sys.path:
    _sys.path.insert(0, _root)


def __getattr__(name):
    module = _importlib.import_module(f"core.{name}")
    _sys.modules[f"{__name__}.{name}"] = module
    return module
