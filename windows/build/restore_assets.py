# -*- coding: utf-8 -*-

# وحدة تحكم ويندوز قد تكون cp1252؛ إعادة ضبط الإخراج قبل أي طباعة.
import sys as _sys
for _stream in (_sys.stdout, _sys.stderr):
    try:
        if _stream is not None:
            _stream.reconfigure(encoding="utf-8", errors="replace")
    except Exception:
        pass
"""استعادة أصول ENERGY الثنائية من نسخها النصية المشفرة.

الدفع النصي عبر موصل GitHub لا يقبل الصور والخطوط الثنائية،
فحُفظت الأصول مشفرة نصيًا في build/encoded-assets/ بمساراتها
النسبية نفسها، وهذا السكربت يفكّها إلى أماكنها قبل الاختبار
والبناء. يشغّل من أي مكان:
    python windows/build/restore_assets.py
"""
import base64
import hashlib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ENCODED = ROOT / "build" / "encoded-assets"


def main():
    restored = 0
    for encoded in sorted(ENCODED.rglob("*.b64")):
        relative = encoded.relative_to(ENCODED).with_suffix("")
        target = ROOT / relative
        data = base64.b64decode(encoded.read_text(encoding="ascii"))
        target.parent.mkdir(parents=True, exist_ok=True)
        if target.exists() and target.read_bytes() == data:
            print("unchanged", relative)
            continue
        target.write_bytes(data)
        digest = hashlib.sha256(data).hexdigest()[:12]
        print("restored", relative, len(data), digest)
        restored += 1
    print(f"assets ready ({restored} restored)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
