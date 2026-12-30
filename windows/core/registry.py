# -*- coding: utf-8 -*-
"""سجل أدوات ENERGY: مصدر واحد يغذي الواجهة والبحث والمفضلة والكتالوج.

العدد صادق: كل مدخل أداة مستقلة بضغطة تنفذ عملية حقيقية مختلفة
أو مهيأة لاستخدام مختلف، ولا يدخل السجل ما لا يعمل.
"""
from . import pdf_tools as pdf, archive_tools as arc, image_tools as img
from . import file_tools as fil, text_tools as txt, media_tools as med
from . import download_tools as dl, quick_tools as qk
from .common import ffmpeg_available, tesseract_available
from .tooldef import (Tool, P, F, FS, DIR, T, ML, I, FL, B, PW, CH,
                      CAT_ARCHIVE, CAT_PDF, CAT_DL, CAT_IMG, CAT_MEDIA,
                      CAT_TEXT, CAT_FILES, CAT_QUICK, CAT_TPL, CAT_CALC,
                      CAT_AI, CATEGORIES, CATEGORY_EN)

PDF_FILT = "مستندات (*.pdf)"
IMG_FILT = "صور (*.jpg *.jpeg *.png *.webp *.bmp *.tiff *.gif)"
VID_FILT = "مقاطع (*.mp4 *.mkv *.mov *.avi *.webm)"
AUD_FILT = "صوت (*.mp3 *.wav *.m4a *.ogg *.flac)"
ARC_FILT = "أرشيف (*.zip *.tar *.gz *.bz2 *.xz *.tgz)"

LEVELS = [("light", "خفيف"), ("medium", "متوسط"), ("strong", "قوي"), ("extreme", "أقصى")]
SIZES = [("A4", "A4"), ("A5", "A5"), ("Letter", "Letter"), ("Legal", "Legal")]

def _build_original_tools():
    tools = []
    def add(*a, **kw):
        tools.append(Tool(*a, **kw))

    # ---------- أرشيف ----------
    add("zip_create", "إنشاء أرشيف مضغوط", CAT_ARCHIVE, "ضغط ملفات ومجلدات في أرشيف واحد",
        arc.create_zip, [FS(), I("level", "مستوى الضغط من صفر إلى تسعة", 6), T("name", "اسم الأرشيف", "أرشيف")])
    add("tar_create", "إنشاء أرشيف بصيغ متعددة", CAT_ARCHIVE, "ضغط بصيغ الأرشيف المعروفة بمستويات",
        arc.create_tar, [FS(), CH("fmt", "الصيغة", [("gz", "TAR.GZ"), ("tar", "TAR"), ("bz2", "TAR.BZ2"), ("xz", "TAR.XZ")]),
                         I("level", "مستوى الضغط", 6), T("name", "اسم الأرشيف", "أرشيف")])
    add("zip_password", "أرشيف محمي بكلمة مرور", CAT_ARCHIVE, "تشفير قوي لا يفتح إلا بكلمتك",
        arc.create_zip_password, [FS(), PW(), T("name", "اسم الأرشيف", "أرشيف-محمي")])
    add("archive_extract", "فك الضغط", CAT_ARCHIVE, "فك كل صيغ الأرشيف المدعومة بأمان",
        arc.extract, [F(filt=ARC_FILT), PW(label="كلمة المرور إن وجدت")])
    add("archive_list", "معاينة محتوى الأرشيف", CAT_ARCHIVE, "رؤية ما بداخله قبل الفك",
        arc.list_contents, [F(filt=ARC_FILT)])
    add("archive_extract_selected", "استخراج ملفات مختارة", CAT_ARCHIVE, "فك أسماء محددة فقط من الأرشيف",
        arc.extract_selected, [F(filt=ARC_FILT), T("selected", "الأسماء مفصولة بفواصل"), PW(label="كلمة المرور إن وجدت")])
    add("archive_test", "اختبار سلامة الأرشيف", CAT_ARCHIVE, "التأكد أن الأرشيف غير تالف",
        arc.test_integrity, [F(filt=ARC_FILT), PW(label="كلمة المرور إن وجدت")])
    add("archive_split", "تقسيم أرشيف لأجزاء", CAT_ARCHIVE, "تقطيع أرشيف كبير للإرسال على دفعات",
        arc.split_archive, [F(filt=ARC_FILT), FL("part_mb", "حجم الجزء بالميجابايت", 10.0)])
    add("compress_single", "ضغط ملف واحد", CAT_ARCHIVE, "ضغط ملف مفرد بصيغ خفيفة",
        arc.compress_single, [F(), CH("fmt", "الصيغة", [("gz", "GZ"), ("bz2", "BZ2"), ("xz", "XZ")]),
                              I("level", "مستوى الضغط", 6)])

    # ---------- مستندات ----------
    add("pdf_merge", "دمج مستندات", CAT_PDF, "جمع عدة ملفات في ملف واحد بالترتيب",
        pdf.merge, [FS(filt=PDF_FILT)])
    add("pdf_split_each", "تقسيم كل صفحة", CAT_PDF, "كل صفحة في ملف مستقل",
        pdf.split_each, [F(filt=PDF_FILT)])
    add("pdf_split_ranges", "تقسيم بنطاقات", CAT_PDF, "أجزاء حسب نطاقات الصفحات",
        pdf.split_ranges, [F(filt=PDF_FILT), T("ranges", "النطاقات وبينها فاصلة منقوطة", "1-2;3-4")])
    add("pdf_split_size", "تقسيم بالحجم", CAT_PDF, "أجزاء لا تتجاوز حجمًا تقريبيًا",
        pdf.split_by_size, [F(filt=PDF_FILT), FL("max_mb", "الحد بالميجابايت", 5.0)])
    add("pdf_extract_pages", "استخراج صفحات", CAT_PDF, "أخذ صفحات محددة في ملف جديد",
        pdf.extract_pages, [F(filt=PDF_FILT), T("pages", "الصفحات مثل 1-3,5", "1")])
    add("pdf_delete_pages", "حذف صفحات", CAT_PDF, "إزالة صفحات محددة",
        pdf.delete_pages, [F(filt=PDF_FILT), T("pages", "الصفحات مثل 2,4", "1")])
    add("pdf_reorder", "ترتيب الصفحات", CAT_PDF, "إعادة ترتيب بأرقام الصفحات",
        pdf.reorder_pages, [F(filt=PDF_FILT), T("order", "الترتيب الجديد", "1")])
    add("pdf_reverse", "عكس ترتيب الصفحات", CAT_PDF, "قلب ترتيب المستند كاملًا",
        pdf.reverse_pages, [F(filt=PDF_FILT)])
    add("pdf_rotate", "تدوير صفحات", CAT_PDF, "تدوير الكل أو صفحات محددة",
        pdf.rotate_pages, [F(filt=PDF_FILT), CH("angle", "الزاوية", [(90, "تسعون"), (180, "مئة وثمانون"), (270, "مئتان وسبعون")]),
                           T("pages", "الصفحات وفارغ يعني الكل")])
    add("pdf_compress", "ضغط مستند", CAT_PDF, "تقليل الحجم بمستويات مع تقرير قبل وبعد",
        pdf.compress, [F(filt=PDF_FILT), CH("level", "مستوى الضغط", LEVELS, "medium")])
    add("pdf_to_images", "تحويل إلى صور", CAT_PDF, "كل صفحة صورة بدقة تختارها",
        pdf.to_images, [F(filt=PDF_FILT), CH("fmt", "الصيغة", [("jpg", "JPG"), ("png", "PNG")]),
                        I("dpi", "الدقة", 150), T("pages", "الصفحات وفارغ يعني الكل")])
    add("images_to_pdf", "صور إلى مستند", CAT_PDF, "جمع صورك في مستند مرتب",
        pdf.images_to_pdf, [FS(filt=IMG_FILT), CH("page_size", "مقاس الصفحة", SIZES),
                            CH("fit", "الملاءمة", [("contain", "احتواء كامل"), ("full", "ملء الصفحة")])])
    add("pdf_text_create", "إنشاء من نص", CAT_PDF, "كتابة نص وتحويله لمستند",
        pdf.text_to_pdf, [ML("text", "النص"), T("title", "العنوان"), I("size", "حجم الخط", 14)])
    add("pdf_extract_text", "استخراج النص", CAT_PDF, "أخذ نص المستند كاملًا",
        pdf.extract_text, [F(filt=PDF_FILT)])
    add("pdf_extract_images", "استخراج الصور", CAT_PDF, "أخذ الصور المضمّنة كما هي",
        pdf.extract_images, [F(filt=PDF_FILT)])
    add("pdf_to_word", "تحويل إلى وورد", CAT_PDF, "نص وصور قابلة للتحرير",
        pdf.to_word, [F(filt=PDF_FILT)], note="التخطيط المعقد والجداول قد لا تنتقل بدقة كاملة")
    add("pdf_to_excel", "تحويل إلى اكسل", CAT_PDF, "استخراج الجداول إلى خلايا",
        pdf.to_excel, [F(filt=PDF_FILT)], note="الجداول البسيطة فقط وقد تحتاج مراجعة")
    add("pdf_to_pptx", "تحويل إلى عرض تقديمي", CAT_PDF, "كل صفحة شريحة مطابقة للمظهر",
        pdf.to_pptx, [F(filt=PDF_FILT)], note="الشرائح صور ثابتة وليست نصًا قابلًا للتحرير")
    add("pdf_to_html", "تحويل إلى صفحة ويب", CAT_PDF, "نص المستند في صفحة ويب عربية",
        pdf.to_html, [F(filt=PDF_FILT)])
    add("word_to_pdf", "وورد إلى مستند", CAT_PDF, "تحويل ملف وورد مع جداوله",
        pdf.word_to_pdf, [F(filt="Word (*.docx)")], note="التنسيق المعقد قد يختلف عن الأصل")
    add("excel_to_pdf", "اكسل إلى مستند", CAT_PDF, "تحويل الجداول إلى صفحات",
        pdf.excel_to_pdf, [F(filt="Excel (*.xlsx)")])
    add("pptx_to_pdf", "عرض تقديمي إلى مستند", CAT_PDF, "تحويل الشرائح ونصوصها وصورها",
        pdf.pptx_to_pdf, [F(filt="PowerPoint (*.pptx)")], note="الخلفيات والتنسيق الدقيق قد يختلف")
    add("txt_to_pdf", "ملف نصي إلى مستند", CAT_PDF, "تحويل ملف نصي جاهز",
        pdf.txt_file_to_pdf, [F(filt="نص (*.txt)")])
    add("csv_to_pdf", "جدول بيانات إلى مستند", CAT_PDF, "تحويل جدول مفصول بفواصل",
        pdf.csv_to_pdf, [F(filt="CSV (*.csv)")])
    add("html_to_pdf", "صفحة ويب إلى مستند", CAT_PDF, "تحويل نص صفحة ويب محفوظة",
        pdf.html_to_pdf, [F(filt="HTML (*.html *.htm)")], note="يحوّل النص فقط دون التصميم")
    add("pdf_annotate_text", "إضافة نص على صفحة", CAT_PDF, "كتابة ملاحظة في موضع محدد",
        pdf.annotate_text, [F(filt=PDF_FILT), T("text", "النص", "ملاحظة"), I("page_no", "رقم الصفحة", 1),
                            I("x", "الموضع الأفقي", 60), I("y", "الموضع العمودي", 60), I("size", "حجم الخط", 16)])
    add("pdf_annotate_lines", "رسم خطوط", CAT_PDF, "رسم مسار بنقاط تحددها",
        pdf.annotate_lines, [F(filt=PDF_FILT), T("points", "النقاط", "60,60;200,60;200,160"), I("page_no", "رقم الصفحة", 1)], advanced=True)
    add("pdf_highlight", "تمييز كلمة", CAT_PDF, "تظليل كل مواضع كلمة",
        pdf.highlight_text, [F(filt=PDF_FILT), T("term", "الكلمة")])
    add("pdf_shape", "إضافة شكل", CAT_PDF, "مستطيل أو دائرة أو خط أو سهم",
        pdf.add_shape, [F(filt=PDF_FILT), CH("shape_kind", "الشكل", [("rect", "مستطيل"), ("circle", "دائرة"), ("line", "خط"), ("arrow", "سهم")]),
                        I("page_no", "رقم الصفحة", 1), I("x", "الموضع الأفقي", 60), I("y", "الموضع العمودي", 60),
                        I("w", "العرض", 180), I("h", "الارتفاع", 100)])
    add("pdf_sticky", "ملاحظة لاصقة", CAT_PDF, "تعليق يظهر عند فتح المستند",
        pdf.sticky_note, [F(filt=PDF_FILT), ML("text", "نص الملاحظة", "ملاحظة"), I("page_no", "رقم الصفحة", 1)])
    add("pdf_sign", "توقيع بصورة", CAT_PDF, "وضع صورة توقيعك المحفوظة",
        pdf.sign_with_image, [F(filt=PDF_FILT), F("signature", "صورة التوقيع", IMG_FILT),
                              I("page_no", "رقم الصفحة", 1), I("x", "الموضع الأفقي", 60), I("y", "الموضع العمودي", 650), I("w", "العرض", 180)])
    add("pdf_watermark_text", "علامة مائية نصية", CAT_PDF, "نص شفاف فوق كل صفحة",
        pdf.watermark_text, [F(filt=PDF_FILT), T("text", "النص", "نسخة"), I("size", "حجم الخط", 48),
                             CH("position", "الموضع", [("center", "الوسط"), ("top", "الأعلى"), ("bottom", "الأسفل")])])
    add("pdf_watermark_image", "علامة مائية بصورة", CAT_PDF, "شعار شفاف فوق كل صفحة",
        pdf.watermark_image, [F(filt=PDF_FILT), F("image", "صورة العلامة", IMG_FILT),
                              FL("opacity", "الشفافية من صفر إلى واحد", 0.3), I("width", "العرض", 220)])
    add("pdf_page_numbers", "أرقام الصفحات", CAT_PDF, "ترقيم بصيغ ومواضع مختلفة",
        pdf.page_numbers, [F(filt=PDF_FILT), I("start", "رقم البداية", 1),
                           CH("position", "الموضع", [("bottom", "الأسفل"), ("top", "الأعلى")]),
                           CH("fmt", "الصيغة", [("plain", "رقم فقط"), ("of_total", "رقم من مجموع"), ("word", "كلمة صفحة ورقم")])])
    add("pdf_header_footer", "رأس وتذييل", CAT_PDF, "نص ثابت أعلى الصفحات وأسفلها",
        pdf.header_footer, [F(filt=PDF_FILT), T("header", "نص الرأس"), T("footer", "نص التذييل")])
    add("pdf_stamp", "ختم بالتاريخ", CAT_PDF, "ختم أحمر بنص وتاريخ اليوم",
        pdf.stamp, [F(filt=PDF_FILT), T("text", "نص الختم", "تم الاستلام"), B("with_date", "إضافة التاريخ", True)])
    add("pdf_protect", "حماية بكلمة مرور", CAT_PDF, "تشفير مع أذونات طباعة ونسخ",
        pdf.protect, [F(filt=PDF_FILT), PW("user_password", "كلمة مرور الفتح"), PW("owner_password", "كلمة مرور المالك اختيارية"),
                      B("allow_print", "السماح بالطباعة", True), B("allow_copy", "السماح بالنسخ", False)])
    add("pdf_unlock", "فك الحماية", CAT_PDF, "إزالة الحماية بكلمتك المعروفة",
        pdf.unlock, [F(filt=PDF_FILT), PW()])
    add("pdf_repair", "إصلاح مستند", CAT_PDF, "إعادة بناء الملف من صفحاته",
        pdf.repair, [F(filt=PDF_FILT)])
    add("pdf_compare", "مقارنة مستندين", CAT_PDF, "فروقات النص صفحة بصفحة",
        pdf.compare, [F("file_a", "المستند الأول", PDF_FILT), F("file_b", "المستند الثاني", PDF_FILT)])
    add("pdf_search_replace", "بحث واستبدال", CAT_PDF, "استبدال نص داخل الصفحات",
        pdf.search_replace, [F(filt=PDF_FILT), T("find", "النص المطلوب"), T("replace", "البديل")],
        note="يُعاد كتابة الموضع وقد يختلف الخط عن الأصلي")
    add("pdf_metadata_read", "قراءة البيانات الوصفية", CAT_PDF, "العنوان والمؤلف وتواريخ الملف",
        pdf.metadata_read, [F(filt=PDF_FILT)])
    add("pdf_metadata_edit", "تعديل البيانات الوصفية", CAT_PDF, "العنوان والمؤلف والكلمات المفتاحية",
        pdf.metadata_edit, [F(filt=PDF_FILT), T("title", "العنوان"), T("author", "المؤلف"),
                            T("subject", "الموضوع"), T("keywords", "الكلمات المفتاحية")])
    add("pdf_metadata_remove", "إزالة البيانات الوصفية", CAT_PDF, "تنظيف بيانات الملف قبل الإرسال",
        pdf.metadata_remove, [F(filt=PDF_FILT)])
    add("pdf_flatten", "تسطيح التعليقات والنماذج", CAT_PDF, "تثبيت كل شيء كصورة ثابتة",
        pdf.flatten, [F(filt=PDF_FILT)])
    add("pdf_form_fields", "عرض حقول النموذج", CAT_PDF, "أسماء الحقول القابلة للتعبئة",
        pdf.form_fields, [F(filt=PDF_FILT)])
    add("pdf_fill_form", "تعبئة نموذج", CAT_PDF, "ملء الحقول بقيم تكتبها",
        pdf.fill_form, [F(filt=PDF_FILT), ML("values", "كل حقل في سطر بصيغة الاسم يساوي القيمة")])
    add("pdf_crop", "قص الهوامش", CAT_PDF, "تقليص حواف الصفحات",
        pdf.crop_margins, [F(filt=PDF_FILT), I("margin", "الهامش بالنقاط", 36), T("pages", "الصفحات وفارغ يعني الكل")])
    add("pdf_resize", "تغيير مقاس الصفحة", CAT_PDF, "تحويل كل الصفحات لمقاس موحد",
        pdf.resize_pages, [F(filt=PDF_FILT), CH("page_size", "المقاس الجديد", SIZES)])
    add("pdf_blank", "إضافة صفحات فارغة", CAT_PDF, "في البداية أو النهاية",
        pdf.add_blank_pages, [F(filt=PDF_FILT), I("count", "العدد", 1),
                              CH("position", "الموضع", [("end", "النهاية"), ("start", "البداية")])])
    add("pdf_enhance", "تحسين مسح ضوئي", CAT_PDF, "تباين أو رمادي أو أبيض وأسود",
        pdf.enhance_scan, [F(filt=PDF_FILT), CH("mode", "النوع", [("contrast", "تباين"), ("gray", "رمادي"), ("bw", "أبيض وأسود")])])
    add("pdf_info", "معلومات المستند", CAT_PDF, "الصفحات والمقاسات والخطوط والصور",
        pdf.info, [F(filt=PDF_FILT)])
    if tesseract_available():
        add("pdf_ocr", "التعرف على نص ممسوح", CAT_PDF, "قراءة نص الصفحات المصورة",
            pdf.ocr_pdf, [F(filt=PDF_FILT), T("lang", "لغة التعرف", "ara+eng")])

    # ---------- تحميل ----------
    add("dl_analyze", "تحليل رابط", CAT_DL, "المنصة والعنوان والجودات قبل التحميل",
        dl.analyze, [T("url", "الصق الرابط")], needs_net=True)
    add("dl_video", "تحميل مقطع", CAT_DL, "اختيار الجودة والصيغة والترجمة والصورة المصغرة",
        dl.download, [T("url", "الصق الرابط"),
                      CH("quality", "الجودة", [("best", "الأفضل"), ("2160p", "2160p"), ("1080p", "1080p"), ("720p", "720p"), ("480p", "480p"), ("360p", "360p")]),
                      CH("fmt", "الصيغة", [("mp4", "MP4"), ("mkv", "MKV"), ("webm", "WEBM")]),
                      B("subtitles", "تحميل الترجمة إن توفرت"), B("thumbnail", "تحميل الصورة المصغرة"),
                      B("playlist", "تحميل قائمة التشغيل كاملة"), I("max_items", "حد المقاطع وصفر يعني الكل", 0)],
        needs_net=True, note="للروابط العامة فقط ودون تجاوز حماية أو اشتراكات")
    add("dl_audio", "تحميل صوت فقط", CAT_DL, "استخراج الصوت من الرابط مباشرة",
        dl.download_audio, [T("url", "الصق الرابط"),
                            CH("fmt", "الصيغة", [("mp3", "MP3"), ("m4a", "M4A"), ("wav", "WAV")]),
                            CH("quality", "الجودة", [("320", "الأعلى"), ("192", "متوسطة"), ("128", "خفيفة")], "192"),
                            B("playlist", "تحميل قائمة التشغيل كاملة")], needs_net=True)
    add("dl_batch", "تحميل دفعة روابط", CAT_DL, "روابط متعددة كل رابط في سطر",
        dl.download_batch, [ML("urls_text", "الروابط"),
                            CH("quality", "الجودة", [("best", "الأفضل"), ("1080p", "1080p"), ("720p", "720p"), ("480p", "480p")]),
                            B("audio_only", "صوت فقط")], needs_net=True)

    # ---------- صور ----------
    add("img_convert", "تحويل صيغة صورة", CAT_IMG, "بين الصيغ الشائعة كلها",
        img.convert, [FS(filt=IMG_FILT), CH("fmt", "الصيغة الجديدة", [("jpg", "JPG"), ("png", "PNG"), ("webp", "WEBP"), ("bmp", "BMP"), ("tiff", "TIFF"), ("gif", "GIF")]),
                      I("quality", "الجودة", 90)])
    add("img_resize", "تغيير مقاس صورة", CAT_IMG, "بالعرض أو الارتفاع أو النسبة",
        img.resize, [FS(filt=IMG_FILT), I("width", "العرض وصفر يعني تلقائي", 0),
                     I("height", "الارتفاع وصفر يعني تلقائي", 0), I("percent", "النسبة المئوية وصفر يعني إيقاف", 0)])
    add("img_preset", "مقاسات جاهزة", CAT_IMG, "مقاسات المنصات والطباعة المعروفة",
        img.resize_preset, [FS(filt=IMG_FILT), CH("preset", "المقاس", [(k, k) for k in img.PRESETS])])
    add("img_compress", "ضغط صور", CAT_IMG, "بجودة تختارها مع تقرير الحجم",
        img.compress_quality, [FS(filt=IMG_FILT), I("quality", "الجودة من واحد إلى مئة", 70),
                               I("max_width", "أقصى عرض وصفر يعني دون تغيير", 0)])
    add("img_compress_target", "ضغط لحجم مستهدف", CAT_IMG, "بلوغ حجم محدد بالكيلوبايت",
        img.compress_target, [F(filt=IMG_FILT), I("target_kb", "الحجم المستهدف بالكيلوبايت", 500)])
    add("img_crop", "قص صورة", CAT_IMG, "بأبعاد أو بنسبة عرض لارتفاع",
        img.crop, [FS(filt=IMG_FILT), T("ratio", "النسبة مثل 16:9 وفارغ يعني الأبعاد"),
                   I("left", "قص من اليسار", 0), I("top", "قص من الأعلى", 0),
                   I("right", "قص من اليمين", 0), I("bottom", "قص من الأسفل", 0)])
    add("img_rotate", "تدوير وعكس صورة", CAT_IMG, "زوايا وانعكاس أفقي وعمودي",
        img.rotate_flip, [FS(filt=IMG_FILT), CH("angle", "الزاوية", [(0, "دون تدوير"), (90, "تسعون"), (180, "مئة وثمانون"), (270, "مئتان وسبعون")], 90),
                          CH("flip", "العكس", [("none", "دون عكس"), ("horizontal", "أفقي"), ("vertical", "عمودي")])])
    add("img_filter", "فلاتر صور", CAT_IMG, "رمادي وسيبيا وحدة وتمويه وألوان",
        img.apply_filter, [FS(filt=IMG_FILT),
                           CH("kind", "الفلتر", [("gray", "رمادي"), ("sepia", "سيبيا"), ("invert", "عكس الألوان"),
                                                 ("sharpen", "حدة"), ("blur", "تمويه"), ("contrast", "تباين"),
                                                 ("brightness", "سطوع"), ("saturation", "تشبع"), ("autocontrast", "تباين تلقائي")]),
                           I("amount", "القوة من صفر إلى مئة", 50)])
    add("img_text", "نص على صورة", CAT_IMG, "كتابة عربية واضحة فوق الصورة",
        img.add_text, [F(filt=IMG_FILT), T("text", "النص", "نص"), I("size", "حجم الخط", 48),
                       CH("position", "الموضع", [("bottom", "الأسفل"), ("top", "الأعلى"), ("center", "الوسط")]),
                       T("color", "لون النص", "#ffffff")])
    add("img_watermark", "علامة مائية على صورة", CAT_IMG, "نص مكرر بشفافية تختارها",
        img.watermark, [F(filt=IMG_FILT), T("text", "النص", "علامة"), I("opacity", "الشفافية", 90), I("size", "حجم الخط", 40)])
    add("img_collage", "دمج صور", CAT_IMG, "شبكة أو أفقي أو عمودي",
        img.collage, [FS(filt=IMG_FILT), CH("layout", "الترتيب", [("grid", "شبكة"), ("horizontal", "أفقي"), ("vertical", "عمودي")]),
                      I("columns", "عدد الأعمدة للشبكة", 3), I("gap", "المسافة بين الصور", 8), T("background", "لون الخلفية", "#ffffff")])
    add("img_exif_read", "قراءة بيانات صورة", CAT_IMG, "المقاس والصيغة والبيانات الوصفية",
        img.exif_read, [F(filt=IMG_FILT)])
    add("img_exif_remove", "إزالة بيانات صورة", CAT_IMG, "تنظيف الموقع والجهاز قبل الإرسال",
        img.exif_remove, [FS(filt=IMG_FILT)])
    add("img_frame", "إطار وخلفية", CAT_IMG, "إطار ملون وحواف دائرية اختيارية",
        img.frame, [FS(filt=IMG_FILT), I("thickness", "سماكة الإطار", 30), T("color", "اللون", "#222222"),
                    B("rounded", "حواف دائرية شفافة")])
    add("img_ico", "أيقونة ويندوز", CAT_IMG, "أيقونة بعدة مقاسات من صورة",
        img.make_ico, [F(filt=IMG_FILT)])
    add("img_info", "معلومات صور", CAT_IMG, "مقاسات وأحجام دفعة صور",
        img.image_info, [FS(filt=IMG_FILT)])
    if tesseract_available():
        add("img_ocr", "صورة إلى نص", CAT_IMG, "قراءة النص المكتوب في الصورة",
            img.ocr_image, [F(filt=IMG_FILT), T("lang", "لغة التعرف", "ara+eng")])

    # ---------- وسائط ----------
    if ffmpeg_available():
        add("med_trim", "قص مقطع", CAT_MEDIA, "من ثانية بداية إلى نهاية أو مدة",
            med.trim, [F(filt=VID_FILT), T("start", "البداية بالثواني أو الوقت", "0"),
                       T("end", "النهاية اختيارية"), T("duration", "المدة اختيارية")])
        add("med_merge", "دمج مقاطع", CAT_MEDIA, "جمع مقاطع متتالية في ملف واحد",
            med.merge_media, [FS(filt=VID_FILT), CH("fmt", "الصيغة", [("mp4", "MP4"), ("mkv", "MKV")])])
        add("med_convert", "تحويل صيغة مقطع", CAT_MEDIA, "بين صيغ المقاطع الشائعة",
            med.convert_media, [F(filt=VID_FILT), CH("fmt", "الصيغة الجديدة", [("mp4", "MP4"), ("mkv", "MKV"), ("webm", "WEBM"), ("mov", "MOV")]),
                                I("quality", "الجودة وكلما قل الرقم زادت", 23)])
        add("med_compress", "ضغط مقطع", CAT_MEDIA, "تقليل الحجم بمستويات مع تقرير",
            med.compress_media, [F(filt=VID_FILT), CH("level", "المستوى", LEVELS, "medium")])
        add("med_extract_audio", "استخراج صوت مقطع", CAT_MEDIA, "أخذ الصوت وحده بجودة تختارها",
            med.extract_audio, [F(filt=VID_FILT), CH("fmt", "الصيغة", [("mp3", "MP3"), ("m4a", "M4A"), ("wav", "WAV")]),
                                CH("bitrate", "الجودة", [("320k", "الأعلى"), ("192k", "متوسطة"), ("128k", "خفيفة")], "192k")])
        add("med_mute", "كتم صوت مقطع", CAT_MEDIA, "إزالة الصوت مع بقاء الصورة",
            med.mute, [F(filt=VID_FILT)])
        add("med_replace_audio", "استبدال صوت مقطع", CAT_MEDIA, "تركيب صوت جديد على مقطع",
            med.replace_audio, [F("video", "المقطع", VID_FILT), F("audio", "الصوت الجديد", AUD_FILT)])
        add("med_frames", "استخراج صور من مقطع", CAT_MEDIA, "لقطة كل عدد ثوان تختاره",
            med.extract_frames, [F(filt=VID_FILT), I("every_seconds", "لقطة كل كم ثانية", 2),
                                 CH("fmt", "الصيغة", [("jpg", "JPG"), ("png", "PNG")])])
        add("med_frame_at", "لقطة عند ثانية", CAT_MEDIA, "صورة واحدة من لحظة محددة",
            med.frame_at, [F(filt=VID_FILT), T("at", "الثانية", "1")])
        add("med_gif", "صورة متحركة من مقطع", CAT_MEDIA, "جزء قصير بصيغة متحركة",
            med.make_gif, [F(filt=VID_FILT), T("start", "البداية بالثواني", "0"),
                           I("duration", "المدة بالثواني", 4), I("width", "العرض", 480), I("fps", "الإطارات بالثانية", 12)])
        add("med_speed", "تغيير سرعة مقطع", CAT_MEDIA, "تسريع أو إبطاء مع الصوت",
            med.change_speed, [F(filt=VID_FILT), FL("factor", "السرعة بالأضعاف", 1.5)])
        add("med_volume", "تعديل مستوى الصوت", CAT_MEDIA, "رفع أو خفض صوت ملف",
            med.change_volume, [F(), I("percent", "النسبة المئوية", 150)])
        add("med_audio_trim", "قص صوت", CAT_MEDIA, "قص ملف صوتي ببداية ومدة",
            med.audio_trim, [F(filt=AUD_FILT), T("start", "البداية بالثواني", "0"), T("duration", "المدة بالثواني")])
        add("med_normalize", "توازن مستوى الصوت", CAT_MEDIA, "ضبط الصوت لمستوى موحد",
            med.normalize_audio, [F(filt=AUD_FILT)])
        add("med_info", "معلومات وسائط", CAT_MEDIA, "المدة والدقة والمسارات",
            med.media_info, [F()])

    # ---------- نصوص ----------
    add("txt_count", "عد كلمات وأحرف", CAT_TEXT, "مع الأسطر ووقت القراءة التقديري",
        txt.count, [ML("text", "النص"), F("file", "أو اختر ملفًا نصيًا", "نص (*.txt)")])
    add("txt_clean", "تنظيف نص", CAT_TEXT, "مسافات وأسطر فارغة زائدة",
        txt.clean, [ML("text", "النص"), F("file", "أو اختر ملفًا نصيًا", "نص (*.txt)"),
                    B("remove_empty", "حذف الأسطر الفارغة", True), B("trim", "قص أطراف الأسطر", True)])
    add("txt_case", "حالة الأحرف", CAT_TEXT, "كبيرة وصغيرة وعناوين وجمل",
        txt.change_case, [ML("text", "النص"), CH("mode", "الحالة", [("upper", "كبيرة"), ("lower", "صغيرة"), ("title", "عنوان"), ("sentence", "جمل"), ("swap", "عكس")])])
    add("txt_dedupe", "إزالة تكرار الأسطر وفرزها", CAT_TEXT, "أسطر فريدة مرتبة",
        txt.dedupe_sort, [ML("text", "النص"), B("sort", "فرز أبجدي", True), B("remove_dupes", "حذف المكرر", True)])
    add("txt_diff", "مقارنة نصين", CAT_TEXT, "إظهار الفروقات سطرًا بسطر",
        txt.diff_texts, [ML("text_a", "النص الأول"), ML("text_b", "النص الثاني")])
    add("txt_codec", "ترميز وفك ترميز", CAT_TEXT, "صيغ الترميز الشائعة كلها",
        txt.codec, [ML("text", "النص"),
                    CH("kind", "النوع", [("base64_encode", "ترميز أساسي"), ("base64_decode", "فك أساسي"),
                                         ("url_encode", "ترميز روابط"), ("url_decode", "فك روابط"),
                                         ("hex_encode", "ترميز ست عشري"), ("hex_decode", "فك ست عشري")])])
    add("txt_encoding", "تحويل ترميز ملف", CAT_TEXT, "إصلاح نصوص مشوهة الترميز",
        txt.convert_encoding, [F(filt="نص (*.txt)"),
                               CH("from_enc", "من ترميز", [("utf-8", "UTF-8"), ("cp1256", "CP1256"), ("iso-8859-6", "ISO-8859-6")]),
                               CH("to_enc", "إلى ترميز", [("utf-8", "UTF-8"), ("cp1256", "CP1256")])])
    add("txt_extract", "استخراج روابط وإيميلات وأرقام", CAT_TEXT, "جمعها من أي نص طويل",
        txt.extract_contacts, [ML("text", "النص"), F("file", "أو اختر ملفًا نصيًا", "نص (*.txt)")])
    add("txt_json", "تنسيق وتحقق بيانات منظمة", CAT_TEXT, "فحص الصلاحية وتنسيق القراءة",
        txt.json_tool, [ML("text", "النص"), B("minify", "ضغط في سطر واحد")])
    add("txt_csv_json", "جدول إلى بيانات منظمة", CAT_TEXT, "تحويل صفوف الجدول لقائمة منظمة",
        txt.csv_to_json, [F(filt="CSV (*.csv)")])
    add("txt_json_csv", "بيانات منظمة إلى جدول", CAT_TEXT, "تحويل القائمة المنظمة لصفوف",
        txt.json_to_csv, [F(filt="JSON (*.json)")])
    add("txt_csv_preview", "جدول نصي مرتب", CAT_TEXT, "عرض الجدول بأعمدة مصطفة",
        txt.csv_preview, [F(filt="CSV (*.csv)")])
    add("txt_md_html", "نص منسق إلى صفحة ويب", CAT_TEXT, "عناوين وقوائم وعريض",
        txt.markdown_to_html, [ML("text", "النص"), F("file", "أو اختر ملفًا", "نص (*.md *.txt)")])
    add("txt_md_text", "نص منسق إلى نص عادي", CAT_TEXT, "إزالة علامات التنسيق",
        txt.markdown_to_text, [ML("text", "النص"), F("file", "أو اختر ملفًا", "نص (*.md *.txt)")])
    add("txt_freq", "تكرار الكلمات", CAT_TEXT, "أكثر الكلمات ظهورًا في النص",
        txt.word_frequency, [ML("text", "النص"), I("top", "عدد الكلمات", 30)])
    add("txt_replace", "بحث واستبدال في نص", CAT_TEXT, "عادي أو بأنماط متقدمة",
        txt.find_replace_text, [ML("text", "النص"), T("find", "المطلوب"), T("replace", "البديل"),
                                B("use_regex", "نمط متقدم")])
    add("txt_reverse", "عكس ترتيب الأسطر", CAT_TEXT, "آخر سطر يصبح أولًا",
        txt.reverse_lines, [ML("text", "النص")])
    add("txt_merge", "دمج ملفات نصية", CAT_TEXT, "جمعها في ملف واحد بالترتيب",
        txt.merge_text_files, [FS(filt="نص (*.txt *.md)")])
    add("txt_split", "تقسيم نص لملفات", CAT_TEXT, "عدد أسطر محدد في كل ملف",
        txt.split_text, [ML("text", "النص"), I("lines_per", "الأسطر في كل ملف", 50)])

    # ---------- ملفات ----------
    add("file_list", "مدير ملفات مجلد", CAT_FILES, "قائمة وبحث وفرز وتصفية بالنوع والحجم والتاريخ",
        fil.list_folder, [DIR(), T("search", "بحث بالاسم"),
                          CH("sort_by", "الفرز", [("name", "الاسم"), ("size", "الحجم"), ("date", "التاريخ"), ("type", "النوع")]),
                          T("ext", "امتداد محدد"), FL("min_mb", "أدنى حجم بالميجابايت", 0.0),
                          FL("max_mb", "أقصى حجم بالميجابايت", 0.0), I("days", "خلال آخر كم يوم وصفر يعني الكل", 0)])
    add("file_rename", "إعادة تسمية دفعات", CAT_FILES, "أنماط وترقيم واستبدال وتاريخ",
        fil.batch_rename, [FS(), T("pattern", "النمط وفيه الاسم والرقم والتاريخ", "{name}-{n}"),
                           I("start", "رقم البداية", 1), T("find", "استبدال هذا"), T("replace", "بهذا"),
                           B("copy", "نسخ بدل النقل", True)])
    add("file_copy_move", "نسخ أو نقل ملفات", CAT_FILES, "إلى مجلد الإخراج المختار",
        fil.copy_or_move, [FS(), B("move", "نقل بدل النسخ")])
    add("file_trash", "حذف آمن لسلة محلية", CAT_FILES, "حذف قابل للاستعادة مع سجل",
        fil.trash_delete, [FS(), DIR("trash_dir", "مجلد السلة")])
    add("file_trash_restore", "استعادة من السلة", CAT_FILES, "إرجاع المحذوف لأماكنه الأصلية",
        fil.trash_restore, [DIR("trash_dir", "مجلد السلة")])
    add("file_hash", "بصمة ملف", CAT_FILES, "بصمة رقمية للتحقق من السلامة",
        fil.hash_file, [F(), CH("algo", "النوع", [("sha256", "SHA256"), ("md5", "MD5"), ("sha1", "SHA1")])])
    add("file_compare", "مقارنة تطابق ملفين", CAT_FILES, "هل هما نسخة واحدة تمامًا",
        fil.compare_files, [F("file_a", "الملف الأول"), F("file_b", "الملف الثاني")])
    add("file_dupes", "البحث عن مكررات", CAT_FILES, "بالحجم ثم البصمة مع هدر المساحة",
        fil.find_duplicates, [DIR(), B("delete_to_trash", "نقل الزائد لسلة قابلة للاستعادة")])
    add("file_large", "الملفات الكبيرة", CAT_FILES, "أكبر ملفات المجلد مرتبة",
        fil.large_files, [DIR(), FL("min_mb", "أدنى حجم بالميجابايت", 10.0), I("limit", "الحد الأقصى للعرض", 50)])
    add("file_split", "تقسيم ملف لأجزاء", CAT_FILES, "مع ملف تحقق للبصمة",
        fil.split_file, [F(), FL("part_mb", "حجم الجزء بالميجابايت", 5.0)])
    add("file_join", "جمع أجزاء ملف", CAT_FILES, "إعادة التجميع والتحقق من البصمة",
        fil.join_parts, [F("first_part", "اختر الجزء الأول")])
    add("file_encrypt", "تشفير ملف بكلمة مرور", CAT_FILES, "تشفير قوي بصيغة خاصة بالتطبيق",
        fil.encrypt_file, [F(), PW()], note="الملف المشفر لا يفتح إلا بهذه الأداة وكلمتك")
    add("file_decrypt", "فك تشفير ملف", CAT_FILES, "استرجاع ملفك المشفر بكلمته",
        fil.decrypt_file, [F(), PW()])
    add("file_info", "معلومات ملف", CAT_FILES, "الحجم والتواريخ والبصمة",
        fil.file_info, [F()])
    add("file_cleanup", "اقتراح تنظيف", CAT_FILES, "مؤقتات وفارغات مقترحة دون حذف",
        fil.cleanup_suggest, [DIR()])
    add("file_organize", "تنظيم مجلد تلقائيًا", CAT_FILES, "فرز حسب النوع في مجلدات مرتبة",
        fil.organize_folder, [DIR(), B("move", "نقل بدل النسخ")])
    add("file_watch", "مراقبة مجلد وتحويل تلقائي", CAT_FILES, "معالجة الملفات الجديدة أثناء المراقبة",
        fil.watch_folder, [DIR(),
                           CH("action", "الإجراء", [("organize", "تنظيم حسب النوع"), ("images_pdf", "صور إلى مستند"), ("zip", "ضغط كل ملف")]),
                           I("seconds", "مدة المراقبة بالثواني", 60)], advanced=True)
    add("file_smart_name", "تسمية ذكية بالتاريخ", CAT_FILES, "إضافة تاريخ التعديل للاسم",
        fil.smart_rename, [FS()])

    # ---------- سريعة ----------
    add("qr_make", "إنشاء رمز سريع", CAT_QUICK, "لرابط أو نص أو رقم جوال",
        qk.make_qr, [ML("text", "النص أو الرابط"), I("size", "حجم الرمز", 12),
                     T("dark", "لون الرمز", "#000000"), T("light", "لون الخلفية", "#ffffff")])
    add("barcode_make", "إنشاء باركود", CAT_QUICK, "باركود قياسي للأرقام والنصوص",
        qk.make_barcode, [T("text", "الرقم أو النص")])
    add("password_gen", "مولد كلمات مرور", CAT_QUICK, "قوية وعشوائية بطول تختاره",
        qk.password_gen, [I("length", "الطول", 16), I("count", "العدد", 5),
                          B("symbols", "رموز", True), B("digits", "أرقام", True), B("upper", "أحرف كبيرة", True)])
    add("passphrase_gen", "مولد عبارات مرور", CAT_QUICK, "كلمات عربية سهلة الحفظ وقوية",
        qk.passphrase_gen, [I("words", "عدد الكلمات", 4), I("count", "العدد", 5), T("separator", "الفاصل", "-")])
    add("note_save", "حفظ ملاحظة آمنة", CAT_QUICK, "ملاحظة مشفرة بكلمة مرورك",
        qk.secure_note_save, [T("title", "العنوان"), ML("body", "نص الملاحظة"), PW(),
                              DIR("notes_dir", "مجلد الملاحظات")])
    add("note_open", "فتح ملاحظة آمنة", CAT_QUICK, "فك ملاحظتك المشفرة بكلمتها",
        qk.secure_note_open, [F(), PW()])
    add("unit_convert", "تحويل وحدات", CAT_QUICK, "طول ووزن وحرارة وبيانات وسرعة وزمن ومساحة",
        qk.convert_unit, [FL("value", "القيمة", 1.0),
                          CH("kind", "النوع", [("length", "طول"), ("weight", "وزن"), ("temperature", "حرارة"),
                                               ("data", "بيانات"), ("speed", "سرعة"), ("time", "زمن"), ("area", "مساحة")]),
                          T("from_unit", "من وحدة", "متر"), T("to_unit", "إلى وحدة", "كيلومتر")],
        note="اكتب اسم الوحدة بالعربية كما في الأمثلة داخل الوصف")
    add("storage_calc", "حاسبة تخزين", CAT_QUICK, "حجم مجموعة ملفات ومدة كفايتها",
        qk.storage_calc, [I("files_count", "عدد الملفات", 100), FL("size_mb", "حجم الواحد بالميجابايت", 5.0),
                          FL("daily", "الاستهلاك اليومي بالميجابايت", 0.0)])
    add("download_calc", "حاسبة وقت التحميل", CAT_QUICK, "من الحجم وسرعة الاتصال",
        qk.download_time_calc, [FL("size_mb", "الحجم بالميجابايت", 500.0), FL("speed_mbps", "السرعة بالميجابت", 50.0)])
    add("device_info", "معلومات الجهاز", CAT_QUICK, "النظام والمعالج والذاكرة والقرص",
        qk.device_info, [])
    add("disk_info", "معلومات قرص", CAT_QUICK, "الكلي والمستخدم والمتاح",
        qk.disk_info, [DIR("folder", "مجلد على القرص المطلوب")])
    add("color_convert", "تحويل ألوان", CAT_QUICK, "من السداسي إلى مكوناته مع معاينة",
        qk.color_convert, [T("value", "اللون السداسي", "#2e7d6b")])
    add("date_calc", "عمر وفرق أيام", CAT_QUICK, "من تاريخ بداية إلى نهاية",
        qk.date_calc, [T("birth", "تاريخ البداية", "2000-01-01"), T("target", "تاريخ النهاية وفارغ يعني اليوم")])
    add("hash_text", "بصمة نص", CAT_QUICK, "بصمة رقمية لأي نص",
        qk.hash_text, [ML("text", "النص"), CH("algo", "النوع", [("sha256", "SHA256"), ("md5", "MD5")])])
    add("uuid_make", "معرفات فريدة", CAT_QUICK, "معرفات عشوائية للمشاريع",
        qk.make_uuid, [I("count", "العدد", 5)])
    add("random_numbers", "أرقام عشوائية", CAT_QUICK, "سحب أرقام ضمن نطاق",
        qk.random_numbers, [I("low", "من", 1), I("high", "إلى", 100), I("count", "العدد", 10)])
    add("timer_plan", "مؤقت", CAT_QUICK, "حساب وقت انتهاء مؤقت بالدقائق",
        qk.timer_plan, [FL("minutes", "الدقائق", 25.0)])

    # ---------- قوالب ----------
    def tpl_lectures(files, out_dir, number_pages=True):
        r = pdf.merge(files, out_dir)
        if number_pages:
            return pdf.page_numbers(r["outputs"][0], out_dir, fmt="of_total")
        return r
    def tpl_homework(files, out_dir):
        r = pdf.images_to_pdf(files, out_dir)
        return pdf.compress(r["outputs"][0], out_dir, level="medium")
    add("tpl_lectures", "دمج محاضرات مرقمة", CAT_TPL, "دمج ملفات المحاضرات مع ترقيم صفحات",
        tpl_lectures, [FS(filt=PDF_FILT), B("number_pages", "ترقيم الصفحات", True)])
    add("tpl_send", "ضغط للإرسال بحد حجم", CAT_TPL, "بلوغ حد حجم الإرسال تلقائيًا",
        pdf.compress_to_target, [F(filt=PDF_FILT), FL("target_mb", "الحد بالميجابايت", 5.0)])
    add("tpl_homework", "صور واجب إلى مستند", CAT_TPL, "صور مرتبة مضغوطة جاهزة للتسليم",
        tpl_homework, [FS(filt=IMG_FILT)])
    add("tpl_cleanup", "تنظيف مكررات مجلد", CAT_TPL, "نقل النسخ الزائدة لسلة قابلة للاستعادة",
        lambda folder, out_dir: fil.find_duplicates(folder, out_dir, delete_to_trash=True), [DIR()])
    def tpl_organize_zip(folder, out_dir):
        import pathlib as _pl
        staged = _pl.Path(out_dir) / "مرتب"
        fil.organize_folder(folder, str(staged))
        return arc.create_zip([str(staged)], out_dir, name="منظم")
    add("tpl_organize_zip", "تنظيم ثم ضغط", CAT_TPL, "فرز مجلد حسب النوع ثم ضغطه",
        tpl_organize_zip, [DIR()], advanced=True)


    return tools


def build_tools():
    """الأدوات الأصلية زائد توسعة المصفوفات والإعدادات الجاهزة والذكاء."""
    from .expansion import build_expansion
    from .i18n import ORIGINAL_EN, PARAM_LABEL_EN
    tools = _build_original_tools()
    for tool in tools:
        title_en, desc_en = ORIGINAL_EN.get(tool.id, ("", ""))
        tool.title_en = title_en or tool.title
        tool.desc_en = desc_en or tool.desc
        tool.family = tool.family or ("أدوات أساسية " + tool.category)
        tool.tags = " ".join([tool.id.replace("_", " "), tool.title, tool.desc,
                              tool.title_en, tool.desc_en, tool.category])
        for param in tool.params:
            if not param.get("label_en"):
                param["label_en"] = PARAM_LABEL_EN.get(param["label"], param["label"])
    tools.extend(build_expansion())
    seen = set()
    unique = []
    for tool in tools:
        if tool.id in seen:
            raise ValueError(f"معرف أداة مكرر في السجل: {tool.id}")
        seen.add(tool.id)
        unique.append(tool)
    return unique

TOOLS = None
_INDEX = None

def all_tools():
    global TOOLS, _INDEX
    if TOOLS is None:
        TOOLS = build_tools()
        _INDEX = {t.id: t for t in TOOLS}
        for tool in TOOLS:
            tool._search_blob = " ".join([
                tool.id.replace("_", " "), tool.title, tool.desc,
                tool.title_en, tool.desc_en, tool.category,
                CATEGORY_EN.get(tool.category, ""), tool.family, tool.tags,
            ]).lower()
    return TOOLS

def tool_by_id(tool_id):
    all_tools()
    return _INDEX.get(tool_id)

def search_tools(query):
    q = str(query).strip().lower()
    tools = all_tools()
    if not q:
        return tools
    words = q.split()
    hits = [t for t in tools if all(w in t._search_blob for w in words)]
    hits.sort(key=lambda t: (0 if q in t.title.lower() or q in t.title_en.lower()
                             else 1 if q in t._search_blob else 2))
    return hits

def count_breakdown():
    """تفصيل العدد الصادق بالتصنيفات والعائلات."""
    from collections import Counter
    tools = all_tools()
    return {
        "total": len(tools),
        "categories": Counter(t.category for t in tools),
        "families": Counter(t.family for t in tools),
    }

EXT_SUGGESTIONS = {
    ".pdf": ["pdf_compress", "pdf_merge", "pdf_split_ranges", "pdf_to_images",
             "pdf_extract_text", "ai_summarize_file", "pdf_protect"],
    ".jpg": ["img_compress", "images_to_pdf", "img_convert", "img_resize"],
    ".jpeg": ["img_compress", "images_to_pdf", "img_convert", "img_resize"],
    ".png": ["img_convert", "images_to_pdf", "img_compress", "img_ico"],
    ".zip": ["archive_extract", "archive_list", "archive_test"],
    ".tar": ["archive_extract", "archive_list"],
    ".gz": ["archive_extract", "archive_list"],
    ".mp4": ["med_trim", "med_compress", "med_extract_audio", "med_gif"],
    ".mkv": ["med_convert", "med_compress", "med_extract_audio"],
    ".mp3": ["med_audio_trim", "med_volume", "med_normalize"],
    ".txt": ["txt_count", "txt_clean", "txt_to_pdf", "ai_summarize_file"],
    ".docx": ["word_to_pdf", "ai_summarize_file"],
    ".xlsx": ["excel_to_pdf"],
    ".pptx": ["pptx_to_pdf"],
    ".csv": ["csv_to_pdf", "txt_csv_json", "txt_csv_preview"],
}

def suggest_for_file(path):
    import os
    ext = os.path.splitext(str(path))[1].lower()
    ids = EXT_SUGGESTIONS.get(ext, ["file_hash", "file_info", "zip_create", "file_encrypt"])
    return [t for t in (tool_by_id(i) for i in ids) if t]

def catalog_text(lang="ar"):
    """كتالوج مرقم بالعائلات مع شرح حساب العدد، دون رسم آلاف البطاقات."""
    from .i18n import tr
    breakdown = count_breakdown()
    lines = []
    if lang == "en":
        lines.append("ENERGY tool catalog")
        lines.append(f"{tr(lang, 'tools_count')}: {breakdown['total']}")
        lines.append(tr(lang, "catalog_how"))
        lines.append("")
        lines.append("By category:")
        for cat in CATEGORIES:
            count = breakdown["categories"].get(cat, 0)
            if count:
                lines.append(f"- {CATEGORY_EN.get(cat, cat)}: {count}")
        lines.append("")
        lines.append("By family:")
        for family, count in breakdown["families"].most_common():
            lines.append(f"- {family}: {count}")
        return "\n".join(lines)
    lines.append("كتالوج أدوات ENERGY")
    lines.append(f"{tr(lang, 'tools_count')}: {breakdown['total']}")
    lines.append(tr(lang, "catalog_how"))
    lines.append("")
    lines.append("التفصيل بالتصنيفات:")
    for cat in CATEGORIES:
        count = breakdown["categories"].get(cat, 0)
        if count:
            lines.append(f"- {cat}: {count}")
    lines.append("")
    lines.append("التفصيل بالعائلات:")
    for family, count in breakdown["families"].most_common():
        lines.append(f"- {family}: {count}")
    return "\n".join(lines)

def catalog_numbered(lang="ar"):
    """قائمة مرقمة كاملة عند الطلب، تولد كنص لا كبطاقات واجهة."""
    lines = []
    for cat in CATEGORIES:
        items = [t for t in all_tools() if t.category == cat]
        if not items:
            continue
        lines.append(CATEGORY_EN.get(cat, cat) if lang == "en" else cat)
        for i, t in enumerate(items, 1):
            lines.append(f"{i}. {t.title_for(lang)} - {t.desc_for(lang)}")
        lines.append("")
    return "\n".join(lines)
