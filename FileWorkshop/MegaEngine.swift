import Foundation
import UIKit
import CryptoKit
import CoreImage

/// منفذ أدوات التوسعة: يقرأ preset المدخل وينفذ العملية الحقيقية المقابلة
enum MegaEngine {

    static let knownKinds: Set<String> = [
        "unit", "currency", "base", "timezone", "calendar", "colorConvert", "colorPalette",
        "colorContrast", "textOp", "naming", "encode", "hashText", "validate", "generate",
        "calc", "qr", "code", "aiText", "aiFile", "aiLibrary", "aiPC",
        "imgPreset", "pdfPreset", "filePreset", "template", "recipe", "mediaPreset",
    ]

    static func num(_ p: [String: String], _ key: String, _ def: Double = 0) -> Double {
        let raw = (p[key] ?? "").replacingOccurrences(of: "٫", with: ".")
            .replacingOccurrences(of: ",", with: ".")
        return Double(raw) ?? def
    }
    static func str(_ p: [String: String], _ key: String, _ def: String = "") -> String {
        p[key] ?? def
    }
    static func presetInt(_ preset: [String: String], _ key: String, _ def: Int = 0) -> Int {
        Int(preset[key] ?? "") ?? def
    }
    static func presetDouble(_ preset: [String: String], _ key: String, _ def: Double = 0) -> Double {
        Double(preset[key] ?? "") ?? def
    }

    static func run(tool: ToolDef, inputs: [URL], params: [String: String],
                    text: String, settings: AppSettings) async throws -> ToolResult {
        let preset = tool.preset
        switch preset["kind"] ?? "" {
        case "unit": return try runUnit(preset: preset, params: params)
        case "currency": return try runCurrency(preset: preset, params: params)
        case "base": return try runBase(preset: preset, text: text)
        case "timezone": return try runTimezone(preset: preset, params: params)
        case "calendar": return try runCalendar(preset: preset, params: params)
        case "colorConvert": return try runColorConvert(preset: preset, params: params)
        case "colorPalette": return try runColorPalette(preset: preset, params: params)
        case "colorContrast": return try runColorContrast(preset: preset, params: params)
        case "textOp": return try MegaTextEngine.runTextOp(preset: preset, text: text)
        case "naming": return try MegaTextEngine.runNaming(preset: preset, text: text)
        case "encode": return try MegaTextEngine.runEncode(preset: preset, text: text)
        case "hashText": return try MegaTextEngine.runHash(preset: preset, params: params, text: text)
        case "validate": return try MegaTextEngine.runValidate(preset: preset, text: text)
        case "generate": return try MegaTextEngine.runGenerate(preset: preset)
        case "calc": return try MegaCalcEngine.run(preset: preset, params: params)
        case "qr": return try runQR(preset: preset, text: text)
        case "code": return try runCode(preset: preset, text: text)
        case "aiText", "aiFile", "aiLibrary", "aiPC":
            return try await AIEngine.run(tool: tool, inputs: inputs, params: params,
                                          text: text, settings: settings)
        case "imgPreset", "pdfPreset", "filePreset", "template", "recipe", "mediaPreset":
            return try await MegaFileEngine.run(tool: tool, inputs: inputs, params: params, text: text)
        default:
            throw FWError.msg("أداة غير معروفة في الكتالوج")
        }
    }

    // MARK: الوحدات والعملات وأنظمة العد

    static func convertUnit(value: Double, group: Int, from: Int, to: Int) throws -> Double {
        guard MegaCatalog.unitGroups.indices.contains(group) else { throw FWError.msg("فئة وحدات غير معروفة") }
        let g = MegaCatalog.unitGroups[group]
        guard g.units.indices.contains(from), g.units.indices.contains(to) else {
            throw FWError.msg("وحدة غير معروفة")
        }
        if g.special == "temp" {
            let names = ["درجة مئوية", "درجة فهرنهايت", "كلفن", "رانكين"]
            let celsius: Double
            switch names[from] {
            case "درجة فهرنهايت": celsius = (value - 32) * 5 / 9
            case "كلفن": celsius = value - 273.15
            case "رانكين": celsius = (value - 491.67) * 5 / 9
            default: celsius = value
            }
            switch names[to] {
            case "درجة فهرنهايت": return celsius * 9 / 5 + 32
            case "كلفن": return celsius + 273.15
            case "رانكين": return (celsius + 273.15) * 9 / 5
            default: return celsius
            }
        }
        return value * g.units[from].factor / g.units[to].factor
    }

    private static func runUnit(preset: [String: String], params: [String: String]) throws -> ToolResult {
        let group = presetInt(preset, "group"), from = presetInt(preset, "from"), to = presetInt(preset, "to")
        let value = num(params, "value", 1)
        let result = try convertUnit(value: value, group: group, from: from, to: to)
        let g = MegaCatalog.unitGroups[group]
        return ToolResult(message: "تم التحويل.",
                          text: "\(Fmt.num(value)) \(g.units[from].ar) = \(Fmt.num(result)) \(g.units[to].ar)")
    }

    private static func runCurrency(preset: [String: String], params: [String: String]) throws -> ToolResult {
        let from = MegaCatalog.currencies[presetInt(preset, "from")]
        let to = MegaCatalog.currencies[presetInt(preset, "to")]
        let amount = num(params, "value")
        let rate = num(params, "rate")
        if rate <= 0 { throw FWError.msg("أدخل سعر صرف اليوم بنفسك أولًا، فلا نعرض سعرًا جاهزًا قد يكون قديمًا") }
        let result = amount * rate
        return ToolResult(message: "تم الحساب بسعرك المدخل.",
                          text: "\(Fmt.num(amount)) \(from.ar) بسعر \(Fmt.num(rate)) = \(Fmt.num(result)) \(to.ar)")
    }

    static func convertBase(_ raw: String, from: Int, to: Int) throws -> String {
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.isEmpty { throw FWError.msg("اكتب العدد أولًا") }
        var body = cleaned
        var negative = false
        if body.hasPrefix("-") { negative = true; body = String(body.dropFirst()) }
        guard let value = Int64(body, radix: from) else {
            throw FWError.msg("العدد غير صالح في الأساس \(from)")
        }
        let out = String(value, radix: to, uppercase: true)
        return negative ? "-" + out : out
    }

    private static func runBase(preset: [String: String], text: String) throws -> ToolResult {
        let from = presetInt(preset, "from"), to = presetInt(preset, "to")
        let result = try convertBase(text, from: from, to: to)
        return ToolResult(message: "تم التحويل.",
                          text: "\(text.trimmingCharacters(in: .whitespaces)) في الأساس \(from) = \(result) في الأساس \(to)")
    }

    // MARK: الوقت والتقاويم

    static func parseDateTime(_ raw: String) -> Date? {
        let formats = ["yyyy-MM-dd HH:mm", "yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd"]
        for format in formats {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.dateFormat = format
            if let date = f.date(from: raw.trimmingCharacters(in: .whitespaces)) { return date }
        }
        return nil
    }

    private static func runTimezone(preset: [String: String], params: [String: String]) throws -> ToolResult {
        let from = MegaCatalog.timeZones[presetInt(preset, "from")]
        let to = MegaCatalog.timeZones[presetInt(preset, "to")]
        guard let fromZone = TimeZone(identifier: from.id), let toZone = TimeZone(identifier: to.id) else {
            throw FWError.msg("منطقة زمنية غير متاحة")
        }
        guard let local = parseDateTime(str(params, "datetime")) else {
            throw FWError.msg("اكتب التاريخ والوقت بالصيغة: سنة-شهر-يوم ساعة:دقيقة")
        }
        // نفسر المدخل كوقت جداري في منطقة المصدر ثم نحوله للحظة ثم لوقت الهدف
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let comps = cal.dateComponents([.year, .month, .day, .hour, .minute, .second], from: local)
        let wallAsUTC = cal.date(from: comps) ?? local
        let offsetFrom = fromZone.secondsFromGMT(for: wallAsUTC)
        let instant = wallAsUTC.addingTimeInterval(TimeInterval(-offsetFrom))
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ar_SA")
        formatter.dateStyle = .full
        formatter.timeStyle = .short
        formatter.timeZone = toZone
        let offsetTo = toZone.secondsFromGMT(for: instant)
        let diffHours = Double(offsetTo - offsetFrom) / 3600
        return ToolResult(message: "تم تحويل الوقت.",
                          text: "في \(to.ar): \(formatter.string(from: instant))\nالفرق عن \(from.ar): \(Fmt.num(diffHours)) ساعة")
    }

    static func calendarIdentifier(_ code: String) -> Calendar.Identifier {
        switch code {
        case "islamic": return .islamic
        case "islamicUmmAlQura": return .islamicUmmAlQura
        case "islamicCivil": return .islamicCivil
        case "buddhist": return .buddhist
        case "japanese": return .japanese
        case "persian": return .persian
        case "hebrew": return .hebrew
        case "chinese": return .chinese
        case "indian": return .indian
        default: return .gregorian
        }
    }

    private static func runCalendar(preset: [String: String], params: [String: String]) throws -> ToolResult {
        let from = MegaCatalog.calendars[presetInt(preset, "from")]
        let to = MegaCatalog.calendars[presetInt(preset, "to")]
        let raw = str(params, "date").trimmingCharacters(in: .whitespaces)
        let parts = raw.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { throw FWError.msg("اكتب التاريخ بالصيغة: سنة-شهر-يوم") }
        var fromCal = Calendar(identifier: calendarIdentifier(from.id))
        fromCal.timeZone = TimeZone(identifier: "UTC")!
        var comps = DateComponents()
        comps.year = parts[0]; comps.month = parts[1]; comps.day = parts[2]
        guard let date = fromCal.date(from: comps) else { throw FWError.msg("تاريخ غير صالح في هذا التقويم") }
        var toCal = Calendar(identifier: calendarIdentifier(to.id))
        toCal.timeZone = TimeZone(identifier: "UTC")!
        let out = toCal.dateComponents([.year, .month, .day], from: date)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ar_SA")
        formatter.calendar = toCal
        formatter.dateStyle = .full
        formatter.timeZone = TimeZone(identifier: "UTC")
        return ToolResult(message: "تم تحويل التاريخ.",
                          text: "\(raw) في التقويم \(from.ar) يوافق \(out.year ?? 0)-\(out.month ?? 0)-\(out.day ?? 0) في التقويم \(to.ar)\n\(formatter.string(from: date))")
    }

    // MARK: الألوان

    struct RGB { var r: Double; var g: Double; var b: Double } // 0...1

    static func parseColor(_ raw: String, format: String) throws -> RGB {
        let value = raw.trimmingCharacters(in: .whitespaces)
        switch format {
        case "hex":
            guard let c = GenTools.parseHexColor(value) else {
                throw FWError.msg("رمز لون غير صحيح، مثال: #0E7A6E")
            }
            return RGB(r: Double(c.r) / 255, g: Double(c.g) / 255, b: Double(c.b) / 255)
        case "rgb", "rgba":
            let parts = value.split { $0 == "," || $0 == " " }.compactMap { Double($0) }
            guard parts.count >= 3 else { throw FWError.msg("اكتب ثلاث قيم مفصولة بفواصل") }
            let scale = (parts.max() ?? 1) > 1 ? 255.0 : 1.0
            return RGB(r: parts[0] / scale, g: parts[1] / scale, b: parts[2] / scale)
        case "hsl", "hsv":
            let parts = value.split { $0 == "," || $0 == " " || $0 == "%" }.compactMap { Double($0) }
            guard parts.count >= 3 else { throw FWError.msg("اكتب الصبغة والتشبع والقيمة مفصولة بفواصل") }
            return format == "hsl"
                ? hslToRGB(h: parts[0], s: parts[1] / 100, l: parts[2] / 100)
                : hsvToRGB(h: parts[0], s: parts[1] / 100, v: parts[2] / 100)
        case "cmyk":
            let parts = value.split { $0 == "," || $0 == " " || $0 == "%" }.compactMap { Double($0) }
            guard parts.count >= 4 else { throw FWError.msg("اكتب أربع قيم مفصولة بفواصل") }
            let c = parts[0] / 100, m = parts[1] / 100, y = parts[2] / 100, k = parts[3] / 100
            return RGB(r: (1 - c) * (1 - k), g: (1 - m) * (1 - k), b: (1 - y) * (1 - k))
        case "lab":
            let parts = value.split { $0 == "," || $0 == " " }.compactMap { Double($0) }
            guard parts.count >= 3 else { throw FWError.msg("اكتب ثلاث قيم مفصولة بفواصل") }
            return labToRGB(l: parts[0], a: parts[1], b: parts[2])
        case "xyz":
            let parts = value.split { $0 == "," || $0 == " " }.compactMap { Double($0) }
            guard parts.count >= 3 else { throw FWError.msg("اكتب ثلاث قيم مفصولة بفواصل") }
            return xyzToRGB(x: parts[0], y: parts[1], z: parts[2])
        case "yiq":
            let parts = value.split { $0 == "," || $0 == " " }.compactMap { Double($0) }
            guard parts.count >= 3 else { throw FWError.msg("اكتب ثلاث قيم مفصولة بفواصل") }
            let y = parts[0], i = parts[1], q = parts[2]
            return RGB(r: clamp01(y + 0.956 * i + 0.619 * q),
                       g: clamp01(y - 0.272 * i - 0.647 * q),
                       b: clamp01(y - 1.106 * i + 1.703 * q))
        default:
            throw FWError.msg("صيغة لون غير معروفة")
        }
    }

    static func clamp01(_ v: Double) -> Double { min(1, max(0, v)) }

    static func hslToRGB(h: Double, s: Double, l: Double) -> RGB {
        let c = (1 - abs(2 * l - 1)) * s
        let x = c * (1 - abs((h / 60).truncatingRemainder(dividingBy: 2) - 1))
        let m = l - c / 2
        let base = hueBase(h: h, c: c, x: x)
        return RGB(r: base.r + m, g: base.g + m, b: base.b + m)
    }

    static func hsvToRGB(h: Double, s: Double, v: Double) -> RGB {
        let c = v * s
        let x = c * (1 - abs((h / 60).truncatingRemainder(dividingBy: 2) - 1))
        let m = v - c
        let base = hueBase(h: h, c: c, x: x)
        return RGB(r: base.r + m, g: base.g + m, b: base.b + m)
    }

    private static func hueBase(h: Double, c: Double, x: Double) -> RGB {
        let hue = ((h.truncatingRemainder(dividingBy: 360)) + 360).truncatingRemainder(dividingBy: 360)
        switch hue {
        case 0..<60: return RGB(r: c, g: x, b: 0)
        case 60..<120: return RGB(r: x, g: c, b: 0)
        case 120..<180: return RGB(r: 0, g: c, b: x)
        case 180..<240: return RGB(r: 0, g: x, b: c)
        case 240..<300: return RGB(r: x, g: 0, b: c)
        default: return RGB(r: c, g: 0, b: x)
        }
    }

    static func rgbToHSL(_ rgb: RGB) -> (h: Double, s: Double, l: Double) {
        let mx = max(rgb.r, rgb.g, rgb.b), mn = min(rgb.r, rgb.g, rgb.b)
        let l = (mx + mn) / 2
        if mx == mn { return (0, 0, l) }
        let d = mx - mn
        let s = l > 0.5 ? d / (2 - mx - mn) : d / (mx + mn)
        return (hue(rgb, mx: mx, mn: mn), s, l)
    }

    static func rgbToHSV(_ rgb: RGB) -> (h: Double, s: Double, v: Double) {
        let mx = max(rgb.r, rgb.g, rgb.b), mn = min(rgb.r, rgb.g, rgb.b)
        let s = mx == 0 ? 0 : (mx - mn) / mx
        return (hue(rgb, mx: mx, mn: mn), s, mx)
    }

    private static func hue(_ rgb: RGB, mx: Double, mn: Double) -> Double {
        if mx == mn { return 0 }
        let d = mx - mn
        var h: Double
        if mx == rgb.r { h = 60 * ((rgb.g - rgb.b) / d).truncatingRemainder(dividingBy: 6) }
        else if mx == rgb.g { h = 60 * ((rgb.b - rgb.r) / d + 2) }
        else { h = 60 * ((rgb.r - rgb.g) / d + 4) }
        if h < 0 { h += 360 }
        return h
    }

    static func rgbToXYZ(_ rgb: RGB) -> (x: Double, y: Double, z: Double) {
        func pivot(_ v: Double) -> Double { v > 0.04045 ? pow((v + 0.055) / 1.055, 2.4) : v / 12.92 }
        let r = pivot(rgb.r), g = pivot(rgb.g), b = pivot(rgb.b)
        return ((r * 0.4124 + g * 0.3576 + b * 0.1805) * 100,
                (r * 0.2126 + g * 0.7152 + b * 0.0722) * 100,
                (r * 0.0193 + g * 0.1192 + b * 0.9505) * 100)
    }

    static func xyzToRGB(x: Double, y: Double, z: Double) -> RGB {
        let xx = x / 100, yy = y / 100, zz = z / 100
        var r = xx * 3.2406 + yy * -1.5372 + zz * -0.4986
        var g = xx * -0.9689 + yy * 1.8758 + zz * 0.0415
        var b = xx * 0.0557 + yy * -0.2040 + zz * 1.0570
        func pivot(_ v: Double) -> Double {
            v > 0.0031308 ? 1.055 * pow(v, 1 / 2.4) - 0.055 : 12.92 * v
        }
        r = pivot(r); g = pivot(g); b = pivot(b)
        return RGB(r: clamp01(r), g: clamp01(g), b: clamp01(b))
    }

    static func rgbToLab(_ rgb: RGB) -> (l: Double, a: Double, b: Double) {
        let xyz = rgbToXYZ(rgb)
        func f(_ t: Double) -> Double { t > 0.008856 ? pow(t, 1.0 / 3) : 7.787 * t + 16.0 / 116 }
        let fx = f(xyz.x / 95.047), fy = f(xyz.y / 100), fz = f(xyz.z / 108.883)
        return (116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz))
    }

    static func labToRGB(l: Double, a: Double, b: Double) -> RGB {
        let fy = (l + 16) / 116
        let fx = a / 500 + fy
        let fz = fy - b / 200
        func inv(_ t: Double) -> Double { pow(t, 3) > 0.008856 ? pow(t, 3) : (t - 16.0 / 116) / 7.787 }
        return xyzToRGB(x: inv(fx) * 95.047, y: l > 903.3 * 0.008856 ? pow(fy, 3) * 100 : l / 903.3 * 100,
                        z: inv(fz) * 108.883)
    }

    static func formatColor(_ rgb: RGB, format: String) -> String {
        let r = Int((clamp01(rgb.r) * 255).rounded())
        let g = Int((clamp01(rgb.g) * 255).rounded())
        let b = Int((clamp01(rgb.b) * 255).rounded())
        switch format {
        case "hex": return String(format: "#%02X%02X%02X", r, g, b)
        case "rgb": return "\(r), \(g), \(b)"
        case "rgba": return "\(r), \(g), \(b), 1"
        case "hsl":
            let hsl = rgbToHSL(rgb)
            return "\(Int(hsl.h.rounded())), \(Int((hsl.s * 100).rounded()))%, \(Int((hsl.l * 100).rounded()))%"
        case "hsv":
            let hsv = rgbToHSV(rgb)
            return "\(Int(hsv.h.rounded())), \(Int((hsv.s * 100).rounded()))%, \(Int((hsv.v * 100).rounded()))%"
        case "cmyk":
            let k = 1 - max(rgb.r, rgb.g, rgb.b)
            if k >= 1 { return "0%, 0%, 0%, 100%" }
            let c = (1 - rgb.r - k) / (1 - k), m = (1 - rgb.g - k) / (1 - k), y = (1 - rgb.b - k) / (1 - k)
            return "\(Int((c * 100).rounded()))%, \(Int((m * 100).rounded()))%, \(Int((y * 100).rounded()))%, \(Int((k * 100).rounded()))%"
        case "lab":
            let lab = rgbToLab(rgb)
            return "\(Fmt.num(lab.l)), \(Fmt.num(lab.a)), \(Fmt.num(lab.b))"
        case "xyz":
            let xyz = rgbToXYZ(rgb)
            return "\(Fmt.num(xyz.x)), \(Fmt.num(xyz.y)), \(Fmt.num(xyz.z))"
        case "yiq":
            let y = 0.299 * rgb.r + 0.587 * rgb.g + 0.114 * rgb.b
            let i = 0.596 * rgb.r - 0.274 * rgb.g - 0.322 * rgb.b
            let q = 0.211 * rgb.r - 0.523 * rgb.g + 0.312 * rgb.b
            return "\(Fmt.num(y)), \(Fmt.num(i)), \(Fmt.num(q))"
        default: return String(format: "#%02X%02X%02X", r, g, b)
        }
    }

    private static func runColorConvert(preset: [String: String], params: [String: String]) throws -> ToolResult {
        let from = preset["from"] ?? "hex", to = preset["to"] ?? "rgb"
        let rgb = try parseColor(str(params, "color", "#0E7A6E"), format: from)
        return ToolResult(message: "تم تحويل اللون.",
                          text: "\(formatColor(rgb, format: from)) ← \(formatColor(rgb, format: to))\nالرمز السداسي: \(formatColor(rgb, format: "hex"))")
    }

    private static func runColorPalette(preset: [String: String], params: [String: String]) throws -> ToolResult {
        let rgb = try parseColor(str(params, "color", "#0E7A6E"), format: "hex")
        let steps = max(2, presetInt(preset, "steps", 5))
        let mode = preset["mode"] ?? "mono"
        let hsl = rgbToHSL(rgb)
        var colors: [RGB] = []
        switch mode {
        case "complementary":
            for i in 0..<steps {
                let h = hsl.h + (i % 2 == 0 ? 0 : 180)
                let l = 0.25 + 0.5 * Double(i) / Double(max(1, steps - 1))
                colors.append(hslToRGB(h: h, s: hsl.s, l: l))
            }
        case "triadic", "square", "tetradic", "split", "analogous":
            let offsets: [Double]
            switch mode {
            case "triadic": offsets = [0, 120, 240]
            case "square": offsets = [0, 90, 180, 270]
            case "tetradic": offsets = [0, 60, 180, 240]
            case "split": offsets = [0, 150, 210]
            default: offsets = [0, 30, 60, -30, -60]
            }
            for i in 0..<steps {
                colors.append(hslToRGB(h: hsl.h + offsets[i % offsets.count], s: hsl.s, l: hsl.l))
            }
        case "tints":
            for i in 0..<steps {
                let f = Double(i) / Double(max(1, steps - 1)) * 0.85
                colors.append(RGB(r: rgb.r + (1 - rgb.r) * f, g: rgb.g + (1 - rgb.g) * f, b: rgb.b + (1 - rgb.b) * f))
            }
        case "shades":
            for i in 0..<steps {
                let f = 1 - Double(i) / Double(max(1, steps - 1)) * 0.85
                colors.append(RGB(r: rgb.r * f, g: rgb.g * f, b: rgb.b * f))
            }
        case "tones":
            for i in 0..<steps {
                let f = Double(i) / Double(max(1, steps - 1))
                colors.append(RGB(r: rgb.r + (0.5 - rgb.r) * f, g: rgb.g + (0.5 - rgb.g) * f, b: rgb.b + (0.5 - rgb.b) * f))
            }
        default: // mono
            for i in 0..<steps {
                let l = 0.15 + 0.7 * Double(i) / Double(max(1, steps - 1))
                colors.append(hslToRGB(h: hsl.h, s: hsl.s, l: l))
            }
        }
        let lines = colors.enumerated().map { "\($0.offset + 1). \(formatColor($0.element, format: "hex"))" }
        return ToolResult(message: "هذه لوحتك.", text: lines.joined(separator: "\n"))
    }

    static func luminance(_ rgb: RGB) -> Double {
        func f(_ v: Double) -> Double { v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * f(rgb.r) + 0.7152 * f(rgb.g) + 0.0722 * f(rgb.b)
    }

    private static func runColorContrast(preset: [String: String], params: [String: String]) throws -> ToolResult {
        let fg = try parseColor(str(params, "color", "#0E7A6E"), format: "hex")
        let bg = try parseColor(preset["bg"] ?? "#FFFFFF", format: "hex")
        let l1 = luminance(fg), l2 = luminance(bg)
        let ratio = (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
        let verdict = ratio >= 7 ? "ممتاز للنصوص الصغيرة والكبيرة"
            : ratio >= 4.5 ? "جيد للنصوص الصغيرة والكبيرة"
            : ratio >= 3 ? "يصلح للنصوص الكبيرة فقط" : "ضعيف، غيّر أحد اللونين"
        return ToolResult(message: "هذا تباين لونك.",
                          text: "نسبة التباين: \(Fmt.num(ratio)) إلى واحد\nالحكم: \(verdict)")
    }

    // MARK: الرموز

    static func qrPayload(type: String, text: String) -> String {
        let lines = text.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
        func line(_ i: Int) -> String { i < lines.count ? lines[i] : "" }
        switch type {
        case "wifi":
            return "WIFI:T:WPA;S:\(line(0));P:\(line(1));;"
        case "vcard":
            return "BEGIN:VCARD\nVERSION:3.0\nFN:\(line(0))\nTEL:\(line(1))\nEMAIL:\(line(2))\nEND:VCARD"
        case "sms":
            return "SMSTO:\(line(0)):\(line(1))"
        case "email":
            let subject = line(1).addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            let body = line(2).addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            return "mailto:\(line(0))?subject=\(subject)&body=\(body)"
        case "tel":
            return "tel:\(line(0))"
        case "geo":
            return "geo:\(line(0)),\(line(1))"
        case "event":
            return "BEGIN:VEVENT\nSUMMARY:\(line(0))\nDTSTART:\(line(1))\nDTEND:\(line(2))\nEND:VEVENT"
        case "whatsapp":
            let msg = line(1).addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            return "https://wa.me/\(line(0).filter { $0.isNumber })?text=\(msg)"
        default:
            return text
        }
    }

    static func codeImage(text: String, type: String, size: CGFloat, correction: String = "M") -> UIImage? {
        let filterName: String
        switch type {
        case "aztec": filterName = "CIAztecCodeGenerator"
        case "pdf417": filterName = "CIPDF417BarcodeGenerator"
        case "code128": filterName = "CICode128BarcodeGenerator"
        default: filterName = "CIQRCodeGenerator"
        }
        guard let filter = CIFilter(name: filterName) else { return nil }
        filter.setValue(Data(text.utf8), forKey: "inputMessage")
        if type == "qr" { filter.setValue(correction, forKey: "inputCorrectionLevel") }
        if type == "code128" { filter.setValue(0, forKey: "inputQuietSpace") }
        guard let out = filter.outputImage else { return nil }
        let scale = max(1, size / max(out.extent.width, out.extent.height))
        let scaled = out.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        let ctx = CIContext()
        guard let cg = ctx.createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cg)
    }

    private static func runQR(preset: [String: String], text: String) throws -> ToolResult {
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw FWError.msg("اكتب المحتوى أولًا")
        }
        let payload = qrPayload(type: preset["type"] ?? "text", text: text)
        guard let image = codeImage(text: payload, type: "qr", size: 1024,
                                    correction: preset["correction"] ?? "M") else {
            throw FWError.msg("تعذر إنشاء الرمز")
        }
        let dest = try ImageTools.save(image, base: "رمز-استجابة", suffix: "", format: "بي إن جي")
        return ToolResult(files: [dest], message: "أنشأنا رمز الاستجابة.", image: image)
    }

    private static func runCode(preset: [String: String], text: String) throws -> ToolResult {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.isEmpty { throw FWError.msg("اكتب النص أو الرقم أولًا") }
        let size = CGFloat(presetInt(preset, "size", 512))
        guard let image = codeImage(text: value, type: preset["type"] ?? "qr", size: size) else {
            throw FWError.msg("تعذر إنشاء الرمز من هذا النص")
        }
        let dest = try ImageTools.save(image, base: "رمز", suffix: "", format: "بي إن جي")
        return ToolResult(files: [dest], message: "أنشأنا الرمز بالمقاس المطلوب.", image: image)
    }
}
