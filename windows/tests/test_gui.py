# -*- coding: utf-8 -*-
import os, sys, tempfile, unittest
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

try:
    from PySide6.QtWidgets import QApplication
    HAS_QT = True
except Exception:
    HAS_QT = False

@unittest.skipUnless(HAS_QT, "مكتبة الواجهة غير متوفرة")
class TestGui(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.app = QApplication.instance() or QApplication(sys.argv)

    def test_window_registry_and_form(self):
        from app import MainWindow
        from core.settings import Store
        from core.registry import all_tools, tool_by_id
        window = MainWindow(Store(tempfile.mkdtemp()))
        window.show()
        self.assertEqual(window.grid.count(), len(all_tools()))
        window.on_category("تحميل مقاطع")
        self.assertEqual(window.grid.count(), 4)
        self.assertTrue(window.net_notice.isVisible())
        window.on_category("ضغط وفك الضغط")
        self.assertGreaterEqual(window.grid.count(), 9)
        window.open_tool(tool_by_id("pdf_merge"))
        self.assertIn("files", window.field_widgets)
        window.search.setText("دمج")
        self.assertGreater(window.grid.count(), 0)
        window.close()

if __name__ == "__main__":
    unittest.main()
