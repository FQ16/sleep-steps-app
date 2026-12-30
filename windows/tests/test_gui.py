# -*- coding: utf-8 -*-
import os, sys, tempfile, unittest
from pathlib import Path
os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
def _energy_root():
    # جذر المشروع هو أول مجلد أب يحوي حزمة core، على ويندوز ولينكس
    # سواء شُغّلت الاختبارات من الجذر أو من مجلد tests أو عبر اكتشاف.
    for parent in Path(__file__).resolve().parents:
        if (parent / "core" / "__init__.py").is_file():
            return parent
    return Path(__file__).resolve().parent.parent


sys.path.insert(0, str(_energy_root()))

try:
    from PySide6.QtCore import Qt
    from PySide6.QtWidgets import QApplication
    HAS_QT = True
except Exception:
    HAS_QT = False

@unittest.skipUnless(HAS_QT, "مكتبة الواجهة غير متوفرة")
class TestGui(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.app = QApplication.instance() or QApplication(sys.argv)

    def make_window(self, first_run_done=True):
        from app import MainWindow
        from core.settings import Store
        store = Store(tempfile.mkdtemp())
        store.data["first_run_done"] = first_run_done
        store.save()
        window = MainWindow(store)
        window.show()
        return window

    def test_window_pagination_and_form(self):
        from app import PAGE_SIZE
        from core.registry import all_tools, tool_by_id
        window = self.make_window()
        self.assertGreaterEqual(len(all_tools()), 10000)
        window.on_category("الكل")
        self.assertEqual(window.grid.count(), PAGE_SIZE)
        window.set_page(1)
        self.assertEqual(window.grid.count(), PAGE_SIZE)
        window.on_category("تحميل مقاطع")
        self.assertTrue(window.net_notice.isVisible())
        self.assertLessEqual(window.grid.count(), PAGE_SIZE)
        window.on_category("ضغط وفك الضغط")
        self.assertGreaterEqual(window.grid.count(), 9)
        window.open_tool(tool_by_id("pdf_merge"))
        self.assertIn("files", window.field_widgets)
        window.search.setText("دمج مستندات")
        self.assertGreater(window.grid.count(), 0)
        self.assertLessEqual(window.grid.count(), PAGE_SIZE)
        window.close()

    def test_font_covers_arabic_latin_and_symbols(self):
        # عيب ويندوز الحقيقي: الخط العربي وحده رسم الإنجليزية مربعات
        from PySide6.QtGui import QRawFont
        from app import FONT_FILE, FONT_REQUIRED_CHARS, ASSETS
        self.assertTrue((ASSETS / FONT_FILE).exists())
        window = self.make_window()
        raw = QRawFont.fromFont(window._font(12))
        missing = [c for c in FONT_REQUIRED_CHARS
                   if not raw.supportsCharacter(ord(c))]
        self.assertEqual(missing, [])
        self.assertEqual(window.app_title.text(), "ENERGY")
        self.assertEqual(window.ene_title.text(), "ENE")
        window.close()

    def test_ai_home_is_first_screen(self):
        window = self.make_window()
        self.assertIs(window.stack.currentWidget(), window.ai_page)
        self.assertEqual(window.ene_title.text(), "ENE")
        self.assertTrue(window.ask_box.placeholderText())
        self.assertEqual(len(window.example_buttons), 8)
        self.assertIn("يعمل الآن", window.ai_status_label.text())
        self.assertIn("يعمل الآن", window.hero_status.text())
        window._use_example(window.example_buttons[0].text())
        self.assertTrue(window.ask_box.toPlainText())
        window.close()

    def test_language_switch_direction_and_persistence(self):
        window = self.make_window()
        self.assertEqual(window.lang, "ar")
        self.assertEqual(window.layoutDirection(), Qt.RightToLeft)
        window.apply_language("en")
        self.assertEqual(window.lang, "en")
        self.assertEqual(window.layoutDirection(), Qt.LeftToRight)
        self.assertEqual(window.store.data["language"], "en")
        self.assertIn("Search", window.search.placeholderText())
        window.on_category("الكل")
        self.assertIn("All tools", window.section_label.text())
        window.apply_language("ar")
        self.assertEqual(window.layoutDirection(), Qt.RightToLeft)
        self.assertEqual(window.store.data["language"], "ar")
        window.close()

    def test_first_run_flow(self):
        window = self.make_window(first_run_done=False)
        self.assertIs(window.stack.currentWidget(), window.first_run_page)
        window.apply_language("en")
        self.assertIn("Welcome", window.first_title.text())
        window.finish_first_run()
        self.assertTrue(window.store.data["first_run_done"])
        self.assertIs(window.stack.currentWidget(), window.ai_page)
        window.close()

    def test_settings_dialog_is_large_and_english_status_fits(self):
        window = self.make_window()
        dialog = window.show_settings()
        self.assertGreaterEqual(dialog.width(), 760)
        self.assertGreaterEqual(dialog.height(), 600)
        dialog.close()
        window.apply_language("en")
        self.assertIn("ready now", window.ai_status_label.text())
        self.assertTrue(window.ai_status_label.wordWrap())
        window.close()

    def test_open_tool_from_each_family(self):
        from core.registry import all_tools
        window = self.make_window()
        seen = set()
        for tool in all_tools():
            if tool.family in seen:
                continue
            seen.add(tool.family)
            window.open_tool(tool)
            self.assertTrue(window.form_title.text(), tool.id)
        self.assertGreaterEqual(len(seen), 40)
        window.close()

if __name__ == "__main__":
    unittest.main()
