import Foundation

/// تنفيذ الحاسبات المهيأة
enum MegaCalcEngine {

    static func run(preset: [String: String], params: [String: String]) throws -> ToolResult {
        let mode = preset["mode"] ?? ""
        func v(_ key: String, _ def: Double = 0) -> Double { MegaEngine.num(params, key, def) }
        let a = v("a"), b = v("b"), c = v("c"), d = v("d")

        switch mode {
        case "geo2":
            return ToolResult(message: "هذه النتيجة.",
                              text: Fmt.num(try geo2(shape: preset["shape"] ?? "",
                                                     measure: preset["measure"] ?? "area",
                                                     a: a, b: b, c: c, d: d)))
        case "geo3":
            return ToolResult(message: "هذه النتيجة.",
                              text: Fmt.num(try geo3(shape: preset["shape"] ?? "",
                                                     measure: preset["measure"] ?? "volume",
                                                     a: a, b: b, c: c)))
        case "pyth":
            return ToolResult(message: "هذه النتيجة.", text: try pyth(op: preset["op"] ?? "", a: a, b: b, c: c, d: d))
        case "trig":
            return ToolResult(message: "هذه النتيجة.",
                              text: Fmt.num(try trig(fn: preset["fn"] ?? "", value: a,
                                                     degrees: preset["unit"] == "deg")))
        case "mathfn":
            return ToolResult(message: "هذه النتيجة.", text: Fmt.num(try mathfn(fn: preset["fn"] ?? "", value: a)))
        case "logbase":
            let base = MegaEngine.presetDouble(preset, "base", 10)
            guard a > 0, base > 0, base != 1 else { throw FWError.msg("القيمة والأساس يجب أن يكونا موجبين") }
            return ToolResult(message: "هذه النتيجة.", text: Fmt.num(log(a) / log(base)))
        case "power":
            let power = MegaEngine.presetDouble(preset, "power", 2)
            return ToolResult(message: "هذه النتيجة.", text: Fmt.num(pow(a, power)))
        case "root":
            let root = MegaEngine.presetDouble(preset, "root", 2)
            guard a >= 0 || Int(root) % 2 == 1 else { throw FWError.msg("لا جذر زوجي لعدد سالب") }
            let result = a < 0 ? -pow(-a, 1 / root) : pow(a, 1 / root)
            return ToolResult(message: "هذه النتيجة.", text: Fmt.num(result))
        case "percent":
            return ToolResult(message: "هذه النتيجة.", text: try percent(op: preset["op"] ?? "", a: a, b: b))
        case "tip":
            let tip = MegaEngine.presetDouble(preset, "tip")
            let people = max(1, MegaEngine.presetDouble(preset, "people", 1))
            let tipAmount = a * tip / 100
            let total = a + tipAmount
            return ToolResult(message: "هذه حسابات الفاتورة.",
                              text: "الإكرامية: \(Fmt.num(tipAmount))\nالمجموع: \(Fmt.num(total))\nنصيب كل شخص: \(Fmt.num(total / people))")
        case "discount":
            let discount = MegaEngine.presetDouble(preset, "discount")
            let saved = a * discount / 100
            return ToolResult(message: "هذا سعر الخصم.",
                              text: "بعد الخصم: \(Fmt.num(a - saved))\nالتوفير: \(Fmt.num(saved))")
        case "taxAdd":
            let tax = MegaEngine.presetDouble(preset, "tax")
            let amount = a * tax / 100
            return ToolResult(message: "هذا السعر شامل الضريبة.",
                              text: "الضريبة: \(Fmt.num(amount))\nالإجمالي: \(Fmt.num(a + amount))")
        case "taxRemove":
            let tax = MegaEngine.presetDouble(preset, "tax")
            let base = a / (1 + tax / 100)
            return ToolResult(message: "هذه تفاصيل الضريبة.",
                              text: "قبل الضريبة: \(Fmt.num(base))\nالضريبة: \(Fmt.num(a - base))")
        case "loan":
            let years = MegaEngine.presetDouble(preset, "years", 5)
            let months = years * 12
            let monthlyRate = b / 100 / 12
            let payment = monthlyRate == 0 ? a / months
                : a * monthlyRate / (1 - pow(1 + monthlyRate, -months))
            return ToolResult(message: "هذه تفاصيل القرض.",
                              text: "القسط الشهري: \(Fmt.num(payment))\nإجمالي المدفوع: \(Fmt.num(payment * months))\nإجمالي الفائدة: \(Fmt.num(payment * months - a))")
        case "savings":
            let years = MegaEngine.presetDouble(preset, "years", 5)
            let months = years * 12
            let monthlyRate = b / 100 / 12
            let future = monthlyRate == 0 ? a * months
                : a * ((pow(1 + monthlyRate, months) - 1) / monthlyRate)
            return ToolResult(message: "هذه نتيجة الادخار.",
                              text: "المبلغ النهائي: \(Fmt.num(future))\nما ادخرته: \(Fmt.num(a * months))\nالعائد: \(Fmt.num(future - a * months))")
        case "compound":
            let freq = MegaEngine.presetDouble(preset, "freq", 1)
            let years = MegaEngine.presetDouble(preset, "years", 5)
            let future = a * pow(1 + (b / 100) / freq, freq * years)
            return ToolResult(message: "هذه نتيجة الفائدة المركبة.",
                              text: "المبلغ النهائي: \(Fmt.num(future))\nالفائدة: \(Fmt.num(future - a))")
        case "grade":
            return ToolResult(message: "هذه النتيجة.",
                              text: try grade(op: preset["op"] ?? "", a: a, b: b,
                                              list: MegaEngine.str(params, "list")))
        case "bmi":
            guard b > 0 else { throw FWError.msg("أدخل طولًا صحيحًا") }
            let bmi = a / pow(b / 100, 2)
            let category = bmi < 18.5 ? "نحافة" : bmi < 25 ? "وزن صحي" : bmi < 30 ? "زيادة وزن" : "سمنة"
            return ToolResult(message: "هذا مؤشر كتلة جسمك.",
                              text: "المؤشر: \(Fmt.num(bmi))\nالفئة: \(category)")
        case "bmr", "tdee":
            let base = bmr(sex: preset["sex"] ?? "m", weight: a, height: b, age: c)
            if mode == "bmr" {
                return ToolResult(message: "هذا معدل الأيض الأساسي.",
                                  text: "سعرات الراحة اليومية: \(Fmt.num(base)) سعرة")
            }
            let factor = MegaEngine.presetDouble(preset, "factor", 1.2)
            return ToolResult(message: "هذا احتياجك اليومي.",
                              text: "السعرات اليومية الكلية: \(Fmt.num(base * factor)) سعرة\nللنقصان الآمن تقريبًا: \(Fmt.num(base * factor - 500)) سعرة")
        case "idealWeight":
            let meters = bZero(a) / 100
            let low = 18.5 * meters * meters
            let high = 24.9 * meters * meters
            return ToolResult(message: "هذا نطاق وزن صحي تقريبي.",
                              text: "من \(Fmt.num(low)) إلى \(Fmt.num(high)) كيلوغرام")
        case "bodyFat":
            guard b > 0 else { throw FWError.msg("أدخل طولًا صحيحًا") }
            let bmi = a / pow(b / 100, 2)
            let sexValue = preset["sex"] == "m" ? 1.0 : 0.0
            let fat = 1.2 * bmi + 0.23 * c - 10.8 * sexValue - 5.4
            return ToolResult(message: "هذه نسبة دهون تقريبية.",
                              text: "النسبة التقريبية: \(Fmt.num(fat)) بالمئة\nتقدير عام لا يغني عن قياس مختص.")
        case "hrZone":
            let zone = MegaEngine.presetInt(preset, "zone", 1)
            let maxHR = 220 - a
            let low = maxHR * (0.5 + Double(zone - 1) * 0.1)
            let high = maxHR * (0.6 + Double(zone - 1) * 0.1)
            return ToolResult(message: "هذه منطقة نبضك.",
                              text: "أقصى نبض تقريبي: \(Fmt.num(maxHR))\nالمنطقة \(zone): من \(Fmt.num(low)) إلى \(Fmt.num(high)) نبضة بالدقيقة")
        case "pace":
            let pace = MegaEngine.presetDouble(preset, "pace", 6)
            let totalMinutes = a * pace
            let hours = Int(totalMinutes) / 60
            let minutes = Int(totalMinutes) % 60
            let seconds = Int((totalMinutes - Double(Int(totalMinutes))) * 60)
            return ToolResult(message: "هذا زمن السباق.",
                              text: "الزمن: \(hours) ساعة و\(minutes) دقيقة و\(seconds) ثانية\nالسرعة: \(Fmt.num(60 / pace)) كيلومتر بالساعة")
        case "water":
            let liters = a * 0.033 + b * 0.012
            return ToolResult(message: "هذا احتياج ماء تقريبي.",
                              text: "الماء اليومي التقريبي: \(Fmt.num(liters)) لتر")
        case "sleep":
            let raw = MegaEngine.str(params, "time", "23:00")
            let parts = raw.split(separator: ":").compactMap { Int($0) }
            guard parts.count == 2 else { throw FWError.msg("اكتب وقت النوم بالصيغة: ساعة:دقيقة") }
            var lines: [String] = []
            for cycles in 4...6 {
                let total = parts[0] * 60 + parts[1] + 15 + cycles * 90
                let hour = (total / 60) % 24
                let minute = total % 60
                lines.append("\(cycles) دورات: استيقظ \(String(format: "%02d:%02d", hour, minute))")
            }
            return ToolResult(message: "هذه أوقات استيقاظ مناسبة.", text: lines.joined(separator: "\n"))
        case "stat":
            return ToolResult(message: "هذه النتيجة.",
                              text: try stat(op: preset["op"] ?? "", list: MegaEngine.str(params, "list")))
        case "percentile":
            let values = parseNumbers(MegaEngine.str(params, "list")).sorted()
            if values.isEmpty { throw FWError.msg("اكتب قائمة أرقام أولًا") }
            let pct = MegaEngine.presetDouble(preset, "pct", 50)
            let rank = pct / 100 * Double(values.count - 1)
            let low = Int(floor(rank)), high = Int(ceil(rank))
            let value = low == high ? values[low]
                : values[low] + (values[high] - values[low]) * (rank - Double(low))
            return ToolResult(message: "هذه قيمة المئوي.", text: Fmt.num(value))
        case "number":
            return ToolResult(message: "هذه النتيجة.",
                              text: try numberTheory(op: preset["op"] ?? "",
                                                     list: MegaEngine.str(params, "list"),
                                                     text: MegaEngine.str(params, "text")))
        case "dateAdd":
            guard let date = GenTools.parseDate(MegaEngine.str(params, "date")) else {
                throw FWError.msg("اكتب التاريخ بالصيغة: سنة-شهر-يوم")
            }
            let amount = MegaEngine.presetInt(preset, "amount")
            let component: Calendar.Component
            switch preset["unit"] ?? "day" {
            case "week": component = .weekOfYear
            case "month": component = .month
            case "year": component = .year
            case "hour": component = .hour
            case "minute": component = .minute
            default: component = .day
            }
            guard let result = Calendar(identifier: .gregorian)
                .date(byAdding: component, value: amount, to: date) else {
                throw FWError.msg("تعذر حساب التاريخ")
            }
            return ToolResult(message: "هذا التاريخ الناتج.", text: Fmt.date(result))
        case "dateOp":
            return ToolResult(message: "هذه النتيجة.",
                              text: try dateOp(op: preset["op"] ?? "",
                                               date: MegaEngine.str(params, "date"),
                                               date2: MegaEngine.str(params, "date2")))
        case "dateFormat":
            guard let date = GenTools.parseDate(MegaEngine.str(params, "date")) else {
                throw FWError.msg("اكتب التاريخ بالصيغة: سنة-شهر-يوم")
            }
            return ToolResult(message: "هذا التاريخ بالتنسيق المطلوب.",
                              text: formatDate(date, format: preset["format"] ?? "arLong"))
        case "misc":
            return ToolResult(message: "هذه النتيجة.", text: try misc(op: preset["op"] ?? "", a: a, b: b, c: c))
        default:
            throw FWError.msg("حاسبة غير معروفة")
        }
    }

    static func bZero(_ value: Double) -> Double { value }

    static func bmr(sex: String, weight: Double, height: Double, age: Double) -> Double {
        let base = 10 * weight + 6.25 * height - 5 * age
        return sex == "m" ? base + 5 : base - 161
    }

    static func parseNumbers(_ raw: String) -> [Double] {
        raw.split { $0 == "," || $0 == " " || $0 == "\n" || $0 == "،" }
            .compactMap { Double($0) }
    }

    // MARK: الهندسة

    static func geo2(shape: String, measure: String, a: Double, b: Double, c: Double, d: Double) throws -> Double {
        let area = measure == "area"
        switch shape {
        case "square": return area ? a * a : 4 * a
        case "rectangle": return area ? a * b : 2 * (a + b)
        case "circle": return area ? .pi * a * a : 2 * .pi * a
        case "triangle":
            if area { return a * b / 2 }
            return a + c + d
        case "parallelogram": return area ? a * b : 2 * (a + c)
        case "trapezoid":
            if area { return (a + b) / 2 * c }
            let leg = sqrt(pow(abs(a - b) / 2, 2) + c * c)
            return a + b + 2 * leg
        case "rhombus":
            if area { return a * b / 2 }
            return 4 * sqrt(pow(a / 2, 2) + pow(b / 2, 2))
        case "ellipse":
            if area { return .pi * a * b }
            return .pi * (3 * (a + b) - sqrt((3 * a + b) * (a + 3 * b)))
        case "pentagon":
            return area ? 0.25 * sqrt(5 * (5 + 2 * sqrt(5))) * a * a : 5 * a
        case "hexagon":
            return area ? 1.5 * sqrt(3) * a * a : 6 * a
        case "octagon":
            return area ? 2 * (1 + sqrt(2)) * a * a : 8 * a
        case "sector":
            return area ? .pi * a * a * b / 360 : 2 * a + 2 * .pi * a * b / 360
        case "annulus":
            return area ? .pi * (a * a - b * b) : 2 * .pi * (a + b)
        case "polygon":
            let sides = max(3, a)
            if area { return sides * b * b / (4 * tan(.pi / sides)) }
            return sides * b
        default:
            throw FWError.msg("شكل غير معروف")
        }
    }

    static func geo3(shape: String, measure: String, a: Double, b: Double, c: Double) throws -> Double {
        let volume = measure == "volume"
        switch shape {
        case "cube": return volume ? pow(a, 3) : 6 * a * a
        case "cuboid": return volume ? a * b * c : 2 * (a * b + a * c + b * c)
        case "sphere": return volume ? 4.0 / 3 * .pi * pow(a, 3) : 4 * .pi * a * a
        case "cylinder":
            return volume ? .pi * a * a * b : 2 * .pi * a * (a + b)
        case "cone":
            let slant = sqrt(a * a + b * b)
            return volume ? .pi * a * a * b / 3 : .pi * a * (a + slant)
        case "pyramid":
            let slant = sqrt(pow(a / 2, 2) + b * b)
            return volume ? a * a * b / 3 : a * a + 2 * a * slant
        case "prism":
            let triangleArea = a * b / 2
            let hyp = sqrt(a * a + b * b)
            return volume ? triangleArea * c : 2 * triangleArea + (a + b + hyp) * c
        case "hemisphere":
            return volume ? 2.0 / 3 * .pi * pow(a, 3) : 3 * .pi * a * a
        case "torus":
            return volume ? 2 * .pi * .pi * b * a * a : 4 * .pi * .pi * b * a
        case "frustum":
            let slant = sqrt(pow(a - b, 2) + c * c)
            return volume
                ? .pi * c / 3 * (a * a + a * b + b * b)
                : .pi * (a + b) * slant + .pi * (a * a + b * b)
        default:
            throw FWError.msg("شكل غير معروف")
        }
    }

    static func pyth(op: String, a: Double, b: Double, c: Double, d: Double) throws -> String {
        switch op {
        case "hyp":
            return "الوتر: \(Fmt.num(sqrt(a * a + b * b)))"
        case "leg":
            guard a > b else { throw FWError.msg("الوتر يجب أن يكون أكبر من الضلع") }
            return "الضلع: \(Fmt.num(sqrt(a * a - b * b)))"
        case "dist2":
            return "المسافة: \(Fmt.num(sqrt(pow(c - a, 2) + pow(d - b, 2))))"
        case "dist3":
            return "المسافة: \(Fmt.num(sqrt(pow(b - a, 2) + pow(c, 2) + pow(d, 2))))"
        case "midpoint":
            return "نقطة المنتصف: (\(Fmt.num((a + c) / 2))، \(Fmt.num((b + d) / 2)))"
        case "slope":
            guard c != a else { throw FWError.msg("الخط عمودي والميل غير معرف") }
            return "الميل: \(Fmt.num((d - b) / (c - a)))"
        case "lineEq":
            guard c != a else { throw FWError.msg("الخط عمودي") }
            let slope = (d - b) / (c - a)
            let intercept = b - slope * a
            return "الميل: \(Fmt.num(slope))\nالمقطع: \(Fmt.num(intercept))"
        default:
            throw FWError.msg("عملية غير معروفة")
        }
    }

    static func trig(fn: String, value: Double, degrees: Bool) throws -> Double {
        let inverse = ["asin", "acos", "atan"].contains(fn)
        let x = degrees && !inverse ? value * .pi / 180 : value
        let result: Double
        switch fn {
        case "sin": result = sin(x)
        case "cos": result = cos(x)
        case "tan": result = tan(x)
        case "cot": result = 1 / tan(x)
        case "sec": result = 1 / cos(x)
        case "csc": result = 1 / sin(x)
        case "asin":
            guard (-1...1).contains(value) else { throw FWError.msg("القيمة خارج النطاق") }
            result = asin(value)
        case "acos":
            guard (-1...1).contains(value) else { throw FWError.msg("القيمة خارج النطاق") }
            result = acos(value)
        case "atan": result = atan(value)
        case "sinh": result = sinh(x)
        case "cosh": result = cosh(x)
        case "tanh": result = tanh(x)
        default: throw FWError.msg("دالة غير معروفة")
        }
        if inverse && degrees { return result * 180 / .pi }
        if !result.isFinite { throw FWError.msg("النتيجة غير معرفة عند هذه القيمة") }
        return result
    }

    static func mathfn(fn: String, value: Double) throws -> Double {
        switch fn {
        case "log10":
            guard value > 0 else { throw FWError.msg("القيمة يجب أن تكون موجبة") }
            return log10(value)
        case "ln":
            guard value > 0 else { throw FWError.msg("القيمة يجب أن تكون موجبة") }
            return log(value)
        case "log2":
            guard value > 0 else { throw FWError.msg("القيمة يجب أن تكون موجبة") }
            return log2(value)
        case "exp": return exp(value)
        case "sqrt":
            guard value >= 0 else { throw FWError.msg("لا جذر لعدد سالب") }
            return sqrt(value)
        case "cbrt": return value < 0 ? -pow(-value, 1.0 / 3) : pow(value, 1.0 / 3)
        case "inv":
            guard value != 0 else { throw FWError.msg("لا مقلوب للصفر") }
            return 1 / value
        case "abs": return abs(value)
        case "fact":
            guard value >= 0, value <= 170, value == value.rounded() else {
                throw FWError.msg("المضروب لعدد صحيح بين صفر ومئة وسبعين")
            }
            return (1...max(1, Int(value))).reduce(1.0) { $0 * Double($1) } * (value == 0 ? 1 : 1)
        case "round": return value.rounded()
        case "floor": return floor(value)
        case "ceil": return ceil(value)
        default: throw FWError.msg("دالة غير معروفة")
        }
    }

    static func percent(op: String, a: Double, b: Double) throws -> String {
        switch op {
        case "of": return Fmt.num(a * b / 100)
        case "what":
            guard b != 0 else { throw FWError.msg("المقام صفر") }
            return "\(Fmt.num(a / b * 100)) بالمئة"
        case "increase": return Fmt.num(a * (1 + b / 100))
        case "decrease": return Fmt.num(a * (1 - b / 100))
        case "change":
            guard a != 0 else { throw FWError.msg("القيمة الأصلية صفر") }
            return "\(Fmt.num((b - a) / abs(a) * 100)) بالمئة"
        case "diff":
            let avg = (a + b) / 2
            guard avg != 0 else { throw FWError.msg("المتوسط صفر") }
            return "\(Fmt.num(abs(a - b) / abs(avg) * 100)) بالمئة"
        case "beforeIncrease":
            guard b != -100 else { throw FWError.msg("نسبة غير صالحة") }
            return Fmt.num(a / (1 + b / 100))
        case "beforeDiscount":
            guard b < 100 else { throw FWError.msg("نسبة الخصم يجب أن تكون أقل من مئة") }
            return Fmt.num(a / (1 - b / 100))
        case "discountPct":
            guard a != 0 else { throw FWError.msg("السعر الأصلي صفر") }
            return "\(Fmt.num((a - b) / a * 100)) بالمئة"
        case "margin":
            guard a != 0 else { throw FWError.msg("سعر البيع صفر") }
            return "\(Fmt.num((a - b) / a * 100)) بالمئة"
        default: throw FWError.msg("عملية غير معروفة")
        }
    }

    static func grade(op: String, a: Double, b: Double, list: String) throws -> String {
        switch op {
        case "gradePct":
            guard b != 0 else { throw FWError.msg("الدرجة الكاملة صفر") }
            return "\(Fmt.num(a / b * 100)) بالمئة"
        case "gpa5":
            return "المعدل من خمسة: \(Fmt.num(a / 100 * 5))"
        case "gpa4":
            return "المعدل من أربعة: \(Fmt.num(a / 100 * 4))"
        case "needed":
            let needed = b - a
            return needed <= 0 ? "وصلت هدفك بالفعل." : "تحتاج \(Fmt.num(needed)) درجة إضافية."
        case "gradeAvg":
            let values = parseNumbers(list)
            if values.isEmpty { throw FWError.msg("اكتب قائمة درجات مفصولة بفواصل") }
            return "المتوسط: \(Fmt.num(values.reduce(0, +) / Double(values.count)))"
        default: throw FWError.msg("عملية غير معروفة")
        }
    }

    static func stat(op: String, list: String) throws -> String {
        let values = parseNumbers(list)
        if values.isEmpty { throw FWError.msg("اكتب قائمة أرقام مفصولة بفواصل") }
        let sorted = values.sorted()
        let mean = values.reduce(0, +) / Double(values.count)
        func median(_ array: [Double]) -> Double {
            if array.isEmpty { return sorted.first ?? 0 }
            let mid = array.count / 2
            return array.count % 2 == 0 ? (array[mid - 1] + array[mid]) / 2 : array[mid]
        }
        switch op {
        case "mean": return Fmt.num(mean)
        case "median": return Fmt.num(median(sorted))
        case "mode":
            var counts: [Double: Int] = [:]
            for value in values { counts[value, default: 0] += 1 }
            let best = counts.values.max() ?? 0
            let modes = counts.filter { $0.value == best }.keys.sorted()
            return modes.map { Fmt.num($0) }.joined(separator: "، ")
        case "range": return Fmt.num((sorted.last ?? 0) - (sorted.first ?? 0))
        case "variance", "std", "se", "cv":
            let variance = values.reduce(0) { $0 + pow($1 - mean, 2) } / Double(values.count)
            switch op {
            case "variance": return Fmt.num(variance)
            case "std": return Fmt.num(sqrt(variance))
            case "se": return Fmt.num(sqrt(variance) / sqrt(Double(values.count)))
            default:
                guard mean != 0 else { throw FWError.msg("المتوسط صفر") }
                return "\(Fmt.num(sqrt(variance) / abs(mean) * 100)) بالمئة"
            }
        case "q1":
            return Fmt.num(median(Array(sorted.prefix(sorted.count / 2))))
        case "q3":
            return Fmt.num(median(Array(sorted.suffix(sorted.count / 2))))
        case "sum": return Fmt.num(values.reduce(0, +))
        case "product": return Fmt.num(values.reduce(1, *))
        case "max": return Fmt.num(sorted.last ?? 0)
        case "min": return Fmt.num(sorted.first ?? 0)
        case "geomean":
            guard values.allSatisfy({ $0 > 0 }) else { throw FWError.msg("يلزم أرقام موجبة") }
            return Fmt.num(pow(values.reduce(1, *), 1 / Double(values.count)))
        case "harmean":
            guard values.allSatisfy({ $0 != 0 }) else { throw FWError.msg("لا صفر في القائمة") }
            return Fmt.num(Double(values.count) / values.reduce(0) { $0 + 1 / $1 })
        default: throw FWError.msg("عملية غير معروفة")
        }
    }

    static func isPrime(_ n: Int) -> Bool {
        if n < 2 { return false }
        if n < 4 { return true }
        var i = 2
        while i * i <= n {
            if n % i == 0 { return false }
            i += i == 2 ? 1 : 2
        }
        return true
    }

    static func numberTheory(op: String, list: String, text: String) throws -> String {
        let values = parseNumbers(list).map { Int($0) }
        let n = values.first ?? 0
        switch op {
        case "isPrime":
            return isPrime(n) ? "\(n) عدد أولي." : "\(n) ليس عددًا أوليًا."
        case "factorize":
            guard n > 1 else { throw FWError.msg("أدخل عددًا أكبر من واحد") }
            var remaining = n
            var factors: [String] = []
            var divisor = 2
            while divisor * divisor <= remaining {
                var count = 0
                while remaining % divisor == 0 {
                    remaining /= divisor
                    count += 1
                }
                if count > 0 { factors.append(count > 1 ? "\(divisor)^\(count)" : "\(divisor)") }
                divisor += divisor == 2 ? 1 : 2
            }
            if remaining > 1 { factors.append("\(remaining)") }
            return factors.joined(separator: " × ")
        case "divisors", "divisorCount", "divisorSum", "perfect":
            guard n > 0 else { throw FWError.msg("أدخل عددًا موجبًا") }
            let divisors = (1...n).filter { n % $0 == 0 }
            switch op {
            case "divisors": return divisors.map(String.init).joined(separator: "، ")
            case "divisorCount": return String(divisors.count)
            case "divisorSum": return String(divisors.reduce(0, +))
            default:
                let proper = divisors.dropLast().reduce(0, +)
                return proper == n ? "\(n) عدد كامل." : "\(n) ليس عددًا كاملًا."
            }
        case "nextPrime":
            var candidate = n + 1
            while !isPrime(candidate) { candidate += 1 }
            return String(candidate)
        case "primesUpTo":
            guard n >= 2, n <= 100000 else { throw FWError.msg("أدخل حدًا بين اثنين ومئة ألف") }
            return (2...n).filter { isPrime($0) }.map(String.init).joined(separator: "، ")
        case "fib":
            guard n >= 0, n <= 90 else { throw FWError.msg("أدخل عددًا بين صفر وتسعين") }
            var a: Int64 = 0, b: Int64 = 1
            for _ in 0..<n { (a, b) = (b, a + b) }
            return String(a)
        case "fibSeq":
            guard n >= 1, n <= 50 else { throw FWError.msg("أدخل عددًا بين واحد وخمسين") }
            var seq: [Int64] = []
            var a: Int64 = 0, b: Int64 = 1
            for _ in 0..<n {
                seq.append(a)
                (a, b) = (b, a + b)
            }
            return seq.map(String.init).joined(separator: "، ")
        case "toRoman":
            guard (1...3999).contains(n) else { throw FWError.msg("أدخل عددًا بين واحد وثلاثة آلاف وتسعمائة وتسعة وتسعين") }
            return roman(n)
        case "fromRoman":
            let value = try parseRoman(text.trimmingCharacters(in: .whitespaces).uppercased())
            return String(value)
        case "simplifyFraction":
            guard values.count >= 2, values[1] != 0 else { throw FWError.msg("اكتب البسط والمقام مفصولين بفاصلة") }
            let g = gcd(abs(values[0]), abs(values[1]))
            return "\(values[0] / g) / \(values[1] / g)"
        case "fractionDecimal":
            let nums = parseNumbers(list)
            guard nums.count >= 2, nums[1] != 0 else { throw FWError.msg("اكتب البسط والمقام مفصولين بفاصلة") }
            return Fmt.num(nums[0] / nums[1])
        case "decimalFraction":
            let nums = parseNumbers(list)
            guard let value = nums.first else { throw FWError.msg("اكتب العدد العشري") }
            var numerator = value
            var denominator = 1.0
            while numerator != numerator.rounded() && denominator < 1e9 {
                numerator *= 10
                denominator *= 10
            }
            let g = gcd(Int(abs(numerator)), Int(denominator))
            return "\(Int(numerator) / g) / \(Int(denominator) / g)"
        case "gcd":
            guard values.count >= 2 else { throw FWError.msg("اكتب عددين مفصولين بفاصلة") }
            return String(gcd(abs(values[0]), abs(values[1])))
        case "lcm":
            guard values.count >= 2, values[0] != 0, values[1] != 0 else {
                throw FWError.msg("اكتب عددين غير صفريين مفصولين بفاصلة")
            }
            return String(abs(values[0] * values[1]) / gcd(abs(values[0]), abs(values[1])))
        case "perm", "comb":
            guard values.count >= 2 else { throw FWError.msg("اكتب العدد الكلي وعدد الاختيار مفصولين بفاصلة") }
            let total = values[0], choose = values[1]
            guard choose >= 0, choose <= total, total <= 170 else {
                throw FWError.msg("قيم غير صالحة للتباديل والتوافيق")
            }
            func factorial(_ value: Int) -> Double {
                value <= 1 ? 1 : (2...value).reduce(1.0) { $0 * Double($1) }
            }
            let result = op == "perm"
                ? factorial(total) / factorial(total - choose)
                : factorial(total) / (factorial(choose) * factorial(total - choose))
            return Fmt.num(result)
        case "quadratic":
            let nums = parseNumbers(list)
            guard nums.count >= 3, nums[0] != 0 else {
                throw FWError.msg("اكتب المعاملات الثلاثة مفصولة بفواصل")
            }
            let disc = nums[1] * nums[1] - 4 * nums[0] * nums[2]
            if disc < 0 { return "لا حلول حقيقية، المميز سالب." }
            let root = sqrt(disc)
            let x1 = (-nums[1] + root) / (2 * nums[0])
            let x2 = (-nums[1] - root) / (2 * nums[0])
            return "الحل الأول: \(Fmt.num(x1))\nالحل الثاني: \(Fmt.num(x2))"
        case "linear":
            let nums = parseNumbers(list)
            guard nums.count >= 2, nums[0] != 0 else {
                throw FWError.msg("اكتب المعامل والثابت مفصولين بفاصلة")
            }
            return "الحل: \(Fmt.num(-nums[1] / nums[0]))"
        case "golden":
            let nums = parseNumbers(list)
            guard let total = nums.first else { throw FWError.msg("اكتب المجموع") }
            let big = total / 1.6180339887
            return "الجزء الأكبر: \(Fmt.num(big))\nالجزء الأصغر: \(Fmt.num(total - big))"
        case "wordsAr":
            return arabicWords(n)
        case "wordsEn":
            let formatter = NumberFormatter()
            formatter.numberStyle = .spellOut
            formatter.locale = Locale(identifier: "en_US")
            return formatter.string(from: NSNumber(value: n)) ?? String(n)
        default:
            throw FWError.msg("عملية غير معروفة")
        }
    }

    static func gcd(_ a: Int, _ b: Int) -> Int {
        var x = a, y = b
        while y != 0 { (x, y) = (y, x % y) }
        return max(1, x)
    }

    static func roman(_ value: Int) -> String {
        let table: [(Int, String)] = [(1000, "M"), (900, "CM"), (500, "D"), (400, "CD"),
                                      (100, "C"), (90, "XC"), (50, "L"), (40, "XL"),
                                      (10, "X"), (9, "IX"), (5, "V"), (4, "IV"), (1, "I")]
        var remaining = value
        var out = ""
        for (amount, symbol) in table {
            while remaining >= amount {
                out += symbol
                remaining -= amount
            }
        }
        return out
    }

    static func parseRoman(_ text: String) throws -> Int {
        let values: [Character: Int] = ["I": 1, "V": 5, "X": 10, "L": 50, "C": 100, "D": 500, "M": 1000]
        var total = 0
        var previous = 0
        for ch in text.reversed() {
            guard let value = values[ch] else { throw FWError.msg("رمز روماني غير صالح") }
            if value < previous { total -= value } else { total += value; previous = value }
        }
        if total <= 0 { throw FWError.msg("اكتب رقمًا رومانيًا في خانة النص") }
        return total
    }

    static func arabicWords(_ value: Int) -> String {
        if value == 0 { return "صفر" }
        if value < 0 { return "سالب " + arabicWords(-value) }
        let ones = ["", "واحد", "اثنان", "ثلاثة", "أربعة", "خمسة", "ستة", "سبعة", "ثمانية", "تسعة",
                    "عشرة", "أحد عشر", "اثنا عشر", "ثلاثة عشر", "أربعة عشر", "خمسة عشر",
                    "ستة عشر", "سبعة عشر", "ثمانية عشر", "تسعة عشر"]
        let tens = ["", "", "عشرون", "ثلاثون", "أربعون", "خمسون", "ستون", "سبعون", "ثمانون", "تسعون"]
        let hundreds = ["", "مائة", "مائتان", "ثلاثمائة", "أربعمائة", "خمسمائة",
                        "ستمائة", "سبعمائة", "ثمانمائة", "تسعمائة"]
        func under1000(_ n: Int) -> String {
            var parts: [String] = []
            if n >= 100 { parts.append(hundreds[n / 100]) }
            let rest = n % 100
            if rest > 0 {
                if rest < 20 { parts.append(ones[rest]) }
                else {
                    let unit = rest % 10
                    if unit > 0 { parts.append(ones[unit] + " و" + tens[rest / 10]) }
                    else { parts.append(tens[rest / 10]) }
                }
            }
            return parts.joined(separator: " و")
        }
        if value < 1000 { return under1000(value) }
        if value < 1000000 {
            let thousands = value / 1000
            let rest = value % 1000
            let head = thousands == 1 ? "ألف" : thousands == 2 ? "ألفان" : under1000(thousands) + " آلاف"
            return rest == 0 ? head : head + " و" + under1000(rest)
        }
        let millions = value / 1000000
        let rest = value % 1000000
        let head = millions == 1 ? "مليون" : millions == 2 ? "مليونان" : arabicWords(millions) + " ملايين"
        return rest == 0 ? head : head + " و" + arabicWords(rest)
    }

    static func dateOp(op: String, date raw: String, date2 raw2: String) throws -> String {
        guard let date = GenTools.parseDate(raw) else {
            throw FWError.msg("اكتب التاريخ بالصيغة: سنة-شهر-يوم")
        }
        let cal = Calendar(identifier: .gregorian)
        switch op {
        case "weekday":
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "ar_SA")
            formatter.dateFormat = "EEEE"
            return formatter.string(from: date)
        case "weekNumber":
            return "رقم الأسبوع: \(cal.component(.weekOfYear, from: date))"
        case "dayOfYear":
            return "يوم السنة: \(cal.ordinality(of: .day, in: .year, for: date) ?? 0)"
        case "daysLeftYear":
            let year = cal.component(.year, from: date)
            guard let end = cal.date(from: DateComponents(year: year, month: 12, day: 31)) else {
                throw FWError.msg("تعذر الحساب")
            }
            return "أيام باقية: \(cal.dateComponents([.day], from: date, to: end).day ?? 0)"
        case "daysInMonth":
            return "أيام الشهر: \(cal.range(of: .day, in: .month, for: date)?.count ?? 0)"
        case "leap":
            let year = cal.component(.year, from: date)
            let leap = (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
            return leap ? "السنة كبيسة." : "السنة ليست كبيسة."
        case "ageOn":
            guard let target = GenTools.parseDate(raw2) else {
                throw FWError.msg("اكتب تاريخ الهدف في الخانة الثانية")
            }
            let parts = cal.dateComponents([.year, .month, .day], from: date, to: target)
            return "العمر: \(parts.year ?? 0) سنة و\(parts.month ?? 0) شهر و\(parts.day ?? 0) يوم"
        case "countdown":
            let days = cal.dateComponents([.day], from: Date(), to: date).day ?? 0
            return days >= 0 ? "باقي \(days) يوم." : "مر قبل \(abs(days)) يوم."
        case "businessDays":
            guard let target = GenTools.parseDate(raw2) else {
                throw FWError.msg("اكتب التاريخ الثاني")
            }
            var count = 0
            var current = min(date, target)
            let end = max(date, target)
            while current <= end {
                let weekday = cal.component(.weekday, from: current)
                if weekday != 6 && weekday != 7 { count += 1 }
                current = cal.date(byAdding: .day, value: 1, to: current) ?? end.addingTimeInterval(1)
            }
            return "أيام العمل بين التاريخين: \(count)"
        case "nextWeekend":
            var current = date
            while cal.component(.weekday, from: current) != 6 {
                current = cal.date(byAdding: .day, value: 1, to: current) ?? date
            }
            return Fmt.date(current)
        case "monthBounds":
            let comps = cal.dateComponents([.year, .month], from: date)
            guard let start = cal.date(from: comps),
                  let next = cal.date(byAdding: .month, value: 1, to: start),
                  let end = cal.date(byAdding: .day, value: -1, to: next) else {
                throw FWError.msg("تعذر الحساب")
            }
            return "أول الشهر: \(Fmt.date(start))\nآخر الشهر: \(Fmt.date(end))"
        case "formats":
            return ["arLong", "enLong", "iso", "hijriLong", "ummAlQura"]
                .map { formatDate(date, format: $0) }.joined(separator: "\n")
        default:
            throw FWError.msg("عملية غير معروفة")
        }
    }

    static func formatDate(_ date: Date, format: String) -> String {
        let formatter = DateFormatter()
        switch format {
        case "arLong":
            formatter.locale = Locale(identifier: "ar_SA")
            formatter.dateStyle = .full
        case "arShort":
            formatter.locale = Locale(identifier: "ar_SA")
            formatter.dateStyle = .short
        case "enLong":
            formatter.locale = Locale(identifier: "en_US")
            formatter.dateStyle = .full
        case "enShort":
            formatter.locale = Locale(identifier: "en_US")
            formatter.dateStyle = .short
        case "iso":
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "yyyy-MM-dd"
        case "hijriLong":
            formatter.locale = Locale(identifier: "ar_SA")
            formatter.calendar = Calendar(identifier: .islamic)
            formatter.dateStyle = .full
        case "ummAlQura":
            formatter.locale = Locale(identifier: "ar_SA")
            formatter.calendar = Calendar(identifier: .islamicUmmAlQura)
            formatter.dateStyle = .full
        case "dayMonth":
            formatter.locale = Locale(identifier: "ar_SA")
            formatter.dateFormat = "d MMMM"
        case "monthYear":
            formatter.locale = Locale(identifier: "ar_SA")
            formatter.dateFormat = "MMMM yyyy"
        case "withTime":
            formatter.locale = Locale(identifier: "ar_SA")
            formatter.dateStyle = .medium
            formatter.timeStyle = .short
        default:
            formatter.locale = Locale(identifier: "ar_SA")
            formatter.dateStyle = .medium
        }
        return formatter.string(from: date)
    }

    static func misc(op: String, a: Double, b: Double, c: Double) throws -> String {
        switch op {
        case "fuel":
            let liters = a * b / 100
            return "الوقود: \(Fmt.num(liters)) لتر\nالتكلفة: \(Fmt.num(liters * c))"
        case "fuelUse":
            guard a != 0 else { throw FWError.msg("المسافة صفر") }
            return "الاستهلاك: \(Fmt.num(b / a * 100)) لتر لكل مئة كيلومتر"
        case "electricity":
            let kwhDay = a / 1000 * b
            return "يوميًا: \(Fmt.num(kwhDay)) كيلوواط ساعة بتكلفة \(Fmt.num(kwhDay * c))\nشهريًا تقريبًا: \(Fmt.num(kwhDay * 30 * c))"
        case "ohmV": return "الجهد: \(Fmt.num(a * b)) فولت"
        case "ohmI":
            guard b != 0 else { throw FWError.msg("المقاومة صفر") }
            return "التيار: \(Fmt.num(a / b)) أمبير"
        case "ohmR":
            guard b != 0 else { throw FWError.msg("التيار صفر") }
            return "المقاومة: \(Fmt.num(a / b)) أوم"
        case "powerE": return "القدرة: \(Fmt.num(a * b)) واط"
        case "seriesR": return "المقاومة الكلية: \(Fmt.num(a + b)) أوم"
        case "parallelR":
            guard a + b != 0 else { throw FWError.msg("قيم غير صالحة") }
            return "المقاومة الكلية: \(Fmt.num(a * b / (a + b))) أوم"
        case "workPay": return "الأجر: \(Fmt.num(a * b))"
        case "splitBill":
            guard b != 0 else { throw FWError.msg("عدد الأشخاص صفر") }
            return "نصيب كل شخص: \(Fmt.num(a / b))"
        case "mixRatio":
            guard a + b != 0 else { throw FWError.msg("النسبة صفر") }
            return "الجزء الأول: \(Fmt.num(c * a / (a + b)))\nالجزء الثاني: \(Fmt.num(c * b / (a + b)))"
        case "recipeScale":
            guard b != 0 else { throw FWError.msg("عدد الأشخاص الأصلي صفر") }
            return "الكمية الجديدة: \(Fmt.num(a * c / b))"
        case "oven":
            return "\(Fmt.num(a)) مئوية = \(Fmt.num(a * 9 / 5 + 32)) فهرنهايت"
        case "screen":
            let diagonal = sqrt(b * b + c * c)
            guard diagonal != 0 else { throw FWError.msg("نسبة غير صالحة") }
            return "العرض: \(Fmt.num(a * b / diagonal)) بوصة\nالارتفاع: \(Fmt.num(a * c / diagonal)) بوصة"
        case "ppi":
            guard c != 0 else { throw FWError.msg("القطر صفر") }
            return "كثافة البكسل: \(Fmt.num(sqrt(a * a + b * b) / c)) بكسل بالبوصة"
        case "videoSize":
            return "الحجم التقريبي: \(Fmt.num(a * b * 60 / 8)) ميغابايت"
        case "downloadTime":
            guard b != 0 else { throw FWError.msg("السرعة صفر") }
            return "زمن التحميل التقريبي: \(Fmt.num(a * 8 / b)) ثانية"
        case "paint":
            guard c != 0 else { throw FWError.msg("التغطية صفر") }
            return "المساحة: \(Fmt.num(a * b)) متر مربع\nالطلاء اللازم: \(Fmt.num(a * b / c)) لتر"
        case "tiles":
            let tileArea = pow(c / 100, 2)
            guard tileArea != 0 else { throw FWError.msg("مقاس البلاطة صفر") }
            let count = a * b / tileArea
            return "عدد البلاطات: \(Fmt.num(ceil(count)))\nمع احتياط عشرة بالمئة: \(Fmt.num(ceil(count * 1.1)))"
        default:
            throw FWError.msg("حاسبة غير معروفة")
        }
    }
}
