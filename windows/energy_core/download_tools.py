# -*- coding: utf-8 -*-
"""تمرير إلى core.download_tools حتى يعمل الاستيراد بالاسمين."""
import sys as _sys
from pathlib import Path as _Path

_root = str(_Path(__file__).resolve().parent.parent)
if _root not in _sys.path:
    _sys.path.insert(0, _root)

from core import download_tools as _module  # noqa: E402

_sys.modules[__name__] = _module
