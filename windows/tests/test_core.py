# -*- coding: utf-8 -*-
import os, sys, json, zipfile, tempfile, unittest, subprocess
from pathlib import Path
def _energy_root():
    # جذر المشروع هو أول مجلد أب يحوي حزمة core، على ويندوز ولينكس
    # سواء شُغّلت الاختبارات من الجذر أو من مجلد tests أو عبر اكتشاف.
    for parent in Path(__file__).resolve().parents:
        if (parent / "core" / "__init__.py").is_file():
            return parent
    return Path(__file__).resolve().parent.parent


sys.path.insert(0, str(_energy_root()))

from core import pdf_tools as pdf, archive_tools as arc, image_tools as img
from core import file_tools as fil, text_tools as txt, quick_tools as qk
from core.common import ffmpeg_available

class Base(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.dir = Path(self.tmp.name)
        self.out = self.dir / "out"; self.out.mkdir()

    def tearDown(self):
        self.tmp.cleanup()

    def make_pdf(self, name="a.pdf", pages=3, text="Hello workshop"):
        import pymupdf
        doc = pymupdf.open()
        for i in range(pages):
            page = doc.new_page()
            page.insert_text((72, 100), f"{text} page {i+1}", fontsize=16)
        p = self.dir / name; doc.save(str(p)); doc.close()
        return str(p)

    def make_image(self, name="im.png", size=(400, 300), color=(200, 60, 60)):
        from PIL import Image
        p = self.dir / name
        Image.new("RGB", size, color).save(p)
        return str(p)

class TestFont(unittest.TestCase):
    def test_bundled_font_covers_arabic_latin_and_symbols(self):
        # عيب ويندوز الحقيقي: الخط العربي وحده رسم الإنجليزية مربعات.
        # نقرأ خريطة الحروف مباشرة بمكتبة قياسية، بلا واجهة ولا خطوط نظام.
        import struct
        font = _energy_root() / "assets" / "ENERGY-Sans.ttf"
        self.assertTrue(font.exists(), font)
        data = font.read_bytes()
        tables = {}
        for i in range(struct.unpack(">H", data[4:6])[0]):
            off = 12 + i * 16
            tag = data[off:off + 4].decode("latin1")
            tables[tag] = struct.unpack(">II", data[off + 8:off + 16])
        cmap_off, _ = tables["cmap"]
        covered = set()
        for i in range(struct.unpack(">H", data[cmap_off + 2:cmap_off + 4])[0]):
            sub = cmap_off + struct.unpack(
                ">I", data[cmap_off + 8 + i * 8:cmap_off + 12 + i * 8])[0]
            fmt = struct.unpack(">H", data[sub:sub + 2])[0]
            if fmt == 12:
                groups = struct.unpack(">I", data[sub + 12:sub + 16])[0]
                for g in range(groups):
                    start, end, _glyph = struct.unpack(
                        ">III", data[sub + 16 + g * 12:sub + 28 + g * 12])
                    covered.update(range(start, end + 1))
            elif fmt == 4:
                seg_count = struct.unpack(">H", data[sub + 6:sub + 8])[0] // 2
                ends = struct.unpack(
                    f">{seg_count}H", data[sub + 14:sub + 14 + seg_count * 2])
                starts_off = sub + 16 + seg_count * 2
                starts = struct.unpack(
                    f">{seg_count}H", data[starts_off:starts_off + seg_count * 2])
                for start, end in zip(starts, ends):
                    if end != 0xFFFF:
                        covered.update(range(start, end + 1))
        required = "ENERGYeneABCxyzمساعدكالشخصي0123456789●★←→✓•·«»…—\\/:_-"
        missing = [c for c in required if ord(c) not in covered]
        self.assertEqual(missing, [])


class TestPdf(Base):
    def test_merge_split_extract(self):
        a, b = self.make_pdf("a.pdf", 2), self.make_pdf("b.pdf", 3)
        r = pdf.merge([a, b], str(self.out))
        import pymupdf
        self.assertEqual(len(pymupdf.open(r["outputs"][0])), 5)
        r = pdf.split_each(a, str(self.out))
        self.assertEqual(len(r["outputs"]), 2)
        r = pdf.split_ranges(b, str(self.out), ranges="1-2;3")
        self.assertEqual(len(r["outputs"]), 2)
        r = pdf.extract_pages(b, str(self.out), pages="2-3")
        self.assertEqual(len(pymupdf.open(r["outputs"][0])), 2)
        r = pdf.delete_pages(b, str(self.out), pages="1")
        self.assertEqual(len(pymupdf.open(r["outputs"][0])), 2)
        r = pdf.reverse_pages(b, str(self.out))
        self.assertIn("page 3", pymupdf.open(r["outputs"][0])[0].get_text())
        r = pdf.reorder_pages(b, str(self.out), order="3,1")
        self.assertEqual(len(pymupdf.open(r["outputs"][0])), 2)

    def test_rotate_blank_crop_resize(self):
        a = self.make_pdf()
        import pymupdf
        r = pdf.rotate_pages(a, str(self.out), angle=90)
        self.assertEqual(pymupdf.open(r["outputs"][0])[0].rotation, 90)
        r = pdf.add_blank_pages(a, str(self.out), count=2)
        self.assertEqual(len(pymupdf.open(r["outputs"][0])), 5)
        r = pdf.crop_margins(a, str(self.out), margin=40)
        self.assertLess(pymupdf.open(r["outputs"][0])[0].rect.width, 595)
        r = pdf.resize_pages(a, str(self.out), page_size="A5")
        self.assertAlmostEqual(pymupdf.open(r["outputs"][0])[0].rect.width, 420, delta=2)

    def test_create_and_convert(self):
        im1, im2 = self.make_image("1.png"), self.make_image("2.png", color=(0, 0, 200))
        r = pdf.images_to_pdf([im1, im2], str(self.out))
        import pymupdf
        self.assertEqual(len(pymupdf.open(r["outputs"][0])), 2)
        r = pdf.text_to_pdf("سطر أول\nسطر ثان", str(self.out), title="عنوان")
        self.assertTrue(Path(r["outputs"][0]).exists())
        a = self.make_pdf()
        r = pdf.to_images(a, str(self.out), dpi=80)
        self.assertEqual(len(r["outputs"]), 3)
        r = pdf.extract_text(a, str(self.out))
        self.assertIn("Hello workshop", Path(r["outputs"][0]).read_text(encoding="utf-8"))
        for fn, ext in [(pdf.to_word, ".docx"), (pdf.to_excel, ".xlsx"),
                        (pdf.to_pptx, ".pptx"), (pdf.to_html, ".html")]:
            r = fn(a, str(self.out))
            self.assertTrue(r["outputs"][0].endswith(ext))
            self.assertGreater(os.path.getsize(r["outputs"][0]), 100)

    def test_office_to_pdf(self):
        from docx import Document
        d = Document(); d.add_paragraph("مرحبا بالعالم")
        wp = self.dir / "w.docx"; d.save(str(wp))
        self.assertTrue(Path(pdf.word_to_pdf(str(wp), str(self.out))["outputs"][0]).exists())
        from openpyxl import Workbook
        wb = Workbook(); wb.active.append(["أ", "ب"]); wb.active.append([1, 2])
        xp = self.dir / "x.xlsx"; wb.save(str(xp)); wb.close()
        self.assertTrue(Path(pdf.excel_to_pdf(str(xp), str(self.out))["outputs"][0]).exists())
        from core.preset_tools import read_document_text
        self.assertIn("أ", read_document_text(str(xp)))
        # على ويندوز يفشل هذا الحذف بـ WinError 32 إن بقي المصنف مفتوحًا
        xp.unlink()
        self.assertFalse(xp.exists())
        from pptx import Presentation
        prs = Presentation(); slide = prs.slides.add_slide(prs.slide_layouts[6])
        box = slide.shapes.add_textbox(0, 0, 3000000, 500000)
        box.text_frame.text = "شريحة"
        pp = self.dir / "p.pptx"; prs.save(str(pp))
        self.assertTrue(Path(pdf.pptx_to_pdf(str(pp), str(self.out))["outputs"][0]).exists())
        tp = self.dir / "t.txt"; tp.write_text("نص تجريبي", encoding="utf-8")
        self.assertTrue(Path(pdf.txt_file_to_pdf(str(tp), str(self.out))["outputs"][0]).exists())
        cp = self.dir / "c.csv"; cp.write_text("a,b\n1,2\n", encoding="utf-8")
        self.assertTrue(Path(pdf.csv_to_pdf(str(cp), str(self.out))["outputs"][0]).exists())
        hp = self.dir / "h.html"; hp.write_text("<p>مرحبا</p>", encoding="utf-8")
        self.assertTrue(Path(pdf.html_to_pdf(str(hp), str(self.out))["outputs"][0]).exists())

    def test_annotate_sign_watermark_numbers(self):
        a = self.make_pdf()
        sig = self.make_image("sig.png", (200, 90), (255, 255, 255))
        for r in [pdf.annotate_text(a, str(self.out), text="ملاحظة"),
                  pdf.annotate_lines(a, str(self.out)),
                  pdf.highlight_text(a, str(self.out), term="Hello"),
                  pdf.add_shape(a, str(self.out), shape_kind="circle"),
                  pdf.sticky_note(a, str(self.out), text="تنبيه"),
                  pdf.sign_with_image(a, str(self.out), sig),
                  pdf.watermark_text(a, str(self.out), text="نسخة"),
                  pdf.watermark_image(a, str(self.out), sig),
                  pdf.page_numbers(a, str(self.out), fmt="of_total"),
                  pdf.header_footer(a, str(self.out), header="رأس", footer="تذييل"),
                  pdf.stamp(a, str(self.out), text="تم")]:
            self.assertTrue(Path(r["outputs"][0]).exists())

    def test_protect_unlock_wrong_password(self):
        a = self.make_pdf()
        r = pdf.protect(a, str(self.out), user_password="secret123")
        protected = r["outputs"][0]
        import pymupdf
        self.assertTrue(pymupdf.open(protected).needs_pass)
        with self.assertRaises(ValueError):
            pdf.unlock(protected, str(self.out), password="wrong")
        r = pdf.unlock(protected, str(self.out), password="secret123")
        self.assertFalse(pymupdf.open(r["outputs"][0]).needs_pass)

    def test_metadata_compare_replace_flatten_form(self):
        a = self.make_pdf("a.pdf", 2)
        b = self.make_pdf("b.pdf", 2, text="Different")
        r = pdf.metadata_edit(a, str(self.out), title="عنواني", author="أيوب")
        self.assertIn("عنواني", pdf.metadata_read(r["outputs"][0], str(self.out))["message"])
        r = pdf.metadata_remove(r["outputs"][0], str(self.out))
        self.assertNotIn("عنواني", pdf.metadata_read(r["outputs"][0], str(self.out))["message"])
        r = pdf.compare(a, b, str(self.out))
        self.assertIn("مختلفة", Path(r["outputs"][0]).read_text(encoding="utf-8"))
        r = pdf.search_replace(a, str(self.out), find="Hello", replace="Welcome")
        import pymupdf
        self.assertIn("Welcome", pymupdf.open(r["outputs"][0])[0].get_text())
        self.assertTrue(Path(pdf.flatten(a, str(self.out))["outputs"][0]).exists())
        self.assertTrue(Path(pdf.repair(a, str(self.out))["outputs"][0]).exists())
        self.assertTrue(Path(pdf.enhance_scan(a, str(self.out), mode="bw")["outputs"][0]).exists())
        self.assertIn("عدد الصفحات", pdf.info(a, str(self.out))["message"])
        with self.assertRaises(ValueError):
            pdf.fill_form(a, str(self.out), values="x=1")

    def test_form_fill_real(self):
        import pymupdf
        doc = pymupdf.open(); page = doc.new_page()
        widget = pymupdf.Widget()
        widget.field_name = "name"; widget.field_type = pymupdf.PDF_WIDGET_TYPE_TEXT
        widget.rect = pymupdf.Rect(72, 72, 300, 100)
        page.add_widget(widget)
        p = self.dir / "form.pdf"; doc.save(str(p)); doc.close()
        self.assertIn("name", Path(pdf.form_fields(str(p), str(self.out))["outputs"][0]).read_text(encoding="utf-8"))
        r = pdf.fill_form(str(p), str(self.out), values="name=أيوب")
        doc = pymupdf.open(r["outputs"][0])
        values = [w.field_value for page in doc for w in page.widgets()]
        self.assertIn("أيوب", values)

    def test_compress_and_split_size_and_extract_images(self):
        im = self.make_image("big.png", (1600, 1200))
        # صورة عشوائية لضغط فعلي
        from PIL import Image
        import random
        random.seed(1)
        noise = Image.frombytes("RGB", (800, 600), bytes(random.randrange(256) for _ in range(800*600*3)))
        noise.save(self.dir / "noise.jpg", quality=95)
        r = pdf.images_to_pdf([str(self.dir / "noise.jpg")], str(self.out))
        big = r["outputs"][0]
        r = pdf.compress(big, str(self.out), level="strong")
        self.assertLess(r["after"], r["before"])
        r = pdf.split_by_size(big, str(self.out), max_mb=0.2)
        self.assertGreaterEqual(len(r["outputs"]), 1)
        r = pdf.extract_images(big, str(self.out))
        self.assertGreaterEqual(len(r["outputs"]), 1)
        with self.assertRaises(ValueError):
            pdf.merge([big], str(self.out))
        with self.assertRaises(FileNotFoundError):
            pdf.merge([big, str(self.dir / "nope.pdf")], str(self.out))

class TestArchive(Base):
    def setUp(self):
        super().setUp()
        (self.dir / "one.txt").write_text("واحد", encoding="utf-8")
        sub = self.dir / "sub"; sub.mkdir()
        (sub / "two.txt").write_text("اثنان", encoding="utf-8")
        self.files = [str(self.dir / "one.txt"), str(sub)]

    def test_zip_roundtrip_and_slip(self):
        r = arc.create_zip(self.files, str(self.out), level=9)
        archive = r["outputs"][0]
        self.assertIn("one.txt", arc.list_contents(archive, str(self.out))["message"])
        self.assertIn("سليم", arc.test_integrity(archive, str(self.out))["message"])
        r = arc.extract(archive, str(self.out))
        names = [Path(p).name for p in r["outputs"]]
        self.assertIn("one.txt", names); self.assertIn("two.txt", names)
        # أرشيف خبيث بمسار هارب
        evil = self.dir / "evil.zip"
        with zipfile.ZipFile(evil, "w") as z:
            z.writestr("../evil.txt", "x")
        with self.assertRaises(ValueError):
            arc.extract(str(evil), str(self.out))
        self.assertFalse((self.dir / "evil.txt").exists())

    def test_tar_formats_and_single(self):
        for fmt in ["tar", "gz", "bz2", "xz"]:
            r = arc.create_tar(self.files, str(self.out), fmt=fmt)
            r2 = arc.extract(r["outputs"][0], str(self.out))
            self.assertGreaterEqual(len(r2["outputs"]), 2)
        for fmt in ["gz", "bz2", "xz"]:
            r = arc.compress_single(str(self.dir / "one.txt"), str(self.out), fmt=fmt)
            r2 = arc.extract(r["outputs"][0], str(self.out))
            self.assertEqual(Path(r2["outputs"][0]).read_text(encoding="utf-8"), "واحد")

    def test_password_zip_and_selected_and_split(self):
        r = arc.create_zip_password(self.files, str(self.out), password="pw12345")
        archive = r["outputs"][0]
        with self.assertRaises(Exception):
            arc.extract(archive, str(self.out), password="wrong")
        r = arc.extract(archive, str(self.out), password="pw12345")
        self.assertGreaterEqual(len(r["outputs"]), 2)
        r = arc.create_zip(self.files, str(self.out))
        r2 = arc.extract_selected(r["outputs"][0], str(self.out), selected="one.txt")
        self.assertEqual(len(r2["outputs"]), 1)
        r = arc.split_archive(r["outputs"][0], str(self.out), part_mb=0.001)
        self.assertGreaterEqual(len(r["outputs"]), 1)

class TestImages(Base):
    def test_all_image_tools(self):
        from PIL import Image
        a = self.make_image("a.png", (800, 600))
        b = self.make_image("b.jpg", (600, 600), (0, 120, 0))
        for fmt in ["jpg", "png", "webp", "bmp", "tiff", "gif"]:
            r = img.convert([a], str(self.out), fmt=fmt)
            self.assertTrue(r["outputs"][0].endswith("." + fmt))
        r = img.resize([a], str(self.out), width=400)
        self.assertEqual(Image.open(r["outputs"][0]).width, 400)
        r = img.resize([a], str(self.out), percent=50)
        self.assertEqual(Image.open(r["outputs"][0]).width, 400)
        r = img.resize_preset([a], str(self.out), preset="انستقرام-مربع")
        self.assertLessEqual(Image.open(r["outputs"][0]).width, 1080)
        r = img.compress_quality([a], str(self.out), quality=40)
        self.assertTrue(Path(r["outputs"][0]).exists())
        r = img.compress_target(b, str(self.out), target_kb=30)
        self.assertLessEqual(os.path.getsize(r["outputs"][0]), 30 * 1024 + 2048)
        r = img.crop([a], str(self.out), ratio="1:1")
        im = Image.open(r["outputs"][0]); self.assertEqual(im.width, im.height)
        r = img.rotate_flip([a], str(self.out), angle=90, flip="horizontal")
        self.assertEqual(Image.open(r["outputs"][0]).width, 600)
        for kind in ["gray", "sepia", "invert", "sharpen", "blur", "contrast", "brightness", "saturation"]:
            self.assertTrue(Path(img.apply_filter([a], str(self.out), kind=kind)["outputs"][0]).exists())
        self.assertTrue(Path(img.add_text(a, str(self.out), text="مرحبا")["outputs"][0]).exists())
        self.assertTrue(Path(img.watermark(a, str(self.out), text="علامة")["outputs"][0]).exists())
        for layout in ["grid", "horizontal", "vertical"]:
            self.assertTrue(Path(img.collage([a, b], str(self.out), layout=layout)["outputs"][0]).exists())
        self.assertIn("المقاس", img.exif_read(a, str(self.out))["message"])
        self.assertTrue(Path(img.exif_remove([a], str(self.out))["outputs"][0]).exists())
        self.assertTrue(Path(img.frame([a], str(self.out), rounded=True)["outputs"][0]).exists())
        r = img.make_ico(a, str(self.out))
        self.assertTrue(r["outputs"][0].endswith(".ico"))
        self.assertIn("800", img.image_info([a], str(self.out))["message"])

class TestFiles(Base):
    def test_hash_compare_rename_copy_trash(self):
        a = self.dir / "a.txt"; a.write_text("محتوى", encoding="utf-8")
        b = self.dir / "b.txt"; b.write_text("محتوى", encoding="utf-8")
        c = self.dir / "c.txt"; c.write_text("غيره", encoding="utf-8")
        self.assertEqual(len(fil.hash_file(str(a), str(self.out))["digest"]), 64)
        self.assertTrue(fil.compare_files(str(a), str(b), str(self.out))["same"])
        self.assertFalse(fil.compare_files(str(a), str(c), str(self.out))["same"])
        r = fil.batch_rename([str(a), str(b)], str(self.out), pattern="ملف-{n}")
        self.assertEqual(len(r["outputs"]), 2)
        r = fil.copy_or_move([str(a)], str(self.out))
        self.assertTrue(Path(r["outputs"][0]).exists())
        trash = self.dir / "trash"
        victim = self.dir / "victim.txt"; victim.write_text("x", encoding="utf-8")
        fil.trash_delete([str(victim)], str(trash))
        self.assertFalse(victim.exists())
        fil.trash_restore(str(trash))
        self.assertTrue(victim.exists())

    def test_dupes_large_list_cleanup_organize(self):
        (self.dir / "x.bin").write_bytes(b"A" * 5000)
        (self.dir / "y.bin").write_bytes(b"A" * 5000)
        (self.dir / "z.bin").write_bytes(b"B" * 9000)
        (self.dir / "junk.tmp").write_bytes(b"")
        (self.dir / "pic.jpg").write_bytes(b"123")
        r = fil.find_duplicates(str(self.dir), str(self.out))
        self.assertEqual(r["groups"], 1)
        r = fil.large_files(str(self.dir), str(self.out), min_mb=0.001)
        self.assertIn("ملف كبير", r["message"])
        r = fil.list_folder(str(self.dir), str(self.out), search="x", sort_by="size")
        self.assertIn("x.bin", r["message"])
        r = fil.cleanup_suggest(str(self.dir), str(self.out))
        self.assertIn("اقتراح", r["message"])
        r = fil.organize_folder(str(self.dir), str(self.out))
        self.assertGreater(len(r["outputs"]), 0)
        self.assertTrue((self.out / "صور").exists())

    def test_split_join_encrypt_info_watch_smart(self):
        data = self.dir / "data.bin"; data.write_bytes(os.urandom(300000))
        r = fil.split_file(str(data), str(self.out), part_mb=0.05)
        first = [p for p in r["outputs"] if p.endswith(".001")][0]
        joined_dir = self.dir / "joined"; joined_dir.mkdir()
        r = fil.join_parts(first, str(joined_dir))
        self.assertEqual(Path(r["outputs"][0]).read_bytes(), data.read_bytes())
        secret = self.dir / "s.txt"; secret.write_text("سر", encoding="utf-8")
        r = fil.encrypt_file(str(secret), str(self.out), password="pw")
        enc = r["outputs"][0]
        with self.assertRaises(ValueError):
            fil.decrypt_file(enc, str(self.out), password="wrong")
        r = fil.decrypt_file(enc, str(self.out), password="pw")
        self.assertEqual(Path(r["outputs"][0]).read_text(encoding="utf-8"), "سر")
        self.assertIn("البصمة", fil.file_info(str(secret), str(self.out))["message"])
        watch_in = self.dir / "watch"; watch_in.mkdir()
        (watch_in / "w.jpg").write_bytes(b"123")
        r = fil.watch_folder(str(watch_in), str(self.out), action="organize", seconds=1)
        self.assertGreaterEqual(len(r["outputs"]), 1)
        r = fil.smart_rename([str(secret)], str(self.out))
        self.assertTrue(Path(r["outputs"][0]).exists())

class TestTextQuick(Base):
    def test_text_tools(self):
        self.assertIn("الكلمات: 3", txt.count("واحد اثنان ثلاثة", str(self.out))["message"])
        self.assertEqual(Path(txt.clean("أ   ب\n\nج", str(self.out))["outputs"][0]).read_text(encoding="utf-8"), "أ ب\nج")
        self.assertIn("HELLO", Path(txt.change_case("hello", str(self.out))["outputs"][0]).read_text(encoding="utf-8"))
        r = txt.dedupe_sort("ب\nأ\nب", str(self.out))
        self.assertEqual(Path(r["outputs"][0]).read_text(encoding="utf-8"), "أ\nب")
        self.assertIn("فروقات", txt.diff_texts("أ", "ب", str(self.out))["message"])
        enc = Path(txt.codec("مرحبا", str(self.out))["outputs"][0]).read_text(encoding="utf-8")
        dec = Path(txt.codec(enc, str(self.out), kind="base64_decode")["outputs"][0]).read_text(encoding="utf-8")
        self.assertEqual(dec, "مرحبا")
        for kind in ["url_encode", "hex_encode"]:
            self.assertTrue(Path(txt.codec("a b", str(self.out), kind=kind)["outputs"][0]).exists())
        r = txt.extract_contacts("زر https://example.com وراسل a@b.com واتصل 0551234567", str(self.out))
        self.assertIn("إيميلات 1", r["message"])
        self.assertIn("صالح", txt.json_tool('{"a":1}', str(self.out))["message"])
        with self.assertRaises(ValueError):
            txt.json_tool("{bad", str(self.out))
        cp = self.dir / "c.csv"; cp.write_text("a,b\n1,2\n", encoding="utf-8")
        jp = txt.csv_to_json(str(cp), str(self.out))["outputs"][0]
        self.assertEqual(json.loads(Path(jp).read_text(encoding="utf-8"))[0]["a"], "1")
        back = txt.json_to_csv(jp, str(self.out))["outputs"][0]
        self.assertTrue(Path(back).exists())
        self.assertTrue(Path(txt.csv_preview(str(cp), str(self.out))["outputs"][0]).exists())
        self.assertIn("<h1>", Path(txt.markdown_to_html("# عنوان", str(self.out))["outputs"][0]).read_text(encoding="utf-8"))
        self.assertEqual(Path(txt.markdown_to_text("# عنوان", str(self.out))["outputs"][0]).read_text(encoding="utf-8"), "عنوان")
        self.assertIn("أ", txt.word_frequency("أ أ ب", str(self.out))["message"])
        self.assertIn("1", txt.find_replace_text("أ ب", str(self.out), find="ب", replace="ج")["message"])
        self.assertTrue(Path(txt.reverse_lines("1\n2", str(self.out))["outputs"][0]).exists())
        f1 = self.dir / "1.txt"; f1.write_text("أ", encoding="utf-8")
        f2 = self.dir / "2.txt"; f2.write_text("ب", encoding="utf-8")
        self.assertTrue(Path(txt.merge_text_files([str(f1), str(f2)], str(self.out))["outputs"][0]).exists())
        self.assertEqual(len(txt.split_text("\n".join(str(i) for i in range(120)), str(self.out), lines_per=50)["outputs"]), 3)
        enc_file = self.dir / "e.txt"; enc_file.write_bytes("مرحبا".encode("cp1256"))
        r = txt.convert_encoding(str(enc_file), str(self.out), from_enc="cp1256", to_enc="utf-8")
        self.assertEqual(Path(r["outputs"][0]).read_text(encoding="utf-8"), "مرحبا")

    def test_quick_tools(self):
        self.assertTrue(Path(qk.make_qr("https://example.com", str(self.out))["outputs"][0]).exists())
        self.assertTrue(Path(qk.make_barcode("123456", str(self.out))["outputs"][0]).exists())
        r = qk.password_gen(str(self.out), length=20, count=3)
        self.assertTrue(all(len(l) == 20 for l in r["message"].splitlines()))
        self.assertIn("-", qk.passphrase_gen(str(self.out))["message"])
        r = qk.secure_note_save("عنوان", "سر جدا", "pw", str(self.out))
        opened = qk.secure_note_open(r["outputs"][0], str(self.out), "pw")
        self.assertIn("سر جدا", Path(opened["outputs"][0]).read_text(encoding="utf-8"))
        self.assertAlmostEqual(qk.convert_unit(1, "length", "كيلومتر", "متر", str(self.out))["value"], 1000)
        self.assertAlmostEqual(qk.convert_unit(100, "temperature", "مئوية", "فهرنهايت", str(self.out))["value"], 212)
        self.assertIn("الحجم الكلي", qk.storage_calc(10, 5, str(self.out))["message"])
        self.assertIn("ثانية", qk.download_time_calc(100, 50, str(self.out))["message"])
        self.assertIn("النظام", qk.device_info(str(self.out))["message"])
        self.assertIn("المتاح", qk.disk_info(str(self.dir), str(self.out))["message"])
        self.assertIn("46", qk.color_convert("#2e7d6b", str(self.out))["message"])
        self.assertIn("يوم", qk.date_calc("2000-01-01", str(self.out), target="2000-01-11")["message"])
        self.assertEqual(len(qk.hash_text("أ", str(self.out))["message"]), 64)
        self.assertEqual(len(qk.make_uuid(str(self.out), count=2)["message"].splitlines()), 2)
        self.assertTrue(qk.random_numbers(str(self.out))["message"])
        self.assertIn("المؤقت", qk.timer_plan(5, str(self.out))["message"])

@unittest.skipUnless(ffmpeg_available(), "محرك الوسائط غير متوفر")
class TestMedia(Base):
    def test_media_tools(self):
        from core import media_tools as med
        from core.common import find_ffmpeg
        video = self.dir / "v.mp4"
        subprocess.run([find_ffmpeg(), "-y", "-f", "lavfi", "-i", "testsrc=duration=3:size=320x240:rate=10",
                        "-f", "lavfi", "-i", "sine=frequency=440:duration=3",
                        "-shortest", str(video)], capture_output=True, check=True)
        self.assertIn("المدة", med.media_info(str(video), str(self.out))["message"])
        self.assertTrue(Path(med.trim(str(video), str(self.out), start="0", duration="1")["outputs"][0]).exists())
        self.assertTrue(Path(med.merge_media([str(video), str(video)], str(self.out))["outputs"][0]).exists())
        self.assertTrue(Path(med.convert_media(str(video), str(self.out), fmt="mkv")["outputs"][0]).exists())
        self.assertTrue(Path(med.compress_media(str(video), str(self.out), level="strong")["outputs"][0]).exists())
        audio = med.extract_audio(str(video), str(self.out))["outputs"][0]
        self.assertTrue(Path(audio).exists())
        self.assertTrue(Path(med.mute(str(video), str(self.out))["outputs"][0]).exists())
        self.assertTrue(Path(med.replace_audio(str(video), audio, str(self.out))["outputs"][0]).exists())
        self.assertGreaterEqual(len(med.extract_frames(str(video), str(self.out), every_seconds=1)["outputs"]), 2)
        self.assertTrue(Path(med.frame_at(str(video), str(self.out), at="1")["outputs"][0]).exists())
        self.assertTrue(Path(med.make_gif(str(video), str(self.out), duration=2)["outputs"][0]).exists())
        self.assertTrue(Path(med.change_speed(str(video), str(self.out), factor=2)["outputs"][0]).exists())
        self.assertTrue(Path(med.change_volume(audio, str(self.out), percent=150)["outputs"][0]).exists())
        self.assertTrue(Path(med.audio_trim(audio, str(self.out), start="0", duration="1")["outputs"][0]).exists())
        self.assertTrue(Path(med.normalize_audio(audio, str(self.out))["outputs"][0]).exists())

class TestRegistrySettings(Base):
    def test_registry_complete(self):
        from core.registry import all_tools, search_tools, suggest_for_file, catalog_text, catalog_numbered, CATEGORIES
        tools = all_tools()
        self.assertGreaterEqual(len(tools), 10000)
        self.assertEqual(len({t.id for t in tools}), len(tools))
        for cat in CATEGORIES:
            self.assertTrue(any(t.category == cat for t in tools), cat)
        self.assertTrue(search_tools("دمج"))
        self.assertTrue(suggest_for_file("x.pdf"))
        self.assertIn(str(len(tools)), catalog_text())
        self.assertIn("دمج مستندات", catalog_numbered())

    def test_settings_recipes_templates(self):
        from core.settings import Store
        from core.recipes import run_recipe
        store = Store(self.dir / "store")
        self.assertTrue(store.toggle_favorite("pdf_merge"))
        store.record_use("pdf_merge", [], "تم")
        self.assertEqual(store.data["recent"][0], "pdf_merge")
        target = store.backup(self.dir / "backup")
        store2 = Store(self.dir / "store2")
        store2.restore(target)
        self.assertIn("pdf_merge", store2.data["favorites"])
        im = self.make_image("r.png")
        r = run_recipe(["images_to_pdf", "pdf_page_numbers"], [im], str(self.out))
        self.assertTrue(Path(r["outputs"][0]).exists())
        from core.registry import tool_by_id
        a, b = self.make_pdf("a.pdf", 1), self.make_pdf("b.pdf", 1)
        r = tool_by_id("tpl_lectures").func(files=[a, b], out_dir=str(self.out))
        self.assertTrue(Path(r["outputs"][0]).exists())
        r = tool_by_id("tpl_homework").func(files=[im], out_dir=str(self.out))
        self.assertTrue(Path(r["outputs"][0]).exists())
        r = tool_by_id("tpl_send").func(file=a, out_dir=str(self.out), target_mb=5)
        self.assertTrue(Path(r["outputs"][0]).exists())

    def test_empty_and_corrupt(self):
        bad = self.dir / "bad.pdf"; bad.write_bytes(b"not a pdf")
        with self.assertRaises(Exception):
            pdf.merge([str(bad), str(bad)], str(self.out))
        with self.assertRaises(ValueError):
            pdf.text_to_pdf("", str(self.out))
        with self.assertRaises(ValueError):
            arc.create_zip([], str(self.out))

if __name__ == "__main__":
    unittest.main()
