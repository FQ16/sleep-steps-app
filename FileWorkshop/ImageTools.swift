import Foundation
import UIKit
import CoreImage
import Vision
import ImageIO
import UniformTypeIdentifiers

enum ImageTools {
    static let filterNames = [
        "أبيض وأسود", "كلاسيكي دافئ", "بني قديم", "ألوان حية", "باهت", "فوري",
        "سينمائي", "ناعم", "ضبابي", "حدة عالية", "كرتوني", "نقاط", "توهج دافئ", "بارد",
    ]

    private static let filterMap: [String: String] = [
        "أبيض وأسود": "CIPhotoEffectMono",
        "كلاسيكي دافئ": "CIPhotoEffectInstant",
        "بني قديم": "CISepiaTone",
        "ألوان حية": "CIPhotoEffectChrome",
        "باهت": "CIPhotoEffectFade",
        "فوري": "CIPhotoEffectProcess",
        "سينمائي": "CIPhotoEffectTransfer",
        "ناعم": "CIPhotoEffectTonal",
        "ضبابي": "CIGaussianBlur",
        "حدة عالية": "CISharpenLuminance",
        "كرتوني": "CIComicEffect",
        "نقاط": "CIPixellate",
        "توهج دافئ": "CITemperatureAndTint",
        "بارد": "CIPhotoEffectNoir",
    ]

    static func load(_ url: URL) throws -> UIImage {
        guard let data = try? Data(contentsOf: url), let image = UIImage(data: data) else {
            throw FWError.msg("تعذر قراءة الصورة: \(url.lastPathComponent)")
        }
        return normalized(image)
    }

    /// إعادة رسم الصورة باتجاهها الصحيح حتى لا تنقلب في العمليات
    static func normalized(_ image: UIImage) -> UIImage {
        if image.imageOrientation == .up { return image }
        let renderer = UIGraphicsImageRenderer(size: image.size)
        return renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: image.size)) }
    }

    static func encode(_ image: UIImage, format: String, quality: CGFloat) throws -> (Data, String) {
        switch format {
        case "بي إن جي":
            guard let d = image.pngData() else { throw FWError.msg("فشل ترميز الصورة") }
            return (d, "png")
        case "هيك":
            let ctx = CIContext()
            guard let cg = image.cgImage,
                  let d = ctx.heifRepresentation(of: CIImage(cgImage: cg), format: .RGBA8,
                                                 colorSpace: CGColorSpaceCreateDeviceRGB(),
                                                 options: [CIImageRepresentationOption(rawValue: kCGImageDestinationLossyCompressionQuality as String): quality]) else {
                throw FWError.msg("تعذر الترميز بصيغة هيك على هذا الجهاز")
            }
            return (d, "heic")
        case "تيف":
            guard let cg = image.cgImage else { throw FWError.msg("فشل ترميز الصورة") }
            let data = NSMutableData()
            guard let dest = CGImageDestinationCreateWithData(data, UTType.tiff.identifier as CFString, 1, nil) else {
                throw FWError.msg("فشل ترميز الصورة")
            }
            CGImageDestinationAddImage(dest, cg, nil)
            guard CGImageDestinationFinalize(dest) else { throw FWError.msg("فشل ترميز الصورة") }
            return (data as Data, "tiff")
        default:
            guard let d = image.jpegData(compressionQuality: quality) else { throw FWError.msg("فشل ترميز الصورة") }
            return (d, "jpg")
        }
    }

    static func save(_ image: UIImage, base: String, suffix: String,
                     format: String = "جي بي إي جي", quality: CGFloat = 0.9) throws -> URL {
        let (data, ext) = try encode(image, format: format, quality: quality)
        let dest = Files.outputURL(base: base, suffix: suffix, ext: ext)
        try Files.write(data, to: dest)
        return dest
    }

    static func resized(_ image: UIImage, to size: CGSize) -> UIImage {
        let target = CGSize(width: max(1, size.width), height: max(1, size.height))
        let renderer = UIGraphicsImageRenderer(size: target)
        return renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: target)) }
    }

    static func scaled(_ image: UIImage, factor: CGFloat) -> UIImage {
        resized(image, to: CGSize(width: image.size.width * factor, height: image.size.height * factor))
    }

    static func cropped(_ image: UIImage, ratio: CGFloat) -> UIImage {
        let w = image.size.width, h = image.size.height
        var cw = w, ch = w / ratio
        if ch > h { ch = h; cw = h * ratio }
        let rect = CGRect(x: (w - cw) / 2, y: (h - ch) / 2, width: cw, height: ch)
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: cw, height: ch))
        return renderer.image { _ in image.draw(at: CGPoint(x: -rect.origin.x, y: -rect.origin.y)) }
    }

    static func rotated(_ image: UIImage, op: String) -> UIImage {
        let quarter = op == "تدوير يمين" || op == "تدوير يسار"
        let size = quarter ? CGSize(width: image.size.height, height: image.size.width) : image.size
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            cg.translateBy(x: size.width / 2, y: size.height / 2)
            switch op {
            case "تدوير يمين": cg.rotate(by: .pi / 2)
            case "تدوير يسار": cg.rotate(by: -.pi / 2)
            case "نصف دورة": cg.rotate(by: .pi)
            case "قلب أفقي": cg.scaleBy(x: -1, y: 1)
            case "قلب عمودي": cg.scaleBy(x: 1, y: -1)
            default: break
            }
            image.draw(in: CGRect(x: -image.size.width / 2, y: -image.size.height / 2,
                                  width: image.size.width, height: image.size.height))
        }
    }

    static func filtered(_ image: UIImage, name: String) throws -> UIImage {
        guard let ciName = filterMap[name], let cg = image.cgImage,
              let filter = CIFilter(name: ciName) else {
            throw FWError.msg("فلتر غير متاح")
        }
        let input = CIImage(cgImage: cg)
        filter.setValue(input, forKey: kCIInputImageKey)
        if ciName == "CIGaussianBlur" { filter.setValue(8, forKey: kCIInputRadiusKey) }
        if ciName == "CIPixellate" { filter.setValue(12, forKey: kCIInputScaleKey) }
        if ciName == "CISepiaTone" { filter.setValue(0.85, forKey: kCIInputIntensityKey) }
        if ciName == "CISharpenLuminance" { filter.setValue(1.2, forKey: kCIInputSharpnessKey) }
        if ciName == "CITemperatureAndTint" {
            filter.setValue(CIVector(x: 7500, y: 0), forKey: "inputNeutral")
            filter.setValue(CIVector(x: 6500, y: 0), forKey: "inputTargetNeutral")
        }
        guard let out = filter.outputImage else { throw FWError.msg("فشل تطبيق الفلتر") }
        let ctx = CIContext()
        let rect = ciName == "CIGaussianBlur" ? input.extent : out.extent
        guard let result = ctx.createCGImage(out, from: rect) else { throw FWError.msg("فشل تطبيق الفلتر") }
        return UIImage(cgImage: result)
    }

    static func adjusted(_ image: UIImage, bright: Double, contrast: Double, sat: Double, sharp: Double) throws -> UIImage {
        guard let cg = image.cgImage, let filter = CIFilter(name: "CIColorControls") else {
            throw FWError.msg("تعذر ضبط الصورة")
        }
        filter.setValue(CIImage(cgImage: cg), forKey: kCIInputImageKey)
        filter.setValue(bright / 100, forKey: kCIInputBrightnessKey)
        filter.setValue(contrast / 100, forKey: kCIInputContrastKey)
        filter.setValue(sat / 100, forKey: kCIInputSaturationKey)
        guard var out = filter.outputImage else { throw FWError.msg("تعذر ضبط الصورة") }
        if sharp > 0, let sharpFilter = CIFilter(name: "CISharpenLuminance") {
            sharpFilter.setValue(out, forKey: kCIInputImageKey)
            sharpFilter.setValue(sharp / 50, forKey: kCIInputSharpnessKey)
            if let sharpened = sharpFilter.outputImage { out = sharpened }
        }
        let ctx = CIContext()
        guard let result = ctx.createCGImage(out, from: out.extent) else { throw FWError.msg("تعذر ضبط الصورة") }
        return UIImage(cgImage: result)
    }

    static func color(named name: String) -> UIColor {
        switch name {
        case "أحمر": return .systemRed
        case "أزرق": return .systemBlue
        case "أخضر": return .systemGreen
        case "أصفر": return .systemYellow
        case "أسود": return .black
        default: return .white
        }
    }

    static func textOnImage(_ image: UIImage, text: String, pos: String, colorName: String, fontSize: CGFloat) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: image.size)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
            let scale = max(image.size.width, image.size.height) / 1000
            let font = UIFont.boldSystemFont(ofSize: fontSize * scale)
            let para = NSMutableParagraphStyle()
            para.alignment = .center
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: color(named: colorName),
                .paragraphStyle: para,
                .strokeColor: UIColor.black.withAlphaComponent(0.45),
                .strokeWidth: -2,
            ]
            let box = (text as NSString).boundingRect(
                with: CGSize(width: image.size.width * 0.92, height: image.size.height),
                options: [.usesLineFragmentOrigin], attributes: attrs, context: nil)
            let y: CGFloat
            switch pos {
            case "أعلى": y = image.size.height * 0.04
            case "وسط": y = (image.size.height - box.height) / 2
            default: y = image.size.height - box.height - image.size.height * 0.04
            }
            (text as NSString).draw(in: CGRect(x: image.size.width * 0.04, y: y,
                                               width: image.size.width * 0.92, height: box.height),
                                    withAttributes: attrs)
        }
    }

    static func watermark(_ image: UIImage, text: String, opacity: CGFloat) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: image.size)
        return renderer.image { ctx in
            image.draw(in: CGRect(origin: .zero, size: image.size))
            let cg = ctx.cgContext
            cg.translateBy(x: image.size.width / 2, y: image.size.height / 2)
            cg.rotate(by: -0.5)
            let fontSize = max(28, image.size.width / max(6, CGFloat(text.count)) * 1.4)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.boldSystemFont(ofSize: fontSize),
                .foregroundColor: UIColor.white.withAlphaComponent(opacity),
            ]
            let label = text as NSString
            let size = label.size(withAttributes: attrs)
            label.draw(at: CGPoint(x: -size.width / 2, y: -size.height / 2), withAttributes: attrs)
        }
    }

    static func grid(images: [UIImage], cols: Int, gap: CGFloat) -> UIImage {
        let columns = max(1, cols)
        let rows = Int(ceil(Double(images.count) / Double(columns)))
        let cellW: CGFloat = 600
        let cellH: CGFloat = 600
        let size = CGSize(width: CGFloat(columns) * cellW + CGFloat(columns + 1) * gap,
                          height: CGFloat(rows) * cellH + CGFloat(rows + 1) * gap)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { _ in
            UIColor.white.setFill()
            UIRectFill(CGRect(origin: .zero, size: size))
            for (i, image) in images.enumerated() {
                let col = i % columns
                let row = i / columns
                let cell = CGRect(x: gap + CGFloat(col) * (cellW + gap),
                                  y: gap + CGFloat(row) * (cellH + gap),
                                  width: cellW, height: cellH)
                // ملء الخلية مع قص الزائد
                let scale = max(cellW / image.size.width, cellH / image.size.height)
                let w = image.size.width * scale
                let h = image.size.height * scale
                let clip = UIBezierPath(rect: cell)
                clip.addClip()
                image.draw(in: CGRect(x: cell.midX - w / 2, y: cell.midY - h / 2, width: w, height: h))
                UIGraphicsGetCurrentContext()?.resetClip()
            }
        }
    }

    static func targetSize(_ image: UIImage, kb: Int) throws -> URL {
        let target = max(10, kb) * 1024
        var current = image
        for _ in 0..<6 {
            var lo: CGFloat = 0.05, hi: CGFloat = 0.95
            var best: Data? = nil
            for _ in 0..<8 {
                let mid = (lo + hi) / 2
                guard let data = current.jpegData(compressionQuality: mid) else { break }
                if data.count <= target { best = data; lo = mid } else { hi = mid }
            }
            if let best = best {
                let dest = Files.outputURL(base: "صورة", suffix: "بحجم-مستهدف", ext: "jpg")
                try Files.write(best, to: dest)
                return dest
            }
            current = scaled(current, factor: 0.75)
        }
        throw FWError.msg("تعذر الوصول للحجم المستهدف، جرّب حجمًا أكبر")
    }

    static func info(of url: URL) throws -> String {
        let image = try load(url)
        var lines = [
            "الاسم: \(url.lastPathComponent)",
            "المقاس: \(Int(image.size.width)) في \(Int(image.size.height)) نقطة",
            "الحجم: \(Fmt.size(Fmt.size(of: url)))",
            "الصيغة: \(url.pathExtension.uppercased())",
        ]
        if let source = CGImageSourceCreateWithURL(url as CFURL, nil),
           let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any] {
            if let exif = props[kCGImagePropertyExifDictionary as String] as? [String: Any],
               let taken = exif[kCGImagePropertyExifDateTimeOriginal as String] as? String {
                lines.append("وقت الالتقاط: \(taken)")
            }
            if let tiff = props[kCGImagePropertyTIFFDictionary as String] as? [String: Any] {
                if let make = tiff[kCGImagePropertyTIFFMake as String] as? String { lines.append("الجهاز: \(make)") }
                if let model = tiff[kCGImagePropertyTIFFModel as String] as? String { lines.append("الطراز: \(model)") }
            }
            if props[kCGImagePropertyGPSDictionary as String] != nil {
                lines.append("تنبيه: الصورة تحمل بيانات موقع، احذفها بأداة إزالة بيانات الصورة.")
            }
        }
        return lines.joined(separator: "\n")
    }

    /// التعرف على النص عربيًا وإنجليزيًا، يعيد النص والمواضع النسبية
    static func ocr(image: UIImage) throws -> [(text: String, box: CGRect)] {
        guard let cg = image.cgImage else { throw FWError.msg("تعذر قراءة الصورة للتعرف على النص") }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["ar-SA", "en-US"]
        request.usesLanguageCorrection = true
        let handler = VNImageRequestHandler(cgImage: cg, options: [:])
        try handler.perform([request])
        let observations = request.results ?? []
        return observations.compactMap { obs in
            guard let candidate = obs.topCandidates(1).first else { return nil }
            return (candidate.string, obs.boundingBox)
        }
    }

    static func ocrText(image: UIImage) throws -> String {
        let lines = try ocr(image: image)
        if lines.isEmpty { throw FWError.msg("لم نجد نصًا واضحًا في الصورة") }
        return lines.map { $0.text }.joined(separator: "\n")
    }
}
