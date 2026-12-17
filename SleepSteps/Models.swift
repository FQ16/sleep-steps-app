import Foundation

/// لغة الواجهة: ar / en / system — تُحفظ في UserDefaults
func tr(_ ar: String, _ en: String) -> String {
    let code = UserDefaults.standard.string(forKey: "appLanguage") ?? "ar"
    if code == "en" { return en }
    if code == "system" {
        return Locale.current.language.languageCode?.identifier == "en" ? en : ar
    }
    return ar
}
var isEnglishUI: Bool { tr("ar", "en") == "en" }

// MARK: - منطق نقي قابل للاختبار (بدون HealthKit)

enum SleepStageKind: String, CaseIterable, Identifiable {
    case deep, core, rem, awake, unspecified
    var id: String { rawValue }
    var arabicName: String {
        switch self {
        case .deep: return tr("عميق", "Deep")
        case .core: return tr("أساسي", "Core")
        case .rem: return tr("أحلام (REM)", "REM (dreams)")
        case .awake: return tr("يقظة", "Awake")
        case .unspecified: return tr("نوم", "Sleep")
        }
    }
    /// قيمة HKCategoryValueSleepAnalysis الخام
    init(healthKitRawValue: Int) {
        switch healthKitRawValue {
        case 4: self = .deep        // asleepDeep
        case 3: self = .core        // asleepCore
        case 5: self = .rem         // asleepREM
        case 2: self = .awake       // awake
        default: self = .unspecified // asleepUnspecified / inBed يُعالج خارجًا
        }
    }
    var isAsleep: Bool { self != .awake }
}

struct SleepSegment: Identifiable, Equatable {
    let id = UUID()
    let stage: SleepStageKind
    let start: Date
    let end: Date
    var duration: TimeInterval { max(0, end.timeIntervalSince(start)) }
}

struct SleepNightSummary: Equatable {
    let nightDate: Date            // يوم بداية الليلة
    let bedtime: Date?
    let wakeTime: Date?
    let totalAsleep: TimeInterval
    let timeInBed: TimeInterval
    let deep: TimeInterval
    let core: TimeInterval
    let rem: TimeInterval
    let awake: TimeInterval
    /// كفاءة النوم ٠...١
    var efficiency: Double {
        guard timeInBed > 0 else { return 0 }
        return min(1, totalAsleep / timeInBed)
    }
}

enum SleepLogic {
    /// مفتاح الليلة: نوم بعد منتصف الليل يتبع ليلة اليوم السابق
    static func nightKey(for date: Date, calendar: Calendar = .current) -> Date {
        calendar.startOfDay(for: date.addingTimeInterval(-12 * 3600))
    }

    static func summarize(segments: [SleepSegment], inBed: [(start: Date, end: Date)],
                          nightDate: Date) -> SleepNightSummary {
        func total(_ stage: SleepStageKind) -> TimeInterval {
            segments.filter { $0.stage == stage }.reduce(0) { $0 + $1.duration }
        }
        let asleep = segments.filter { $0.stage.isAsleep }.reduce(0) { $0 + $1.duration }
        let inBedTotal = inBed.reduce(0) { $0 + max(0, $1.end.timeIntervalSince($1.start)) }
        let span: TimeInterval = {
            guard let first = segments.map(\.start).min(),
                  let last = segments.map(\.end).max() else { return 0 }
            return last.timeIntervalSince(first)
        }()
        return SleepNightSummary(
            nightDate: nightDate,
            bedtime: inBed.map(\.start).min() ?? segments.map(\.start).min(),
            wakeTime: inBed.map(\.end).max() ?? segments.map(\.end).max(),
            totalAsleep: asleep,
            timeInBed: inBedTotal > 0 ? inBedTotal : span,
            deep: total(.deep), core: total(.core), rem: total(.rem), awake: total(.awake))
    }
}

// MARK: - تصنيف الخطوات التقريبي

struct ActivityBreakdown: Equatable {
    var walkingSteps: Int
    var runningSteps: Int
    var stairSteps: Int
    var totalSteps: Int { walkingSteps + runningSteps + stairSteps }
}

enum StepClassifier {
    /// تقدير خطوات من مسافة: طول خطوة المشي ~٠٫٧٥م والركض ~١٫٠م (تقريبي)
    static func estimatedSteps(distanceMeters: Double, isRunning: Bool) -> Int {
        guard distanceMeters > 0 else { return 0 }
        let stride = isRunning ? 1.0 : 0.75
        return Int((distanceMeters / stride).rounded())
    }

    /// تصنيف تقريبي: الركض من تمارين الركض، الدرج من الطوابق (١٦ درجة/طابق تقريبًا)،
    /// والباقي مشي عادي. المجموع لا يتجاوز إجمالي خطوات اليوم.
    static func classify(totalSteps: Int, runningDistanceMeters: Double,
                         flightsClimbed: Double) -> ActivityBreakdown {
        let total = max(0, totalSteps)
        let running = min(total, estimatedSteps(distanceMeters: runningDistanceMeters, isRunning: true))
        let stairs = min(total - running, Int((max(0, flightsClimbed) * 16).rounded()))
        return ActivityBreakdown(walkingSteps: total - running - stairs,
                                 runningSteps: running, stairSteps: stairs)
    }

    /// سرعة كم/ساعة من مسافة ومدة
    static func speedKmh(distanceMeters: Double, duration: TimeInterval) -> Double {
        guard duration > 0 else { return 0 }
        return distanceMeters / duration * 3.6
    }
}

enum Format {
    static func duration(_ seconds: TimeInterval) -> String {
        let totalMinutes = Int((seconds / 60).rounded())
        let h = totalMinutes / 60, m = totalMinutes % 60
        if h > 0 { return tr("\(h) س \(m) د", "\(h)h \(m)m") }
        return tr("\(m) د", "\(m)m")
    }
    static func number(_ value: Double) -> String {
        let f = NumberFormatter(); f.numberStyle = .decimal; f.maximumFractionDigits = 0
        return f.string(from: NSNumber(value: value)) ?? "\(Int(value))"
    }
}

// MARK: - درجات ورؤى مستوحاة من تطبيقات النوم والنشاط (حساباتنا الخاصة)
enum Insights {
    /// درجة نوم ٠...١٠٠: مدة ٥٠٪ + كفاءة ٢٥٪ + عميق/أحلام ٢٥٪
    static func sleepScore(_ n: SleepNightSummary, goalHours: Double) -> Int {
        let duration = min(1, n.totalAsleep / max(1, goalHours * 3600)) * 50
        let efficiency = n.efficiency * 25
        let restorative = n.totalAsleep > 0 ? min(1, (n.deep + n.rem) / n.totalAsleep / 0.40) * 25 : 0
        return Int((duration + efficiency + restorative).rounded())
    }
    static func scoreLabel(_ score: Int) -> String {
        switch score {
        case 85...: return tr("ممتاز", "Excellent")
        case 70..<85: return tr("جيد", "Good")
        case 50..<70: return tr("متوسط", "Fair")
        default: return tr("يحتاج تحسين", "Needs improvement")
        }
    }
    /// دين النوم بالثواني آخر ٧ ليالٍ مقابل الهدف (موجب = دين)
    static func sleepDebt(nights: [SleepNightSummary], goalHours: Double) -> TimeInterval {
        nights.reduce(0) { $0 + (goalHours * 3600 - $1.totalAsleep) }
    }
    /// اتساق موعد النوم: انحراف معياري بالدقائق (أقل = أثبت)
    static func bedtimeConsistencyMinutes(nights: [SleepNightSummary]) -> Double? {
        let mins = nights.compactMap { n -> Double? in
            guard let b = n.bedtime else { return nil }
            let c = Calendar.current.dateComponents([.hour, .minute], from: b)
            var v = Double((c.hour ?? 0) * 60 + (c.minute ?? 0))
            if v < 720 { v += 1440 } // بعد منتصف الليل يكمل اليوم
            return v
        }
        guard mins.count > 1 else { return nil }
        let mean = mins.reduce(0, +) / Double(mins.count)
        let variance = mins.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(mins.count)
        return variance.squareRoot()
    }
    /// سلسلة أيام متتالية حققت هدف الخطوات (تنتهي اليوم أو أمس)
    static func stepStreak<T: DayValueLike>(days: [T], goal: Int) -> Int {
        var streak = 0
        for day in days.reversed() {
            if day.value >= Double(goal) { streak += 1 }
            else if streak == 0 { continue } // اليوم لم ينتهِ بعد
            else { break }
        }
        return streak
    }
}
protocol DayValueLike { var value: Double { get } }
