import Foundation
import UIKit
import CryptoKit
import CoreImage

enum FWError: LocalizedError {
    case msg(String)
    var errorDescription: String? {
        switch self { case .msg(let s): return s }
    }
}

func fwFail<T>(_ s: String) throws -> T { throw FWError.msg(s) }

enum Fmt {
    /// لغة الواجهة الحالية، يزامنها المتجر عند التحميل وكل تغيير إعداد
    static var language = "ar"
    static func size(_ bytes: Int64) -> String {
        let units = language == "en"
            ? ["bytes", "KB", "MB", "GB", "TB"]
            : ["بايت", "كيلوبايت", "ميجابايت", "جيجابايت", "تيرابايت"]
        var v = Double(bytes)
        var i = 0
        while v >= 1024 && i < units.count - 1 { v /= 1024; i += 1 }
        if i == 0 { return "\(bytes) \(units[0])" }
        return String(format: "%.2f %@", v, units[i])
    }
    static func size(of url: URL) -> Int64 {
        let vals = try? url.resourceValues(forKeys: [.fileSizeKey])
        return Int64(vals?.fileSize ?? 0)
    }
    static func duration(_ seconds: Double) -> String {
        let s = Int(seconds.rounded())
        let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        if language == "en" {
            if h > 0 { return "\(h) h \(m) min \(sec) s" }
            if m > 0 { return "\(m) min \(sec) s" }
            return "\(sec) s"
        }
        if h > 0 { return "\(h) ساعة و\(m) دقيقة و\(sec) ثانية" }
        if m > 0 { return "\(m) دقيقة و\(sec) ثانية" }
        return "\(sec) ثانية"
    }
    static func date(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: language == "en" ? "en_US" : "ar_SA")
        f.dateStyle = .medium
        f.timeStyle = .short
        return f.string(from: d)
    }
    static func stamp() -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd-HHmm"
        return f.string(from: Date())
    }
    static func num(_ v: Double) -> String {
        if v == v.rounded() && abs(v) < 1e15 { return String(Int64(v)) }
        return String(format: "%.6g", v)
    }
}

enum Files {
    static var documents: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    static var library: URL { documents.appendingPathComponent("Library", isDirectory: true) }
    static var trash: URL { documents.appendingPathComponent("Trash", isDirectory: true) }
    static var support: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("FileWorkshop", isDirectory: true)
    }
    static func ensure(_ url: URL) {
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }
    /// اسم فريد داخل مجلد، يضيف رقمًا عند التعارض
    static func uniqueURL(in dir: URL, name: String) -> URL {
        ensure(dir)
        let clean = sanitize(name)
        var candidate = dir.appendingPathComponent(clean)
        if !FileManager.default.fileExists(atPath: candidate.path) { return candidate }
        let base = (clean as NSString).deletingPathExtension
        let ext = (clean as NSString).pathExtension
        var i = 2
        while true {
            let n = ext.isEmpty ? "\(base) (\(i))" : "\(base) (\(i)).\(ext)"
            candidate = dir.appendingPathComponent(n)
            if !FileManager.default.fileExists(atPath: candidate.path) { return candidate }
            i += 1
        }
    }
    static func sanitize(_ name: String) -> String {
        var s = name.replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty || s == "." || s == ".." { s = "ملف" }
        if s.count > 120 { s = String(s.prefix(120)) }
        return s
    }
    /// اسم ذكي للناتج: الأصل + وصف العملية + التاريخ
    static func outputURL(base: String, suffix: String, ext: String, dir: URL? = nil) -> URL {
        let b = sanitize((base as NSString).deletingPathExtension)
        let name = suffix.isEmpty ? "\(b)-\(Fmt.stamp()).\(ext)" : "\(b)-\(suffix)-\(Fmt.stamp()).\(ext)"
        return uniqueURL(in: dir ?? library, name: name)
    }
    static func write(_ data: Data, to url: URL) throws {
        ensure(url.deletingLastPathComponent())
        try data.write(to: url, options: .atomic)
    }
    static func sha256(of url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while true {
            let chunk = handle.readData(ofLength: 1 << 20)
            if chunk.isEmpty { break }
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
    static func sha256(data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
    static func allFiles(under dir: URL) -> [URL] {
        var out: [URL] = []
        let keys: [URLResourceKey] = [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey, .creationDateKey]
        if let en = FileManager.default.enumerator(at: dir, includingPropertiesForKeys: keys) {
            for case let url as URL in en {
                let vals = try? url.resourceValues(forKeys: [.isRegularFileKey])
                if vals?.isRegularFile == true { out.append(url) }
            }
        }
        return out
    }
    static func copyIntoLibrary(_ url: URL) throws -> URL {
        let dest = uniqueURL(in: library, name: url.lastPathComponent)
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        try FileManager.default.copyItem(at: url, to: dest)
        return dest
    }
}

/// تحليل نطاقات الصفحات مثل 1,3-5 إلى فهارس صفرية مرتبة دون تكرار
func parsePages(_ text: String, total: Int) throws -> [Int] {
    let t = text.trimmingCharacters(in: .whitespaces)
    if t.isEmpty { return Array(0..<total) }
    var result: [Int] = []
    for part in t.split(separator: ",") {
        let p = part.trimmingCharacters(in: .whitespaces)
        if p.contains("-") {
            let bits = p.split(separator: "-").map { $0.trimmingCharacters(in: .whitespaces) }
            guard bits.count == 2, let a = Int(bits[0]), let b = Int(bits[1]) else {
                throw FWError.msg("نطاق صفحات غير مفهوم: \(p)")
            }
            let lo = min(a, b), hi = max(a, b)
            for n in lo...hi where n >= 1 && n <= total && !result.contains(n - 1) { result.append(n - 1) }
        } else if let n = Int(p) {
            if n >= 1 && n <= total && !result.contains(n - 1) { result.append(n - 1) }
        } else {
            throw FWError.msg("رقم صفحة غير مفهوم: \(p)")
        }
    }
    if result.isEmpty { throw FWError.msg("لا توجد صفحات صحيحة في النطاق، والمستند فيه \(total) صفحة") }
    return result
}

/// تحليل نطاقات منفصلة للتقسيم: كل جزء مجموعة صفحات
func parseRanges(_ text: String, total: Int) throws -> [[Int]] {
    var groups: [[Int]] = []
    for part in text.split(separator: ",") {
        let g = try parsePages(String(part), total: total)
        groups.append(g)
    }
    if groups.isEmpty { throw FWError.msg("اكتب نطاقًا واحدًا على الأقل") }
    return groups
}

func xmlEscape(_ s: String) -> String {
    s.replacingOccurrences(of: "&", with: "&amp;")
        .replacingOccurrences(of: "<", with: "&lt;")
        .replacingOccurrences(of: ">", with: "&gt;")
        .replacingOccurrences(of: "\"", with: "&quot;")
}

func regexMatches(_ pattern: String, in text: String) -> [String] {
    guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return [] }
    let range = NSRange(text.startIndex..., in: text)
    return re.matches(in: text, range: range).compactMap { m in
        Range(m.range, in: text).map { String(text[$0]) }
    }
}

func regexGroups(_ pattern: String, in text: String, group: Int = 1) -> [String] {
    guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators]) else { return [] }
    let range = NSRange(text.startIndex..., in: text)
    return re.matches(in: text, range: range).compactMap { m in
        guard m.numberOfRanges > group, let r = Range(m.range(at: group), in: text) else { return nil }
        return String(text[r])
    }
}

func stripTags(_ xml: String) -> String {
    var s = xml
    s = s.replacingOccurrences(of: "&lt;", with: "<")
        .replacingOccurrences(of: "&gt;", with: ">")
        .replacingOccurrences(of: "&quot;", with: "\"")
        .replacingOccurrences(of: "&apos;", with: "'")
        .replacingOccurrences(of: "&amp;", with: "&")
    return s
}

// MARK: - أدوات النص

enum TextTools {
    static func count(_ text: String) -> String {
        let words = text.split { $0.isWhitespace || $0.isNewline }.count
        let chars = text.count
        let noSpaces = text.filter { !$0.isWhitespace }.count
        let lines = text.isEmpty ? 0 : text.components(separatedBy: "\n").count
        let sentences = text.filter { ".؟!…".contains($0) }.count
        let minutes = max(1, Int((Double(words) / 180.0).rounded()))
        return """
        الكلمات: \(words)
        الحروف مع المسافات: \(chars)
        الحروف دون مسافات: \(noSpaces)
        الأسطر: \(lines)
        الجمل التقريبية: \(sentences)
        وقت القراءة التقريبي: \(minutes) دقيقة
        """
    }
    static func clean(_ text: String, spaces: Bool, blank: Bool, punct: Bool) -> String {
        var lines = text.components(separatedBy: "\n")
        if spaces {
            lines = lines.map { line in
                line.split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
                    .replacingOccurrences(of: "\t", with: " ")
            }
        }
        if blank { lines = lines.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty } }
        var out = lines.joined(separator: "\n")
        if punct {
            for ch in ["؟", "!", ".", "،"] {
                while out.contains(ch + ch) { out = out.replacingOccurrences(of: ch + ch, with: ch) }
            }
        }
        return out
    }
    static func dedup(_ text: String, sorted: Bool) -> String {
        var seen = Set<String>()
        var out: [String] = []
        for line in text.components(separatedBy: "\n") {
            let key = line.trimmingCharacters(in: .whitespaces)
            if !seen.contains(key) { seen.insert(key); out.append(line) }
        }
        if sorted { out.sort() }
        return out.joined(separator: "\n")
    }
    static func sortLines(_ text: String, mode: String) -> String {
        var lines = text.components(separatedBy: "\n")
        switch mode {
        case "أبجدي نازل": lines.sort(by: >)
        case "الأقصر أولًا": lines.sort { $0.count < $1.count }
        case "الأطول أولًا": lines.sort { $0.count > $1.count }
        case "عكس الترتيب": lines.reverse()
        default: lines.sort()
        }
        return lines.joined(separator: "\n")
    }
    static func compare(_ a: String, _ b: String) -> String {
        let la = a.components(separatedBy: "\n")
        let lb = b.components(separatedBy: "\n")
        let setA = Set(la), setB = Set(lb)
        let onlyA = la.filter { !setB.contains($0) && !$0.isEmpty }
        let onlyB = lb.filter { !setA.contains($0) && !$0.isEmpty }
        var out = "أسطر الأول: \(la.count)\nأسطر الثاني: \(lb.count)\n"
        out += "أسطر مشتركة: \(setA.intersection(setB).count)\n"
        out += "\nفي الأول فقط (\(onlyA.count)):\n" + onlyA.prefix(100).joined(separator: "\n")
        out += "\n\nفي الثاني فقط (\(onlyB.count)):\n" + onlyB.prefix(100).joined(separator: "\n")
        if onlyA.isEmpty && onlyB.isEmpty { out += "\n\nالنصان متطابقان في الأسطر." }
        return out
    }
    static func links(_ text: String) -> String {
        let urls = regexMatches(#"https?://[^\s<>"']+"#, in: text)
        let emails = regexMatches(#"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}"#, in: text)
        let phones = regexMatches(#"(?:\+?966|0)?5\d{8}"#, in: text)
        var out = "الروابط (\(urls.count)):\n" + urls.joined(separator: "\n")
        out += "\n\nالبريد (\(emails.count)):\n" + emails.joined(separator: "\n")
        out += "\n\nأرقام جوال محتملة (\(phones.count)):\n" + phones.joined(separator: "\n")
        return out
    }
}

// MARK: - الوحدات

enum UnitTools {
    // كل مجموعة: الاسم -> العامل إلى الوحدة الأساسية
    static let groups: [(String, [(String, Double)])] = [
        ("طول", [("مليمتر", 0.001), ("سنتيمتر", 0.01), ("متر", 1), ("كيلومتر", 1000),
                 ("بوصة", 0.0254), ("قدم", 0.3048), ("ياردة", 0.9144), ("ميل", 1609.344)]),
        ("وزن", [("غرام", 0.001), ("كيلوغرام", 1), ("طن", 1000), ("رطل", 0.453592), ("أوقية", 0.0283495)]),
        ("مساحة", [("متر مربع", 1), ("كيلومتر مربع", 1_000_000), ("هكتار", 10_000), ("فدان", 4200), ("قدم مربع", 0.092903)]),
        ("حجم", [("مليلتر", 0.001), ("لتر", 1), ("متر مكعب", 1000), ("غالون أمريكي", 3.78541), ("كوب", 0.236588)]),
        ("سرعة", [("متر بالثانية", 1), ("كيلومتر بالساعة", 0.277778), ("ميل بالساعة", 0.44704), ("عقدة", 0.514444)]),
        ("زمن", [("ثانية", 1), ("دقيقة", 60), ("ساعة", 3600), ("يوم", 86400), ("أسبوع", 604800)]),
    ]
    static var allNames: [String] {
        groups.flatMap { $0.1.map { $0.0 } } + ["درجة مئوية", "درجة فهرنهايت", "كلفن"]
    }
    static func convert(value: Double, from: String, to: String) throws -> Double {
        let temps = ["درجة مئوية", "درجة فهرنهايت", "كلفن"]
        if temps.contains(from) || temps.contains(to) {
            guard temps.contains(from), temps.contains(to) else {
                throw FWError.msg("لا يمكن التحويل بين الحرارة ووحدة أخرى")
            }
            let c: Double
            switch from {
            case "درجة فهرنهايت": c = (value - 32) * 5 / 9
            case "كلفن": c = value - 273.15
            default: c = value
            }
            switch to {
            case "درجة فهرنهايت": return c * 9 / 5 + 32
            case "كلفن": return c + 273.15
            default: return c
            }
        }
        for (_, units) in groups {
            let f = units.first { $0.0 == from }
            let t = units.first { $0.0 == to }
            if let f = f, let t = t { return value * f.1 / t.1 }
            if f != nil || t != nil { throw FWError.msg("الوحدتان من نوعين مختلفين، اختر وحدتين من النوع نفسه") }
        }
        throw FWError.msg("وحدة غير معروفة")
    }
    static func dataConvert(value: Double, from: String, to: String) -> Double {
        let factors: [String: Double] = ["بايت": 1, "كيلوبايت": 1024, "ميجابايت": 1024 * 1024,
                                         "جيجابايت": 1024 * 1024 * 1024, "تيرابايت": 1024 * 1024 * 1024 * 1024]
        let f = factors[from] ?? 1
        let t = factors[to] ?? 1
        return value * f / t
    }
}

// MARK: - توليد رموز وكلمات مرور وألوان

enum GenTools {
    static func qrImage(text: String, size: CGFloat = 900) -> UIImage? {
        guard let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(Data(text.utf8), forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")
        guard let out = filter.outputImage else { return nil }
        let scale = size / out.extent.width
        let scaled = out.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        let ctx = CIContext()
        guard let cg = ctx.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
    static func barcodeImage(text: String) -> UIImage? {
        guard let filter = CIFilter(name: "CICode128BarcodeGenerator") else { return nil }
        filter.setValue(Data(text.utf8), forKey: "inputMessage")
        filter.setValue(0, forKey: "inputQuietSpace")
        guard let out = filter.outputImage else { return nil }
        let scaled = out.transformed(by: CGAffineTransform(scaleX: 6, y: 6))
        let ctx = CIContext()
        guard let cg = ctx.createCGImage(scaled, from: scaled.extent) else { return nil }
        // خلفية بيضاء حول الباركود
        let size = CGSize(width: CGFloat(cg.width) + 80, height: CGFloat(cg.height) + 120)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { _ in
            UIColor.white.setFill()
            UIRectFill(CGRect(origin: .zero, size: size))
            UIImage(cgImage: cg).draw(in: CGRect(x: 40, y: 30, width: CGFloat(cg.width), height: CGFloat(cg.height)))
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 34),
                .foregroundColor: UIColor.black,
            ]
            let label = text as NSString
            let w = label.size(withAttributes: attrs).width
            label.draw(at: CGPoint(x: (size.width - w) / 2, y: size.height - 70), withAttributes: attrs)
        }
    }
    static func passwords(length: Int, count: Int, symbols: Bool, digits: Bool) -> [String] {
        var pool = Array("abcdefghjkmnpqrstuvwxyzABCDEFGHJKMNPQRSTUVWXYZ")
        if digits { pool += Array("23456789") }
        if symbols { pool += Array("!@#$%^&*()-_=+") }
        var rng = SystemRandomNumberGenerator()
        return (0..<max(1, count)).map { _ in
            String((0..<max(4, length)).map { _ in pool[Int(rng.next() % UInt64(pool.count))] })
        }
    }
    static func parseHexColor(_ text: String) -> (r: Int, g: Int, b: Int)? {
        var s = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "#", with: "")
        if s.count == 3 { s = s.map { "\($0)\($0)" }.joined() }
        guard s.count == 6, let v = Int(s, radix: 16) else { return nil }
        return ((v >> 16) & 255, (v >> 8) & 255, v & 255)
    }
    static func colorReport(_ text: String) throws -> String {
        guard let c = parseHexColor(text) else { throw FWError.msg("رمز لون غير صحيح، مثال: #0E7A6E") }
        let r = Double(c.r) / 255, g = Double(c.g) / 255, b = Double(c.b) / 255
        let mx = max(r, g, b), mn = min(r, g, b)
        var h = 0.0
        if mx != mn {
            if mx == r { h = 60 * ((g - b) / (mx - mn)).truncatingRemainder(dividingBy: 6) }
            else if mx == g { h = 60 * ((b - r) / (mx - mn) + 2) }
            else { h = 60 * ((r - g) / (mx - mn) + 4) }
        }
        if h < 0 { h += 360 }
        let sat = mx == 0 ? 0 : (mx - mn) / mx
        func hex(_ r: Int, _ g: Int, _ b: Int) -> String { String(format: "#%02X%02X%02X", r, g, b) }
        func shade(_ f: Double) -> String {
            hex(min(255, Int(Double(c.r) * f)), min(255, Int(Double(c.g) * f)), min(255, Int(Double(c.b) * f)))
        }
        func tint(_ f: Double) -> String {
            hex(Int(Double(c.r) + (255 - Double(c.r)) * f),
                Int(Double(c.g) + (255 - Double(c.g)) * f),
                Int(Double(c.b) + (255 - Double(c.b)) * f))
        }
        return """
        الرمز: \(hex(c.r, c.g, c.b))
        الأحمر والأخضر والأزرق: \(c.r)، \(c.g)، \(c.b)
        الصبغة والتشبع والسطوع: \(Int(h.rounded())) درجة، \(Int((sat * 100).rounded()))٪، \(Int((mx * 100).rounded()))٪
        اللون المكمل: \(hex(255 - c.r, 255 - c.g, 255 - c.b))
        أفتح: \(tint(0.35)) ثم \(tint(0.65))
        أغمق: \(shade(0.7)) ثم \(shade(0.45))
        """
    }
    static func parseDate(_ text: String) -> Date? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.date(from: text.trimmingCharacters(in: .whitespaces))
    }
}
