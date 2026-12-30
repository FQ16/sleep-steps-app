# -*- coding: utf-8 -*-
"""ورشة الملفات: واجهة عربية كاملة من اليمين لليسار."""
import os, sys, traceback
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from PySide6.QtCore import Qt, QThread, Signal, QTimer
from PySide6.QtGui import QShortcut, QKeySequence, QColor
from PySide6.QtWidgets import (
    QApplication, QMainWindow, QWidget, QVBoxLayout, QHBoxLayout, QGridLayout,
    QLabel, QPushButton, QLineEdit, QTextEdit, QListWidget, QListWidgetItem,
    QScrollArea, QFrame, QFileDialog, QMessageBox, QComboBox, QCheckBox,
    QSpinBox, QDoubleSpinBox, QDialog, QColorDialog, QStackedWidget,
)

from core.registry import all_tools, tool_by_id, search_tools, suggest_for_file, catalog_text, CATEGORIES
from core.settings import Store
from core.recipes import run_recipe

THEMES = {
    "داكن": ("#14181d", "#1f262e", "#eef2f5", "#2e7d6b"),
    "ليلي أزرق": ("#0d1420", "#182338", "#e8eef8", "#3a6fd8"),
    "فاتح": ("#f4f6f8", "#ffffff", "#1c242c", "#2e7d6b"),
    "رمال": ("#f3ead9", "#fffaf0", "#3a2f1d", "#b07d2b"),
    "وردي": ("#fbeef3", "#ffffff", "#40222e", "#c24d78"),
    "بنفسجي": ("#1b1526", "#2a2138", "#f0eaf8", "#8a5fd6"),
    "أخضر غابات": ("#101a14", "#1b2a20", "#e9f4ec", "#3f9d63"),
    "برتقالي": ("#1e150e", "#2e2117", "#f8efe6", "#d97c2b"),
}

class Worker(QThread):
    done = Signal(dict)
    failed = Signal(str)

    def __init__(self, func, kwargs):
        super().__init__()
        self.func, self.kwargs = func, kwargs

    def run(self):
        try:
            self.done.emit(self.func(**self.kwargs))
        except Exception:
            self.failed.emit(traceback.format_exc(limit=3))

class MainWindow(QMainWindow):
    def __init__(self, store=None):
        super().__init__()
        self.store = store or Store()
        self.setWindowTitle("ورشة الملفات")
        self.resize(1180, 760)
        self.setLayoutDirection(Qt.RightToLeft)
        self.setAcceptDrops(True)
        self.current_tool = None
        self.current_category = "الكل"
        self.worker = None
        self.field_widgets = {}
        self.output_dir = self.store.data.get("output_dir") or str(Path.home() / "ورشة-الملفات-المخرجات")
        self._build_ui()
        self.apply_theme()
        self.show_tools(all_tools())
        self._shortcuts()

    # ---------- بناء الواجهة ----------
    def _build_ui(self):
        root = QWidget()
        layout = QHBoxLayout(root)
        layout.setContentsMargins(0, 0, 0, 0)
        layout.setSpacing(0)

        sidebar = QFrame()
        sidebar.setObjectName("sidebar")
        sidebar.setFixedWidth(230)
        side = QVBoxLayout(sidebar)
        title = QLabel("ورشة الملفات")
        title.setObjectName("appTitle")
        side.addWidget(title)
        subtitle = QLabel("كل أدوات ملفاتك في مكان واحد")
        subtitle.setObjectName("muted")
        subtitle.setWordWrap(True)
        side.addWidget(subtitle)

        self.nav = QListWidget()
        self.nav.addItems(["الكل", "المفضلة", "الأخيرة"] + CATEGORIES)
        self.nav.setCurrentRow(0)
        self.nav.currentTextChanged.connect(self.on_category)
        side.addWidget(self.nav, 1)

        for label, handler in [("كتالوج المزايا", self.show_catalog),
                               ("الوصفات المركبة", self.show_recipes),
                               ("سجل العمليات", self.show_history),
                               ("المظهر والإعدادات", self.show_settings)]:
            btn = QPushButton(label)
            btn.clicked.connect(handler)
            side.addWidget(btn)
        layout.addWidget(sidebar)

        main = QWidget()
        main_layout = QVBoxLayout(main)
        top = QHBoxLayout()
        self.search = QLineEdit()
        self.search.setPlaceholderText("ابحث عن أداة")
        self.search.textChanged.connect(self.on_search)
        top.addWidget(self.search, 1)
        self.simple_toggle = QCheckBox("الوضع البسيط")
        self.simple_toggle.setChecked(bool(self.store.data.get("simple_mode")))
        self.simple_toggle.toggled.connect(self.on_simple)
        top.addWidget(self.simple_toggle)
        undo_btn = QPushButton("تراجع عن آخر عملية")
        undo_btn.clicked.connect(self.undo_last)
        top.addWidget(undo_btn)
        main_layout.addLayout(top)

        out_row = QHBoxLayout()
        out_row.addWidget(QLabel("مجلد الإخراج"))
        self.output_label = QLineEdit(self.output_dir)
        self.output_label.setReadOnly(True)
        out_row.addWidget(self.output_label, 1)
        pick = QPushButton("اختيار")
        pick.clicked.connect(self.pick_output)
        out_row.addWidget(pick)
        main_layout.addLayout(out_row)

        self.stack = QStackedWidget()
        self.grid_page = self._make_grid_page()
        self.form_page = self._make_form_page()
        self.stack.addWidget(self.grid_page)
        self.stack.addWidget(self.form_page)
        main_layout.addWidget(self.stack, 1)

        self.status = QLabel("جاهز. اسحب ملفًا وأفلته هنا لاقتراح الأدوات المناسبة")
        self.status.setObjectName("muted")
        self.status.setWordWrap(True)
        main_layout.addWidget(self.status)
        layout.addWidget(main, 1)
        self.setCentralWidget(root)

    def _make_grid_page(self):
        page = QWidget()
        layout = QVBoxLayout(page)
        self.section_label = QLabel("كل الأدوات")
        self.section_label.setObjectName("sectionTitle")
        layout.addWidget(self.section_label)
        self.net_notice = QLabel("قسم تحميل المقاطع وحده يحتاج اتصالًا بالإنترنت وباقي الأدوات تعمل دون اتصال")
        self.net_notice.setObjectName("muted")
        self.net_notice.setWordWrap(True)
        self.net_notice.hide()
        layout.addWidget(self.net_notice)
        scroll = QScrollArea()
        scroll.setWidgetResizable(True)
        self.grid_host = QWidget()
        self.grid = QGridLayout(self.grid_host)
        self.grid.setSpacing(10)
        scroll.setWidget(self.grid_host)
        layout.addWidget(scroll, 1)
        return page

    def _make_form_page(self):
        page = QWidget()
        layout = QVBoxLayout(page)
        head = QHBoxLayout()
        back = QPushButton("عودة للأدوات")
        back.clicked.connect(lambda: self.stack.setCurrentWidget(self.grid_page))
        head.addWidget(back)
        self.form_title = QLabel("")
        self.form_title.setObjectName("sectionTitle")
        head.addWidget(self.form_title, 1)
        self.fav_btn = QPushButton("إضافة للمفضلة")
        self.fav_btn.clicked.connect(self.toggle_favorite)
        head.addWidget(self.fav_btn)
        layout.addLayout(head)
        self.form_desc = QLabel("")
        self.form_desc.setWordWrap(True)
        self.form_desc.setObjectName("muted")
        layout.addWidget(self.form_desc)
        self.form_note = QLabel("")
        self.form_note.setWordWrap(True)
        self.form_note.setObjectName("note")
        layout.addWidget(self.form_note)
        scroll = QScrollArea()
        scroll.setWidgetResizable(True)
        self.form_host = QWidget()
        self.form_layout = QVBoxLayout(self.form_host)
        scroll.setWidget(self.form_host)
        layout.addWidget(scroll, 1)
        self.run_btn = QPushButton("تنفيذ")
        self.run_btn.setObjectName("primary")
        self.run_btn.clicked.connect(self.run_current)
        layout.addWidget(self.run_btn)
        self.output_view = QTextEdit()
        self.output_view.setReadOnly(True)
        self.output_view.setMaximumHeight(150)
        layout.addWidget(self.output_view)
        return page

    def _shortcuts(self):
        QShortcut(QKeySequence("Ctrl+F"), self, activated=lambda: self.search.setFocus())
        QShortcut(QKeySequence("Ctrl+Z"), self, activated=self.undo_last)
        QShortcut(QKeySequence("Escape"), self,
                  activated=lambda: self.stack.setCurrentWidget(self.grid_page))

    # ---------- المظهر ----------
    def apply_theme(self):
        name = self.store.data.get("theme", "داكن")
        bg, surface, text, accent = THEMES.get(name, THEMES["داكن"])
        accent = self.store.data.get("accent") or accent
        self.setStyleSheet(f"""
            QMainWindow, QWidget {{ background: {bg}; color: {text}; font-size: 14px; }}
            #sidebar {{ background: {surface}; }}
            #appTitle {{ font-size: 24px; font-weight: bold; color: {accent}; }}
            #sectionTitle {{ font-size: 20px; font-weight: bold; }}
            #muted {{ opacity: 0.75; }}
            #note {{ color: {accent}; }}
            QPushButton {{ background: {surface}; border: 1px solid {accent};
                           border-radius: 8px; padding: 8px 14px; }}
            QPushButton:hover {{ border-width: 2px; }}
            #primary {{ background: {accent}; color: white; font-weight: bold; padding: 12px; }}
            QLineEdit, QTextEdit, QComboBox, QSpinBox, QDoubleSpinBox {{
                background: {surface}; border: 1px solid {accent}; border-radius: 6px; padding: 6px; }}
            QListWidget {{ background: transparent; border: none; }}
            QListWidget::item {{ padding: 9px; border-radius: 6px; }}
            QListWidget::item:selected {{ background: {accent}; color: white; }}
            #card {{ background: {surface}; border: 1px solid {accent}; border-radius: 12px; }}
            #cardTitle {{ font-weight: bold; font-size: 15px; }}
        """)

    # ---------- عرض الأدوات ----------
    def visible_tools(self, tools):
        if self.simple_toggle.isChecked():
            tools = [t for t in tools if not t.advanced]
        return tools

    def show_tools(self, tools, heading=None):
        tools = self.visible_tools(list(tools))
        while self.grid.count():
            item = self.grid.takeAt(0)
            if item.widget():
                item.widget().deleteLater()
        self.section_label.setText(heading or f"الأدوات ({len(tools)})")
        self.net_notice.setVisible(self.current_category == "تحميل مقاطع")
        favorites = set(self.store.data.get("favorites", []))
        for idx, tool in enumerate(tools):
            card = QFrame()
            card.setObjectName("card")
            card_layout = QVBoxLayout(card)
            star = "★ " if tool.id in favorites else ""
            title = QLabel(star + tool.title)
            title.setObjectName("cardTitle")
            title.setWordWrap(True)
            desc = QLabel(tool.desc)
            desc.setWordWrap(True)
            desc.setObjectName("muted")
            cat = QLabel(tool.category)
            cat.setObjectName("note")
            open_btn = QPushButton("فتح الأداة")
            open_btn.clicked.connect(lambda _=False, t=tool: self.open_tool(t))
            card_layout.addWidget(title)
            card_layout.addWidget(desc)
            card_layout.addWidget(cat)
            card_layout.addWidget(open_btn)
            self.grid.addWidget(card, idx // 3, idx % 3)
        self.stack.setCurrentWidget(self.grid_page)

    def on_category(self, name):
        self.current_category = name
        self.search.clear()
        if name == "الكل":
            self.show_tools(all_tools(), "كل الأدوات")
        elif name == "المفضلة":
            ids = self.store.data.get("favorites", [])
            self.show_tools([t for t in (tool_by_id(i) for i in ids) if t], "المفضلة")
        elif name == "الأخيرة":
            ids = self.store.data.get("recent", [])
            self.show_tools([t for t in (tool_by_id(i) for i in ids) if t], "الأخيرة")
        else:
            self.show_tools([t for t in all_tools() if t.category == name], name)

    def on_search(self, query):
        if query.strip():
            self.show_tools(search_tools(query), "نتائج البحث")
        else:
            self.on_category(self.current_category)

    def on_simple(self, checked):
        self.store.data["simple_mode"] = checked
        self.store.save()
        self.on_category(self.current_category)

    # ---------- نموذج الأداة ----------
    def open_tool(self, tool):
        self.current_tool = tool
        self.form_title.setText(tool.title)
        self.form_desc.setText(tool.desc)
        notes = []
        if tool.needs_net:
            notes.append("هذه الأداة تحتاج اتصالًا بالإنترنت")
        if tool.note:
            notes.append(tool.note)
        self.form_note.setText(" - ".join(notes))
        fav = tool.id in self.store.data.get("favorites", [])
        self.fav_btn.setText("إزالة من المفضلة" if fav else "إضافة للمفضلة")
        while self.form_layout.count():
            item = self.form_layout.takeAt(0)
            if item.widget():
                item.widget().deleteLater()
            elif item.layout():
                while item.layout().count():
                    sub = item.layout().takeAt(0)
                    if sub.widget():
                        sub.widget().deleteLater()
        self.field_widgets = {}
        saved = self.store.data.get("tool_settings", {}).get(tool.id, {})
        for param in tool.params:
            row = QHBoxLayout()
            label = QLabel(param["label"])
            label.setMinimumWidth(220)
            label.setWordWrap(True)
            row.addWidget(label)
            widget = self._make_field(param, saved.get(param["name"], param["default"]))
            row.addWidget(widget, 1)
            if param["kind"] in ("file", "files", "dir"):
                browse = QPushButton("اختيار")
                browse.clicked.connect(lambda _=False, p=param: self.browse_field(p))
                row.addWidget(browse)
            self.field_widgets[param["name"]] = (param, widget)
            self.form_layout.addLayout(row)
        self.form_layout.addStretch(1)
        self.output_view.clear()
        self.stack.setCurrentWidget(self.form_page)

    def _make_field(self, param, value):
        kind = param["kind"]
        if kind == "multiline":
            w = QTextEdit()
            w.setPlainText(str(value or ""))
            w.setMaximumHeight(110)
            return w
        if kind == "int":
            w = QSpinBox()
            w.setRange(-100000, 1000000)
            w.setValue(int(value or 0))
            return w
        if kind == "float":
            w = QDoubleSpinBox()
            w.setRange(0, 1000000)
            w.setDecimals(2)
            w.setValue(float(value or 0))
            return w
        if kind == "bool":
            w = QCheckBox()
            w.setChecked(bool(value))
            return w
        if kind == "choice":
            w = QComboBox()
            for val, label in param["choices"]:
                w.addItem(str(label), val)
            idx = w.findData(value)
            if idx >= 0:
                w.setCurrentIndex(idx)
            return w
        if kind == "files":
            w = QTextEdit()
            w.setMaximumHeight(80)
            if isinstance(value, list):
                w.setPlainText("\n".join(value))
            w.setPlaceholderText("اختر ملفات وستظهر مساراتها هنا كل ملف في سطر")
            return w
        w = QLineEdit()
        w.setText(str(value or ""))
        if kind == "password":
            w.setEchoMode(QLineEdit.Password)
        return w

    def browse_field(self, param):
        widget = self.field_widgets[param["name"]][1]
        if param["kind"] == "files":
            files, _ = QFileDialog.getOpenFileNames(self, "اختر الملفات", "", param["filter"] or "كل الملفات (*)")
            if files:
                widget.setPlainText("\n".join(files))
        elif param["kind"] == "dir":
            folder = QFileDialog.getExistingDirectory(self, "اختر المجلد")
            if folder:
                widget.setText(folder)
        else:
            file, _ = QFileDialog.getOpenFileName(self, "اختر الملف", "", param["filter"] or "كل الملفات (*)")
            if file:
                widget.setText(file)

    def collect_values(self):
        values = {}
        for name, (param, widget) in self.field_widgets.items():
            kind = param["kind"]
            if kind == "multiline":
                values[name] = widget.toPlainText()
            elif kind == "int":
                values[name] = widget.value()
            elif kind == "float":
                values[name] = widget.value()
            elif kind == "bool":
                values[name] = widget.isChecked()
            elif kind == "choice":
                values[name] = widget.currentData()
            elif kind == "files":
                values[name] = [l.strip() for l in widget.toPlainText().splitlines() if l.strip()]
            else:
                values[name] = widget.text().strip()
        return values

    def run_current(self):
        if not self.current_tool or (self.worker and self.worker.isRunning()):
            return
        values = self.collect_values()
        self.store.save_tool_settings(self.current_tool.id,
                                      {k: v for k, v in values.items()
                                       if self.field_widgets[k][0]["kind"] != "password"})
        Path(self.output_dir).mkdir(parents=True, exist_ok=True)
        kwargs = dict(values)
        kwargs["out_dir"] = self.output_dir
        # أدوات بلا مجلد إخراج في توقيعها
        import inspect
        if "out_dir" not in inspect.signature(self.current_tool.func).parameters:
            kwargs.pop("out_dir")
        self.run_btn.setEnabled(False)
        self.status.setText("جار التنفيذ")
        self.worker = Worker(self.current_tool.func, kwargs)
        self.worker.done.connect(self.on_done)
        self.worker.failed.connect(self.on_failed)
        self.worker.start()

    def on_done(self, result):
        self.run_btn.setEnabled(True)
        outputs = result.get("outputs", [])
        message = result.get("message", "")
        self.output_view.setPlainText(message + "\n\nالمخرجات:\n" + "\n".join(outputs))
        self.status.setText("اكتمل التنفيذ بنجاح")
        if self.current_tool:
            self.store.record_use(self.current_tool.id, outputs, message)
            if self.current_tool.needs_net:
                self.store.data.setdefault("downloads", []).insert(
                    0, {"message": message, "outputs": outputs})
                self.store.data["downloads"] = self.store.data["downloads"][:50]
                self.store.save()

    def on_failed(self, trace):
        self.run_btn.setEnabled(True)
        last = [l for l in trace.strip().splitlines() if l.strip()]
        self.output_view.setPlainText(last[-1] if last else "حدث خطأ")
        self.status.setText("تعذر التنفيذ وراجع الرسالة")

    def toggle_favorite(self):
        if self.current_tool:
            self.store.toggle_favorite(self.current_tool.id)
            self.open_tool(self.current_tool)

    def pick_output(self):
        folder = QFileDialog.getExistingDirectory(self, "اختر مجلد الإخراج")
        if folder:
            self.output_dir = folder
            self.output_label.setText(folder)
            self.store.data["output_dir"] = folder
            self.store.save()

    def undo_last(self):
        try:
            removed = self.store.undo_last()
            self.status.setText(f"تم التراجع وحذف {removed} ملف من مخرجات آخر عملية")
        except Exception as e:
            self.status.setText(str(e))

    # ---------- سحب وإفلات ----------
    def dragEnterEvent(self, event):
        if event.mimeData().hasUrls():
            event.acceptProposedAction()

    def dropEvent(self, event):
        urls = event.mimeData().urls()
        if not urls:
            return
        path = urls[0].toLocalFile()
        suggested = suggest_for_file(path)
        self.show_tools(suggested, "أدوات مقترحة لملفك")
        self.status.setText(f"تم التعرف على نوع الملف واقتراح {len(suggested)} أداة")

    # ---------- حوارات ----------
    def _text_dialog(self, title, text):
        dialog = QDialog(self)
        dialog.setWindowTitle(title)
        dialog.resize(640, 520)
        layout = QVBoxLayout(dialog)
        view = QTextEdit()
        view.setReadOnly(True)
        view.setPlainText(text)
        layout.addWidget(view)
        close = QPushButton("إغلاق")
        close.clicked.connect(dialog.accept)
        layout.addWidget(close)
        dialog.exec()

    def show_catalog(self):
        total = len(all_tools())
        self._text_dialog("كتالوج المزايا", f"عدد الأدوات المنفذة فعليًا: {total}\n\n" + catalog_text())

    def show_history(self):
        lines = []
        for entry in self.store.data.get("history", []):
            tool = tool_by_id(entry.get("tool", ""))
            lines.append(f"{entry.get('when', '')[:16]} - {tool.title if tool else entry.get('tool')}")
            lines.append(entry.get("message", "")[:200])
            lines.append("")
        self._text_dialog("سجل العمليات", "\n".join(lines) or "لا توجد عمليات بعد")

    def show_recipes(self):
        dialog = QDialog(self)
        dialog.setWindowTitle("الوصفات المركبة")
        dialog.resize(560, 560)
        layout = QVBoxLayout(dialog)
        layout.addWidget(QLabel("اختر أدوات بالترتيب ثم احفظ الوصفة وشغلها على ملفات"))
        picker = QListWidget()
        picker.setSelectionMode(QListWidget.MultiSelection)
        for tool in all_tools():
            item = QListWidgetItem(tool.title)
            item.setData(Qt.UserRole, tool.id)
            picker.addItem(item)
        layout.addWidget(picker, 1)
        name_field = QLineEdit()
        name_field.setPlaceholderText("اسم الوصفة")
        layout.addWidget(name_field)
        saved_list = QListWidget()
        for recipe in self.store.data.get("recipes", []):
            item = QListWidgetItem(recipe["name"])
            item.setData(Qt.UserRole, recipe)
            saved_list.addItem(item)
        layout.addWidget(saved_list)

        def save_recipe():
            steps = [i.data(Qt.UserRole) for i in picker.selectedItems()]
            if not steps or not name_field.text().strip():
                QMessageBox.warning(dialog, "تنبيه", "اختر أدوات واكتب اسمًا")
                return
            self.store.data.setdefault("recipes", []).append(
                {"name": name_field.text().strip(), "steps": steps})
            self.store.save()
            QMessageBox.information(dialog, "تم", "تم حفظ الوصفة")

        def run_saved():
            item = saved_list.currentItem()
            if not item:
                QMessageBox.warning(dialog, "تنبيه", "اختر وصفة محفوظة")
                return
            files, _ = QFileDialog.getOpenFileNames(dialog, "اختر ملفات البداية")
            if not files:
                return
            Path(self.output_dir).mkdir(parents=True, exist_ok=True)
            try:
                result = run_recipe(item.data(Qt.UserRole)["steps"], files, self.output_dir)
                QMessageBox.information(dialog, "اكتملت الوصفة", result["message"])
            except Exception as e:
                QMessageBox.warning(dialog, "تعذر التنفيذ", str(e))

        save_btn = QPushButton("حفظ الوصفة")
        save_btn.clicked.connect(save_recipe)
        layout.addWidget(save_btn)
        run_btn = QPushButton("تشغيل الوصفة المختارة")
        run_btn.clicked.connect(run_saved)
        layout.addWidget(run_btn)
        dialog.exec()

    def show_settings(self):
        dialog = QDialog(self)
        dialog.setWindowTitle("المظهر والإعدادات")
        dialog.resize(460, 460)
        layout = QVBoxLayout(dialog)
        layout.addWidget(QLabel("الثيم"))
        theme_box = QComboBox()
        theme_box.addItems(list(THEMES.keys()))
        theme_box.setCurrentText(self.store.data.get("theme", "داكن"))
        layout.addWidget(theme_box)

        def pick_color():
            color = QColorDialog.getColor(QColor(self.store.data.get("accent", "#2e7d6b")), dialog)
            if color.isValid():
                self.store.data["accent"] = color.name()
                self.store.save()
                self.apply_theme()

        color_btn = QPushButton("لون مخصص")
        color_btn.clicked.connect(pick_color)
        layout.addWidget(color_btn)

        def apply():
            self.store.data["theme"] = theme_box.currentText()
            self.store.save()
            self.apply_theme()

        apply_btn = QPushButton("تطبيق الثيم")
        apply_btn.clicked.connect(apply)
        layout.addWidget(apply_btn)

        def backup():
            folder = QFileDialog.getExistingDirectory(dialog, "اختر مجلد النسخة الاحتياطية")
            if folder:
                target = self.store.backup(folder)
                QMessageBox.information(dialog, "تم", f"تم الحفظ في {target}")

        def restore():
            file, _ = QFileDialog.getOpenFileName(dialog, "اختر ملف النسخة", "", "JSON (*.json)")
            if file:
                self.store.restore(file)
                self.apply_theme()
                QMessageBox.information(dialog, "تم", "تمت استعادة الإعدادات")

        backup_btn = QPushButton("نسخ احتياطي للإعدادات والتوقيعات")
        backup_btn.clicked.connect(backup)
        layout.addWidget(backup_btn)
        restore_btn = QPushButton("استعادة نسخة احتياطية")
        restore_btn.clicked.connect(restore)
        layout.addWidget(restore_btn)
        layout.addStretch(1)
        dialog.exec()


def main():
    app = QApplication(sys.argv)
    app.setLayoutDirection(Qt.RightToLeft)
    app.setApplicationName("ورشة الملفات")
    window = MainWindow()
    window.show()
    return app.exec()

if __name__ == "__main__":
    raise SystemExit(main())
