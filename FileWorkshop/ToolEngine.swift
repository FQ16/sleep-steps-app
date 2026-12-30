import Foundation
import UIKit
import PDFKit
import AVFoundation

struct ToolResult {
    var files: [URL] = []
    var message: String = "تم بنجاح"
    var text: String? = nil
    var image: UIImage? = nil
}

enum ToolEngine {
    static let specialIDs: Set<String> = [
        "scanToPDF", "annotateDraw", "signPDF", "downloadVideo", "downloadAudioOnly",
        "grabThumbnail", "downloadHistory", "imgDraw", "recordAudio", "qrScan", "secureNotes",
    ]

    private static func s(_ p: [String: String], _ key: String, _ def: String = "") -> String {
        let v = p[key] ?? def
        return v
    }
    private static func d(_ p: [String: String], _ key: String, _ def: Double = 0) -> Double {
        Double((p[key] ?? "").replacingOccurrences(of: "٫", with: ".")) ?? def
    }
    private static func i(_ p: [String: String], _ key: String, _ def: Int = 0) -> Int {
        Int(d(p, key, Double(def)))
    }
    private static func b(_ p: [String: String], _ key: String) -> Bool {
        p[key] == "1" || p[key] == "true"
    }
    private static func first(_ inputs: [URL]) throws -> URL {
        guard let url = inputs.first else { throw FWError.msg("اختر ملفًا أولًا") }
        return url
    }
    private static func saveText(_ text: String, base: String, suffix: String) throws -> URL {
        let dest = Files.outputURL(base: base, suffix: suffix, ext: "txt")
        try Files.write(Data(text.utf8), to: dest)
        return dest
    }
    private static func textResult(_ text: String, base: String, suffix: String, message: String) throws -> ToolResult {
        let file = try saveText(text, base: base, suffix: suffix)
        return ToolResult(files: [file], message: message, text: text)
    }

    static func run(tool: ToolDef, inputs: [URL], params: [String: String], text: String,
                    settings: AppSettings = AppSettings()) async throws -> ToolResult {
        if !tool.preset.isEmpty {
            var merged: [String: String] = [:]
            for param in tool.params { merged[param.key] = param.def }
            for (key, value) in params { merged[key] = value }
            return try await MegaEngine.run(tool: tool, inputs: inputs, params: merged,
                                            text: text, settings: settings)
        }
        let p = params
        switch tool.id {

        // MARK: ضغط وفك
        case "zipCreate", "zipSplit":
            if inputs.isEmpty { throw FWError.msg("اختر ملفات للضغط") }
            let levelName = s(p, "level", "متوسط")
            let level = levelName == "بدون ضغط" ? 0 : (levelName == "سريع" ? 1 : (levelName == "أقوى" ? 3 : 2))
            let data = try ZipTools.create(files: inputs, level: level)
            let name = Files.sanitize(s(p, "name", "أرشيف"))
            let archive = Files.uniqueURL(in: Files.library, name: name.hasSuffix(".zip") ? name : name + ".zip")
            try Files.write(data, to: archive)
            if tool.id == "zipCreate" {
                return ToolResult(files: [archive],
                                  message: "أنشأنا الأرشيف من \(inputs.count) ملف، وحجمه \(Fmt.size(Fmt.size(of: archive))).")
            }
            let partMB = max(1, d(p, "partMB", 10))
            let parts = try ZipTools.split(file: archive, partBytes: Int(partMB * 1024 * 1024), to: Files.library)
            return ToolResult(files: [archive] + parts,
                              message: "أنشأنا الأرشيف وقسّمناه إلى \(parts.count) جزء.")
        case "zipExtract":
            let url = try first(inputs)
            let folder = Files.uniqueURL(in: Files.library,
                                         name: url.deletingPathExtension().lastPathComponent + "-مفكوك")
            let written = try ZipTools.extract(archive: url, to: folder)
            return ToolResult(files: written, message: "استخرجنا \(written.count) ملف في مجلد جديد بالمكتبة.")
        case "zipExtractSome":
            let url = try first(inputs)
            let match = s(p, "match")
            if match.isEmpty { throw FWError.msg("اكتب كلمة من اسم الملفات المطلوبة") }
            let folder = Files.uniqueURL(in: Files.library,
                                         name: url.deletingPathExtension().lastPathComponent + "-مختار")
            let written = try ZipTools.extract(archive: url, to: folder, match: match)
            return ToolResult(files: written, message: "استخرجنا \(written.count) ملف يطابق كلمتك.")
        case "zipPreview":
            let url = try first(inputs)
            let report = try ZipTools.preview(archive: url)
            return ToolResult(message: "هذه محتويات الأرشيف.", text: report)
        case "zipTest":
            let url = try first(inputs)
            let report = try ZipTools.test(archive: url)
            return ToolResult(message: "انتهى اختبار السلامة.", text: report)
        case "tarExtract":
            let url = try first(inputs)
            let folder = Files.uniqueURL(in: Files.library,
                                         name: url.deletingPathExtension().lastPathComponent + "-مفكوك")
            let written = try ZipTools.extractTar(archive: url, to: folder)
            return ToolResult(files: written, message: "استخرجنا \(written.count) ملف من أرشيف التار.")
        case "splitFile":
            let url = try first(inputs)
            let partMB = max(1, d(p, "partMB", 10))
            let parts = try ZipTools.split(file: url, partBytes: Int(partMB * 1024 * 1024), to: Files.library)
            return ToolResult(files: parts, message: "قسّمنا الملف إلى \(parts.count) جزء مرقم.")
        case "joinParts":
            let name = s(p, "name", "ملف-مجمع")
            let joined = try ZipTools.join(parts: inputs, name: name, to: Files.library)
            return ToolResult(files: [joined], message: "جمعنا \(inputs.count) جزء في ملف واحد.")

        // MARK: بي دي إف
        case "pdfFromImages":
            let dest = try PDFTools.fromImages(inputs, sizeName: s(p, "size", "حسب الصورة"),
                                               quality: CGFloat(d(p, "quality", 80)) / 100)
            return ToolResult(files: [dest], message: "حوّلنا \(inputs.count) صورة إلى مستند واحد.")
        case "pdfFromText":
            if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                throw FWError.msg("اكتب نص المستند أولًا")
            }
            let dest = try PDFTools.fromText(title: s(p, "title", "مستند"), body: text,
                                             fontSize: CGFloat(d(p, "font", 18)))
            return ToolResult(files: [dest], message: "أنشأنا المستند وحفظناه في المكتبة.")
        case "pdfMerge":
            let dest = try PDFTools.merge(inputs)
            return ToolResult(files: [dest], message: "دمجنا \(inputs.count) مستند في ملف واحد.")
        case "pdfSplitEach":
            let dests = try PDFTools.splitEach(try first(inputs))
            return ToolResult(files: dests, message: "قسّمنا المستند إلى \(dests.count) ملف، ملف لكل صفحة.")
        case "pdfSplitRanges":
            let url = try first(inputs)
            let doc = try PDFTools.open(url)
            let groups = try parseRanges(s(p, "ranges"), total: doc.pageCount)
            var dests: [URL] = []
            for (index, group) in groups.enumerated() {
                dests.append(try PDFTools.subset(url, pages: group, suffix: "جزء-\(index + 1)"))
            }
            return ToolResult(files: dests, message: "قسّمنا المستند إلى \(dests.count) جزء حسب نطاقاتك.")
        case "pdfExtractPages":
            let url = try first(inputs)
            let doc = try PDFTools.open(url)
            let pages = try parsePages(s(p, "pages"), total: doc.pageCount)
            let dest = try PDFTools.subset(url, pages: pages, suffix: "صفحات-مستخرجة")
            return ToolResult(files: [dest], message: "استخرجنا \(pages.count) صفحة في ملف جديد.")
        case "pdfDeletePages":
            let url = try first(inputs)
            let doc = try PDFTools.open(url)
            let pages = try parsePages(s(p, "pages"), total: doc.pageCount)
            let dest = try PDFTools.deletePages(url, pages: pages)
            return ToolResult(files: [dest], message: "حذفنا \(pages.count) صفحة وحفظنا الباقي.")
        case "pdfReorder":
            let dest = try PDFTools.reorder(try first(inputs), orderText: s(p, "order"))
            return ToolResult(files: [dest], message: "رتّبنا الصفحات كما طلبت، وغير المذكورة في النهاية.")
        case "pdfReverse":
            let url = try first(inputs)
            let doc = try PDFTools.open(url)
            let dest = try PDFTools.subset(url, pages: Array((0..<doc.pageCount).reversed()), suffix: "معكوس")
            return ToolResult(files: [dest], message: "عكسنا ترتيب الصفحات.")
        case "pdfRotate":
            let dest = try PDFTools.rotate(try first(inputs), angle: i(p, "angle", 90), pagesText: s(p, "pages"))
            return ToolResult(files: [dest], message: "دوّرنا الصفحات المطلوبة.")
        case "pdfCompress":
            let (dest, note) = try PDFTools.compress(try first(inputs), level: s(p, "level", "متوسط"))
            return ToolResult(files: [dest], message: note)
        case "pdfToImages":
            let dests = try PDFTools.toImages(try first(inputs), format: s(p, "format", "جي بي إي جي"),
                                              dpi: s(p, "dpi", "عالية"))
            return ToolResult(files: dests, message: "حوّلنا \(dests.count) صفحة إلى صور.")
        case "pdfExtractText":
            let url = try first(inputs)
            let extracted = try PDFTools.extractText(url)
            return try textResult(extracted, base: url.lastPathComponent, suffix: "نص",
                                  message: "استخرجنا نص المستند وحفظناه ملفًا نصيًا.")
        case "pdfOCR":
            let url = try first(inputs)
            let extracted = try PDFTools.ocrText(url)
            return try textResult(extracted, base: url.lastPathComponent, suffix: "نص-مقروء",
                                  message: "قرأنا نص الصفحات المصورة وحفظناه ملفًا نصيًا.")
        case "pdfOCRSearchable":
            let dest = try PDFTools.ocrSearchable(try first(inputs))
            return ToolResult(files: [dest], message: "أضفنا طبقة نص مخفية، جرّب البحث داخل الناتج.")
        case "pdfToHTML":
            let url = try first(inputs)
            let dest = try OfficeTools.makeHTML(pageTexts: try PDFTools.pageTexts(url), base: url.lastPathComponent)
            return ToolResult(files: [dest], message: "حوّلنا النص إلى صفحة ويب بسيطة.")
        case "pdfToWord":
            let url = try first(inputs)
            let dest = try OfficeTools.makeWord(pageTexts: try PDFTools.pageTexts(url), base: url.lastPathComponent)
            return ToolResult(files: [dest], message: "حوّلنا نص الصفحات إلى ملف وورد.")
        case "pdfToExcel":
            let url = try first(inputs)
            let dest = try OfficeTools.makeExcel(pageTexts: try PDFTools.pageTexts(url), base: url.lastPathComponent)
            return ToolResult(files: [dest], message: "حوّلنا أسطر النص إلى جدول إكسل بسيط.")
        case "pdfToPPT":
            let dest = try OfficeTools.makePPT(pdf: try first(inputs))
            return ToolResult(files: [dest], message: "حوّلنا كل صفحة إلى شريحة بصورتها وعنوانها.")
        case "wordToPDF":
            let url = try first(inputs)
            let body = try OfficeTools.readWord(url)
            let dest = try PDFTools.fromText(title: url.deletingPathExtension().lastPathComponent,
                                             body: body, fontSize: 17)
            return ToolResult(files: [dest], message: "حوّلنا نص الوورد إلى مستند.")
        case "excelToPDF":
            let url = try first(inputs)
            let body = try OfficeTools.readExcel(url)
            let dest = try PDFTools.fromText(title: url.deletingPathExtension().lastPathComponent,
                                             body: body, fontSize: 15)
            return ToolResult(files: [dest], message: "حوّلنا جدول الإكسل إلى مستند.")
        case "pptToPDF":
            let url = try first(inputs)
            let slides = try OfficeTools.readPPT(url)
            let body = slides.enumerated().map { "شريحة \($0.offset + 1)\n\($0.element)" }
                .joined(separator: "\n\n")
            let dest = try PDFTools.fromText(title: url.deletingPathExtension().lastPathComponent,
                                             body: body, fontSize: 17)
            return ToolResult(files: [dest], message: "حوّلنا نص \(slides.count) شريحة إلى مستند.")
        case "txtFileToPDF":
            let url = try first(inputs)
            guard let body = try? String(contentsOf: url, encoding: .utf8) else {
                throw FWError.msg("تعذر قراءة الملف النصي، تأكد أنه نص عادي")
            }
            let dest = try PDFTools.fromText(title: url.deletingPathExtension().lastPathComponent,
                                             body: body, fontSize: CGFloat(d(p, "font", 16)))
            return ToolResult(files: [dest], message: "حوّلنا الملف النصي إلى مستند.")
        case "annotateText":
            let textValue = s(p, "text")
            if textValue.isEmpty { throw FWError.msg("اكتب نص التعليق أولًا") }
            let dest = try PDFTools.annotateText(try first(inputs), text: textValue,
                                                 pageNumber: i(p, "page", 1), pos: s(p, "pos", "أسفل"),
                                                 colorName: s(p, "color", "أحمر"),
                                                 fontSize: CGFloat(d(p, "font", 20)))
            return ToolResult(files: [dest], message: "أضفنا التعليق على الصفحة المطلوبة.")
        case "highlightText":
            let term = s(p, "term")
            if term.isEmpty { throw FWError.msg("اكتب الكلمة المطلوب تمييزها") }
            let (dest, note) = try PDFTools.highlight(try first(inputs), term: term)
            return ToolResult(files: [dest], message: note)
        case "addShape":
            let dest = try PDFTools.addShape(try first(inputs), shape: s(p, "shape", "مستطيل"),
                                             pageNumber: i(p, "page", 1), colorName: s(p, "color", "أحمر"))
            return ToolResult(files: [dest], message: "أضفنا الشكل على الصفحة.")
        case "addNote":
            let noteText = s(p, "text")
            if noteText.isEmpty { throw FWError.msg("اكتب نص الملاحظة أولًا") }
            let dest = try PDFTools.addNote(try first(inputs), text: noteText, pageNumber: i(p, "page", 1))
            return ToolResult(files: [dest], message: "أضفنا الملاحظة اللاصقة.")
        case "watermarkText":
            let dest = try PDFTools.watermarkText(try first(inputs), text: s(p, "text", "نسخة خاصة"),
                                                  opacity: CGFloat(d(p, "opacity", 25)) / 100,
                                                  fontSize: CGFloat(d(p, "font", 54)))
            return ToolResult(files: [dest], message: "وضعنا العلامة المائية على كل الصفحات.")
        case "watermarkImage":
            guard inputs.count >= 2 else { throw FWError.msg("اختر ملفين: الأول المستند والثاني صورة العلامة") }
            let dest = try PDFTools.watermarkImage(inputs[0], imageURL: inputs[1],
                                                   opacity: CGFloat(d(p, "opacity", 30)) / 100)
            return ToolResult(files: [dest], message: "وضعنا صورة العلامة على كل الصفحات.")
        case "pageNumbers":
            let dest = try PDFTools.pageNumbers(try first(inputs), pos: s(p, "pos", "أسفل الوسط"),
                                                start: i(p, "start", 1))
            return ToolResult(files: [dest], message: "رقّمنا الصفحات.")
        case "headerFooter":
            if s(p, "header").isEmpty && s(p, "footer").isEmpty {
                throw FWError.msg("اكتب نص الرأس أو التذييل على الأقل")
            }
            let dest = try PDFTools.headerFooter(try first(inputs), header: s(p, "header"), footer: s(p, "footer"))
            return ToolResult(files: [dest], message: "أضفنا الرأس والتذييل لكل الصفحات.")
        case "protectPDF":
            let pass = s(p, "pass")
            if pass.count < 4 { throw FWError.msg("كلمة المرور قصيرة، اختر أربع خانات على الأقل") }
            if pass != s(p, "pass2") { throw FWError.msg("كلمتا المرور غير متطابقتين") }
            let dest = try PDFTools.protect(try first(inputs), password: pass)
            return ToolResult(files: [dest], message: "حمينا المستند بكلمة مرورك، احفظها جيدًا.")
        case "unlockPDF":
            let dest = try PDFTools.unlock(try first(inputs), password: s(p, "pass"))
            return ToolResult(files: [dest], message: "فتحنا المستند وأزلنا حمايته.")
        case "repairPDF":
            let dest = try PDFTools.repair(try first(inputs))
            return ToolResult(files: [dest], message: "أعدنا بناء المستند صفحة صفحة.")
        case "comparePDF":
            guard inputs.count >= 2 else { throw FWError.msg("اختر مستندين للمقارنة") }
            let report = try PDFTools.compare(inputs[0], inputs[1])
            return ToolResult(message: "انتهت المقارنة النصية.", text: report)
        case "searchPDF":
            let term = s(p, "term")
            if term.isEmpty { throw FWError.msg("اكتب كلمة البحث أولًا") }
            let report = try PDFTools.search(try first(inputs), term: term)
            return ToolResult(message: "انتهى البحث داخل المستند.", text: report)
        case "pdfMetadata":
            let report = try PDFTools.metadata(try first(inputs))
            return ToolResult(message: "هذه بيانات المستند.", text: report)
        case "pdfMetadataEdit":
            let dest = try PDFTools.editMetadata(try first(inputs), title: s(p, "title"),
                                                 author: s(p, "author"), subject: s(p, "subject"))
            return ToolResult(files: [dest], message: "عدّلنا بيانات المستند.")
        case "pdfMetadataRemove":
            let dest = try PDFTools.removeMetadata(try first(inputs))
            return ToolResult(files: [dest], message: "أزلنا البيانات الوصفية من المستند.")
        case "flattenPDF":
            let dest = try PDFTools.flatten(try first(inputs))
            return ToolResult(files: [dest], message: "سطّحنا التعليقات داخل الصفحات نهائيًا.")
        case "fillForm":
            let (dest, note) = try PDFTools.fillForm(try first(inputs), valuesText: s(p, "values"))
            return ToolResult(files: dest.map { [$0] } ?? [], message: note, text: dest == nil ? note : nil)
        case "cropMargins":
            let dest = try PDFTools.cropMargins(try first(inputs), percent: CGFloat(d(p, "percent", 8)))
            return ToolResult(files: [dest], message: "قصصنا هوامش الصفحات.")
        case "resizePages":
            let dest = try PDFTools.resizePages(try first(inputs), sizeName: s(p, "size", "أربعة"))
            return ToolResult(files: [dest], message: "وحّدنا مقاس كل الصفحات.")
        case "blankPages":
            let dest = try PDFTools.addBlankPages(try first(inputs), count: i(p, "count", 1),
                                                  after: i(p, "after", 0))
            return ToolResult(files: [dest], message: "أضفنا الصفحات الفارغة في الموضع المطلوب.")
        case "dateStamp":
            let dest = try PDFTools.dateStamp(try first(inputs),
                                              allPages: s(p, "scope") == "كل الصفحات",
                                              label: s(p, "label", "التاريخ"))
            return ToolResult(files: [dest], message: "ختمنا المستند بتاريخ اليوم.")

        // MARK: صور
        case "imgConvert":
            var dests: [URL] = []
            for url in inputs {
                let image = try ImageTools.load(url)
                dests.append(try ImageTools.save(image, base: url.lastPathComponent, suffix: "محولة",
                                                 format: s(p, "format", "جي بي إي جي"),
                                                 quality: CGFloat(d(p, "quality", 90)) / 100))
            }
            return ToolResult(files: dests, message: "حوّلنا \(dests.count) صورة إلى الصيغة الجديدة.")
        case "imgResize":
            var dests: [URL] = []
            for url in inputs {
                let image = try ImageTools.load(url)
                let w = d(p, "width"), h = d(p, "height")
                let resized: UIImage
                if w > 0 && h > 0 {
                    resized = ImageTools.resized(image, to: CGSize(width: w, height: h))
                } else if w > 0 {
                    resized = ImageTools.resized(image, to: CGSize(width: w, height: image.size.height * CGFloat(w) / image.size.width))
                } else if h > 0 {
                    resized = ImageTools.resized(image, to: CGSize(width: image.size.width * CGFloat(h) / image.size.height, height: h))
                } else {
                    resized = ImageTools.scaled(image, factor: CGFloat(d(p, "percent", 50)) / 100)
                }
                dests.append(try ImageTools.save(resized, base: url.lastPathComponent, suffix: "بمقاس-جديد"))
            }
            return ToolResult(files: dests, message: "غيّرنا مقاس \(dests.count) صورة.")
        case "imgCompress":
            var dests: [URL] = []
            var notes: [String] = []
            for url in inputs {
                var image = try ImageTools.load(url)
                let scale = CGFloat(d(p, "scale", 100)) / 100
                if scale < 1 { image = ImageTools.scaled(image, factor: scale) }
                let dest = try ImageTools.save(image, base: url.lastPathComponent, suffix: "مضغوطة",
                                               quality: CGFloat(d(p, "quality", 70)) / 100)
                dests.append(dest)
                notes.append("\(url.lastPathComponent): من \(Fmt.size(Fmt.size(of: url))) إلى \(Fmt.size(Fmt.size(of: dest)))")
            }
            return ToolResult(files: dests, message: notes.joined(separator: "\n"))
        case "imgTargetSize":
            let dest = try ImageTools.targetSize(try ImageTools.load(try first(inputs)), kb: i(p, "kb", 500))
            return ToolResult(files: [dest], message: "وصلنا بالصورة إلى \(Fmt.size(Fmt.size(of: dest))).")
        case "imgCrop":
            let url = try first(inputs)
            let ratio: CGFloat
            switch s(p, "ratio") {
            case "أربعة لثلاثة": ratio = 4.0 / 3.0
            case "ستة عشر لتسعة": ratio = 16.0 / 9.0
            case "ثلاثة لأربعة": ratio = 3.0 / 4.0
            case "تسعة لستة عشر": ratio = 9.0 / 16.0
            default: ratio = 1
            }
            let cropped = ImageTools.cropped(try ImageTools.load(url), ratio: ratio)
            let dest = try ImageTools.save(cropped, base: url.lastPathComponent, suffix: "مقصوصة")
            return ToolResult(files: [dest], message: "قصصنا الصورة من الوسط بالنسبة المطلوبة.")
        case "imgRotate":
            var dests: [URL] = []
            for url in inputs {
                let rotated = ImageTools.rotated(try ImageTools.load(url), op: s(p, "op", "تدوير يمين"))
                dests.append(try ImageTools.save(rotated, base: url.lastPathComponent, suffix: "معدلة-الاتجاه"))
            }
            return ToolResult(files: dests, message: "عدّلنا اتجاه \(dests.count) صورة.")
        case "imgFilter":
            var dests: [URL] = []
            for url in inputs {
                let filtered = try ImageTools.filtered(try ImageTools.load(url), name: s(p, "filter"))
                dests.append(try ImageTools.save(filtered, base: url.lastPathComponent, suffix: "بفلتر"))
            }
            return ToolResult(files: dests, message: "طبّقنا الفلتر على \(dests.count) صورة.")
        case "imgAdjust":
            let url = try first(inputs)
            let adjusted = try ImageTools.adjusted(try ImageTools.load(url),
                                                   bright: d(p, "bright"), contrast: d(p, "contrast", 100),
                                                   sat: d(p, "sat", 100), sharp: d(p, "sharp"))
            let dest = try ImageTools.save(adjusted, base: url.lastPathComponent, suffix: "مضبوطة")
            return ToolResult(files: [dest], message: "ضبطنا إضاءة الصورة وألوانها.")
        case "imgText":
            let textValue = s(p, "text")
            if textValue.isEmpty { throw FWError.msg("اكتب النص أولًا") }
            let url = try first(inputs)
            let result = ImageTools.textOnImage(try ImageTools.load(url), text: textValue,
                                                pos: s(p, "pos", "أسفل"), colorName: s(p, "color", "أبيض"),
                                                fontSize: CGFloat(d(p, "font", 48)))
            let dest = try ImageTools.save(result, base: url.lastPathComponent, suffix: "بنص")
            return ToolResult(files: [dest], message: "كتبنا النص على الصورة.")
        case "imgWatermark":
            var dests: [URL] = []
            for url in inputs {
                let result = ImageTools.watermark(try ImageTools.load(url), text: s(p, "text", "حقوقي محفوظة"),
                                                  opacity: CGFloat(d(p, "opacity", 35)) / 100)
                dests.append(try ImageTools.save(result, base: url.lastPathComponent, suffix: "بعلامة-مائية"))
            }
            return ToolResult(files: dests, message: "وضعنا العلامة المائية على \(dests.count) صورة.")
        case "imgGrid":
            if inputs.count < 2 { throw FWError.msg("اختر صورتين على الأقل") }
            let images = try inputs.map { try ImageTools.load($0) }
            let grid = ImageTools.grid(images: images, cols: i(p, "cols", 2), gap: CGFloat(d(p, "gap", 12)))
            let dest = try ImageTools.save(grid, base: "شبكة-صور", suffix: "", quality: 0.92)
            return ToolResult(files: [dest], message: "دمجنا \(inputs.count) صورة في شبكة واحدة.")
        case "imgStripMeta":
            var dests: [URL] = []
            for url in inputs {
                let image = try ImageTools.load(url)
                dests.append(try ImageTools.save(image, base: url.lastPathComponent, suffix: "بدون-بيانات",
                                                 quality: 0.95))
            }
            return ToolResult(files: dests, message: "أزلنا بيانات الموقع والجهاز من \(dests.count) صورة.")
        case "imgOCR":
            let url = try first(inputs)
            let extracted = try ImageTools.ocrText(image: try ImageTools.load(url))
            return try textResult(extracted, base: url.lastPathComponent, suffix: "نص",
                                  message: "قرأنا نص الصورة وحفظناه ملفًا نصيًا.")
        case "imgInfo":
            let report = try ImageTools.info(of: try first(inputs))
            return ToolResult(message: "هذه معلومات الصورة.", text: report)

        // MARK: صوت ومقاطع
        case "vidTrim":
            let dest = try await MediaTools.trimVideo(try first(inputs), start: d(p, "start"), end: d(p, "end"))
            return ToolResult(files: [dest], message: "قصصنا المقطع كما طلبت.")
        case "vidExtractAudio":
            let dest = try await MediaTools.extractAudio(try first(inputs))
            return ToolResult(files: [dest], message: "استخرجنا صوت المقطع ملفًا مستقلًا.")
        case "vidCompress":
            let (dest, note) = try await MediaTools.compressVideo(try first(inputs), quality: s(p, "quality", "متوسطة"))
            return ToolResult(files: [dest], message: note)
        case "vidConvert":
            let url = try first(inputs)
            let ext = s(p, "format") == "موف" ? "mov" : "mp4"
            let dest = try await MediaTools.export(asset: MediaTools.asset(url),
                                                   preset: AVAssetExportPresetHighestQuality,
                                                   ext: ext, base: url.lastPathComponent, suffix: "محول")
            return ToolResult(files: [dest], message: "حوّلنا المقطع إلى الصيغة المطلوبة.")
        case "vidFrames":
            let dests = try await MediaTools.frames(try first(inputs), count: i(p, "count", 6))
            return ToolResult(files: dests, message: "استخرجنا \(dests.count) لقطة من المقطع.")
        case "vidGIF":
            let dest = try await MediaTools.gif(try first(inputs), start: d(p, "start"),
                                                seconds: d(p, "seconds", 3), width: i(p, "width", 360))
            return ToolResult(files: [dest], message: "صنعنا صورة متحركة من المقطع.")
        case "vidMute":
            let dest = try await MediaTools.mute(try first(inputs))
            return ToolResult(files: [dest], message: "كتمنا صوت المقطع.")
        case "vidMerge":
            let dest = try await MediaTools.mergeVideos(inputs)
            return ToolResult(files: [dest], message: "دمجنا \(inputs.count) مقطع بالترتيب.")
        case "vidSpeed":
            let factor: Double
            switch s(p, "speed") {
            case "النصف": factor = 0.5
            case "ثلاثة أرباع": factor = 0.75
            case "مرة ونصف": factor = 1.5
            default: factor = 2
            }
            let dest = try await MediaTools.speedVideo(try first(inputs), factor: factor)
            return ToolResult(files: [dest], message: "غيّرنا سرعة المقطع.")
        case "vidInfo":
            let report = try await MediaTools.info(of: try first(inputs))
            return ToolResult(message: "هذه معلومات المقطع.", text: report)
        case "audTrim":
            let dest = try await MediaTools.trimAudio(try first(inputs), start: d(p, "start"), end: d(p, "end"))
            return ToolResult(files: [dest], message: "قصصنا الصوت كما طلبت.")
        case "audMerge":
            let dest = try await MediaTools.mergeAudio(inputs)
            return ToolResult(files: [dest], message: "دمجنا \(inputs.count) ملف صوتي بالترتيب.")
        case "audConvert":
            let dest = try await MediaTools.convertAudio(try first(inputs))
            return ToolResult(files: [dest], message: "حوّلنا الصوت إلى صيغة متوافقة.")

        // MARK: نصوص
        case "txtCount":
            return ToolResult(message: "هذا عدّ نصك.", text: TextTools.count(text))
        case "txtClean":
            let cleaned = TextTools.clean(text, spaces: b(p, "spaces"), blank: b(p, "blank"), punct: b(p, "punct"))
            return try textResult(cleaned, base: "نص", suffix: "منظف", message: "نظّفنا النص وحفظناه.")
        case "txtCase":
            let result: String
            switch s(p, "mode") {
            case "كلها صغيرة": result = text.lowercased()
            case "بداية كل كلمة": result = text.capitalized
            case "بداية كل جملة":
                result = text.components(separatedBy: ". ").map { sentence in
                    guard let firstChar = sentence.first else { return sentence }
                    return firstChar.uppercased() + sentence.dropFirst()
                }.joined(separator: ". ")
            default: result = text.uppercased()
            }
            return try textResult(result, base: "نص", suffix: "بحالة-جديدة", message: "غيّرنا حالة الحروف.")
        case "txtDedup":
            let result = TextTools.dedup(text, sorted: b(p, "sorted"))
            return try textResult(result, base: "نص", suffix: "بدون-تكرار", message: "حذفنا الأسطر المكررة.")
        case "txtSort":
            let result = TextTools.sortLines(text, mode: s(p, "mode", "أبجدي صاعد"))
            return try textResult(result, base: "نص", suffix: "مفرز", message: "فرزنا الأسطر كما طلبت.")
        case "txtReplace":
            let find = s(p, "find")
            if find.isEmpty { throw FWError.msg("اكتب ما تبحث عنه أولًا") }
            let count = text.components(separatedBy: find).count - 1
            let result = text.replacingOccurrences(of: find, with: s(p, "with"))
            return try textResult(result, base: "نص", suffix: "مستبدل",
                                  message: "استبدلنا \(count) موضع.")
        case "txtCompare":
            let parts = text.components(separatedBy: "\n---\n")
            guard parts.count >= 2 else {
                throw FWError.msg("الصق النصين وافصل بينهما بسطر فيه ثلاث شرطات")
            }
            return ToolResult(message: "انتهت مقارنة النصين.",
                              text: TextTools.compare(parts[0], parts.dropFirst().joined(separator: "\n---\n")))
        case "txtBase64":
            if s(p, "mode") == "فك ترميز" {
                let cleaned = text.filter { !$0.isWhitespace }
                guard let data = Data(base64Encoded: cleaned),
                      let decoded = String(data: data, encoding: .utf8) else {
                    throw FWError.msg("النص ليس ترميزًا صالحًا")
                }
                return try textResult(decoded, base: "نص", suffix: "مفكوك", message: "فككنا الترميز.")
            }
            let encoded = Data(text.utf8).base64EncodedString()
            return try textResult(encoded, base: "نص", suffix: "مرمز", message: "رمّزنا النص.")
        case "txtURLCode":
            if s(p, "mode") == "فك ترميز" {
                guard let decoded = text.removingPercentEncoding else {
                    throw FWError.msg("الرابط المرمّز غير صالح")
                }
                return ToolResult(message: "فككنا ترميز الرابط.", text: decoded)
            }
            let allowed = CharacterSet.urlQueryAllowed
            guard let encoded = text.addingPercentEncoding(withAllowedCharacters: allowed) else {
                throw FWError.msg("تعذر ترميز الرابط")
            }
            return ToolResult(message: "رمّزنا الرابط.", text: encoded)
        case "txtHex":
            if s(p, "mode") == "من ست عشري" {
                let cleaned = text.filter { !$0.isWhitespace }
                guard cleaned.count % 2 == 0 else { throw FWError.msg("النص الست عشري ناقص خانة") }
                var bytes: [UInt8] = []
                var index = cleaned.startIndex
                while index < cleaned.endIndex {
                    let next = cleaned.index(index, offsetBy: 2)
                    guard let byte = UInt8(cleaned[index..<next], radix: 16) else {
                        throw FWError.msg("في النص رموز ليست ست عشرية")
                    }
                    bytes.append(byte)
                    index = next
                }
                guard let decoded = String(data: Data(bytes), encoding: .utf8) else {
                    throw FWError.msg("الناتج ليس نصًا مقروءًا")
                }
                return try textResult(decoded, base: "نص", suffix: "مفكوك", message: "حوّلنا من ست عشري إلى نص.")
            }
            let hex = Data(text.utf8).map { String(format: "%02x", $0) }.joined(separator: " ")
            return try textResult(hex, base: "نص", suffix: "ست-عشري", message: "حوّلنا النص إلى ست عشري.")
        case "txtLinks":
            return ToolResult(message: "هذا ما وجدناه في النص.", text: TextTools.links(text))
        case "txtJSON":
            guard let data = text.data(using: .utf8),
                  let object = try? JSONSerialization.jsonObject(with: data) else {
                throw FWError.msg("البيانات غير صالحة، تحقق من الأقواس والفواصل")
            }
            if s(p, "mode") == "تحقق فقط" {
                return ToolResult(message: "البيانات صالحة وسليمة البنية.", text: "صالحة")
            }
            let options: JSONSerialization.WritingOptions = s(p, "mode") == "ضغط"
                ? [] : [.prettyPrinted, .sortedKeys]
            let out = try JSONSerialization.data(withJSONObject: object, options: options)
            let result = String(data: out, encoding: .utf8) ?? ""
            return try textResult(result, base: "بيانات", suffix: "منسقة", message: "نسّقنا البيانات.")
        case "txtCSV":
            let rows = text.components(separatedBy: "\n").filter { !$0.isEmpty }
                .map { $0.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) } }
            if rows.isEmpty { throw FWError.msg("الصق جدولًا مفصولًا بفواصل أولًا") }
            if s(p, "mode") == "إلى بيانات منظمة" {
                let headers = rows[0]
                var objects: [[String: String]] = []
                for row in rows.dropFirst() {
                    var object: [String: String] = [:]
                    for (col, header) in headers.enumerated() where col < row.count {
                        object[header] = row[col]
                    }
                    objects.append(object)
                }
                let data = try JSONSerialization.data(withJSONObject: objects, options: [.prettyPrinted, .sortedKeys])
                return try textResult(String(data: data, encoding: .utf8) ?? "",
                                      base: "جدول", suffix: "بيانات", message: "حوّلنا الجدول إلى بيانات منظمة.")
            }
            let widths = (0..<(rows.map { $0.count }.max() ?? 0)).map { col in
                rows.map { col < $0.count ? $0[col].count : 0 }.max() ?? 0
            }
            let rendered = rows.map { row in
                row.enumerated().map { col, cell in
                    cell.padding(toLength: max(widths[col], cell.count), withPad: " ", startingAt: 0)
                }.joined(separator: " | ")
            }.joined(separator: "\n")
            return ToolResult(message: "هذا جدولك مرتبًا.", text: rendered)
        case "txtReverse":
            let result: String
            switch s(p, "mode") {
            case "الحروف": result = String(text.reversed())
            case "الكلمات": result = text.split(separator: " ").reversed().joined(separator: " ")
            default: result = text.components(separatedBy: "\n").reversed().joined(separator: "\n")
            }
            return try textResult(result, base: "نص", suffix: "معكوس", message: "عكسنا النص كما طلبت.")

        // MARK: ملفات
        case "fileHash":
            var lines: [String] = []
            for url in inputs {
                lines.append("\(url.lastPathComponent)\n\(try Files.sha256(of: url))")
            }
            return ToolResult(message: "هذه بصمات ملفاتك.", text: lines.joined(separator: "\n\n"))
        case "hashVerify":
            let url = try first(inputs)
            let actual = try Files.sha256(of: url)
            let expected = s(p, "expected").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if expected.isEmpty { throw FWError.msg("الصق البصمة المتوقعة أولًا") }
            let match = actual == expected
            return ToolResult(message: match ? "البصمة متطابقة، الملف سليم." : "البصمة مختلفة، الملف تغيّر أو البصمة لملف آخر.",
                              text: "بصمة الملف:\n\(actual)\n\nالبصمة المتوقعة:\n\(expected)")
        case "fileDuplicates":
            var byHash: [String: [URL]] = [:]
            for url in inputs {
                let hash = try Files.sha256(of: url)
                byHash[hash, default: []].append(url)
            }
            let groups = byHash.values.filter { $0.count > 1 }
            if groups.isEmpty {
                return ToolResult(message: "لا توجد ملفات مكررة بين ما اخترته.", text: "كل الملفات مختلفة.")
            }
            var lines = ["وجدنا \(groups.count) مجموعة مكررة:"]
            for group in groups {
                lines.append("\nنسخ متطابقة (\(Fmt.size(Fmt.size(of: group[0]))) لكل نسخة):")
                for url in group { lines.append("- \(url.lastPathComponent)") }
            }
            return ToolResult(message: "انتهى فحص التكرار.", text: lines.joined(separator: "\n"))
        case "fileLarge":
            let all = Files.allFiles(under: Files.library)
                .sorted { Fmt.size(of: $0) > Fmt.size(of: $1) }
            if all.isEmpty {
                return ToolResult(message: "المكتبة فارغة.", text: "لا توجد ملفات بعد.")
            }
            let total = all.reduce(Int64(0)) { $0 + Fmt.size(of: $1) }
            var lines = ["ملفات المكتبة: \(all.count)، وحجمها الكلي: \(Fmt.size(total))", "", "الأكبر:"]
            for url in all.prefix(30) {
                lines.append("\(url.lastPathComponent) — \(Fmt.size(Fmt.size(of: url)))")
            }
            return ToolResult(message: "هذه أكبر ملفات مكتبتك.", text: lines.joined(separator: "\n"))
        case "batchRename":
            let pattern = s(p, "pattern", "ملف-{n}")
            var renamed: [URL] = []
            var number = i(p, "start", 1)
            for url in inputs {
                let ext = url.pathExtension
                var name = pattern
                    .replacingOccurrences(of: "{n}", with: String(number))
                    .replacingOccurrences(of: "{date}", with: Fmt.stamp())
                    .replacingOccurrences(of: "{name}", with: url.deletingPathExtension().lastPathComponent)
                if !ext.isEmpty && !name.hasSuffix("." + ext) { name += "." + ext }
                let dest = Files.uniqueURL(in: url.deletingLastPathComponent(), name: Files.sanitize(name))
                if dest.path != url.path {
                    try FileManager.default.moveItem(at: url, to: dest)
                }
                renamed.append(dest)
                number += 1
            }
            return ToolResult(files: renamed, message: "أعدنا تسمية \(renamed.count) ملف بالنمط المطلوب.")
        case "encryptFile":
            let pass = s(p, "pass")
            if pass != s(p, "pass2") { throw FWError.msg("كلمتا المرور غير متطابقتين") }
            let dest = try CryptoTools.encryptFile(try first(inputs), password: pass)
            return ToolResult(files: [dest], message: "شفّرنا الملف، احفظ كلمة المرور فلا سبيل لفتحه بدونها.")
        case "decryptFile":
            let dest = try CryptoTools.decryptFile(try first(inputs), password: s(p, "pass"))
            return ToolResult(files: [dest], message: "فككنا تشفير الملف بنجاح.")
        case "fileInfo":
            var blocks: [String] = []
            for url in inputs {
                let vals = try? url.resourceValues(forKeys: [.creationDateKey, .contentModificationDateKey])
                var lines = [
                    "الاسم: \(url.lastPathComponent)",
                    "الحجم: \(Fmt.size(Fmt.size(of: url)))",
                    "الامتداد: \(url.pathExtension.isEmpty ? "بدون" : url.pathExtension)",
                ]
                if let created = vals?.creationDate { lines.append("أنشئ: \(Fmt.date(created))") }
                if let modified = vals?.contentModificationDate { lines.append("آخر تعديل: \(Fmt.date(modified))") }
                blocks.append(lines.joined(separator: "\n"))
            }
            return ToolResult(message: "هذه معلومات ملفاتك.", text: blocks.joined(separator: "\n\n"))
        case "mergeTextFiles":
            var parts: [String] = []
            for url in inputs {
                guard let content = try? String(contentsOf: url, encoding: .utf8) else {
                    throw FWError.msg("ملف ليس نصيًا: \(url.lastPathComponent)")
                }
                parts.append(b(p, "titles") ? "=== \(url.lastPathComponent) ===\n\(content)" : content)
            }
            return try textResult(parts.joined(separator: "\n\n"), base: "ملفات-نصية", suffix: "مدمجة",
                                  message: "دمجنا \(inputs.count) ملف نصي في ملف واحد.")
        case "fileToText":
            let url = try first(inputs)
            let data = try Data(contentsOf: url)
            if data.count > 2 * 1024 * 1024 { throw FWError.msg("الملف كبير على التحويل لنص، الحد ميجابايتان") }
            return try textResult(data.base64EncodedString(), base: url.lastPathComponent, suffix: "نص-مرمز",
                                  message: "حوّلنا الملف إلى نص مرمّز محفوظ في ملف.")
        case "textToFile":
            let cleaned = text.filter { !$0.isWhitespace }
            guard let data = Data(base64Encoded: cleaned) else {
                throw FWError.msg("النص المرمّز غير صالح")
            }
            let dest = Files.uniqueURL(in: Files.library, name: Files.sanitize(s(p, "name", "ملف-مسترجع.bin")))
            try Files.write(data, to: dest)
            return ToolResult(files: [dest], message: "استرجعنا الملف من النص المرمّز.")

        // MARK: أدوات سريعة
        case "qrCreate":
            if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                throw FWError.msg("اكتب النص أو الرابط أولًا")
            }
            guard let image = GenTools.qrImage(text: text) else { throw FWError.msg("تعذر إنشاء الرمز") }
            let dest = try ImageTools.save(image, base: "رمز-استجابة", suffix: "", format: "بي إن جي")
            return ToolResult(files: [dest], message: "أنشأنا رمز الاستجابة السريعة.", image: image)
        case "barcodeCreate":
            let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if value.isEmpty { throw FWError.msg("اكتب الرقم أو النص أولًا") }
            guard let image = GenTools.barcodeImage(text: value) else {
                throw FWError.msg("تعذر إنشاء باركود من هذا النص، جرّب أرقامًا وحروفًا لاتينية")
            }
            let dest = try ImageTools.save(image, base: "باركود", suffix: "", format: "بي إن جي")
            return ToolResult(files: [dest], message: "أنشأنا الباركود.", image: image)
        case "passwordGen":
            let list = GenTools.passwords(length: i(p, "length", 16), count: i(p, "count", 5),
                                          symbols: b(p, "symbols"), digits: b(p, "digits"))
            return ToolResult(message: "هذه كلمات مرور قوية، انسخ ما يعجبك.", text: list.joined(separator: "\n"))
        case "unitConvert":
            let value = d(p, "value", 1)
            let result = try UnitTools.convert(value: value, from: s(p, "from"), to: s(p, "to"))
            return ToolResult(message: "تم التحويل.",
                              text: "\(Fmt.num(value)) \(s(p, "from")) = \(Fmt.num(result)) \(s(p, "to"))")
        case "dataConvert":
            let value = d(p, "value", 1)
            let result = UnitTools.dataConvert(value: value, from: s(p, "from"), to: s(p, "to"))
            return ToolResult(message: "تم التحويل.",
                              text: "\(Fmt.num(value)) \(s(p, "from")) = \(Fmt.num(result)) \(s(p, "to"))")
        case "colorTools":
            let report = try GenTools.colorReport(s(p, "hex", "#0E7A6E"))
            return ToolResult(message: "هذه تفاصيل اللون ودرجاته.", text: report)
        case "ageCalc":
            guard let birth = GenTools.parseDate(s(p, "birth")) else {
                throw FWError.msg("تاريخ غير صحيح، اكتبه بالصيغة: سنة-شهر-يوم")
            }
            let cal = Calendar(identifier: .gregorian)
            let parts = cal.dateComponents([.year, .month, .day], from: birth, to: Date())
            let days = cal.dateComponents([.day], from: birth, to: Date()).day ?? 0
            if days < 0 { throw FWError.msg("تاريخ الميلاد في المستقبل") }
            return ToolResult(message: "هذا عمرك اليوم.",
                              text: "العمر: \(parts.year ?? 0) سنة و\(parts.month ?? 0) شهر و\(parts.day ?? 0) يوم\nبالأيام: \(days) يوم\nبالأسابيع: \(days / 7) أسبوع")
        case "dateDiff":
            guard let from = GenTools.parseDate(s(p, "from")), let to = GenTools.parseDate(s(p, "to")) else {
                throw FWError.msg("تاريخ غير صحيح، اكتبه بالصيغة: سنة-شهر-يوم")
            }
            let cal = Calendar(identifier: .gregorian)
            let days = cal.dateComponents([.day], from: from, to: to).day ?? 0
            let parts = cal.dateComponents([.year, .month, .day], from: from, to: to)
            return ToolResult(message: "هذا الفرق بين التاريخين.",
                              text: "الفرق: \(abs(days)) يوم\nأي \(abs(parts.year ?? 0)) سنة و\(abs(parts.month ?? 0)) شهر و\(abs(parts.day ?? 0)) يوم")
        case "storageInfo":
            let attrs = try? FileManager.default.attributesOfFileSystem(forPath: Files.documents.path)
            let free = (attrs?[.systemFreeSize] as? NSNumber)?.int64Value ?? 0
            let total = (attrs?[.systemSize] as? NSNumber)?.int64Value ?? 0
            let libraryFiles = Files.allFiles(under: Files.library)
            let librarySize = libraryFiles.reduce(Int64(0)) { $0 + Fmt.size(of: $1) }
            let trashFiles = Files.allFiles(under: Files.trash)
            let trashSize = trashFiles.reduce(Int64(0)) { $0 + Fmt.size(of: $1) }
            return ToolResult(message: "هذه مساحة جهازك ومكتبتك.",
                              text: """
                              مساحة الجهاز الكلية: \(Fmt.size(total))
                              المساحة الحرة: \(Fmt.size(free))
                              ملفات المكتبة: \(libraryFiles.count) ملف بحجم \(Fmt.size(librarySize))
                              سلة المحذوفات: \(trashFiles.count) ملف بحجم \(Fmt.size(trashSize))
                              """)
        case "uuidGen":
            let list = (0..<max(1, min(i(p, "count", 5), 100))).map { _ in UUID().uuidString }
            return ToolResult(message: "هذه معرفات فريدة جديدة.", text: list.joined(separator: "\n"))
        case "timestampConvert":
            let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if let seconds = Double(value) {
                let date = Date(timeIntervalSince1970: seconds)
                return ToolResult(message: "حوّلنا الطابع الزمني إلى تاريخ.", text: Fmt.date(date))
            }
            if let date = GenTools.parseDate(value) {
                return ToolResult(message: "حوّلنا التاريخ إلى طابع زمني.",
                                  text: String(Int(date.timeIntervalSince1970)))
            }
            throw FWError.msg("اكتب رقم طابع زمني أو تاريخًا بالصيغة: سنة-شهر-يوم")
        default:
            throw FWError.msg("هذه الأداة تفتح من شاشتها الخاصة داخل التطبيق")
        }
    }
}
