# -*- coding: utf-8 -*-
"""فحص دخان واجهة ENERGY على ويندوز حقيقي (مشغّل سحابي).

يفتح النافذة، يتحقق من شاشة ENE الأولى، يبحث بالعربية والإنجليزية،
يفتح أداة، يطلب من ENE طلبًا عربيًا، ويلتقط لقطة من النافذة نفسها.
يخرج برمز غير صفري عند أي فشل، ويطبع ملخص JSON.
"""
import json
import os
import sys
import tempfile
import traceback
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from PySide6.QtWidgets import QApplication  # noqa: E402

from app import MainWindow, PAGE_SIZE  # noqa: E402
from core.registry import all_tools, tool_by_id  # noqa: E402
from core.settings import Store  # noqa: E402


def main():
    # وحدة تحكم ويندوز قد تكون cp1252؛ لا طباعة عربية عليها أبدًا.
    for stream in (sys.stdout, sys.stderr):
        try:
            if stream is not None:
                stream.reconfigure(encoding="utf-8", errors="replace")
        except Exception:
            pass
    app = QApplication(sys.argv)
    store = Store(tempfile.mkdtemp())
    store.data["first_run_done"] = True
    store.save()
    window = MainWindow(store)
    window.show()
    app.processEvents()

    checks = {}
    checks["window_title"] = window.windowTitle()
    assert window.windowTitle() == "ENERGY"
    checks["ene_first_screen"] = window.stack.currentWidget() is window.ai_page
    assert checks["ene_first_screen"], "ENE is not the first screen"
    assert window.ene_title.text() == "ENE"

    tools = all_tools()
    checks["tool_count"] = len(tools)
    assert len(tools) >= 2000, len(tools)

    window.on_category("الكل")
    app.processEvents()
    checks["grid_page_cards"] = window.grid.count()
    assert window.grid.count() == PAGE_SIZE

    window.search.setText("دمج مستندات")
    app.processEvents()
    checks["arabic_search_cards"] = window.grid.count()
    assert 0 < window.grid.count() <= PAGE_SIZE

    window.apply_language("en")
    window.search.setText("merge pdf")
    app.processEvents()
    checks["english_search_cards"] = window.grid.count()
    assert window.grid.count() > 0
    window.apply_language("ar")

    window.open_tool(tool_by_id("pdf_merge"))
    app.processEvents()
    checks["opened_tool"] = window.form_title.text()
    assert "files" in window.field_widgets

    outcome = window.assistant.handle(
        "ولد كلمة مرور قوية", files=[], out_dir=tempfile.mkdtemp(), lang="ar")
    checks["ene_outcome_keys"] = sorted(outcome.keys()) if isinstance(outcome, dict) else str(type(outcome))
    assert outcome, "ENE returned nothing"

    window.stack.setCurrentWidget(window.ai_page)
    app.processEvents()
    shot = Path(os.environ.get("ENERGY_SMOKE_SHOT", "energy-windows-smoke.png"))
    pixmap = window.grab()
    assert not pixmap.isNull(), "window grab failed"
    assert pixmap.save(str(shot)), "screenshot save failed"
    checks["screenshot"] = str(shot)
    checks["screenshot_bytes"] = shot.stat().st_size
    assert checks["screenshot_bytes"] > 10000

    print(json.dumps(checks, ensure_ascii=True, indent=2))
    print("WINDOWS SMOKE OK")
    window.close()
    return 0


if __name__ == "__main__":
    try:
        code = main()
    except BaseException:
        traceback.print_exc()
        code = 1
    try:
        sys.stdout.flush()
        sys.stderr.flush()
    except Exception:
        pass
    os._exit(code)
