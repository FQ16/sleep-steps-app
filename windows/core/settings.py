# -*- coding: utf-8 -*-
"""إعدادات محلية: مفضلة وأخيرة وسجل وقوالب ووصفات ونسخ احتياطي."""
import json, os, datetime, shutil
from pathlib import Path

def default_home():
    base = os.environ.get("APPDATA") or str(Path.home())
    old = Path(base) / "ورشة-الملفات"
    if old.exists():
        # توافق مع إعدادات النسخة السابقة دون فقد المفضلة والسجل
        return old
    return Path(base) / "ENERGY"

class Store:
    def __init__(self, home=None):
        self.home = Path(home) if home else default_home()
        self.home.mkdir(parents=True, exist_ok=True)
        self.path = self.home / "الإعدادات.json"
        self.data = {"favorites": [], "recent": [], "history": [], "tool_settings": {},
                     "theme": "داكن", "accent": "", "simple_mode": False,
                     "language": "ar", "font_scale": 1.0, "high_contrast": False,
                     "first_run_done": False, "auto_update": True,
                     "recipes": [], "signatures": [], "output_dir": "", "downloads": []}
        if self.path.exists():
            try:
                self.data.update(json.loads(self.path.read_text(encoding="utf-8")))
            except Exception:
                pass

    def save(self):
        self.path.write_text(json.dumps(self.data, ensure_ascii=False, indent=1), encoding="utf-8")

    def toggle_favorite(self, tool_id):
        favs = self.data["favorites"]
        if tool_id in favs:
            favs.remove(tool_id)
        else:
            favs.append(tool_id)
        self.save()
        return tool_id in favs

    def record_use(self, tool_id, outputs, message):
        recent = [r for r in self.data["recent"] if r != tool_id]
        recent.insert(0, tool_id)
        self.data["recent"] = recent[:20]
        self.data["history"].insert(0, {"tool": tool_id, "outputs": outputs,
                                        "message": message,
                                        "when": datetime.datetime.now().isoformat()})
        self.data["history"] = self.data["history"][:100]
        self.save()

    def undo_last(self):
        """تراجع: حذف مخرجات آخر عملية."""
        if not self.data["history"]:
            raise ValueError("لا توجد عملية للتراجع عنها")
        last = self.data["history"].pop(0)
        removed = 0
        for o in last.get("outputs", []):
            p = Path(o)
            if p.is_file():
                p.unlink(); removed += 1
        self.save()
        return removed

    def save_tool_settings(self, tool_id, values):
        self.data["tool_settings"][tool_id] = values
        self.save()

    def backup(self, dest_dir):
        dest = Path(dest_dir); dest.mkdir(parents=True, exist_ok=True)
        target = dest / "نسخة-إعدادات-ورشة-الملفات.json"
        payload = dict(self.data)
        payload["signature_files"] = []
        for sig in self.data.get("signatures", []):
            if Path(sig).exists():
                copy = dest / Path(sig).name
                shutil.copy2(sig, copy)
                payload["signature_files"].append(str(copy.name))
        target.write_text(json.dumps(payload, ensure_ascii=False, indent=1), encoding="utf-8")
        return target

    def restore(self, backup_file):
        payload = json.loads(Path(backup_file).read_text(encoding="utf-8"))
        payload.pop("signature_files", None)
        self.data.update(payload)
        self.save()
