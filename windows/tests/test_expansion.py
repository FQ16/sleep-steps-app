# -*- coding: utf-8 -*-
"""اختبارات توسعة ENERGY: كل أداة مسجلة مختبرة، والرخيصة منفذة كلها."""
import inspect, json, subprocess, sys, tempfile, unittest
from pathlib import Path

def _energy_root():
    # جذر المشروع هو أول مجلد أب يحوي حزمة core، على ويندوز ولينكس
    # سواء شُغّلت الاختبارات من الجذر أو من مجلد tests أو عبر اكتشاف.
    for parent in Path(__file__).resolve().parents:
        if (parent / "core" / "__init__.py").is_file():
            return parent
    return Path(__file__).resolve().parent.parent


sys.path.insert(0, str(_energy_root()))

from core.registry import all_tools, tool_by_id, search_tools, count_breakdown
from core.common import ffmpeg_available, find_ffmpeg

SAMPLE_TEXT = ("التعلم العميق هو فرع من الذكاء الاصطناعي يعتمد على الشبكات العصبية. "
               "الشبكة العصبية هي نموذج حسابي مستوحى من الدماغ. "
               "تستخدم النماذج في الترجمة والتعرف على الصور وتلخيص النصوص. "
               "Hello World 123 https://example.com name@example.com #وسم")

class TestRegistryGenerative(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tools = all_tools()

    def test_count_and_breakdown(self):
        self.assertGreaterEqual(len(self.tools), 10000)
        breakdown = count_breakdown()
        self.assertEqual(breakdown["total"], len(self.tools))
        self.assertEqual(sum(breakdown["categories"].values()), len(self.tools))
        self.assertEqual(sum(breakdown["families"].values()), len(self.tools))

    def test_every_entry_is_real(self):
        ids = [t.id for t in self.tools]
        self.assertEqual(len(ids), len(set(ids)), "معرفات مكررة")
        for tool in self.tools:
            self.assertTrue(callable(tool.func), tool.id)
            self.assertTrue(tool.title.strip(), tool.id)
            self.assertTrue(tool.title_en.strip(), tool.id)
            self.assertTrue(tool.desc.strip(), tool.id)
            self.assertTrue(tool.category.strip(), tool.id)
            self.assertTrue(tool.family.strip(), tool.id)
            self.assertTrue(tool.tags.strip(), tool.id)
            signature = inspect.signature(tool.func)
            params = signature.parameters
            has_kwargs = any(p.kind == inspect.Parameter.VAR_KEYWORD
                             for p in params.values())
            for param in tool.params:
                self.assertTrue(
                    has_kwargs or param["name"] in params,
                    f"{tool.id}: معلمة {param['name']} غير موجودة في الدالة")
            if not has_kwargs:
                for name, p in params.items():
                    if p.default is inspect.Parameter.empty:
                        self.assertTrue(
                            name == "out_dir" or
                            any(param["name"] == name for param in tool.params),
                            f"{tool.id}: وسيط مطلوب {name} بلا معلمة واجهة")

    def test_search_arabic_and_english(self):
        self.assertTrue(search_tools("تحويل متر إلى كيلومتر"))
        self.assertTrue(search_tools("convert meter to kilometer"))
        self.assertTrue(search_tools("تلخيص"))
        self.assertTrue(search_tools("summarize"))
        self.assertEqual(search_tools("كلمة-غير-موجودة-أبدًا-12345"), [])

class TestCheapExecution(unittest.TestCase):
    """تنفيذ فعلي لكل أداة رخيصة: وحدات ونصوص وحاسبات ومولدات وترميز وألوان وذكاء مدمج."""

    def test_execute_every_cheap_tool(self):
        cheap_categories = {"حاسبات ومحولات", "نصوص", "أدوات سريعة", "ذكاء ENE"}
        executed = 0
        failures = []
        with tempfile.TemporaryDirectory() as tmp:
            out = Path(tmp) / "out"
            out.mkdir()
            for tool in all_tools():
                if tool.category not in cheap_categories:
                    continue
                if tool.needs_net:
                    continue
                kinds = {p["kind"] for p in tool.params}
                if kinds & {"file", "files", "dir"}:
                    continue
                if tool.id in ("note_save", "note_open"):
                    continue
                kwargs = {}
                for param in tool.params:
                    value = param["default"]
                    if value in ("", None):
                        if param["name"] == "key":
                            value = "مفتاح-سري"
                        elif param["name"] == "expected":
                            value = "0" * 64
                        elif param["kind"] in ("text", "multiline"):
                            if param["name"] in ("text_a", "text_b"):
                                value = SAMPLE_TEXT
                            elif param["name"] == "find":
                                value = "الذكاء"
                            elif param["name"] == "replace":
                                value = "العقل"
                            elif tool.id.startswith("date-") or param["name"] != "text":
                                value = ""
                            elif tool.id == "txt_json":
                                value = '{"name": "Sara", "score": 95}'
                            elif tool.id == "barcode_make":
                                value = "ABC-12345"
                            else:
                                value = SAMPLE_TEXT
                        elif param["kind"] == "password":
                            value = "كلمة-مرور-قوية"
                    kwargs[param["name"]] = value
                if "out_dir" in inspect.signature(tool.func).parameters:
                    kwargs["out_dir"] = str(out)
                try:
                    result = tool.func(**kwargs)
                    self.assertIsInstance(result, dict, tool.id)
                    self.assertIn("message", result, tool.id)
                    for output in result.get("outputs", []):
                        self.assertTrue(Path(output).exists(),
                                        f"{tool.id}: مخرج غير موجود {output}")
                    executed += 1
                except Exception as exc:
                    failures.append(f"{tool.id}: {type(exc).__name__}: {exc}")
                    if len(failures) >= 25:
                        break
        self.assertEqual(failures, [], "\n".join(failures))
        self.assertGreaterEqual(executed, 7000)

class Fixtures:
    @classmethod
    def make(cls, root):
        root = Path(root)
        cls.dir = root
        cls.out = root / "out"; cls.out.mkdir(exist_ok=True)
        import pymupdf
        doc = pymupdf.open()
        for i in range(3):
            page = doc.new_page()
            page.insert_text((72, 100),
                             f"Deep learning page {i + 1}. Neural networks learn from data.",
                             fontsize=14)
        cls.pdf = str(root / "doc.pdf"); doc.save(cls.pdf); doc.close()
        from PIL import Image, ImageDraw
        cls.images = []
        for idx, color in enumerate([(200, 60, 60), (60, 120, 200)]):
            im = Image.new("RGB", (320, 240), (255, 255, 255))
            draw = ImageDraw.Draw(im)
            draw.ellipse([80, 40, 240, 200], fill=color)
            p = root / f"im{idx}.png"; im.save(p); cls.images.append(str(p))
        cls.jpg = str(root / "photo.jpg")
        Image.new("RGB", (320, 240), (90, 160, 90)).save(cls.jpg)
        from docx import Document
        d = Document(); d.add_heading("عنوان تجريبي", 1)
        d.add_paragraph("التعلم العميق هو فرع من الذكاء الاصطناعي. الشبكة العصبية هي نموذج حسابي.")
        cls.docx = str(root / "doc.docx"); d.save(cls.docx)
        from openpyxl import Workbook
        wb = Workbook(); ws = wb.active
        ws.append(["الاسم", "الدرجة"]); ws.append(["سارة", 95]); ws.append(["عمر", 88])
        cls.xlsx = str(root / "sheet.xlsx"); wb.save(cls.xlsx)
        from pptx import Presentation
        prs = Presentation(); slide = prs.slides.add_slide(prs.slide_layouts[6])
        box = slide.shapes.add_textbox(100000, 100000, 4000000, 1000000)
        box.text_frame.text = "شريحة تجريبية عن الذكاء"
        cls.pptx = str(root / "slides.pptx"); prs.save(cls.pptx)
        cls.txt = str(root / "note.txt")
        Path(cls.txt).write_text(SAMPLE_TEXT + "\nسطر أخير للاختبار.", encoding="utf-8")
        cls.md = str(root / "note.md")
        Path(cls.md).write_text("# عنوان\n\nنص **مهم** للاختبار.", encoding="utf-8")
        cls.html = str(root / "page.html")
        Path(cls.html).write_text("<h1>عنوان</h1><p>نص الصفحة التجريبي</p>", encoding="utf-8")
        cls.csv = str(root / "data.csv")
        Path(cls.csv).write_text("الاسم,الدرجة\nسارة,95\nعمر,88\n", encoding="utf-8")
        cls.json_file = str(root / "data.json")
        Path(cls.json_file).write_text(
            json.dumps([{"name": "Sara", "score": 95}], ensure_ascii=False), encoding="utf-8")
        import zipfile, tarfile
        cls.zip_file = str(root / "pack.zip")
        with zipfile.ZipFile(cls.zip_file, "w") as z:
            z.write(cls.txt, "note.txt")
        cls.tar_file = str(root / "pack.tar.gz")
        with tarfile.open(cls.tar_file, "w:gz") as t:
            t.add(cls.txt, arcname="note.txt")
        cls.video = cls.audio = None
        ffmpeg = find_ffmpeg()
        if ffmpeg:
            cls.video = str(root / "clip.mp4")
            subprocess.run(
                [ffmpeg, "-y", "-f", "lavfi", "-i",
                 "testsrc=duration=2:size=320x240:rate=15",
                 "-f", "lavfi", "-i", "sine=frequency=440:duration=2",
                 "-shortest", "-c:v", "libx264", "-pix_fmt", "yuv420p",
                 "-c:a", "aac", cls.video],
                capture_output=True, check=True)
            cls.audio = str(root / "sound.mp3")
            subprocess.run(
                [ffmpeg, "-y", "-f", "lavfi", "-i",
                 "sine=frequency=660:duration=2", cls.audio],
                capture_output=True, check=True)
        return cls

def run_tool(tool_id, out_dir, **overrides):
    tool = tool_by_id(tool_id)
    assert tool is not None, tool_id
    kwargs = {}
    for param in tool.params:
        kwargs[param["name"]] = overrides.get(param["name"], param["default"])
    if "out_dir" in inspect.signature(tool.func).parameters:
        kwargs["out_dir"] = str(out_dir)
    result = tool.func(**kwargs)
    assert isinstance(result, dict) and result.get("outputs"), tool_id
    for output in result["outputs"]:
        assert Path(output).exists() and Path(output).stat().st_size > 0, \
            f"{tool_id}: مخرج فارغ {output}"
    return result

class TestFileFamiliesSample(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        cls.fx = Fixtures.make(cls.tmp.name)

    @classmethod
    def tearDownClass(cls):
        cls.tmp.cleanup()

    def out(self, name):
        path = Path(self.tmp.name) / name
        path.mkdir(exist_ok=True)
        return path

    def test_image_matrix_and_presets(self):
        fx = self.fx
        for tool in all_tools():
            if tool.family == "تحويل صور" and "quality" not in tool.id:
                run_tool(tool.id, self.out("img-matrix"), files=[fx.images[0]])
        samples = [
            "img-size-instagram-square-crop", "img-size-youtube-thumb-fit",
            "img-size-print-a4-300-pad", "img-scale-50", "img-width-160",
            "img-height-160", "img-filter-gray", "img-filter-sepia",
            "img-filter-blur-50", "img-filter-warm-65", "img-filter-vignette-80",
            "img-filter-duotone", "img-rotate-90", "img-flip-horizontal",
            "img-crop-16x9-center", "img-crop-1x1-top_left", "img-frame-24-b07d2b",
            "img-text-bottom-48", "img-watermark-90-40", "img-collage-grid-2-8",
            "img-compress-q55-w800", "img-dpi-300", "img-bg-white-30",
            "img-bg-corner-45", "img-scan-contrast", "img-scan-bw",
            "img-split-2x2", "img-trim-10",
        ]
        for tool_id in samples:
            files = fx.images if "collage" in tool_id else [fx.images[0]]
            run_tool(tool_id, self.out("img-samples"), files=files,
                     file=fx.images[0], text="عنوان تجريبي")
        run_tool("img-target-50kb", self.out("img-target"), file=fx.jpg)

    def test_pdf_presets_sample(self):
        fx = self.fx
        samples = [
            "pdf-resize-a5", "pdf-resize-slide16x9", "pdf-extract-odd",
            "pdf-extract-first_half", "pdf-delete-even", "pdf-rotate-90-all",
            "pdf-rotate-180-odd", "pdf-split-every-2", "pdf-numbers-bottom-of_total-1",
            "pdf-hf-0", "pdf-blank-2-end", "pdf-crop-36", "pdf-compress-medium",
            "pdf-target-5mb", "pdf-images-jpg-150", "pdf-images-png-72",
            "pdf-shape-rect-center-medium", "pdf-note-top-16", "pdf-enhance-contrast",
            "pdf-enhance-gray",
        ]
        for tool_id in samples:
            run_tool(tool_id, self.out("pdf-samples"), file=fx.pdf, text="ملاحظة")
        watermark = [t.id for t in all_tools() if t.id.startswith("pdf-watermark-0-center")][0]
        run_tool(watermark, self.out("pdf-wm"), file=fx.pdf)
        stamp = [t.id for t in all_tools() if t.id.startswith("pdf-stamp-0-")][0]
        run_tool(stamp, self.out("pdf-stamp"), file=fx.pdf)
        run_tool("images-pdf-a4-contain", self.out("images-pdf"), files=fx.images)
        run_tool("pdf-protect-p-nc", self.out("pdf-protect"), file=fx.pdf,
                 password="سر-قوي-123")

    def test_document_matrix_sample(self):
        fx = self.fx
        sources = {"pdf": fx.pdf, "docx": fx.docx, "xlsx": fx.xlsx, "pptx": fx.pptx,
                   "txt": fx.txt, "md": fx.md, "html": fx.html, "csv": fx.csv,
                   "json": fx.json_file}
        for from_fmt, path in sources.items():
            if from_fmt != "txt":
                run_tool(f"doc-convert-{from_fmt}-txt", self.out("doc-matrix"), file=path)
        for to_fmt in ("docx", "pdf", "md", "html", "csv", "json", "xlsx", "pptx"):
            run_tool(f"doc-convert-txt-{to_fmt}", self.out("doc-matrix"), file=fx.txt)
            run_tool(f"text-to-{to_fmt}", self.out("text-to"), text="عنوان\nسطر تجريبي")
        run_tool("encoding-utf-8-cp1256", self.out("encoding"), file=fx.txt)
        run_tool("doc-convert-csv-json", self.out("doc-csv"), file=fx.csv)
        run_tool("doc-convert-json-csv", self.out("doc-json"), file=fx.json_file)

    def test_archive_and_file_presets_sample(self):
        fx = self.fx
        for tool_id in ["archive-create-zip-l6", "archive-create-gz-l9",
                        "archive-create-bz2-l3", "archive-create-xz-l6",
                        "archive-create-tar"]:
            run_tool(tool_id, self.out("archive"), files=[fx.txt, fx.md])
        for tool_id in ["archive-single-gz-l6", "archive-single-xz-l9",
                        "archive-split-1mb", "file-split-1mb"]:
            run_tool(tool_id, self.out("archive-single"), file=fx.txt)
        for tool_id, path in [("archive-extract-zip", fx.zip_file),
                              ("archive-list-zip", fx.zip_file),
                              ("archive-test-zip", fx.zip_file),
                              ("archive-extract-gz", fx.tar_file),
                              ("archive-list-tar", fx.tar_file)]:
            run_tool(tool_id, self.out("archive-action"), file=path, password="")
        run_tool("archive-password-ready", self.out("archive-pw"),
                 files=[fx.txt], password="سر-قوي-123")
        for tool_id in ["file-hash-ready-sha256", "file-rename-0-1",
                        "file-list-name-0", "file-list-ext-pdf",
                        "file-large-1-20", "file-organize-type",
                        "file-organize-month", "file-organize-size"]:
            run_tool(tool_id, self.out("files"), file=fx.txt, files=[fx.txt],
                     folder=str(Path(self.tmp.name)))

    def test_templates_and_recipes_sample(self):
        fx = self.fx
        for tool_id in ["template-cv-docx", "template-invoice-pdf",
                        "template-lecture_notes-md", "template-study_plan-html",
                        "template-meeting_minutes-txt"]:
            run_tool(tool_id, self.out("templates"), text="عنواني")
        run_tool("recipe-images_pdf_compress", self.out("recipes"), files=fx.images)
        run_tool("recipe-pdf_merge_number", self.out("recipes"), files=[fx.pdf, fx.pdf])
        run_tool("recipe-files_zip_hash", self.out("recipes"), files=[fx.txt, fx.md])
        run_tool("recipe-text_clean_pdf", self.out("recipes"), files=[fx.txt])
        if fx.video:
            run_tool("recipe-video_gif_frames", self.out("recipes"), files=[fx.video])

@unittest.skipUnless(ffmpeg_available(), "محرك الوسائط غير متوفر")
class TestMediaCommandsAndSample(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        cls.fx = Fixtures.make(cls.tmp.name)

    @classmethod
    def tearDownClass(cls):
        cls.tmp.cleanup()

    def test_every_media_command_builds(self):
        from core.preset_tools import build_media_command
        checked = 0
        for tool in all_tools():
            spec = getattr(tool.func, "media_spec", None)
            if not spec:
                continue
            kind, preset_dict = spec
            dst = f"/tmp/out.{preset_dict.get('fmt', 'mp4')}"
            if kind == "frames":
                dst = "/tmp/frame-%04d.jpg"
            args = build_media_command(kind, preset_dict, "/tmp/in.mp4", dst,
                                       extra_src="/tmp/in.mp3")
            self.assertTrue(args and "ffmpeg" in Path(args[0]).name, tool.id)
            self.assertIn(dst, args, tool.id)
            self.assertTrue(all(str(a) for a in args), tool.id)
            checked += 1
        self.assertGreaterEqual(checked, 300)

    def test_media_execution_sample(self):
        fx = self.fx
        out = Path(self.tmp.name) / "media-out"; out.mkdir(exist_ok=True)
        video_tools = [
            "video-convert-mp4-mkv-crf23", "video-height-240-mp4",
            "video-compress-w640-crf30", "media-speed-1.5", "media-volume-150",
            "video-mute-mp4", "gif-w320-fps12", "frames-every-1-jpg",
            "frame-at-1", "trim-0-5", "video-reverse", "video-rotate-90",
            "video-crop-1x1", "fade-in-1", "media-grayscale_video",
            "video-blur-8", "video-thumbs-2x2", "extract-audio-mp3-128k",
            "extract-audio-wav-lossless",
        ]
        for tool_id in video_tools:
            run_tool(tool_id, out, file=fx.video)
        audio_tools = [
            "audio-convert-mp3-wav", "audio-mp3-128k", "audio-rate-22050",
            "audio-channels-1", "normalize-mp3", "audio-pitch-1.15",
            "audio-bass-6", "audio-treble-6", "media-echo",
            "media-denoise_audio", "media-waveform", "media-spectrogram",
            "audio-trim-0-5",
        ]
        for tool_id in audio_tools:
            run_tool(tool_id, out, file=fx.audio)
        run_tool("video-replace-audio-ready", out, file=fx.video, audio=fx.audio)
        run_tool("video-merge-mp4", out, files=[fx.video, fx.video])

class TestAIBuiltIn(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        cls.fx = Fixtures.make(cls.tmp.name)

    @classmethod
    def tearDownClass(cls):
        cls.tmp.cleanup()

    def out(self, name):
        path = Path(self.tmp.name) / name
        path.mkdir(exist_ok=True)
        return path

    def test_builtin_text_and_file_tools(self):
        fx = self.fx
        for tool_id in ["ai-summarize-text-ratio30", "ai-key_points-text-n5",
                        "ai-definitions-text-ready", "ai-quiz_mcq-text-n5",
                        "ai-quiz_cloze-text-n5", "ai-flashcards-text-n5",
                        "ai-simplify-text-ready", "ai-classify-text-ready",
                        "ai-smart_title-text-ready", "ai-study_notes-text-ready",
                        "ai_organize_ocr_text"]:
            run_tool(tool_id, self.out("ai-text"), text=SAMPLE_TEXT)
        for tool_id in ["ai_summarize_file", "ai_key_points_file",
                        "ai_definitions_file", "ai_quiz_file", "ai_simplify_file"]:
            run_tool(tool_id, self.out("ai-file"), file=fx.docx)
        result = run_tool("ai_chat_file", self.out("ai-chat"),
                          text="ما هو التعلم العميق؟", file=fx.docx)
        self.assertIn("التعلم", result["message"])
        run_tool("ai_status", self.out("ai-status"))
        run_tool("ai-guide-ar", self.out("ai-guide"))
        run_tool("ai-guide-en", self.out("ai-guide"))

    def test_semantic_duplicates_rename_classify(self):
        library = Path(self.tmp.name) / "library"; library.mkdir(exist_ok=True)
        (library / "a.txt").write_text(
            "الذكاء الاصطناعي والشبكات العصبية والتعلم العميق في الترجمة والصور. " * 4,
            encoding="utf-8")
        (library / "b.txt").write_text(
            "الذكاء الاصطناعي والشبكات العصبية والتعلم العميق في الترجمة والصور الحديثة. " * 4,
            encoding="utf-8")
        (library / "c.txt").write_text(
            "وصفة طبخ الأرز مع الدجاج والبهارات على نار هادئة لمدة ساعة. " * 4,
            encoding="utf-8")
        result = run_tool("ai-semantic-search-5", self.out("ai-search"),
                          folder=str(library), text="الشبكات العصبية")
        self.assertTrue(result.get("hits"))
        result = run_tool("ai-meaning-dupes-0.5", self.out("ai-dupes"),
                          folder=str(library))
        self.assertGreaterEqual(result.get("pairs", 0), 1)
        run_tool("ai_smart_rename", self.out("ai-rename"),
                 files=[str(library / "a.txt")])
        run_tool("ai_classify_folder", self.out("ai-classify"), folder=str(library))

    def test_router_arabic_english_followup_confirm_undo(self):
        from core.ai_tools import ENEAssistant
        fx = self.fx
        out = self.out("ene")
        assistant = ENEAssistant()
        outcome = assistant.handle("اضغط هذا المستند", files=[fx.pdf],
                                   out_dir=str(out), lang="ar")
        self.assertIsNotNone(outcome["result"])
        self.assertTrue(outcome["suggestions"])
        followup = assistant.handle("اضغطه أكثر", out_dir=str(out), lang="ar")
        self.assertIsNotNone(followup["result"])
        images = assistant.handle("حوله لصور", out_dir=str(out), lang="ar")
        self.assertIsNotNone(images["result"])
        removed = assistant.undo_last()
        self.assertGreaterEqual(removed, 1)
        english = ENEAssistant()
        outcome = english.handle("summarize the attached file", files=[fx.docx],
                                 out_dir=str(out), lang="en")
        self.assertIsNotNone(outcome["result"])
        self.assertIn("ENE plan", outcome["reply"])
        # تأكيد قبل الحذف: إلغاء ثم تأكيد
        victim = Path(self.tmp.name) / "victim.txt"
        victim.write_text("ملف للاختبار", encoding="utf-8")
        deleter = ENEAssistant()
        pending = deleter.handle("احذف الملفات", files=[str(victim)],
                                 out_dir=str(out), lang="ar")
        self.assertTrue(pending["needs_confirm"])
        self.assertTrue(victim.exists())
        cancelled = deleter.handle("لا", out_dir=str(out), lang="ar")
        self.assertTrue(victim.exists())
        pending = deleter.handle("احذف الملفات", files=[str(victim)],
                                 out_dir=str(out), lang="ar")
        self.assertTrue(pending["needs_confirm"])
        confirmed = deleter.handle("نعم", out_dir=str(out), lang="ar")
        self.assertIsNotNone(confirmed["result"])
        self.assertFalse(victim.exists())

    def test_no_model_setup_anywhere(self):
        # لا أداة تحتاج نموذجًا ولا إعدادًا: الحقل نفسه محذوف من التعريف
        for tool in all_tools():
            self.assertFalse(hasattr(tool, "needs_model"), tool.id)
            self.assertNotIn("نموذج جهازك", tool.title, tool.id)
        for gone in ("ai_translate", "ai_transcribe",
                     "ai-translate-arabic-english", "ai-transcribe-ar"):
            self.assertIsNone(tool_by_id(gone), gone)

class TestBuiltInAI(unittest.TestCase):
    """كل زر ذكاء ظاهر يعمل فورًا عند أول فتح دون أي إعداد."""

    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        cls.fx = Fixtures.make(cls.tmp.name)

    @classmethod
    def tearDownClass(cls):
        cls.tmp.cleanup()

    def out(self, name):
        path = Path(self.tmp.name) / name
        path.mkdir(exist_ok=True)
        return path

    def test_converted_tools_execute_instantly(self):
        out = self.out("builtin")
        for tool_id in [f"ai-rewrite-{i}" for i in range(8)] + [
                "ai_rewrite", "ai_correct", "ai_explain_simple_model",
                "ai_explain_deep_model", "ai_summarize_model",
                "ai_email_draft", "ai_title_ideas", "ai_continue_writing"]:
            result = run_tool(tool_id, out, text=SAMPLE_TEXT)
            self.assertTrue(result["message"].strip(), tool_id)
            self.assertEqual(result.get("engine"), "built-in", tool_id)
        result = run_tool("ai_chat_model", out, text="مرحبا")
        self.assertIn("ENE", result["message"])
        result = run_tool("ai_status", out)
        self.assertTrue(result.get("available"))
        self.assertEqual(result.get("engine"), "built-in")
        self.assertIn("يعمل الآن", result["message"])
        result = run_tool("ai_chat_file", out, text="ما أهم ما في الملف؟",
                          file=self.fx.docx)
        self.assertEqual(result.get("engine"), "built-in")

    def test_rewrite_tones_and_correction_are_real(self):
        from core.ai_tools import rewrite_text, correct_text, ENEAssistant
        text = "ابي أكتب طلب عشان الموضوع مهم جدا. التعلم العميق هو فرع من الذكاء الاصطناعي."
        formal = rewrite_text(text, "رسمية")
        self.assertIn("أرغب", formal)
        self.assertNotIn("عشان", formal)
        friendly = rewrite_text(text, "ودودة")
        self.assertNotEqual(formal, friendly)
        fixed, changes = correct_text("هاذا لاكن  نص   مكرر مكرر")
        self.assertIn("هذا", fixed)
        self.assertIn("لكن", fixed)
        self.assertGreater(changes, 0)
        # طلب الترجمة يرد بصدق ولا يوجه لأداة محذوفة
        outcome = ENEAssistant().handle("ترجم هذا النص للإنجليزية",
                                        out_dir=str(self.out("chat")))
        self.assertIn("ليست ضمن", outcome["reply"])
        self.assertIsNone(outcome["result"])

if __name__ == "__main__":
    unittest.main()
