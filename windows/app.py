# -*- coding: utf-8 -*-
"""ENERGY: أدوات ملفات وذكاء شاملة على جهازك.

الواجهة الأولى هي ENE، ذكاء مدمج داخل التطبيق يعمل عند أول فتح
دون تحميل ولا تثبيت ولا إعداد: المستخدم يقول وش يبي بلغة طبيعية
عربية أو إنجليزية، فينفذ ENE الشغلة عبر الأدوات أو يوجهه خطوة
بخطوة، بدل أن يدور بنفسه بين آلاف الأدوات. الشبكة تعرض صفحة
محدودة دائمًا حتى لا تتجمد الواجهة مع أكثر من عشرة آلاف أداة.

التصميم زجاجي فخم مستوحى من الشعار: خلفية داكنة عميقة،
الشعار الشفاف مندمج بلا بلاطة ولا إطار، والبنر يملأ الواجهة
ويذوب في الخلفية بتدرج، وبطاقات وأشرطة وحقول شبه شفافة
بتدرجات ضوئية وحدود مضيئة رقيقة وتوهج أبيض وسماوي.
"""
import os, sys, traceback, inspect, re
from pathlib import Path

def _energy_root():
    # مجمعًا في ملف واحد يكون __file__ داخل أرشيف التجميع، ومصدرًا
    # يكون بجانب حزمة core؛ نبحث عن الجذر الحاوي لها في الحالتين.
    here = Path(__file__).resolve().parent
    for parent in (here, *here.parents):
        if (parent / "core" / "__init__.py").is_file():
            return parent
    return here


sys.path.insert(0, str(_energy_root()))

from PySide6.QtCore import Qt, QThread, QTimer, Signal, QRectF, QPointF, QSize
from PySide6.QtGui import (QShortcut, QKeySequence, QColor, QIcon, QPixmap, QTextCursor,
                           QPainter, QPainterPath, QLinearGradient,
                           QRadialGradient, QPen, QFont, QFontDatabase)
from PySide6.QtWidgets import (
    QApplication, QMainWindow, QWidget, QVBoxLayout, QHBoxLayout, QGridLayout,
    QLabel, QPushButton, QLineEdit, QTextEdit, QListWidget, QListWidgetItem,
    QScrollArea, QFrame, QFileDialog, QMessageBox, QComboBox, QCheckBox,
    QSpinBox, QDoubleSpinBox, QDialog, QColorDialog, QStackedWidget,
    QGraphicsDropShadowEffect, QSizePolicy,
)

from core.registry import (all_tools, tool_by_id, search_tools, suggest_for_file,
                           catalog_text, CATEGORIES, CATEGORY_EN)
from core.settings import Store
from core.recipes import run_recipe
from core.i18n import tr, LANGUAGES, CHOICE_LABEL_EN, PRIVACY_AR, PRIVACY_EN
from core.ai_tools import ENEAssistant, ai_status_text
from core import updater
from core.common import resource_root

APP_NAME = "ENERGY"
ASSISTANT_NAME = "ENE"
VERSION = "2.3.0"
PAGE_SIZE = 60
ASSETS = resource_root() / "assets"
# خط واحد مدمج يحوي العربية واللاتينية والرموز معًا؛ الخط العربي
# وحده كان يرسم كل نص إنجليزي مربعات على ويندوز الحقيقي. البدائل
# بعده لما لا يحويه، كرموز تعبيرية في أسماء ملفات المستخدم.
FONT_FILE = "ENERGY-Sans.ttf"
FONT_FALLBACKS = ["Segoe UI", "Segoe UI Symbol", "Segoe UI Emoji",
                  "Tahoma", "Arial", "sans-serif"]
FONT_REQUIRED_CHARS = "ENERGYeneمساعدكالشخصي0123456789●★←→✓•·«»…—"

THEMES = {
    "داكن": ("#05080e", "#0d1522", "#f4f8fc", "#8fd8f2"),
    "ليلي أزرق": ("#060b18", "#0e1830", "#eaf2ff", "#7db4ff"),
    "فاتح": ("#e9eef4", "#ffffff", "#14202e", "#0e7ea8"),
    "رمال": ("#f1e7d3", "#fffaf0", "#3a2f1d", "#b07d2b"),
    "وردي": ("#f9e9f0", "#ffffff", "#40222e", "#c24d78"),
    "بنفسجي": ("#120c20", "#1e1633", "#f0eaf8", "#b79af0"),
    "أخضر غابات": ("#07120c", "#10231a", "#e9f4ec", "#6fd598"),
    "برتقالي": ("#160d07", "#26180e", "#f8efe6", "#f0a35e"),
    "تباين عال": ("#000000", "#111111", "#ffffff", "#ffd400"),
}
THEME_EN = {"داكن": "Dark", "ليلي أزرق": "Night blue", "فاتح": "Light",
            "رمال": "Sand", "وردي": "Pink", "بنفسجي": "Purple",
            "أخضر غابات": "Forest", "برتقالي": "Orange", "تباين عال": "High contrast"}

EXAMPLES = [
    ("اضغط هذا المستند", "Compress this PDF"),
    ("لخص الملف المرفق", "Summarize the attached file"),
    ("حول الصور لمستند", "Convert images to PDF"),
    ("استخرج صوت المقطع", "Extract the video audio"),
    ("اعمل أسئلة اختبار من الملف", "Make quiz questions from the file"),
    ("فك ضغط الأرشيف", "Extract the archive"),
    ("ولد كلمة مرور قوية", "Generate a strong password"),
    ("سم الملفات تسمية ذكية", "Rename files smartly"),
]

def _rgba(hex_color, alpha):
    c = QColor(hex_color)
    return f"rgba({c.red()},{c.green()},{c.blue()},{alpha})"

def _is_dark(hex_color):
    c = QColor(hex_color)
    return (0.299 * c.red() + 0.587 * c.green() + 0.114 * c.blue()) < 128

def transparent_pixmap(path, width, height):
    """الشعار الشفاف مندمجًا كما هو: بلا إطار ولا بلاطة ولا قص،
    وبنسبته الأصلية تمامًا داخل مساحته."""
    src = QPixmap(str(path))
    if src.isNull():
        return QPixmap()
    scale = 2
    fitted = src.scaled(width * scale, height * scale,
                        Qt.KeepAspectRatio, Qt.SmoothTransformation)
    out = QPixmap(width * scale, height * scale)
    out.fill(Qt.transparent)
    painter = QPainter(out)
    painter.setRenderHint(QPainter.SmoothPixmapTransform)
    painter.drawPixmap((width * scale - fitted.width()) // 2,
                       (height * scale - fitted.height()) // 2, fitted)
    painter.end()
    out.setDevicePixelRatio(scale)
    return out

_LATIN_RUN = re.compile(r"[A-Za-z][A-Za-z0-9_.\-]*")

def isolate_latin(text):
    """عزل اتجاهي واضح للمصطلحات اللاتينية داخل النص العربي،
    حتى يستقر الترقيم والأرقام في مكانها الصحيح."""
    if not text or not re.search(r"[\u0600-\u06FF]", text):
        return text
    return _LATIN_RUN.sub(lambda m: "\u2066" + m.group(0) + "\u2069", text)

class BannerSurface(QFrame):
    """البنر خلفية كاملة العرض تذوب في الخلفية بتدرج، لا صورة
    ملصقة في المنتصف. يملأ المساحة بنسبته الأصلية مع قص
    متمركز على الحرفين، دون أي تشويه للنسبة أبدًا."""

    def __init__(self, image_name, parent=None, radius=28, veil=70,
                 banner_fraction=1.0, opacity=1.0):
        super().__init__(parent)
        self._pixmap = QPixmap(str(ASSETS / image_name))
        self.radius = radius
        self.veil = veil
        self.opacity = opacity
        self.banner_fraction = banner_fraction
        self.fade_color = QColor("#05080e")
        self.dark = True
        self.setObjectName("bannerSurface")

    def set_fade(self, bg):
        self.fade_color = QColor(bg)
        self.dark = _is_dark(bg)
        self.update()

    def paintEvent(self, _event):
        painter = QPainter(self)
        painter.setRenderHint(QPainter.Antialiasing)
        painter.setRenderHint(QPainter.SmoothPixmapTransform)
        w, h = self.width(), self.height()
        band_h = max(1, int(h * self.banner_fraction))
        clip = QPainterPath()
        clip.addRoundedRect(QRectF(0, 0, w, h), self.radius, self.radius)
        painter.setClipPath(clip)
        if not self._pixmap.isNull():
            scaled = self._pixmap.scaled(
                QSize(w, band_h), Qt.KeepAspectRatioByExpanding,
                Qt.SmoothTransformation)
            x = (w - scaled.width()) // 2
            y = (band_h - scaled.height()) // 2
            painter.setOpacity(self.opacity)
            painter.drawPixmap(x, y, scaled)
            painter.setOpacity(1.0)
        # حجاب زجاجي خفيف يدمج البنر في الخلفية ويحفظ قراءة النص
        veil = QLinearGradient(0, 0, 0, band_h)
        top = QColor(self.fade_color); top.setAlpha(self.veil)
        mid = QColor(self.fade_color); mid.setAlpha(max(0, self.veil - 34))
        veil.setColorAt(0, top)
        veil.setColorAt(0.55, mid)
        veil.setColorAt(1, top)
        painter.fillRect(QRectF(0, 0, w, band_h), veil)
        # ذوبان كامل في الخلفية عند الأسفل، وذوبان أخف عند الجانبين
        fade = QLinearGradient(0, band_h * 0.52, 0, band_h)
        c0 = QColor(self.fade_color); c0.setAlpha(0)
        c1 = QColor(self.fade_color); c1.setAlpha(255)
        fade.setColorAt(0, c0)
        fade.setColorAt(1, c1)
        painter.fillRect(QRectF(0, band_h * 0.52, w, band_h * 0.48), fade)
        for x0, x1 in ((0, w * 0.10), (w, w * 0.90)):
            side = QLinearGradient(x0, 0, x1, 0)
            s0 = QColor(self.fade_color); s0.setAlpha(150)
            s1 = QColor(self.fade_color); s1.setAlpha(0)
            side.setColorAt(0, s0)
            side.setColorAt(1, s1)
            painter.fillRect(QRectF(min(x0, x1), 0, abs(x1 - x0), band_h), side)
        # حد مضيء رقيق كحافة الزجاج
        edge = QColor(255, 255, 255) if self.dark else QColor(20, 40, 60)
        edge.setAlpha(34 if self.dark else 40)
        painter.setPen(QPen(edge, 1))
        painter.setBrush(Qt.NoBrush)
        painter.drawRoundedRect(QRectF(0.5, 0.5, w - 1, h - 1),
                                self.radius, self.radius)
        painter.end()

class GlowBackground(QWidget):
    """خلفية داكنة عميقة هادئة: تدرج عميق وتوهج أبيض وسماوي
    ناعم ولمعة زجاجية قطرية خفيفة. لا شبكة ولا صور مرمية."""

    def __init__(self, parent=None):
        super().__init__(parent)
        self.bg = QColor("#05080e")
        self.accent = QColor("#8fd8f2")
        self.dark = True

    def set_palette(self, bg, accent):
        self.bg = QColor(bg)
        self.accent = QColor(accent)
        self.dark = _is_dark(bg)
        self.update()

    def paintEvent(self, _event):
        painter = QPainter(self)
        painter.setRenderHint(QPainter.Antialiasing)
        w, h = self.width(), self.height()
        base = QLinearGradient(0, 0, w * 0.30, h)
        base.setColorAt(0, self.bg.lighter(150) if self.dark else self.bg.lighter(105))
        base.setColorAt(0.5, self.bg)
        base.setColorAt(1, self.bg.darker(140) if self.dark else self.bg.darker(105))
        painter.fillRect(self.rect(), base)
        # توهج سماوي ناعم أعلى المنتصف كتوهج حرفي الشعار
        glow = QRadialGradient(QPointF(w * 0.60, -h * 0.16), max(w, h) * 0.80)
        gc = QColor(self.accent); gc.setAlpha(52 if self.dark else 34)
        glow.setColorAt(0, gc)
        gc.setAlpha(0); glow.setColorAt(1, gc)
        painter.fillRect(self.rect(), glow)
        # توهج أبيض خفيف أسفل جهة البداية يعطي عمق الزجاج
        glow2 = QRadialGradient(QPointF(w * 0.04, h * 1.08), max(w, h) * 0.58)
        c2 = QColor(255, 255, 255) if self.dark else QColor(self.accent)
        c2.setAlpha(26 if self.dark else 30)
        glow2.setColorAt(0, c2)
        c2.setAlpha(0); glow2.setColorAt(1, c2)
        painter.fillRect(self.rect(), glow2)
        # لمعة قطرية واحدة خفيفة جدًا كإنعكاس على سطح زجاجي
        sheen = QLinearGradient(0, 0, w, h * 0.7)
        sc = QColor(255, 255, 255)
        sc.setAlpha(0); sheen.setColorAt(0.30, sc)
        sc.setAlpha(13 if self.dark else 26); sheen.setColorAt(0.46, sc)
        sc.setAlpha(0); sheen.setColorAt(0.62, sc)
        painter.fillRect(self.rect(), sheen)
        # تعتيم حواف هادئ يركز العين على المحتوى
        vig = QRadialGradient(QPointF(w / 2, h / 2), max(w, h) * 0.78)
        vc = QColor(0, 0, 0); vc.setAlpha(0); vig.setColorAt(0.62, vc)
        vc.setAlpha(64 if self.dark else 22); vig.setColorAt(1, vc)
        painter.fillRect(self.rect(), vig)
        painter.end()

def _glow_shadow(widget, color="#8fd8f2", blur=42, alpha=110, dy=0):
    effect = QGraphicsDropShadowEffect(widget)
    c = QColor(color)
    c.setAlpha(alpha)
    effect.setColor(c)
    effect.setBlurRadius(blur)
    effect.setOffset(0, dy)
    widget.setGraphicsEffect(effect)
    return effect

class Worker(QThread):
    done = Signal(object)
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
    def __init__(self, store=None, show_first_run=True):
        super().__init__()
        self.store = store or Store()
        self.lang = self.store.data.get("language", "ar")
        if self.lang not in LANGUAGES:
            self.lang = "ar"
        self.setWindowTitle(APP_NAME)
        self.resize(1320, 920)
        self.setMinimumSize(1100, 740)
        self.setAcceptDrops(True)
        icon_path = ASSETS / "icon.png"
        if icon_path.exists():
            self.setWindowIcon(QIcon(str(icon_path)))
        self._load_font()
        self.current_tool = None
        self.current_category = "ENE"
        self.worker = None
        self.field_widgets = {}
        self.page = 0
        self.current_tools = []
        self.current_heading = ""
        self.attached_files = []
        self.assistant = ENEAssistant()
        self._dialogs = []
        self.output_dir = self.store.data.get("output_dir") or str(
            Path.home() / "ENERGY-Output")
        self._build_ui()
        self.apply_language(self.lang, save=False)
        self.apply_theme()
        self.show_tools(all_tools())
        self._shortcuts()
        if show_first_run and not self.store.data.get("first_run_done"):
            self.stack.setCurrentWidget(self.first_run_page)
        else:
            self.stack.setCurrentWidget(self.ai_page)
        self._pending_update = None
        self._update_worker = None
        if self.store.data.get("auto_update", True):
            QTimer.singleShot(4000, lambda: self.check_updates(silent=True))

    # ---------- التحديث من داخل التطبيق ----------
    def check_updates(self, silent=False, status_label=None, action_btn=None):
        if status_label is not None:
            status_label.setText(self.t("update_checking"))
        worker = Worker(lambda: updater.check_for_update(VERSION), {})
        self._update_worker = worker

        def done(info):
            self._pending_update = info
            if info:
                if status_label is not None:
                    status_label.setText(
                        self.t("update_available") + "\n" + info["version"])
                if action_btn is not None:
                    action_btn.setVisible(True)
                if silent:
                    self.statusBar().showMessage(
                        self.t("update_available"), 12000)
            elif status_label is not None:
                status_label.setText(self.t("update_none"))

        def failed(_err):
            if status_label is not None:
                status_label.setText(self.t("update_check_failed"))

        worker.done.connect(done)
        worker.failed.connect(failed)
        worker.start()

    def install_update(self, status_label=None):
        info = self._pending_update
        if not info:
            return
        if not updater.is_frozen():
            if status_label is not None:
                status_label.setText(self.t("update_not_frozen"))
            return
        if status_label is not None:
            status_label.setText(self.t("update_downloading"))
        dest = updater.update_dir(self.store.home)

        def job():
            exe = updater.download_and_verify(info, dest)
            if not updater.apply_update(exe, self.store.home):
                raise RuntimeError("apply failed")
            return str(exe)

        worker = Worker(job, {})
        self._update_worker = worker

        def done(_exe):
            if status_label is not None:
                status_label.setText(self.t("update_ready_restart"))
            QTimer.singleShot(1200, QApplication.instance().quit)

        def failed(_err):
            if status_label is not None:
                status_label.setText(self.t("update_failed"))

        worker.done.connect(done)
        worker.failed.connect(failed)
        worker.start()

    def _font(self, size, weight=QFont.Normal):
        font = QFont()
        font.setFamilies([self.font_family, *FONT_FALLBACKS])
        font.setPointSize(size)
        font.setWeight(weight)
        return font

    def _load_font(self):
        self.font_family = "Segoe UI"
        for name in (FONT_FILE, "NotoSansArabic-Regular.ttf"):
            font_path = ASSETS / name
            if font_path.exists():
                font_id = QFontDatabase.addApplicationFont(str(font_path))
                families = QFontDatabase.applicationFontFamilies(font_id)
                if families:
                    self.font_family = families[0]
                    break
        app = QApplication.instance()
        if app:
            app.setFont(self._font(11))

    def t(self, key):
        return tr(self.lang, key)

    def _cat_label(self, cat):
        """اسم القسم كما يعرض: سطر واحد بلغة واحدة دائمًا."""
        if self.lang == "en":
            if cat == "ذكاء ENE":
                return "Intelligence tools"
            return CATEGORY_EN.get(cat, cat)
        if cat == "ذكاء ENE":
            return "أدوات الذكاء"
        return cat

    def _disp(self, text):
        return isolate_latin(text) if self.lang == "ar" else text

    # ---------- بناء الواجهة ----------
    def _build_ui(self):
        root = GlowBackground()
        self.root_widget = root
        layout = QHBoxLayout(root)
        layout.setContentsMargins(16, 16, 16, 16)
        layout.setSpacing(16)

        sidebar = QFrame()
        sidebar.setObjectName("sidebar")
        sidebar.setFixedWidth(274)
        side = QVBoxLayout(sidebar)
        side.setContentsMargins(20, 18, 20, 18)
        side.setSpacing(8)
        self.logo_label = QLabel()
        self.logo_label.setAlignment(Qt.AlignCenter)
        self.logo_label.setPixmap(transparent_pixmap(ASSETS / "logo-mark.png", 112, 94))
        self.logo_label.setFixedSize(112, 94)
        self.logo_label.setAccessibleName(APP_NAME)
        side.addWidget(self.logo_label, alignment=Qt.AlignCenter)
        self.app_title = QLabel(APP_NAME)
        self.app_title.setObjectName("appTitle")
        self.app_title.setAlignment(Qt.AlignCenter)
        self.app_title.setLayoutDirection(Qt.LeftToRight)
        title_font = self._font(25, QFont.Bold)
        title_font.setLetterSpacing(QFont.AbsoluteSpacing, 7)
        self.app_title.setFont(title_font)
        self.app_title.setAccessibleName(APP_NAME)
        side.addWidget(self.app_title)
        self.app_tagline = QLabel("")
        self.app_tagline.setObjectName("muted")
        self.app_tagline.setAlignment(Qt.AlignCenter)
        self.app_tagline.setWordWrap(True)
        side.addWidget(self.app_tagline)
        # حالة ENE: مدمج يعمل الآن، في كبسولة زجاجية لا تُقص أبدًا
        status_pill = QFrame()
        status_pill.setObjectName("statusPill")
        pill_layout = QHBoxLayout(status_pill)
        pill_layout.setContentsMargins(14, 9, 14, 9)
        pill_layout.setSpacing(8)
        self.status_dot = QLabel("●")
        self.status_dot.setObjectName("statusDot")
        pill_layout.addWidget(self.status_dot)
        self.ai_status_label = QLabel("")
        self.ai_status_label.setObjectName("statusText")
        self.ai_status_label.setWordWrap(True)
        pill_layout.addWidget(self.ai_status_label, 1)
        side.addWidget(status_pill)

        self.nav = QListWidget()
        self.nav.setObjectName("nav")
        self.nav.setAccessibleName("Navigation")
        self.nav.setWordWrap(True)
        self.nav.setTextElideMode(Qt.ElideNone)
        self.nav.setHorizontalScrollBarPolicy(Qt.ScrollBarAlwaysOff)
        self.nav.setVerticalScrollBarPolicy(Qt.ScrollBarAsNeeded)
        self.nav.currentItemChanged.connect(self._on_nav_item)
        side.addWidget(self.nav, 1)

        self.sidebar_buttons = {}
        side_grid = QGridLayout()
        side_grid.setSpacing(6)
        positions = {"catalog": (0, 0), "recipes": (0, 1), "history": (1, 0),
                     "settings": (1, 1), "privacy": (2, 0)}
        for key, handler in [("catalog", self.show_catalog),
                             ("recipes", self.show_recipes),
                             ("history", self.show_history),
                             ("privacy", self.show_privacy),
                             ("settings", self.show_settings)]:
            btn = QPushButton("")
            btn.setObjectName("sideBtn")
            btn.setMinimumHeight(40)
            btn.clicked.connect(handler)
            self.sidebar_buttons[key] = btn
            row, col = positions[key]
            if key == "privacy":
                side_grid.addWidget(btn, row, col, 1, 2)
            else:
                side_grid.addWidget(btn, row, col)
        side.addLayout(side_grid)
        self.lang_btn = QPushButton("")
        self.lang_btn.setObjectName("sideBtn")
        self.lang_btn.setMinimumHeight(40)
        self.lang_btn.clicked.connect(self.toggle_language)
        side.addWidget(self.lang_btn)
        layout.addWidget(sidebar)

        main = QWidget()
        main.setObjectName("transparent")
        main_layout = QVBoxLayout(main)
        main_layout.setContentsMargins(2, 2, 2, 0)
        main_layout.setSpacing(12)
        top = QHBoxLayout()
        top.setSpacing(12)
        self.search = QLineEdit()
        self.search.setObjectName("searchBox")
        self.search.setMinimumHeight(54)
        self.search.textChanged.connect(self.on_search)
        top.addWidget(self.search, 1)
        self.simple_toggle = QCheckBox("")
        self.simple_toggle.setChecked(bool(self.store.data.get("simple_mode")))
        self.simple_toggle.toggled.connect(self.on_simple)
        top.addWidget(self.simple_toggle)
        self.undo_btn = QPushButton("")
        self.undo_btn.setObjectName("ghost")
        self.undo_btn.setMinimumHeight(48)
        self.undo_btn.clicked.connect(self.undo_last)
        top.addWidget(self.undo_btn)
        main_layout.addLayout(top)

        out_strip = QFrame()
        out_strip.setObjectName("strip")
        out_row = QHBoxLayout(out_strip)
        out_row.setContentsMargins(16, 6, 8, 6)
        out_row.setSpacing(10)
        self.output_caption = QLabel("")
        self.output_caption.setObjectName("muted")
        out_row.addWidget(self.output_caption)
        self.output_label = QLineEdit(self.output_dir)
        self.output_label.setObjectName("pathField")
        self.output_label.setReadOnly(True)
        out_row.addWidget(self.output_label, 1)
        self.pick_output_btn = QPushButton("")
        self.pick_output_btn.setObjectName("ghostSmall")
        self.pick_output_btn.setMinimumHeight(36)
        self.pick_output_btn.clicked.connect(self.pick_output)
        out_row.addWidget(self.pick_output_btn)
        main_layout.addWidget(out_strip)

        self.stack = QStackedWidget()
        self.stack.setObjectName("transparent")
        self.ai_page = self._make_ai_page()
        self.grid_page = self._make_grid_page()
        self.form_page = self._make_form_page()
        self.first_run_page = self._make_first_run_page()
        for page in (self.ai_page, self.grid_page, self.form_page, self.first_run_page):
            self.stack.addWidget(page)
        main_layout.addWidget(self.stack, 1)

        self.status = QLabel("")
        self.status.setObjectName("muted")
        self.status.setWordWrap(True)
        main_layout.addWidget(self.status)
        layout.addWidget(main, 1)
        self.setCentralWidget(root)

    def _make_ai_page(self):
        page = QWidget()
        page.setObjectName("transparent")
        layout = QVBoxLayout(page)
        layout.setContentsMargins(6, 2, 6, 0)
        layout.setSpacing(11)

        hero = BannerSurface("banner-hero.png", radius=28, veil=132, opacity=0.52)
        hero.setObjectName("hero")
        hero.setMinimumHeight(218)
        self.hero = hero
        hero_layout = QHBoxLayout(hero)
        hero_layout.setContentsMargins(34, 16, 34, 16)
        hero_layout.setSpacing(30)
        self.hero_logo = QLabel()
        self.hero_logo.setAlignment(Qt.AlignCenter)
        self.hero_logo.setPixmap(transparent_pixmap(ASSETS / "logo-mark.png", 168, 141))
        self.hero_logo.setFixedSize(168, 141)
        self.hero_logo.setAccessibleName(ASSISTANT_NAME)
        hero_layout.addWidget(self.hero_logo)
        hero_text = QVBoxLayout()
        hero_text.setSpacing(4)
        hero_text.addStretch(1)
        self.ene_title = QLabel(ASSISTANT_NAME)
        self.ene_title.setObjectName("eneTitle")
        self.ene_title.setLayoutDirection(Qt.LeftToRight)
        ene_font = self._font(46, QFont.Bold)
        ene_font.setLetterSpacing(QFont.AbsoluteSpacing, 12)
        self.ene_title.setFont(ene_font)
        hero_text.addWidget(self.ene_title)
        self.ene_subtitle = QLabel("")
        self.ene_subtitle.setObjectName("eneSubtitle")
        hero_text.addWidget(self.ene_subtitle)
        self.ene_tagline = QLabel("")
        self.ene_tagline.setObjectName("heroTagline")
        self.ene_tagline.setWordWrap(True)
        hero_text.addWidget(self.ene_tagline)
        self.hero_status = QLabel("")
        self.hero_status.setObjectName("note")
        self.hero_status.setWordWrap(True)
        hero_text.addWidget(self.hero_status)
        hero_text.addStretch(1)
        hero_layout.addLayout(hero_text, 1)
        layout.addWidget(hero)

        self.ask_box = QTextEdit()
        self.ask_box.setObjectName("askBox")
        self.ask_box.setMinimumHeight(84)
        self.ask_box.setMaximumHeight(104)
        self.ask_box.setAccessibleName("ENE request")
        layout.addWidget(self.ask_box)
        row = QHBoxLayout()
        row.setSpacing(12)
        self.attach_btn = QPushButton("")
        self.attach_btn.setObjectName("ghost")
        self.attach_btn.setMinimumHeight(50)
        self.attach_btn.clicked.connect(self.attach_files)
        row.addWidget(self.attach_btn)
        self.voice_btn = QPushButton("")
        self.voice_btn.setObjectName("ghost")
        self.voice_btn.setMinimumHeight(50)
        self.voice_btn.clicked.connect(self.voice_hint)
        row.addWidget(self.voice_btn)
        self.ask_run_btn = QPushButton("")
        self.ask_run_btn.setObjectName("primary")
        self.ask_run_btn.setMinimumHeight(50)
        self.ask_run_btn.clicked.connect(lambda: self.ask_ene(confirm=False))
        row.addWidget(self.ask_run_btn, 1)
        layout.addLayout(row)
        self.attached_label = QLabel("")
        self.attached_label.setObjectName("muted")
        self.attached_label.setWordWrap(True)
        self.attached_label.hide()
        layout.addWidget(self.attached_label)

        examples_head = QHBoxLayout()
        self.examples_label = QLabel("")
        self.examples_label.setObjectName("examplesLabel")
        examples_head.addWidget(self.examples_label)
        examples_head.addStretch(1)
        self.ai_undo_btn = QPushButton("")
        self.ai_undo_btn.setObjectName("ghostSmall")
        self.ai_undo_btn.setMinimumHeight(36)
        self.ai_undo_btn.clicked.connect(self.undo_ai)
        examples_head.addWidget(self.ai_undo_btn)
        layout.addLayout(examples_head)
        examples_grid = QGridLayout()
        examples_grid.setSpacing(10)
        self.example_buttons = []
        for idx in range(len(EXAMPLES)):
            btn = QPushButton("")
            btn.setObjectName("chip")
            btn.setMinimumHeight(41)
            btn.setSizePolicy(QSizePolicy.Expanding, QSizePolicy.Fixed)
            btn.clicked.connect(lambda _=False, b=btn: self._use_example(b.text()))
            self.example_buttons.append(btn)
            examples_grid.addWidget(btn, idx // 4, idx % 4)
        layout.addLayout(examples_grid)

        confirm_row = QHBoxLayout()
        confirm_row.setSpacing(12)
        self.confirm_btn = QPushButton("")
        self.confirm_btn.setObjectName("primary")
        self.confirm_btn.setMinimumHeight(48)
        self.confirm_btn.clicked.connect(lambda: self.ask_ene(confirm=True))
        self.confirm_btn.hide()
        confirm_row.addWidget(self.confirm_btn, 1)
        self.cancel_btn = QPushButton("")
        self.cancel_btn.setObjectName("ghost")
        self.cancel_btn.setMinimumHeight(48)
        self.cancel_btn.clicked.connect(self.cancel_ene)
        self.cancel_btn.hide()
        confirm_row.addWidget(self.cancel_btn)
        layout.addLayout(confirm_row)

        self.conversation = QTextEdit()
        self.conversation.setObjectName("conversation")
        self.conversation.setReadOnly(True)
        self.conversation.setMinimumHeight(88)
        self.conversation.setAccessibleName("ENE conversation")
        layout.addWidget(self.conversation, 1)
        self.suggestions_row = QHBoxLayout()
        self.suggestions_row.setSpacing(10)
        self.suggestion_buttons = []
        layout.addLayout(self.suggestions_row)
        return page

    def _make_grid_page(self):
        page = QWidget()
        page.setObjectName("transparent")
        layout = QVBoxLayout(page)
        layout.setContentsMargins(6, 2, 6, 0)
        layout.setSpacing(12)
        self.section_label = QLabel("")
        self.section_label.setObjectName("sectionTitle")
        layout.addWidget(self.section_label)
        self.net_notice = QLabel("")
        self.net_notice.setObjectName("muted")
        self.net_notice.setWordWrap(True)
        self.net_notice.hide()
        layout.addWidget(self.net_notice)
        scroll = QScrollArea()
        scroll.setObjectName("transparentScroll")
        scroll.setWidgetResizable(True)
        scroll.setFrameShape(QFrame.NoFrame)
        self.grid_host = QWidget()
        self.grid_host.setObjectName("transparent")
        self.grid = QGridLayout(self.grid_host)
        self.grid.setSpacing(16)
        # حاشية جانبية واسعة حتى لا يغطي شريط التمرير البطاقات أبدًا
        self.grid.setContentsMargins(2, 4, 18, 12)
        scroll.setWidget(self.grid_host)
        layout.addWidget(scroll, 1)
        pager = QHBoxLayout()
        pager.setSpacing(14)
        self.prev_btn = QPushButton("")
        self.prev_btn.setObjectName("ghost")
        self.prev_btn.setMinimumHeight(46)
        self.prev_btn.setMinimumWidth(120)
        self.prev_btn.clicked.connect(lambda: self.set_page(self.page - 1))
        pager.addWidget(self.prev_btn)
        self.page_label = QLabel("")
        self.page_label.setObjectName("muted")
        self.page_label.setAlignment(Qt.AlignCenter)
        pager.addWidget(self.page_label, 1)
        self.next_btn = QPushButton("")
        self.next_btn.setObjectName("ghost")
        self.next_btn.setMinimumHeight(46)
        self.next_btn.setMinimumWidth(120)
        self.next_btn.clicked.connect(lambda: self.set_page(self.page + 1))
        pager.addWidget(self.next_btn)
        layout.addLayout(pager)
        return page

    def _make_form_page(self):
        page = QWidget()
        page.setObjectName("transparent")
        layout = QVBoxLayout(page)
        layout.setContentsMargins(6, 2, 6, 0)
        layout.setSpacing(12)
        head = QHBoxLayout()
        head.setSpacing(12)
        self.back_btn = QPushButton("")
        self.back_btn.setObjectName("ghost")
        self.back_btn.setMinimumHeight(46)
        self.back_btn.clicked.connect(lambda: self.stack.setCurrentWidget(self.grid_page))
        head.addWidget(self.back_btn)
        self.form_title = QLabel("")
        self.form_title.setObjectName("sectionTitle")
        self.form_title.setWordWrap(True)
        head.addWidget(self.form_title, 1)
        self.fav_btn = QPushButton("")
        self.fav_btn.setObjectName("ghost")
        self.fav_btn.setMinimumHeight(46)
        self.fav_btn.clicked.connect(self.toggle_favorite)
        head.addWidget(self.fav_btn)
        layout.addLayout(head)
        self.form_desc = QLabel("")
        self.form_desc.setWordWrap(True)
        self.form_desc.setObjectName("heroTagline")
        layout.addWidget(self.form_desc)
        self.form_note = QLabel("")
        self.form_note.setWordWrap(True)
        self.form_note.setObjectName("note")
        layout.addWidget(self.form_note)
        scroll = QScrollArea()
        scroll.setObjectName("transparentScroll")
        scroll.setWidgetResizable(True)
        scroll.setFrameShape(QFrame.NoFrame)
        panel = QFrame()
        panel.setObjectName("panel")
        panel_layout = QVBoxLayout(panel)
        panel_layout.setContentsMargins(26, 22, 26, 22)
        self.form_host = QWidget()
        self.form_host.setObjectName("transparent")
        self.form_layout = QVBoxLayout(self.form_host)
        self.form_layout.setSpacing(14)
        panel_layout.addWidget(self.form_host)
        scroll.setWidget(panel)
        layout.addWidget(scroll, 1)
        self.run_btn = QPushButton("")
        self.run_btn.setObjectName("primary")
        self.run_btn.setMinimumHeight(56)
        self.run_btn.clicked.connect(self.run_current)
        layout.addWidget(self.run_btn)
        self.output_view = QTextEdit()
        self.output_view.setObjectName("conversation")
        self.output_view.setReadOnly(True)
        self.output_view.setMaximumHeight(170)
        self.output_view.setMinimumHeight(96)
        layout.addWidget(self.output_view)
        return page

    def _make_first_run_page(self):
        page = BannerSurface("banner-hero.png", radius=28, veil=26,
                             banner_fraction=0.60)
        page.setAccessibleName(APP_NAME)
        self.first_run_surface = page
        layout = QVBoxLayout(page)
        layout.setContentsMargins(36, 10, 36, 18)
        layout.setSpacing(9)
        layout.addStretch(5)
        layout.addSpacing(30)
        self.first_title = QLabel("")
        self.first_title.setObjectName("firstTitle")
        self.first_title.setAlignment(Qt.AlignCenter)
        self.first_title.setWordWrap(True)
        layout.addWidget(self.first_title)
        self.first_body = QLabel("")
        self.first_body.setObjectName("firstBody")
        self.first_body.setWordWrap(True)
        self.first_body.setAlignment(Qt.AlignCenter)
        self.first_body.setFixedWidth(780)
        layout.addWidget(self.first_body, alignment=Qt.AlignCenter)
        row = QHBoxLayout()
        row.setSpacing(14)
        row.addStretch(1)
        self.first_ar_btn = QPushButton("العربية")
        self.first_ar_btn.setObjectName("ghost")
        self.first_ar_btn.setMinimumSize(190, 48)
        self.first_ar_btn.clicked.connect(lambda: self.apply_language("ar"))
        row.addWidget(self.first_ar_btn)
        self.first_en_btn = QPushButton("English")
        self.first_en_btn.setObjectName("ghost")
        self.first_en_btn.setMinimumSize(190, 48)
        self.first_en_btn.clicked.connect(lambda: self.apply_language("en"))
        row.addWidget(self.first_en_btn)
        row.addStretch(1)
        layout.addLayout(row)
        theme_row = QHBoxLayout()
        theme_row.setSpacing(12)
        theme_row.addStretch(1)
        self.first_theme_label = QLabel("")
        self.first_theme_label.setObjectName("muted")
        theme_row.addWidget(self.first_theme_label)
        self.first_theme_box = QComboBox()
        self.first_theme_box.setMinimumSize(280, 44)
        self.first_theme_box.currentIndexChanged.connect(
            lambda _i: self._first_theme_changed(self.first_theme_box.currentData()))
        theme_row.addWidget(self.first_theme_box)
        theme_row.addStretch(1)
        layout.addLayout(theme_row)
        start_row = QHBoxLayout()
        start_row.setSpacing(14)
        start_row.addStretch(1)
        self.first_start_btn = QPushButton("")
        self.first_start_btn.setObjectName("primary")
        self.first_start_btn.setMinimumSize(300, 52)
        self.first_start_btn.clicked.connect(self.finish_first_run)
        start_row.addWidget(self.first_start_btn)
        self.first_skip_btn = QPushButton("")
        self.first_skip_btn.setObjectName("ghost")
        self.first_skip_btn.setMinimumSize(190, 52)
        self.first_skip_btn.clicked.connect(self.finish_first_run)
        start_row.addWidget(self.first_skip_btn)
        start_row.addStretch(1)
        layout.addLayout(start_row)
        layout.addStretch(1)
        return page

    def _first_theme_changed(self, name):
        if not name:
            return
        self.store.data["theme"] = name
        self.store.save()
        self.apply_theme()

    def finish_first_run(self):
        self.store.data["first_run_done"] = True
        self.store.save()
        self.stack.setCurrentWidget(self.ai_page)

    def _shortcuts(self):
        QShortcut(QKeySequence("Ctrl+F"), self, activated=lambda: self.search.setFocus())
        QShortcut(QKeySequence("Ctrl+Z"), self, activated=self.undo_last)
        QShortcut(QKeySequence("Ctrl+Return"), self, activated=lambda: self.ask_ene(False))
        QShortcut(QKeySequence("Escape"), self,
                  activated=lambda: self.stack.setCurrentWidget(self.grid_page))

    # ---------- اللغة والمظهر ----------
    def toggle_language(self):
        self.apply_language("en" if self.lang == "ar" else "ar")

    def apply_language(self, lang, save=True):
        self.lang = lang
        if save:
            self.store.data["language"] = lang
            self.store.save()
        rtl = LANGUAGES[lang]["rtl"]
        if hasattr(self, "grid"):
            self.grid.setContentsMargins(18 if rtl else 2, 4, 2 if rtl else 18, 12)
        direction = Qt.RightToLeft if rtl else Qt.LeftToRight
        self.setLayoutDirection(direction)
        app = QApplication.instance()
        if app:
            app.setLayoutDirection(direction)
        # عنوان ENE لاتيني دائمًا ومحاذاته لبداية السطر في الاتجاهين
        self.ene_title.setAlignment(Qt.AlignRight if rtl else Qt.AlignLeft)
        self.ene_subtitle.setText(self.t("assistant_subtitle"))
        self.ene_subtitle.setAlignment(Qt.AlignLeading | Qt.AlignVCenter)
        self.app_tagline.setText(self.t("app_tagline"))
        # محاذاة بداية السطر: يمين للعربي ويسار للإنجليزي، والوسط يبقى وسطًا
        for label in self.findChildren(QLabel):
            align = label.alignment()
            if align & Qt.AlignCenter:
                continue
            label.setAlignment(Qt.AlignLeading | (align & Qt.AlignVertical_Mask))
        self.ene_title.setAlignment(Qt.AlignRight if rtl else Qt.AlignLeft)
        self.ene_subtitle.setAlignment(Qt.AlignLeading | Qt.AlignVCenter)
        for edit in (self.ask_box, self.conversation, self.output_view):
            edit.setAlignment(Qt.AlignRight if rtl else Qt.AlignLeft)
        self.output_label.setLayoutDirection(Qt.LeftToRight)
        self.output_label.setAlignment(Qt.AlignLeft)
        self.nav.setAccessibleName("التنقل" if lang == "ar" else "Navigation")
        self.ask_box.setAccessibleName(
            "طلبك من مساعدك الشخصي" if lang == "ar"
            else "Your request to your personal assistant")
        self.conversation.setAccessibleName(
            "محادثتك مع مساعدك الشخصي" if lang == "ar"
            else "Your conversation with your personal assistant")
        # أسماء المظاهر بلغة الواجهة دائمًا، والقيمة الداخلية ثابتة
        current_theme = self.store.data.get("theme", "داكن")
        self.first_theme_box.blockSignals(True)
        self.first_theme_box.clear()
        for name in THEMES:
            shown = THEME_EN.get(name, name) if lang == "en" else name
            self.first_theme_box.addItem(shown, name)
        idx = self.first_theme_box.findData(current_theme)
        if idx >= 0:
            self.first_theme_box.setCurrentIndex(idx)
        self.first_theme_box.blockSignals(False)
        self.ai_status_label.setText(ai_status_text(lang))
        self.hero_status.setText("●  " + ai_status_text(lang))
        short_labels = {
            "ar": {"catalog": "الكتالوج", "recipes": "الوصفات",
                   "history": "السجل", "settings": "الإعدادات",
                   "privacy": self.t("privacy")},
            "en": {"catalog": "Catalog", "recipes": "Recipes",
                   "history": "History", "settings": "Settings",
                   "privacy": self.t("privacy")},
        }
        for key, btn in self.sidebar_buttons.items():
            btn.setText(short_labels[lang][key])
            btn.setAccessibleName(self.t(key))
            btn.setToolTip(self.t(key))
        self.lang_btn.setText("English" if lang == "ar" else "العربية")
        self.search.setPlaceholderText(self.t("search"))
        self.search.setAccessibleName(self.t("search"))
        self.simple_toggle.setText(self.t("simple_mode"))
        self.undo_btn.setText(self.t("undo"))
        self.output_caption.setText(self.t("output_dir"))
        self.pick_output_btn.setText(self.t("choose"))
        self.ene_tagline.setText(self.t("assistant_tagline"))
        self.examples_label.setText(self.t("examples"))
        for btn, (ar, en) in zip(self.example_buttons, EXAMPLES):
            btn.setText(ar if lang == "ar" else en)
            btn.setAccessibleName(btn.text())
        self.ask_box.setPlaceholderText(self.t("ask_placeholder"))
        self.conversation.setPlaceholderText(self.t("conversation_placeholder"))
        self.output_view.setPlaceholderText(self.t("output_placeholder"))
        self.attach_btn.setText(self.t("attach"))
        self.voice_btn.setText(self.t("voice"))
        self.ask_run_btn.setText(self.t("ask_run"))
        self.confirm_btn.setText(self.t("confirm"))
        self.cancel_btn.setText(self.t("cancel"))
        self.ai_undo_btn.setText(self.t("undo"))
        self.net_notice.setText(self.t("net_notice"))
        self.prev_btn.setText(self.t("prev"))
        self.next_btn.setText(self.t("next"))
        self.back_btn.setText(self.t("back"))
        self.run_btn.setText(self.t("run"))
        self.first_title.setText(self.t("first_run_title"))
        self.first_body.setText(self.t("first_run_body"))
        self.first_theme_label.setText(self.t("theme"))
        self.first_start_btn.setText(self.t("start"))
        self.first_skip_btn.setText(self.t("skip"))
        self.status.setText(self.t("ready"))
        self._rebuild_nav()
        if self.current_tools:
            self._render_page()
        self._update_attached_label()

    def _rebuild_nav(self):
        current = self.current_category
        self.nav.blockSignals(True)
        self.nav.clear()
        ene_label = ASSISTANT_NAME + "\n" + self.t("assistant_subtitle")
        items = [("ENE", ene_label), ("الكل", self.t("all_tools")),
                 ("المفضلة", self.t("favorites")), ("الأخيرة", self.t("recent"))]
        for cat in CATEGORIES:
            items.append((cat, self._cat_label(cat)))
        for key, label in items:
            item = QListWidgetItem("" if key == "ENE" else label)
            item.setData(Qt.UserRole, key)
            item.setTextAlignment(Qt.AlignLeading | Qt.AlignVCenter)
            item.setSizeHint(item.sizeHint().__class__(220, 58 if key == "ENE" else 35))
            self.nav.addItem(item)
            if key == "ENE":
                # عنصر مخصص: الاسم وتحته مساعدك الشخصي، كل في سطره
                host = QWidget()
                host.setObjectName("transparent")
                host.setAttribute(Qt.WA_TransparentForMouseEvents)
                host_layout = QVBoxLayout(host)
                host_layout.setContentsMargins(12, 5, 12, 5)
                host_layout.setSpacing(0)
                name_label = QLabel(ASSISTANT_NAME)
                name_label.setLayoutDirection(Qt.LeftToRight)
                name_label.setAlignment(
                    Qt.AlignRight if self.lang == "ar" else Qt.AlignLeft)
                name_font = self._font(15, QFont.Bold)
                name_font.setLetterSpacing(QFont.AbsoluteSpacing, 3)
                name_label.setFont(name_font)
                sub_label = QLabel(self.t("assistant_subtitle"))
                sub_label.setAlignment(Qt.AlignLeading | Qt.AlignVCenter)
                sub_font = self._font(12)
                sub_font.setPointSizeF(11.5)
                sub_label.setFont(sub_font)
                for lbl in (name_label, sub_label):
                    lbl.setAttribute(Qt.WA_TransparentForMouseEvents)
                    host_layout.addWidget(lbl)
                self._ene_nav_labels = (name_label, sub_label)
                self.nav.setItemWidget(item, host)
            if key == current:
                self.nav.setCurrentItem(item)
        self.nav.blockSignals(False)
        self._paint_ene_nav(current == "ENE")

    def _paint_ene_nav(self, selected):
        labels = getattr(self, "_ene_nav_labels", None)
        if not labels:
            return
        color = getattr(self, "_nav_selected_color", "#06121e") if selected \
            else getattr(self, "_nav_text_color", "#f4f8fc")
        for lbl in labels:
            lbl.setStyleSheet(f"color: {color}; background: transparent;")

    def apply_theme(self):
        name = self.store.data.get("theme", "داكن")
        if self.store.data.get("high_contrast"):
            name = "تباين عال"
        bg, surface, text, accent = THEMES.get(name, THEMES["داكن"])
        if self.store.data.get("accent_custom") and self.store.data.get("accent"):
            accent = self.store.data["accent"]
        self._accent = accent
        dark = _is_dark(bg)
        scale = float(self.store.data.get("font_scale", 1.0) or 1.0)
        base = max(12, round(15 * scale))
        muted = _rgba(text, 0.66)
        faint = _rgba(text, 0.48)
        border = "rgba(255,255,255,0.20)" if dark else _rgba(text, 0.16)
        border_soft = "rgba(255,255,255,0.13)" if dark else _rgba(text, 0.11)
        # زجاج حقيقي: تدرج ضوئي من حافة علوية مضيئة إلى عمق شفاف
        if dark:
            glass = ("qlineargradient(x1:0,y1:0,x2:0.25,y2:1,"
                     "stop:0 rgba(255,255,255,0.115),"
                     "stop:0.45 rgba(255,255,255,0.052),"
                     "stop:1 rgba(143,216,242,0.030))")
            glass_strong = ("qlineargradient(x1:0,y1:0,x2:0.25,y2:1,"
                            "stop:0 rgba(255,255,255,0.165),"
                            "stop:0.5 rgba(255,255,255,0.075),"
                            "stop:1 rgba(143,216,242,0.045))")
            sidebar_bg = ("qlineargradient(x1:0,y1:0,x2:0.2,y2:1,"
                          f"stop:0 {_rgba(surface, 0.86)},"
                          f"stop:0.55 {_rgba(surface, 0.66)},"
                          f"stop:1 {_rgba(bg, 0.78)})")
            input_bg = ("qlineargradient(x1:0,y1:0,x2:0,y2:1,"
                        "stop:0 rgba(0,0,0,0.30),"
                        "stop:1 rgba(255,255,255,0.045))")
        else:
            glass = ("qlineargradient(x1:0,y1:0,x2:0.25,y2:1,"
                     "stop:0 rgba(255,255,255,0.82),"
                     "stop:1 rgba(255,255,255,0.52))")
            glass_strong = ("qlineargradient(x1:0,y1:0,x2:0.25,y2:1,"
                            "stop:0 rgba(255,255,255,0.94),"
                            "stop:1 rgba(255,255,255,0.68))")
            sidebar_bg = ("qlineargradient(x1:0,y1:0,x2:0.2,y2:1,"
                          f"stop:0 {_rgba(surface, 0.90)},"
                          f"stop:1 {_rgba(surface, 0.66)})")
            input_bg = ("qlineargradient(x1:0,y1:0,x2:0,y2:1,"
                        "stop:0 rgba(255,255,255,0.88),"
                        "stop:1 rgba(255,255,255,0.62))")
        hover = _rgba(accent, 0.16)
        primary_text = "#06121e" if dark else "#ffffff"
        primary_bg = ("qlineargradient(x1:0,y1:0,x2:1,y2:1,stop:0 #ffffff,"
                      f"stop:1 {_rgba(accent, 0.55)})" if dark else accent)
        self.root_widget.set_palette(bg, accent)
        sheet = f"""
            QMainWindow {{ background: {bg}; }}
            QDialog {{ background: qlineargradient(x1:0,y1:0,x2:0.4,y2:1,stop:0 {_rgba(surface, 1)},stop:1 {bg}); color: {text};
                font-family: "{self.font_family}", "Segoe UI", "Segoe UI Symbol", "Segoe UI Emoji", Tahoma, Arial, sans-serif;
                font-size: {base}px; }}
            QWidget {{ color: {text};
                font-family: "{self.font_family}", "Segoe UI", "Segoe UI Symbol", "Segoe UI Emoji", Tahoma, Arial, sans-serif;
                font-size: {base}px; }}
            #transparent, #transparentScroll, #bannerSurface, #hero {{
                background: transparent; border: none; }}
            #sidebar {{ background: {sidebar_bg};
                border: 1px solid {border}; border-radius: 28px; }}
            #panel {{ background: {glass};
                border: 1px solid {border}; border-radius: 28px; }}
            #strip {{ background: {glass};
                border: 1px solid {border_soft}; border-radius: 16px; }}
            #statusPill {{ background: qlineargradient(x1:0,y1:0,x2:1,y2:1,
                    stop:0 {_rgba(accent, 0.20)}, stop:1 {_rgba(accent, 0.06)});
                border: 1px solid {_rgba(accent, 0.45)}; border-radius: 16px; }}
            #statusDot {{ color: {accent}; font-size: 11px; }}
            #statusText {{ color: {text}; font-size: {base - 1}px; font-weight: 600; }}
            #appTitle {{ color: {text}; font-size: {round(25 * scale)}px; font-weight: bold; }}
            #eneTitle {{ color: {text}; font-size: {round(46 * scale)}px; font-weight: bold; }}
            #eneSubtitle {{ color: {accent}; font-size: {round(20 * scale)}px; font-weight: bold; }}
            #firstTitle {{ font-size: {round(31 * scale)}px; font-weight: bold; color: {text}; }}
            #sectionTitle {{ font-size: {round(27 * scale)}px; font-weight: bold; color: {text}; }}
            #heroTagline {{ color: {muted}; font-size: {round(17 * scale)}px; }}
            #firstBody {{ color: {muted}; font-size: {round(15.5 * scale)}px; }}
            #muted {{ color: {muted}; }}
            #note {{ color: {accent}; font-weight: 600; }}
            #examplesLabel {{ color: {faint}; font-size: {base - 2}px; font-weight: bold; }}
            QPushButton {{ background: {glass}; color: {text};
                border: 1px solid {border}; border-radius: 16px; padding: 10px 18px; }}
            QPushButton:hover {{ background: {hover}; border-color: {_rgba(accent, 0.55)}; }}
            QPushButton:focus {{ border: 2px solid {accent}; }}
            QPushButton:disabled {{ color: {faint}; border-color: {border_soft}; }}
            #ghost, #ghostSmall {{ background: transparent; }}
            #sideBtn {{ background: transparent; border-color: transparent; padding: 8px 4px; font-size: {base - 1}px; }}
            #sideBtn:hover {{ background: {hover}; border-color: {border_soft}; }}
            #ghost:hover, #ghostSmall:hover {{ background: {hover}; }}
            #chip {{ background: {glass}; border: 1px solid {border_soft};
                border-radius: 22px; padding: 10px 12px;
                font-size: {base - 1}px; }}
            #chip:hover {{ background: {glass_strong};
                border-color: {_rgba(accent, 0.60)}; }}
            #primary {{ background: {primary_bg}; color: {primary_text};
                border: 1px solid rgba(255,255,255,0.85); border-radius: 16px;
                font-weight: bold; font-size: {base + 2}px; padding: 12px 22px; }}
            #primary:hover {{ border: 2px solid {accent}; }}
            #primary:disabled {{ color: {faint}; }}
            QLineEdit, QTextEdit, QComboBox, QSpinBox, QDoubleSpinBox {{
                background: {input_bg}; color: {text};
                border: 1px solid {border}; border-radius: 14px; padding: 10px 14px;
                selection-background-color: {_rgba(accent, 0.45)}; }}
            QLineEdit:focus, QTextEdit:focus, QComboBox:focus,
            QSpinBox:focus, QDoubleSpinBox:focus {{ border: 2px solid {accent}; }}
            #searchBox {{ border-radius: 27px; padding: 10px 22px;
                font-size: {base + 1}px; background: {glass_strong};
                border: 1px solid {border}; }}
            #askBox, #conversation {{ border-radius: 20px; padding: 16px;
                font-size: {base + 1}px; background: {glass};
                border: 1px solid {border}; }}
            #pathField {{ background: transparent; border: none; color: {muted};
                padding: 4px 2px; }}
            QSpinBox::up-button, QDoubleSpinBox::up-button, QSpinBox::down-button, QDoubleSpinBox::down-button {{ width: 26px; background: transparent; border: none; }}
            QComboBox QAbstractItemView {{ background: {surface}; color: {text};
                border: 1px solid {border}; border-radius: 12px; padding: 6px;
                selection-background-color: {hover}; }}
            QCheckBox {{ spacing: 9px; color: {muted}; }}
            QCheckBox::indicator {{ width: 21px; height: 21px; border-radius: 7px;
                border: 1px solid {border}; background: {glass}; }}
            QCheckBox::indicator:checked {{ background: {accent};
                border-color: {accent}; }}
            #nav {{ background: transparent; border: none; outline: none; }}
            #nav::item {{ padding: 0 16px; border-radius: 14px; color: {muted};
                margin: 2px 0; }}
            #nav::item:hover {{ background: {hover}; color: {text}; }}
            #nav::item:selected {{ background: {primary_bg}; color: {primary_text};
                border: 1px solid rgba(255,255,255,0.75); font-weight: bold; }}
            #card {{ background: {glass}; border: 1px solid {border_soft};
                border-radius: 22px; }}
            #card:hover {{ border: 1px solid {_rgba(accent, 0.65)};
                background: {glass_strong}; }}
            #cardTitle {{ font-weight: bold; font-size: {base + 1}px; color: {text}; }}
            #cardDesc {{ color: {muted}; font-size: {base - 2}px; }}
            #cardBadge {{ color: {accent}; font-size: {base - 3}px; font-weight: 600; }}
            QScrollBar:vertical {{ background: transparent; width: 10px;
                margin: 4px 2px; }}
            QScrollBar::handle:vertical {{ background: {_rgba(text, 0.22)};
                border-radius: 5px; min-height: 44px; }}
            QScrollBar::handle:vertical:hover {{ background: {_rgba(accent, 0.55)}; }}
            QScrollBar::add-line:vertical, QScrollBar::sub-line:vertical {{
                height: 0; background: transparent; }}
            QScrollBar:horizontal {{ background: transparent; height: 10px; }}
            QScrollBar::handle:horizontal {{ background: {_rgba(text, 0.22)};
                border-radius: 5px; min-width: 44px; }}
            QScrollBar::add-line:horizontal, QScrollBar::sub-line:horizontal {{
                width: 0; background: transparent; }}
            QMessageBox {{ background: {surface}; }}
        """
        self._sheet = sheet
        self._bg = bg
        self._nav_text_color = text
        self._nav_selected_color = primary_text
        self._paint_ene_nav(self.current_category == "ENE")
        self.setStyleSheet(sheet)
        for dialog in self._dialogs:
            dialog.setStyleSheet(sheet)
            strip = getattr(dialog, "_banner_strip", None)
            if strip is not None:
                strip.set_fade(bg)
        self.hero.set_fade(bg)
        self.first_run_surface.set_fade(bg)
        _glow_shadow(self.hero, accent, blur=46, alpha=64 if dark else 36, dy=6)
        _glow_shadow(self.hero_logo, accent, blur=54, alpha=120 if dark else 70)
        _glow_shadow(self.logo_label, accent, blur=38, alpha=100 if dark else 60)
        _glow_shadow(self.ask_run_btn, accent, blur=34, alpha=90 if dark else 50, dy=4)

    # ---------- ENE ----------
    def _use_example(self, text):
        self.ask_box.setPlainText(text)
        self.ask_box.setFocus()
        if not self.attached_files:
            self.status.setText(self.t("attach"))

    def attach_files(self):
        files, _ = QFileDialog.getOpenFileNames(self, self.t("attach"))
        if files:
            self.attached_files = files
            self._update_attached_label()

    def _update_attached_label(self):
        if self.attached_files:
            names = "، ".join(Path(f).name for f in self.attached_files[:5])
            self.attached_label.setText(names)
            self.attached_label.show()
        else:
            self.attached_label.setText("")
            self.attached_label.hide()

    def voice_hint(self):
        self.ask_box.setFocus()
        self.status.setText(self.t("voice_hint"))
        self.conversation.append(self.t("voice_hint"))

    def ask_ene(self, confirm=False):
        if self.worker and self.worker.isRunning():
            return
        text = self.ask_box.toPlainText().strip()
        if not text and not confirm:
            self.status.setText(self.t("ask_placeholder"))
            return
        Path(self.output_dir).mkdir(parents=True, exist_ok=True)
        if not confirm:
            self.conversation.append(("أنت: " if self.lang == "ar" else "You: ") + text)
        self.ask_run_btn.setEnabled(False)
        self.status.setText(self.t("running"))

        def job():
            return self.assistant.handle(text, files=self.attached_files,
                                         out_dir=self.output_dir,
                                         confirm=confirm, lang=self.lang)
        self.worker = Worker(job, {})
        self.worker.done.connect(self._ene_done)
        self.worker.failed.connect(self._ene_failed)
        self.worker.start()

    def _ene_done(self, outcome):
        self.ask_run_btn.setEnabled(True)
        self.conversation.append(f"{ASSISTANT_NAME}:\n" + outcome["reply"])
        needs_confirm = outcome.get("needs_confirm")
        self.confirm_btn.setVisible(bool(needs_confirm))
        self.cancel_btn.setVisible(bool(needs_confirm))
        self._show_suggestions(outcome.get("suggestions") or [])
        result_obj = outcome.get("result")
        if result_obj:
            self.store.record_use(
                (outcome.get("plan") or {}).get("tool_id", "ai_ask_ene"),
                result_obj.get("outputs", []), result_obj.get("message", ""))
            self.status.setText(self.t("done"))
        else:
            self.status.setText(self.t("ready"))

    def _ene_failed(self, trace):
        self.ask_run_btn.setEnabled(True)
        last = [line for line in trace.strip().splitlines() if line.strip()]
        message = last[-1] if last else self.t("failed")
        self.conversation.append(f"{ASSISTANT_NAME}\n" + message)
        self.status.setText(self.t("failed"))

    def cancel_ene(self):
        outcome = self.assistant.handle("لا" if self.lang == "ar" else "no",
                                        out_dir=self.output_dir, lang=self.lang)
        self.confirm_btn.hide()
        self.cancel_btn.hide()
        self.conversation.append(f"{ASSISTANT_NAME}\n" + outcome["reply"])

    def undo_ai(self):
        removed = self.assistant.undo_last()
        self.status.setText(f"{self.t('undo')}: {removed}")

    def _show_suggestions(self, suggestions):
        while self.suggestions_row.count():
            item = self.suggestions_row.takeAt(0)
            widget = item.widget()
            if widget is not None:
                widget.hide()
                widget.setParent(None)
                widget.deleteLater()
        self.suggestion_buttons = []
        if suggestions:
            label = QLabel(self.t("next_step"))
            label.setObjectName("muted")
            self.suggestions_row.addWidget(label)
        for suggestion in suggestions[:4]:
            btn = QPushButton(suggestion)
            btn.setObjectName("chip")
            btn.setMinimumHeight(40)
            btn.clicked.connect(lambda _=False, s=suggestion: self._use_suggestion(s))
            self.suggestion_buttons.append(btn)
            self.suggestions_row.addWidget(btn)
        self.suggestions_row.addStretch(1)

    def _use_suggestion(self, text):
        self.ask_box.setPlainText(text)
        self.ask_ene(confirm=False)

    # ---------- عرض الأدوات بصفحات محدودة ----------
    def visible_tools(self, tools):
        if self.simple_toggle.isChecked():
            tools = [t for t in tools if not t.advanced]
        return tools

    def show_tools(self, tools, heading=None):
        self.current_tools = self.visible_tools(list(tools))
        self.current_heading = heading or ""
        self.page = 0
        self._render_page()
        self.stack.setCurrentWidget(self.grid_page)

    def set_page(self, page):
        pages = max(1, (len(self.current_tools) + PAGE_SIZE - 1) // PAGE_SIZE)
        self.page = max(0, min(page, pages - 1))
        self._render_page()

    def _render_page(self):
        tools = self.current_tools
        pages = max(1, (len(tools) + PAGE_SIZE - 1) // PAGE_SIZE)
        self.page = max(0, min(self.page, pages - 1))
        while self.grid.count():
            item = self.grid.takeAt(0)
            widget = item.widget()
            if widget is not None:
                widget.hide()
                widget.setParent(None)
                widget.deleteLater()
        heading = self.current_heading
        if not heading or heading in ("كل الأدوات", "All tools"):
            heading = self.t("all_tools")
        self.section_label.setText(self._disp(f"{heading}  ·  {len(tools)}"))
        self.net_notice.setVisible(self.current_category == "تحميل مقاطع")
        favorites = set(self.store.data.get("favorites", []))
        start = self.page * PAGE_SIZE
        page_tools = tools[start:start + PAGE_SIZE]
        if not page_tools:
            empty = QLabel(self.t("empty_favorites")
                           if self.current_category == "المفضلة" else self.t("empty"))
            empty.setObjectName("heroTagline")
            empty.setWordWrap(True)
            self.grid.addWidget(empty, 0, 0, 1, 3)
        for idx, tool in enumerate(page_tools):
            card = QFrame()
            card.setObjectName("card")
            card.setMinimumHeight(182)
            card_layout = QVBoxLayout(card)
            card_layout.setContentsMargins(20, 18, 20, 18)
            card_layout.setSpacing(8)
            star = "★ " if tool.id in favorites else ""
            title = QLabel(star + self._disp(tool.title_for(self.lang)))
            title.setObjectName("cardTitle")
            title.setWordWrap(True)
            desc = QLabel(self._disp(tool.desc_for(self.lang)))
            desc.setObjectName("cardDesc")
            desc.setWordWrap(True)
            desc.setMinimumHeight(42)
            cat_label = self._cat_label(tool.category)
            badges = [cat_label]
            if tool.needs_net:
                badges.append(self.t("needs_net"))
            cat = QLabel("  ·  ".join(badges))
            cat.setObjectName("cardBadge")
            cat.setWordWrap(True)
            open_btn = QPushButton(self.t("open_tool"))
            open_btn.setObjectName("ghost")
            open_btn.setMinimumHeight(42)
            open_btn.setAccessibleName(tool.title_for(self.lang))
            open_btn.clicked.connect(lambda _=False, t=tool: self.open_tool(t))
            card_layout.addWidget(title)
            card_layout.addWidget(desc)
            card_layout.addWidget(cat)
            card_layout.addStretch(1)
            card_layout.addWidget(open_btn)
            self.grid.addWidget(card, idx // 3, idx % 3)
        self.page_label.setText(
            f"{self.t('page')} {self.page + 1} {self.t('of')} {pages}  ·  "
            f"{self.t('showing')} {len(page_tools)} {self.t('of')} {len(tools)}")
        self.prev_btn.setEnabled(self.page > 0)
        self.next_btn.setEnabled(self.page < pages - 1)

    def _on_nav_item(self, item, _previous=None):
        if item is not None:
            self._paint_ene_nav(item.data(Qt.UserRole) == "ENE")
            self.on_category(item.data(Qt.UserRole))

    def on_category(self, name):
        self.current_category = name
        if name == "ENE":
            self.stack.setCurrentWidget(self.ai_page)
            return
        self.search.blockSignals(True)
        self.search.clear()
        self.search.blockSignals(False)
        if name == "الكل":
            self.show_tools(all_tools(), self.t("all_tools"))
        elif name == "المفضلة":
            ids = self.store.data.get("favorites", [])
            self.show_tools([t for t in (tool_by_id(i) for i in ids) if t],
                            self.t("favorites"))
        elif name == "الأخيرة":
            ids = self.store.data.get("recent", [])
            self.show_tools([t for t in (tool_by_id(i) for i in ids) if t],
                            self.t("recent"))
        else:
            self.show_tools([t for t in all_tools() if t.category == name],
                            self._cat_label(name))

    def on_search(self, query):
        if query.strip():
            self.nav.blockSignals(True)
            self.nav.setCurrentItem(None)
            self.nav.blockSignals(False)
            self._paint_ene_nav(False)
            self.show_tools(search_tools(query),
                            "نتائج البحث" if self.lang == "ar" else "Search results")
        else:
            self.on_category(self.current_category)

    def on_simple(self, checked):
        self.store.data["simple_mode"] = checked
        self.store.save()
        self.on_category(self.current_category)

    # ---------- نموذج الأداة ----------
    def open_tool(self, tool):
        self.current_tool = tool
        self.form_title.setText(self._disp(tool.title_for(self.lang)))
        self.form_desc.setText(self._disp(tool.desc_for(self.lang)))
        notes = []
        if tool.needs_net:
            notes.append(self.t("needs_net"))
        elif tool.category == "ذكاء ENE":
            notes.append("●  " + self.t("built_in_ai"))
        if tool.note and self.lang == "ar":
            notes.append(tool.note)
        self.form_note.setText("  ·  ".join(notes))
        fav = tool.id in self.store.data.get("favorites", [])
        self.fav_btn.setText(self.t("remove_favorite") if fav else self.t("add_favorite"))
        while self.form_layout.count():
            item = self.form_layout.takeAt(0)
            widget = item.widget()
            if widget is not None:
                widget.hide()
                widget.setParent(None)
                widget.deleteLater()
            elif item.layout():
                while item.layout().count():
                    sub = item.layout().takeAt(0)
                    sub_widget = sub.widget()
                    if sub_widget is not None:
                        sub_widget.hide()
                        sub_widget.setParent(None)
                        sub_widget.deleteLater()
        self.field_widgets = {}
        saved = self.store.data.get("tool_settings", {}).get(tool.id, {})
        for param in tool.params:
            row = QHBoxLayout()
            row.setSpacing(16)
            label_text = param.get("label_en") if self.lang == "en" else param["label"]
            label = QLabel(self._disp(label_text or param["label"]))
            label.setObjectName("muted")
            label.setMinimumWidth(175)
            label.setMaximumWidth(215)
            label.setWordWrap(True)
            row.addWidget(label)
            widget = self._make_field(param, saved.get(param["name"], param["default"]))
            widget.setSizePolicy(QSizePolicy.Expanding, QSizePolicy.Preferred)
            widget.setAccessibleName(label_text or param["label"])
            row.addWidget(widget, 1)
            if param["kind"] in ("file", "files", "dir"):
                browse = QPushButton(self.t("choose"))
                browse.setObjectName("ghost")
                browse.setMinimumHeight(46)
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
            w.setMinimumHeight(150)
            w.setMaximumHeight(210)
            return w
        if kind == "int":
            w = QSpinBox()
            w.setRange(-100000, 1000000)
            w.setValue(int(value or 0))
            w.setMinimumHeight(46)
            return w
        if kind == "float":
            w = QDoubleSpinBox()
            w.setRange(-1000000, 1000000)
            w.setDecimals(4)
            w.setValue(float(value or 0))
            w.setMinimumHeight(46)
            return w
        if kind == "bool":
            w = QCheckBox()
            w.setChecked(bool(value))
            return w
        if kind == "choice":
            w = QComboBox()
            for val, label in param["choices"]:
                shown = CHOICE_LABEL_EN.get(str(label), str(label)) \
                    if self.lang == "en" else str(label)
                w.addItem(shown, val)
            idx = w.findData(value)
            if idx >= 0:
                w.setCurrentIndex(idx)
            w.setMinimumHeight(46)
            return w
        if kind == "files":
            w = QTextEdit()
            w.setMinimumHeight(84)
            w.setMaximumHeight(110)
            if isinstance(value, list):
                w.setPlainText("\n".join(value))
            w.setPlaceholderText("اختر ملفات وستظهر مساراتها هنا كل ملف في سطر"
                                 if self.lang == "ar" else
                                 "Choose files and their paths will appear here")
            return w
        w = QLineEdit()
        w.setText(str(value or ""))
        w.setMinimumHeight(46)
        if kind == "password":
            w.setEchoMode(QLineEdit.Password)
        return w

    def browse_field(self, param):
        widget = self.field_widgets[param["name"]][1]
        if param["kind"] == "files":
            files, _ = QFileDialog.getOpenFileNames(
                self, self.t("choose"), "", param["filter"] or "كل الملفات (*)")
            if files:
                widget.setPlainText("\n".join(files))
        elif param["kind"] == "dir":
            folder = QFileDialog.getExistingDirectory(self, self.t("choose"))
            if folder:
                widget.setText(folder)
        else:
            file, _ = QFileDialog.getOpenFileName(
                self, self.t("choose"), "", param["filter"] or "كل الملفات (*)")
            if file:
                widget.setText(file)

    def collect_values(self):
        values = {}
        for name, (param, widget) in self.field_widgets.items():
            kind = param["kind"]
            if kind == "multiline":
                values[name] = widget.toPlainText()
            elif kind in ("int", "float"):
                values[name] = widget.value()
            elif kind == "bool":
                values[name] = widget.isChecked()
            elif kind == "choice":
                values[name] = widget.currentData()
            elif kind == "files":
                values[name] = [line.strip() for line in
                                widget.toPlainText().splitlines() if line.strip()]
            else:
                values[name] = widget.text().strip()
        return values

    def run_current(self):
        if not self.current_tool or (self.worker and self.worker.isRunning()):
            return
        if self.current_tool.destructive:
            answer = QMessageBox.question(
                self, self.t("confirm_delete_title"),
                self.current_tool.title_for(self.lang),
                QMessageBox.Yes | QMessageBox.No, QMessageBox.No)
            if answer != QMessageBox.Yes:
                return
        values = self.collect_values()
        self.store.save_tool_settings(
            self.current_tool.id,
            {k: v for k, v in values.items()
             if self.field_widgets[k][0]["kind"] != "password"})
        Path(self.output_dir).mkdir(parents=True, exist_ok=True)
        kwargs = dict(values)
        if "out_dir" in inspect.signature(self.current_tool.func).parameters:
            kwargs["out_dir"] = self.output_dir
        self.run_btn.setEnabled(False)
        self.status.setText(self.t("running"))
        self.worker = Worker(self.current_tool.func, kwargs)
        self.worker.done.connect(self.on_done)
        self.worker.failed.connect(self.on_failed)
        self.worker.start()

    def on_done(self, result):
        self.run_btn.setEnabled(True)
        outputs = result.get("outputs", [])
        message = result.get("message", "")
        self.output_view.setPlainText(
            message + f"\n\n{self.t('outputs')}:\n" + "\n".join(outputs))
        self.status.setText(self.t("done"))
        if self.current_tool:
            self.store.record_use(self.current_tool.id, outputs, message)
            if self.current_tool.needs_net:
                self.store.data.setdefault("downloads", []).insert(
                    0, {"message": message, "outputs": outputs})
                self.store.data["downloads"] = self.store.data["downloads"][:50]
                self.store.save()

    def on_failed(self, trace):
        self.run_btn.setEnabled(True)
        last = [line for line in trace.strip().splitlines() if line.strip()]
        self.output_view.setPlainText(last[-1] if last else self.t("failed"))
        self.status.setText(self.t("failed"))

    def toggle_favorite(self):
        if self.current_tool:
            self.store.toggle_favorite(self.current_tool.id)
            self.open_tool(self.current_tool)

    def pick_output(self):
        folder = QFileDialog.getExistingDirectory(self, self.t("output_dir"))
        if folder:
            self.output_dir = folder
            self.output_label.setText(folder)
            self.store.data["output_dir"] = folder
            self.store.save()

    def undo_last(self):
        try:
            removed = self.store.undo_last()
            self.status.setText(f"{self.t('undo')}: {removed}")
        except Exception as exc:
            self.status.setText(str(exc))

    # ---------- سحب وإفلات ----------
    def dragEnterEvent(self, event):
        if event.mimeData().hasUrls():
            event.acceptProposedAction()

    def dropEvent(self, event):
        urls = event.mimeData().urls()
        if not urls:
            return
        paths = [u.toLocalFile() for u in urls if u.toLocalFile()]
        if not paths:
            return
        self.attached_files = paths
        self._update_attached_label()
        suggested = suggest_for_file(paths[0])
        self.show_tools(suggested, self.t("suggested"))
        self.status.setText(f"{self.t('suggested')}: {len(suggested)}")

    # ---------- حوارات ----------
    def _dialog(self, title, width=840, height=720):
        dialog = QDialog(self)
        dialog.setWindowTitle(title)
        dialog.resize(width, height)
        dialog.setMinimumSize(min(width, 640), min(height, 520))
        dialog.setLayoutDirection(self.layoutDirection())
        if getattr(self, "_sheet", None):
            dialog.setStyleSheet(self._sheet)
        self._dialogs.append(dialog)
        return dialog

    def _text_dialog(self, title, text, banner=False):
        dialog = self._dialog(title, 860, 760 if banner else 720)
        outer = QVBoxLayout(dialog)
        outer.setContentsMargins(0, 0, 0, 0)
        outer.setSpacing(0)
        if banner:
            strip = BannerSurface("banner-fade.png", radius=0, veil=18)
            strip.setFixedHeight(196)
            strip.setAccessibleName(APP_NAME)
            if getattr(self, "_bg", None):
                strip.set_fade(self._bg)
            dialog._banner_strip = strip
            outer.addWidget(strip)
        layout = QVBoxLayout()
        layout.setContentsMargins(30, 20, 30, 26)
        layout.setSpacing(14)
        outer.addLayout(layout, 1)
        heading = QLabel(title)
        heading.setObjectName("sectionTitle")
        heading.setAlignment(Qt.AlignLeading | Qt.AlignVCenter)
        layout.addWidget(heading)
        if banner:
            name = QLabel(ASSISTANT_NAME)
            name.setObjectName("eneSubtitle")
            name.setLayoutDirection(Qt.LeftToRight)
            name.setAlignment(Qt.AlignRight if self.lang == "ar" else Qt.AlignLeft)
            layout.addWidget(name)
            sub = QLabel(self.t("assistant_subtitle"))
            sub.setObjectName("eneSubtitle")
            sub.setAlignment(Qt.AlignLeading | Qt.AlignVCenter)
            layout.addWidget(sub)
        view = QTextEdit()
        view.setObjectName("conversation")
        view.setReadOnly(True)
        view.setPlainText(text)
        cursor = view.textCursor()
        cursor.select(cursor.SelectionType.Document)
        block = cursor.blockFormat()
        block.setAlignment(Qt.AlignLeading)
        cursor.setBlockFormat(block)
        cursor.clearSelection()
        cursor.movePosition(QTextCursor.MoveOperation.Start)
        view.setTextCursor(cursor)
        view.verticalScrollBar().setValue(0)
        layout.addWidget(view, 1)
        close = QPushButton(self.t("close"))
        close.setObjectName("primary")
        close.setMinimumHeight(50)
        close.clicked.connect(dialog.accept)
        layout.addWidget(close)
        dialog.show()
        return dialog

    def show_catalog(self):
        text = catalog_text(self.lang)
        if self.lang == "ar":
            text = isolate_latin(text.replace("ذكاء ENE", "أدوات الذكاء"))
        return self._text_dialog(self.t("catalog"), text)

    def show_privacy(self):
        return self._text_dialog(self.t("privacy"),
                                 PRIVACY_EN if self.lang == "en" else PRIVACY_AR,
                                 banner=True)

    def show_history(self):
        lines = []
        for entry in self.store.data.get("history", []):
            tool = tool_by_id(entry.get("tool", ""))
            title = tool.title_for(self.lang) if tool else entry.get("tool")
            lines.append(entry.get("when", "")[:16].replace("T", "  "))
            lines.append(self._disp(title or ""))
            lines.append(entry.get("message", "")[:200])
            lines.append("")
        return self._text_dialog(self.t("history"), "\n".join(lines) or self.t("empty"))

    def show_recipes(self):
        dialog = self._dialog(self.t("recipes"), 780, 780)
        layout = QVBoxLayout(dialog)
        layout.setContentsMargins(28, 24, 28, 24)
        layout.setSpacing(14)
        heading = QLabel(self.t("recipes"))
        heading.setObjectName("sectionTitle")
        heading.setAlignment(Qt.AlignLeading | Qt.AlignVCenter)
        layout.addWidget(heading)
        intro = QLabel(
            "ابحث واختر أدوات بالترتيب ثم احفظ الوصفة وشغلها على ملفات"
            if self.lang == "ar" else
            "Search and choose tools in order, save the recipe, then run it on files")
        intro.setObjectName("muted")
        intro.setAlignment(Qt.AlignLeading | Qt.AlignVCenter)
        intro.setWordWrap(True)
        layout.addWidget(intro)
        search = QLineEdit()
        search.setObjectName("searchBox")
        search.setMinimumHeight(50)
        search.setPlaceholderText(self.t("search"))
        layout.addWidget(search)
        picker = QListWidget()
        picker.setObjectName("nav")
        picker.setSelectionMode(QListWidget.MultiSelection)
        layout.addWidget(picker, 1)

        def refill(query=""):
            picker.clear()
            found = search_tools(query)[:200] if query.strip() else all_tools()[:200]
            for tool in found:
                item = QListWidgetItem(self._disp(tool.title_for(self.lang)))
                item.setData(Qt.UserRole, tool.id)
                picker.addItem(item)
        refill()
        search.textChanged.connect(refill)
        name_field = QLineEdit()
        name_field.setMinimumHeight(48)
        name_field.setPlaceholderText(self.t("recipe_name"))
        layout.addWidget(name_field)
        saved_list = QListWidget()
        saved_list.setObjectName("nav")
        saved_list.setMaximumHeight(150)
        for recipe in self.store.data.get("recipes", []):
            item = QListWidgetItem(recipe["name"])
            item.setData(Qt.UserRole, recipe)
            saved_list.addItem(item)
        layout.addWidget(saved_list)

        def save_recipe():
            steps = [i.data(Qt.UserRole) for i in picker.selectedItems()]
            if not steps or not name_field.text().strip():
                QMessageBox.warning(dialog, self.t("recipes"), self.t("empty"))
                return
            self.store.data.setdefault("recipes", []).append(
                {"name": name_field.text().strip(), "steps": steps})
            self.store.save()
            QMessageBox.information(dialog, self.t("done"), self.t("done"))

        def run_saved():
            item = saved_list.currentItem()
            if not item:
                QMessageBox.warning(dialog, self.t("recipes"), self.t("empty"))
                return
            files, _ = QFileDialog.getOpenFileNames(dialog, self.t("attach"))
            if not files:
                return
            Path(self.output_dir).mkdir(parents=True, exist_ok=True)
            try:
                result = run_recipe(item.data(Qt.UserRole)["steps"], files, self.output_dir)
                QMessageBox.information(dialog, self.t("done"), result["message"])
            except Exception as exc:
                QMessageBox.warning(dialog, self.t("failed"), str(exc))

        save_btn = QPushButton(self.t("save_recipe"))
        save_btn.setObjectName("ghost")
        save_btn.setMinimumHeight(50)
        save_btn.clicked.connect(save_recipe)
        layout.addWidget(save_btn)
        run_btn = QPushButton(self.t("run_recipe"))
        run_btn.setObjectName("primary")
        run_btn.setMinimumHeight(52)
        run_btn.clicked.connect(run_saved)
        layout.addWidget(run_btn)
        dialog.show()
        return dialog

    def show_settings(self):
        dialog = self._dialog(self.t("settings"), 780, 860)
        layout = QVBoxLayout(dialog)
        layout.setContentsMargins(34, 28, 34, 28)
        layout.setSpacing(16)
        head_row = QHBoxLayout()
        head_row.setSpacing(18)
        settings_logo = QLabel()
        settings_logo.setAlignment(Qt.AlignCenter)
        settings_logo.setPixmap(transparent_pixmap(ASSETS / "logo-mark.png", 84, 70))
        settings_logo.setFixedSize(84, 70)
        settings_logo.setAccessibleName(APP_NAME)
        head_row.addWidget(settings_logo)
        head_text = QVBoxLayout()
        head_text.setSpacing(2)
        heading = QLabel(self.t("settings"))
        heading.setObjectName("sectionTitle")
        heading.setAlignment(Qt.AlignLeading | Qt.AlignVCenter)
        head_text.addWidget(heading)
        sub_name = QLabel(ASSISTANT_NAME)
        sub_name.setObjectName("eneSubtitle")
        sub_name.setLayoutDirection(Qt.LeftToRight)
        sub_name.setAlignment(Qt.AlignRight if self.lang == "ar" else Qt.AlignLeft)
        head_text.addWidget(sub_name)
        sub_desc = QLabel(self.t("assistant_subtitle"))
        sub_desc.setObjectName("eneSubtitle")
        sub_desc.setAlignment(Qt.AlignLeading | Qt.AlignVCenter)
        head_text.addWidget(sub_desc)
        head_row.addLayout(head_text, 1)
        layout.addLayout(head_row)
        sub = QLabel("●  " + ai_status_text(self.lang))
        sub.setObjectName("note")
        sub.setAlignment(Qt.AlignLeading | Qt.AlignVCenter)
        layout.addWidget(sub)

        def field_row(label_text, widget):
            row = QHBoxLayout()
            row.setSpacing(18)
            label = QLabel(label_text)
            label.setObjectName("muted")
            label.setAlignment(Qt.AlignLeading | Qt.AlignVCenter)
            label.setMinimumWidth(210)
            row.addWidget(label)
            widget.setMinimumHeight(50)
            row.addWidget(widget, 1)
            layout.addLayout(row)
            return widget

        lang_box = QComboBox()
        lang_box.addItem("العربية", "ar")
        lang_box.addItem("English", "en")
        lang_box.setCurrentIndex(0 if self.lang == "ar" else 1)
        field_row(self.t("language"), lang_box)
        theme_box = QComboBox()
        for name in THEMES:
            theme_box.addItem(THEME_EN.get(name, name) if self.lang == "en" else name, name)
        idx = theme_box.findData(self.store.data.get("theme", "داكن"))
        if idx >= 0:
            theme_box.setCurrentIndex(idx)
        field_row(self.t("theme"), theme_box)
        font_box = QDoubleSpinBox()
        font_box.setRange(0.85, 1.6)
        font_box.setSingleStep(0.05)
        font_box.setValue(float(self.store.data.get("font_scale", 1.0) or 1.0))
        font_box.setAlignment(Qt.AlignCenter)
        field_row(self.t("font_size"), font_box)
        contrast_box = QCheckBox(self.t("high_contrast"))
        contrast_box.setChecked(bool(self.store.data.get("high_contrast")))
        contrast_box.setMinimumHeight(44)
        layout.addWidget(contrast_box)

        def pick_color():
            color = QColorDialog.getColor(
                QColor(self.store.data.get("accent") or "#8fd8f2"), dialog)
            if color.isValid():
                self.store.data["accent"] = color.name()
                self.store.data["accent_custom"] = True
                self.store.save()
                self.apply_theme()

        color_btn = QPushButton(self.t("custom_color"))
        color_btn.setObjectName("ghost")
        color_btn.setMinimumHeight(50)
        color_btn.clicked.connect(pick_color)
        layout.addWidget(color_btn)

        def apply():
            self.store.data["theme"] = theme_box.currentData()
            self.store.data["font_scale"] = font_box.value()
            self.store.data["high_contrast"] = contrast_box.isChecked()
            self.store.save()
            self.apply_language(lang_box.currentData())
            self.apply_theme()

        apply_btn = QPushButton(self.t("apply"))
        apply_btn.setObjectName("primary")
        apply_btn.setMinimumHeight(56)
        apply_btn.clicked.connect(apply)
        layout.addWidget(apply_btn)

        def backup():
            folder = QFileDialog.getExistingDirectory(dialog, self.t("backup"))
            if folder:
                target = self.store.backup(folder)
                QMessageBox.information(dialog, self.t("done"), str(target))

        def restore():
            file, _ = QFileDialog.getOpenFileName(
                dialog, self.t("restore"), "", "JSON (*.json)")
            if file:
                self.store.restore(file)
                self.apply_language(self.store.data.get("language", "ar"), save=False)
                self.apply_theme()
                QMessageBox.information(dialog, self.t("done"), self.t("done"))

        update_title = QLabel(self.t("updates"))
        update_title.setObjectName("sectionTitle")
        update_title.setAlignment(Qt.AlignLeading | Qt.AlignVCenter)
        layout.addWidget(update_title)
        version_label = QLabel(self.t("current_version") + "\n" + VERSION)
        version_label.setObjectName("note")
        version_label.setAlignment(Qt.AlignLeading | Qt.AlignVCenter)
        layout.addWidget(version_label)
        auto_box = QCheckBox(self.t("auto_update"))
        auto_box.setChecked(bool(self.store.data.get("auto_update", True)))
        auto_box.setMinimumHeight(44)

        def toggle_auto(checked):
            self.store.data["auto_update"] = bool(checked)
            self.store.save()

        auto_box.toggled.connect(toggle_auto)
        layout.addWidget(auto_box)
        update_status = QLabel("")
        update_status.setObjectName("note")
        update_status.setWordWrap(True)
        update_status.setAlignment(Qt.AlignLeading | Qt.AlignVCenter)
        layout.addWidget(update_status)
        update_row = QHBoxLayout()
        update_row.setSpacing(14)
        check_btn = QPushButton(self.t("check_updates"))
        check_btn.setObjectName("ghost")
        check_btn.setMinimumHeight(50)
        install_btn = QPushButton(self.t("update_now"))
        install_btn.setObjectName("primary")
        install_btn.setMinimumHeight(50)
        install_btn.setVisible(bool(self._pending_update))
        if self._pending_update:
            update_status.setText(
                self.t("update_available") + "\n"
                + self._pending_update["version"])
        check_btn.clicked.connect(
            lambda: self.check_updates(status_label=update_status,
                                       action_btn=install_btn))
        install_btn.clicked.connect(
            lambda: self.install_update(status_label=update_status))
        update_row.addWidget(check_btn, 1)
        update_row.addWidget(install_btn, 1)
        layout.addLayout(update_row)

        backup_row = QHBoxLayout()
        backup_row.setSpacing(14)
        backup_btn = QPushButton(self.t("backup"))
        backup_btn.setObjectName("ghost")
        backup_btn.setMinimumHeight(50)
        backup_btn.clicked.connect(backup)
        backup_row.addWidget(backup_btn, 1)
        restore_btn = QPushButton(self.t("restore"))
        restore_btn.setObjectName("ghost")
        restore_btn.setMinimumHeight(50)
        restore_btn.clicked.connect(restore)
        backup_row.addWidget(restore_btn, 1)
        layout.addLayout(backup_row)
        layout.addStretch(1)
        dialog.show()
        return dialog

def _force_utf8_stdio():
    """وحدة تحكم ويندوز قد تكون cp1252 فتنهار طباعة العربية وتعلّق العملية.

    نعيد ضبط الإخراج إلى UTF-8 مع الاستبدال، ونتجاهل غياب وحدة
    التحكم أصلًا في تطبيق النافذة المجمّع.
    """
    for stream in (sys.stdout, sys.stderr):
        try:
            if stream is not None:
                stream.reconfigure(encoding="utf-8", errors="replace")
        except Exception:
            pass


def self_test(out_json, shot_png):
    """فحص ذاتي للملف التنفيذي نفسه: واجهة وعدد وبحث وتنفيذ ولقطة.

    النتيجة تكتب دائمًا في ملف JSON بترميز UTF-8 صريح، ولا يطبع على
    وحدة التحكم إلا نص ASCII، وتخرج العملية فورًا برمز واضح حتى لو
    وقع استثناء، فلا تبقى الواجهة حية أبدًا.
    """
    _force_utf8_stdio()
    import json as _json
    import tempfile as _tempfile
    checks = {"version": VERSION, "ok": False}
    app = None
    window = None
    try:
        from core.common import ffmpeg_available
        from core.registry import search_tools as _search
        checks["frozen"] = updater.is_frozen()
        if updater.is_frozen():
            updater.cleanup_after_update()
        app = QApplication(sys.argv)
        app.setApplicationName(APP_NAME)
        tmp = _tempfile.mkdtemp(prefix="energy-selftest-")
        store = Store(tmp)
        store.data["first_run_done"] = True
        store.data["auto_update"] = False
        store.save()
        window = MainWindow(store)
        window.show()
        app.processEvents()
        checks["window_title"] = window.windowTitle()
        assert window.windowTitle() == APP_NAME
        checks["ene_first_screen"] = window.stack.currentWidget() is window.ai_page
        assert checks["ene_first_screen"]
        assert window.ene_title.text() == ASSISTANT_NAME
        tools = all_tools()
        checks["tool_count"] = len(tools)
        assert len(tools) >= 10046, len(tools)
        checks["ffmpeg_bundled"] = ffmpeg_available()
        assert checks["ffmpeg_bundled"], "media engine missing"
        checks["arabic_search"] = len(_search("دمج مستندات"))
        assert checks["arabic_search"] > 0
        checks["english_search"] = len(_search("merge pdf"))
        assert checks["english_search"] > 0
        from PySide6.QtGui import QRawFont as _QRawFont
        _raw = _QRawFont.fromFont(window._font(12))
        checks["font_family"] = window.font_family
        checks["font_missing_chars"] = [
            c for c in FONT_REQUIRED_CHARS
            if not _raw.supportsCharacter(ord(c))]
        assert not checks["font_missing_chars"], checks["font_missing_chars"]

        def run(tool_id, **overrides):
            tool = tool_by_id(tool_id)
            assert tool is not None, tool_id
            kwargs = {p["name"]: overrides.get(p["name"], p["default"])
                      for p in tool.params}
            if "out_dir" in inspect.signature(tool.func).parameters:
                kwargs["out_dir"] = tmp
            outcome = tool.func(**kwargs)
            assert isinstance(outcome, dict) and outcome.get("outputs"), tool_id
            for output in outcome["outputs"]:
                assert Path(output).exists() and Path(output).stat().st_size > 0
            return outcome

        checks["tool_executed"] = run("password_gen")["outputs"][0].split("/")[-1]
        text = ("الطاقة المتجددة مصدر نظيف للكهرباء. "
                "تقلل الانبعاثات وتحفظ البيئة للأجيال القادمة. "
                "تتطور تقنياتها كل عام وتصبح أرخص وأكفأ.")
        checks["ai_tool_executed"] = run(
            "ai-summarize-text-ratio50", text=text)["outputs"][0].split("/")[-1]
        outcome = window.assistant.handle(
            "ولد كلمة مرور قوية", files=[], out_dir=tmp, lang="ar")
        assert outcome
        checks["ene_request_ok"] = True
        window.stack.setCurrentWidget(window.ai_page)
        app.processEvents()
        pixmap = window.grab()
        assert not pixmap.isNull() and pixmap.save(str(shot_png))
        checks["screenshot_bytes"] = Path(shot_png).stat().st_size
        assert checks["screenshot_bytes"] > 10000
        checks["ok"] = True
    except BaseException as exc:  # لا نترك العملية حية مهما حدث
        checks["ok"] = False
        checks["error"] = ascii(exc)
        checks["traceback"] = ascii(traceback.format_exc())
    finally:
        try:
            Path(out_json).write_text(
                _json.dumps(checks, ensure_ascii=False, indent=2),
                encoding="utf-8")
        except Exception:
            pass
        try:
            print("ENERGY SELF TEST OK" if checks.get("ok")
                  else "ENERGY SELF TEST FAILED", flush=True)
        except Exception:
            pass
        try:
            if window is not None:
                window.close()
                window.deleteLater()
            if app is not None:
                app.processEvents()
                app.quit()
        except Exception:
            pass
    return 0 if checks.get("ok") else 1


def main():
    _force_utf8_stdio()
    if "--version" in sys.argv:
        print(VERSION)
        return 0
    if "--self-test" in sys.argv:
        idx = sys.argv.index("--self-test")
        out_json = sys.argv[idx + 1] if len(sys.argv) > idx + 1 else "self-test.json"
        shot = sys.argv[idx + 2] if len(sys.argv) > idx + 2 else "self-test.png"
        code = self_test(out_json, shot)
        # خروج قسري فوري: خيوط Qt أو المحدّث لا تبقي العملية حية أبدًا.
        try:
            sys.stdout.flush()
            sys.stderr.flush()
        except Exception:
            pass
        os._exit(code)
    if updater.is_frozen():
        updater.cleanup_after_update()
    app = QApplication(sys.argv)
    app.setApplicationName(APP_NAME)
    window = MainWindow()
    window.show()
    return app.exec()

if __name__ == "__main__":
    raise SystemExit(main())
