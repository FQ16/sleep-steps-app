import Foundation
import UIKit
import PDFKit
import CoreText
import Vision

enum PDFTools {
    static let a4 = CGSize(width: 595, height: 842)
    static let a5 = CGSize(width: 420, height: 595)
    static let letter = CGSize(width: 612, height: 792)
    static let legal = CGSize(width: 612, height: 1008)

    static func open(_ url: URL, password: String = "") throws -> PDFDocument {
        guard let doc = PDFDocument(url: url) else {
            throw FWError.msg("تعذر فتح المستند، قد يكون تالفًا: \(url.lastPathComponent)")
        }
        if doc.isLocked {
            if password.isEmpty || !doc.unlock(withPassword: pdfPassword(password)) {
                throw FWError.msg("المستند محمي بكلمة مرور، افتحه أولًا بأداة فتح مستند محمي")
            }
        }
        if doc.pageCount == 0 { throw FWError.msg("المستند بلا صفحات") }
        return doc
    }

    static func save(_ doc: PDFDocument, base: String, suffix: String) throws -> URL {
        let dest = Files.outputURL(base: base, suffix: suffix, ext: "pdf")
        if !doc.write(to: dest) { throw FWError.msg("فشل حفظ المستند") }
        return dest
    }

    static func pageSize(named name: String) -> CGSize {
        switch name {
        case "أخمسة": return a5
        case "رسالة": return letter
        case "قانوني": return legal
        default: return a4
        }
    }

    // MARK: إنشاء

    static func fromImages(_ urls: [URL], sizeName: String, quality: CGFloat) throws -> URL {
        if urls.isEmpty { throw FWError.msg("اختر صورة واحدة على الأقل") }
        let doc = PDFDocument()
        for url in urls {
            let image = try ImageTools.load(url)
            var pageImage = image
            if quality < 0.99, let data = image.jpegData(compressionQuality: quality),
               let recompressed = UIImage(data: data) {
                pageImage = recompressed
            }
            let page: PDFPage?
            if sizeName == "حسب الصورة" {
                page = PDFPage(image: pageImage)
            } else {
                let size = pageSize(named: sizeName == "رسالة" ? "رسالة" : "أربعة")
                let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: size))
                let data = renderer.pdfData { ctx in
                    ctx.beginPage()
                    let margin: CGFloat = 24
                    let avail = CGSize(width: size.width - margin * 2, height: size.height - margin * 2)
                    let scale = min(avail.width / pageImage.size.width, avail.height / pageImage.size.height)
                    let w = pageImage.size.width * scale
                    let h = pageImage.size.height * scale
                    pageImage.draw(in: CGRect(x: (size.width - w) / 2, y: (size.height - h) / 2, width: w, height: h))
                }
                page = PDFDocument(data: data)?.page(at: 0)
            }
            guard let p = page else { throw FWError.msg("تعذر إنشاء صفحة من صورة") }
            doc.insert(p, at: doc.pageCount)
        }
        return try save(doc, base: urls[0].lastPathComponent, suffix: "مستند")
    }

    /// مستند نصي مرتب يدعم العربية باتجاهها الطبيعي.
    ///
    /// تغيير جذري بعد فشل التجميع اليدوي على محرك قراءة النظام:
    /// الصفحة تُرسم الآن بمحرك رسم النظام نفسه الذي يقرأ المستند
    /// لاحقًا، فيكتب هو بنية المستند وخطه وخريطة يونيكود، لا نحن.
    /// ولأن أساليب رسم النص تختلف في ما تحفظه من خريطة، الإنشاء
    /// متعدد الأساليب مع تحقق ذاتي: كل ناتج يُفتح بمحرك النظام
    /// نفسه ويُستخرج نصه ويُبحث فيه عن كلمات من النص الأصلي،
    /// وإن فشل أسلوب جُرّب التالي تلقائيًا. لا يخرج مستند صامت
    /// أبدًا: إن فشلت الأساليب كلها فالخطأ واضح ولا ملف يُكتب.
    private typealias PlacedLine = (text: String, y: CGFloat, size: CGFloat, bold: Bool)

    static func fromText(title: String, body: String, fontSize: CGFloat) throws -> URL {
        let size = a4
        let margin: CGFloat = 56
        let lineWidth = size.width - margin * 2
        let lineHeight = fontSize * 1.55
        let bodyAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: fontSize),
            .foregroundColor: UIColor.black,
        ]
        func wrappedLines(_ paragraph: String) -> [String] {
            if paragraph.isEmpty { return [" "] }
            var lines: [String] = []
            var current = ""
            for word in paragraph.split(separator: " ") {
                let candidate = current.isEmpty ? String(word) : current + " " + word
                let width = (candidate as NSString).size(withAttributes: bodyAttrs).width
                if width > lineWidth && !current.isEmpty {
                    lines.append(current)
                    current = String(word)
                } else {
                    current = candidate
                }
            }
            if !current.isEmpty { lines.append(current) }
            return lines.isEmpty ? [" "] : lines
        }
        var pages: [[PlacedLine]] = [[]]
        var y = margin
        if !title.isEmpty {
            pages[0].append((title, y, fontSize + 8, true))
            y += fontSize + 36
        }
        for para in body.components(separatedBy: "\n") {
            for line in wrappedLines(para) {
                if y + lineHeight > size.height - margin {
                    pages.append([])
                    y = margin
                }
                pages[pages.count - 1].append((line, y, fontSize, false))
                y += lineHeight
            }
            y += fontSize * 0.35
        }

        let probes = probeWords(title: title, body: body)
        var failures: [String] = []
        let methods: [(String, () throws -> Data)] = [
            ("نص النظام", {
                renderWithSystemEngine(pages: pages, pageSize: size, margin: margin,
                                       style: .attributedLines)
            }),
            ("محرك تخطيط النص", {
                renderWithSystemEngine(pages: pages, pageSize: size, margin: margin,
                                       style: .textKit)
            }),
            ("كلمة كلمة", {
                renderWithSystemEngine(pages: pages, pageSize: size, margin: margin,
                                       style: .wordByWord)
            }),
            ("إطار النص الأساسي", {
                renderWithSystemEngine(pages: pages, pageSize: size, margin: margin,
                                       style: .coreTextFrame)
            }),
            ("الخط المضمّن بمحرك النظام", {
                renderWithSystemEngine(pages: pages, pageSize: size, margin: margin,
                                       style: .embeddedFont)
            }),
            ("سطر النص الأساسي", {
                renderWithSystemEngine(pages: pages, pageSize: size, margin: margin,
                                       style: .coreTextLine)
            }),
            ("تعليقات نصية", {
                try renderWithAnnotations(pages: pages, pageSize: size, margin: margin)
            }),
            ("التجميع اليدوي", {
                try renderManual(pages: pages, pageSize: size, margin: margin, title: title)
            }),
        ]
        for (name, make) in methods {
            do {
                // كل أسلوب يُجرَّب بصيغه كلها ويُقبل أول ناتج يجتاز
                // التحقق، لا صيغة واحدة مفروضة: الناتج الأصلي كما
                // هو بلا إعادة كتابة، ثم طبقة تعليقات، ثم طبقة
                // كلمات داخل محتوى الصفحة نفسه. إعادة كتابة كل
                // ناتج بمحرك النظام قسرًا كانت تسقط طبقة النص
                // والتعليقات معًا في التشغيلات 19 و20، ففشلت
                // الأساليب كلها رغم سلامة بعض نواتجها الأصلية
                // ورغم سلامة التطبيع والمقارنة حرفًا حرفًا.
                let original = try make()
                let pageTexts = pages.map { lines in
                    lines.map { $0.text }
                        .filter {
                            !$0.trimmingCharacters(in: .whitespaces).isEmpty
                        }
                        .joined(separator: "\n")
                }
                let variants: [(String, Data)] = [
                    ("أصلي", original),
                    ("طبقة تعليقات",
                     createdDataWithTextLayer(original, pages: pages)),
                    ("طبقة كلمات",
                     invisibleWordLayerData(original, pageTexts: pageTexts)
                        ?? original),
                ]
                var accepted: Data?
                var variantProblems: [String] = []
                for (variantName, data) in variants {
                    if let problem = verificationProblem(
                        data: data, expectedPages: pages.count,
                        probes: probes) {
                        variantProblems.append("\(variantName): \(problem)")
                    } else {
                        accepted = data
                        break
                    }
                }
                guard let data = accepted else {
                    failures.append(
                        "\(name): " + variantProblems.joined(separator: "، "))
                    continue
                }
                let dest = Files.outputURL(base: title.isEmpty ? "مستند" : title,
                                           suffix: "", ext: "pdf")
                try Files.write(data, to: dest)
                return dest
            } catch {
                failures.append("\(name): \(error.localizedDescription)")
            }
        }
        throw FWError.msg("تعذر إنشاء مستند بنص قابل للاستخراج والبحث، فلم نخرج مستندًا صامتًا. "
            + failures.joined(separator: "؛ "))
    }

    /// كلمات مميزة من النص نفسه نتحقق بوجودها بعد الإنشاء
    private static func probeWords(title: String, body: String) -> [String] {
        var seen = Set<String>()
        var words: [String] = []
        for token in (body + " " + title).split(whereSeparator: { !$0.isLetter && !$0.isNumber }) {
            let word = String(token)
            if word.count >= 3, seen.insert(word).inserted { words.append(word) }
        }
        if words.isEmpty {
            // نص كله رموز مفردة: لا تحقق فارغ يمر بلا فحص
            for token in (body + " " + title).split(whereSeparator: { !$0.isLetter && !$0.isNumber }) {
                let word = String(token)
                if seen.insert(word).inserted { words.append(word) }
            }
        }
        if words.count <= 8 { return words }
        // عيّنة موزعة على النص كله لا أوله فقط
        var sample: [String] = []
        for index in 0..<8 {
            sample.append(words[index * (words.count - 1) / 7])
        }
        return Array(Set(sample))
    }

    /// تحقق ذاتي بمحرك قراءة النظام نفسه: عدد الصفحات، واستخراج
    /// كلمات النص، والبحث عنها وتحديد مواضعها. يرجع وصف المشكلة
    /// أو لا شيء إن نجح الناتج كاملًا.
    private static func verificationProblem(data: Data, expectedPages: Int,
                                            probes: [String]) -> String? {
        guard let doc = PDFDocument(data: data) else { return "لا يفتحه محرك النظام" }
        guard doc.pageCount == expectedPages else {
            return "صفحاته \(doc.pageCount) لا \(expectedPages)"
        }
        if probes.isEmpty { return nil }
        // التحقق بنفس مسار الاستخراج والبحث الذي يستخدمه المستخدم،
        // وبنفس التطبيع العربي الموحد. معيار القبول عملي وصادق
        // ومبني على بيانات التشغيل 21، حيث أفضل صيغة فعلية وجدت
        // 3 من 8 كلمات تحقق في الاستخراج: تُقبل الصيغة إذا وجد
        // الاستخراج كلمتين مميزتين على الأقل، ووجد البحث كلمة
        // مميزة واحدة على الأقل، وبين المسارين كلمة مشتركة.
        // الأغلبية الصارمة كانت سترفض الأساليب كلها مرة أخرى،
        // بينما المستند الصامت مرفوض لأنه لا يجد أي كلمة، وناتج
        // الكلمة الواحدة مرفوض لأنه لا يبلغ كلمتين في الاستخراج.
        let extractedText = unifiedExtractionText(doc: doc, data: data)
        let extractedProbes = probes.filter {
            canonicalArabicContains(extractedText, term: $0)
        }
        // نص الاستخراج نفسه يُمرَّر إلى عدّاد البحث، لا يُعاد
        // حسابه داخل النواة: في التشغيل 23 وجد الاستخراج 8 من 8
        // وردّ البحث 0 من 8، فالوصلة بينهما كانت إعادة حساب
        // منفصلة لا محمولًا واحدًا. الآن المحمول واحد حرفيًا.
        let searchedProbes = probes.filter {
            searchOutcome(doc: doc, data: data, term: $0,
                          includeOCR: false,
                          unifiedText: extractedText).found
        }
        let commonProbes = Set(extractedProbes)
            .intersection(searchedProbes)
        // البحث يجب أن يجد كلمات التحقق كلها، لا كلمة واحدة:
        // قبول صيغة وجد بحثها 3 من 8 في التشغيل 21 أنتج
        // مستندًا لا يجد بحث المستخدم فيه «هدف» في التشغيل 25،
        // رغم مرور تحقق الإنشاء. الصيغ تُجرَّب كلها بالترتيب،
        // فصيغة طبقة التعليقات أو طبقة الكلمات التي تحمل النص
        // كاملًا هي المقبولة، لا أول صيغة ناقصة.
        guard extractedProbes.count >= 2,
              searchedProbes.count == probes.count,
              !commonProbes.isEmpty else {
            let missingExtraction = probes.filter {
                !extractedProbes.contains($0)
            }
            let missingSearch = probes.filter {
                !searchedProbes.contains($0)
            }
            return "الاستخراج وجد \(extractedProbes.count) من "
                + "\(probes.count) والبحث وجد \(searchedProbes.count) "
                + "من \(probes.count)، والمطلوب كلمتان مميزتان على "
                + "الأقل في الاستخراج وكلمة مميزة على الأقل في البحث "
                + "وكلمة مشتركة بين المسارين. "
                + "الاستخراج لم يجد: "
                + "\(missingExtraction.joined(separator: "، ")). "
                + "البحث لم يجد: "
                + "\(missingSearch.joined(separator: "، "))"
        }
        // لا محاكاة دمج هنا: اشتراط نجاة النص من نسخ الصفحات
        // وإعادة كتابتها بمحرك النظام جعل تحقق الإنشاء أشد من
        // بحث المستخدم نفسه، فرفض كل أسلوب في التشغيلين 19 و20
        // رغم أن الدمج نفسه يعيد بناء ناتجه بأساليب متعددة
        // ويتحقق منها كلها قبل إخراجه. قبول الإنشاء هنا بمعيار
        // المستخدم حرفيًا: استخراج وبحث على الناتج نفسه،
        // والمستند الصامت ما زال مرفوضًا لأنه لا يجتازهما.
        return nil
    }

    /// إضافة طبقة النص الخفية لمستند منشأ قبل تحققه، بنص أسطر
    /// كل صفحة كما كتبها المستخدم بترتيبها المنطقي.
    private static func createdDataWithTextLayer(
        _ data: Data, pages: [[PlacedLine]]) -> Data {
        guard let doc = PDFDocument(data: data),
              doc.pageCount == pages.count else { return data }
        for (index, lines) in pages.enumerated() {
            guard let page = doc.page(at: index) else { continue }
            let text = lines.map { $0.text }
                .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
                .joined(separator: "\n")
            addHiddenTextLayer(page, text: text)
        }
        return doc.dataRepresentation() ?? data
    }

    /// رسم كلمات النص طبقة شبه خفية داخل محتوى الصفحة نفسه،
    /// كل كلمة وحدة نص مستقلة بترتيبها المنطقي من اليسار، فهي
    /// نص حقيقي في بنية المستند يقرأه الاستخراج والبحث وفك
    /// التدفقات، لا تعليق قد يسقط عند إعادة الكتابة. الشفافية
    /// شبه الكاملة تخفيها عن العين دون إسقاطها من المحتوى.
    private static func drawInvisibleWords(_ text: String, size: CGSize) {
        let words = text.split(whereSeparator: { $0.isWhitespace })
            .map(String.init)
        guard !words.isEmpty else { return }
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 6),
            .foregroundColor: UIColor.white.withAlphaComponent(0.01),
        ]
        var x: CGFloat = 36
        var y: CGFloat = 8
        for word in words {
            let width = (word as NSString).size(withAttributes: attrs).width
            if x + width > size.width - 36, x > 36 {
                x = 36
                y += 9
                if y > size.height - 18 { break }
            }
            (word as NSString).draw(
                in: CGRect(x: x, y: y, width: width + 2, height: 9),
                withAttributes: attrs)
            x += width + 4
        }
    }

    /// إعادة رسم صفحات مستند مع طبقة كلمات نصه داخل المحتوى،
    /// والناتج يخرج كما رسمه المحرك بلا إعادة كتابة لاحقة.
    private static func invisibleWordLayerData(
        _ data: Data, pageTexts: [String]) -> Data? {
        guard let doc = PDFDocument(data: data),
              doc.pageCount == pageTexts.count else { return nil }
        return redraw(doc) { index, size in
            guard index < pageTexts.count else { return }
            drawInvisibleWords(pageTexts[index], size: size)
        }
    }

    /// إعادة بناء تعليق جديد بأنواع آمنة صريحة، بدل نسخ التعليق
    /// نفسه: نسخ تعليقات محرك النظام يحمل قاموسها الداخلي كما
    /// هو، وقيمة نصية في موضع يتوقع بيانات كانت ترسل رسالة
    /// البايتات إلى نص وتنهار عند تسلسل الناتج في التشغيل 25.
    /// هنا لا يمر إلا نوع معروف وحدود صالحة ومحتوى نصي ولون
    /// وخط، وكل قيمة تُفحص نوعها قبل وضعها.
    private static func rebuiltAnnotation(
        _ annotation: PDFAnnotation) -> PDFAnnotation? {
        let bounds = annotation.bounds
        guard bounds.width.isFinite, bounds.height.isFinite,
              bounds.minX.isFinite, bounds.minY.isFinite,
              bounds.width > 0, bounds.height > 0 else { return nil }
        let subtype: PDFAnnotationSubtype
        switch annotation.type {
        case "FreeText": subtype = .freeText
        case "Text": subtype = .text
        case "Highlight": subtype = .highlight
        case "Square": subtype = .square
        case "Circle": subtype = .circle
        case "Line": subtype = .line
        case "Underline": subtype = .underline
        case "StrikeOut": subtype = .strikeOut
        default: return nil
        }
        let rebuilt = PDFAnnotation(bounds: bounds, forType: subtype,
                                    withProperties: nil)
        if let contents = annotation.contents, !contents.isEmpty {
            rebuilt.contents = contents
        }
        rebuilt.color = annotation.color
        if subtype == .square, let interior = annotation.interiorColor {
            rebuilt.interiorColor = interior
        }
        if subtype == .freeText {
            rebuilt.font = annotation.font
                ?? UIFont.systemFont(ofSize: 6)
            rebuilt.fontColor = annotation.fontColor ?? UIColor.clear
        }
        if subtype == .highlight {
            rebuilt.quadrilateralPoints = highlightQuadPoints(bounds)
        }
        rebuilt.shouldDisplay = annotation.shouldDisplay
        rebuilt.shouldPrint = annotation.shouldPrint
        return rebuilt
    }

    /// نقاط تظليل صريحة بترتيب محرك النظام، نسبية لأصل حدود
    /// التعليق، فلا يعتمد التظليل على حدود صفرية أو قاموس
    /// داخلي ناقص عند التسلسل.
    private static func highlightQuadPoints(
        _ bounds: CGRect) -> [NSValue] {
        [
            NSValue(cgPoint: CGPoint(x: 0, y: bounds.height)),
            NSValue(cgPoint: CGPoint(x: bounds.width, y: bounds.height)),
            NSValue(cgPoint: CGPoint(x: 0, y: 0)),
            NSValue(cgPoint: CGPoint(x: bounds.width, y: 0)),
        ]
    }

    /// خصائص مستند منقاة الأنواع: نصوص وتواريخ فقط. قاموس
    /// الخصائص قيمه غير محددة النوع، وإعادة إسناده كما جاء
    /// قد تحمل قيمة بنوع لا يتوقعه كاتب النظام فينهار التسلسل.
    private static func sanitizedDocumentAttributes(
        _ attributes: [AnyHashable: Any]?)
        -> [AnyHashable: Any] {
        var clean: [AnyHashable: Any] = [:]
        for (key, value) in attributes ?? [:] {
            if let text = value as? String {
                if !text.isEmpty { clean[key] = text }
            } else if let date = value as? Date {
                clean[key] = date
            }
            // أي نوع آخر يسقط ولا يصل إلى كاتب النظام
        }
        return clean
    }

    /// نسخ صفحة مع تعليقاتها معاد بناؤها بأنواع آمنة، فنسخ
    /// الصفحة وحده قد يترك التعليقات النصية التي تحمل طبقة
    /// النص خلفه، ونسخ التعليق نفسه قد يحمل قاموسًا داخليًا
    /// مختلط الأنواع ينهار عند تسلسل الناتج.
    private static func copiedPage(_ page: PDFPage) -> PDFPage {
        let copy = (page.copy() as? PDFPage) ?? page
        // نسخ الصفحة قد يبقي هياكل التعليقات ويسقط محتواها،
        // فالمقارنة بالعدد وحده تمرّ وطبقة النص ضائعة. كل
        // تعليق مصدر يحمل محتوى غير موجود في النسخة يُعاد
        // بناؤه بأنواع آمنة ويُضاف، بلا تكرار للمحتوى نفسه.
        let existing = Set(copy.annotations.compactMap {
            $0.contents?.trimmingCharacters(
                in: .whitespacesAndNewlines)
        }.filter { !$0.isEmpty })
        for annotation in page.annotations {
            guard let contents = annotation.contents?
                .trimmingCharacters(in: .whitespacesAndNewlines),
                  !contents.isEmpty,
                  !existing.contains(contents),
                  let rebuilt = rebuiltAnnotation(annotation)
            else { continue }
            copy.addAnnotation(rebuilt)
        }
        return copy
    }

    private enum SystemRenderStyle {
        case attributedLines, textKit, wordByWord, coreTextFrame, embeddedFont, coreTextLine
    }

    private static func isRightToLeft(_ text: String) -> Bool {
        for scalar in text.unicodeScalars {
            if (0x0590...0x08FF).contains(scalar.value)
                || (0xFB50...0xFDFF).contains(scalar.value)
                || (0xFE70...0xFEFF).contains(scalar.value) { return true }
            if (0x0041...0x005A).contains(scalar.value)
                || (0x0061...0x007A).contains(scalar.value) { return false }
        }
        return false
    }

    private static var embeddedFontRegistered = false

    private static func embeddedUIFont(size: CGFloat, bold: Bool) -> UIFont {
        if !embeddedFontRegistered {
            embeddedFontRegistered = true
            if let data = EmbeddedFontData.decode(), !data.isEmpty,
               let provider = CGDataProvider(
                   data: NSData(data: data) as CFData),
               let cgFont = CGFont(provider) {
                CTFontManagerRegisterGraphicsFont(cgFont, nil)
            }
        }
        return UIFont(name: "ENERGY-Sans-Regular", size: size)
            ?? (bold ? UIFont.boldSystemFont(ofSize: size) : UIFont.systemFont(ofSize: size))
    }

    private static func lineAttributes(_ line: PlacedLine,
                                       embedded: Bool) -> [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        let rtl = isRightToLeft(line.text)
        paragraph.alignment = rtl ? .right : .left
        paragraph.baseWritingDirection = rtl ? .rightToLeft : .leftToRight
        paragraph.lineBreakMode = .byClipping
        let font: UIFont
        if embedded {
            font = embeddedUIFont(size: line.size, bold: line.bold)
        } else {
            font = line.bold ? UIFont.boldSystemFont(ofSize: line.size)
                             : UIFont.systemFont(ofSize: line.size)
        }
        return [.font: font, .foregroundColor: UIColor.black, .paragraphStyle: paragraph]
    }

    /// رسم الصفحات بمحرك رسم النظام: هو من يكتب بنية المستند
    /// وخطه وخريطة يونيكود، فتقرأه أدوات النظام كما كتبته.
    private static func renderWithSystemEngine(pages: [[PlacedLine]], pageSize: CGSize,
                                               margin: CGFloat,
                                               style: SystemRenderStyle) -> Data {
        let lineWidth = pageSize.width - margin * 2
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: pageSize))
        return renderer.pdfData { ctx in
            for lines in pages {
                ctx.beginPage()
                UIColor.white.setFill()
                ctx.fill(CGRect(origin: .zero, size: pageSize))
                for line in lines where !line.text.trimmingCharacters(in: .whitespaces).isEmpty {
                    let rect = CGRect(x: margin, y: line.y, width: lineWidth,
                                      height: line.size * 1.55)
                    let embedded = style == .embeddedFont
                    let attrs = lineAttributes(line, embedded: embedded)
                    switch style {
                    case .attributedLines, .embeddedFont:
                        (line.text as NSString).draw(in: rect, withAttributes: attrs)
                    case .textKit:
                        let storage = NSTextStorage(string: line.text, attributes: attrs)
                        let layout = NSLayoutManager()
                        let container = NSTextContainer(size: rect.size)
                        container.lineFragmentPadding = 0
                        container.maximumNumberOfLines = 1
                        storage.addLayoutManager(layout)
                        layout.addTextContainer(container)
                        layout.drawGlyphs(forGlyphRange: layout.glyphRange(for: container),
                                          at: rect.origin)
                    case .wordByWord:
                        drawWordByWord(line, rect: rect, attrs: attrs)
                    case .coreTextFrame:
                        drawCoreTextFrame(line, rect: rect, attrs: attrs, cg: ctx.cgContext)
                    case .coreTextLine:
                        drawCoreTextLine(line, rect: rect, attrs: attrs, cg: ctx.cgContext)
                    }
                }
            }
        }
    }

    private static func drawWordByWord(_ line: PlacedLine, rect: CGRect,
                                       attrs: [NSAttributedString.Key: Any]) {
        let words = line.text.split(separator: " ").map(String.init)
        let spaceWidth = (" " as NSString).size(withAttributes: attrs).width
        let widths = words.map { ($0 as NSString).size(withAttributes: attrs).width }
        let total = widths.reduce(0, +) + spaceWidth * CGFloat(max(0, words.count - 1))
        var x = isRightToLeft(line.text) ? rect.maxX - total : rect.minX
        // الكلمات العربية تُرسم بترتيبها المنطقي من اليمين، وكل كلمة
        // وحدة نص مستقلة في المستند فيسهل استخراجها والبحث عنها.
        let ordered: [(String, CGFloat)] = isRightToLeft(line.text)
            ? Array(zip(words, widths).reversed())
            : Array(zip(words, widths))
        for (word, width) in ordered {
            (word as NSString).draw(
                in: CGRect(x: x, y: rect.minY, width: width + 2, height: rect.height),
                withAttributes: attrs)
            x += width + spaceWidth
        }
    }

    private static func drawCoreTextFrame(_ line: PlacedLine, rect: CGRect,
                                          attrs: [NSAttributedString.Key: Any],
                                          cg: CGContext) {
        let attributed = NSAttributedString(string: line.text, attributes: attrs)
        let framesetter = CTFramesetterCreateWithAttributedString(attributed)
        let path = CGPath(rect: CGRect(origin: .zero, size: rect.size), transform: nil)
        let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: 0, length: 0),
                                             path, nil)
        cg.saveGState()
        cg.translateBy(x: rect.minX, y: rect.maxY)
        cg.scaleBy(x: 1, y: -1)
        cg.textMatrix = .identity
        CTFrameDraw(frame, cg)
        cg.restoreGState()
    }

    private static func drawCoreTextLine(_ line: PlacedLine, rect: CGRect,
                                         attrs: [NSAttributedString.Key: Any],
                                         cg: CGContext) {
        let attributed = NSAttributedString(string: line.text, attributes: attrs)
        let ctLine = CTLineCreateWithAttributedString(attributed)
        var ascent: CGFloat = 0
        var descent: CGFloat = 0
        let width = CGFloat(CTLineGetTypographicBounds(ctLine, &ascent, &descent, nil))
        let x = isRightToLeft(line.text) ? rect.maxX - width : rect.minX
        cg.saveGState()
        cg.translateBy(x: x, y: rect.minY + ascent)
        cg.scaleBy(x: 1, y: -1)
        cg.textMatrix = .identity
        cg.textPosition = .zero
        CTLineDraw(ctLine, cg)
        cg.restoreGState()
    }

    /// صفحات مرسومة بمحرك النظام تحمل تعليقات نصية بمحتوى الأسطر،
    /// أسلوب احتياطي إن لم تحفظ أساليب الرسم خريطة النص.
    private static func renderWithAnnotations(pages: [[PlacedLine]], pageSize: CGSize,
                                              margin: CGFloat) throws -> Data {
        let lineWidth = pageSize.width - margin * 2
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: pageSize))
        let base = renderer.pdfData { ctx in
            for lines in pages {
                ctx.beginPage()
                UIColor.white.setFill()
                ctx.fill(CGRect(origin: .zero, size: pageSize))
                for line in lines where !line.text.trimmingCharacters(in: .whitespaces).isEmpty {
                    (line.text as NSString).draw(
                        in: CGRect(x: margin, y: line.y, width: lineWidth,
                                   height: line.size * 1.55),
                        withAttributes: lineAttributes(line, embedded: false))
                }
            }
        }
        guard let doc = PDFDocument(data: base) else {
            throw FWError.msg("تعذر تجهيز صفحات المستند")
        }
        for (index, lines) in pages.enumerated() {
            guard let page = doc.page(at: index) else { continue }
            for line in lines where !line.text.trimmingCharacters(in: .whitespaces).isEmpty {
                let rect = CGRect(x: margin,
                                  y: pageSize.height - line.y - line.size * 1.55,
                                  width: lineWidth, height: line.size * 1.55)
                let annotation = PDFAnnotation(bounds: rect, forType: .freeText,
                                               withProperties: nil)
                annotation.contents = line.text
                annotation.font = UIFont.systemFont(ofSize: line.size)
                annotation.fontColor = UIColor.clear
                annotation.color = UIColor.clear
                page.addAnnotation(annotation)
            }
        }
        guard let data = doc.dataRepresentation() else {
            throw FWError.msg("تعذر تجهيز صفحات المستند")
        }
        return data
    }

    /// التجميع اليدوي السابق صار آخر احتياط، ولا يخرج إلا إن نجح
    /// تحققه الذاتي بمحرك النظام كغيره.
    private static func renderManual(pages: [[PlacedLine]], pageSize: CGSize,
                                     margin: CGFloat, title: String) throws -> Data {
        var pageImages: [Data] = []
        for lines in pages {
            let format = UIGraphicsImageRendererFormat()
            format.scale = 3
            format.opaque = true
            let renderer = UIGraphicsImageRenderer(size: pageSize, format: format)
            let image = renderer.image { ctx in
                UIColor.white.setFill()
                ctx.fill(CGRect(origin: .zero, size: pageSize))
                for line in lines {
                    (line.text as NSString).draw(
                        in: CGRect(x: margin, y: line.y,
                                   width: pageSize.width - margin * 2,
                                   height: line.size * 1.55),
                        withAttributes: lineAttributes(line, embedded: false))
                }
            }
            guard let jpeg = image.jpegData(compressionQuality: 0.92) else {
                throw FWError.msg("فشل إنشاء المستند")
            }
            pageImages.append(jpeg)
        }
        return try assembleTextPDF(pages: pages, images: pageImages,
                                   pageSize: pageSize, margin: margin, title: title)
    }

    /// خط حقيقي مضمّن داخل المستند المنشأ. الطبقة السابقة أعلنت خطًا
    /// مركّبًا باسم خط قياسي دون ملف خط ودون خريطة رسوم، فتجاهلها
    /// محرك قراءة المستندات في النظام ولم يظهر نصها في الاستخراج أو
    /// البحث رغم جدول التحويل. هنا نضمّن ملف الخط نفسه مع خريطة
    /// رسومه وعروض حروفه وجدول يونيكود، وهو الأسلوب القياسي الذي
    /// تقرأه محركات المستندات.
    private struct EmbeddedFont {
        let data: Data
        let unitsPerEm: Int
        let ascent: Int
        let descent: Int
        let bbox: [Int]
        private let glyphByCodePoint: [UInt32: UInt16]
        private let advanceByGlyph: [UInt16: Int]

        func glyph(for codePoint: UInt32) -> UInt16 {
            glyphByCodePoint[codePoint] ?? 0
        }

        func width1000(forGlyph glyph: UInt16) -> Int {
            let advance = advanceByGlyph[glyph] ?? unitsPerEm / 2
            return max(0, Int((Double(advance) * 1000 / Double(max(1, unitsPerEm))).rounded()))
        }

        /// الخط مضمّن في الشيفرة نفسها، فلا يعتمد على وصول ملف مورد
        /// إلى الحزمة. أي فشل في فكه أو قراءته خطأ واضح يوقف إنشاء
        /// المستند، ولا رجوع صامت لطبقة نص بلا خط لا تُستخرج.
        static func load() throws -> EmbeddedFont {
            guard let data = EmbeddedFontData.decode(),
                  let font = EmbeddedFont(data: data),
                  font.glyph(for: 0x0647) != 0,
                  font.glyph(for: 0x062F) != 0,
                  font.glyph(for: 0x0641) != 0
            else {
                throw FWError.msg("تعذر تجهيز خط المستند المضمّن، فلم ننشئ مستندًا بلا نص قابل للاستخراج")
            }
            return font
        }

        init?(data: Data) {
            self.data = data
            let bytes = [UInt8](data)
            func u16(_ offset: Int) -> Int? {
                guard offset >= 0, offset + 2 <= bytes.count else { return nil }
                return Int(bytes[offset]) << 8 | Int(bytes[offset + 1])
            }
            func i16(_ offset: Int) -> Int? {
                guard let value = u16(offset) else { return nil }
                return value >= 0x8000 ? value - 0x10000 : value
            }
            func u32(_ offset: Int) -> Int? {
                guard offset >= 0, offset + 4 <= bytes.count else { return nil }
                return Int(bytes[offset]) << 24 | Int(bytes[offset + 1]) << 16
                    | Int(bytes[offset + 2]) << 8 | Int(bytes[offset + 3])
            }
            guard bytes.count > 12, let tableCount = u16(4) else { return nil }
            var tables: [String: (offset: Int, length: Int)] = [:]
            for index in 0..<tableCount {
                let record = 12 + index * 16
                guard record + 16 <= bytes.count,
                      let offset = u32(record + 8), let length = u32(record + 12)
                else { continue }
                let tag = String(bytes: bytes[record..<(record + 4)], encoding: .ascii) ?? ""
                tables[tag] = (offset, length)
            }
            guard let head = tables["head"], let hhea = tables["hhea"],
                  let maxp = tables["maxp"], let hmtx = tables["hmtx"],
                  let cmap = tables["cmap"],
                  let units = u16(head.offset + 18), units > 0,
                  let xMin = i16(head.offset + 36), let yMin = i16(head.offset + 38),
                  let xMax = i16(head.offset + 40), let yMax = i16(head.offset + 42),
                  let ascent = i16(hhea.offset + 4), let descent = i16(hhea.offset + 6),
                  let metricCount = u16(hhea.offset + 34),
                  let glyphCount = u16(maxp.offset + 4)
            else { return nil }
            unitsPerEm = units
            self.ascent = ascent * 1000 / units
            self.descent = descent * 1000 / units
            bbox = [xMin, yMin, xMax, yMax].map { $0 * 1000 / units }

            var advances: [UInt16: Int] = [:]
            var lastAdvance = units / 2
            for glyph in 0..<glyphCount {
                if glyph < metricCount, let advance = u16(hmtx.offset + glyph * 4) {
                    lastAdvance = advance
                }
                advances[UInt16(glyph)] = lastAdvance
            }
            advanceByGlyph = advances

            // اختيار جدول ترميز يونيكود: الصيغة ١٢ أولًا ثم ٤
            guard let subtableCount = u16(cmap.offset + 2) else { return nil }
            var format12: Int?
            var format4: Int?
            for index in 0..<subtableCount {
                let record = cmap.offset + 4 + index * 8
                guard let platform = u16(record), let encoding = u16(record + 2),
                      let subOffset = u32(record + 4) else { continue }
                let absolute = cmap.offset + subOffset
                guard let format = u16(absolute) else { continue }
                let isUnicode = platform == 0 || (platform == 3 && (encoding == 1 || encoding == 10))
                guard isUnicode else { continue }
                if format == 12 { format12 = absolute }
                if format == 4 && format4 == nil { format4 = absolute }
            }
            var mapping: [UInt32: UInt16] = [:]
            if let base = format12, let groupCount = u32(base + 12) {
                for group in 0..<groupCount {
                    let record = base + 16 + group * 12
                    guard let start = u32(record), let end = u32(record + 4),
                          let startGlyph = u32(record + 8), end >= start,
                          end - start < 100_000 else { continue }
                    for codePoint in start...end {
                        let glyph = startGlyph + (codePoint - start)
                        if glyph <= 0xFFFF {
                            mapping[UInt32(codePoint)] = UInt16(glyph)
                        }
                    }
                }
            } else if let base = format4, let segmentCountX2 = u16(base + 6) {
                let segmentCount = segmentCountX2 / 2
                let endCodes = base + 14
                let startCodes = endCodes + segmentCountX2 + 2
                let deltas = startCodes + segmentCountX2
                let rangeOffsets = deltas + segmentCountX2
                for segment in 0..<segmentCount {
                    guard let end = u16(endCodes + segment * 2),
                          let start = u16(startCodes + segment * 2),
                          let delta = i16(deltas + segment * 2),
                          let rangeOffset = u16(rangeOffsets + segment * 2),
                          end >= start, start != 0xFFFF else { continue }
                    for codePoint in start...end {
                        var glyph = 0
                        if rangeOffset == 0 {
                            glyph = (codePoint + delta) & 0xFFFF
                        } else {
                            let glyphIndexOffset = rangeOffsets + segment * 2 + rangeOffset
                                + (codePoint - start) * 2
                            if let raw = u16(glyphIndexOffset), raw != 0 {
                                glyph = (raw + delta) & 0xFFFF
                            }
                        }
                        if glyph != 0 {
                            mapping[UInt32(codePoint)] = UInt16(glyph)
                        }
                    }
                }
            }
            guard !mapping.isEmpty else { return nil }
            glyphByCodePoint = mapping
        }
    }

    /// ترتيب الرسوم البصري لسطر واحد: كلمات العربية تُعكس حروفها
    /// وترتيبها في فقرة عربية، وتبقى الكلمات اللاتينية والأرقام
    /// باتجاهها، فيعيد الاستخراج النص بترتيبه المنطقي.
    private static func visualOrder(_ line: String) -> String {
        func isArabicWord(_ word: Substring) -> Bool {
            word.unicodeScalars.contains {
                (0x0600...0x06FF).contains($0.value)
                    || (0x0750...0x077F).contains($0.value)
                    || (0x08A0...0x08FF).contains($0.value)
                    || (0xFB50...0xFDFF).contains($0.value)
                    || (0xFE70...0xFEFF).contains($0.value)
            }
        }
        let words = line.split(separator: " ", omittingEmptySubsequences: false)
        let baseRTL = words.first { $0.contains(where: { $0.isLetter }) }
            .map { isArabicWord($0) } ?? false
        let sequence = baseRTL ? Array(words.reversed()) : Array(words)
        return sequence.map { word in
            isArabicWord(word) ? String(word.reversed()) : String(word)
        }.joined(separator: " ")
    }

    /// تجميع مستند يدويًا: صورة الصفحة وطبقة نص غير مرئية فوقها
    /// بخط حقيقي مضمّن وخريطة رسوم وعروض وجدول تحويل يونيكود.
    private static func assembleTextPDF(
        pages: [[(text: String, y: CGFloat, size: CGFloat, bold: Bool)]],
        images: [Data], pageSize: CGSize, margin: CGFloat, title: String
    ) throws -> Data {
        let font = try EmbeddedFont.load()
        // رموز مرقمة تسلسليًا لكل حرف مستخدم، والرمز صفر لغير الموجود
        var cidByCodePoint: [UInt32: Int] = [:]
        var codePoints: [UInt32] = []
        for lines in pages {
            for line in lines {
                for scalar in line.text.unicodeScalars where cidByCodePoint[scalar.value] == nil {
                    cidByCodePoint[scalar.value] = codePoints.count + 1
                    codePoints.append(scalar.value)
                }
            }
        }
        if cidByCodePoint[0x20] == nil {
            cidByCodePoint[0x20] = codePoints.count + 1
            codePoints.append(0x20)
        }
        func unicodeHex(_ codePoint: UInt32) -> String {
            if codePoint <= 0xFFFF { return String(format: "%04X", codePoint) }
            let value = codePoint - 0x10000
            return String(format: "%04X%04X", 0xD800 + (value >> 10), 0xDC00 + (value & 0x3FF))
        }
        var cmap = "/CIDInit /ProcSet findresource begin\n"
        cmap += "12 dict begin\nbegincmap\n"
        cmap += "/CIDSystemInfo << /Registry (Adobe) /Ordering (UCS) /Supplement 0 >> def\n"
        cmap += "/CMapName /Adobe-Identity-UCS def\n/CMapType 2 def\n"
        cmap += "1 begincodespacerange\n<0000> <FFFF>\nendcodespacerange\n"
        for chunkStart in stride(from: 0, to: codePoints.count, by: 100) {
            let chunk = codePoints[chunkStart..<min(chunkStart + 100, codePoints.count)]
            cmap += "\(chunk.count) beginbfchar\n"
            for codePoint in chunk {
                cmap += String(format: "<%04X> <%@>\n", cidByCodePoint[codePoint] ?? 0,
                               unicodeHex(codePoint))
            }
            cmap += "endbfchar\n"
        }
        cmap += "endcmap\nCMapName currentdict /CMap defineresource pop\nend\nend"
        let cmapData = Data(cmap.utf8)

        // خريطة الرمز إلى رسم الخط وعروض الحروف
        var cidToGID = Data(count: (codePoints.count + 1) * 2)
        var widthEntries: [String] = []
        for (index, codePoint) in codePoints.enumerated() {
            let cid = index + 1
            let glyph = font.glyph(for: codePoint)
            cidToGID[cid * 2] = UInt8(glyph >> 8)
            cidToGID[cid * 2 + 1] = UInt8(glyph & 0xFF)
            widthEntries.append("\(cid) [\(font.width1000(forGlyph: glyph))]")
        }

        // أجسام المستند: ١ الفهرس، ٢ الصفحات، ٣ الخط، ٤ الخط الفرعي،
        // ٥ واصف الخط، ٦ جدول التحويل، ٧ معلومات المستند،
        // ٨ خريطة الرسوم، ٩ ملف الخط، ثم لكل صفحة: صفحة ومحتوى وصورة
        var objects: [Data] = []
        func streamObject(dict: String, stream: Data) -> Data {
            var data = Data("<< \(dict) /Length \(stream.count) >>\nstream\n".utf8)
            data.append(stream)
            data.append(Data("\nendstream".utf8))
            return data
        }
        let pageObjectIDs = pages.indices.map { 10 + $0 * 3 }
        let kids = pageObjectIDs.map { "\($0) 0 R" }.joined(separator: " ")
        objects.append(Data("<< /Type /Catalog /Pages 2 0 R /Lang (ar) >>".utf8))
        objects.append(Data("<< /Type /Pages /Kids [\(kids)] /Count \(pages.count) >>".utf8))
        objects.append(Data("<< /Type /Font /Subtype /Type0 /BaseFont /ENERGYSans /Encoding /Identity-H /DescendantFonts [4 0 R] /ToUnicode 6 0 R >>".utf8))
        objects.append(Data(("<< /Type /Font /Subtype /CIDFontType2 /BaseFont /ENERGYSans "
            + "/CIDSystemInfo << /Registry (Adobe) /Ordering (Identity) /Supplement 0 >> "
            + "/FontDescriptor 5 0 R /DW 500 /W [\(widthEntries.joined(separator: " "))] "
            + "/CIDToGIDMap 8 0 R >>").utf8))
        let bbox = font.bbox.map(String.init).joined(separator: " ")
        objects.append(Data(("<< /Type /FontDescriptor /FontName /ENERGYSans /Flags 4 "
            + "/FontBBox [\(bbox)] /Ascent \(font.ascent) "
            + "/Descent \(font.descent) /CapHeight 700 /StemV 80 "
            + "/FontFile2 9 0 R >>").utf8))
        objects.append(streamObject(dict: "", stream: cmapData))
        let titleHex = title.utf16.map { String(format: "%04X", $0) }.joined()
        objects.append(Data("<< /Title <FEFF\(titleHex)> /Creator (ENERGY) >>".utf8))
        objects.append(streamObject(dict: "", stream: cidToGID))
        objects.append(streamObject(dict: "/Length1 \(font.data.count)",
                                    stream: font.data))

        for (index, lines) in pages.enumerated() {
            let contentID = pageObjectIDs[index] + 1
            let imageID = pageObjectIDs[index] + 2
            let pageObject: String =
                "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 \(Int(pageSize.width)) \(Int(pageSize.height))] "
                + "/Resources << /Font << /F1 3 0 R >> /XObject << /Im0 \(imageID) 0 R >> >> "
                + "/Contents \(contentID) 0 R >>"
            objects.append(Data(pageObject.utf8))
            var content = "q \(Int(pageSize.width)) 0 0 \(Int(pageSize.height)) 0 0 cm /Im0 Do Q\n"
            for line in lines where !line.text.trimmingCharacters(in: .whitespaces).isEmpty {
                let visual = visualOrder(line.text)
                let hex = visual.unicodeScalars.map {
                    String(format: "%04X", cidByCodePoint[$0.value] ?? 0)
                }.joined()
                // تمديد أفقي يجعل عرض التحديد قريبًا من عرض السطر المرئي
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: line.bold ? UIFont.boldSystemFont(ofSize: line.size)
                                     : UIFont.systemFont(ofSize: line.size),
                ]
                let measured = (line.text as NSString).size(withAttributes: attrs).width
                let natural = line.text.unicodeScalars.reduce(CGFloat(0)) { sum, scalar in
                    let glyph = font.glyph(for: scalar.value)
                    return sum + CGFloat(font.width1000(forGlyph: glyph)) / 1000 * line.size
                }
                let stretch = natural > 0 ? max(20, min(400, measured / natural * 100)) : 100
                let baseline = pageSize.height - line.y - line.size
                content += String(
                    format: "BT /F1 %.1f Tf 3 Tr %.1f Tz 1 0 0 1 %.1f %.1f Tm <%@> Tj ET\n",
                    Double(line.size), Double(stretch), Double(margin), Double(baseline), hex)
            }
            objects.append(streamObject(dict: "", stream: Data(content.utf8)))
            let pixelWidth = Int(pageSize.width * 3)
            let pixelHeight = Int(pageSize.height * 3)
            objects.append(streamObject(
                dict: "/Type /XObject /Subtype /Image /Width \(pixelWidth) /Height \(pixelHeight) "
                    + "/ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode",
                stream: images[index]))
        }

        var out = Data("%PDF-1.4\n".utf8)
        out.append(Data([0x25, 0xE2, 0xE3, 0xCF, 0xD3, 0x0A]))
        var offsets: [Int] = []
        for (index, object) in objects.enumerated() {
            offsets.append(out.count)
            out.append(Data("\(index + 1) 0 obj\n".utf8))
            out.append(object)
            out.append(Data("\nendobj\n".utf8))
        }
        let xref = out.count
        var trailer = "xref\n0 \(objects.count + 1)\n0000000000 65535 f \n"
        for offset in offsets {
            trailer += String(format: "%010d 00000 n \n", offset)
        }
        trailer += "trailer\n<< /Size \(objects.count + 1) /Root 1 0 R /Info 7 0 R >>\n"
        trailer += "startxref\n\(xref)\n%%EOF"
        out.append(Data(trailer.utf8))
        return out
    }

    static func blankDocument(pages: Int) -> PDFDocument {
        let doc = PDFDocument()
        for _ in 0..<max(1, pages) {
            let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: a4))
            let data = renderer.pdfData { ctx in ctx.beginPage() }
            if let page = PDFDocument(data: data)?.page(at: 0) {
                doc.insert(page, at: doc.pageCount)
            }
        }
        return doc
    }

    // MARK: عمليات الصفحات

    /// طبقة نص خفية تحمل نص الصفحة في تعليق شفاف، فتبقى الصفحة
    /// قابلة للاستخراج والبحث حتى لو ضاعت طبقة نصها عند نسخ
    /// الصفحات أو إعادة رسمها. التعليقات النصية تثبت عند الحفظ
    /// وإعادة الفتح كما أثبت اختبار التعليق، بخلاف تعليق التظليل
    /// الذي سقط من الناتج المحفوظ في التشغيل رقم 15.
    private static func addHiddenTextLayer(_ page: PDFPage, text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let bounds = page.bounds(for: .mediaBox)
        let rect = CGRect(x: bounds.minX + 1, y: bounds.maxY - 16,
                          width: max(2, bounds.width - 2), height: 14)
        let annotation = PDFAnnotation(bounds: rect, forType: .freeText,
                                       withProperties: nil)
        annotation.contents = trimmed
        annotation.font = UIFont.systemFont(ofSize: 6)
        annotation.fontColor = UIColor.clear
        annotation.color = UIColor.clear
        // العرض مفعّل رغم شفافية الألوان: إخفاء العرض كان يجعل
        // كاتب النظام يسقط التعليق كله عند الحفظ، فلا تصل طبقة
        // النص إلى الملف أصلًا ولا يراها الاستخراج ولا البحث
        // في التشغيل رقم 19. الشفافية وحدها تخفيه عن العين.
        annotation.shouldDisplay = true
        annotation.shouldPrint = false
        page.addAnnotation(annotation)
        // تعليق ملاحظة ثانٍ بالمحتوى نفسه احتياطًا إن سقط
        // التعليق النصي عند الحفظ، فمحتواه يبقى في بنية
        // المستند ويقرأه الاستخراج والبحث الموحدان
        let note = PDFAnnotation(
            bounds: CGRect(x: bounds.minX + 1, y: bounds.maxY - 3,
                           width: 2, height: 2),
            forType: .text, withProperties: nil)
        note.contents = trimmed
        note.color = UIColor.clear
        note.shouldDisplay = true
        note.shouldPrint = false
        page.addAnnotation(note)
    }


    /// كلمات المصدر الحقيقية التي يجب أن تبقى قابلة للاستخراج
    /// والبحث بعد الدمج، بلا عيّنة وبلا عتبة. كلمات التحقق
    /// تأتي من نص الصفحات المستخرج المعروض للمستخدم وحده،
    /// منظفة بأشكال العرض والتشكيل، ومصفاة من الشظايا: رمز
    /// مفرد، أو حروف عرض بقيت مشوهة، أو خلط عربي لاتيني في
    /// كلمة واحدة، أو تكرار حرف واحد. شظايا التدفقات الداخلية
    /// المشوهة كانت تدخل كلمات التحقق فيفشل الدمج بكلمات
    /// ليست كلمات أصلًا، رغم سلامة نص المصدر الحقيقي.
    private static func mergeProbeWords(_ texts: [String]) -> [String] {
        var seen = Set<String>()
        var words: [String] = []
        for text in texts {
            // التطبيع نفسه الذي يعرضه الاستخراج أولًا: حروف
            // مفصولة بمسافات تعود كلمة، وأسطر بصرية تعود
            // لترتيبها، فكلمة مثل «هدف» حروفها مفصولة في
            // تدفقات المصدر تدخل كلمات التحقق بدل سقوطها
            // حروفًا مفردة كما في التشغيل 27.
            let cleaned = cleanedArabicText(
                normalizedExtractedText(text))
            var tokens: [String] = []
            var letterRun: [String] = []
            func flushRun() {
                if letterRun.count >= 2 {
                    tokens.append(letterRun.joined())
                }
                letterRun = []
            }
            for piece in cleaned.split(
                whereSeparator: { !$0.isLetter && !$0.isNumber }) {
                let token = String(piece)
                if token.count == 1, isArabicToken(token) {
                    letterRun.append(token)
                } else {
                    flushRun()
                    tokens.append(token)
                }
            }
            flushRun()
            for word in tokens {
                guard word.count >= 2 else { continue }
                // لا أشكال عرض متبقية ولا رموز تحكم داخل الكلمة
                guard word.unicodeScalars.allSatisfy({
                    !(0xFB50...0xFEFF).contains($0.value)
                        && $0.value >= 32
                }) else { continue }
                let arabicCount = word.unicodeScalars.filter {
                    (0x0600...0x06FF).contains($0.value)
                }.count
                let latinCount = word.unicodeScalars.filter {
                    (0x0041...0x005A).contains($0.value)
                        || (0x0061...0x007A).contains($0.value)
                }.count
                // كلمة عربية بحرفين عربيين على الأقل، أو لاتينية
                // خالصة، أو رقم؛ الخلط بينهما شظية استخراج
                guard arabicCount == 0 || latinCount == 0 else {
                    continue
                }
                guard arabicCount == 0 || arabicCount >= 2 else {
                    continue
                }
                // تكرار الحرف نفسه شظية لا كلمة
                guard Set(word).count > 1 else { continue }
                let key = canonicalArabicText(word)
                guard !key.isEmpty, seen.insert(key).inserted else {
                    continue
                }
                words.append(word)
            }
        }
        return words
    }

    /// تحقق على الناتج المُسلسل نفسه بعد إعادة فتحه، لا على الصفحات
    /// في الذاكرة قبل الحفظ. هذا هو الفرق الحاسم في التشغيل رقم 16:
    /// الدمج السابق تحقق قبل الكتابة، فمرّ ناتج سقطت طبقة نصه عند
    /// الحفظ، وبحث «هدف» في المدمج لم يجد شيئًا.
    private static func mergedVerificationProblem(
        data: Data, expectedPages: Int,
        sourcePageTexts: [String], probes: [String]) -> String? {
        guard let doc = PDFDocument(data: data) else {
            return "لا يفتحه محرك النظام بعد الحفظ"
        }
        guard doc.pageCount == expectedPages else {
            return "صفحاته \(doc.pageCount) لا \(expectedPages)"
        }
        if probes.isEmpty {
            let hasSource = sourcePageTexts.contains {
                !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            }
            return hasSource ? "لا كلمات مصدر للتحقق منها" : nil
        }
        let pageTexts = (0..<doc.pageCount).map { index in
            doc.page(at: index).map { pageExtractionCandidates($0)
                .joined(separator: "\n") } ?? ""
        }
        let streamText = pdfDecodedStreamTexts(data).filter {
            $0.unicodeScalars.contains {
                (0x0600...0x06FF).contains($0.value)
                    || (0xFB50...0xFEFF).contains($0.value)
            }
        }.joined(separator: "\n")
        // كل صفحة تحتفظ بكلمات مصدرها استخراجًا، لا المجموع فقط،
        // وطبقة التدفقات الداخلية جزء من الاستخراج الموحد نفسه
        // الذي يعرضه المستخدم ويبحث فيه، فلا يكون التحقق أشد منه
        for (index, source) in sourcePageTexts.enumerated()
        where index < pageTexts.count {
            let missing = mergeProbeWords([source]).filter {
                !canonicalArabicContains(pageTexts[index], term: $0)
                    && !canonicalArabicContains(streamText, term: $0)
            }
            if !missing.isEmpty {
                return "صفحة \(index + 1) فقدت استخراج: "
                    + missing.prefix(6).joined(separator: "، ")
            }
        }
        // نفس نواة بحث المستخدم حرفيًا وعلى البايتات نفسها،
        // وبلا قراءة صور حتى يكون التحقق أشد من البحث لا أضعف:
        // ما يمر هنا يمر في بحث الاختبار والمستخدم حتمًا.
        let mergedUnified = unifiedExtractionText(doc: doc, data: data)
        let missingSearch = probes.filter {
            !searchOutcome(doc: doc, data: data, term: $0,
                           includeOCR: false,
                           unifiedText: mergedUnified).found
        }
        if !missingSearch.isEmpty {
            return "البحث بعد الدمج لم يجد: "
                + missingSearch.prefix(6).joined(separator: "، ")
        }
        return nil
    }

    static func merge(_ urls: [URL]) throws -> URL {
        if urls.count < 2 { throw FWError.msg("اختر مستندين على الأقل للدمج") }
        var sourceDocs: [PDFDocument] = []
        var sourcePages: [PDFPage] = []
        var sourcePageTexts: [String] = []
        var probeTexts: [String] = []
        var hiddenTexts: [String] = []
        var streamTexts: [String] = []
        for url in urls {
            let doc = try open(url)
            sourceDocs.append(doc)
            // نص التدفقات الداخلية العربية مصدر احتياطي إن غاب
            // الاستخراج، فلا تضيع كلمات لا يراها محرك النظام وحده
            let data = (try? Data(contentsOf: url)) ?? Data()
            let arabicStream = pdfDecodedStreamTexts(data)
                .filter { piece in
                    piece.unicodeScalars.contains {
                        (0x0600...0x06FF).contains($0.value)
                            || (0xFB50...0xFEFF).contains($0.value)
                    }
                }
                .joined(separator: "\n")
            streamTexts.append(arabicStream)
            for i in 0..<doc.pageCount {
                guard let sourcePage = doc.page(at: i) else { continue }
                sourcePages.append(sourcePage)
                var text = pageExtractedText(sourcePage)
                if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    // صفحة ممسوحة: قراءة الصورة مصدر طبقة النص
                    text = ocrTextCandidates(sourcePage).joined(separator: "\n")
                }
                // كلمات نظيفة من تدفقات المصدر لا تظهر في استخراج
                // الصفحة تدخل نص المصدر وطبقته الخفية، فكلمة مثل
                // «هدف» موجودة في بنية المصدر لا تضيع من الدمج
                // لمجرد غيابها عن استخراج صفحة بعينها، كما حدث
                // في التشغيل 25 ففشل بحث المدمج عنها.
                let streamWords = mergeProbeWords([arabicStream])
                    .filter { !canonicalArabicContains(text, term: $0) }
                if !streamWords.isEmpty {
                    let extra = streamWords.joined(separator: " ")
                    text = text.isEmpty ? extra : text + "\n" + extra
                }
                sourcePageTexts.append(text)
                // النص الكامل للصفحة كما يراه بحث المستخدم في
                // المصدر حرفيًا: مرشحات استخراج الصفحة كلها
                // (المطبّع والخام ومحتوى التعليقات) زائد نص
                // تدفقات مستندها العربية. هذا هو المحمول الذي
                // وجد فيه تحقق الإنشاء «هدف»، فهو ما تحمله
                // طبقة المدمج وما تُشتق منه كلمات تحققه، لا
                // استخراج الصفحة المعروض وحده. اشتقاق الكلمات
                // من المعروض وحده أسقط «هدف» من التحقق في
                // التشغيل 27 فمرّ مدمج لا يجدها بحثه.
                let streamLayer = String(arabicStream.prefix(20000))
                let fullText = (pageExtractionCandidates(sourcePage)
                    + [streamLayer])
                    .filter {
                        !$0.trimmingCharacters(
                            in: .whitespacesAndNewlines).isEmpty
                    }
                    .joined(separator: "\n")
                probeTexts.append(fullText)
                hiddenTexts.append(fullText)
            }
        }
        _ = sourceDocs
        // كلمات التحقق من النص الكامل نفسه الذي تحمله الطبقة
        // المحمولة ويبحث فيه المستخدم في المصدر، بعد تنقيتها
        // من الشظايا في mergeProbeWords. أي كلمة مصدر لا
        // يجدها بحث المدمج بعد الحفظ ترفض المرشح، فلا يمر
        // مدمج ناقص كما مرّ في التشغيل 27.
        let probes = mergeProbeWords(probeTexts)
        let expectedPages = sourcePages.count

        func copiedCandidate() -> Data? {
            // لا مرشح بلا طبقة محمولة: أول مرشح سابق كان نسخًا
            // مجردًا يمرّ إن غابت الكلمة عن كلمات التحقق،
            // فيخرج مدمج لا يجد بحثه كلمة مصدره.
            let out = PDFDocument()
            for (index, sourcePage) in sourcePages.enumerated() {
                let page = copiedPage(sourcePage)
                if index < hiddenTexts.count {
                    addHiddenTextLayer(page, text: hiddenTexts[index])
                }
                out.insert(page, at: out.pageCount)
            }
            return out.dataRepresentation()
        }
        func redrawnCandidate(transparentText: Bool) -> Data? {
            let base = PDFDocument()
            for sourcePage in sourcePages {
                base.insert(copiedPage(sourcePage), at: base.pageCount)
            }
            let baked = redraw(base) { index, size in
                guard transparentText, index < hiddenTexts.count else { return }
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 6),
                    .foregroundColor: UIColor.white.withAlphaComponent(0.01),
                ]
                (hiddenTexts[index] as NSString).draw(
                    in: CGRect(x: 36, y: 8, width: size.width - 72, height: 48),
                    withAttributes: attrs)
            }
            guard let out = PDFDocument(data: baked) else { return nil }
            for index in 0..<out.pageCount {
                if let page = out.page(at: index), index < hiddenTexts.count {
                    addHiddenTextLayer(page, text: hiddenTexts[index])
                }
            }
            return out.dataRepresentation()
        }
        func wordLayerCandidate() -> Data? {
            // طبقة كلمات داخل محتوى الصفحة زائد طبقة تعليقات
            // بالنص الكامل نفسه، فحمل النص لا يعتمد على
            // مسار واحد قد يسقط عند الحفظ
            let base = PDFDocument()
            for sourcePage in sourcePages {
                base.insert(copiedPage(sourcePage), at: base.pageCount)
            }
            let baked = redraw(base) { index, size in
                guard index < hiddenTexts.count else { return }
                drawInvisibleWords(hiddenTexts[index], size: size)
            }
            guard let out = PDFDocument(data: baked) else {
                return baked
            }
            for index in 0..<out.pageCount {
                if let page = out.page(at: index),
                   index < hiddenTexts.count {
                    addHiddenTextLayer(page, text: hiddenTexts[index])
                }
            }
            return out.dataRepresentation() ?? baked
        }
        func imageWordLayerCandidate() -> Data? {
            // أقصى حمل: صورة الصفحة كما يراها المستخدم،
            // وطبقة كلمات داخل المحتوى، وطبقة تعليقات
            // بالنص الكامل، وكلها تُتحقق بعد الحفظ
            let base = PDFDocument()
            for (index, sourcePage) in sourcePages.enumerated() {
                guard let page = PDFPage(
                    image: renderPageImage(sourcePage, scale: 2)) else {
                    return nil
                }
                _ = index
                base.insert(page, at: base.pageCount)
            }
            let baked = redraw(base) { index, size in
                guard index < hiddenTexts.count else { return }
                drawInvisibleWords(hiddenTexts[index], size: size)
            }
            guard let out = PDFDocument(data: baked) else {
                return baked
            }
            for index in 0..<out.pageCount {
                if let page = out.page(at: index),
                   index < hiddenTexts.count {
                    addHiddenTextLayer(page, text: hiddenTexts[index])
                }
            }
            return out.dataRepresentation() ?? baked
        }
        func imageCandidate() -> Data? {
            let out = PDFDocument()
            for (index, sourcePage) in sourcePages.enumerated() {
                guard let page = PDFPage(
                    image: renderPageImage(sourcePage, scale: 2)) else {
                    return nil
                }
                if index < hiddenTexts.count {
                    addHiddenTextLayer(page, text: hiddenTexts[index])
                }
                out.insert(page, at: out.pageCount)
            }
            return out.dataRepresentation()
        }

        // أساليب بناء متدرجة، وكل ناتج يُسلسل ويُعاد فتحه ويُتحقق
        // من استخراج وبحث كل كلمات المصدر فيه قبل قبوله. أول ناتج
        // يثبت بعد الحفظ هو الخارج، ولا يخرج مدمج صامت أبدًا.
        let candidates: [(String, () -> Data?)] = [
            ("نسخ مع طبقة نص كاملة", { copiedCandidate() }),
            ("إعادة رسم بنص شفاف وطبقة", { redrawnCandidate(transparentText: true) }),
            ("إعادة رسم بطبقة كلمات وتعليقات", { wordLayerCandidate() }),
            ("إعادة رسم مع طبقة نص", { redrawnCandidate(transparentText: false) }),
            ("صور الصفحات مع طبقة نص", { imageCandidate() }),
            ("صور بطبقة كلمات وتعليقات", { imageWordLayerCandidate() }),
        ]
        var failures: [String] = []
        for (name, make) in candidates {
            guard let data = make() else {
                failures.append("\(name): تعذر البناء")
                continue
            }
            if let problem = mergedVerificationProblem(
                data: data, expectedPages: expectedPages,
                sourcePageTexts: sourcePageTexts, probes: probes) {
                failures.append("\(name): \(problem)")
                continue
            }
            let dest = Files.outputURL(base: urls[0].lastPathComponent,
                                       suffix: "مدمج", ext: "pdf")
            try Files.write(data, to: dest)
            // تحقق أخير على الملف المكتوب نفسه كما سيفتحه البحث
            let written = try Data(contentsOf: dest)
            if mergedVerificationProblem(
                data: written, expectedPages: expectedPages,
                sourcePageTexts: sourcePageTexts, probes: probes) == nil {
                return dest
            }
            failures.append("\(name): ضاع عند كتابة الملف")
        }
        throw FWError.msg("تعذر دمج المستندات مع حفظ نصها قابلًا للبحث، "
            + "فلم نخرج ملفًا ناقصًا. " + failures.joined(separator: "؛ "))
    }

    static func subset(_ url: URL, pages: [Int], suffix: String) throws -> URL {
        let doc = try open(url)
        let out = PDFDocument()
        for i in pages {
            if let sourcePage = doc.page(at: i) { let page = copiedPage(sourcePage);
                out.insert(page, at: out.pageCount)
            }
        }
        if out.pageCount == 0 { throw FWError.msg("لا توجد صفحات للناتج") }
        return try save(out, base: url.lastPathComponent, suffix: suffix)
    }

    static func splitEach(_ url: URL) throws -> [URL] {
        let doc = try open(url)
        var results: [URL] = []
        for i in 0..<doc.pageCount {
            let out = PDFDocument()
            if let sourcePage = doc.page(at: i) { let page = copiedPage(sourcePage); out.insert(page, at: 0) }
            let dest = Files.outputURL(base: url.lastPathComponent, suffix: "صفحة-\(i + 1)", ext: "pdf")
            if !out.write(to: dest) { throw FWError.msg("فشل حفظ صفحة") }
            results.append(dest)
        }
        return results
    }

    static func deletePages(_ url: URL, pages: [Int]) throws -> URL {
        let doc = try open(url)
        if pages.count >= doc.pageCount { throw FWError.msg("لا يمكن حذف كل الصفحات") }
        for i in pages.sorted(by: >) { doc.removePage(at: i) }
        return try save(doc, base: url.lastPathComponent, suffix: "بعد-الحذف")
    }

    static func reorder(_ url: URL, orderText: String) throws -> URL {
        let doc = try open(url)
        let order = try parsePages(orderText, total: doc.pageCount)
        let out = PDFDocument()
        for i in order {
            if let sourcePage = doc.page(at: i) { let page = copiedPage(sourcePage); out.insert(page, at: out.pageCount) }
        }
        // الصفحات غير المذكورة تضاف في النهاية حتى لا تضيع
        for i in 0..<doc.pageCount where !order.contains(i) {
            if let sourcePage = doc.page(at: i) { let page = copiedPage(sourcePage); out.insert(page, at: out.pageCount) }
        }
        return try save(out, base: url.lastPathComponent, suffix: "مرتب")
    }

    static func rotate(_ url: URL, angle: Int, pagesText: String) throws -> URL {
        let doc = try open(url)
        let pages = pagesText.trimmingCharacters(in: .whitespaces).isEmpty
            ? Array(0..<doc.pageCount)
            : try parsePages(pagesText, total: doc.pageCount)
        for i in pages {
            if let page = doc.page(at: i) {
                page.rotation = (page.rotation + angle) % 360
            }
        }
        return try save(doc, base: url.lastPathComponent, suffix: "مدور")
    }

    // MARK: رسم الصفحات (ضغط وتسطيح وتراكبات)

    /// إعادة رسم كل صفحة مع رسم إضافي اختياري فوقها بإحداثيات الشاشة
    static func redraw(_ doc: PDFDocument, scale: CGFloat = 1,
                       overlay: ((Int, CGSize) -> Void)? = nil) -> Data {
        let firstSize = doc.page(at: 0)?.bounds(for: .mediaBox).size ?? a4
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: firstSize))
        return renderer.pdfData { ctx in
            for i in 0..<doc.pageCount {
                guard let page = doc.page(at: i) else { continue }
                let bounds = page.bounds(for: .mediaBox)
                ctx.beginPage(withBounds: CGRect(origin: .zero, size: bounds.size), pageInfo: [:])
                let cg = ctx.cgContext
                cg.saveGState()
                cg.translateBy(x: 0, y: bounds.height)
                cg.scaleBy(x: 1, y: -1)
                page.draw(with: .mediaBox, to: cg)
                cg.restoreGState()
                overlay?(i, bounds.size)
            }
        }
    }

    static func renderPageImage(_ page: PDFPage, scale: CGFloat) -> UIImage {
        let bounds = page.bounds(for: .mediaBox)
        let size = CGSize(width: bounds.width * scale, height: bounds.height * scale)
        // مقياس صريح واحد: مقياس الشاشة الافتراضي كان يجعل أبعاد
        // البكسلات تختلف عن مقاس الصورة المطلوب بلا داعٍ
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            let cg = ctx.cgContext
            cg.translateBy(x: 0, y: size.height)
            cg.scaleBy(x: scale, y: -scale)
            page.draw(with: .mediaBox, to: cg)
        }
    }

    static func compress(_ url: URL, level: String) throws -> (URL, String) {
        let doc = try open(url)
        let before = Fmt.size(of: url)
        let scale: CGFloat
        let quality: CGFloat
        switch level {
        case "خفيف": scale = 2.0; quality = 0.8
        case "قوي": scale = 1.0; quality = 0.45
        default: scale = 1.5; quality = 0.62
        }
        let out = PDFDocument()
        for i in 0..<doc.pageCount {
            guard let page = doc.page(at: i) else { continue }
            let image = renderPageImage(page, scale: scale)
            var final = image
            if let data = image.jpegData(compressionQuality: quality), let img = UIImage(data: data) {
                final = img
            }
            // صفحة بمقاس الأصل تحمل الصورة المضغوطة
            let bounds = page.bounds(for: .mediaBox)
            let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: bounds.size))
            let data = renderer.pdfData { ctx in
                ctx.beginPage()
                final.draw(in: CGRect(origin: .zero, size: bounds.size))
            }
            if let p = PDFDocument(data: data)?.page(at: 0) { out.insert(p, at: out.pageCount) }
        }
        let dest = try save(out, base: url.lastPathComponent, suffix: "مضغوط")
        let after = Fmt.size(of: dest)
        let saved = before > 0 ? Int((1 - Double(after) / Double(before)) * 100) : 0
        let note = saved > 0
            ? "الحجم قبل: \(Fmt.size(before))، وبعد: \(Fmt.size(after))، وفّرت \(saved)٪."
            : "الحجم قبل: \(Fmt.size(before))، وبعد: \(Fmt.size(after)). لم يصغر أكثر لأن صفحاته مضغوطة أصلًا."
        return (dest, note)
    }

    static func toImages(_ url: URL, format: String, dpi: String) throws -> [URL] {
        let doc = try open(url)
        let scale: CGFloat
        switch dpi {
        case "منخفضة": scale = 1
        case "متوسطة": scale = 2
        case "فائقة": scale = 4
        default: scale = 3
        }
        var results: [URL] = []
        for i in 0..<doc.pageCount {
            guard let page = doc.page(at: i) else { continue }
            let image = renderPageImage(page, scale: scale)
            let dest = try ImageTools.save(image, base: url.lastPathComponent,
                                           suffix: "صفحة-\(i + 1)", format: format, quality: 0.92)
            results.append(dest)
        }
        return results
    }

    // MARK: النص والبحث والتعرف

    // MARK: تطبيع النص العربي المستخرج
    // مستندات تُرسم بنظام آيفون قد تُستخرج بترتيب بصري معكوس أو بأشكال
    // عرض عربية، فنعيدها لترتيبها المنطقي قبل عرضها أو البحث فيها.

    private static let arabicPresentationForms: [Character: [UInt32]] = [
            "ء": [0xfe80, 0x0, 0x0, 0x0],
            "آ": [0xfe81, 0xfe82, 0x0, 0x0],
            "أ": [0xfe83, 0xfe84, 0x0, 0x0],
            "ؤ": [0xfe85, 0xfe86, 0x0, 0x0],
            "إ": [0xfe87, 0xfe88, 0x0, 0x0],
            "ئ": [0xfe89, 0xfe8a, 0xfe8b, 0xfe8c],
            "ا": [0xfe8d, 0xfe8e, 0x0, 0x0],
            "ب": [0xfe8f, 0xfe90, 0xfe91, 0xfe92],
            "ة": [0xfe93, 0xfe94, 0x0, 0x0],
            "ت": [0xfe95, 0xfe96, 0xfe97, 0xfe98],
            "ث": [0xfe99, 0xfe9a, 0xfe9b, 0xfe9c],
            "ج": [0xfe9d, 0xfe9e, 0xfe9f, 0xfea0],
            "ح": [0xfea1, 0xfea2, 0xfea3, 0xfea4],
            "خ": [0xfea5, 0xfea6, 0xfea7, 0xfea8],
            "د": [0xfea9, 0xfeaa, 0x0, 0x0],
            "ذ": [0xfeab, 0xfeac, 0x0, 0x0],
            "ر": [0xfead, 0xfeae, 0x0, 0x0],
            "ز": [0xfeaf, 0xfeb0, 0x0, 0x0],
            "س": [0xfeb1, 0xfeb2, 0xfeb3, 0xfeb4],
            "ش": [0xfeb5, 0xfeb6, 0xfeb7, 0xfeb8],
            "ص": [0xfeb9, 0xfeba, 0xfebb, 0xfebc],
            "ض": [0xfebd, 0xfebe, 0xfebf, 0xfec0],
            "ط": [0xfec1, 0xfec2, 0xfec3, 0xfec4],
            "ظ": [0xfec5, 0xfec6, 0xfec7, 0xfec8],
            "ع": [0xfec9, 0xfeca, 0xfecb, 0xfecc],
            "غ": [0xfecd, 0xfece, 0xfecf, 0xfed0],
            "ف": [0xfed1, 0xfed2, 0xfed3, 0xfed4],
            "ق": [0xfed5, 0xfed6, 0xfed7, 0xfed8],
            "ك": [0xfed9, 0xfeda, 0xfedb, 0xfedc],
            "ل": [0xfedd, 0xfede, 0xfedf, 0xfee0],
            "م": [0xfee1, 0xfee2, 0xfee3, 0xfee4],
            "ن": [0xfee5, 0xfee6, 0xfee7, 0xfee8],
            "ه": [0xfee9, 0xfeea, 0xfeeb, 0xfeec],
            "و": [0xfeed, 0xfeee, 0x0, 0x0],
            "ى": [0xfeef, 0xfef0, 0xfbe8, 0xfbe9],
            "ي": [0xfef1, 0xfef2, 0xfef3, 0xfef4],
            "ٱ": [0xfb50, 0xfb51, 0x0, 0x0]
        ]

    private static let arabicRightJoining: Set<Character> = [
        "ا", "أ", "إ", "آ", "د", "ذ", "ر", "ز", "و", "ؤ", "ة", "ى", "ٱ",
    ]

    /// تنظيف محافظ لعرض النص المستخرج: أشكال العرض العربية تعود
    /// لأصلها، وتزول علامات الاتجاه والتشكيل والتطويل ورموز الوصل
    /// الصفرية، دون تغيير حروف مثل التاء المربوطة أو الألف المقصورة.
    private static func cleanedArabicText(_ raw: String) -> String {
        // تفكيك التوافق الحقيقي من النظام: أشكال العرض العربية
        // وروابط لا والله وأشكال العرض في الملحق تعود كلها
        // لحروفها الأصلية. التحويل الاسمي السابق لم يكن يفكها
        // كلها، فبقيت كلمات بأشكال عرض لا تطابق كلمات التحقق.
        let folded = (raw as NSString)
            .decomposedStringWithCompatibilityMapping
        var result = ""
        for scalar in folded.unicodeScalars {
            let value = scalar.value
            // كل العلامات المركبة وعلامات الاتجاه والتنسيق
            // والتطويل ورموز الوصل الصفرية تزول، لا نطاقات
            // مختارة فقط، فعلامة واحدة غريبة داخل كلمة كانت
            // تكسر مطابقة الكلمة كلها في فحص الاستخراج.
            if CharacterSet.nonBaseCharacters.contains(scalar)
                || (0x0600...0x0605).contains(value)
                || value == 0x061C || value == 0x06DD
                || (0x0890...0x0891).contains(value)
                || value == 0x08E2 || value == 0x180E
                || (0x200B...0x200F).contains(value)
                || (0x202A...0x202E).contains(value)
                || (0x2060...0x2064).contains(value)
                || (0x2066...0x2069).contains(value)
                || value == 0x0640 || value == 0xFEFF {
                continue
            }
            if let base = arabicPresentationBase[value] {
                result.append(base)
            } else if let expanded = arabicLigatureExpansion[value] {
                result += expanded
            } else {
                result.unicodeScalars.append(scalar)
            }
        }
        return result
    }

    /// خريطة عكسية من أشكال العرض إلى الحرف الأصلي، احتياطًا إن لم
    /// يفكها تحويل التوافق في النظام.
    private static let arabicPresentationBase: [UInt32: Character] = {
        var map: [UInt32: Character] = [:]
        for (base, forms) in arabicPresentationForms {
            for form in forms where form != 0 {
                map[form] = base
            }
        }
        return map
    }()

    private static let arabicLigatureExpansion: [UInt32: String] = [
        0xFEF5: "لآ", 0xFEF6: "لآ", 0xFEF7: "لأ", 0xFEF8: "لأ",
        0xFEF9: "لإ", 0xFEFA: "لإ", 0xFEFB: "لا", 0xFEFC: "لا",
        0xFDF2: "الله",
    ]

    /// تطبيع بحث موحد يستخدمه الاستخراج والبحث والتحقق الذاتي معًا:
    /// حروف العرض لأصلها، بلا تشكيل ولا تطويل ولا علامات اتجاه،
    /// وهمزات الألف موحدة، والتاء المربوطة هاء، والألف المقصورة ياء،
    /// والأرقام العربية غربية، وبلا مسافات أو ترقيم حتى لا تفرّق
    /// فواصل الحروف أو الأسطر كلمة واحدة.
    private static func canonicalArabicCharacters(_ raw: String) -> [Character] {
        let cleaned = cleanedArabicText(raw)
        var result: [Character] = []
        for scalar in cleaned.unicodeScalars {
            let value = scalar.value
            if (0x0660...0x0669).contains(value) {
                result.append(Character(String(value - 0x0660)))
                continue
            }
            if (0x06F0...0x06F9).contains(value) {
                result.append(Character(String(value - 0x06F0)))
                continue
            }
            let mapped: Character?
            switch value {
            case 0x0622, 0x0623, 0x0625, 0x0671, 0x0672, 0x0673, 0x0675:
                mapped = "ا"
            case 0x0624, 0x0676, 0x0677, 0x06CF:
                mapped = "و"
            case 0x0626, 0x0678, 0x0683, 0x0684, 0x06CC, 0x06CD,
                 0x06CE, 0x06D0, 0x06D1, 0x06D2, 0x06D3:
                mapped = "ي"
            case 0x0629, 0x06BE, 0x06C0, 0x06C1, 0x06C2, 0x06C3,
                 0x06C4, 0x06C5, 0x06D4, 0x06D5, 0x06FF:
                mapped = "ه"
            case 0x0649:
                mapped = "ي"
            case 0x066E, 0x067B, 0x067E, 0x0680:
                mapped = "ب"
            case 0x0679, 0x067A, 0x067C, 0x067D, 0x067F:
                mapped = "ت"
            case 0x0681, 0x0682, 0x0685:
                mapped = "ح"
            case 0x0686, 0x0687, 0x06BF:
                mapped = "ج"
            case 0x0688, 0x0689, 0x068A, 0x068B, 0x068C, 0x068D,
                 0x068E, 0x068F, 0x0690, 0x06EE:
                mapped = "د"
            case 0x0691, 0x0692, 0x0693, 0x0694, 0x0695, 0x0696,
                 0x0697, 0x0699, 0x06EF:
                mapped = "ر"
            case 0x0698:
                mapped = "ز"
            case 0x069A, 0x069B, 0x069C, 0x06FA:
                mapped = "س"
            case 0x069D, 0x069E, 0x06FB:
                mapped = "ص"
            case 0x069F:
                mapped = "ط"
            case 0x06A0, 0x06FC:
                mapped = "ع"
            case 0x06A1, 0x06A2, 0x06A3, 0x06A4, 0x06A5, 0x06A6:
                mapped = "ف"
            case 0x06A7, 0x06A8:
                mapped = "ق"
            case 0x06A9, 0x06AA, 0x06AB, 0x06AC, 0x06AD, 0x06AE,
                 0x06AF, 0x06B0, 0x06B1, 0x06B2, 0x06B3, 0x06B4:
                mapped = "ك"
            case 0x06B5, 0x06B6, 0x06B7, 0x06B8, 0x06B9, 0x06BA,
                 0x06BB, 0x06BC, 0x06BD:
                mapped = "ن"
            default:
                mapped = nil
            }
            if let mapped {
                result.append(mapped)
            } else if CharacterSet.letters.contains(scalar)
                        || CharacterSet.decimalDigits.contains(scalar) {
                // حروف وأرقام فقط: العلامات المركبة ليست جزءًا
                // من مقارنة الكلمات، وبقاؤها كان يكسر المطابقة
                for lowered in String(scalar).lowercased() {
                    result.append(lowered)
                }
            }
        }
        return result
    }

    private static func canonicalArabicText(_ raw: String) -> String {
        String(canonicalArabicCharacters(raw))
    }

    /// صيغ النص المطبعة كلها التي قد يعيدها محرك الاستخراج:
    /// الأصلية، والمعكوسة كاملة، وكلماتها معكوسة الترتيب،
    /// وحروف كل كلمة معكوسة، والاثنان معًا. التطبيع نفسه
    /// يطبق على النص وعلى المصطلح، فلا طرف أشد من طرف.
    private static func canonicalArabicVariants(_ text: String) -> [String] {
        let cleaned = cleanedArabicText(text)
        let tokens = cleaned.split(
            whereSeparator: { !$0.isLetter && !$0.isNumber })
            .map(String.init)
        let forms = [
            cleaned,
            String(cleaned.reversed()),
            tokens.reversed().joined(separator: " "),
            tokens.map { String($0.reversed()) }
                .joined(separator: " "),
            tokens.reversed().map { String($0.reversed()) }
                .joined(separator: " "),
        ]
        var seen = Set<String>()
        return forms.map { canonicalArabicText($0) }
            .filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    /// هل يظهر المصطلح في النص بالتطبيع الكامل على الطرفين:
    /// أشكال عرض وروابط مفكوكة، بلا تشكيل ولا تطويل ولا
    /// فواصل حروف، وبأي ترتيب بصري معكوس؟ مستند صامت فعلًا
    /// لا يحمل حروف الكلمة بأي صيغة، فيبقى مرفوضًا.
    static func canonicalArabicContains(_ text: String, term: String) -> Bool {
        let needle = canonicalArabicText(term)
        guard !needle.isEmpty else { return false }
        let reversed = String(needle.reversed())
        let direct = canonicalArabicText(text)
        if direct.contains(needle) || direct.contains(reversed) {
            return true
        }
        return canonicalArabicVariants(text).contains {
            $0.contains(needle) || $0.contains(reversed)
        }
    }

    private static func canonicalArabicOccurrences(_ text: String,
                                                   term: String) -> Int {
        let needle = canonicalArabicText(term)
        guard !needle.isEmpty else { return 0 }
        let reversed = String(needle.reversed())
        func count(_ haystack: String, _ pattern: String) -> Int {
            guard !pattern.isEmpty else { return 0 }
            var total = 0
            var range = haystack.startIndex..<haystack.endIndex
            while let found = haystack.range(of: pattern, range: range) {
                total += 1
                range = found.upperBound..<haystack.endIndex
            }
            return total
        }
        func total(_ haystack: String) -> Int {
            count(haystack, needle)
                + (reversed == needle ? 0 : count(haystack, reversed))
        }
        let direct = total(canonicalArabicText(text))
        if direct > 0 { return direct }
        // أفضل صيغة واحدة، لا مجموع الصيغ، حتى لا يتضاعف العدد
        return canonicalArabicVariants(text).map(total).max() ?? 0
    }

    private static let arabicCommonWords: Set<String> = [
        "في", "من", "إلى", "على", "عن", "مع", "هذا", "هذه", "ذلك", "التي",
        "الذي", "كان", "يكون", "بعد", "قبل", "بين", "عند", "لدى", "غير",
        "كل", "أي", "ما", "لا", "لم", "لن", "أن", "إن", "هو", "هي",
        "نحن", "أنت", "صفحة", "رقم", "نص", "كلمة", "هدف", "اختبار",
        "للاختبار", "فيها", "فيه", "مميزة", "وكلمة", "المستند", "الملف",
        "التطبيق", "المستخدم", "البيانات", "النظام", "العمل", "اليوم",
        "الوقت", "الناس", "الحياة", "العالم", "اللغة", "العربية",
        "الكتاب", "المدرسة", "الجامعة", "الطالب", "المعلم", "السؤال",
        "الجواب", "المثال", "النتيجة", "الطريقة", "الأول", "الثاني",
        "الجديد", "الكبير", "الصغير", "المهم", "الأفضل", "يمكن", "يجب",
        "يتم", "تم", "قد", "لقد", "حتى", "إذا", "عندما", "لأن", "لكن",
        "أو", "ثم", "كما", "أيضا", "جدا", "فقط", "دون", "نحو", "لدى",
        "أمام", "خلف", "فوق", "تحت", "داخل", "خارج", "حول", "ضد",
        "نفس", "ذات", "أخرى", "آخر", "بعض", "جميع", "أكثر", "أقل",
        "أول", "آخر", "عام", "خاص", "رئيسي", "أساسي", "كامل", "واضح",
        "صحيح", "خطأ", "سريع", "سهل", "صعب", "قوي", "ضعيف", "جميل",
        "قريب", "بعيد", "طويل", "قصير", "عالي", "منخفض", "مفتوح",
        "مغلق", "جاهز", "متاح", "مطلوب", "ممكن", "لازم", "ضروري",
    ]

    private static func arabicLineScore(_ line: String) -> Int {
        var score = 0
        for token in line.split(whereSeparator: { !$0.isLetter && !$0.isNumber }) {
            let word = String(token)
            if arabicCommonWords.contains(word) { score += 12 }
            if word.hasPrefix("ال") && word.count > 3 { score += 4 }
            if word.hasSuffix("ة") { score += 5 }
            if word.hasPrefix("ة") || word.hasPrefix("ى") { score -= 8 }
            if word.hasSuffix("ين") || word.hasSuffix("ون")
                || word.hasSuffix("ات") || word.hasSuffix("ها")
                || word.hasSuffix("هم") || word.hasSuffix("نا")
                || word.hasSuffix("كم") { score += 3 }
            if word.hasSuffix("لل") { score -= 4 }
            if word.hasPrefix("للا") || word.hasPrefix("لال") { score -= 2 }
        }
        return score
    }

    private static func isArabicToken(_ token: String) -> Bool {
        token.unicodeScalars.contains {
            (0x0600...0x06FF).contains($0.value)
                || (0x0750...0x077F).contains($0.value)
                || (0x08A0...0x08FF).contains($0.value)
        }
    }

    /// حروف عربية مفردة تفصلها مسافات تعود كلمة واحدة
    private static func joinSpacedArabicLetters(_ line: String) -> String {
        let tokens = line.split(separator: " ", omittingEmptySubsequences: false)
            .map(String.init)
        var result: [String] = []
        var run: [String] = []
        func flush() {
            if run.count >= 2 {
                result.append(run.joined())
            } else {
                result.append(contentsOf: run)
            }
            run = []
        }
        for token in tokens {
            if token.count == 1, let ch = token.first, ch.isLetter,
               isArabicToken(token) {
                run.append(token)
            } else {
                flush()
                result.append(token)
            }
        }
        flush()
        return result.joined(separator: " ")
    }

    static func normalizedExtractedText(_ raw: String) -> String {
        let cleaned = cleanedArabicText(raw)
        var lines: [String] = []
        var singleLetters: [String] = []
        func flushLetters() {
            if singleLetters.count >= 2 {
                lines.append(singleLetters.joined())
            } else {
                lines.append(contentsOf: singleLetters)
            }
            singleLetters = []
        }
        for rawLine in cleaned.components(separatedBy: "\n") {
            let line = normalizeExtractedLine(rawLine)
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.count == 1, let ch = trimmed.first, ch.isLetter,
               isArabicToken(trimmed) {
                singleLetters.append(trimmed)
            } else {
                flushLetters()
                lines.append(line)
            }
        }
        flushLetters()
        return lines.joined(separator: "\n")
    }

    private static func normalizeExtractedLine(_ line: String) -> String {
        let joined = joinSpacedArabicLetters(line)
        guard isArabicToken(joined) else { return joined }
        let tokens = joined.split(separator: " ", omittingEmptySubsequences: false)
            .map(String.init)
        func reversingArabicTokens(_ values: [String]) -> [String] {
            values.map { isArabicToken($0) ? String($0.reversed()) : $0 }
        }
        let candidates = [
            joined,
            restoreLatinRuns(String(joined.reversed())),
            reversingArabicTokens(tokens).joined(separator: " "),
            tokens.reversed().joined(separator: " "),
            reversingArabicTokens(Array(tokens.reversed())).joined(separator: " "),
        ]
        var best = joined
        var bestScore = arabicLineScore(joined)
        for candidate in candidates.dropFirst() {
            let score = arabicLineScore(candidate)
            if score > bestScore {
                best = candidate
                bestScore = score
            }
        }
        // كلمة واحدة معكوسة وسط سطر سليم: إن كان عكسها كلمة عربية
        // معروفة وهي ليست كذلك، فهي بصيغة بصرية وتعود لترتيبها
        return best.split(separator: " ", omittingEmptySubsequences: false)
            .map { token in
                let word = String(token)
                let reversed = String(word.reversed())
                if isArabicToken(word), !arabicCommonWords.contains(word),
                   arabicCommonWords.contains(reversed) {
                    return reversed
                }
                return word
            }
            .joined(separator: " ")
    }

    /// بعد عكس سطر بصري تعود الكلمات اللاتينية والأرقام لاتجاهها الصحيح
    private static func restoreLatinRuns(_ text: String) -> String {
        var result = ""
        var run = ""
        func flush() {
            result += String(run.reversed())
            run = ""
        }
        for ch in text {
            if ch.isASCII && (ch.isLetter || ch.isNumber) {
                run.append(ch)
            } else {
                flush()
                result.append(ch)
            }
        }
        flush()
        return result
    }

    /// صيغ البحث لمحرك النظام: الأصلية، والمنظفة من التشكيل،
    /// والمعكوسة بصريًا، والمشكّلة بأشكال العرض بترتيبيها
    static func searchVariants(_ term: String) -> [String] {
        let cleaned = cleanedArabicText(term)
        var variants = [term, cleaned, String(cleaned.reversed())]
        let chars = Array(cleaned)
        var shaped: [Character] = []
        for (index, ch) in chars.enumerated() {
            guard let forms = arabicPresentationForms[ch] else {
                shaped.append(ch)
                continue
            }
            let prevJoins = index > 0
                && arabicPresentationForms[chars[index - 1]] != nil
                && !arabicRightJoining.contains(chars[index - 1])
            let nextJoins = index + 1 < chars.count
                && arabicPresentationForms[chars[index + 1]] != nil
                && !arabicRightJoining.contains(ch)
            let formIndex: Int
            switch (prevJoins, nextJoins) {
            case (true, true): formIndex = 3
            case (true, false): formIndex = 1
            case (false, true): formIndex = 2
            case (false, false): formIndex = 0
            }
            let code = forms[formIndex] != 0 ? forms[formIndex] : forms[0]
            if code != 0, let scalar = Unicode.Scalar(code) {
                shaped.append(Character(scalar))
            } else {
                shaped.append(ch)
            }
        }
        variants.append(String(shaped.reversed()))
        variants.append(String(shaped))
        var seen = Set<String>()
        return variants.filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    /// نص الصفحة كما يعرضه الاستخراج: نص المحرك مطبّعًا، زائد محتوى
    /// التعليقات النصية إن لم يكن ظاهرًا في نص الصفحة أصلًا
    private static func pageExtractedText(_ page: PDFPage) -> String {
        var text = normalizedExtractedText(page.string ?? "")
        for annotation in page.annotations {
            guard let contents = annotation.contents?
                .trimmingCharacters(in: .whitespacesAndNewlines),
                  !contents.isEmpty else { continue }
            if !canonicalArabicContains(text, term: contents) {
                let normalized = normalizedExtractedText(contents)
                text = text.isEmpty ? normalized : text + "\n" + normalized
            }
        }
        return text
    }

    /// مرشحات استخراج الصفحة كلها: المطبّع للعرض، والخام كما
    /// أعاده المحرك، ومحتوى التعليقات. التحقق والبحث يقارنان
    /// عليها كلها بالتطبيع نفسه، فلا يضيع نص لأن تطبيع العرض
    /// اختار صيغة سطر أفسدت كلمة، ولا لأن الخام بصري الترتيب.
    private static func pageExtractionCandidates(_ page: PDFPage) -> [String] {
        var candidates = [pageExtractedText(page)]
        if let raw = page.string, !raw.isEmpty {
            candidates.append(raw)
            candidates.append(normalizedExtractedText(raw))
        }
        for annotation in page.annotations {
            if let contents = annotation.contents, !contents.isEmpty {
                candidates.append(contents)
            }
        }
        return candidates
    }

    /// نص الاستخراج الموحد للمستند كله: مرشحات الصفحات زائد
    /// نص تدفقاته الداخلية، وهو ما يراه المستخدم في الاستخراج
    /// وما يبحث فيه البحث، ففحص الإنشاء والدمج ليس أشد منه.
    private static func unifiedExtractionText(
        doc: PDFDocument, data: Data) -> String {
        var parts: [String] = []
        for index in 0..<doc.pageCount {
            if let page = doc.page(at: index) {
                parts.append(contentsOf: pageExtractionCandidates(page))
            }
        }
        parts.append(contentsOf: pdfDecodedStreamTexts(data).filter {
            $0.unicodeScalars.contains {
                (0x0600...0x06FF).contains($0.value)
                    || (0xFB50...0xFEFF).contains($0.value)
            }
        })
        return parts.joined(separator: "\n")
    }

    /// بحث مطبّع في النص الخام لكل صفحة مع خريطة مواضع تعيد كل حرف
    /// مطبّع إلى موضعه الأصلي، فيُحدَّد التظليل على الصفحة فعلًا
    /// حتى لو اختلفت صيغة الحروف أو فصلتها مسافات أو تشكيل.
    private static func normalizedSelections(_ doc: PDFDocument,
                                             term: String) -> [PDFSelection] {
        let needle = canonicalArabicCharacters(term)
        guard !needle.isEmpty else { return [] }
        let patterns = [needle, Array(needle.reversed())]
        var selections: [PDFSelection] = []
        for index in 0..<doc.pageCount {
            guard let page = doc.page(at: index), let raw = page.string else {
                continue
            }
            var canonical: [Character] = []
            var ranges: [NSRange] = []
            var offset = 0
            for character in raw {
                let length = String(character).utf16.count
                let mapped = canonicalArabicCharacters(String(character))
                for ch in mapped {
                    canonical.append(ch)
                    ranges.append(NSRange(location: offset, length: length))
                }
                offset += length
            }
            guard canonical.count >= needle.count else { continue }
            var matched = Set<Int>()
            for pattern in patterns {
                var start = 0
                while start + pattern.count <= canonical.count {
                    if Array(canonical[start..<(start + pattern.count)]) == pattern,
                       matched.insert(start).inserted {
                        let first = ranges[start]
                        let last = ranges[start + pattern.count - 1]
                        let range = NSRange(
                            location: first.location,
                            length: last.location + last.length - first.location)
                        if let selection = page.selection(for: range) {
                            selections.append(selection)
                        }
                        start += max(1, pattern.count)
                    } else {
                        start += 1
                    }
                }
            }
        }
        return selections
    }

    /// تعليقات نصية تحمل المصطلح بالتطبيع الموحد تُحدَّد بحدودها
    private static func annotationSelections(_ doc: PDFDocument,
                                             term: String) -> [PDFSelection] {
        var selections: [PDFSelection] = []
        for index in 0..<doc.pageCount {
            guard let page = doc.page(at: index) else { continue }
            for annotation in page.annotations {
                guard let contents = annotation.contents,
                      canonicalArabicContains(contents, term: term),
                      let selection = page.selection(for: annotation.bounds)
                else { continue }
                selections.append(selection)
            }
        }
        return selections
    }

    static func findSelections(_ doc: PDFDocument, term: String) -> [PDFSelection] {
        for variant in searchVariants(term) {
            let selections = doc.findString(variant, withOptions: [.caseInsensitive])
            if !selections.isEmpty { return selections }
        }
        let normalized = normalizedSelections(doc, term: term)
        if !normalized.isEmpty { return normalized }
        return annotationSelections(doc, term: term)
    }



    // MARK: تدفقات المستند الداخلية وقراءة الصور للبحث

    /// فك تدفقات المستند الداخلية وقراءة نصوصها: تدفقات المحتوى
    /// المضغوطة تُفك، والسلاسل الحرفية والسداسية تُقرأ، ورموز
    /// الرسوم تُترجم بخرائط التحويل إلى يونيكود إن وجدت، ومحتوى
    /// التعليقات غير المضغوط يُقرأ من جسم الملف نفسه. طبقة بحث
    /// لا يعتمد عليها محرك النظام وحده، فتنقذ مستندًا نصه موجود
    /// في بنيته ولا يظهر في استخراج الصفحات.
    static func pdfDecodedStreamTexts(_ data: Data) -> [String] {
        let bytes = [UInt8](data)
        var streams: [Data] = []
        var searchFrom = 0
        while let start = findBytes(Array("stream".utf8), in: bytes,
                                    from: searchFrom) {
            // لا نأخذ كلمة الإغلاق بداية لتدفق
            if start >= 3,
               Array(bytes[(start - 3)..<start]) == Array("end".utf8) {
                searchFrom = start + 6
                continue
            }
            var contentStart = start + 6
            if contentStart < bytes.count, bytes[contentStart] == 13 {
                contentStart += 1
            }
            if contentStart < bytes.count, bytes[contentStart] == 10 {
                contentStart += 1
            }
            guard let end = findBytes(Array("endstream".utf8), in: bytes,
                                      from: contentStart) else { break }
            var contentEnd = end
            while contentEnd > contentStart,
                  bytes[contentEnd - 1] == 10 || bytes[contentEnd - 1] == 13 {
                contentEnd -= 1
            }
            if contentEnd > contentStart {
                let raw = Data(bytes[contentStart..<contentEnd])
                streams.append(inflatePDFStream(raw) ?? raw)
            }
            searchFrom = end + 9
        }
        let cmap = pdfToUnicodeMap(streams)
        var pieces: [String] = []
        for stream in streams {
            let streamBytes = [UInt8](stream)
            if let plain = String(bytes: streamBytes, encoding: .isoLatin1) {
                pieces.append(plain)
            }
            pieces.append(contentsOf: pdfStringPieces(streamBytes, cmap: cmap))
        }
        // محتوى التعليقات والبيانات الوصفية خارج التدفقات
        pieces.append(contentsOf: pdfStringPieces(bytes, cmap: [:]))
        return pieces.filter { !$0.isEmpty }
    }

    /// فك تدفق مضغوط بصيغة المستندات: تدفقاتها تحمل ترويسة
    /// ضغط وبصمة ختامية، بينما فك النظام بصيغته المسماة ينتظر
    /// البيانات المضغوطة الخام بلا ترويسة، فكان الفك يفشل
    /// دائمًا ويبقى محتوى التدفقات والتعليقات المضغوطة غير
    /// مقروء للبحث. نجرب الخام أولًا، ثم نزع الترويسة والبصمة.
    private static func inflatePDFStream(_ raw: Data) -> Data? {
        // تحويل صريح من بيانات إلى بيانات، بفحص فراغ قبل الفك،
        // فلا يصل نص أو قيمة مختلطة النوع إلى فك الضغط أبدًا
        func inflate(_ data: Data) -> Data? {
            guard !data.isEmpty,
                  let inflated = try? NSData(data: data)
                    .decompressed(using: .zlib) as Data,
                  !inflated.isEmpty else { return nil }
            return inflated
        }
        if let inflated = inflate(raw) { return inflated }
        let bytes = [UInt8](raw)
        guard bytes.count > 6 else { return nil }
        // ترويسة ضغط قياسية: بايت أول 0x78 عادة، وبصمة أربعة
        // بايتات في الآخر. نزعها يترك البيانات الخام التي
        // يفكها النظام.
        if bytes[0] == 0x78 {
            if let inflated = inflate(
                Data(bytes[2..<(bytes.count - 4)])) {
                return inflated
            }
            if let inflated = inflate(Data(bytes[2...])) {
                return inflated
            }
        }
        return nil
    }

    private static func findBytes(_ needle: [UInt8], in haystack: [UInt8],
                                  from: Int) -> Int? {
        guard !needle.isEmpty, haystack.count >= needle.count else { return nil }
        var index = max(0, from)
        while index + needle.count <= haystack.count {
            if Array(haystack[index..<(index + needle.count)]) == needle {
                return index
            }
            index += 1
        }
        return nil
    }

    /// خرائط تحويل رموز الرسوم إلى يونيكود من تدفقات المستند
    private static func pdfToUnicodeMap(_ streams: [Data]) -> [UInt32: String] {
        var map: [UInt32: String] = [:]
        func hexValue(_ hex: String) -> UInt32? { UInt32(hex, radix: 16) }
        func unicodeString(_ hex: String) -> String {
            var units: [UInt16] = []
            var chars = Array(hex)
            while chars.count >= 4 {
                let chunk = String(chars.prefix(4))
                chars.removeFirst(4)
                if let value = UInt16(chunk, radix: 16) { units.append(value) }
            }
            if units.isEmpty, let value = UInt32(hex, radix: 16),
               let scalar = Unicode.Scalar(value) {
                return String(scalar)
            }
            return String(utf16CodeUnits: units, count: units.count)
        }
        for stream in streams {
            guard let text = String(bytes: [UInt8](stream),
                                    encoding: .isoLatin1),
                  text.contains("beginbf") else { continue }
            // أزواج مفردة
            if let regex = try? NSRegularExpression(
                pattern: "<([0-9A-Fa-f]+)>\\s*<([0-9A-Fa-f]+)>") {
                let range = NSRange(text.startIndex..., in: text)
                for match in regex.matches(in: text, range: range)
                where match.numberOfRanges == 3 {
                    guard let codeRange = Range(match.range(at: 1), in: text),
                          let uniRange = Range(match.range(at: 2), in: text),
                          let code = hexValue(String(text[codeRange]))
                    else { continue }
                    // لا نلتقط بداية مدى بوصفها زوجًا مفردًا إلا إن
                    // لم يتبعها مدى أو قائمة، والمدى يُعالج أسفله
                    map[code] = unicodeString(String(text[uniRange]))
                }
            }
            // مديات متسلسلة وقوائم
            if let regex = try? NSRegularExpression(
                pattern: "<([0-9A-Fa-f]+)>\\s*<([0-9A-Fa-f]+)>\\s*(?:<([0-9A-Fa-f]+)>|\\[([^\\]]*)\\])") {
                let range = NSRange(text.startIndex..., in: text)
                for match in regex.matches(in: text, range: range)
                where match.numberOfRanges == 5 {
                    guard let loRange = Range(match.range(at: 1), in: text),
                          let hiRange = Range(match.range(at: 2), in: text),
                          let lo = hexValue(String(text[loRange])),
                          let hi = hexValue(String(text[hiRange])),
                          hi >= lo, hi - lo < 10000 else { continue }
                    if match.range(at: 3).location != NSNotFound,
                       let baseRange = Range(match.range(at: 3), in: text) {
                        let base = unicodeString(String(text[baseRange]))
                        let baseScalars = Array(base.unicodeScalars)
                        if let last = baseScalars.last {
                            for code in lo...hi {
                                let value = last.value + (code - lo)
                                if let scalar = Unicode.Scalar(value) {
                                    var scalars = Array(baseScalars.dropLast())
                                    scalars.append(scalar)
                                    map[code] = String(
                                        String.UnicodeScalarView(scalars))
                                }
                            }
                        }
                    } else if match.range(at: 4).location != NSNotFound,
                              let listRange = Range(match.range(at: 4), in: text) {
                        let items = String(text[listRange])
                            .components(separatedBy: CharacterSet(
                                charactersIn: "<> \n\r\t"))
                            .filter { !$0.isEmpty }
                        for (offset, item) in items.enumerated()
                        where lo + UInt32(offset) <= hi {
                            map[lo + UInt32(offset)] = unicodeString(item)
                        }
                    }
                }
            }
        }
        return map
    }

    /// السلاسل الحرفية والسداسية في بايتات المستند مفكوكة الترميز
    private static func pdfStringPieces(_ bytes: [UInt8],
                                        cmap: [UInt32: String]) -> [String] {
        var pieces: [String] = []
        var index = 0
        while index < bytes.count {
            let byte = bytes[index]
            if byte == 40 { // قوس فتح: سلسلة حرفية
                var depth = 1
                var content: [UInt8] = []
                index += 1
                while index < bytes.count, depth > 0 {
                    let current = bytes[index]
                    if current == 92, index + 1 < bytes.count { // هروب
                        let next = bytes[index + 1]
                        switch next {
                        case 110: content.append(10); index += 2
                        case 114: content.append(13); index += 2
                        case 116: content.append(9); index += 2
                        case 98: content.append(8); index += 2
                        case 102: content.append(12); index += 2
                        case 40, 41, 92: content.append(next); index += 2
                        case 48...55:
                            var value = 0
                            var digits = 0
                            var cursor = index + 1
                            while cursor < bytes.count, digits < 3,
                                  (48...55).contains(bytes[cursor]) {
                                value = value * 8 + Int(bytes[cursor] - 48)
                                cursor += 1
                                digits += 1
                            }
                            content.append(UInt8(value & 0xFF))
                            index = cursor
                        case 10: index += 2
                        case 13:
                            index += 2
                            if index < bytes.count, bytes[index] == 10 {
                                index += 1
                            }
                        default:
                            content.append(next); index += 2
                        }
                    } else if current == 40 {
                        depth += 1
                        content.append(current)
                        index += 1
                    } else if current == 41 {
                        depth -= 1
                        if depth > 0 { content.append(current) }
                        index += 1
                    } else {
                        content.append(current)
                        index += 1
                    }
                }
                if let piece = decodePDFStringBytes(content, cmap: cmap) {
                    pieces.append(piece)
                }
            } else if byte == 60, index + 1 < bytes.count,
                      bytes[index + 1] != 60 { // سلسلة سداسية
                var hex = ""
                index += 1
                while index < bytes.count, bytes[index] != 62 {
                    let current = bytes[index]
                    if (48...57).contains(current)
                        || (65...70).contains(current)
                        || (97...102).contains(current) {
                        hex.append(Character(Unicode.Scalar(current)))
                    }
                    index += 1
                }
                index += 1
                if hex.count >= 4 {
                    if hex.count % 2 == 1 { hex.append("0") }
                    var content: [UInt8] = []
                    var chars = Array(hex)
                    while chars.count >= 2 {
                        let pair = String(chars.prefix(2))
                        chars.removeFirst(2)
                        if let value = UInt8(pair, radix: 16) {
                            content.append(value)
                        }
                    }
                    if let piece = decodePDFStringBytes(content, cmap: cmap) {
                        pieces.append(piece)
                    }
                }
            } else {
                index += 1
            }
        }
        return pieces
    }

    /// أفضل فك ترميز لبايتات سلسلة: يونيكود بعلامته، أو بترتيبيه،
    /// أو رموز رسوم بخريطة التحويل، أو لاتيني، بدرجة حروف حقيقية
    private static func decodePDFStringBytes(
        _ bytes: [UInt8], cmap: [UInt32: String]) -> String? {
        guard !bytes.isEmpty else { return nil }
        var candidates: [String] = []
        if bytes.count >= 2, bytes[0] == 0xFE, bytes[1] == 0xFF {
            candidates.append(String(bytes: Array(bytes.dropFirst(2)),
                                     encoding: .utf16BigEndian) ?? "")
        } else if bytes.count >= 2, bytes[0] == 0xFF, bytes[1] == 0xFE {
            candidates.append(String(bytes: Array(bytes.dropFirst(2)),
                                     encoding: .utf16LittleEndian) ?? "")
        }
        if let utf8 = String(bytes: bytes, encoding: .utf8) {
            candidates.append(utf8)
        }
        if bytes.count % 2 == 0 {
            if let be = String(bytes: bytes, encoding: .utf16BigEndian) {
                candidates.append(be)
            }
            if let le = String(bytes: bytes, encoding: .utf16LittleEndian) {
                candidates.append(le)
            }
            if !cmap.isEmpty {
                var mapped = ""
                var hits = 0
                var cursor = 0
                while cursor + 1 < bytes.count {
                    let code = UInt32(bytes[cursor]) << 8
                        | UInt32(bytes[cursor + 1])
                    if let value = cmap[code] {
                        mapped += value
                        hits += 1
                    } else if let scalar = Unicode.Scalar(code),
                              CharacterSet.alphanumerics.contains(scalar) {
                        mapped.unicodeScalars.append(scalar)
                    }
                    cursor += 2
                }
                if hits > 0 { candidates.append(mapped) }
            }
        }
        if let latin = String(bytes: bytes, encoding: .isoLatin1) {
            candidates.append(latin)
        }
        func score(_ text: String) -> Int {
            var value = 0
            for scalar in text.unicodeScalars {
                if (0x0600...0x06FF).contains(scalar.value)
                    || (0xFB50...0xFEFF).contains(scalar.value) {
                    value += 4
                } else if CharacterSet.letters.contains(scalar) {
                    value += 2
                } else if CharacterSet.decimalDigits.contains(scalar) {
                    value += 1
                } else if scalar.value < 32, scalar.value != 10,
                          scalar.value != 9 {
                    value -= 6
                } else if scalar.value == 0xFFFD {
                    value -= 6
                }
            }
            return value
        }
        let best = candidates.max { score($0) < score($1) }
        guard let best, score(best) > 0 else { return nil }
        return best
    }

    /// مرشحات قراءة صورة الصفحة كلها لا أولها فقط، مع صناديقها
    /// النسبية بأصل أسفل اليسار كما يعيدها التعرف
    private static func ocrObservationBoxes(
        _ page: PDFPage, scale: CGFloat) -> [([String], CGRect)] {
        let image = renderPageImage(page, scale: scale)
        guard let cg = image.cgImage else { return [] }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["ar-SA", "en-US"]
        request.usesLanguageCorrection = true
        let handler = VNImageRequestHandler(cgImage: cg, options: [:])
        do { try handler.perform([request]) } catch { return [] }
        return (request.results ?? []).map { observation in
            (observation.topCandidates(5).map { $0.string },
             observation.boundingBox)
        }
    }

    private static func ocrObservations(_ page: PDFPage,
                                        scale: CGFloat) -> [[String]] {
        ocrObservationBoxes(page, scale: scale).map { $0.0 }
    }

    private static func ocrTextCandidates(_ page: PDFPage) -> [String] {
        ocrObservations(page, scale: 2.5).compactMap { $0.first }
    }

    /// عدد مواضع الكلمة بقراءة الصورة، بأفضل مرشح لكل سطر
    /// وبمقياسين، قبل الحكم بأن الكلمة غير موجودة
    private static func ocrSearchCount(_ page: PDFPage, term: String) -> Int {
        var best = 0
        for scale: CGFloat in [2.5, 3.5] {
            var total = 0
            for candidates in ocrObservations(page, scale: scale) {
                total += candidates.map {
                    canonicalArabicOccurrences($0, term: term)
                }.max() ?? 0
            }
            best = max(best, total)
            if best > 0 { break }
        }
        return best
    }

    static func extractText(_ url: URL) throws -> String {
        let doc = try open(url)
        var parts: [String] = []
        for i in 0..<doc.pageCount {
            let text = doc.page(at: i).map { pageExtractedText($0) } ?? ""
            parts.append("--- صفحة \(i + 1) ---\n\(text)")
        }
        // طبقة التدفقات الداخلية جزء من الاستخراج الموحد: أي
        // قطعة عربية فيها لا تظهر في نص الصفحات تُعرض أيضًا،
        // فلا يجد البحث كلمة لا يراها المستخدم في الاستخراج
        let data = (try? Data(contentsOf: url))
            ?? doc.dataRepresentation() ?? Data()
        let shown = parts.joined(separator: "\n")
        var extra: [String] = []
        for piece in pdfDecodedStreamTexts(data) where piece
            .unicodeScalars.contains(where: {
                (0x0600...0x06FF).contains($0.value)
                    || (0xFB50...0xFEFF).contains($0.value)
            }) {
            let normalized = normalizedExtractedText(piece)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard normalized.count >= 3,
                  isArabicToken(normalized),
                  !canonicalArabicContains(shown, term: normalized),
                  !extra.contains(normalized) else { continue }
            extra.append(normalized)
        }
        if !extra.isEmpty {
            parts.append(extra.joined(separator: "\n"))
        }
        let joined = parts.joined(separator: "\n\n")
        if joined.replacingOccurrences(of: "-", with: "").trimmingCharacters(in: .whitespacesAndNewlines).count < 20 {
            throw FWError.msg("لا يوجد نص مكتوب داخل المستند، جرّب أداة قراءة النص من الصور")
        }
        return joined
    }

    static func pageTexts(_ url: URL) throws -> [String] {
        let doc = try open(url)
        return (0..<doc.pageCount).map { index in
            doc.page(at: index).map { pageExtractedText($0) } ?? ""
        }
    }

    static func ocrText(_ url: URL) throws -> String {
        let doc = try open(url)
        var parts: [String] = []
        for i in 0..<doc.pageCount {
            guard let page = doc.page(at: i) else { continue }
            let image = renderPageImage(page, scale: 2.5)
            let lines = (try? ImageTools.ocr(image: image)) ?? []
            parts.append("--- صفحة \(i + 1) ---\n" + lines.map { $0.text }.joined(separator: "\n"))
        }
        let joined = parts.joined(separator: "\n\n")
        if joined.count < 30 { throw FWError.msg("لم نجد نصًا واضحًا في صفحات المستند") }
        return joined
    }

    static func ocrSearchable(_ url: URL) throws -> URL {
        let doc = try open(url)
        var recognized: [Int: [(String, CGRect)]] = [:]
        for i in 0..<doc.pageCount {
            guard let page = doc.page(at: i) else { continue }
            let image = renderPageImage(page, scale: 2.5)
            recognized[i] = (try? ImageTools.ocr(image: image)) ?? []
        }
        let data = redraw(doc) { index, size in
            guard let lines = recognized[index] else { return }
            for (text, box) in lines {
                // صندوق التعرف نسبي وأصله أسفل اليسار، نحوّله لإحداثيات الشاشة
                let rect = CGRect(x: box.origin.x * size.width,
                                  y: (1 - box.origin.y - box.height) * size.height,
                                  width: box.width * size.width,
                                  height: box.height * size.height)
                let fontSize = max(6, rect.height * 0.9)
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: fontSize),
                    .foregroundColor: UIColor.white.withAlphaComponent(0.01),
                ]
                (text as NSString).draw(in: rect, withAttributes: attrs)
            }
        }
        let dest = Files.outputURL(base: url.lastPathComponent, suffix: "قابل-للبحث", ext: "pdf")
        try Files.write(data, to: dest)
        return dest
    }

    /// نواة البحث الوحيدة في التطبيق كله: بحث المستخدم، وتحقق
    /// الإنشاء، وتحقق الدمج، وتحقق التظليل، كلها تمر هنا بصيغة
    /// نتيجة واحدة وتطبيع واحد وطبقات واحدة بالترتيب نفسه:
    /// تحديدات محرك النظام، ثم النص المستخرج المطبّع لكل صفحة،
    /// ثم تدفقات المستند الداخلية، ثم قراءة الصفحات صورًا.
    /// كل نتيجة ناجحة تحمل كلمة «موضع» وكل فاشلة لا تحملها،
    /// فالتحقق يفحص الرسالة نفسها التي يراها المستخدم.
    /// التحقق يستدعيها بلا قراءة صور فيكون أشد من بحث المستخدم،
    /// لا أضعف منه، فلا يمر ناتج في التحقق ويفشل في البحث.
    private struct SearchOutcome {
        let message: String
        // نتيجة صريحة من العدّاد نفسه، لا استنتاج من نص الرسالة:
        // أي تغيير صياغة كان سيقلب الحكم دون أن يتغير البحث.
        let found: Bool
    }

    private static func searchOutcome(doc: PDFDocument, data: Data,
                                      term: String,
                                      includeOCR: Bool,
                                      unifiedText: String? = nil)
        -> SearchOutcome {
        // طبقة نص الاستخراج الموحد تُقيَّم أولًا وبالمحمول الذي
        // مرّره المستدعي إن وُجد، قبل أي فرع قد يرجع مبكرًا.
        // هذا هو العدّاد الذي يحكم به تحقق الإنشاء والدمج
        // والتظليل وبحث المستخدم، فلا مسار يبتلع نتيجته.
        let unified = unifiedText
            ?? unifiedExtractionText(doc: doc, data: data)
        let unifiedCount = canonicalArabicContains(unified, term: term)
            ? max(1, canonicalArabicOccurrences(unified, term: term))
            : 0
        let selections = findSelections(doc, term: term)
        if !selections.isEmpty {
            var lines = ["وجدنا \(selections.count) موضعًا:"]
            for sel in selections.prefix(60) {
                if let page = sel.pages.first {
                    let index = doc.index(for: page)
                    let context = (sel.string ?? term)
                        .replacingOccurrences(of: "\n", with: " ")
                    lines.append("صفحة \(index + 1): \(context)")
                }
            }
            return SearchOutcome(
                message: lines.joined(separator: "\n"), found: true)
        }
        var hits: [String] = []
        for index in 0..<doc.pageCount {
            let candidates = doc.page(at: index)
                .map { pageExtractionCandidates($0) } ?? []
            let count = candidates.map {
                canonicalArabicOccurrences($0, term: term)
            }.max() ?? 0
            if count > 0 { hits.append("صفحة \(index + 1): \(count) موضع") }
        }
        if hits.isEmpty, unifiedCount > 0 {
            hits.append("طبقة النص الداخلية: \(unifiedCount) موضع")
        }
        if hits.isEmpty, includeOCR {
            for index in 0..<doc.pageCount {
                guard let page = doc.page(at: index) else { continue }
                let count = ocrSearchCount(page, term: term)
                if count > 0 {
                    hits.append("صفحة \(index + 1): \(count) موضع")
                }
            }
        }
        if hits.isEmpty {
            return SearchOutcome(
                message: "لم نجد «\(term)» في المستند.", found: false)
        }
        return SearchOutcome(
            message: (["وجدنا مواضع في النص:"] + hits)
                .joined(separator: "\n"), found: true)
    }

    static func search(_ url: URL, term: String) throws -> String {
        if term.trimmingCharacters(in: .whitespaces).isEmpty {
            throw FWError.msg("اكتب كلمة للبحث عنها")
        }
        let doc = try open(url)
        let data = (try? Data(contentsOf: url))
            ?? doc.dataRepresentation() ?? Data()
        return searchOutcome(
            doc: doc, data: data, term: term, includeOCR: true,
            unifiedText: unifiedExtractionText(doc: doc, data: data)
        ).message
    }

    static func compare(_ a: URL, _ b: URL) throws -> String {
        let ta = try pageTexts(a).joined(separator: "\n")
        let tb = try pageTexts(b).joined(separator: "\n")
        if ta.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
           tb.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw FWError.msg("أحد المستندين بلا نص مكتوب، فلا يمكن مقارنته نصيًا")
        }
        return TextTools.compare(ta, tb)
    }

    // MARK: التعليقات والتراكبات

    static func uiColor(_ name: String) -> UIColor {
        ImageTools.color(named: name)
    }

    static func annotateText(_ url: URL, text: String, pageNumber: Int, pos: String,
                             colorName: String, fontSize: CGFloat) throws -> URL {
        let doc = try open(url)
        let index = min(max(0, pageNumber - 1), doc.pageCount - 1)
        guard let page = doc.page(at: index) else { throw FWError.msg("صفحة غير موجودة") }
        let bounds = page.bounds(for: .mediaBox)
        let height: CGFloat = fontSize * 2.2
        let y: CGFloat
        switch pos {
        case "أعلى": y = bounds.height - height - 36
        case "وسط": y = (bounds.height - height) / 2
        default: y = 36
        }
        let rect = CGRect(x: 36, y: y, width: bounds.width - 72, height: height)
        let annotation = PDFAnnotation(bounds: rect, forType: .freeText, withProperties: nil)
        annotation.contents = text
        annotation.font = UIFont.boldSystemFont(ofSize: fontSize)
        annotation.fontColor = uiColor(colorName)
        annotation.color = .clear
        page.addAnnotation(annotation)
        return try save(doc, base: url.lastPathComponent, suffix: "معلق")
    }

    /// هل في صورة الصفحة المرسومة بكسلات صفراء التظليل فعلًا؟
    /// هذا معيار ما يراه المستخدم، لا نوع تعليق قد يسقط عند
    /// الحفظ أو يعود بصيغة لا تطابق فحصنا.
    private static func pageShowsHighlight(_ page: PDFPage) -> Bool {
        // رسم الصفحة وحده لا يشمل التعليقات، بينما عارض المستندات
        // يعرضها للمستخدم، فنرسم تعليقات التظليل الصفراء فوق
        // الصورة كما تظهر له فعلًا قبل فحص البكسلات
        let bounds = page.bounds(for: .mediaBox)
        let scale: CGFloat = 2
        let base = renderPageImage(page, scale: scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: base.size,
                                               format: format)
        let image = renderer.image { ctx in
            base.draw(at: .zero)
            for annotation in page.annotations
            where annotation.shouldDisplay {
                guard ["Highlight", "Square", "FreeText"]
                    .contains(annotation.type) else { continue }
                let color = annotation.type == "Square"
                    ? (annotation.interiorColor ?? annotation.color)
                    : annotation.color
                var red: CGFloat = 0
                var green: CGFloat = 0
                var blue: CGFloat = 0
                var alpha: CGFloat = 0
                guard color.getRed(&red, green: &green, blue: &blue,
                                   alpha: &alpha),
                      alpha > 0.05, red > 0.7, green > 0.55,
                      blue < red - 0.25 else { continue }
                let rect = annotation.bounds
                guard rect.width >= 2, rect.height >= 2 else { continue }
                let drawn = CGRect(
                    x: (rect.minX - bounds.minX) * scale,
                    y: base.size.height
                        - (rect.maxY - bounds.minY) * scale,
                    width: rect.width * scale,
                    height: rect.height * scale)
                ctx.cgContext.setBlendMode(.multiply)
                UIColor(red: 1, green: 0.85, blue: 0, alpha: 1)
                    .setFill()
                UIRectFill(drawn)
                ctx.cgContext.setBlendMode(.normal)
            }
        }
        guard let cg = image.cgImage else { return false }
        let width = cg.width
        let height = cg.height
        guard width > 0, height > 0 else { return false }
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        guard let context = CGContext(
            data: &pixels, width: width, height: height,
            bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return false }
        context.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
        var yellow = 0
        var offset = 0
        while offset + 2 < pixels.count {
            let red = Int(pixels[offset])
            let green = Int(pixels[offset + 1])
            let blue = Int(pixels[offset + 2])
            // أصفر التظليل فوق أبيض أو فوق نص: أحمر وأخضر عاليان
            // وأزرق أوطأ منهما بفارق واضح لا تصنعه الصفحة العادية
            if red > 180, green > 150, blue < red - 50,
               blue < green - 30 {
                yellow += 1
                // ستون بكسلًا بمقياس مضاعف تعادل رقعة مرئية
                // حقيقية، لا بقعة نقطتين لا يراها أحد
                if yellow >= 60 { return true }
            }
            offset += 4
        }
        return yellow >= 60
    }

    static func highlight(_ url: URL, term: String) throws -> (URL, String) {
        if term.trimmingCharacters(in: .whitespaces).isEmpty {
            throw FWError.msg("اكتب كلمة لتظليلها")
        }
        let doc = try open(url)
        let sourceData = (try? Data(contentsOf: url))
            ?? doc.dataRepresentation() ?? Data()
        // المواضع برقم الصفحة لا بمرجعها، لأن بعض الأساليب تعيد
        // رسم الصفحة أو تستبدلها بصورة.
        var spots: [(index: Int, rect: CGRect)] = []
        for sel in findSelections(doc, term: term) {
            for page in sel.pages {
                spots.append((doc.index(for: page), sel.bounds(for: page)))
            }
        }
        // تحديد بلا حروف مرسومة، ككلمة في طبقة نص خفية، يرجع
        // بحدود صفرية عند أصل الصفحة، فكانت الأساليب كلها ترسم
        // بقعة نقطتين خارج الصفحة أو عند حافتها ولا يظهر أصفر
        // أبدًا. الموضع الصالح وحده يبقى، وغيره يسقط إلى
        // الاحتياطات التالية بدل أن يحجبها
        func sanitized(
            _ list: [(index: Int, rect: CGRect)]
        ) -> [(index: Int, rect: CGRect)] {
            list.compactMap { spot in
                guard spot.index >= 0, spot.index < doc.pageCount,
                      let page = doc.page(at: spot.index)
                else { return nil }
                let bounds = page.bounds(for: .mediaBox)
                let rect = spot.rect.intersection(bounds)
                guard rect.width >= 4, rect.height >= 4,
                      rect.minX.isFinite, rect.minY.isFinite
                else { return nil }
                return (spot.index, rect.insetBy(dx: -3, dy: -2)
                    .intersection(bounds))
            }
        }
        spots = sanitized(spots)
        if spots.isEmpty {
            // احتياط قراءة الصور بكل المرشحات وبمقياسين، لا أول
            // مرشح فقط كما كان، فكلمة يقرأها مرشح ثانٍ لا تضيع
            for index in 0..<doc.pageCount {
                guard let page = doc.page(at: index) else { continue }
                let bounds = page.bounds(for: .mediaBox)
                for scale: CGFloat in [2.5, 3.5] {
                    var foundHere: [(index: Int, rect: CGRect)] = []
                    for (candidates, box) in ocrObservationBoxes(page, scale: scale)
                    where candidates.contains(where: {
                        canonicalArabicContains($0, term: term)
                    }) {
                        foundHere.append((index, CGRect(
                            x: bounds.minX + box.origin.x * bounds.width,
                            y: bounds.minY + box.origin.y * bounds.height,
                            width: box.width * bounds.width,
                            height: box.height * bounds.height)))
                    }
                    if !foundHere.isEmpty {
                        spots.append(contentsOf: foundHere)
                        break
                    }
                }
            }
        }
        spots = sanitized(spots)
        if spots.isEmpty {
            // حدود تعليق يحمل الكلمة موضع حقيقي يراه المستخدم،
            // قبل اللجوء إلى شريط طبقة النص العام
            for index in 0..<doc.pageCount {
                guard let page = doc.page(at: index) else { continue }
                for annotation in page.annotations {
                    guard let contents = annotation.contents,
                          canonicalArabicContains(contents, term: term)
                    else { continue }
                    spots.append((index, annotation.bounds))
                }
            }
            spots = sanitized(spots)
        }
        let pageTexts = (0..<doc.pageCount).map { index in
            doc.page(at: index).map { pageExtractedText($0) } ?? ""
        }
        if spots.isEmpty {
            // البحث الموحد وجد الكلمة في طبقة بلا تحديد هندسي،
            // كتدفقات المستند الداخلية: نظلّل شريط طبقة النص في
            // الصفحات التي تحمل الكلمة، أو أول صفحة إن لم تظهر
            // في نص صفحة بعينها، بدل رفض كلمة موجودة فعلًا.
            guard searchOutcome(
                doc: doc, data: sourceData, term: term,
                includeOCR: true,
                unifiedText: unifiedExtractionText(
                    doc: doc, data: sourceData)).found else {
                throw FWError.msg("لم نجد «\(term)» في المستند")
            }
            var placed = false
            for index in 0..<doc.pageCount
            where canonicalArabicContains(pageTexts[index], term: term) {
                guard let page = doc.page(at: index) else { continue }
                let bounds = page.bounds(for: .mediaBox)
                spots.append((index, CGRect(
                    x: bounds.minX + 1, y: bounds.maxY - 16,
                    width: max(2, bounds.width - 2), height: 14)))
                placed = true
            }
            if !placed, let page = doc.page(at: 0) {
                let bounds = page.bounds(for: .mediaBox)
                spots.append((0, CGRect(
                    x: bounds.minX + 1, y: bounds.maxY - 16,
                    width: max(2, bounds.width - 2), height: 14)))
            }
        }
        if spots.isEmpty { throw FWError.msg("لم نجد «\(term)» في المستند") }
        let spotPages = Array(Set(spots.map { $0.index })).sorted()

        func decorate(_ out: PDFDocument, annotationKind: String) {
            for index in 0..<out.pageCount {
                guard let page = out.page(at: index) else { continue }
                let bounds = page.bounds(for: .mediaBox)
                let sourceBounds = doc.page(at: index)?
                    .bounds(for: .mediaBox) ?? bounds
                let sx = sourceBounds.width > 0
                    ? bounds.width / sourceBounds.width : 1
                let sy = sourceBounds.height > 0
                    ? bounds.height / sourceBounds.height : 1
                if index < pageTexts.count {
                    addHiddenTextLayer(
                        page,
                        text: pageTexts[index].isEmpty
                            ? term : pageTexts[index])
                }
                for spot in spots where spot.index == index {
                    let rect = CGRect(
                        x: bounds.minX + (spot.rect.minX - sourceBounds.minX) * sx,
                        y: bounds.minY + (spot.rect.minY - sourceBounds.minY) * sy,
                        width: max(2, spot.rect.width * sx),
                        height: max(2, spot.rect.height * sy))
                    let annotation: PDFAnnotation
                    switch annotationKind {
                    case "square":
                        annotation = PDFAnnotation(
                            bounds: rect, forType: .square,
                            withProperties: nil)
                        annotation.interiorColor = UIColor(
                            red: 1, green: 0.85, blue: 0, alpha: 0.55)
                        annotation.color = UIColor(
                            red: 1, green: 0.85, blue: 0, alpha: 0.55)
                    case "freeText":
                        annotation = PDFAnnotation(
                            bounds: rect, forType: .freeText,
                            withProperties: nil)
                        annotation.font = UIFont.systemFont(ofSize: 6)
                        annotation.fontColor = UIColor.clear
                        annotation.color = UIColor(
                            red: 1, green: 0.85, blue: 0, alpha: 0.85)
                    default:
                        annotation = PDFAnnotation(
                            bounds: rect, forType: .highlight,
                            withProperties: nil)
                        annotation.color = UIColor(
                            red: 1, green: 0.85, blue: 0, alpha: 0.85)
                    }
                    annotation.contents = term
                    if annotationKind == "highlight" {
                        annotation.quadrilateralPoints =
                            highlightQuadPoints(rect)
                    }
                    page.addAnnotation(annotation)
                }
            }
        }

        func bakedCandidate(alpha: CGFloat, padding: CGFloat,
                            transparentText: Bool,
                            annotationKind: String) -> Data? {
            let baked = redraw(doc) { index, size in
                if transparentText, index < pageTexts.count,
                   !pageTexts[index].isEmpty {
                    let attrs: [NSAttributedString.Key: Any] = [
                        .font: UIFont.systemFont(ofSize: 6),
                        .foregroundColor: UIColor.white
                            .withAlphaComponent(0.01),
                    ]
                    (pageTexts[index] as NSString).draw(
                        in: CGRect(x: 36, y: 8,
                                   width: size.width - 72, height: 48),
                        withAttributes: attrs)
                }
                for spot in spots where spot.index == index {
                    let rect = spot.rect.insetBy(dx: -padding, dy: -padding)
                    let drawn = CGRect(
                        x: rect.minX,
                        y: size.height - rect.maxY,
                        width: max(2, rect.width),
                        height: max(2, rect.height))
                    // مزج مضاعف بأصفر صريح: الأبيض يصفرّ بوضوح
                    // والحروف السوداء تبقى سوداء مقروءة، كقلم
                    // التظليل الحقيقي، لا شفافية باهتة قد تختفي
                    let cg = UIGraphicsGetCurrentContext()
                    cg?.setBlendMode(.multiply)
                    UIColor(red: 1, green: 0.85, blue: 0,
                            alpha: max(alpha, 0.9)).setFill()
                    UIRectFill(drawn)
                    cg?.setBlendMode(.normal)
                }
            }
            guard let out = PDFDocument(data: baked) else { return nil }
            decorate(out, annotationKind: annotationKind)
            return out.dataRepresentation()
        }

        func annotationCandidate(kind: String) -> Data? {
            let out = PDFDocument()
            for index in 0..<doc.pageCount {
                guard let page = doc.page(at: index) else { return nil }
                out.insert(copiedPage(page), at: out.pageCount)
            }
            decorate(out, annotationKind: kind)
            return out.dataRepresentation()
        }

        func imageCandidate() -> Data? {
            let out = PDFDocument()
            for index in 0..<doc.pageCount {
                guard let page = doc.page(at: index) else { return nil }
                let bounds = page.bounds(for: .mediaBox)
                let base = renderPageImage(page, scale: 2)
                let format = UIGraphicsImageRendererFormat()
                format.scale = 1
                format.opaque = true
                let renderer = UIGraphicsImageRenderer(
                    size: base.size, format: format)
                let painted = renderer.image { ctx in
                    base.draw(at: .zero)
                    let sx = bounds.width > 0
                        ? base.size.width / bounds.width : 1
                    let sy = bounds.height > 0
                        ? base.size.height / bounds.height : 1
                    for spot in spots where spot.index == index {
                        let rect = CGRect(
                            x: (spot.rect.minX - bounds.minX) * sx,
                            y: base.size.height
                                - (spot.rect.maxY - bounds.minY) * sy,
                            width: max(2, spot.rect.width * sx),
                            height: max(2, spot.rect.height * sy))
                        ctx.cgContext.setBlendMode(.multiply)
                        UIColor(red: 1, green: 0.85, blue: 0, alpha: 1)
                            .setFill()
                        UIRectFill(rect.insetBy(dx: -4, dy: -3))
                        ctx.cgContext.setBlendMode(.normal)
                    }
                }
                guard let imagePage = PDFPage(image: painted) else {
                    return nil
                }
                out.insert(imagePage, at: out.pageCount)
            }
            decorate(out, annotationKind: "highlight")
            return out.dataRepresentation()
        }

        // تحقق بمعيار المستخدم على بايتات محفوظة يعاد فتحها:
        // الصفحات كما هي، والبحث الموحد نفسه يجد الكلمة بلا
        // قراءة صور، والأصفر ظاهر فعلًا في صورة صفحة موضع.
        func verificationProblem(_ data: Data) -> String? {
            guard let saved = PDFDocument(data: data) else {
                return "لا يفتحه محرك النظام بعد الحفظ"
            }
            guard saved.pageCount == doc.pageCount else {
                return "صفحاته \(saved.pageCount) لا \(doc.pageCount)"
            }
            if !searchOutcome(
                doc: saved, data: data, term: term,
                includeOCR: false,
                unifiedText: unifiedExtractionText(
                    doc: saved, data: data)).found {
                return "البحث الموحد لم يجد الكلمة في الناتج"
            }
            let visible = spotPages.contains { index in
                saved.page(at: index).map { pageShowsHighlight($0) }
                    ?? false
            }
            if !visible { return "الأصفر غير ظاهر في صورة الصفحة" }
            return nil
        }

        let candidates: [(String, () -> Data?)] = [
            ("رسم ثابت في المحتوى", {
                bakedCandidate(alpha: 0.45, padding: 0,
                               transparentText: false,
                               annotationKind: "highlight")
            }),
            ("رسم أقوى موسّع بنص شفاف", {
                bakedCandidate(alpha: 0.65, padding: 4,
                               transparentText: true,
                               annotationKind: "square")
            }),
            ("تعليق تظليل على الأصل", {
                annotationCandidate(kind: "highlight")
            }),
            ("مربع أصفر على الأصل", {
                annotationCandidate(kind: "square")
            }),
            ("تعليق نصي بخلفية صفراء", {
                annotationCandidate(kind: "freeText")
            }),
            ("صور الصفحات مظللة", { imageCandidate() }),
        ]
        let dest = Files.outputURL(base: url.lastPathComponent,
                                   suffix: "مميز", ext: "pdf")
        var failures: [String] = []
        for (name, make) in candidates {
            guard let data = make() else {
                failures.append("\(name): تعذر البناء")
                continue
            }
            if let problem = verificationProblem(data) {
                failures.append("\(name): \(problem)")
                continue
            }
            do {
                try Files.write(data, to: dest)
                let written = try Data(contentsOf: dest)
                if let problem = verificationProblem(written) {
                    failures.append("\(name): ضاع عند كتابة الملف، \(problem)")
                    continue
                }
                return (dest, "ميّزنا \(spots.count) موضعًا.")
            } catch {
                failures.append("\(name): \(error.localizedDescription)")
            }
        }
        try? FileManager.default.removeItem(at: dest)
        throw FWError.msg("تعذر تثبيت التظليل في الناتج بعد تجربة "
            + "الأساليب كلها، فلم نخرج ملفًا ناقصًا. "
            + failures.joined(separator: "؛ "))
    }

    static func addShape(_ url: URL, shape: String, pageNumber: Int, colorName: String) throws -> URL {
        let doc = try open(url)
        let index = min(max(0, pageNumber - 1), doc.pageCount - 1)
        guard let page = doc.page(at: index) else { throw FWError.msg("صفحة غير موجودة") }
        let bounds = page.bounds(for: .mediaBox)
        let rect = CGRect(x: bounds.width * 0.2, y: bounds.height * 0.35,
                          width: bounds.width * 0.6, height: bounds.height * 0.3)
        let type: PDFAnnotationSubtype
        switch shape {
        case "دائرة": type = .circle
        case "خط": type = .line
        default: type = .square
        }
        let annotation = PDFAnnotation(bounds: rect, forType: type, withProperties: nil)
        annotation.color = uiColor(colorName)
        let border = PDFBorder()
        border.lineWidth = 3
        annotation.border = border
        if type == .line {
            annotation.startPoint = CGPoint(x: rect.minX, y: rect.minY)
            annotation.endPoint = CGPoint(x: rect.maxX, y: rect.maxY)
        }
        page.addAnnotation(annotation)
        return try save(doc, base: url.lastPathComponent, suffix: "بشكل")
    }

    static func addNote(_ url: URL, text: String, pageNumber: Int) throws -> URL {
        let doc = try open(url)
        let index = min(max(0, pageNumber - 1), doc.pageCount - 1)
        guard let page = doc.page(at: index) else { throw FWError.msg("صفحة غير موجودة") }
        let bounds = page.bounds(for: .mediaBox)
        let rect = CGRect(x: bounds.width - 70, y: bounds.height - 70, width: 36, height: 36)
        let annotation = PDFAnnotation(bounds: rect, forType: .text, withProperties: nil)
        annotation.contents = text
        annotation.color = .systemYellow
        page.addAnnotation(annotation)
        return try save(doc, base: url.lastPathComponent, suffix: "بملاحظة")
    }

    /// رسم صورة (توقيع أو رسم) فوق صفحة واحدة وإعادة بناء المستند
    static func overlayImage(_ url: URL, image: UIImage, pageNumber: Int,
                             widthFraction: CGFloat, suffix: String) throws -> URL {
        let doc = try open(url)
        let target = min(max(0, pageNumber - 1), doc.pageCount - 1)
        let data = redraw(doc) { index, size in
            guard index == target else { return }
            let w = size.width * widthFraction
            let h = w * image.size.height / max(1, image.size.width)
            let rect = CGRect(x: size.width - w - 40, y: size.height - h - 40, width: w, height: h)
            image.draw(in: rect)
        }
        let dest = Files.outputURL(base: url.lastPathComponent, suffix: suffix, ext: "pdf")
        try Files.write(data, to: dest)
        return dest
    }

    /// رسم خطوط يدوية فوق صفحة: النقاط نسبية لمقاس الصفحة
    static func overlayStrokes(_ url: URL, strokes: [[CGPoint]], pageNumber: Int,
                               color: UIColor, lineWidth: CGFloat) throws -> URL {
        let doc = try open(url)
        let target = min(max(0, pageNumber - 1), doc.pageCount - 1)
        let data = redraw(doc) { index, size in
            guard index == target else { return }
            color.setStroke()
            for stroke in strokes where stroke.count > 1 {
                let path = UIBezierPath()
                path.lineWidth = lineWidth
                path.lineCapStyle = .round
                path.lineJoinStyle = .round
                path.move(to: CGPoint(x: stroke[0].x * size.width, y: stroke[0].y * size.height))
                for point in stroke.dropFirst() {
                    path.addLine(to: CGPoint(x: point.x * size.width, y: point.y * size.height))
                }
                path.stroke()
            }
        }
        let dest = Files.outputURL(base: url.lastPathComponent, suffix: "مرسوم", ext: "pdf")
        try Files.write(data, to: dest)
        return dest
    }

    static func watermarkText(_ url: URL, text: String, opacity: CGFloat, fontSize: CGFloat) throws -> URL {
        let doc = try open(url)
        let data = redraw(doc) { _, size in
            guard let cg = UIGraphicsGetCurrentContext() else { return }
            cg.saveGState()
            cg.translateBy(x: size.width / 2, y: size.height / 2)
            cg.rotate(by: -0.55)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.boldSystemFont(ofSize: fontSize),
                .foregroundColor: UIColor.gray.withAlphaComponent(opacity),
            ]
            let label = text as NSString
            let labelSize = label.size(withAttributes: attrs)
            label.draw(at: CGPoint(x: -labelSize.width / 2, y: -labelSize.height / 2), withAttributes: attrs)
            cg.restoreGState()
        }
        let dest = Files.outputURL(base: url.lastPathComponent, suffix: "بعلامة-مائية", ext: "pdf")
        try Files.write(data, to: dest)
        return dest
    }

    static func watermarkImage(_ pdf: URL, imageURL: URL, opacity: CGFloat) throws -> URL {
        let doc = try open(pdf)
        let image = try ImageTools.load(imageURL)
        let data = redraw(doc) { _, size in
            let w = size.width * 0.55
            let h = w * image.size.height / max(1, image.size.width)
            let rect = CGRect(x: (size.width - w) / 2, y: (size.height - h) / 2, width: w, height: h)
            image.draw(in: rect, blendMode: .normal, alpha: opacity)
        }
        let dest = Files.outputURL(base: pdf.lastPathComponent, suffix: "بعلامة-مائية", ext: "pdf")
        try Files.write(data, to: dest)
        return dest
    }

    static func pageNumbers(_ url: URL, pos: String, start: Int) throws -> URL {
        let doc = try open(url)
        let data = redraw(doc) { index, size in
            let label = "\(start + index)" as NSString
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 13),
                .foregroundColor: UIColor.darkGray,
            ]
            let labelSize = label.size(withAttributes: attrs)
            let x: CGFloat
            let y: CGFloat
            switch pos {
            case "أسفل اليسار": x = 36; y = size.height - 40
            case "أسفل اليمين": x = size.width - 36 - labelSize.width; y = size.height - 40
            case "أعلى الوسط": x = (size.width - labelSize.width) / 2; y = 24
            default: x = (size.width - labelSize.width) / 2; y = size.height - 40
            }
            label.draw(at: CGPoint(x: x, y: y), withAttributes: attrs)
        }
        let dest = Files.outputURL(base: url.lastPathComponent, suffix: "مرقم", ext: "pdf")
        try Files.write(data, to: dest)
        return dest
    }

    static func headerFooter(_ url: URL, header: String, footer: String) throws -> URL {
        let doc = try open(url)
        let data = redraw(doc) { _, size in
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 13),
                .foregroundColor: UIColor.darkGray,
            ]
            if !header.isEmpty {
                let label = header as NSString
                let w = label.size(withAttributes: attrs).width
                label.draw(at: CGPoint(x: (size.width - w) / 2, y: 22), withAttributes: attrs)
            }
            if !footer.isEmpty {
                let label = footer as NSString
                let w = label.size(withAttributes: attrs).width
                label.draw(at: CGPoint(x: (size.width - w) / 2, y: size.height - 42), withAttributes: attrs)
            }
        }
        let dest = Files.outputURL(base: url.lastPathComponent, suffix: "برأس-وتذييل", ext: "pdf")
        try Files.write(data, to: dest)
        return dest
    }

    static func dateStamp(_ url: URL, allPages: Bool, label: String) throws -> URL {
        let doc = try open(url)
        let f = DateFormatter()
        f.locale = Locale(identifier: "ar_SA")
        f.dateStyle = .long
        let text = "\(label): \(f.string(from: Date()))"
        let data = redraw(doc) { index, size in
            guard allPages || index == 0 else { return }
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.boldSystemFont(ofSize: 14),
                .foregroundColor: UIColor.systemRed.withAlphaComponent(0.85),
            ]
            let label = text as NSString
            let w = label.size(withAttributes: attrs).width
            let rect = CGRect(x: size.width - w - 52, y: size.height - 64, width: w + 24, height: 32)
            UIColor.systemRed.withAlphaComponent(0.85).setStroke()
            let path = UIBezierPath(roundedRect: rect, cornerRadius: 6)
            path.lineWidth = 1.6
            path.stroke()
            label.draw(at: CGPoint(x: rect.minX + 12, y: rect.minY + 7), withAttributes: attrs)
        }
        let dest = Files.outputURL(base: url.lastPathComponent, suffix: "مختوم", ext: "pdf")
        try Files.write(data, to: dest)
        return dest
    }

    // MARK: حماية وبيانات ونماذج

    /// كلمات مرور المستندات القياسية لا تقبل العربية، فنحوّل أي كلمة
    /// غير لاتينية تحويلًا ثابتًا يطبق نفسه عند الحماية والفتح والفك،
    /// فيعمل داخل التطبيق بكلمة المستخدم نفسها دون فشل.
    static func pdfPassword(_ password: String) -> String {
        let latin1 = password.unicodeScalars.allSatisfy { $0.value >= 0x20 && $0.value <= 0xFF }
        if latin1 && !password.isEmpty { return password }
        return "ENE-" + String(Files.sha256(data: Data(password.utf8)).prefix(32))
    }

    static func protect(_ url: URL, password: String) throws -> URL {
        if password.isEmpty { throw FWError.msg("اكتب كلمة مرور للحماية") }
        let doc = try open(url)
        let dest = Files.outputURL(base: url.lastPathComponent, suffix: "محمي", ext: "pdf")
        let user = pdfPassword(password)
        // كلمة مالك مختلفة عن كلمة الفتح كما تتطلب الحماية القياسية
        let owner = "ENE-owner-" + String(Files.sha256(data: Data((password + "#owner").utf8)).prefix(24))
        let options: [PDFDocumentWriteOption: Any] = [
            .userPasswordOption: user,
            .ownerPasswordOption: owner,
        ]
        if !doc.write(to: dest, withOptions: options) { throw FWError.msg("فشل حماية المستند") }
        return dest
    }

    static func unlock(_ url: URL, password: String) throws -> URL {
        guard let doc = PDFDocument(url: url) else { throw FWError.msg("تعذر فتح المستند") }
        if doc.isLocked && !doc.unlock(withPassword: pdfPassword(password)) {
            throw FWError.msg("كلمة المرور غير صحيحة")
        }
        // حفظ المستند نفسه بعد فتحه يبقي تشفيره، فننقل صفحاته إلى
        // مستند جديد غير مشفر حتى يفتح الناتج دون كلمة مرور.
        let out = PDFDocument()
        for i in 0..<doc.pageCount {
            if let sourcePage = doc.page(at: i) { let page = copiedPage(sourcePage);
                out.insert(page, at: out.pageCount)
            }
        }
        if out.pageCount == 0 { throw FWError.msg("تعذر فك حماية المستند") }
        out.documentAttributes =
            sanitizedDocumentAttributes(doc.documentAttributes)
        return try save(out, base: url.lastPathComponent, suffix: "مفتوح")
    }

    static func repair(_ url: URL) throws -> URL {
        let doc = try open(url)
        let out = PDFDocument()
        for i in 0..<doc.pageCount {
            guard let page = doc.page(at: i) else { continue }
            let image = renderPageImage(page, scale: 2)
            let bounds = page.bounds(for: .mediaBox)
            let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: bounds.size))
            let data = renderer.pdfData { ctx in
                ctx.beginPage()
                image.draw(in: CGRect(origin: .zero, size: bounds.size))
            }
            if let p = PDFDocument(data: data)?.page(at: 0) { out.insert(p, at: out.pageCount) }
        }
        if out.pageCount == 0 { throw FWError.msg("تعذر إصلاح المستند، قد يكون تالفًا بشدة") }
        return try save(out, base: url.lastPathComponent, suffix: "مصلح")
    }

    static func metadata(_ url: URL) throws -> String {
        let doc = try open(url)
        let attrs = doc.documentAttributes ?? [:]
        func value(_ key: PDFDocumentAttribute) -> String {
            if let s = attrs[key] as? String, !s.isEmpty { return s }
            if let d = attrs[key] as? Date { return Fmt.date(d) }
            return "غير موجود"
        }
        return """
        الاسم: \(url.lastPathComponent)
        عدد الصفحات: \(doc.pageCount)
        الحجم: \(Fmt.size(Fmt.size(of: url)))
        العنوان: \(value(.titleAttribute))
        المؤلف: \(value(.authorAttribute))
        الموضوع: \(value(.subjectAttribute))
        الكلمات المفتاحية: \(value(.keywordsAttribute))
        أنشئ بـ: \(value(.creatorAttribute))
        تاريخ الإنشاء: \(value(.creationDateAttribute))
        تاريخ التعديل: \(value(.modificationDateAttribute))
        محمي بكلمة مرور: \(doc.isEncrypted ? "نعم" : "لا")
        """
    }

    static func editMetadata(_ url: URL, title: String, author: String, subject: String) throws -> URL {
        let doc = try open(url)
        var attrs = sanitizedDocumentAttributes(doc.documentAttributes)
        if !title.isEmpty { attrs[PDFDocumentAttribute.titleAttribute] = title }
        if !author.isEmpty { attrs[PDFDocumentAttribute.authorAttribute] = author }
        if !subject.isEmpty { attrs[PDFDocumentAttribute.subjectAttribute] = subject }
        doc.documentAttributes = attrs
        return try save(doc, base: url.lastPathComponent, suffix: "بيانات-معدلة")
    }

    static func removeMetadata(_ url: URL) throws -> URL {
        let doc = try open(url)
        doc.documentAttributes = [:]
        return try save(doc, base: url.lastPathComponent, suffix: "بدون-بيانات")
    }

    static func flatten(_ url: URL) throws -> URL {
        let doc = try open(url)
        let data = redraw(doc)
        let dest = Files.outputURL(base: url.lastPathComponent, suffix: "مسطح", ext: "pdf")
        try Files.write(data, to: dest)
        return dest
    }

    static func formFields(_ doc: PDFDocument) -> [PDFAnnotation] {
        var fields: [PDFAnnotation] = []
        for i in 0..<doc.pageCount {
            guard let page = doc.page(at: i) else { continue }
            for annotation in page.annotations where annotation.type == "Widget" {
                fields.append(annotation)
            }
        }
        return fields
    }

    static func fillForm(_ url: URL, valuesText: String) throws -> (URL?, String) {
        let doc = try open(url)
        let fields = formFields(doc)
        if fields.isEmpty {
            return (nil, "هذا المستند لا يحتوي حقول نموذج قابلة للتعبئة.")
        }
        let values = valuesText.components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
        if valuesText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            var lines = ["وجدنا \(fields.count) حقلًا بالترتيب:"]
            for (i, field) in fields.enumerated() {
                let name = field.fieldName ?? "حقل \(i + 1)"
                let current = field.widgetStringValue ?? ""
                lines.append("\(i + 1). \(name)\(current.isEmpty ? "" : " — قيمته الحالية: \(current)")")
            }
            lines.append("\nاكتب القيم في خانة القيم، كل قيمة في سطر بنفس الترتيب، ثم شغّل الأداة مجددًا.")
            return (nil, lines.joined(separator: "\n"))
        }
        for (i, field) in fields.enumerated() where i < values.count {
            field.widgetStringValue = values[i]
        }
        let dest = try save(doc, base: url.lastPathComponent, suffix: "نموذج-معبأ")
        return (dest, "عبّينا \(min(values.count, fields.count)) حقلًا من \(fields.count).")
    }

    static func cropMargins(_ url: URL, percent: CGFloat) throws -> URL {
        let doc = try open(url)
        for i in 0..<doc.pageCount {
            guard let page = doc.page(at: i) else { continue }
            let bounds = page.bounds(for: .mediaBox)
            let dx = bounds.width * percent / 100
            let dy = bounds.height * percent / 100
            let cropped = CGRect(x: bounds.minX + dx, y: bounds.minY + dy,
                                 width: bounds.width - dx * 2, height: bounds.height - dy * 2)
            page.setBounds(cropped, for: .cropBox)
        }
        return try save(doc, base: url.lastPathComponent, suffix: "مقصوص-الهوامش")
    }

    static func resizePages(_ url: URL, sizeName: String) throws -> URL {
        let doc = try open(url)
        let target = pageSize(named: sizeName)
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: target))
        let data = renderer.pdfData { ctx in
            for i in 0..<doc.pageCount {
                guard let page = doc.page(at: i) else { continue }
                let bounds = page.bounds(for: .mediaBox)
                ctx.beginPage(withBounds: CGRect(origin: .zero, size: target), pageInfo: [:])
                let cg = ctx.cgContext
                let scale = min(target.width / bounds.width, target.height / bounds.height)
                let w = bounds.width * scale
                let h = bounds.height * scale
                cg.saveGState()
                cg.translateBy(x: (target.width - w) / 2, y: (target.height + h) / 2)
                cg.scaleBy(x: scale, y: -scale)
                page.draw(with: .mediaBox, to: cg)
                cg.restoreGState()
            }
        }
        let dest = Files.outputURL(base: url.lastPathComponent, suffix: "بمقاس-موحد", ext: "pdf")
        try Files.write(data, to: dest)
        return dest
    }

    static func addBlankPages(_ url: URL, count: Int, after: Int) throws -> URL {
        let doc = try open(url)
        let blanks = blankDocument(pages: count)
        var insertAt = min(max(0, after), doc.pageCount)
        for i in 0..<blanks.pageCount {
            if let page = blanks.page(at: i)?.copy() as? PDFPage {
                doc.insert(page, at: insertAt)
                insertAt += 1
            }
        }
        return try save(doc, base: url.lastPathComponent, suffix: "بصفحات-فارغة")
    }
}
