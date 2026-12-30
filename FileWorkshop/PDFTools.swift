import Foundation
import UIKit
import PDFKit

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
            if password.isEmpty || !doc.unlock(withPassword: password) {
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

    /// مستند نصي مرتب مع ترقيم صفحات، يدعم العربية باتجاهها الطبيعي
    static func fromText(title: String, body: String, fontSize: CGFloat) throws -> URL {
        let size = a4
        let margin: CGFloat = 56
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: size))
        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.boldSystemFont(ofSize: fontSize + 8),
            .foregroundColor: UIColor.black,
        ]
        let bodyAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: fontSize),
            .foregroundColor: UIColor.black,
        ]
        let data = renderer.pdfData { ctx in
            var y = margin
            ctx.beginPage()
            if !title.isEmpty {
                (title as NSString).draw(in: CGRect(x: margin, y: y, width: size.width - margin * 2, height: fontSize + 24),
                                         withAttributes: titleAttrs)
                y += fontSize + 36
            }
            // تقسيم النص أسطرًا تلائم عرض الصفحة حتى لا تقص الفقرات الطويلة
            let lineWidth = size.width - margin * 2
            let lineHeight = fontSize * 1.55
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
            for para in body.components(separatedBy: "\n") {
                for line in wrappedLines(para) {
                    if y + lineHeight > size.height - margin {
                        ctx.beginPage()
                        y = margin
                    }
                    (line as NSString).draw(in: CGRect(x: margin, y: y, width: lineWidth, height: lineHeight),
                                            withAttributes: bodyAttrs)
                    y += lineHeight
                }
                y += fontSize * 0.35
            }
        }
        let dest = Files.outputURL(base: title.isEmpty ? "مستند" : title, suffix: "", ext: "pdf")
        try Files.write(data, to: dest)
        return dest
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

    static func merge(_ urls: [URL]) throws -> URL {
        if urls.count < 2 { throw FWError.msg("اختر مستندين على الأقل للدمج") }
        let out = PDFDocument()
        for url in urls {
            let doc = try open(url)
            for i in 0..<doc.pageCount {
                if let page = doc.page(at: i)?.copy() as? PDFPage {
                    out.insert(page, at: out.pageCount)
                }
            }
        }
        return try save(out, base: urls[0].lastPathComponent, suffix: "مدمج")
    }

    static func subset(_ url: URL, pages: [Int], suffix: String) throws -> URL {
        let doc = try open(url)
        let out = PDFDocument()
        for i in pages {
            if let page = doc.page(at: i)?.copy() as? PDFPage {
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
            if let page = doc.page(at: i)?.copy() as? PDFPage { out.insert(page, at: 0) }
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
            if let page = doc.page(at: i)?.copy() as? PDFPage { out.insert(page, at: out.pageCount) }
        }
        // الصفحات غير المذكورة تضاف في النهاية حتى لا تضيع
        for i in 0..<doc.pageCount where !order.contains(i) {
            if let page = doc.page(at: i)?.copy() as? PDFPage { out.insert(page, at: out.pageCount) }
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
        let renderer = UIGraphicsImageRenderer(size: size)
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

    static func extractText(_ url: URL) throws -> String {
        let doc = try open(url)
        var parts: [String] = []
        for i in 0..<doc.pageCount {
            let text = doc.page(at: i)?.string ?? ""
            parts.append("--- صفحة \(i + 1) ---\n\(text)")
        }
        let joined = parts.joined(separator: "\n\n")
        if joined.replacingOccurrences(of: "-", with: "").trimmingCharacters(in: .whitespacesAndNewlines).count < 20 {
            throw FWError.msg("لا يوجد نص مكتوب داخل المستند، جرّب أداة قراءة النص من الصور")
        }
        return joined
    }

    static func pageTexts(_ url: URL) throws -> [String] {
        let doc = try open(url)
        return (0..<doc.pageCount).map { doc.page(at: $0)?.string ?? "" }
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

    static func search(_ url: URL, term: String) throws -> String {
        let doc = try open(url)
        let selections = doc.findString(term, withOptions: [.caseInsensitive])
        if selections.isEmpty { return "لم نجد «\(term)» في المستند." }
        var lines = ["وجدنا \(selections.count) موضعًا:"]
        for sel in selections.prefix(60) {
            if let page = sel.pages.first {
                let index = doc.index(for: page)
                let context = (sel.string ?? term).replacingOccurrences(of: "\n", with: " ")
                lines.append("صفحة \(index + 1): \(context)")
            }
        }
        return lines.joined(separator: "\n")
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

    static func highlight(_ url: URL, term: String) throws -> (URL, String) {
        let doc = try open(url)
        let selections = doc.findString(term, withOptions: [.caseInsensitive])
        if selections.isEmpty { throw FWError.msg("لم نجد «\(term)» في المستند") }
        for sel in selections {
            for page in sel.pages {
                let rect = sel.bounds(for: page)
                let annotation = PDFAnnotation(bounds: rect, forType: .highlight, withProperties: nil)
                annotation.color = UIColor.systemYellow.withAlphaComponent(0.55)
                annotation.quadrilateralPoints = [
                    NSValue(cgPoint: CGPoint(x: 0, y: rect.height)),
                    NSValue(cgPoint: CGPoint(x: rect.width, y: rect.height)),
                    NSValue(cgPoint: CGPoint(x: 0, y: 0)),
                    NSValue(cgPoint: CGPoint(x: rect.width, y: 0)),
                ]
                page.addAnnotation(annotation)
            }
        }
        let dest = try save(doc, base: url.lastPathComponent, suffix: "مميز")
        return (dest, "ميّزنا \(selections.count) موضعًا.")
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

    static func protect(_ url: URL, password: String) throws -> URL {
        let doc = try open(url)
        let dest = Files.outputURL(base: url.lastPathComponent, suffix: "محمي", ext: "pdf")
        let options: [PDFDocumentWriteOption: Any] = [
            .userPasswordOption: password,
            .ownerPasswordOption: password,
        ]
        if !doc.write(to: dest, withOptions: options) { throw FWError.msg("فشل حماية المستند") }
        return dest
    }

    static func unlock(_ url: URL, password: String) throws -> URL {
        guard let doc = PDFDocument(url: url) else { throw FWError.msg("تعذر فتح المستند") }
        if doc.isLocked && !doc.unlock(withPassword: password) {
            throw FWError.msg("كلمة المرور غير صحيحة")
        }
        return try save(doc, base: url.lastPathComponent, suffix: "مفتوح")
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
        var attrs = doc.documentAttributes ?? [:]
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
