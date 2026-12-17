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
