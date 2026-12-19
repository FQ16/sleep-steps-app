import Foundation

/// لغة الواجهة: ar / en / system — تُحفظ في UserDefaults
func tr(_ ar: String, _ en: String) -> String {
    let code = UserDefaults.standard.string(forKey: "appLanguage") ?? "system"
    if code == "en" { return en }
    if code == "system" {
        return Locale.current.language.languageCode?.identifier == "ar" ? ar : en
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
            r.tips.append(tr("خلّ الليلة أولوية للنوم: ابدأ التهدئة قبل موعدك بساعة وقلّل الشاشات من العصر.",
                             "Make tonight a sleep priority: wind down an hour before bed and cut screens in the evening."))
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

// MARK: - ثيمات الألوان (منطق نقي قابل للاختبار)
struct RGBColor: Equatable {
    var r: Double; var g: Double; var b: Double
    init(_ r: Double, _ g: Double, _ b: Double) { self.r = r; self.g = g; self.b = b }
    /// من نص سداسي مثل FF8800 أو #FF8800
    init?(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let v = UInt32(s, radix: 16) else { return nil }
        r = Double((v >> 16) & 0xFF) / 255
        g = Double((v >> 8) & 0xFF) / 255
        b = Double(v & 0xFF) / 255
    }
    var hex: String {
        String(format: "%02X%02X%02X",
               Int((min(1, max(0, r)) * 255).rounded()),
               Int((min(1, max(0, g)) * 255).rounded()),
               Int((min(1, max(0, b)) * 255).rounded()))
    }
    func mixed(with other: RGBColor, _ t: Double) -> RGBColor {
        RGBColor(r + (other.r - r) * t, g + (other.g - g) * t, b + (other.b - b) * t)
    }
    /// تدوير الدرجة اللونية بمقدار كسر من الدائرة الكاملة
    func hueShifted(_ shift: Double) -> RGBColor {
        let mx = max(r, g, b), mn = min(r, g, b), d = mx - mn
        guard d > 0.001 else { return self }
        var h: Double
        if mx == r { h = ((g - b) / d).truncatingRemainder(dividingBy: 6) }
        else if mx == g { h = (b - r) / d + 2 }
        else { h = (r - g) / d + 4 }
        h = (h / 6 + shift).truncatingRemainder(dividingBy: 1)
        if h < 0 { h += 1 }
        let s = mx == 0 ? 0 : d / mx, v = mx
        let i = Int(h * 6), f = h * 6 - Double(i)
        let p = v * (1 - s), q = v * (1 - f * s), t = v * (1 - (1 - f) * s)
        switch i % 6 {
        case 0: return RGBColor(v, t, p)
        case 1: return RGBColor(q, v, p)
        case 2: return RGBColor(p, v, t)
        case 3: return RGBColor(p, q, v)
        case 4: return RGBColor(t, p, v)
        default: return RGBColor(v, p, q)
        }
    }
}

struct QamarPalette: Equatable {
    let id: String
    let arName: String
    let enName: String
    let primary: RGBColor
    let secondary: RGBColor
    let accent: RGBColor
    let bgDark: [RGBColor]
    let bgLight: [RGBColor]
    let orbs: [RGBColor]
}

enum QamarThemes {
    static let all: [QamarPalette] = [
        QamarPalette(id: "violet", arName: "ليلي بنفسجي", enName: "Violet Night",
                     primary: RGBColor(0.55, 0.36, 0.96), secondary: RGBColor(0.13, 0.83, 0.93),
                     accent: RGBColor(0.93, 0.40, 0.85),
                     bgDark: [RGBColor(0.01, 0.02, 0.13), RGBColor(0.13, 0.06, 0.38),
                              RGBColor(0.05, 0.16, 0.42), RGBColor(0.01, 0.10, 0.24)],
                     bgLight: [RGBColor(0.72, 0.82, 1.0), RGBColor(0.88, 0.78, 1.0), RGBColor(0.70, 0.93, 0.98)],
                     orbs: [RGBColor(0.58, 0.20, 0.92), RGBColor(0.05, 0.75, 0.95), RGBColor(0.30, 0.27, 0.90),
                            RGBColor(0.95, 0.35, 0.70), RGBColor(0.05, 0.75, 0.70)]),
        QamarPalette(id: "ocean", arName: "محيطي", enName: "Ocean",
                     primary: RGBColor(0.05, 0.65, 0.95), secondary: RGBColor(0.10, 0.90, 0.75),
                     accent: RGBColor(0.35, 0.55, 1.0),
                     bgDark: [RGBColor(0.0, 0.05, 0.16), RGBColor(0.0, 0.18, 0.38),
                              RGBColor(0.0, 0.30, 0.40), RGBColor(0.0, 0.10, 0.26)],
                     bgLight: [RGBColor(0.65, 0.90, 1.0), RGBColor(0.75, 0.97, 0.92), RGBColor(0.70, 0.85, 1.0)],
                     orbs: [RGBColor(0.05, 0.55, 0.95), RGBColor(0.05, 0.90, 0.80), RGBColor(0.10, 0.35, 0.95),
                            RGBColor(0.20, 0.85, 0.95), RGBColor(0.05, 0.70, 0.60)]),
        QamarPalette(id: "emerald", arName: "زمردي", enName: "Emerald",
                     primary: RGBColor(0.10, 0.85, 0.50), secondary: RGBColor(0.55, 0.95, 0.45),
                     accent: RGBColor(0.05, 0.80, 0.75),
                     bgDark: [RGBColor(0.0, 0.10, 0.08), RGBColor(0.02, 0.28, 0.18),
                              RGBColor(0.03, 0.35, 0.28), RGBColor(0.0, 0.14, 0.12)],
                     bgLight: [RGBColor(0.75, 0.98, 0.85), RGBColor(0.85, 1.0, 0.80), RGBColor(0.75, 0.97, 0.92)],
                     orbs: [RGBColor(0.10, 0.85, 0.45), RGBColor(0.45, 0.95, 0.35), RGBColor(0.05, 0.75, 0.65),
                            RGBColor(0.65, 0.95, 0.45), RGBColor(0.10, 0.70, 0.35)]),
        QamarPalette(id: "sunset", arName: "غروب", enName: "Sunset",
                     primary: RGBColor(0.98, 0.45, 0.20), secondary: RGBColor(0.98, 0.75, 0.25),
                     accent: RGBColor(0.95, 0.30, 0.55),
                     bgDark: [RGBColor(0.14, 0.03, 0.16), RGBColor(0.38, 0.08, 0.28),
                              RGBColor(0.45, 0.18, 0.12), RGBColor(0.16, 0.05, 0.14)],
                     bgLight: [RGBColor(1.0, 0.85, 0.70), RGBColor(1.0, 0.75, 0.80), RGBColor(1.0, 0.92, 0.70)],
                     orbs: [RGBColor(0.98, 0.45, 0.15), RGBColor(0.98, 0.75, 0.20), RGBColor(0.95, 0.30, 0.55),
                            RGBColor(0.90, 0.25, 0.35), RGBColor(0.98, 0.60, 0.30)]),
        QamarPalette(id: "rose", arName: "وردي", enName: "Rose",
                     primary: RGBColor(0.95, 0.35, 0.65), secondary: RGBColor(0.98, 0.60, 0.85),
                     accent: RGBColor(0.70, 0.40, 0.98),
                     bgDark: [RGBColor(0.13, 0.02, 0.14), RGBColor(0.35, 0.06, 0.30),
                              RGBColor(0.40, 0.10, 0.35), RGBColor(0.15, 0.03, 0.18)],
                     bgLight: [RGBColor(1.0, 0.82, 0.90), RGBColor(0.95, 0.85, 1.0), RGBColor(1.0, 0.90, 0.85)],
                     orbs: [RGBColor(0.95, 0.35, 0.65), RGBColor(0.98, 0.60, 0.85), RGBColor(0.70, 0.40, 0.98),
                            RGBColor(0.95, 0.45, 0.45), RGBColor(0.85, 0.35, 0.90)]),
        QamarPalette(id: "gold", arName: "ذهبي", enName: "Gold",
                     primary: RGBColor(0.95, 0.75, 0.25), secondary: RGBColor(0.98, 0.88, 0.50),
                     accent: RGBColor(0.90, 0.55, 0.20),
                     bgDark: [RGBColor(0.10, 0.08, 0.02), RGBColor(0.30, 0.22, 0.05),
                              RGBColor(0.35, 0.26, 0.08), RGBColor(0.12, 0.09, 0.03)],
                     bgLight: [RGBColor(1.0, 0.94, 0.75), RGBColor(1.0, 0.90, 0.80), RGBColor(0.98, 0.96, 0.85)],
                     orbs: [RGBColor(0.95, 0.75, 0.20), RGBColor(0.98, 0.88, 0.45), RGBColor(0.90, 0.55, 0.15),
                            RGBColor(0.85, 0.65, 0.25), RGBColor(0.98, 0.80, 0.35)]),
        QamarPalette(id: "mono", arName: "أحادي", enName: "Mono",
                     primary: RGBColor(0.85, 0.88, 0.95), secondary: RGBColor(0.55, 0.60, 0.72),
                     accent: RGBColor(0.70, 0.75, 0.88),
                     bgDark: [RGBColor(0.03, 0.03, 0.05), RGBColor(0.12, 0.13, 0.18),
                              RGBColor(0.16, 0.18, 0.24), RGBColor(0.05, 0.05, 0.08)],
                     bgLight: [RGBColor(0.92, 0.93, 0.96), RGBColor(0.85, 0.87, 0.92), RGBColor(0.95, 0.96, 0.98)],
                     orbs: [RGBColor(0.55, 0.60, 0.75), RGBColor(0.75, 0.80, 0.92), RGBColor(0.40, 0.45, 0.60),
                            RGBColor(0.65, 0.70, 0.85), RGBColor(0.50, 0.55, 0.70)]),
        QamarPalette(id: "midnight", arName: "منتصف الليل", enName: "Midnight",
                     primary: RGBColor(0.25, 0.35, 0.95), secondary: RGBColor(0.45, 0.75, 1.00),
                     accent: RGBColor(0.65, 0.55, 1.00),
                     bgDark: [RGBColor(0.02, 0.03, 0.11), RGBColor(0.08, 0.11, 0.32),
                              RGBColor(0.13, 0.21, 0.29), RGBColor(0.12, 0.10, 0.20)],
                     bgLight: [RGBColor(0.77, 0.80, 0.98), RGBColor(0.87, 0.94, 1.00), RGBColor(0.92, 0.90, 1.00)],
                     orbs: [RGBColor(0.25, 0.35, 0.95), RGBColor(0.45, 0.75, 1.00), RGBColor(0.65, 0.55, 1.00),
                            RGBColor(0.35, 0.55, 0.97), RGBColor(0.55, 0.65, 1.00)]),
        QamarPalette(id: "aurora", arName: "شفق قطبي", enName: "Aurora",
                     primary: RGBColor(0.15, 0.95, 0.65), secondary: RGBColor(0.35, 0.65, 1.00),
                     accent: RGBColor(0.75, 0.45, 0.98),
                     bgDark: [RGBColor(0.01, 0.09, 0.08), RGBColor(0.05, 0.30, 0.22),
                              RGBColor(0.10, 0.18, 0.29), RGBColor(0.14, 0.08, 0.19)],
                     bgLight: [RGBColor(0.74, 0.98, 0.90), RGBColor(0.84, 0.92, 1.00), RGBColor(0.95, 0.88, 1.00)],
                     orbs: [RGBColor(0.15, 0.95, 0.65), RGBColor(0.35, 0.65, 1.00), RGBColor(0.75, 0.45, 0.98),
                            RGBColor(0.25, 0.80, 0.82), RGBColor(0.55, 0.55, 0.99)]),
        QamarPalette(id: "desert", arName: "صحراوي", enName: "Desert",
                     primary: RGBColor(0.92, 0.62, 0.30), secondary: RGBColor(0.98, 0.80, 0.45),
                     accent: RGBColor(0.75, 0.45, 0.25),
                     bgDark: [RGBColor(0.09, 0.06, 0.05), RGBColor(0.29, 0.20, 0.11),
                              RGBColor(0.27, 0.22, 0.14), RGBColor(0.14, 0.08, 0.06)],
                     bgLight: [RGBColor(0.98, 0.89, 0.79), RGBColor(1.00, 0.95, 0.87), RGBColor(0.95, 0.88, 0.83)],
                     orbs: [RGBColor(0.92, 0.62, 0.30), RGBColor(0.98, 0.80, 0.45), RGBColor(0.75, 0.45, 0.25),
                            RGBColor(0.95, 0.71, 0.38), RGBColor(0.86, 0.62, 0.35)]),
        QamarPalette(id: "forest", arName: "غابات", enName: "Forest",
                     primary: RGBColor(0.12, 0.55, 0.30), secondary: RGBColor(0.45, 0.80, 0.35),
                     accent: RGBColor(0.85, 0.75, 0.35),
                     bgDark: [RGBColor(0.01, 0.05, 0.05), RGBColor(0.04, 0.18, 0.11),
                              RGBColor(0.13, 0.22, 0.11), RGBColor(0.15, 0.14, 0.08)],
                     bgLight: [RGBColor(0.74, 0.86, 0.79), RGBColor(0.87, 0.95, 0.84), RGBColor(0.97, 0.95, 0.86)],
                     orbs: [RGBColor(0.12, 0.55, 0.30), RGBColor(0.45, 0.80, 0.35), RGBColor(0.85, 0.75, 0.35),
                            RGBColor(0.29, 0.68, 0.32), RGBColor(0.65, 0.78, 0.35)]),
        QamarPalette(id: "arctic", arName: "قطبي", enName: "Arctic",
                     primary: RGBColor(0.55, 0.85, 1.00), secondary: RGBColor(0.85, 0.95, 1.00),
                     accent: RGBColor(0.35, 0.65, 0.95),
                     bgDark: [RGBColor(0.05, 0.08, 0.12), RGBColor(0.18, 0.27, 0.33),
                              RGBColor(0.24, 0.27, 0.29), RGBColor(0.06, 0.12, 0.19)],
                     bgLight: [RGBColor(0.86, 0.95, 1.00), RGBColor(0.96, 0.99, 1.00), RGBColor(0.86, 0.92, 0.99)],
                     orbs: [RGBColor(0.55, 0.85, 1.00), RGBColor(0.85, 0.95, 1.00), RGBColor(0.35, 0.65, 0.95),
                            RGBColor(0.70, 0.90, 1.00), RGBColor(0.60, 0.80, 0.97)]),
        QamarPalette(id: "lava", arName: "ناري", enName: "Lava",
                     primary: RGBColor(0.98, 0.30, 0.12), secondary: RGBColor(0.98, 0.60, 0.10),
                     accent: RGBColor(0.85, 0.15, 0.30),
                     bgDark: [RGBColor(0.10, 0.03, 0.03), RGBColor(0.31, 0.10, 0.05),
                              RGBColor(0.27, 0.17, 0.04), RGBColor(0.15, 0.03, 0.07)],
                     bgLight: [RGBColor(0.99, 0.79, 0.74), RGBColor(1.00, 0.90, 0.78), RGBColor(0.97, 0.81, 0.85)],
                     orbs: [RGBColor(0.98, 0.30, 0.12), RGBColor(0.98, 0.60, 0.10), RGBColor(0.85, 0.15, 0.30),
                            RGBColor(0.98, 0.45, 0.11), RGBColor(0.92, 0.38, 0.20)]),
        QamarPalette(id: "pastel", arName: "باستيل", enName: "Pastel",
                     primary: RGBColor(0.85, 0.70, 0.98), secondary: RGBColor(0.65, 0.90, 0.95),
                     accent: RGBColor(0.98, 0.75, 0.85),
                     bgDark: [RGBColor(0.08, 0.07, 0.12), RGBColor(0.27, 0.22, 0.33),
                              RGBColor(0.18, 0.25, 0.28), RGBColor(0.18, 0.14, 0.17)],
                     bgLight: [RGBColor(0.95, 0.91, 0.99), RGBColor(0.92, 0.98, 0.99), RGBColor(1.00, 0.95, 0.97)],
                     orbs: [RGBColor(0.85, 0.70, 0.98), RGBColor(0.65, 0.90, 0.95), RGBColor(0.98, 0.75, 0.85),
                            RGBColor(0.75, 0.80, 0.96), RGBColor(0.81, 0.82, 0.90)]),
        QamarPalette(id: "neon", arName: "نيون", enName: "Neon",
                     primary: RGBColor(0.10, 0.98, 0.85), secondary: RGBColor(0.95, 0.20, 0.85),
                     accent: RGBColor(0.55, 0.95, 0.20),
                     bgDark: [RGBColor(0.01, 0.10, 0.10), RGBColor(0.03, 0.31, 0.29),
                              RGBColor(0.27, 0.06, 0.25), RGBColor(0.10, 0.17, 0.05)],
                     bgLight: [RGBColor(0.73, 0.99, 0.95), RGBColor(0.99, 0.81, 0.96), RGBColor(0.90, 0.99, 0.82)],
                     orbs: [RGBColor(0.10, 0.98, 0.85), RGBColor(0.95, 0.20, 0.85), RGBColor(0.55, 0.95, 0.20),
                            RGBColor(0.53, 0.59, 0.85), RGBColor(0.75, 0.57, 0.53)]),
        QamarPalette(id: "navy", arName: "كحلي كلاسيكي", enName: "Classic Navy",
                     primary: RGBColor(0.15, 0.35, 0.85), secondary: RGBColor(0.85, 0.70, 0.35),
                     accent: RGBColor(0.45, 0.65, 0.95),
                     bgDark: [RGBColor(0.01, 0.03, 0.10), RGBColor(0.05, 0.11, 0.29),
                              RGBColor(0.24, 0.20, 0.11), RGBColor(0.08, 0.12, 0.19)],
                     bgLight: [RGBColor(0.74, 0.80, 0.95), RGBColor(0.96, 0.93, 0.84), RGBColor(0.88, 0.92, 0.99)],
                     orbs: [RGBColor(0.15, 0.35, 0.85), RGBColor(0.85, 0.70, 0.35), RGBColor(0.45, 0.65, 0.95),
                            RGBColor(0.50, 0.52, 0.60), RGBColor(0.65, 0.68, 0.65)]),
        QamarPalette(id: "lavender", arName: "لافندر", enName: "Lavender",
                     primary: RGBColor(0.65, 0.55, 0.98), secondary: RGBColor(0.85, 0.75, 1.00),
                     accent: RGBColor(0.55, 0.85, 0.90),
                     bgDark: [RGBColor(0.06, 0.05, 0.12), RGBColor(0.21, 0.18, 0.33),
                              RGBColor(0.24, 0.21, 0.29), RGBColor(0.10, 0.15, 0.18)],
                     bgLight: [RGBColor(0.90, 0.86, 0.99), RGBColor(0.96, 0.94, 1.00), RGBColor(0.90, 0.97, 0.98)],
                     orbs: [RGBColor(0.65, 0.55, 0.98), RGBColor(0.85, 0.75, 1.00), RGBColor(0.55, 0.85, 0.90),
                            RGBColor(0.75, 0.65, 0.99), RGBColor(0.70, 0.80, 0.95)]),
        QamarPalette(id: "mint", arName: "نعناعي", enName: "Mint",
                     primary: RGBColor(0.35, 0.95, 0.75), secondary: RGBColor(0.65, 1.00, 0.85),
                     accent: RGBColor(0.25, 0.75, 0.85),
                     bgDark: [RGBColor(0.03, 0.09, 0.09), RGBColor(0.11, 0.30, 0.25),
                              RGBColor(0.18, 0.28, 0.25), RGBColor(0.05, 0.14, 0.17)],
                     bgLight: [RGBColor(0.80, 0.98, 0.93), RGBColor(0.92, 1.00, 0.96), RGBColor(0.83, 0.95, 0.97)],
                     orbs: [RGBColor(0.35, 0.95, 0.75), RGBColor(0.65, 1.00, 0.85), RGBColor(0.25, 0.75, 0.85),
                            RGBColor(0.50, 0.97, 0.80), RGBColor(0.45, 0.88, 0.85)]),
        QamarPalette(id: "coral", arName: "مرجاني", enName: "Coral",
                     primary: RGBColor(0.98, 0.50, 0.45), secondary: RGBColor(0.98, 0.75, 0.55),
                     accent: RGBColor(0.35, 0.85, 0.80),
                     bgDark: [RGBColor(0.10, 0.05, 0.06), RGBColor(0.31, 0.16, 0.16),
                              RGBColor(0.27, 0.21, 0.17), RGBColor(0.06, 0.15, 0.16)],
                     bgLight: [RGBColor(0.99, 0.85, 0.83), RGBColor(1.00, 0.94, 0.89), RGBColor(0.86, 0.97, 0.96)],
                     orbs: [RGBColor(0.98, 0.50, 0.45), RGBColor(0.98, 0.75, 0.55), RGBColor(0.35, 0.85, 0.80),
                            RGBColor(0.98, 0.62, 0.50), RGBColor(0.67, 0.80, 0.68)]),
        QamarPalette(id: "graphite", arName: "غرافيت", enName: "Graphite",
                     primary: RGBColor(0.45, 0.50, 0.60), secondary: RGBColor(0.75, 0.80, 0.88),
                     accent: RGBColor(0.95, 0.65, 0.25),
                     bgDark: [RGBColor(0.04, 0.05, 0.08), RGBColor(0.14, 0.16, 0.21),
                              RGBColor(0.21, 0.22, 0.26), RGBColor(0.17, 0.12, 0.06)],
                     bgLight: [RGBColor(0.83, 0.85, 0.88), RGBColor(0.94, 0.95, 0.97), RGBColor(0.99, 0.92, 0.83)],
                     orbs: [RGBColor(0.45, 0.50, 0.60), RGBColor(0.75, 0.80, 0.88), RGBColor(0.95, 0.65, 0.25),
                            RGBColor(0.60, 0.65, 0.74), RGBColor(0.85, 0.73, 0.56)]),
        QamarPalette(id: "ruby", arName: "ياقوتي", enName: "Ruby",
                     primary: RGBColor(0.85, 0.15, 0.35), secondary: RGBColor(0.98, 0.40, 0.55),
                     accent: RGBColor(0.65, 0.25, 0.85),
                     bgDark: [RGBColor(0.08, 0.01, 0.05), RGBColor(0.27, 0.05, 0.13),
                              RGBColor(0.27, 0.11, 0.17), RGBColor(0.12, 0.05, 0.17)],
                     bgLight: [RGBColor(0.95, 0.74, 0.80), RGBColor(1.00, 0.86, 0.89), RGBColor(0.92, 0.83, 0.97)],
                     orbs: [RGBColor(0.85, 0.15, 0.35), RGBColor(0.98, 0.40, 0.55), RGBColor(0.65, 0.25, 0.85),
                            RGBColor(0.92, 0.28, 0.45), RGBColor(0.81, 0.33, 0.70)]),
    ]

    /// لوحة مخصصة من لون أساسي واحد يختاره المستخدم
    static func custom(primary: RGBColor) -> QamarPalette {
        let secondary = primary.hueShifted(0.14)
        let accent = primary.hueShifted(-0.14)
        let black = RGBColor(0.01, 0.01, 0.05)
        let white = RGBColor(1, 1, 1)
        return QamarPalette(
            id: "custom", arName: "لوني الخاص", enName: "My color",
            primary: primary, secondary: secondary, accent: accent,
            bgDark: [primary.mixed(with: black, 0.88), primary.mixed(with: black, 0.62),
                     secondary.mixed(with: black, 0.68), primary.mixed(with: black, 0.80)],
            bgLight: [primary.mixed(with: white, 0.72), secondary.mixed(with: white, 0.78),
                      accent.mixed(with: white, 0.80)],
            orbs: [primary, secondary, accent, primary.hueShifted(0.28), secondary.hueShifted(-0.2)])
    }

    static func palette(id: String, customHex: String) -> QamarPalette {
        if id == "custom", let rgb = RGBColor(hex: customHex) {
            return custom(primary: rgb)
        }
        return all.first { $0.id == id } ?? all[0]
    }
}
