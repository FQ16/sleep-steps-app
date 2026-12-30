# -*- coding: utf-8 -*-
"""اسم بديل لوحدة app، يُحمّل كسولًا حتى لا تُستورد الواجهة إلا عند الحاجة."""
import importlib as _importlib
import sys as _sys
from pathlib import Path as _Path

_root = str(_Path(__file__).resolve().parent)
if _root not in _sys.path:
    _sys.path.insert(0, _root)


def __getattr__(name):
    return getattr(_importlib.import_module("app"), name)
