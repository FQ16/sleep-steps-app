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
    static func bestDay(_ days: [(date: Date, value: Double)]) -> (date: Date, value: Double)? {
        days.max { $0.value < $1.value }
    }
}

// MARK: - تحليل النوم: إيجابيات وسلبيات ونصائح من بيانات فعلية
struct SleepAnalysisResult: Equatable {
    var positives: [String] = []
    var negatives: [String] = []
    var tips: [String] = []
}

enum SleepAnalyzer {
    /// نسبة مرحلة من إجمالي النوم ٠...١
    static func share(_ part: TimeInterval, of total: TimeInterval) -> Double {
        total > 0 ? part / total : 0
    }
    /// درجة ثبات موعد النوم ٠...١٠٠ من الانحراف بالدقائق
    static func consistencyScore(deviationMinutes: Double) -> Int {
        max(0, 100 - Int(min(100, deviationMinutes).rounded()))
    }
    /// موعد نوم مقترح للاستيقاظ في وقت معيّن مع هامش ١٥ دقيقة للدخول في النوم
    static func idealBedtime(wakeTime: Date, goalHours: Double) -> Date {
        wakeTime.addingTimeInterval(-(goalHours * 3600 + 15 * 60))
    }
    /// كسر حرارة خلية تقويم ٠...١
    static func heatFraction(value: Double, goal: Double) -> Double {
        guard goal > 0 else { return 0 }
        return min(1, max(0, value / goal))
    }

    static func analyze(night: SleepNightSummary, weekly: [SleepNightSummary],
                        goalHours: Double, awakenings: Int? = nil,
                        latencyMinutes: Double? = nil) -> SleepAnalysisResult {
        var r = SleepAnalysisResult()
        let goal = goalHours * 3600
        // المدة
        if night.totalAsleep >= goal {
            r.positives.append(tr("نمت \(Format.duration(night.totalAsleep)) وحققت هدفك كاملًا، جسمك أخذ حاجته من الراحة.",
                                  "You slept \(Format.duration(night.totalAsleep)) and hit your full goal."))
        } else if night.totalAsleep >= goal - 3600 {
            r.negatives.append(tr("نومك \(Format.duration(night.totalAsleep)) أقل من هدفك بـ\(Format.duration(goal - night.totalAsleep)).",
                                  "You slept \(Format.duration(night.totalAsleep)), \(Format.duration(goal - night.totalAsleep)) short of your goal."))
            r.tips.append(tr("قدّم موعد نومك الليلة بنفس مقدار النقص تقريبًا عشان تعوّض بدون ما تغيّر وقت استيقاظك.",
                             "Move tonight's bedtime earlier by about the shortfall, keeping your wake time fixed."))
        } else {
            r.negatives.append(tr("نومك قصير: \(Format.duration(night.totalAsleep)) فقط مقابل هدف \(Format.duration(goal)).",
                                  "Short sleep: only \(Format.duration(night.totalAsleep)) vs a \(Format.duration(goal)) goal."))
            r.tips.append(tr("خلّ الليلة أولوية للنوم: ابدأ التهدئة قبل موعدك بساعة وقلّل الشاشات والكافيين من العصر.",
                             "Make tonight a sleep priority: wind down an hour before bed and cut screens and late caffeine."))
        }
        // الكفاءة
        if night.efficiency >= 0.90 {
            r.positives.append(tr("كفاءة نومك ممتازة، أغلب وقتك في السرير نوم فعلي بدون تقطع كثير.",
                                  "Excellent sleep efficiency; most of your time in bed was real sleep."))
        } else if night.efficiency < 0.85 {
            r.negatives.append(tr("كفاءة نومك منخفضة، قضيت وقتًا طويلًا في السرير صاحيًا أو متقلبًا.",
                                  "Low sleep efficiency; you spent a long time in bed awake or restless."))
            r.tips.append(tr("لا تدخل السرير إلا وانت نعسان فعلًا، وخلّ الجوال بعيدًا عنك قبل النوم بنصف ساعة.",
                             "Only get into bed when truly sleepy, and keep your phone away for 30 minutes before bed."))
        }
        // العميق والأحلام
        let deepShare = share(night.deep, of: night.totalAsleep)
        if night.deep > 0 && deepShare >= 0.13 {
            r.positives.append(tr("نومك العميق جيد، وهو المسؤول عن ترميم الجسم والطاقة.",
                                  "Good deep sleep, which restores your body and energy."))
        } else if night.deep > 0 && deepShare < 0.10 {
            r.negatives.append(tr("نسبة نومك العميق قليلة الليلة، وقد تحس إن نومك ما شبّعك.",
                                  "Deep sleep share was low tonight, so sleep may not feel refreshing."))
            r.tips.append(tr("الرياضة نهارًا وبرودة الغرفة وظلمتها تساعد على نوم عميق أكثر.",
                             "Daytime exercise plus a cool, dark room help deepen sleep."))
        }
        let remShare = share(night.rem, of: night.totalAsleep)
        if night.rem > 0 && remShare >= 0.18 {
            r.positives.append(tr("نوم الأحلام (REM) عندك بنسبة صحية، مهم للذاكرة والمزاج.",
                                  "Healthy REM share, important for memory and mood."))
        } else if night.rem > 0 && remShare < 0.15 {
            r.negatives.append(tr("نسبة نوم الأحلام (REM) أقل من المعتاد الليلة.",
                                  "REM share was lower than usual tonight."))
            r.tips.append(tr("النوم الكافي وموعد ثابت كل ليلة يرفعان نسبة الأحلام تدريجيًا.",
                             "Enough sleep at a consistent time gradually raises REM share."))
        }
        // اليقظة والاستيقاظات
        if night.awake > 30 * 60 {
            r.negatives.append(tr("استيقظت أثناء الليل لمدة \(Format.duration(night.awake)) إجمالًا.",
                                  "You were awake for \(Format.duration(night.awake)) during the night."))
            r.tips.append(tr("قلّل السوائل قبل النوم بساعتين، وإذا صحيت لا تشيك على الجوال عشان ترجع تنام أسرع.",
                             "Reduce fluids two hours before bed, and avoid checking your phone if you wake."))
        } else if night.timeInBed > 0 {
            r.positives.append(tr("تقطّع نومك قليل، نمت باستمرارية جيدة.",
                                  "Little fragmentation; your sleep was nicely continuous."))
        }
        if let awakenings, awakenings > 4 {
            r.negatives.append(tr("عدد استيقاظاتك \(awakenings) مرات، أكثر من المعتاد.",
                                  "You woke \(awakenings) times, more than usual."))
        }
        if let latencyMinutes, latencyMinutes > 30 {
            r.negatives.append(tr("أخذت \(Int(latencyMinutes.rounded())) دقيقة عشان تغفو بعد دخولك السرير.",
                                  "It took \(Int(latencyMinutes.rounded())) minutes to fall asleep."))
            r.tips.append(tr("روتين تهدئة ثابت قبل النوم (إضاءة خافتة وتنفس هادئ) يختصر وقت الغفو.",
                             "A fixed wind-down routine shortens time to fall asleep."))
        } else if let latencyMinutes, latencyMinutes <= 20 {
            r.positives.append(tr("غفوت بسرعة خلال \(Int(latencyMinutes.rounded())) دقيقة تقريبًا.",
                                  "You fell asleep quickly, in about \(Int(latencyMinutes.rounded())) minutes."))
        }
        // توقيت النوم
        if let bed = night.bedtime {
            let hour = Calendar.current.component(.hour, from: bed)
            if hour >= 1 && hour < 5 {
                r.negatives.append(tr("نمت متأخرًا بعد منتصف الليل، والتأخير يقلل جودة أول الليل.",
                                      "You went to bed late after midnight, which lowers early-night quality."))
                r.tips.append(tr("جرّب تقدّم موعدك ربع ساعة كل يومين لين توصل لموعد أبكر يناسبك.",
                                 "Shift bedtime 15 minutes earlier every two days until it suits you."))
            } else if hour >= 21 || hour == 0 {
                r.positives.append(tr("موعد نومك في وقت مناسب من الليل.",
                                      "Your bedtime was at a good time of night."))
            }
        }
        // الثبات والدين أسبوعيًا
        if weekly.count > 2, let dev = Insights.bedtimeConsistencyMinutes(nights: weekly) {
            if dev <= 30 {
                r.positives.append(tr("موعد نومك ثابت هالأسبوع، وساعتك البيولوجية تحب الثبات.",
                                      "Your bedtime was consistent this week; your body clock loves that."))
            } else if dev > 60 {
                r.negatives.append(tr("موعد نومك متقلب هالأسبوع بانحراف ±\(Int(dev.rounded())) دقيقة.",
                                      "Your bedtime varied this week by ±\(Int(dev.rounded())) minutes."))
                r.tips.append(tr("ثبّت وقت الاستيقاظ أولًا كل يوم، وموعد النوم بيستقر معه.",
                                 "Fix your wake time first every day; bedtime will stabilize with it."))
            }
        }
        if weekly.count > 2 {
            let debt = Insights.sleepDebt(nights: weekly, goalHours: goalHours)
            if debt > 2 * 3600 {
                r.negatives.append(tr("عندك دين نوم \(Format.duration(debt)) متراكم هالأسبوع.",
                                      "You have \(Format.duration(debt)) of accumulated sleep debt this week."))
                r.tips.append(tr("عوّض الدين تدريجيًا بنوم أبكر، ولا تعتمد على نومة طويلة وحدة بالويكند.",
                                 "Repay debt gradually with earlier nights, not one long weekend sleep."))
            } else if debt <= 0 {
                r.positives.append(tr("ما عندك دين نوم هالأسبوع، نومك متوازن.",
                                      "No sleep debt this week; your sleep is balanced."))
            }
        }
        if r.tips.isEmpty {
            r.tips.append(tr("حافظ على نفس الموعد والروتين الليلة، الثبات هو سر نومك الجيد.",
                             "Keep the same time and routine tonight; consistency is your secret."))
        }
        return r
    }
}
