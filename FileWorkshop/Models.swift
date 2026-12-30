import Foundation

enum ToolCategory: String, CaseIterable, Identifiable {
    case ai, archive, pdf, download, image, media, text, files, quick, calc
    var id: String { rawValue }
    var title: String {
        switch self {
        case .archive: return "ضغط وفك"
        case .pdf: return "المستندات"
        case .download: return "تحميل مقاطع"
        case .image: return "صور"
        case .media: return "صوت ومقاطع"
        case .text: return "نصوص"
        case .files: return "ملفات"
        case .quick: return "أدوات سريعة"
        case .ai: return "المساعد الشخصي"
        case .calc: return "حاسبات ومحولات"
        }
    }
    var icon: String {
        switch self {
        case .archive: return "archivebox.fill"
        case .pdf: return "doc.richtext.fill"
        case .download: return "arrow.down.circle.fill"
        case .image: return "photo.fill"
        case .media: return "play.rectangle.fill"
        case .text: return "text.alignright"
        case .files: return "folder.fill"
        case .quick: return "bolt.fill"
        case .ai: return "sparkles"
        case .calc: return "function"
        }
    }
}

extension ToolCategory {
    var titleEN: String {
        switch self {
        case .archive: return "Archives"
        case .pdf: return "PDF Files"
        case .download: return "Video Downloads"
        case .image: return "Images"
        case .media: return "Audio and Video"
        case .text: return "Text"
        case .files: return "Files"
        case .quick: return "Quick Tools"
        case .ai: return "Personal Assistant"
        case .calc: return "Calculators and Converters"
        }
    }
    func localizedTitle(_ lang: String) -> String { lang == "en" ? titleEN : title }
}

enum InputKind {
    case none, text, onePDF, manyPDF, oneImage, manyImages, oneFile, manyFiles, oneVideo, manyVideos, oneAudio, manyAudio, mixedMedia
    var needsFiles: Bool { self != .none && self != .text }
    var allowsMultiple: Bool {
        switch self {
        case .manyPDF, .manyImages, .manyFiles, .manyVideos, .manyAudio, .mixedMedia: return true
        default: return false
        }
    }
    var pickerHint: String { localizedPickerHint("ar") }
    func localizedPickerHint(_ lang: String) -> String {
        if lang == "en" {
            switch self {
            case .onePDF, .manyPDF: return "Choose a document"
            case .oneImage, .manyImages: return "Choose an image"
            case .oneVideo, .manyVideos: return "Choose a video"
            case .oneAudio, .manyAudio: return "Choose an audio file"
            default: return "Choose a file"
            }
        }
        switch self {
        case .onePDF, .manyPDF: return "اختر مستندًا"
        case .oneImage, .manyImages: return "اختر صورة"
        case .oneVideo, .manyVideos: return "اختر مقطعًا"
        case .oneAudio, .manyAudio: return "اختر ملفًا صوتيًا"
        default: return "اختر ملفًا"
        }
    }
}

enum ParamKind { case text, number, picker, toggle, slider, password, multiline }

struct ParamDef: Identifiable {
    var id: String { key }
    let key: String
    let label: String
    let kind: ParamKind
    var options: [String] = []
    var def: String = ""
    var min: Double = 0
    var max: Double = 100
    var hint: String = ""
    var labelEN: String = ""
    func localizedLabel(_ lang: String) -> String {
        if lang != "en" { return label }
        if !labelEN.isEmpty { return labelEN }
        return ParamLabelsEN.map[label] ?? label
    }
    func localizedHint(_ lang: String) -> String {
        guard lang == "en" else { return hint }
        switch hint {
        case "بالصيغة: سنة-شهر-يوم": return "Format: year-month-day"
        case "مثال: محاضرة": return "Example: Lecture"
        case "استخدم رموز الرقم والتاريخ والاسم الأصلي كما في النمط الجاهز":
            return "Use the number, date, and original-name tokens as in the ready pattern"
        default:
            if hint.hasPrefix("مثال:") {
                return "Example:" + hint.dropFirst("مثال:".count)
            }
            return hint
        }
    }
    /// عرض الخيار بلغة الواجهة، وقيمته الداخلية تبقى كما هي للمحركات
    func localizedOption(_ option: String, _ lang: String) -> String {
        ParamOptionsDisplay.map[option]?[lang == "en" ? 1 : 0] ?? option
    }
}

/// أسماء عرض خيارات المعلمات: العربية أولًا ثم الإنجليزية،
/// وأسماء الصيغ تظهر برمزها وحده في سطرها لأنه اسمها الرسمي.
enum ParamOptionsDisplay {
    static let map: [String: [String]] = [
        "أبجدي صاعد": ["أبجدي صاعد", "Alphabetical, ascending"],
        "أبجدي نازل": ["أبجدي نازل", "Alphabetical, descending"],
        "أبيض": ["أبيض", "White"], "أحمر": ["أحمر", "Red"],
        "أخضر": ["أخضر", "Green"], "أزرق": ["أزرق", "Blue"],
        "أسود": ["أسود", "Black"], "أصفر": ["أصفر", "Yellow"],
        "أخمسة": ["A5", "A5"], "أربعة": ["A4", "A4"], "قانوني": ["قانوني", "Legal"],
        "أربعة لثلاثة": ["4:3", "4:3"], "ثلاثة لأربعة": ["3:4", "3:4"],
        "ستة عشر لتسعة": ["16:9", "16:9"], "تسعة لستة عشر": ["9:16", "9:16"],
        "مربع": ["مربع", "Square"],
        "أسفل": ["أسفل", "Bottom"], "أسفل الوسط": ["أسفل الوسط", "Bottom center"],
        "أسفل اليسار": ["أسفل اليسار", "Bottom left"],
        "أسفل اليمين": ["أسفل اليمين", "Bottom right"],
        "أعلى": ["أعلى", "Top"], "أعلى الوسط": ["أعلى الوسط", "Top center"],
        "وسط": ["وسط", "Center"],
        "أقوى": ["أقوى", "Strongest"], "قوي": ["قوي", "Strong"],
        "خفيف": ["خفيف", "Light"], "سريع": ["سريع", "Fast"],
        "متوسط": ["متوسط", "Medium"], "متوسطة": ["متوسطة", "Medium"],
        "منخفضة": ["منخفضة", "Low"], "عالية": ["عالية", "High"],
        "فائقة": ["فائقة", "Ultra"], "بدون ضغط": ["بدون ضغط", "No compression"],
        "إلى بيانات منظمة": ["إلى بيانات منظمة", "To structured data"],
        "إلى ست عشري": ["إلى ست عشري", "To hexadecimal"],
        "من ست عشري": ["من ست عشري", "From hexadecimal"],
        "إم بي فور": ["MP4", "MP4"], "موف": ["MOV", "MOV"],
        "جي بي إي جي": ["JPEG", "JPEG"], "بي إن جي": ["PNG", "PNG"],
        "هيك": ["HEIC", "HEIC"], "تيف": ["TIFF", "TIFF"],
        "الأسطر": ["الأسطر", "Lines"], "الحروف": ["الحروف", "Characters"],
        "الكلمات": ["الكلمات", "Words"],
        "الأطول أولًا": ["الأطول أولًا", "Longest first"],
        "الأقصر أولًا": ["الأقصر أولًا", "Shortest first"],
        "الصفحة الأولى": ["الصفحة الأولى", "First page"],
        "كل الصفحات": ["كل الصفحات", "All pages"],
        "الضعف": ["الضعف", "Double"], "النصف": ["النصف", "Half"],
        "ثلاثة أرباع": ["ثلاثة أرباع", "Three quarters"],
        "مرة ونصف": ["مرة ونصف", "One and a half times"],
        "بايت": ["بايت", "Bytes"], "كيلوبايت": ["كيلوبايت", "Kilobytes"],
        "ميجابايت": ["ميجابايت", "Megabytes"], "جيجابايت": ["جيجابايت", "Gigabytes"],
        "تيرابايت": ["تيرابايت", "Terabytes"],
        "بداية كل جملة": ["بداية كل جملة", "Start of each sentence"],
        "بداية كل كلمة": ["بداية كل كلمة", "Start of each word"],
        "كلها كبيرة": ["كلها كبيرة", "All uppercase"],
        "كلها صغيرة": ["كلها صغيرة", "All lowercase"],
        "تحقق فقط": ["تحقق فقط", "Verify only"],
        "تدوير يسار": ["تدوير يسار", "Rotate left"],
        "تدوير يمين": ["تدوير يمين", "Rotate right"],
        "قلب أفقي": ["قلب أفقي", "Flip horizontally"],
        "قلب عمودي": ["قلب عمودي", "Flip vertically"],
        "نصف دورة": ["نصف دورة", "Half turn"],
        "ترميز": ["ترميز", "Encode"], "فك ترميز": ["فك ترميز", "Decode"],
        "تنسيق": ["تنسيق", "Format"], "ضغط": ["ضغط", "Minify"],
        "حسب الصورة": ["حسب الصورة", "Match the image"],
        "خط": ["خط", "Line"], "دائرة": ["دائرة", "Circle"],
        "مستطيل": ["مستطيل", "Rectangle"], "رسالة": ["رسالة", "Message"],
        "عرض مرتب": ["عرض مرتب", "Pretty print"],
        "عكس الترتيب": ["عكس الترتيب", "Reverse the order"],
    ]
}

enum ParamLabelsEN {
    static let map: [String: String] = [
        "القيمة": "Value", "النص": "Text", "العنوان": "Title", "الموضع": "Position",
        "اللون": "Color", "حجم الخط": "Font size", "الجودة": "Quality", "العدد": "Count",
        "الطول": "Length", "كلمة المرور": "Password", "أعد كتابتها": "Repeat password",
        "اسم الأرشيف": "Archive name", "قوة الضغط": "Compression level", "الصفحات": "Pages",
        "رقم الصفحة": "Page number", "الشفافية": "Opacity", "من": "From", "إلى": "To",
        "العملية": "Operation", "الصيغة": "Format", "السرعة": "Speed", "النطاق": "Scope",
        "البداية بالثواني": "Start in seconds", "النهاية بالثواني (صفر للآخر)": "End in seconds (0 for end)",
        "العرض بالنقطة": "Width in points", "الاسم": "Name", "المقاس": "Size",
        "سعر الصرف (أدخله بنفسك)": "Exchange rate (enter it yourself)",
        "المبلغ": "Amount", "الرقم": "Number", "التاريخ والوقت": "Date and time",
        "سؤالك": "Your question", "طلبك": "Your request", "المفتاح": "Key",
        "أرقام": "Numbers", "إضافة اسم كل ملف قبل نصه": "Add each file name before its text",
        "إلى تاريخ": "To date", "ابحث عن": "Find", "استبدل بـ": "Replace with",
        "اسم الملف الناتج": "Output file name",
        "الارتفاع بالنقطة (صفر للنسبة)": "Height in points (0 keeps ratio)",
        "البدء من": "Start from", "البدء من رقم": "Start at number",
        "البصمة المتوقعة": "Expected fingerprint", "التباين": "Contrast",
        "التحويل": "Conversion", "الترتيب الجديد": "New order", "التشبع": "Saturation",
        "الحجم المستهدف بالكيلوبايت": "Target size in kilobytes", "الحدة": "Sharpness",
        "الدقة": "Resolution", "السطوع": "Brightness", "الشكل": "Shape",
        "الصفحات (اتركها فارغة للكل)": "Pages (leave empty for all)",
        "الصفحات المحذوفة": "Pages to delete", "الصيغة الجديدة": "New format",
        "العرض بالنقطة (صفر للنسبة)": "Width in points (0 keeps ratio)",
        "العكس": "Reverse", "الفرز": "Sorting", "الفلتر": "Filter",
        "القيم بالترتيب، كل قيمة في سطر": "Values in order, one per line",
        "الكلمة أو العبارة": "Word or phrase", "المؤلف": "Author",
        "المدة بالثواني": "Duration in seconds", "المسافة بين الصور": "Gap between images",
        "الموضوع": "Subject", "النسبة إن تركت المقاس صفرًا": "Ratio if size is left at 0",
        "النطاقات": "Ranges", "النمط": "Pattern",
        "بعد صفحة رقم (صفر للبداية)": "After page number (0 for start)",
        "تاريخ الميلاد": "Date of birth", "ترتيب النتيجة أبجديًا": "Sort the result alphabetically",
        "تصغير المقاس بالنسبة": "Scale size by ratio", "توحيد المسافات": "Normalize spaces",
        "توحيد علامات الترقيم المكررة": "Normalize repeated punctuation",
        "جودة الصور": "Image quality", "حجم الجزء بالميجابايت": "Part size in megabytes",
        "حجم الخط النسبي": "Relative font size", "حذف الأسطر الفارغة": "Remove empty lines",
        "رمز اللون": "Color code", "رموز خاصة": "Special symbols",
        "زاوية التدوير": "Rotation angle", "صيغة الصورة": "Image format",
        "عدد الأعمدة": "Number of columns", "عدد الصفحات": "Number of pages",
        "عدد اللقطات": "Number of frames", "عنوان المستند": "Document title",
        "كلمة في اسم الملف": "Word in the file name", "مقاس الصفحة": "Page size",
        "من تاريخ": "From date", "نسبة القص": "Crop ratio",
        "نسبة القص من كل جهة": "Crop ratio on each side", "نص التذييل": "Footer text",
        "نص الرأس": "Header text", "نص الملاحظة": "Note text",
        "نص قبل التاريخ": "Text before the date",
    ]
}

struct ToolDef: Identifiable {
    let id: String
    let title: String
    let cat: ToolCategory
    let icon: String
    let summary: String
    let input: InputKind
    var params: [ParamDef] = []
    var advanced: Bool = false
    var note: String = ""
    var titleEN: String = ""
    var summaryEN: String = ""
    var family: String = "الأساسية"
    var familyEN: String = "Core"
    var tags: [String] = []
    var preset: [String: String] = [:]
    var aiMode: String = ""
    func localizedTitle(_ lang: String) -> String {
        if lang == "en" { return titleEN.isEmpty ? (OriginalTitlesEN.map[id] ?? title) : titleEN }
        return title
    }
    func localizedSummary(_ lang: String) -> String {
        if lang == "en" {
            if !summaryEN.isEmpty { return summaryEN }
            return OriginalSummariesEN.map[id] ?? summary
        }
        return summary
    }
    func localizedFamily(_ lang: String) -> String { lang == "en" ? familyEN : family }
    func localizedNote(_ lang: String) -> String {
        guard lang == "en" else { return note }
        return ToolNotesEN.map[note] ?? note
    }
}


/// ترجمة ملاحظات الأدوات الظاهرة في شاشة الأداة
enum ToolNotesEN {
    static let map: [String: String] = [
        "مساعدك الشخصي مدمج في التطبيق ويعمل فورًا على جهازك دون تحميل أي شيء أو إعداد، ولا يغادر نصك الهاتف.":
            "Your personal assistant is built into the app and works instantly on your device, with nothing to download or set up. Your text never leaves the phone.",
        "لا نعرض سعرًا جاهزًا حتى لا يكون قديمًا، أدخل سعر اليوم بنفسك.":
            "We do not show a ready-made rate so it is never stale. Enter today’s rate yourself.",
        "الضغط يعيد رسم الصفحات صورًا، فيختفي النص القابل للنسخ.":
            "Compression redraws pages as images, so selectable text disappears.",
        "الطبقة المخفية تساعد البحث والنسخ، ودقتها حسب وضوح الصفحات.":
            "The hidden layer helps searching and copying. Its accuracy depends on page clarity.",
        "تحويل نصي بسيط يحفظ الفقرات، لا يطابق تنسيق الأصل.":
            "A simple text conversion that keeps paragraphs. It does not match the original layout.",
        "ينقل النص والفقرات فقط، والصور والجداول المعقدة لا تنتقل.":
            "Only text and paragraphs carry over. Images and complex tables do not.",
        "يفصل الأعمدة بالمسافات الكبيرة، وهو تقريبي للجداول البسيطة.":
            "Columns are split by wide gaps. This is approximate and suits simple tables.",
        "ينقل النص والفقرات، والتنسيق المعقد تقريبي.":
            "Text and paragraphs carry over. Complex formatting is approximate.",
        "يقرأ الورقة الأولى والنصوص والأرقام فقط.":
            "Reads the first sheet, text, and numbers only.",
        "ينقل نص كل شريحة في صفحة، دون الصور والخلفيات.":
            "Each slide’s text goes on its own page, without images or backgrounds.",
        "بعد التسطيح لا يمكن تعديل التعليقات، ويختفي النص القابل للنسخ.":
            "After flattening, annotations can no longer be edited and selectable text disappears.",
        "اترك القيم فارغة أول مرة لعرض أسماء الحقول وترتيبها.":
            "Leave the values empty the first time to see the field names and their order.",
        "الدعم يعتمد على وجود رابط وسائط مباشر في الصفحة، ولا نتجاوز حماية أو اشتراكات.":
            "Support depends on a direct media link on the page. We never bypass protection or subscriptions.",
        "إن لم يوجد رابط صوت مباشر، حمّل المقطع ثم استخرج صوته بأداة استخراج الصوت.":
            "If there is no direct audio link, download the video and extract its audio with the Extract Audio tool.",
        "الناتج بصيغة خاصة بهذا التطبيق، وفكه يكون بأداة فك التشفير هنا.":
            "The output uses this app’s own format. Decrypt it with the decryption tool here.",
    ]
}

private func tx(_ k: String, _ l: String, _ d: String = "", _ h: String = "") -> ParamDef {
    ParamDef(key: k, label: l, kind: .text, def: d, hint: h)
}
private func ml(_ k: String, _ l: String, _ d: String = "") -> ParamDef {
    ParamDef(key: k, label: l, kind: .multiline, def: d)
}
private func nm(_ k: String, _ l: String, _ d: String, _ h: String = "") -> ParamDef {
    ParamDef(key: k, label: l, kind: .number, def: d, hint: h)
}
private func pk(_ k: String, _ l: String, _ opts: [String], _ d: String? = nil) -> ParamDef {
    ParamDef(key: k, label: l, kind: .picker, options: opts, def: d ?? (opts.first ?? ""))
}
private func tg(_ k: String, _ l: String, _ d: Bool = false) -> ParamDef {
    ParamDef(key: k, label: l, kind: .toggle, def: d ? "1" : "0")
}
private func sl(_ k: String, _ l: String, _ d: Double, _ lo: Double, _ hi: Double) -> ParamDef {
    ParamDef(key: k, label: l, kind: .slider, def: String(d), min: lo, max: hi)
}
private func pw(_ k: String, _ l: String) -> ParamDef {
    ParamDef(key: k, label: l, kind: .password)
}

enum ToolRegistry {
    static let original: [ToolDef] = archive + pdf + download + image + media + text + files + quick
    static let all: [ToolDef] = original + MegaCatalog.all
    static let byID: [String: ToolDef] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
    static let byCategory: [ToolCategory: [ToolDef]] = Dictionary(grouping: all, by: { $0.cat })
    static let indexOfID: [String: Int] = Dictionary(uniqueKeysWithValues: all.enumerated().map { ($0.element.id, $0.offset + 1) })
    private static let searchIndex: [(ToolDef, String)] = all.map { tool in
        (tool, (tool.title + " " + tool.titleEN + " " + tool.summary + " " + tool.summaryEN + " "
               + tool.family + " " + tool.familyEN + " " + tool.tags.joined(separator: " ")
               + " " + tool.cat.title + " " + tool.cat.titleEN).lowercased())
    }
    static var familyCounts: [(family: String, familyEN: String, count: Int)] {
        var counts: [String: (String, Int)] = [:]
        for tool in all {
            let current = counts[tool.family] ?? (tool.familyEN, 0)
            counts[tool.family] = (current.0, current.1 + 1)
        }
        return counts.map { (family: $0.key, familyEN: $0.value.0, count: $0.value.1) }
            .sorted { $0.count > $1.count }
    }
    static func tool(_ id: String) -> ToolDef? { byID[id] }
    static func tools(in cat: ToolCategory) -> [ToolDef] { byCategory[cat] ?? [] }
    static func search(_ q: String) -> [ToolDef] {
        let s = q.trimmingCharacters(in: .whitespaces).lowercased()
        if s.isEmpty { return all }
        let words = s.split(separator: " ").map(String.init)
        return searchIndex.compactMap { pair in
            words.allSatisfy { pair.1.contains($0) } ? pair.0 : nil
        }
    }
    /// أدوات مقترحة حسب امتداد ملف مستورد
    static func suggested(forExtension ext: String) -> [ToolDef] {
        let e = ext.lowercased()
        let ids: [String]
        switch e {
        case "pdf": ids = ["pdfCompress", "pdfSplitEach", "pdfExtractText", "pdfToImages", "pdfMerge", "protectPDF"]
        case "zip", "tar": ids = ["zipExtract", "zipPreview", "zipTest"]
        case "jpg", "jpeg", "png", "heic", "webp", "gif", "tiff": ids = ["imgCompress", "pdfFromImages", "imgResize", "imgOCR", "imgConvert"]
        case "mp4", "mov", "m4v": ids = ["vidTrim", "vidExtractAudio", "vidCompress", "vidGIF", "vidFrames"]
        case "mp3", "m4a", "wav", "aac", "caf": ids = ["audTrim", "audConvert", "audMerge"]
        case "docx": ids = ["wordToPDF"]
        case "xlsx": ids = ["excelToPDF"]
        case "pptx": ids = ["pptToPDF"]
        case "txt", "csv", "json", "md": ids = ["txtFileToPDF", "fileHash", "encryptFile"]
        case "fwenc": ids = ["decryptFile"]
        default: ids = ["zipCreate", "encryptFile", "fileHash", "fileInfo"]
        }
        return ids.compactMap { tool($0) }
    }

    static let archive: [ToolDef] = [
        ToolDef(id: "zipCreate", title: "إنشاء أرشيف مضغوط", cat: .archive, icon: "archivebox.fill",
                summary: "اجمع ملفات في أرشيف واحد مضغوط", input: .manyFiles,
                params: [tx("name", "اسم الأرشيف", "أرشيف"), pk("level", "قوة الضغط", ["بدون ضغط", "سريع", "متوسط", "أقوى"], "متوسط")]),
        ToolDef(id: "zipExtract", title: "فك أرشيف مضغوط", cat: .archive, icon: "tray.and.arrow.up.fill",
                summary: "استخرج كل محتويات الأرشيف إلى المكتبة", input: .oneFile),
        ToolDef(id: "zipPreview", title: "معاينة محتوى الأرشيف", cat: .archive, icon: "list.bullet.rectangle.fill",
                summary: "اعرض أسماء الملفات وأحجامها دون فك", input: .oneFile),
        ToolDef(id: "zipExtractSome", title: "استخراج ملفات مختارة", cat: .archive, icon: "checklist",
                summary: "استخرج فقط ما يطابق كلمة تكتبها", input: .oneFile,
                params: [tx("match", "كلمة في اسم الملف", "", "مثال: محاضرة")], advanced: true),
        ToolDef(id: "zipTest", title: "اختبار سلامة الأرشيف", cat: .archive, icon: "checkmark.shield.fill",
                summary: "تحقق من بصمات الملفات داخل الأرشيف", input: .oneFile),
        ToolDef(id: "zipSplit", title: "ضغط وتقسيم أجزاء", cat: .archive, icon: "square.split.2x1.fill",
                summary: "أنشئ أرشيفًا ثم قسّمه أجزاء صغيرة للإرسال", input: .manyFiles,
                params: [tx("name", "اسم الأرشيف", "أرشيف"), nm("partMB", "حجم الجزء بالميجابايت", "10")], advanced: true),
        ToolDef(id: "tarExtract", title: "فك أرشيف تار", cat: .archive, icon: "shippingbox.fill",
                summary: "استخرج محتويات أرشيف تار البسيط", input: .oneFile, advanced: true),
        ToolDef(id: "splitFile", title: "تقسيم ملف كبير", cat: .archive, icon: "scissors",
                summary: "قسّم أي ملف إلى أجزاء مرقمة", input: .oneFile,
                params: [nm("partMB", "حجم الجزء بالميجابايت", "10")]),
        ToolDef(id: "joinParts", title: "تجميع أجزاء ملف", cat: .archive, icon: "puzzlepiece.extension.fill",
                summary: "اجمع الأجزاء المرقمة بالترتيب في ملف واحد", input: .manyFiles,
                params: [tx("name", "اسم الملف الناتج", "ملف-مجمع")]),
    ]

    static let pdf: [ToolDef] = [
        ToolDef(id: "pdfFromImages", title: "صور إلى بي دي إف", cat: .pdf, icon: "photo.on.rectangle.angled",
                summary: "حوّل صورًا مرتبة إلى مستند واحد", input: .manyImages,
                params: [pk("size", "مقاس الصفحة", ["حسب الصورة", "أربعة", "رسالة"], "حسب الصورة"),
                         sl("quality", "جودة الصور", 80, 30, 100)]),
        ToolDef(id: "pdfFromText", title: "كتابة مستند جديد", cat: .pdf, icon: "square.and.pencil",
                summary: "اكتب نصًا وحوّله إلى مستند مرتب", input: .text,
                params: [tx("title", "عنوان المستند", "مستند"), nm("font", "حجم الخط", "18")]),
        ToolDef(id: "scanToPDF", title: "مسح مستند بالكاميرا", cat: .pdf, icon: "doc.viewfinder.fill",
                summary: "صوّر أوراقًا وحوّلها إلى مستند", input: .none),
        ToolDef(id: "pdfMerge", title: "دمج مستندات", cat: .pdf, icon: "doc.on.doc.fill",
                summary: "اجمع مستندات كثيرة في ملف واحد بالترتيب", input: .manyPDF),
        ToolDef(id: "pdfSplitEach", title: "تقسيم كل صفحة", cat: .pdf, icon: "doc.on.doc",
                summary: "كل صفحة تصبح ملفًا مستقلًا", input: .onePDF),
        ToolDef(id: "pdfSplitRanges", title: "تقسيم بنطاقات", cat: .pdf, icon: "rectangle.split.3x1.fill",
                summary: "قسّم حسب نطاقات تكتبها", input: .onePDF,
                params: [tx("ranges", "النطاقات", "1-3,4-6", "مثال: 1-3,4-6,7")]),
        ToolDef(id: "pdfExtractPages", title: "استخراج صفحات", cat: .pdf, icon: "doc.badge.plus",
                summary: "خذ صفحات محددة في ملف جديد", input: .onePDF,
                params: [tx("pages", "الصفحات", "1,3,5", "مثال: 1,3-5")]),
        ToolDef(id: "pdfDeletePages", title: "حذف صفحات", cat: .pdf, icon: "doc.badge.minus",
                summary: "احذف صفحات محددة واحفظ الباقي", input: .onePDF,
                params: [tx("pages", "الصفحات المحذوفة", "2", "مثال: 2,4-6")]),
        ToolDef(id: "pdfReorder", title: "ترتيب الصفحات", cat: .pdf, icon: "arrow.up.arrow.down.square.fill",
                summary: "أعد ترتيب الصفحات بكتابة ترتيبها الجديد", input: .onePDF,
                params: [tx("order", "الترتيب الجديد", "3,2,1", "مثال: 3,1,2")], advanced: true),
        ToolDef(id: "pdfReverse", title: "عكس ترتيب الصفحات", cat: .pdf, icon: "arrow.left.arrow.right.square.fill",
                summary: "اقلب ترتيب الصفحات من الأخير للأول", input: .onePDF),
        ToolDef(id: "pdfRotate", title: "تدوير الصفحات", cat: .pdf, icon: "rotate.right.fill",
                summary: "دوّر كل الصفحات أو صفحات محددة", input: .onePDF,
                params: [pk("angle", "زاوية التدوير", ["90", "180", "270"], "90"),
                         tx("pages", "الصفحات (اتركها فارغة للكل)", "", "مثال: 1,3")]),
        ToolDef(id: "pdfCompress", title: "ضغط مستند", cat: .pdf, icon: "arrow.down.right.and.arrow.up.left",
                summary: "صغّر الحجم مع عرض الحجم قبل وبعد", input: .onePDF,
                params: [pk("level", "قوة الضغط", ["خفيف", "متوسط", "قوي"], "متوسط")],
                note: "الضغط يعيد رسم الصفحات صورًا، فيختفي النص القابل للنسخ."),
        ToolDef(id: "pdfToImages", title: "مستند إلى صور", cat: .pdf, icon: "photo.stack.fill",
                summary: "حوّل كل صفحة إلى صورة", input: .onePDF,
                params: [pk("format", "صيغة الصورة", ["جي بي إي جي", "بي إن جي"], "جي بي إي جي"),
                         pk("dpi", "الدقة", ["منخفضة", "متوسطة", "عالية", "فائقة"], "عالية")]),
        ToolDef(id: "pdfExtractText", title: "استخراج النص", cat: .pdf, icon: "text.quote",
                summary: "اسحب النص المكتوب داخل المستند", input: .onePDF),
        ToolDef(id: "pdfOCR", title: "قراءة النص من الصور", cat: .pdf, icon: "text.viewfinder",
                summary: "تعرف على النص العربي والإنجليزي في الصفحات المصورة", input: .onePDF),
        ToolDef(id: "pdfOCRSearchable", title: "مستند قابل للبحث", cat: .pdf, icon: "magnifyingglass.circle.fill",
                summary: "أضف طبقة نص مخفية فوق الصفحات المصورة", input: .onePDF, advanced: true,
                note: "الطبقة المخفية تساعد البحث والنسخ، ودقتها حسب وضوح الصفحات."),
        ToolDef(id: "pdfToHTML", title: "مستند إلى صفحة ويب", cat: .pdf, icon: "globe",
                summary: "حوّل النص إلى صفحة ويب بسيطة", input: .onePDF, advanced: true,
                note: "تحويل نصي بسيط يحفظ الفقرات، لا يطابق تنسيق الأصل."),
        ToolDef(id: "pdfToWord", title: "مستند إلى وورد", cat: .pdf, icon: "doc.text.fill",
                summary: "حوّل نص الصفحات إلى ملف وورد قابل للتحرير", input: .onePDF,
                note: "ينقل النص والفقرات فقط، والصور والجداول المعقدة لا تنتقل."),
        ToolDef(id: "pdfToExcel", title: "مستند إلى إكسل", cat: .pdf, icon: "tablecells.fill",
                summary: "حوّل أسطر النص إلى جدول بسيط", input: .onePDF, advanced: true,
                note: "يفصل الأعمدة بالمسافات الكبيرة، وهو تقريبي للجداول البسيطة."),
        ToolDef(id: "pdfToPPT", title: "مستند إلى عرض تقديمي", cat: .pdf, icon: "rectangle.on.rectangle.angled.fill",
                summary: "كل صفحة تصبح شريحة بصورتها ونصها", input: .onePDF, advanced: true),
        ToolDef(id: "wordToPDF", title: "وورد إلى بي دي إف", cat: .pdf, icon: "arrow.right.doc.on.clipboard",
                summary: "حوّل نص ملف وورد إلى مستند", input: .oneFile,
                note: "ينقل النص والفقرات، والتنسيق المعقد تقريبي."),
        ToolDef(id: "excelToPDF", title: "إكسل إلى بي دي إف", cat: .pdf, icon: "tablecells.badge.ellipsis",
                summary: "حوّل جدول إكسل إلى مستند", input: .oneFile, advanced: true,
                note: "يقرأ الورقة الأولى والنصوص والأرقام فقط."),
        ToolDef(id: "pptToPDF", title: "عرض تقديمي إلى بي دي إف", cat: .pdf, icon: "play.rectangle.on.rectangle.fill",
                summary: "حوّل نص الشرائح إلى مستند", input: .oneFile, advanced: true,
                note: "ينقل نص كل شريحة في صفحة، دون الصور والخلفيات."),
        ToolDef(id: "txtFileToPDF", title: "ملف نصي إلى بي دي إف", cat: .pdf, icon: "doc.plaintext.fill",
                summary: "حوّل ملفًا نصيًا أو جدولًا مفصولًا بفواصل", input: .oneFile,
                params: [nm("font", "حجم الخط", "16")]),
        ToolDef(id: "annotateText", title: "إضافة نص على صفحة", cat: .pdf, icon: "text.bubble.fill",
                summary: "اكتب تعليقًا ظاهرًا على صفحة تختارها", input: .onePDF,
                params: [ml("text", "النص"), nm("page", "رقم الصفحة", "1"),
                         pk("pos", "الموضع", ["أعلى", "وسط", "أسفل"], "أسفل"),
                         pk("color", "اللون", ["أحمر", "أزرق", "أسود", "أخضر"], "أحمر"),
                         nm("font", "حجم الخط", "20")]),
        ToolDef(id: "annotateDraw", title: "رسم على مستند", cat: .pdf, icon: "pencil.tip.crop.circle.fill",
                summary: "ارسم بيدك فوق صفحة من المستند", input: .onePDF),
        ToolDef(id: "highlightText", title: "تمييز كلمة في المستند", cat: .pdf, icon: "highlighter",
                summary: "ظلّل كل مواضع كلمة تبحث عنها", input: .onePDF,
                params: [tx("term", "الكلمة أو العبارة")]),
        ToolDef(id: "addShape", title: "إضافة شكل", cat: .pdf, icon: "square.on.circle.fill",
                summary: "مستطيل أو دائرة أو خط على صفحة", input: .onePDF,
                params: [pk("shape", "الشكل", ["مستطيل", "دائرة", "خط"], "مستطيل"),
                         nm("page", "رقم الصفحة", "1"),
                         pk("color", "اللون", ["أحمر", "أزرق", "أسود", "أخضر"], "أحمر")], advanced: true),
        ToolDef(id: "addNote", title: "ملاحظة لاصقة", cat: .pdf, icon: "note.text.badge.plus",
                summary: "أضف ملاحظة تظهر عند فتحها في قارئ المستندات", input: .onePDF,
                params: [ml("text", "نص الملاحظة"), nm("page", "رقم الصفحة", "1")], advanced: true),
        ToolDef(id: "signPDF", title: "توقيع مستند", cat: .pdf, icon: "signature",
                summary: "ارسم توقيعك أو استخدم توقيعًا محفوظًا", input: .onePDF),
        ToolDef(id: "watermarkText", title: "علامة مائية نصية", cat: .pdf, icon: "textformat.alt",
                summary: "نص شفاف مائل على كل الصفحات", input: .onePDF,
                params: [tx("text", "النص", "نسخة خاصة"), sl("opacity", "الشفافية", 25, 5, 80),
                         nm("font", "حجم الخط", "54")]),
        ToolDef(id: "watermarkImage", title: "علامة مائية بصورة", cat: .pdf, icon: "photo.badge.plus.fill",
                summary: "صورة شفافة على كل الصفحات، أول ملف المستند والثاني الصورة", input: .manyFiles,
                params: [sl("opacity", "الشفافية", 30, 5, 90)], advanced: true),
        ToolDef(id: "pageNumbers", title: "أرقام الصفحات", cat: .pdf, icon: "list.number",
                summary: "أضف رقم كل صفحة في الأسفل أو الأعلى", input: .onePDF,
                params: [pk("pos", "الموضع", ["أسفل الوسط", "أسفل اليسار", "أسفل اليمين", "أعلى الوسط"], "أسفل الوسط"),
                         nm("start", "البدء من", "1")]),
        ToolDef(id: "headerFooter", title: "رأس وتذييل", cat: .pdf, icon: "rectangle.topthird.inset.filled",
                summary: "نص ثابت أعلى كل صفحة وأسفلها", input: .onePDF,
                params: [tx("header", "نص الرأس"), tx("footer", "نص التذييل")], advanced: true),
        ToolDef(id: "protectPDF", title: "حماية بكلمة مرور", cat: .pdf, icon: "lock.doc.fill",
                summary: "اقفل المستند بكلمة مرور للفتح", input: .onePDF,
                params: [pw("pass", "كلمة المرور"), pw("pass2", "أعد كتابتها")]),
        ToolDef(id: "unlockPDF", title: "فتح مستند محمي", cat: .pdf, icon: "lock.open.fill",
                summary: "أزل الحماية بكلمة المرور التي تعرفها", input: .onePDF,
                params: [pw("pass", "كلمة المرور")]),
        ToolDef(id: "repairPDF", title: "إصلاح مستند", cat: .pdf, icon: "wrench.and.screwdriver.fill",
                summary: "أعد بناء المستند صفحة صفحة لتجاوز أعطال بسيطة", input: .onePDF, advanced: true),
        ToolDef(id: "comparePDF", title: "مقارنة مستندين", cat: .pdf, icon: "doc.on.doc.fill",
                summary: "قارن نص مستندين واعرض الأسطر المختلفة", input: .manyPDF),
        ToolDef(id: "searchPDF", title: "بحث داخل مستند", cat: .pdf, icon: "magnifyingglass",
                summary: "ابحث عن كلمة واعرض مواضعها وسياقها", input: .onePDF,
                params: [tx("term", "الكلمة أو العبارة")]),
        ToolDef(id: "pdfMetadata", title: "بيانات المستند", cat: .pdf, icon: "info.circle.fill",
                summary: "اعرض العنوان والمؤلف وعدد الصفحات والحجم", input: .onePDF),
        ToolDef(id: "pdfMetadataEdit", title: "تعديل بيانات المستند", cat: .pdf, icon: "pencil.circle.fill",
                summary: "غيّر العنوان والمؤلف والموضوع", input: .onePDF,
                params: [tx("title", "العنوان"), tx("author", "المؤلف"), tx("subject", "الموضوع")], advanced: true),
        ToolDef(id: "pdfMetadataRemove", title: "إزالة بيانات المستند", cat: .pdf, icon: "eraser.fill",
                summary: "امسح العنوان والمؤلف وبقية البيانات الوصفية", input: .onePDF, advanced: true),
        ToolDef(id: "flattenPDF", title: "تسطيح التعليقات", cat: .pdf, icon: "square.3.layers.3d.down.right.fill",
                summary: "ادمج التعليقات والتوقيعات في الصفحات نهائيًا", input: .onePDF, advanced: true,
                note: "بعد التسطيح لا يمكن تعديل التعليقات، ويختفي النص القابل للنسخ."),
        ToolDef(id: "fillForm", title: "تعبئة نموذج", cat: .pdf, icon: "list.bullet.clipboard.fill",
                summary: "اعرض حقول النموذج واملأها سطرًا سطرًا", input: .onePDF,
                params: [ml("values", "القيم بالترتيب، كل قيمة في سطر")], advanced: true,
                note: "اترك القيم فارغة أول مرة لعرض أسماء الحقول وترتيبها."),
        ToolDef(id: "cropMargins", title: "قص هوامش الصفحات", cat: .pdf, icon: "crop",
                summary: "قلّص هوامش كل الصفحات بنسبة تختارها", input: .onePDF,
                params: [sl("percent", "نسبة القص من كل جهة", 8, 1, 40)], advanced: true),
        ToolDef(id: "resizePages", title: "تغيير مقاس الصفحات", cat: .pdf, icon: "arrow.up.left.and.arrow.down.right",
                summary: "حوّل كل الصفحات إلى مقاس موحد", input: .onePDF,
                params: [pk("size", "المقاس", ["أربعة", "أخمسة", "رسالة", "قانوني"], "أربعة")], advanced: true),
        ToolDef(id: "blankPages", title: "إضافة صفحات فارغة", cat: .pdf, icon: "doc.badge.plus.fill",
                summary: "أدرج صفحات فارغة في موضع تختاره", input: .onePDF,
                params: [nm("count", "عدد الصفحات", "1"), nm("after", "بعد صفحة رقم (صفر للبداية)", "0")]),
        ToolDef(id: "dateStamp", title: "ختم التاريخ", cat: .pdf, icon: "calendar.badge.clock",
                summary: "اختم كل صفحة أو الأولى بتاريخ اليوم", input: .onePDF,
                params: [pk("scope", "النطاق", ["الصفحة الأولى", "كل الصفحات"], "الصفحة الأولى"),
                         tx("label", "نص قبل التاريخ", "التاريخ")]),
    ]

    static let download: [ToolDef] = [
        ToolDef(id: "downloadVideo", title: "تحميل مقطع من رابط", cat: .download, icon: "arrow.down.circle.fill",
                summary: "الصق رابطًا وسنبحث عن ملف المقطع المباشر", input: .none,
                note: "الدعم يعتمد على وجود رابط وسائط مباشر في الصفحة، ولا نتجاوز حماية أو اشتراكات."),
        ToolDef(id: "downloadAudioOnly", title: "تحميل الصوت فقط", cat: .download, icon: "waveform.circle.fill",
                summary: "ابحث عن رابط صوت مباشر في الصفحة وحمّله", input: .none,
                note: "إن لم يوجد رابط صوت مباشر، حمّل المقطع ثم استخرج صوته بأداة استخراج الصوت."),
        ToolDef(id: "grabThumbnail", title: "جلب صورة مصغرة", cat: .download, icon: "photo.circle.fill",
                summary: "اجلب صورة المعاينة من رابط صفحة", input: .none),
        ToolDef(id: "downloadHistory", title: "سجل التحميلات", cat: .download, icon: "clock.arrow.circlepath",
                summary: "اعرض ما حمّلته وافتحه أو احذفه من السجل", input: .none),
    ]

    static let image: [ToolDef] = [
        ToolDef(id: "imgConvert", title: "تحويل صيغة صورة", cat: .image, icon: "arrow.triangle.2.circlepath",
                summary: "حوّل بين الصيغ الشائعة للصور", input: .manyImages,
                params: [pk("format", "الصيغة الجديدة", ["جي بي إي جي", "بي إن جي", "هيك", "تيف"], "جي بي إي جي"),
                         sl("quality", "الجودة", 90, 30, 100)]),
        ToolDef(id: "imgResize", title: "تغيير مقاس صورة", cat: .image, icon: "aspectratio.fill",
                summary: "غيّر العرض والارتفاع أو النسبة", input: .manyImages,
                params: [nm("width", "العرض بالنقطة (صفر للنسبة)", "0"), nm("height", "الارتفاع بالنقطة (صفر للنسبة)", "0"),
                         sl("percent", "النسبة إن تركت المقاس صفرًا", 50, 5, 200)]),
        ToolDef(id: "imgCompress", title: "ضغط صورة", cat: .image, icon: "arrow.down.right.and.arrow.up.left.circle.fill",
                summary: "صغّر حجم الصورة بجودة تختارها", input: .manyImages,
                params: [sl("quality", "الجودة", 70, 10, 95), sl("scale", "تصغير المقاس بالنسبة", 100, 10, 100)]),
        ToolDef(id: "imgTargetSize", title: "صورة بحجم مستهدف", cat: .image, icon: "target",
                summary: "اضغط حتى تصل الصورة لحجم تقريبي تطلبه", input: .oneImage,
                params: [nm("kb", "الحجم المستهدف بالكيلوبايت", "500")]),
        ToolDef(id: "imgCrop", title: "قص صورة", cat: .image, icon: "crop.rotate",
                summary: "قص من الجهات بنسب أو بنسبة عرض لارتفاع", input: .oneImage,
                params: [pk("ratio", "نسبة القص", ["مربع", "أربعة لثلاثة", "ستة عشر لتسعة", "ثلاثة لأربعة", "تسعة لستة عشر"], "مربع")]),
        ToolDef(id: "imgRotate", title: "تدوير وقلب صورة", cat: .image, icon: "rotate.left.fill",
                summary: "دوّر الصورة أو اقلبها أفقيًا وعموديًا", input: .manyImages,
                params: [pk("op", "العملية", ["تدوير يمين", "تدوير يسار", "قلب أفقي", "قلب عمودي", "نصف دورة"], "تدوير يمين")]),
        ToolDef(id: "imgFilter", title: "فلاتر صور", cat: .image, icon: "camera.filters",
                summary: "طبّق فلترًا فنيًا أو تحسينيًا على الصورة", input: .manyImages,
                params: [pk("filter", "الفلتر", ImageTools.filterNames, ImageTools.filterNames.first)]),
        ToolDef(id: "imgAdjust", title: "ضبط الإضاءة والألوان", cat: .image, icon: "slider.horizontal.3",
                summary: "السطوع والتباين والتشبع والحدة", input: .oneImage,
                params: [sl("bright", "السطوع", 0, -50, 50), sl("contrast", "التباين", 100, 50, 180),
                         sl("sat", "التشبع", 100, 0, 200), sl("sharp", "الحدة", 0, 0, 100)], advanced: true),
        ToolDef(id: "imgText", title: "كتابة على صورة", cat: .image, icon: "textformat.size.larger",
                summary: "أضف نصًا ظاهرًا على الصورة", input: .oneImage,
                params: [ml("text", "النص"), pk("pos", "الموضع", ["أسفل", "أعلى", "وسط"], "أسفل"),
                         pk("color", "اللون", ["أبيض", "أسود", "أحمر", "أصفر"], "أبيض"),
                         nm("font", "حجم الخط النسبي", "48")]),
        ToolDef(id: "imgDraw", title: "رسم على صورة", cat: .image, icon: "scribble.variable",
                summary: "ارسم بيدك فوق الصورة واحفظها", input: .oneImage),
        ToolDef(id: "imgWatermark", title: "علامة مائية على صورة", cat: .image, icon: "drop.fill",
                summary: "نص شفاف مائل يحمي صورتك", input: .manyImages,
                params: [tx("text", "النص", "حقوقي محفوظة"), sl("opacity", "الشفافية", 35, 5, 90)]),
        ToolDef(id: "imgGrid", title: "دمج صور في شبكة", cat: .image, icon: "square.grid.2x2.fill",
                summary: "رتّب صورًا كثيرة في صورة واحدة", input: .manyImages,
                params: [nm("cols", "عدد الأعمدة", "2"), nm("gap", "المسافة بين الصور", "12")]),
        ToolDef(id: "imgStripMeta", title: "إزالة بيانات الصورة", cat: .image, icon: "eye.slash.fill",
                summary: "امسح الموقع والوقت ونوع الجهاز من الصورة", input: .manyImages),
        ToolDef(id: "imgOCR", title: "صورة إلى نص", cat: .image, icon: "text.viewfinder",
                summary: "اقرأ النص العربي والإنجليزي من الصورة", input: .oneImage),
        ToolDef(id: "imgInfo", title: "معلومات صورة", cat: .image, icon: "info.circle.fill",
                summary: "المقاس والحجم والصيغة والبيانات الوصفية", input: .oneImage),
    ]

    static let media: [ToolDef] = [
        ToolDef(id: "vidTrim", title: "قص مقطع", cat: .media, icon: "scissors.circle.fill",
                summary: "خذ جزءًا من المقطع بالثواني", input: .oneVideo,
                params: [nm("start", "البداية بالثواني", "0"), nm("end", "النهاية بالثواني (صفر للآخر)", "0")]),
        ToolDef(id: "vidExtractAudio", title: "استخراج صوت مقطع", cat: .media, icon: "waveform.badge.plus",
                summary: "اسحب صوت المقطع ملفًا صوتيًا", input: .oneVideo),
        ToolDef(id: "vidCompress", title: "ضغط مقطع", cat: .media, icon: "arrow.down.right.video.fill",
                summary: "صغّر حجم المقطع بجودة تختارها", input: .oneVideo,
                params: [pk("quality", "الجودة", ["منخفضة", "متوسطة", "عالية"], "متوسطة")]),
        ToolDef(id: "vidConvert", title: "تحويل صيغة مقطع", cat: .media, icon: "arrow.triangle.2.circlepath.circle.fill",
                summary: "حوّل المقطع إلى صيغة متوافقة مع الآيفون", input: .oneVideo,
                params: [pk("format", "الصيغة", ["إم بي فور", "موف"], "إم بي فور")]),
        ToolDef(id: "vidFrames", title: "صور من مقطع", cat: .media, icon: "film.stack.fill",
                summary: "استخرج لقطات موزعة على مدة المقطع", input: .oneVideo,
                params: [nm("count", "عدد اللقطات", "6")]),
        ToolDef(id: "vidGIF", title: "صورة متحركة من مقطع", cat: .media, icon: "photo.stack",
                summary: "حوّل جزءًا قصيرًا إلى صورة متحركة", input: .oneVideo,
                params: [nm("start", "البداية بالثواني", "0"), nm("seconds", "المدة بالثواني", "3"),
                         nm("width", "العرض بالنقطة", "360")]),
        ToolDef(id: "vidMute", title: "كتم صوت مقطع", cat: .media, icon: "speaker.slash.fill",
                summary: "احذف الصوت وأبق الصورة", input: .oneVideo),
        ToolDef(id: "vidMerge", title: "دمج مقاطع", cat: .media, icon: "rectangle.stack.fill.badge.plus",
                summary: "اجمع مقاطع متتالية في مقطع واحد", input: .manyVideos),
        ToolDef(id: "vidSpeed", title: "سرعة مقطع", cat: .media, icon: "gauge.with.dots.needle.50percent",
                summary: "سرّع المقطع أو أبطئه", input: .oneVideo,
                params: [pk("speed", "السرعة", ["النصف", "ثلاثة أرباع", "مرة ونصف", "الضعف"], "الضعف")], advanced: true),
        ToolDef(id: "vidInfo", title: "معلومات مقطع", cat: .media, icon: "info.circle.fill",
                summary: "المدة والمقاس والحجم ووجود الصوت", input: .oneVideo),
        ToolDef(id: "audTrim", title: "قص صوت", cat: .media, icon: "waveform.path.ecg",
                summary: "خذ جزءًا من ملف صوتي بالثواني", input: .oneAudio,
                params: [nm("start", "البداية بالثواني", "0"), nm("end", "النهاية بالثواني (صفر للآخر)", "0")]),
        ToolDef(id: "audMerge", title: "دمج أصوات", cat: .media, icon: "waveform.badge.magnifyingglass",
                summary: "اجمع ملفات صوتية متتالية", input: .manyAudio),
        ToolDef(id: "audConvert", title: "تحويل صيغة صوت", cat: .media, icon: "arrow.triangle.2.circlepath",
                summary: "حوّل الصوت إلى صيغة متوافقة", input: .oneAudio),
        ToolDef(id: "recordAudio", title: "تسجيل صوت وتحويله لنص", cat: .media, icon: "mic.circle.fill",
                summary: "سجّل صوتك واحفظه وحوّله إلى نص عربي", input: .none),
    ]

    static let text: [ToolDef] = [
        ToolDef(id: "txtCount", title: "عدّ النص", cat: .text, icon: "number.circle.fill",
                summary: "الكلمات والحروف والأسطر ووقت القراءة", input: .text),
        ToolDef(id: "txtClean", title: "تنظيف نص", cat: .text, icon: "sparkles",
                summary: "مسافات زائدة وأسطر فارغة وتكرار علامات", input: .text,
                params: [tg("spaces", "توحيد المسافات", true), tg("blank", "حذف الأسطر الفارغة", true),
                         tg("punct", "توحيد علامات الترقيم المكررة")]),
        ToolDef(id: "txtCase", title: "حالة الحروف", cat: .text, icon: "textformat",
                summary: "كبيرة أو صغيرة أو بداية كل كلمة", input: .text,
                params: [pk("mode", "التحويل", ["كلها كبيرة", "كلها صغيرة", "بداية كل كلمة", "بداية كل جملة"], "كلها كبيرة")]),
        ToolDef(id: "txtDedup", title: "حذف الأسطر المكررة", cat: .text, icon: "list.bullet.minus",
                summary: "أبق كل سطر مرة واحدة", input: .text,
                params: [tg("sorted", "ترتيب النتيجة أبجديًا")]),
        ToolDef(id: "txtSort", title: "فرز الأسطر", cat: .text, icon: "arrow.up.arrow.down",
                summary: "رتّب الأسطر أبجديًا أو حسب الطول", input: .text,
                params: [pk("mode", "الفرز", ["أبجدي صاعد", "أبجدي نازل", "الأقصر أولًا", "الأطول أولًا", "عكس الترتيب"], "أبجدي صاعد")]),
        ToolDef(id: "txtReplace", title: "بحث واستبدال", cat: .text, icon: "arrow.left.arrow.right",
                summary: "استبدل كل مواضع كلمة بأخرى", input: .text,
                params: [tx("find", "ابحث عن"), tx("with", "استبدل بـ")]),
        ToolDef(id: "txtCompare", title: "مقارنة نصين", cat: .text, icon: "doc.text.magnifyingglass",
                summary: "الصق نصين يفصل بينهما سطر من ثلاث شرطات", input: .text),
        ToolDef(id: "txtBase64", title: "ترميز وفك ترميز", cat: .text, icon: "lock.rectangle.stack.fill",
                summary: "حوّل النص إلى ترميز آمن للإرسال أو العكس", input: .text,
                params: [pk("mode", "العملية", ["ترميز", "فك ترميز"], "ترميز")]),
        ToolDef(id: "txtURLCode", title: "ترميز الروابط", cat: .text, icon: "link.circle.fill",
                summary: "رمّز رابطًا أو فك ترميزه", input: .text,
                params: [pk("mode", "العملية", ["ترميز", "فك ترميز"], "ترميز")]),
        ToolDef(id: "txtHex", title: "نص إلى ست عشري", cat: .text, icon: "number.square.fill",
                summary: "حوّل النص إلى رموز ست عشرية أو العكس", input: .text,
                params: [pk("mode", "العملية", ["إلى ست عشري", "من ست عشري"], "إلى ست عشري")], advanced: true),
        ToolDef(id: "txtLinks", title: "استخراج الروابط والبريد", cat: .text, icon: "link.badge.plus",
                summary: "اسحب الروابط وعناوين البريد والأرقام من نص", input: .text),
        ToolDef(id: "txtJSON", title: "تنسيق بيانات منظمة", cat: .text, icon: "curlybraces.square.fill",
                summary: "نسّق البيانات أو اضغطها أو تحقق منها", input: .text,
                params: [pk("mode", "العملية", ["تنسيق", "ضغط", "تحقق فقط"], "تنسيق")], advanced: true),
        ToolDef(id: "txtCSV", title: "جدول مفصول بفواصل", cat: .text, icon: "tablecells",
                summary: "اعرض الجدول مرتبًا أو حوّله لبيانات منظمة", input: .text,
                params: [pk("mode", "العملية", ["عرض مرتب", "إلى بيانات منظمة"], "عرض مرتب")], advanced: true),
        ToolDef(id: "txtReverse", title: "عكس النص", cat: .text, icon: "arrow.uturn.backward.circle.fill",
                summary: "اعكس الحروف أو الكلمات أو الأسطر", input: .text,
                params: [pk("mode", "العكس", ["الحروف", "الكلمات", "الأسطر"], "الأسطر")]),
    ]

    static let files: [ToolDef] = [
        ToolDef(id: "fileHash", title: "بصمة ملف", cat: .files, icon: "fingerprint",
                summary: "احسب بصمة الملف للتحقق من سلامته", input: .manyFiles),
        ToolDef(id: "hashVerify", title: "التحقق من بصمة", cat: .files, icon: "checkmark.seal.fill",
                summary: "قارن بصمة ملف ببصمة تتوقعها", input: .oneFile,
                params: [tx("expected", "البصمة المتوقعة")]),
        ToolDef(id: "fileDuplicates", title: "إيجاد المكررات", cat: .files, icon: "doc.on.doc.fill",
                summary: "اكتشف الملفات المتطابقة بين ما تختاره", input: .manyFiles),
        ToolDef(id: "fileLarge", title: "أكبر ملفات المكتبة", cat: .files, icon: "externaldrive.fill.badge.exclamationmark",
                summary: "اعرض أكبر ملفاتك لتنظيف المساحة", input: .none),
        ToolDef(id: "batchRename", title: "إعادة تسمية دفعات", cat: .files, icon: "pencil.and.list.clipboard",
                summary: "سمّ ملفات كثيرة بنمط وترقيم وتاريخ", input: .manyFiles,
                params: [tx("pattern", "النمط", "ملف-{n}", "استخدم رموز الرقم والتاريخ والاسم الأصلي كما في النمط الجاهز"),
                         nm("start", "البدء من رقم", "1")]),
        ToolDef(id: "encryptFile", title: "تشفير ملف بكلمة مرور", cat: .files, icon: "lock.fill",
                summary: "اقفل أي ملف بتشفير قوي وكلمة مرور", input: .oneFile,
                params: [pw("pass", "كلمة المرور"), pw("pass2", "أعد كتابتها")],
                note: "الناتج بصيغة خاصة بهذا التطبيق، وفكه يكون بأداة فك التشفير هنا."),
        ToolDef(id: "decryptFile", title: "فك تشفير ملف", cat: .files, icon: "lock.open.fill",
                summary: "افتح ملفًا شفّرته بهذا التطبيق", input: .oneFile,
                params: [pw("pass", "كلمة المرور")]),
        ToolDef(id: "fileInfo", title: "معلومات ملف", cat: .files, icon: "info.circle.fill",
                summary: "الحجم والنوع وتاريخ الإنشاء والتعديل", input: .manyFiles),
        ToolDef(id: "mergeTextFiles", title: "دمج ملفات نصية", cat: .files, icon: "doc.text.below.ecg.fill",
                summary: "اجمع ملفات نصية في ملف واحد", input: .manyFiles,
                params: [tg("titles", "إضافة اسم كل ملف قبل نصه", true)]),
        ToolDef(id: "fileToText", title: "ملف إلى نص مرمّز", cat: .files, icon: "doc.badge.arrow.up.fill",
                summary: "حوّل ملفًا صغيرًا إلى نص يمكن لصقه وإرساله", input: .oneFile, advanced: true),
        ToolDef(id: "textToFile", title: "نص مرمّز إلى ملف", cat: .files, icon: "doc.badge.arrow.down.fill",
                summary: "استرجع ملفًا من نص مرمّز لصقته", input: .text,
                params: [tx("name", "اسم الملف الناتج", "ملف-مسترجع.bin")], advanced: true),
    ]

    static let quick: [ToolDef] = [
        ToolDef(id: "qrCreate", title: "إنشاء رمز استجابة سريعة", cat: .quick, icon: "qrcode",
                summary: "حوّل نصًا أو رابطًا إلى رمز قابل للمسح", input: .text),
        ToolDef(id: "qrScan", title: "مسح رمز بالكاميرا", cat: .quick, icon: "qrcode.viewfinder",
                summary: "امسح رمز استجابة سريعة أو باركود", input: .none),
        ToolDef(id: "barcodeCreate", title: "إنشاء باركود", cat: .quick, icon: "barcode",
                summary: "حوّل رقمًا أو نصًا قصيرًا إلى باركود", input: .text),
        ToolDef(id: "passwordGen", title: "مولّد كلمات مرور", cat: .quick, icon: "key.fill",
                summary: "كلمات قوية عشوائية بطول تختاره", input: .none,
                params: [nm("length", "الطول", "16"), nm("count", "العدد", "5"),
                         tg("symbols", "رموز خاصة", true), tg("digits", "أرقام", true)]),
        ToolDef(id: "secureNotes", title: "ملاحظات آمنة", cat: .quick, icon: "note.text",
                summary: "ملاحظات مشفرة على جهازك بكلمة مرورك", input: .none),
        ToolDef(id: "unitConvert", title: "تحويل الوحدات", cat: .quick, icon: "ruler.fill",
                summary: "طول ووزن وحرارة ومساحة وحجم وسرعة", input: .none,
                params: [nm("value", "القيمة", "1"),
                         pk("from", "من", UnitTools.allNames, "كيلومتر"),
                         pk("to", "إلى", UnitTools.allNames, "ميل")]),
        ToolDef(id: "dataConvert", title: "تحويل أحجام البيانات", cat: .quick, icon: "externaldrive.fill",
                summary: "بايت وكيلوبايت وميجابايت وجيجابايت", input: .none,
                params: [nm("value", "القيمة", "1"),
                         pk("from", "من", ["بايت", "كيلوبايت", "ميجابايت", "جيجابايت", "تيرابايت"], "جيجابايت"),
                         pk("to", "إلى", ["بايت", "كيلوبايت", "ميجابايت", "جيجابايت", "تيرابايت"], "ميجابايت")]),
        ToolDef(id: "colorTools", title: "أدوات الألوان", cat: .quick, icon: "paintpalette.fill",
                summary: "حوّل لونًا بين الصيغ واعرض درجاته", input: .none,
                params: [tx("hex", "رمز اللون", "#0E7A6E")]),
        ToolDef(id: "ageCalc", title: "حساب العمر", cat: .quick, icon: "birthday.cake.fill",
                summary: "عمرك بالسنوات والأشهر والأيام", input: .none,
                params: [tx("birth", "تاريخ الميلاد", "2000-01-01", "بالصيغة: سنة-شهر-يوم")]),
        ToolDef(id: "dateDiff", title: "الفرق بين تاريخين", cat: .quick, icon: "calendar.badge.minus",
                summary: "احسب الأيام بين تاريخين", input: .none,
                params: [tx("from", "من تاريخ", "2026-01-01", "بالصيغة: سنة-شهر-يوم"),
                         tx("to", "إلى تاريخ", "2026-12-31", "بالصيغة: سنة-شهر-يوم")]),
        ToolDef(id: "storageInfo", title: "مساحة الجهاز والمكتبة", cat: .quick, icon: "internaldrive.fill",
                summary: "المساحة الحرة وحجم ملفات التطبيق", input: .none),
        ToolDef(id: "uuidGen", title: "مولّد معرفات فريدة", cat: .quick, icon: "number.square.fill",
                summary: "معرفات عشوائية فريدة للاستخدام التقني", input: .none,
                params: [nm("count", "العدد", "5")], advanced: true),
        ToolDef(id: "timestampConvert", title: "تحويل الطابع الزمني", cat: .quick, icon: "clock.badge.checkmark.fill",
                summary: "حوّل رقم الطابع الزمني إلى تاريخ والعكس", input: .text, advanced: true),
    ]
}
