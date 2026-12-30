import Foundation
import UIKit
import PDFKit
import AVFoundation
import CoreImage

/// تنفيذ إعدادات الصور والمستندات والملفات والقوالب والوصفات والوسائط المهيأة
enum MegaFileEngine {

    static func run(tool: ToolDef, inputs: [URL], params: [String: String],
                    text: String) async throws -> ToolResult {
        switch tool.preset["kind"] ?? "" {
        case "imgPreset":
            return try runImage(preset: tool.preset, inputs: inputs, params: params)
        case "pdfPreset":
            return try runPDF(preset: tool.preset, inputs: inputs, params: params)
        case "filePreset":
            return try runFile(preset: tool.preset, inputs: inputs, params: params)
        case "template":
            return try runTemplate(preset: tool.preset, text: text)
        case "recipe":
            return try await runRecipe(preset: tool.preset, inputs: inputs, params: params)
        case "mediaPreset":
            return try await runMedia(preset: tool.preset, inputs: inputs)
        default:
            throw FWError.msg("إعداد ملف غير معروف")
        }
    }

    static func first(_ inputs: [URL]) throws -> URL {
        guard let url = inputs.first else { throw FWError.msg("اختر ملفًا أولًا") }
        return url
    }

    static func anchorPoint(_ anchor: String, in size: CGSize) -> CGPoint {
        switch anchor {
        case "top": return CGPoint(x: size.width / 2, y: size.height * 0.12)
        case "bottom": return CGPoint(x: size.width / 2, y: size.height * 0.88)
        case "left": return CGPoint(x: size.width * 0.14, y: size.height / 2)
        case "right": return CGPoint(x: size.width * 0.86, y: size.height / 2)
        case "topLeft": return CGPoint(x: size.width * 0.16, y: size.height * 0.12)
        case "topRight": return CGPoint(x: size.width * 0.84, y: size.height * 0.12)
        case "bottomLeft": return CGPoint(x: size.width * 0.16, y: size.height * 0.88)
        case "bottomRight": return CGPoint(x: size.width * 0.84, y: size.height * 0.88)
        default: return CGPoint(x: size.width / 2, y: size.height / 2)
        }
    }

    static func uiColor(hex: String) -> UIColor {
        guard let c = GenTools.parseHexColor(hex) else { return .white }
        return UIColor(red: CGFloat(c.r) / 255, green: CGFloat(c.g) / 255,
                       blue: CGFloat(c.b) / 255, alpha: 1)
    }

    // MARK: الصور

    static func platformImage(_ image: UIImage, w: CGFloat, h: CGFloat, fit: String) -> UIImage {
        let target = CGSize(width: w, height: h)
        let renderer = UIGraphicsImageRenderer(size: target)
        return renderer.image { _ in
            UIColor.white.setFill()
            UIRectFill(CGRect(origin: .zero, size: target))
            switch fit {
            case "stretch":
                image.draw(in: CGRect(origin: .zero, size: target))
            case "fit":
                let scale = min(w / image.size.width, h / image.size.height)
                let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
                image.draw(in: CGRect(x: (w - size.width) / 2, y: (h - size.height) / 2,
                                      width: size.width, height: size.height))
            default: // fill
                let scale = max(w / image.size.width, h / image.size.height)
                let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
                image.draw(in: CGRect(x: (w - size.width) / 2, y: (h - size.height) / 2,
                                      width: size.width, height: size.height))
            }
        }
    }

    static func cropped(_ image: UIImage, ratio: CGFloat, anchor: String) -> UIImage {
        let w = image.size.width, h = image.size.height
        var cw = w, ch = w / ratio
        if ch > h { ch = h; cw = h * ratio }
        let center = anchorPoint(anchor, in: image.size)
        let originX = min(max(0, center.x - cw / 2), w - cw)
        let originY = min(max(0, center.y - ch / 2), h - ch)
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: cw, height: ch))
        return renderer.image { _ in
            image.draw(at: CGPoint(x: -originX, y: -originY))
        }
    }

    static func filteredBlended(_ image: UIImage, ciName: String, strength: Double) throws -> UIImage {
        guard let cg = image.cgImage, let filter = CIFilter(name: ciName) else {
            throw FWError.msg("فلتر غير متاح")
        }
        let input = CIImage(cgImage: cg)
        filter.setValue(input, forKey: kCIInputImageKey)
        switch ciName {
        case "CIGaussianBlur": filter.setValue(8, forKey: kCIInputRadiusKey)
        case "CIPixellate": filter.setValue(14, forKey: kCIInputScaleKey)
        case "CISepiaTone": filter.setValue(0.9, forKey: kCIInputIntensityKey)
        case "CISharpenLuminance": filter.setValue(1.4, forKey: kCIInputSharpnessKey)
        case "CIColorPosterize": filter.setValue(6, forKey: "inputLevels")
        case "CICrystallize": filter.setValue(18, forKey: kCIInputRadiusKey)
        case "CIPointillize": filter.setValue(14, forKey: kCIInputRadiusKey)
        case "CIColorMonochrome":
            filter.setValue(CIColor(red: 0.05, green: 0.48, blue: 0.43), forKey: "inputColor")
            filter.setValue(0.85, forKey: kCIInputIntensityKey)
        case "CIVibrance": filter.setValue(0.8, forKey: "inputAmount")
        case "CIGammaAdjust": filter.setValue(0.8, forKey: "inputPower")
        case "CIExposureAdjust": filter.setValue(0.5, forKey: "inputEV")
        case "CIHueAdjust": filter.setValue(0.6, forKey: "inputAngle")
        case "CITemperatureAndTint":
            filter.setValue(CIVector(x: 7500, y: 0), forKey: "inputNeutral")
            filter.setValue(CIVector(x: 5800, y: 0), forKey: "inputTargetNeutral")
        case "CIBloom":
            filter.setValue(12, forKey: kCIInputRadiusKey)
            filter.setValue(0.7, forKey: kCIInputIntensityKey)
        case "CIEdges": filter.setValue(2.5, forKey: kCIInputIntensityKey)
        default: break
        }
        guard let out = filter.outputImage else { throw FWError.msg("فشل تطبيق الفلتر") }
        let context = CIContext()
        let rect = input.extent
        guard let filteredCG = context.createCGImage(out, from: rect) else {
            throw FWError.msg("فشل تطبيق الفلتر")
        }
        let filtered = UIImage(cgImage: filteredCG)
        if strength >= 99 { return filtered }
        let renderer = UIGraphicsImageRenderer(size: image.size)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
            filtered.draw(in: CGRect(origin: .zero, size: image.size),
                          blendMode: .normal, alpha: CGFloat(strength / 100))
        }
    }

    static func runImage(preset: [String: String], inputs: [URL],
                         params: [String: String]) throws -> ToolResult {
        let op = preset["op"] ?? ""
        if inputs.isEmpty { throw FWError.msg("اختر صورة أولًا") }
        switch op {
        case "platformSize":
            let w = CGFloat(MegaEngine.presetInt(preset, "w", 1080))
            let h = CGFloat(MegaEngine.presetInt(preset, "h", 1080))
            var dests: [URL] = []
            for url in inputs {
                let image = try ImageTools.load(url)
                let out = platformImage(image, w: w, h: h, fit: preset["fit"] ?? "fill")
                dests.append(try ImageTools.save(out, base: url.lastPathComponent,
                                                 suffix: "بمقاس-جاهز",
                                                 format: preset["format"] ?? "جي بي إي جي",
                                                 quality: 0.92))
            }
            return ToolResult(files: dests, message: "جهّزنا \(dests.count) صورة بالمقاس المطلوب.")
        case "cropRatio":
            let url = try first(inputs)
            let ratio = CGFloat(MegaEngine.presetDouble(preset, "rw", 1)
                                / max(0.01, MegaEngine.presetDouble(preset, "rh", 1)))
            let out = cropped(try ImageTools.load(url), ratio: ratio,
                              anchor: preset["anchor"] ?? "center")
            let dest = try ImageTools.save(out, base: url.lastPathComponent, suffix: "مقصوصة", quality: 0.92)
            return ToolResult(files: [dest], message: "قصصنا الصورة بالنسبة والموضع المطلوبين.")
        case "filter":
            var dests: [URL] = []
            for url in inputs {
                let out = try filteredBlended(try ImageTools.load(url),
                                              ciName: preset["ci"] ?? "CIPhotoEffectMono",
                                              strength: MegaEngine.presetDouble(preset, "strength", 100))
                dests.append(try ImageTools.save(out, base: url.lastPathComponent,
                                                 suffix: "بفلتر", quality: 0.92))
            }
            return ToolResult(files: dests, message: "طبّقنا الفلتر على \(dests.count) صورة.")
        case "look":
            var dests: [URL] = []
            for url in inputs {
                let out = try ImageTools.adjusted(try ImageTools.load(url),
                                                  bright: MegaEngine.presetDouble(preset, "bright"),
                                                  contrast: MegaEngine.presetDouble(preset, "contrast", 100),
                                                  sat: MegaEngine.presetDouble(preset, "sat", 100),
                                                  sharp: MegaEngine.presetDouble(preset, "sharp"))
                dests.append(try ImageTools.save(out, base: url.lastPathComponent,
                                                 suffix: "بمظهر", quality: 0.92))
            }
            return ToolResult(files: dests, message: "طبّقنا المظهر الجاهز على \(dests.count) صورة.")
        case "watermarkPos":
            let textValue = MegaEngine.str(params, "text", "حقوقي محفوظة")
            let opacity = CGFloat(MegaEngine.presetDouble(preset, "opacity", 35)) / 100
            var dests: [URL] = []
            for url in inputs {
                let image = try ImageTools.load(url)
                let renderer = UIGraphicsImageRenderer(size: image.size)
                let out = renderer.image { _ in
                    image.draw(in: CGRect(origin: .zero, size: image.size))
                    let fontSize = max(22, image.size.width / 18)
                    let attrs: [NSAttributedString.Key: Any] = [
                        .font: UIFont.boldSystemFont(ofSize: fontSize),
                        .foregroundColor: UIColor.white.withAlphaComponent(opacity),
                        .strokeColor: UIColor.black.withAlphaComponent(opacity * 0.6),
                        .strokeWidth: -2,
                    ]
                    let label = textValue as NSString
                    let labelSize = label.size(withAttributes: attrs)
                    let center = anchorPoint(preset["anchor"] ?? "center", in: image.size)
                    label.draw(at: CGPoint(x: center.x - labelSize.width / 2,
                                           y: center.y - labelSize.height / 2),
                               withAttributes: attrs)
                }
                dests.append(try ImageTools.save(out, base: url.lastPathComponent,
                                                 suffix: "بعلامة-مائية", quality: 0.92))
            }
            return ToolResult(files: dests, message: "وضعنا العلامة المائية على \(dests.count) صورة.")
        case "textPos":
            let url = try first(inputs)
            let image = try ImageTools.load(url)
            let textValue = MegaEngine.str(params, "text", "عنواني")
            let renderer = UIGraphicsImageRenderer(size: image.size)
            let out = renderer.image { _ in
                image.draw(in: CGRect(origin: .zero, size: image.size))
                let fontSize = max(26, image.size.width / 14)
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.boldSystemFont(ofSize: fontSize),
                    .foregroundColor: uiColor(hex: preset["hex"] ?? "#FFFFFF"),
                    .strokeColor: UIColor.black.withAlphaComponent(0.45),
                    .strokeWidth: -2,
                ]
                let label = textValue as NSString
                let labelSize = label.size(withAttributes: attrs)
                let center = anchorPoint(preset["anchor"] ?? "bottom", in: image.size)
                label.draw(at: CGPoint(x: center.x - labelSize.width / 2,
                                       y: center.y - labelSize.height / 2),
                           withAttributes: attrs)
            }
            let dest = try ImageTools.save(out, base: url.lastPathComponent, suffix: "بنص", quality: 0.92)
            return ToolResult(files: [dest], message: "كتبنا النص على الصورة.")
        case "border":
            let width = CGFloat(MegaEngine.presetInt(preset, "width", 16))
            var dests: [URL] = []
            for url in inputs {
                let image = try ImageTools.load(url)
                let size = CGSize(width: image.size.width + width * 2,
                                  height: image.size.height + width * 2)
                let renderer = UIGraphicsImageRenderer(size: size)
                let out = renderer.image { _ in
                    uiColor(hex: preset["hex"] ?? "#FFFFFF").setFill()
                    UIRectFill(CGRect(origin: .zero, size: size))
                    image.draw(in: CGRect(x: width, y: width,
                                          width: image.size.width, height: image.size.height))
                }
                dests.append(try ImageTools.save(out, base: url.lastPathComponent,
                                                 suffix: "بإطار", quality: 0.92))
            }
            return ToolResult(files: dests, message: "أضفنا الإطار إلى \(dests.count) صورة.")
        case "rounded":
            let radius = CGFloat(MegaEngine.presetInt(preset, "radius", 32))
            var dests: [URL] = []
            for url in inputs {
                let image = try ImageTools.load(url)
                let renderer = UIGraphicsImageRenderer(size: image.size)
                let out = renderer.image { _ in
                    let path = UIBezierPath(roundedRect: CGRect(origin: .zero, size: image.size),
                                            cornerRadius: radius)
                    path.addClip()
                    image.draw(in: CGRect(origin: .zero, size: image.size))
                }
                dests.append(try ImageTools.save(out, base: url.lastPathComponent,
                                                 suffix: "بزوايا-دائرية", format: "بي إن جي"))
            }
            return ToolResult(files: dests, message: "دوّرنا زوايا \(dests.count) صورة.")
        case "compressPreset":
            let quality = CGFloat(MegaEngine.presetDouble(preset, "quality", 70)) / 100
            let scale = CGFloat(MegaEngine.presetDouble(preset, "scale", 100)) / 100
            var dests: [URL] = []
            var notes: [String] = []
            for url in inputs {
                var image = try ImageTools.load(url)
                if scale < 1 { image = ImageTools.scaled(image, factor: scale) }
                let dest = try ImageTools.save(image, base: url.lastPathComponent,
                                               suffix: "مضغوطة", quality: quality)
                dests.append(dest)
                notes.append("\(url.lastPathComponent): من \(Fmt.size(Fmt.size(of: url))) إلى \(Fmt.size(Fmt.size(of: dest)))")
            }
            return ToolResult(files: dests, message: notes.joined(separator: "\n"))
        case "targetKB":
            let url = try first(inputs)
            let dest = try ImageTools.targetSize(try ImageTools.load(url),
                                                 kb: MegaEngine.presetInt(preset, "kb", 500))
            return ToolResult(files: [dest],
                              message: "وصلنا بالصورة إلى \(Fmt.size(Fmt.size(of: dest))).")
        case "convertPreset":
            var dests: [URL] = []
            for url in inputs {
                let image = try ImageTools.load(url)
                dests.append(try ImageTools.save(image, base: url.lastPathComponent,
                                                 suffix: "محولة",
                                                 format: preset["format"] ?? "جي بي إي جي",
                                                 quality: CGFloat(MegaEngine.presetDouble(preset, "quality", 90)) / 100))
            }
            return ToolResult(files: dests, message: "حوّلنا \(dests.count) صورة إلى الصيغة المطلوبة.")
        case "rotateAngle":
            let angle = CGFloat(MegaEngine.presetDouble(preset, "angle", 90)) * .pi / 180
            var dests: [URL] = []
            for url in inputs {
                let image = try ImageTools.load(url)
                let newW = abs(image.size.width * cos(angle)) + abs(image.size.height * sin(angle))
                let newH = abs(image.size.width * sin(angle)) + abs(image.size.height * cos(angle))
                let size = CGSize(width: newW, height: newH)
                let renderer = UIGraphicsImageRenderer(size: size)
                let out = renderer.image { ctx in
                    let cg = ctx.cgContext
                    cg.translateBy(x: size.width / 2, y: size.height / 2)
                    cg.rotate(by: angle)
                    image.draw(in: CGRect(x: -image.size.width / 2, y: -image.size.height / 2,
                                          width: image.size.width, height: image.size.height))
                }
                dests.append(try ImageTools.save(out, base: url.lastPathComponent,
                                                 suffix: "مدورة", format: "بي إن جي"))
            }
            return ToolResult(files: dests, message: "دوّرنا \(dests.count) صورة.")
        case "scalePercent":
            let factor = CGFloat(MegaEngine.presetDouble(preset, "percent", 50)) / 100
            var dests: [URL] = []
            for url in inputs {
                let out = ImageTools.scaled(try ImageTools.load(url), factor: factor)
                dests.append(try ImageTools.save(out, base: url.lastPathComponent,
                                                 suffix: "بمقاس-جديد", quality: 0.92))
            }
            return ToolResult(files: dests, message: "غيّرنا مقاس \(dests.count) صورة.")
        case "gridPreset":
            if inputs.count < 2 { throw FWError.msg("اختر صورتين على الأقل") }
            let images = try inputs.map { try ImageTools.load($0) }
            let grid = ImageTools.grid(images: images,
                                       cols: MegaEngine.presetInt(preset, "cols", 2),
                                       gap: CGFloat(MegaEngine.presetInt(preset, "gap", 12)))
            let dest = try ImageTools.save(grid, base: "شبكة-صور", suffix: "", quality: 0.92)
            return ToolResult(files: [dest], message: "دمجنا \(inputs.count) صورة في شبكة.")
        case "splitTiles":
            let url = try first(inputs)
            let image = try ImageTools.load(url)
            let cols = max(1, MegaEngine.presetInt(preset, "cols", 2))
            let rows = max(1, MegaEngine.presetInt(preset, "rows", 2))
            let tileW = image.size.width / CGFloat(cols)
            let tileH = image.size.height / CGFloat(rows)
            var dests: [URL] = []
            for row in 0..<rows {
                for col in 0..<cols {
                    let renderer = UIGraphicsImageRenderer(size: CGSize(width: tileW, height: tileH))
                    let tile = renderer.image { _ in
                        image.draw(at: CGPoint(x: -CGFloat(col) * tileW, y: -CGFloat(row) * tileH))
                    }
                    dests.append(try ImageTools.save(tile, base: url.lastPathComponent,
                                                     suffix: "جزء-\(row * cols + col + 1)", quality: 0.92))
                }
            }
            return ToolResult(files: dests, message: "قسّمنا الصورة إلى \(dests.count) جزء.")
        case "thumbWidth":
            let width = CGFloat(MegaEngine.presetInt(preset, "w", 256))
            var dests: [URL] = []
            for url in inputs {
                let image = try ImageTools.load(url)
                let height = image.size.height * width / max(1, image.size.width)
                let out = ImageTools.resized(image, to: CGSize(width: width, height: height))
                dests.append(try ImageTools.save(out, base: url.lastPathComponent,
                                                 suffix: "مصغرة", quality: 0.9))
            }
            return ToolResult(files: dests, message: "صنعنا \(dests.count) مصغرة.")
        default:
            throw FWError.msg("إعداد صورة غير معروف")
        }
    }

    // MARK: المستندات

    static func overlayPDF(_ url: URL, suffix: String,
                           draw: @escaping (Int, CGSize, Int) -> Void) throws -> URL {
        let doc = try PDFTools.open(url)
        let pageCount = doc.pageCount
        let data = PDFTools.redraw(doc) { index, size in
            draw(index, size, pageCount)
        }
        let dest = Files.outputURL(base: url.lastPathComponent, suffix: suffix, ext: "pdf")
        try Files.write(data, to: dest)
        return dest
    }

    static func drawCentered(_ text: String, center: CGPoint, fontSize: CGFloat,
                             color: UIColor, rotated: Bool = false) {
        guard let cg = UIGraphicsGetCurrentContext() else { return }
        cg.saveGState()
        cg.translateBy(x: center.x, y: center.y)
        if rotated { cg.rotate(by: -0.55) }
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.boldSystemFont(ofSize: fontSize),
            .foregroundColor: color,
        ]
        let label = text as NSString
        let size = label.size(withAttributes: attrs)
        label.draw(at: CGPoint(x: -size.width / 2, y: -size.height / 2), withAttributes: attrs)
        cg.restoreGState()
    }

    static func runPDF(preset: [String: String], inputs: [URL],
                       params: [String: String]) throws -> ToolResult {
        let op = preset["op"] ?? ""
        switch op {
        case "pageSize":
            let url = try first(inputs)
            var w = CGFloat(MegaEngine.presetInt(preset, "w", 595))
            var h = CGFloat(MegaEngine.presetInt(preset, "h", 842))
            if preset["orient"] == "landscape" && w < h { swap(&w, &h) }
            if preset["orient"] == "portrait" && w > h { swap(&w, &h) }
            let doc = try PDFTools.open(url)
            let target = CGSize(width: w, height: h)
            let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: target))
            let data = renderer.pdfData { ctx in
                for i in 0..<doc.pageCount {
                    guard let page = doc.page(at: i) else { continue }
                    let bounds = page.bounds(for: .mediaBox)
                    ctx.beginPage(withBounds: CGRect(origin: .zero, size: target), pageInfo: [:])
                    let cg = ctx.cgContext
                    let scale = min(target.width / bounds.width, target.height / bounds.height)
                    let pw = bounds.width * scale
                    let ph = bounds.height * scale
                    cg.saveGState()
                    cg.translateBy(x: (target.width - pw) / 2, y: (target.height + ph) / 2)
                    cg.scaleBy(x: scale, y: -scale)
                    page.draw(with: .mediaBox, to: cg)
                    cg.restoreGState()
                }
            }
            let dest = Files.outputURL(base: url.lastPathComponent, suffix: "بمقاس-جاهز", ext: "pdf")
            try Files.write(data, to: dest)
            return ToolResult(files: [dest], message: "وحّدنا مقاس الصفحات كما طلبت.")
        case "fromImagesPreset":
            if inputs.isEmpty { throw FWError.msg("اختر صورة واحدة على الأقل") }
            let w = CGFloat(MegaEngine.presetInt(preset, "w", 595))
            let h = CGFloat(MegaEngine.presetInt(preset, "h", 842))
            let quality = CGFloat(MegaEngine.presetDouble(preset, "quality", 85)) / 100
            let size = CGSize(width: w, height: h)
            let doc = PDFDocument()
            for url in inputs {
                var image = try ImageTools.load(url)
                if quality < 0.99, let data = image.jpegData(compressionQuality: quality),
                   let recompressed = UIImage(data: data) {
                    image = recompressed
                }
                let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: size))
                let data = renderer.pdfData { ctx in
                    ctx.beginPage()
                    let margin: CGFloat = 24
                    let avail = CGSize(width: size.width - margin * 2, height: size.height - margin * 2)
                    let scale = min(avail.width / image.size.width, avail.height / image.size.height)
                    let pw = image.size.width * scale
                    let ph = image.size.height * scale
                    image.draw(in: CGRect(x: (size.width - pw) / 2, y: (size.height - ph) / 2,
                                          width: pw, height: ph))
                }
                guard let page = PDFDocument(data: data)?.page(at: 0) else {
                    throw FWError.msg("تعذر إنشاء صفحة من صورة")
                }
                doc.insert(page, at: doc.pageCount)
            }
            let dest = try PDFTools.save(doc, base: inputs[0].lastPathComponent, suffix: "مستند")
            return ToolResult(files: [dest], message: "حوّلنا \(inputs.count) صورة إلى مستند.")
        case "watermarkPos":
            let url = try first(inputs)
            let textValue = MegaEngine.str(params, "text", "نسخة خاصة")
            let opacity = CGFloat(MegaEngine.presetDouble(preset, "opacity", 30)) / 100
            let anchor = preset["anchor"] ?? "center"
            let dest = try overlayPDF(url, suffix: "بعلامة-مائية") { _, size, _ in
                drawCentered(textValue, center: anchorPoint(anchor, in: size),
                             fontSize: 44, color: UIColor.gray.withAlphaComponent(opacity),
                             rotated: anchor == "center")
            }
            return ToolResult(files: [dest], message: "وضعنا العلامة المائية على كل الصفحات.")
        case "stamp", "stampFirst":
            let url = try first(inputs)
            let textValue = preset["text"] ?? "معتمد"
            let anchor = preset["anchor"] ?? "bottomRight"
            let colorName = preset["color"] ?? "أحمر"
            let onlyFirst = op == "stampFirst"
            let dest = try overlayPDF(url, suffix: "مختوم") { index, size, _ in
                guard !onlyFirst || index == 0 else { return }
                let center = anchorPoint(anchor, in: size)
                let color = ImageTools.color(named: colorName)
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.boldSystemFont(ofSize: 26),
                    .foregroundColor: color.withAlphaComponent(0.9),
                ]
                let label = textValue as NSString
                let labelSize = label.size(withAttributes: attrs)
                let rect = CGRect(x: center.x - labelSize.width / 2 - 16,
                                  y: center.y - labelSize.height / 2 - 8,
                                  width: labelSize.width + 32, height: labelSize.height + 16)
                color.withAlphaComponent(0.9).setStroke()
                let path = UIBezierPath(roundedRect: rect, cornerRadius: 8)
                path.lineWidth = 2.2
                path.stroke()
                label.draw(at: CGPoint(x: rect.minX + 16, y: rect.minY + 8), withAttributes: attrs)
            }
            return ToolResult(files: [dest], message: "ختمنا المستند.")
        case "pageNumbersPreset":
            let url = try first(inputs)
            let pos = preset["pos"] ?? "أسفل الوسط"
            let format = preset["format"] ?? "plain"
            let start = Int(MegaEngine.num(params, "start", 1))
            let dest = try overlayPDF(url, suffix: "مرقم") { index, size, total in
                let number = start + index
                let labelText: String
                switch format {
                case "dashes": labelText = "- \(number) -"
                case "word": labelText = "صفحة \(number)"
                case "ofTotal": labelText = "\(number) / \(total)"
                case "roman": labelText = MegaCalcEngine.roman(max(1, number)).lowercased()
                case "arabicDigits":
                    let digits = Array("٠١٢٣٤٥٦٧٨٩")
                    labelText = String(String(number).map { digits[Int(String($0)) ?? 0] })
                default: labelText = String(number)
                }
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.systemFont(ofSize: 13),
                    .foregroundColor: UIColor.darkGray,
                ]
                let label = labelText as NSString
                let labelSize = label.size(withAttributes: attrs)
                let x: CGFloat
                let y: CGFloat
                switch pos {
                case "أسفل اليسار": x = 36; y = size.height - 40
                case "أسفل اليمين": x = size.width - 36 - labelSize.width; y = size.height - 40
                case "أعلى الوسط": x = (size.width - labelSize.width) / 2; y = 24
                case "أعلى اليسار": x = 36; y = 24
                case "أعلى اليمين": x = size.width - 36 - labelSize.width; y = 24
                default: x = (size.width - labelSize.width) / 2; y = size.height - 40
                }
                label.draw(at: CGPoint(x: x, y: y), withAttributes: attrs)
            }
            return ToolResult(files: [dest], message: "رقّمنا الصفحات بالصيغة المطلوبة.")
        case "rotateScope":
            let url = try first(inputs)
            let doc = try PDFTools.open(url)
            let angle = MegaEngine.presetInt(preset, "angle", 90)
            let pages: [Int]
            switch preset["scope"] ?? "all" {
            case "odd": pages = Array(stride(from: 0, to: doc.pageCount, by: 2))
            case "even": pages = Array(stride(from: 1, to: doc.pageCount, by: 2))
            case "first": pages = [0]
            case "last": pages = [doc.pageCount - 1]
            default: pages = Array(0..<doc.pageCount)
            }
            for i in pages {
                if let page = doc.page(at: i) {
                    page.rotation = (page.rotation + angle) % 360
                }
            }
            let dest = try PDFTools.save(doc, base: url.lastPathComponent, suffix: "مدور")
            return ToolResult(files: [dest], message: "دوّرنا الصفحات المطلوبة.")
        case "extractPreset":
            let url = try first(inputs)
            let doc = try PDFTools.open(url)
            let total = doc.pageCount
            let pages: [Int]
            switch preset["mode"] ?? "first" {
            case "first": pages = [0]
            case "last": pages = [total - 1]
            case "odd": pages = Array(stride(from: 0, to: total, by: 2))
            case "even": pages = Array(stride(from: 1, to: total, by: 2))
            case "firstHalf": pages = Array(0..<max(1, total / 2))
            case "secondHalf": pages = Array(max(1, total / 2)..<total)
            case "first3": pages = Array(0..<min(3, total))
            case "last3": pages = Array(max(0, total - 3)..<total)
            case "dropFirst":
                guard total > 1 else { throw FWError.msg("المستند صفحة واحدة") }
                pages = Array(1..<total)
            case "dropLast":
                guard total > 1 else { throw FWError.msg("المستند صفحة واحدة") }
                pages = Array(0..<(total - 1))
            case "every2": pages = Array(stride(from: 0, to: total, by: 2))
            case "every3": pages = Array(stride(from: 0, to: total, by: 3))
            default: pages = [0]
            }
            let dest = try PDFTools.subset(url, pages: pages, suffix: "صفحات-مستخرجة")
            return ToolResult(files: [dest], message: "استخرجنا \(pages.count) صفحة.")
        case "splitEvery":
            let url = try first(inputs)
            let doc = try PDFTools.open(url)
            let n = max(1, MegaEngine.presetInt(preset, "n", 2))
            var dests: [URL] = []
            var index = 0
            var part = 1
            while index < doc.pageCount {
                let pages = Array(index..<min(index + n, doc.pageCount))
                dests.append(try PDFTools.subset(url, pages: pages, suffix: "جزء-\(part)"))
                index += n
                part += 1
            }
            return ToolResult(files: dests, message: "قسّمنا المستند إلى \(dests.count) جزء.")
        case "cropMarginPreset":
            let url = try first(inputs)
            let dest = try PDFTools.cropMargins(url,
                                                percent: CGFloat(MegaEngine.presetDouble(preset, "percent", 8)))
            return ToolResult(files: [dest], message: "قصصنا هوامش الصفحات.")
        case "blankPreset":
            let url = try first(inputs)
            let doc = try PDFTools.open(url)
            let count = MegaEngine.presetInt(preset, "count", 1)
            let after: Int
            switch preset["place"] ?? "end" {
            case "start": after = 0
            case "afterFirst": after = 1
            case "middle": after = doc.pageCount / 2
            default: after = doc.pageCount
            }
            let dest = try PDFTools.addBlankPages(url, count: count, after: after)
            return ToolResult(files: [dest], message: "أضفنا الصفحات الفارغة.")
        case "toImagesPreset":
            let url = try first(inputs)
            let dests = try PDFTools.toImages(url, format: preset["format"] ?? "جي بي إي جي",
                                              dpi: preset["dpi"] ?? "عالية")
            return ToolResult(files: dests, message: "حوّلنا \(dests.count) صفحة إلى صور.")
        case "compressPreset":
            let url = try first(inputs)
            let (dest, note) = try PDFTools.compress(url, level: preset["level"] ?? "متوسط")
            return ToolResult(files: [dest], message: note)
        case "headerTemplate":
            let url = try first(inputs)
            let dest = try PDFTools.headerFooter(url, header: preset["header"] ?? "",
                                                 footer: preset["footer"] ?? "")
            return ToolResult(files: [dest], message: "أضفنا الرأس والتذييل الجاهزين.")
        default:
            throw FWError.msg("إعداد مستند غير معروف")
        }
    }

    // MARK: الملفات

    static func runFile(preset: [String: String], inputs: [URL],
                        params: [String: String]) throws -> ToolResult {
        let op = preset["op"] ?? ""
        switch op {
        case "zipLevel":
            if inputs.isEmpty { throw FWError.msg("اختر ملفات للضغط") }
            let data = try ZipTools.create(files: inputs,
                                           level: MegaEngine.presetInt(preset, "level", 2))
            let name = Files.sanitize(MegaEngine.str(params, "name", "أرشيف"))
            let archive = Files.uniqueURL(in: Files.library,
                                          name: name.hasSuffix(".zip") ? name : name + ".zip")
            try Files.write(data, to: archive)
            return ToolResult(files: [archive],
                              message: "أنشأنا الأرشيف من \(inputs.count) ملف بحجم \(Fmt.size(Fmt.size(of: archive))).")
        case "splitMB":
            let url = try first(inputs)
            let mb = max(1, MegaEngine.presetInt(preset, "mb", 10))
            let parts = try ZipTools.split(file: url, partBytes: mb * 1024 * 1024, to: Files.library)
            return ToolResult(files: parts, message: "قسّمنا الملف إلى \(parts.count) جزء مرقم.")
        case "fileHash":
            if inputs.isEmpty { throw FWError.msg("اختر ملفًا أولًا") }
            var lines: [String] = []
            for url in inputs {
                let data = try Data(contentsOf: url)
                let digest = MegaTextEngine.hashData(data, algo: preset["algo"] ?? "sha256")
                lines.append("\(url.lastPathComponent)\n\(MegaTextEngine.formatHash(digest, format: "hex"))")
            }
            return ToolResult(message: "هذه بصمات ملفاتك.", text: lines.joined(separator: "\n\n"))
        case "renamePattern":
            if inputs.isEmpty { throw FWError.msg("اختر ملفات أولًا") }
            let pattern = preset["pattern"] ?? "ملف-{n}"
            var renamed: [URL] = []
            var number = Int(MegaEngine.num(params, "start", 1))
            for url in inputs {
                let ext = url.pathExtension
                var name = pattern
                    .replacingOccurrences(of: "{n}", with: String(number))
                    .replacingOccurrences(of: "{date}", with: Fmt.stamp())
                    .replacingOccurrences(of: "{name}", with: url.deletingPathExtension().lastPathComponent)
                if !ext.isEmpty && !name.hasSuffix("." + ext) { name += "." + ext }
                let dest = Files.uniqueURL(in: url.deletingLastPathComponent(),
                                           name: Files.sanitize(name))
                if dest.path != url.path {
                    try FileManager.default.moveItem(at: url, to: dest)
                }
                renamed.append(dest)
                number += 1
            }
            return ToolResult(files: renamed, message: "أعدنا تسمية \(renamed.count) ملف بالنمط المطلوب.")
        case "textConvert":
            let url = try first(inputs)
            return try convertTextFile(url, from: preset["from"] ?? "txt", to: preset["to"] ?? "pdf")
        case "findExtension":
            let ext = (preset["ext"] ?? "").lowercased()
            let found = Files.allFiles(under: Files.library)
                .filter { $0.pathExtension.lowercased() == ext }
                .sorted { Fmt.size(of: $0) > Fmt.size(of: $1) }
            if found.isEmpty {
                return ToolResult(message: "لا ملفات بهذا الامتداد.", text: "المكتبة بلا ملفات بامتداد \(ext).")
            }
            let lines = found.prefix(100).map {
                "\($0.lastPathComponent) — \(Fmt.size(Fmt.size(of: $0)))"
            }
            return ToolResult(message: "وجدنا \(found.count) ملفًا.", text: lines.joined(separator: "\n"))
        case "libraryReport":
            return libraryReport(mode: preset["mode"] ?? "stats")
        default:
            throw FWError.msg("إعداد ملف غير معروف")
        }
    }

    static func convertTextFile(_ url: URL, from: String, to: String) throws -> ToolResult {
        let body: String
        if from == "pdf" {
            body = try PDFTools.pageTexts(url).joined(separator: "\n\n")
        } else {
            guard let content = try? String(contentsOf: url, encoding: .utf8) else {
                throw FWError.msg("تعذر قراءة الملف كنص")
            }
            body = content
        }
        let title = url.deletingPathExtension().lastPathComponent
        switch to {
        case "pdf":
            let plain: String
            switch from {
            case "html":
                plain = try MegaTextEngine.runTextOp(preset: ["mode": "htmlToText"], text: body).text ?? body
            case "json", "csv", "xml":
                plain = body
            default:
                plain = body
            }
            let dest = try PDFTools.fromText(title: title, body: plain, fontSize: 16)
            return ToolResult(files: [dest], message: "حوّلنا الملف إلى مستند.")
        case "html":
            let mode = from == "md" ? "mdToHtml" : "textToHtml"
            let result = try MegaTextEngine.runTextOp(preset: ["mode": mode], text: body)
            let dest = Files.outputURL(base: title, suffix: "صفحة", ext: "html")
            try Files.write(Data((result.text ?? body).utf8), to: dest)
            return ToolResult(files: [dest], message: "حوّلنا الملف إلى صفحة ويب.")
        case "md":
            let result = from == "html"
                ? try MegaTextEngine.runTextOp(preset: ["mode": "htmlToMd"], text: body)
                : nil
            let dest = Files.outputURL(base: title, suffix: "مزخرف", ext: "md")
            try Files.write(Data((result?.text ?? body).utf8), to: dest)
            return ToolResult(files: [dest], message: "حوّلنا الملف إلى نص مزخرف.")
        case "json":
            let mode = from == "csv" ? "csvToJson" : from == "xml" ? "xmlToJson" : "jsonPretty"
            let result = try MegaTextEngine.runTextOp(preset: ["mode": mode], text: body)
            let dest = Files.outputURL(base: title, suffix: "بيانات", ext: "json")
            try Files.write(Data((result.text ?? body).utf8), to: dest)
            return ToolResult(files: [dest], message: "حوّلنا الملف إلى بيانات منظمة.")
        case "csv":
            let result = try MegaTextEngine.runTextOp(preset: ["mode": "jsonToCsv"], text: body)
            let dest = Files.outputURL(base: title, suffix: "جدول", ext: "csv")
            try Files.write(Data((result.text ?? body).utf8), to: dest)
            return ToolResult(files: [dest], message: "حوّلنا الملف إلى جدول بفواصل.")
        case "xml":
            let result = try MegaTextEngine.runTextOp(preset: ["mode": "jsonToXml"], text: body)
            let dest = Files.outputURL(base: title, suffix: "وصفي", ext: "xml")
            try Files.write(Data((result.text ?? body).utf8), to: dest)
            return ToolResult(files: [dest], message: "حوّلنا الملف إلى صيغة وصفية.")
        default:
            let plain: String
            if from == "html" {
                plain = try MegaTextEngine.runTextOp(preset: ["mode": "htmlToText"], text: body).text ?? body
            } else {
                plain = body
            }
            let dest = Files.outputURL(base: title, suffix: "نص", ext: "txt")
            try Files.write(Data(plain.utf8), to: dest)
            return ToolResult(files: [dest], message: "حوّلنا الملف إلى نص عادي.")
        }
    }

    static func libraryReport(mode: String) -> ToolResult {
        let files = Files.allFiles(under: Files.library)
        if files.isEmpty {
            return ToolResult(message: "المكتبة فارغة.", text: "لا توجد ملفات بعد.")
        }
        switch mode {
        case "largest20":
            let sorted = files.sorted { Fmt.size(of: $0) > Fmt.size(of: $1) }
            return ToolResult(message: "هذه أكبر ملفاتك.",
                              text: sorted.prefix(20).map {
                                  "\($0.lastPathComponent) — \(Fmt.size(Fmt.size(of: $0)))"
                              }.joined(separator: "\n"))
        case "newest20", "oldest20":
            let dated = files.map { url -> (URL, Date) in
                let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?
                    .contentModificationDate ?? Date.distantPast
                return (url, date)
            }.sorted { mode == "newest20" ? $0.1 > $1.1 : $0.1 < $1.1 }
            return ToolResult(message: "هذا تقرير المكتبة.",
                              text: dated.prefix(20).map {
                                  "\($0.0.lastPathComponent) — \(Fmt.date($0.1))"
                              }.joined(separator: "\n"))
        case "byType":
            var counts: [String: Int] = [:]
            for url in files { counts[url.pathExtension.lowercased(), default: 0] += 1 }
            return ToolResult(message: "هذا توزيع المكتبة بالأنواع.",
                              text: counts.sorted { $0.value > $1.value }
                                .map { "\($0.key.isEmpty ? "بلا امتداد" : $0.key): \($0.value)" }
                                .joined(separator: "\n"))
        case "byMonth":
            var counts: [String: Int] = [:]
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM"
            for url in files {
                let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?
                    .contentModificationDate ?? Date()
                counts[formatter.string(from: date), default: 0] += 1
            }
            return ToolResult(message: "هذا توزيع المكتبة بالأشهر.",
                              text: counts.sorted { $0.key > $1.key }
                                .map { "\($0.key): \($0.value)" }.joined(separator: "\n"))
        case "empty":
            let empty = files.filter { Fmt.size(of: $0) == 0 }
            return ToolResult(message: "هذه الملفات الفارغة.",
                              text: empty.isEmpty ? "لا ملفات فارغة."
                                : empty.map { $0.lastPathComponent }.joined(separator: "\n"))
        case "noExt":
            let found = files.filter { $0.pathExtension.isEmpty }
            return ToolResult(message: "هذه ملفات بلا امتداد.",
                              text: found.isEmpty ? "كل الملفات لها امتداد."
                                : found.map { $0.lastPathComponent }.joined(separator: "\n"))
        default:
            let total = files.reduce(Int64(0)) { $0 + Fmt.size(of: $1) }
            return ToolResult(message: "هذا إحصاء مكتبتك.",
                              text: "الملفات: \(files.count)\nالحجم الكلي: \(Fmt.size(total))\nالمتوسط: \(Fmt.size(total / Int64(max(1, files.count))))")
        }
    }

    // MARK: القوالب

    static func runTemplate(preset: [String: String], text: String) throws -> ToolResult {
        let fields = (preset["fields"] ?? "").split(separator: "|").map(String.init)
        let values = text.components(separatedBy: "\n")
        var body = ""
        for (index, field) in fields.enumerated() {
            let value = index < values.count ? values[index] : ""
            body += "\(field): \(value.isEmpty ? "____________" : value)\n\n"
        }
        let title = preset["title"] ?? "قالب"
        if preset["format"] == "pdf" {
            let dest = try PDFTools.fromText(title: title, body: body, fontSize: 17)
            return ToolResult(files: [dest], message: "ولّدنا قالب \(title) مستندًا جاهزًا.")
        }
        let dest = Files.outputURL(base: title, suffix: "قالب", ext: "txt")
        try Files.write(Data("\(title)\n\n\(body)".utf8), to: dest)
        return ToolResult(files: [dest], message: "ولّدنا قالب \(title) نصًا جاهزًا.", text: body)
    }

    // MARK: الوصفات المركبة

    static func runRecipe(preset: [String: String], inputs: [URL],
                          params: [String: String]) async throws -> ToolResult {
        let code = preset["code"] ?? ""
        switch code {
        case "assignmentPhotos":
            var compressed: [URL] = []
            for url in inputs {
                let image = try ImageTools.load(url)
                let scaled = ImageTools.scaled(image, factor: 0.7)
                compressed.append(try ImageTools.save(scaled, base: url.lastPathComponent,
                                                      suffix: "جاهزة-للإرسال", quality: 0.65))
            }
            let dest = try PDFTools.fromImages(compressed, sizeName: "أربعة", quality: 0.8)
            return ToolResult(files: [dest] + compressed,
                              message: "جهّزنا صور الواجب مضغوطة وجمعناها في مستند للإرسال.")
        case "imagesPdfCompress":
            let doc = try PDFTools.fromImages(inputs, sizeName: "أربعة", quality: 0.75)
            let (dest, note) = try PDFTools.compress(doc, level: "متوسط")
            return ToolResult(files: [dest], message: "حوّلنا الصور إلى مستند وضغطناه. \(note)")
        case "pdfWatermarkProtect":
            let url = try first(inputs)
            let textValue = MegaEngine.str(params, "text", "نسخة خاصة")
            let marked = try PDFTools.watermarkText(url, text: textValue, opacity: 0.25, fontSize: 48)
            let dest = try PDFTools.protect(marked, password: textValue)
            return ToolResult(files: [dest],
                              message: "وضعنا العلامة وحمينا المستند بكلمة النص المدخل، احفظها جيدًا.")
        case "pdfNumberHeader":
            let url = try first(inputs)
            let numbered = try PDFTools.pageNumbers(url, pos: "أسفل الوسط", start: 1)
            let dest = try PDFTools.headerFooter(numbered, header: "ENERGY", footer: "نسخة مرتبة")
            return ToolResult(files: [dest], message: "رقّمنا الصفحات وأضفنا رأسًا وتذييلًا.")
        case "pdfCompressZip":
            let url = try first(inputs)
            let (compressed, note) = try PDFTools.compress(url, level: "متوسط")
            let data = try ZipTools.create(files: [compressed], level: 3)
            let archive = Files.uniqueURL(in: Files.library, name: "مستند-مضغوط.zip")
            try Files.write(data, to: archive)
            return ToolResult(files: [archive, compressed], message: "ضغطنا المستند وأرشفناه. \(note)")
        case "pdfTextSummary":
            let url = try first(inputs)
            let text = try PDFTools.pageTexts(url).joined(separator: "\n")
            let summary = AIEngine.summarize(text, ratio: 30, style: "points")
            let dest = Files.outputURL(base: url.lastPathComponent, suffix: "ملخص", ext: "txt")
            try Files.write(Data(summary.utf8), to: dest)
            return ToolResult(files: [dest], message: "استخرجنا النص ولخّصناه على الجهاز.", text: summary)
        case "imageClean":
            var dests: [URL] = []
            for url in inputs {
                let image = try ImageTools.load(url)
                dests.append(try ImageTools.save(image, base: url.lastPathComponent,
                                                 suffix: "نظيفة", quality: 0.95))
            }
            return ToolResult(files: dests, message: "أزلنا بيانات الموقع والجهاز من \(dests.count) صورة.")
        case "imageSquarePlatform":
            let url = try first(inputs)
            let image = try ImageTools.load(url)
            let out = platformImage(image, w: 1080, h: 1080, fit: "fill")
            let dest = try ImageTools.save(out, base: url.lastPathComponent,
                                           suffix: "مربعة", quality: 0.92)
            return ToolResult(files: [dest], message: "جهّزنا صورة مربعة للمنصات.")
        case "videoLight":
            let url = try first(inputs)
            let (dest, note) = try await MediaTools.compressVideo(url, quality: "منخفضة")
            return ToolResult(files: [dest], message: "جهّزنا مقطعًا خفيفًا للإرسال. \(note)")
        case "videoAudioSummary":
            let url = try first(inputs)
            let audio = try await MediaTools.extractAudio(url)
            let transcript = try await AIEngine.transcribe(audio)
            let summary = AIEngine.summarize(transcript, ratio: 30, style: "points")
            let dest = Files.outputURL(base: url.lastPathComponent, suffix: "ملخص-صوت", ext: "txt")
            try Files.write(Data(summary.utf8), to: dest)
            return ToolResult(files: [dest, audio], message: "استخرجنا الصوت وفرّغناه ولخّصناه.", text: summary)
        case "lecturesArchive":
            var renamed: [URL] = []
            for (index, url) in inputs.enumerated() {
                let ext = url.pathExtension
                let name = "محاضرة-\(index + 1)" + (ext.isEmpty ? "" : ".\(ext)")
                let dest = Files.uniqueURL(in: Files.library, name: name)
                try FileManager.default.copyItem(at: url, to: dest)
                renamed.append(dest)
            }
            let data = try ZipTools.create(files: renamed, level: 2)
            let archive = Files.uniqueURL(in: Files.library, name: "محاضرات.zip")
            try Files.write(data, to: archive)
            return ToolResult(files: [archive], message: "رقّمنا المحاضرات وجمعناها في أرشيف واحد.")
        case "encryptedBackup":
            if inputs.isEmpty { throw FWError.msg("اختر ملفات أولًا") }
            let password = MegaEngine.str(params, "text", "نسخة خاصة")
            let data = try ZipTools.create(files: inputs, level: 2)
            let archive = Files.uniqueURL(in: Files.library, name: "نسخة-احتياطية.zip")
            try Files.write(data, to: archive)
            let dest = try CryptoTools.encryptFile(archive, password: password)
            return ToolResult(files: [dest],
                              message: "أنشأنا نسخة احتياطية مشفرة، احفظ كلمة المرور جيدًا.")
        default:
            throw FWError.msg("وصفة غير معروفة")
        }
    }

    // MARK: الوسائط

    static func exportPreset(_ code: String) -> String {
        switch code {
        case "low": return AVAssetExportPresetLowQuality
        case "medium": return AVAssetExportPresetMediumQuality
        case "high": return AVAssetExportPreset960x540
        case "360": return AVAssetExportPreset640x480
        case "540": return AVAssetExportPreset960x540
        case "720": return AVAssetExportPreset1280x720
        case "1080": return AVAssetExportPreset1920x1080
        case "4k": return AVAssetExportPreset3840x2160
        default: return AVAssetExportPresetHighestQuality
        }
    }

    static func loopMedia(_ url: URL, count: Int, audioOnly: Bool) async throws -> URL {
        let asset = MediaTools.asset(url)
        let comp = AVMutableComposition()
        let duration = try await asset.load(.duration)
        let range = CMTimeRange(start: .zero, duration: duration)
        if !audioOnly {
            let videos = try await asset.loadTracks(withMediaType: .video)
            guard let video = videos.first,
                  let track = comp.addMutableTrack(withMediaType: .video,
                                                   preferredTrackID: kCMPersistentTrackID_Invalid) else {
                throw FWError.msg("تعذر قراءة المقطع")
            }
            var cursor = CMTime.zero
            for _ in 0..<count {
                try track.insertTimeRange(range, of: video, at: cursor)
                cursor = CMTimeAdd(cursor, duration)
            }
            track.preferredTransform = try await video.load(.preferredTransform)
        }
        let audios = try await asset.loadTracks(withMediaType: .audio)
        if let audio = audios.first,
           let track = comp.addMutableTrack(withMediaType: .audio,
                                            preferredTrackID: kCMPersistentTrackID_Invalid) {
            var cursor = CMTime.zero
            for _ in 0..<count {
                try? track.insertTimeRange(range, of: audio, at: cursor)
                cursor = CMTimeAdd(cursor, duration)
            }
        }
        return try await MediaTools.export(asset: comp,
                                           preset: audioOnly ? AVAssetExportPresetAppleM4A
                                               : AVAssetExportPresetHighestQuality,
                                           ext: audioOnly ? "m4a" : "mp4",
                                           base: url.lastPathComponent, suffix: "مكرر")
    }

    static func volumeMedia(_ url: URL, volume: Double, audioOnly: Bool,
                            fadeMode: String = "", fadeSeconds: Double = 0) async throws -> URL {
        let asset = MediaTools.asset(url)
        let comp = AVMutableComposition()
        let duration = try await asset.load(.duration)
        let range = CMTimeRange(start: .zero, duration: duration)
        if !audioOnly {
            let videos = try await asset.loadTracks(withMediaType: .video)
            guard let video = videos.first,
                  let track = comp.addMutableTrack(withMediaType: .video,
                                                   preferredTrackID: kCMPersistentTrackID_Invalid) else {
                throw FWError.msg("تعذر قراءة المقطع")
            }
            try track.insertTimeRange(range, of: video, at: .zero)
            track.preferredTransform = try await video.load(.preferredTransform)
        }
        let audios = try await asset.loadTracks(withMediaType: .audio)
        guard let audio = audios.first,
              let audioTrack = comp.addMutableTrack(withMediaType: .audio,
                                                    preferredTrackID: kCMPersistentTrackID_Invalid) else {
            throw FWError.msg("الملف بلا صوت")
        }
        try audioTrack.insertTimeRange(range, of: audio, at: .zero)
        let mix = AVMutableAudioMix()
        let params = AVMutableAudioMixInputParameters(track: audioTrack)
        let level = Float(volume / 100)
        let totalSeconds = CMTimeGetSeconds(duration)
        if fadeMode == "in" || fadeMode == "both" {
            params.setVolumeRamp(fromStartVolume: 0, toEndVolume: level,
                                 timeRange: CMTimeRange(start: .zero,
                                                        duration: CMTime(seconds: min(fadeSeconds, totalSeconds),
                                                                         preferredTimescale: 600)))
        } else {
            params.setVolume(level, at: .zero)
        }
        if fadeMode == "out" || fadeMode == "both" {
            let start = max(0, totalSeconds - fadeSeconds)
            params.setVolumeRamp(fromStartVolume: level, toEndVolume: 0,
                                 timeRange: CMTimeRange(start: CMTime(seconds: start, preferredTimescale: 600),
                                                        duration: CMTime(seconds: min(fadeSeconds, totalSeconds),
                                                                         preferredTimescale: 600)))
        }
        mix.inputParameters = [params]
        guard let session = AVAssetExportSession(asset: comp,
                                                 presetName: audioOnly ? AVAssetExportPresetAppleM4A
                                                     : AVAssetExportPresetHighestQuality) else {
            throw FWError.msg("صيغة التصدير غير متاحة")
        }
        let dest = Files.outputURL(base: url.lastPathComponent, suffix: "بمستوى-صوت",
                                   ext: audioOnly ? "m4a" : "mp4")
        session.outputURL = dest
        session.outputFileType = audioOnly ? .m4a : .mp4
        session.audioMix = mix
        await withCheckedContinuation { continuation in
            session.exportAsynchronously { continuation.resume() }
        }
        if session.status != .completed {
            try? FileManager.default.removeItem(at: dest)
            throw FWError.msg("فشل تصدير الوسائط")
        }
        return dest
    }

    static func cropRotateVideo(_ url: URL, ratio: CGFloat?, angle: Int) async throws -> URL {
        let asset = MediaTools.asset(url)
        let videos = try await asset.loadTracks(withMediaType: .video)
        guard let video = videos.first else { throw FWError.msg("ملف بلا صورة") }
        let natural = try await video.load(.naturalSize)
        let transform = try await video.load(.preferredTransform)
        let duration = try await asset.load(.duration)
        let comp = AVMutableComposition()
        guard let track = comp.addMutableTrack(withMediaType: .video,
                                               preferredTrackID: kCMPersistentTrackID_Invalid) else {
            throw FWError.msg("تعذر بناء المقطع")
        }
        try track.insertTimeRange(CMTimeRange(start: .zero, duration: duration), of: video, at: .zero)
        let audios = try await asset.loadTracks(withMediaType: .audio)
        if let audio = audios.first,
           let audioTrack = comp.addMutableTrack(withMediaType: .audio,
                                                 preferredTrackID: kCMPersistentTrackID_Invalid) {
            try? audioTrack.insertTimeRange(CMTimeRange(start: .zero, duration: duration),
                                            of: audio, at: .zero)
        }
        let oriented = natural.applying(transform)
        let sourceSize = CGSize(width: abs(oriented.width), height: abs(oriented.height))
        let renderSize: CGSize
        var finalTransform = transform
        if let ratio = ratio {
            var cw = sourceSize.width
            var ch = cw / ratio
            if ch > sourceSize.height { ch = sourceSize.height; cw = ch * ratio }
            renderSize = CGSize(width: floor(cw / 2) * 2, height: floor(ch / 2) * 2)
            let tx = (sourceSize.width - renderSize.width) / 2
            let ty = (sourceSize.height - renderSize.height) / 2
            finalTransform = transform.concatenating(CGAffineTransform(translationX: -tx, y: -ty))
        } else {
            let swap = angle == 90 || angle == 270
            renderSize = swap ? CGSize(width: sourceSize.height, height: sourceSize.width) : sourceSize
            let radians = CGFloat(angle) * .pi / 180
            let rotate = CGAffineTransform(rotationAngle: radians)
            let bounds = CGRect(origin: .zero, size: sourceSize).applying(rotate)
            let translate = CGAffineTransform(translationX: -bounds.minX, y: -bounds.minY)
            finalTransform = transform.concatenating(rotate).concatenating(translate)
        }
        let instruction = AVMutableVideoCompositionInstruction()
        instruction.timeRange = CMTimeRange(start: .zero, duration: duration)
        let layer = AVMutableVideoCompositionLayerInstruction(assetTrack: track)
        layer.setTransform(finalTransform, at: .zero)
        instruction.layerInstructions = [layer]
        let videoComposition = AVMutableVideoComposition()
        videoComposition.renderSize = renderSize
        videoComposition.frameDuration = CMTime(value: 1, timescale: 30)
        videoComposition.instructions = [instruction]
        guard let session = AVAssetExportSession(asset: comp,
                                                 presetName: AVAssetExportPresetHighestQuality) else {
            throw FWError.msg("صيغة التصدير غير متاحة")
        }
        let dest = Files.outputURL(base: url.lastPathComponent, suffix: "معدل-الإطار", ext: "mp4")
        session.outputURL = dest
        session.outputFileType = .mp4
        session.videoComposition = videoComposition
        await withCheckedContinuation { continuation in
            session.exportAsynchronously { continuation.resume() }
        }
        if session.status != .completed {
            try? FileManager.default.removeItem(at: dest)
            throw FWError.msg("فشل تصدير المقطع المعدل")
        }
        return dest
    }

    static func audioSamples(_ url: URL) async throws -> [Float] {
        let asset = MediaTools.asset(url)
        let audios = try await asset.loadTracks(withMediaType: .audio)
        guard let audio = audios.first else { throw FWError.msg("الملف بلا صوت") }
        guard let reader = try? AVAssetReader(asset: asset) else {
            throw FWError.msg("تعذر قراءة الصوت")
        }
        let output = AVAssetReaderTrackOutput(track: audio, outputSettings: [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
            AVNumberOfChannelsKey: 1,
        ])
        reader.add(output)
        reader.startReading()
        var samples: [Float] = []
        while let buffer = output.copyNextSampleBuffer() {
            guard let block = CMSampleBufferGetDataBuffer(buffer) else { continue }
            var length = 0
            var pointer: UnsafeMutablePointer<Int8>?
            CMBlockBufferGetDataPointer(block, atOffset: 0, lengthAtOffsetOut: nil,
                                        totalLengthOut: &length, dataPointerOut: &pointer)
            guard let pointer = pointer else { continue }
            let count = length / 2
            pointer.withMemoryRebound(to: Int16.self, capacity: count) { samplesPointer in
                for i in stride(from: 0, to: count, by: 64) {
                    samples.append(Float(samplesPointer[i]) / 32768)
                }
            }
        }
        if samples.isEmpty { throw FWError.msg("تعذر قراءة عينات الصوت") }
        return samples
    }

    static func runMedia(preset: [String: String], inputs: [URL]) async throws -> ToolResult {
        let url = try first(inputs)
        let op = preset["op"] ?? ""
        switch op {
        case "videoSpeed":
            let dest = try await MediaTools.speedVideo(url, factor: MegaEngine.presetDouble(preset, "factor", 2))
            return ToolResult(files: [dest], message: "غيّرنا سرعة المقطع.")
        case "audioSpeed":
            let factor = MegaEngine.presetDouble(preset, "factor", 2)
            let asset = MediaTools.asset(url)
            let comp = AVMutableComposition()
            let duration = try await asset.load(.duration)
            let audios = try await asset.loadTracks(withMediaType: .audio)
            guard let audio = audios.first,
                  let track = comp.addMutableTrack(withMediaType: .audio,
                                                   preferredTrackID: kCMPersistentTrackID_Invalid) else {
                throw FWError.msg("تعذر قراءة الصوت")
            }
            let range = CMTimeRange(start: .zero, duration: duration)
            try track.insertTimeRange(range, of: audio, at: .zero)
            comp.scaleTimeRange(range, toDuration: CMTimeMultiplyByFloat64(duration, multiplier: 1 / factor))
            let dest = try await MediaTools.export(asset: comp, preset: AVAssetExportPresetAppleM4A,
                                                   ext: "m4a", base: url.lastPathComponent,
                                                   suffix: "بسرعة-جديدة")
            return ToolResult(files: [dest], message: "غيّرنا سرعة الصوت.")
        case "videoCompress":
            let before = Fmt.size(of: url)
            let dest = try await MediaTools.export(asset: MediaTools.asset(url),
                                                   preset: exportPreset(preset["quality"] ?? "medium"),
                                                   ext: "mp4", base: url.lastPathComponent,
                                                   suffix: "مضغوط")
            return ToolResult(files: [dest],
                              message: "الحجم قبل: \(Fmt.size(before))، وبعد: \(Fmt.size(Fmt.size(of: dest))).")
        case "frames":
            let dests = try await MediaTools.frames(url, count: MegaEngine.presetInt(preset, "count", 6))
            return ToolResult(files: dests, message: "استخرجنا \(dests.count) لقطة.")
        case "gif":
            let dest = try await MediaTools.gif(url, start: 0,
                                                seconds: MegaEngine.presetDouble(preset, "seconds", 3),
                                                width: MegaEngine.presetInt(preset, "width", 360))
            return ToolResult(files: [dest], message: "صنعنا صورة متحركة من المقطع.")
        case "thumbnailAt":
            let total = try await MediaTools.duration(of: url)
            let percent = MegaEngine.presetDouble(preset, "percent", 50)
            let generator = AVAssetImageGenerator(asset: MediaTools.asset(url))
            generator.appliesPreferredTrackTransform = true
            var actual = CMTime.zero
            let time = CMTime(seconds: total * percent / 100, preferredTimescale: 600)
            guard let cg = try? generator.copyCGImage(at: time, actualTime: &actual) else {
                throw FWError.msg("تعذر التقاط المصغرة")
            }
            let dest = try ImageTools.save(UIImage(cgImage: cg), base: url.lastPathComponent,
                                           suffix: "مصغرة", quality: 0.92)
            return ToolResult(files: [dest], message: "التقطنا مصغرة المقطع.")
        case "videoCrop":
            let ratio = CGFloat(MegaEngine.presetDouble(preset, "rw", 1)
                                / max(0.01, MegaEngine.presetDouble(preset, "rh", 1)))
            let dest = try await cropRotateVideo(url, ratio: ratio, angle: 0)
            return ToolResult(files: [dest], message: "قصصنا إطار المقطع بالنسبة المطلوبة.")
        case "videoRotate":
            let dest = try await cropRotateVideo(url, ratio: nil,
                                                 angle: MegaEngine.presetInt(preset, "angle", 90))
            return ToolResult(files: [dest], message: "دوّرنا إطار المقطع.")
        case "videoFirst":
            let dest = try await MediaTools.trimVideo(url, start: 0,
                                                      end: MegaEngine.presetDouble(preset, "seconds", 10))
            return ToolResult(files: [dest], message: "قصصنا بداية المقطع.")
        case "videoLast":
            let total = try await MediaTools.duration(of: url)
            let seconds = MegaEngine.presetDouble(preset, "seconds", 10)
            let dest = try await MediaTools.trimVideo(url, start: max(0, total - seconds), end: 0)
            return ToolResult(files: [dest], message: "قصصنا نهاية المقطع.")
        case "audioFirst":
            let dest = try await MediaTools.trimAudio(url, start: 0,
                                                      end: MegaEngine.presetDouble(preset, "seconds", 10))
            return ToolResult(files: [dest], message: "قصصنا بداية الصوت.")
        case "audioLast":
            let total = try await MediaTools.duration(of: url)
            let seconds = MegaEngine.presetDouble(preset, "seconds", 10)
            let dest = try await MediaTools.trimAudio(url, start: max(0, total - seconds), end: 0)
            return ToolResult(files: [dest], message: "قصصنا نهاية الصوت.")
        case "videoLoop":
            let dest = try await loopMedia(url, count: MegaEngine.presetInt(preset, "count", 2),
                                           audioOnly: false)
            return ToolResult(files: [dest], message: "كررنا المقطع في ملف واحد.")
        case "audioLoop":
            let dest = try await loopMedia(url, count: MegaEngine.presetInt(preset, "count", 2),
                                           audioOnly: true)
            return ToolResult(files: [dest], message: "كررنا الصوت في ملف واحد.")
        case "videoCombo":
            switch preset["mode"] ?? "" {
            case "muteCompress":
                let muted = try await MediaTools.mute(url)
                let (dest, note) = try await MediaTools.compressVideo(muted, quality: "متوسطة")
                return ToolResult(files: [dest], message: "كتمنا وضغطنا المقطع. \(note)")
            case "muteSpeed2":
                let muted = try await MediaTools.mute(url)
                let dest = try await MediaTools.speedVideo(muted, factor: 2)
                return ToolResult(files: [dest], message: "كتمنا وسرّعنا المقطع للضعف.")
            case "audioSummary":
                let audio = try await MediaTools.extractAudio(url)
                let transcript = try await AIEngine.transcribe(audio)
                let summary = AIEngine.summarize(transcript, ratio: 30, style: "points")
                let dest = Files.outputURL(base: url.lastPathComponent, suffix: "ملخص", ext: "txt")
                try Files.write(Data(summary.utf8), to: dest)
                return ToolResult(files: [dest, audio], message: "استخرجنا الصوت ولخّصناه.", text: summary)
            case "framesGrid":
                let frames = try await MediaTools.frames(url, count: 6)
                let images = try frames.map { try ImageTools.load($0) }
                let grid = ImageTools.grid(images: images, cols: 3, gap: 12)
                let dest = try ImageTools.save(grid, base: url.lastPathComponent,
                                               suffix: "شبكة-لقطات", quality: 0.92)
                return ToolResult(files: [dest] + frames, message: "استخرجنا اللقطات ورتّبناها شبكة.")
            default:
                let total = try await MediaTools.duration(of: url)
                let generator = AVAssetImageGenerator(asset: MediaTools.asset(url))
                generator.appliesPreferredTrackTransform = true
                var actual = CMTime.zero
                guard let cg = try? generator.copyCGImage(
                    at: CMTime(seconds: total / 2, preferredTimescale: 600),
                    actualTime: &actual) else {
                    throw FWError.msg("تعذر التقاط المصغرة")
                }
                let thumb = try ImageTools.save(UIImage(cgImage: cg), base: url.lastPathComponent,
                                                suffix: "مصغرة", quality: 0.92)
                let muted = try await MediaTools.mute(url)
                return ToolResult(files: [thumb, muted], message: "صنعنا مصغرة ونسخة صامتة.")
            }
        case "audioVolume":
            let dest = try await volumeMedia(url, volume: MegaEngine.presetDouble(preset, "volume", 100),
                                             audioOnly: true)
            return ToolResult(files: [dest], message: "ضبطنا مستوى الصوت.")
        case "videoVolume":
            let dest = try await volumeMedia(url, volume: MegaEngine.presetDouble(preset, "volume", 100),
                                             audioOnly: false)
            return ToolResult(files: [dest], message: "ضبطنا صوت المقطع.")
        case "audioFade":
            let dest = try await volumeMedia(url, volume: 100, audioOnly: true,
                                             fadeMode: preset["mode"] ?? "in",
                                             fadeSeconds: MegaEngine.presetDouble(preset, "seconds", 2))
            return ToolResult(files: [dest], message: "طبّقنا تلاشي الصوت.")
        case "waveform":
            let samples = try await audioSamples(url)
            let width = CGFloat(MegaEngine.presetInt(preset, "width", 800))
            let height: CGFloat = width / 4
            let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: height))
            let image = renderer.image { _ in
                UIColor.white.setFill()
                UIRectFill(CGRect(x: 0, y: 0, width: width, height: height))
                uiColor(hex: preset["hex"] ?? "#0E7A6E").setFill()
                let bars = Int(width / 4)
                for bar in 0..<bars {
                    let start = bar * samples.count / bars
                    let end = max(start + 1, (bar + 1) * samples.count / bars)
                    let peak = samples[start..<min(end, samples.count)]
                        .map { abs($0) }.max() ?? 0
                    let barHeight = max(2, CGFloat(peak) * height * 0.92)
                    UIRectFill(CGRect(x: CGFloat(bar) * 4, y: (height - barHeight) / 2,
                                      width: 2.5, height: barHeight))
                }
            }
            let dest = try ImageTools.save(image, base: url.lastPathComponent,
                                           suffix: "موجة", format: "بي إن جي")
            return ToolResult(files: [dest], message: "رسمنا الموجة الصوتية.", image: image)
        case "audioReport", "videoReport":
            let report = try await MediaTools.info(of: url)
            let samples = try? await audioSamples(url)
            var extra = ""
            if let samples = samples, !samples.isEmpty {
                let peak = samples.map { abs($0) }.max() ?? 0
                let average = samples.reduce(0) { $0 + abs($1) } / Float(samples.count)
                extra = "\nذروة الصوت: \(Fmt.num(Double(peak) * 100)) بالمئة\nمتوسط الصوت: \(Fmt.num(Double(average) * 100)) بالمئة"
            }
            return ToolResult(message: "هذا تقرير الوسائط.", text: report + extra)
        case "audioPeak", "audioAverage", "audioSilence":
            let samples = try await audioSamples(url)
            if op == "audioPeak" {
                let peak = samples.map { abs($0) }.max() ?? 0
                return ToolResult(message: "هذه ذروة الصوت.",
                                  text: "الذروة: \(Fmt.num(Double(peak) * 100)) بالمئة من الحد الأقصى")
            }
            if op == "audioAverage" {
                let average = samples.reduce(0) { $0 + abs($1) } / Float(max(1, samples.count))
                return ToolResult(message: "هذا متوسط الصوت.",
                                  text: "المتوسط: \(Fmt.num(Double(average) * 100)) بالمئة")
            }
            let silent = samples.filter { abs($0) < 0.01 }.count
            return ToolResult(message: "هذا كشف الصمت.",
                              text: "نسبة العينات الصامتة تقريبًا: \(silent * 100 / max(1, samples.count)) بالمئة")
        default:
            throw FWError.msg("إعداد وسائط غير معروف")
        }
    }
}
