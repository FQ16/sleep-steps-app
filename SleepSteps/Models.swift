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


// MARK: - استشفاء وإجهاد ومناطق نبض (مستوحاة من Athlytic/Bevel/AutoSleep، حساباتنا)
enum RecoveryLogic {
    /// درجة استشفاء ٠...١٠٠ من درجة النوم وHRV ونبض الراحة مقابل خط أساس شخصي تقريبي
    static func recoveryScore(sleepScore: Int?, hrv: Double?, restingHR: Double?,
                              hrvBaseline: Double = 50, rhrBaseline: Double = 60) -> Int? {
        var parts: [(Double, Double)] = []
        if let sleepScore { parts.append((Double(sleepScore), 0.5)) }
        if let hrv, hrv > 0 { parts.append((min(100, hrv / hrvBaseline * 70), 0.3)) }
        if let restingHR, restingHR > 0 { parts.append((max(0, min(100, 130 - restingHR / rhrBaseline * 50)), 0.2)) }
        guard !parts.isEmpty else { return nil }
        let w = parts.reduce(0) { $0 + $1.1 }
        return Int((parts.reduce(0) { $0 + $1.0 * $1.1 } / w).rounded())
    }
    static func recoveryLabel(_ score: Int) -> String {
        switch score {
        case 85...: return tr("جاهز بقوة 💪", "Primed 💪")
        case 70..<85: return tr("جاهز", "Ready")
        case 50..<70: return tr("خفف اليوم", "Take it easier")
        default: return tr("يوم استشفاء", "Recovery day")
        }
    }
    /// إجهاد اليوم ٠...٢١ من السعرات النشطة ودقائق التمرين والخطوات
    static func strainScore(activeKcal: Double, exerciseMinutes: Double, steps: Double) -> Double {
        let raw = activeKcal / 60 + exerciseMinutes / 6 + steps / 4000
        return min(21, (raw * 10).rounded() / 10)
    }
    static func strainLabel(_ strain: Double) -> String {
        switch strain {
        case 15...: return tr("عالٍ جدًا", "Very high")
        case 10..<15: return tr("عالٍ", "High")
        case 5..<10: return tr("متوسط", "Moderate")
        default: return tr("خفيف", "Light")
        }
    }
    /// دقائق مناطق النبض من عينات (نبض، دقائق) بحدود تقريبية
    static func heartRateZones(samples: [(bpm: Double, minutes: Double)]) -> [Double] {
        var zones = [Double](repeating: 0, count: 5)
        for s in samples where s.minutes > 0 {
            let idx: Int
            switch s.bpm {
            case ..<100: idx = 0
            case ..<120: idx = 1
            case ..<140: idx = 2
            case ..<160: idx = 3
            default: idx = 4
            }
            zones[idx] += s.minutes
        }
        return zones
    }
    /// أفضل قيمة وتاريخها
    static func bestDay<T: DayValueLike>(_ days: [(date: Date, value: Double)]) -> (date: Date, value: Double)? {
        days.max { $0.value < $1.value }
    }
}
