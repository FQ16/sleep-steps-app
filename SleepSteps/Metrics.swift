import Foundation
import HealthKit

// MARK: - محرك مقاييس الساعة: فقط ما تسجّله Apple Watch أو الآيفون تلقائيًا
enum MetricSection: String, CaseIterable {
    case heart, breathing, body, activity
    var title: String {
        switch self {
        case .heart: return tr("القلب", "Heart")
        case .breathing: return tr("التنفس والأكسجين", "Breathing & oxygen")
        case .body: return tr("البيئة والضوء", "Environment & light")
        case .activity: return tr("الحركة والمشي", "Movement & gait")
        }
    }
}

enum MetricKind { case sum, average, latest }

struct MetricDef: Identifiable {
    let id: String
    let ar: String
    let en: String
    let icon: String
    let section: MetricSection
    let identifier: HKQuantityTypeIdentifier
    let unit: HKUnit
    var scale: Double = 1
    var decimals: Int = 0
    let suffixAr: String
    let suffixEn: String
    var kind: MetricKind = .average
    var title: String { tr(ar, en) }
    var suffix: String { tr(suffixAr, suffixEn) }
    func format(_ value: Double?) -> String {
        guard let value else { return "—" }
        return String(format: "%.\(decimals)f", value) + (suffix.isEmpty ? "" : " " + suffix)
    }
}

struct MetricData: Equatable {
    var today: Double? = nil
    var series: [DayValue] = []   // آخر ١٤ يومًا (قيم غير صفرية فقط للمتوسطات)
    var weekAverage: Double? {
        let vals = series.suffix(7).map(\.value).filter { $0 != 0 }
        guard !vals.isEmpty else { return nil }
        return vals.reduce(0, +) / Double(vals.count)
    }
    var previousWeekAverage: Double? {
        let vals = series.dropLast(7).suffix(7).map(\.value).filter { $0 != 0 }
        guard !vals.isEmpty else { return nil }
        return vals.reduce(0, +) / Double(vals.count)
    }
    var best: DayValue? { series.filter { $0.value != 0 }.max { $0.value < $1.value } }
    var lowest: DayValue? { series.filter { $0.value != 0 }.min { $0.value < $1.value } }
    /// اتجاه الأسبوع مقابل السابق كنسبة مئوية
    var trendPercent: Double? {
        guard let cur = weekAverage, let prev = previousWeekAverage, prev != 0 else { return nil }
        return (cur - prev) / abs(prev) * 100
    }
    var hasData: Bool { today != nil || series.contains { $0.value != 0 } }
    var yesterday: Double? {
        let vals = series.dropLast()
        return vals.last(where: { $0.value != 0 })?.value
    }
    func average(days: Int) -> Double? {
        Stats.mean(series.suffix(days).map(\.value).filter { $0 != 0 })
    }
    func total(days: Int) -> Double { series.suffix(days).reduce(0) { $0 + $1.value } }
    var trend14Percent: Double? {
        Stats.trendPercent(current: average(days: 14),
                           previous: Stats.mean(series.dropLast(14).suffix(14).map(\.value).filter { $0 != 0 }))
    }
    var consistencyScore: Int? { Stats.consistencyScore(series.map(\.value)) }
    var daysRecorded: Int { series.filter { $0.value != 0 }.count }
    var todayPercentile: Int? {
        guard let today else { return nil }
        return Stats.percentile(of: today, in: series.map(\.value))
    }
    var forecastTomorrow: Double? { Stats.linearForecast(series.map(\.value)) }
    var range30: Double? {
        guard let best, let lowest else { return nil }
        return best.value - lowest.value
    }
}

enum MetricCatalog {
    private static let bpm = HKUnit.count().unitDivided(by: .minute())
    private static let percent = HKUnit.percent()
    private static let meterPerSecond = HKUnit.meter().unitDivided(by: .second())

    static let all: [MetricDef] = [
        // القلب
        MetricDef(id: "heartRate", ar: "نبض القلب", en: "Heart rate", icon: "heart.fill", section: .heart,
                  identifier: .heartRate, unit: bpm, suffixAr: "ن/د", suffixEn: "bpm"),
        MetricDef(id: "restingHR", ar: "نبض الراحة", en: "Resting heart rate", icon: "heart.circle.fill", section: .heart,
                  identifier: .restingHeartRate, unit: bpm, suffixAr: "ن/د", suffixEn: "bpm"),
        MetricDef(id: "walkingHR", ar: "متوسط نبض المشي", en: "Walking heart-rate average", icon: "figure.walk", section: .heart,
                  identifier: .walkingHeartRateAverage, unit: bpm, suffixAr: "ن/د", suffixEn: "bpm"),
        MetricDef(id: "hrv", ar: "تقلب النبض HRV", en: "HRV (SDNN)", icon: "waveform.path.ecg", section: .heart,
                  identifier: .heartRateVariabilitySDNN, unit: .secondUnit(with: .milli),
                  suffixAr: "مللي ثانية", suffixEn: "ms"),
        MetricDef(id: "hrRecovery", ar: "استشفاء النبض بعد دقيقة", en: "Heart-rate recovery (1 min)", icon: "arrow.down.heart.fill", section: .heart,
                  identifier: .heartRateRecoveryOneMinute, unit: bpm, suffixAr: "ن/د", suffixEn: "bpm", kind: .latest),
        MetricDef(id: "vo2max", ar: "لياقة القلب VO2 Max", en: "Cardio fitness VO2 Max", icon: "lungs.fill", section: .heart,
                  identifier: .vo2Max,
                  unit: HKUnit.literUnit(with: .milli).unitDivided(by: HKUnit.gramUnit(with: .kilo).unitMultiplied(by: .minute())),
                  decimals: 1, suffixAr: "مل/كغ/د", suffixEn: "ml/kg/min", kind: .latest),
        // التنفس
        MetricDef(id: "respiratory", ar: "معدل التنفس", en: "Respiratory rate", icon: "wind", section: .breathing,
                  identifier: .respiratoryRate, unit: bpm, decimals: 1, suffixAr: "نفس/د", suffixEn: "breaths/min"),
        MetricDef(id: "spo2", ar: "أكسجين الدم", en: "Blood oxygen", icon: "drop.fill", section: .breathing,
                  identifier: .oxygenSaturation, unit: percent, scale: 100, suffixAr: "٪", suffixEn: "%"),
        MetricDef(id: "wristTemp", ar: "حرارة المعصم أثناء النوم", en: "Sleeping wrist temperature", icon: "thermometer.medium", section: .breathing,
                  identifier: .appleSleepingWristTemperature, unit: .degreeCelsius(), decimals: 1,
                  suffixAr: "°م", suffixEn: "°C", kind: .latest),
        // البيئة والضوء (تسجلها الساعة/الآيفون)
        MetricDef(id: "daylight", ar: "ضوء النهار اليوم", en: "Time in daylight today", icon: "sun.max.fill", section: .body,
                  identifier: .timeInDaylight, unit: .minute(), suffixAr: "دقيقة", suffixEn: "min", kind: .sum),
        MetricDef(id: "envAudio", ar: "ضوضاء البيئة", en: "Environmental sound level", icon: "ear.fill", section: .body,
                  identifier: .environmentalAudioExposure, unit: .decibelAWeightedSoundPressureLevel(),
                  suffixAr: "ديسيبل", suffixEn: "dB"),
        MetricDef(id: "headphoneAudio", ar: "صوت السماعات", en: "Headphone audio level", icon: "headphones", section: .body,
                  identifier: .headphoneAudioExposure, unit: .decibelAWeightedSoundPressureLevel(),
                  suffixAr: "ديسيبل", suffixEn: "dB"),
        // الحركة والمشي
        MetricDef(id: "steps", ar: "الخطوات", en: "Steps", icon: "shoeprints.fill", section: .activity,
                  identifier: .stepCount, unit: .count(), suffixAr: "خطوة", suffixEn: "steps", kind: .sum),
        MetricDef(id: "distanceWalkRun", ar: "مسافة المشي والركض", en: "Walking + running distance", icon: "figure.walk.motion", section: .activity,
                  identifier: .distanceWalkingRunning, unit: .meter(), scale: 0.001, decimals: 2,
                  suffixAr: "كم", suffixEn: "km", kind: .sum),
        MetricDef(id: "distanceCycling", ar: "مسافة الدراجة", en: "Cycling distance", icon: "bicycle", section: .activity,
                  identifier: .distanceCycling, unit: .meter(), scale: 0.001, decimals: 2,
                  suffixAr: "كم", suffixEn: "km", kind: .sum),
        MetricDef(id: "distanceSwimming", ar: "مسافة السباحة", en: "Swimming distance", icon: "figure.pool.swim", section: .activity,
                  identifier: .distanceSwimming, unit: .meter(), suffixAr: "م", suffixEn: "m", kind: .sum),
        MetricDef(id: "swimStrokes", ar: "ضربات السباحة", en: "Swimming strokes", icon: "water.waves", section: .activity,
                  identifier: .swimmingStrokeCount, unit: .count(), suffixAr: "ضربة", suffixEn: "strokes", kind: .sum),
        MetricDef(id: "flights", ar: "طوابق الدرج", en: "Flights climbed", icon: "stairs", section: .activity,
                  identifier: .flightsClimbed, unit: .count(), suffixAr: "طابق", suffixEn: "flights", kind: .sum),
        MetricDef(id: "activeKcal", ar: "سعرات نشطة", en: "Active calories", icon: "flame.fill", section: .activity,
                  identifier: .activeEnergyBurned, unit: .kilocalorie(), suffixAr: "سعرة", suffixEn: "kcal", kind: .sum),
        MetricDef(id: "basalKcal", ar: "سعرات راحة", en: "Resting calories", icon: "flame", section: .activity,
                  identifier: .basalEnergyBurned, unit: .kilocalorie(), suffixAr: "سعرة", suffixEn: "kcal", kind: .sum),
        MetricDef(id: "exerciseMin", ar: "دقائق التمرين", en: "Exercise minutes", icon: "figure.run", section: .activity,
                  identifier: .appleExerciseTime, unit: .minute(), suffixAr: "دقيقة", suffixEn: "min", kind: .sum),
        MetricDef(id: "standMin", ar: "دقائق الوقوف", en: "Stand minutes", icon: "figure.stand", section: .activity,
                  identifier: .appleStandTime, unit: .minute(), suffixAr: "دقيقة", suffixEn: "min", kind: .sum),
        MetricDef(id: "walkingSpeed", ar: "سرعة المشي", en: "Walking speed", icon: "speedometer", section: .activity,
                  identifier: .walkingSpeed, unit: meterPerSecond, scale: 3.6, decimals: 1,
                  suffixAr: "كم/س", suffixEn: "km/h"),
        MetricDef(id: "runningSpeed", ar: "سرعة الركض", en: "Running speed", icon: "hare.fill", section: .activity,
                  identifier: .runningSpeed, unit: meterPerSecond, scale: 3.6, decimals: 1,
                  suffixAr: "كم/س", suffixEn: "km/h"),
        MetricDef(id: "stepLength", ar: "طول الخطوة", en: "Step length", icon: "ruler", section: .activity,
                  identifier: .walkingStepLength, unit: .meterUnit(with: .centi),
                  suffixAr: "سم", suffixEn: "cm"),
        MetricDef(id: "doubleSupport", ar: "الدعم المزدوج بالمشي", en: "Double support time", icon: "figure.walk.arrival", section: .activity,
                  identifier: .walkingDoubleSupportPercentage, unit: percent, scale: 100, decimals: 1,
                  suffixAr: "٪", suffixEn: "%"),
        MetricDef(id: "asymmetry", ar: "عدم تناسق المشي", en: "Walking asymmetry", icon: "scale.3d", section: .activity,
                  identifier: .walkingAsymmetryPercentage, unit: percent, scale: 100, decimals: 1,
                  suffixAr: "٪", suffixEn: "%"),
        MetricDef(id: "steadiness", ar: "ثبات المشي", en: "Walking steadiness", icon: "figure.walk.circle.fill", section: .activity,
                  identifier: .appleWalkingSteadiness, unit: percent, scale: 100,
                  suffixAr: "٪", suffixEn: "%", kind: .latest),
        MetricDef(id: "stairAscent", ar: "سرعة صعود الدرج", en: "Stair ascent speed", icon: "arrow.up.forward", section: .activity,
                  identifier: .stairAscentSpeed, unit: meterPerSecond, decimals: 2,
                  suffixAr: "م/ث", suffixEn: "m/s"),
        MetricDef(id: "stairDescent", ar: "سرعة نزول الدرج", en: "Stair descent speed", icon: "arrow.down.forward", section: .activity,
                  identifier: .stairDescentSpeed, unit: meterPerSecond, decimals: 2,
                  suffixAr: "م/ث", suffixEn: "m/s"),
        MetricDef(id: "sixMinuteWalk", ar: "مسافة مشي ٦ دقائق", en: "Six-minute walk distance", icon: "timer", section: .activity,
                  identifier: .sixMinuteWalkTestDistance, unit: .meter(), suffixAr: "م", suffixEn: "m", kind: .latest),
        MetricDef(id: "runningStride", ar: "طول خطوة الركض", en: "Running stride length", icon: "arrow.left.and.right", section: .activity,
                  identifier: .runningStrideLength, unit: .meter(), decimals: 2, suffixAr: "م", suffixEn: "m"),
        MetricDef(id: "verticalOscillation", ar: "الاهتزاز العمودي بالركض", en: "Running vertical oscillation", icon: "arrow.up.and.down", section: .activity,
                  identifier: .runningVerticalOscillation, unit: .meterUnit(with: .centi), decimals: 1,
                  suffixAr: "سم", suffixEn: "cm"),
        MetricDef(id: "groundContact", ar: "وقت تماس القدم", en: "Ground contact time", icon: "shoe.fill", section: .activity,
                  identifier: .runningGroundContactTime, unit: .secondUnit(with: .milli),
                  suffixAr: "مللي ثانية", suffixEn: "ms"),
        MetricDef(id: "runningPower", ar: "قوة الركض", en: "Running power", icon: "bolt.fill", section: .activity,
                  identifier: .runningPower, unit: .watt(), suffixAr: "واط", suffixEn: "W"),
        MetricDef(id: "pushCount", ar: "دفعات الكرسي المتحرك", en: "Wheelchair pushes", icon: "figure.roll", section: .activity,
                  identifier: .pushCount, unit: .count(), suffixAr: "دفعة", suffixEn: "pushes", kind: .sum),
    ]

    static func defs(in section: MetricSection) -> [MetricDef] { all.filter { $0.section == section } }
    static func def(id: String) -> MetricDef? { all.first { $0.id == id } }
}

// MARK: - تحليلات أقسام الجسم (إيجابيات/سلبيات/نصائح من البيانات الفعلية)
enum BodyAnalyzer {
    static func analyzeHeart(restingHR: Double?, hrv: Double?, spo2: Double?,
                             avgHR: Double?, maxHR: Double?) -> SleepAnalysisResult {
        var r = SleepAnalysisResult()
        if let restingHR {
            if restingHR < 60 {
                r.positives.append(tr("نبض راحتك \(Int(restingHR.rounded())) منخفض، غالبًا علامة لياقة قلب جيدة.",
                                      "Resting heart rate \(Int(restingHR.rounded())) is low, often a sign of good cardio fitness."))
            } else if restingHR > 80 {
                r.negatives.append(tr("نبض راحتك \(Int(restingHR.rounded())) مرتفع نسبيًا، قد يرتبط بقلة نوم أو إجهاد.",
                                      "Resting heart rate \(Int(restingHR.rounded())) is relatively high; sleep or stress can play a role."))
                r.tips.append(tr("راقب نومك أسبوعًا وقارن، والمشي اليومي المنتظم يخفض نبض الراحة تدريجيًا.",
                                 "Watch your sleep for a week; regular daily walking gradually lowers resting heart rate."))
            } else {
                r.positives.append(tr("نبض راحتك \(Int(restingHR.rounded())) ضمن نطاق معتاد.",
                                      "Resting heart rate \(Int(restingHR.rounded())) is in a typical range."))
            }
        }
        if let hrv {
            if hrv >= 50 {
                r.positives.append(tr("تقلب نبضك HRV ‏\(Int(hrv.rounded())) جيد، جسمك مستشفٍ ومتوازن.",
                                      "HRV \(Int(hrv.rounded())) is good; your body looks recovered and balanced."))
            } else if hrv < 30 {
                r.negatives.append(tr("تقلب نبضك HRV ‏\(Int(hrv.rounded())) منخفض، جسمك تحت إجهاد أو نومه ناقص.",
                                      "HRV \(Int(hrv.rounded())) is low; your body may be stressed or under-slept."))
                r.tips.append(tr("خفف تمرين اليوم واهتم بنوم الليلة، وغالبًا يرجع HRV يرتفع.",
                                 "Ease today's training and prioritize tonight's sleep; HRV usually rebounds."))
            }
        }
        if let spo2 {
            if spo2 >= 95 {
                r.positives.append(tr("أكسجين دمك \(Int(spo2.rounded()))٪ مطمئن.",
                                      "Blood oxygen \(Int(spo2.rounded()))% looks reassuring."))
            } else {
                r.negatives.append(tr("أكسجين دمك \(Int(spo2.rounded()))٪ أقل من المعتاد، تأكد من لبس الساعة بإحكام وأعد القياس وانت ساكن.",
                                      "Blood oxygen \(Int(spo2.rounded()))% is below usual; wear the watch snugly and re-measure while still."))
            }
        }
        if let maxHR, maxHR >= 170 {
            r.positives.append(tr("وصل نبضك اليوم إلى \(Int(maxHR.rounded()))، يعني تمرنت بشدة عالية.",
                                  "Your heart rate hit \(Int(maxHR.rounded())) today, a high-intensity effort."))
            r.tips.append(tr("بعد التمرين الشديد خذ يومًا أخف عشان جسمك يستشفي.",
                             "After a hard effort, take an easier day to recover."))
        }
        if avgHR == nil && restingHR == nil {
            r.tips.append(tr("البس ساعتك بإحكام طول اليوم عشان تتسجل قراءات القلب.",
                             "Wear your watch snugly all day so heart readings are recorded."))
        }
        if r.tips.isEmpty {
            r.tips.append(tr("حافظ على نشاطك ونومك، قلبك يستفيد من الثبات.",
                             "Keep your activity and sleep steady; your heart benefits from consistency."))
        }
        return r
    }

    static func analyzeBreathing(respiratory: Double?, spo2: Double?, wristTemp: Double?) -> SleepAnalysisResult {
        var r = SleepAnalysisResult()
        if let respiratory {
            if (12...20).contains(respiratory) {
                r.positives.append(tr("معدل تنفسك \(String(format: "%.1f", respiratory)) نفس/دقيقة ضمن النطاق المعتاد أثناء الراحة.",
                                      "Respiratory rate \(String(format: "%.1f", respiratory))/min is in the typical resting range."))
            } else {
                r.negatives.append(tr("معدل تنفسك \(String(format: "%.1f", respiratory)) نفس/دقيقة خارج النطاق المعتاد، راقبه كم ليلة.",
                                      "Respiratory rate \(String(format: "%.1f", respiratory))/min is outside the typical range; watch it for a few nights."))
                r.tips.append(tr("تنفس هادئ من الأنف قبل النوم يساعد على تهدئة الجسم.",
                                 "Calm nasal breathing before bed helps settle the body."))
            }
        }
        if let spo2, spo2 >= 95 {
            r.positives.append(tr("تشبع الأكسجين عندك جيد أثناء النوم والنهار.",
                                  "Your oxygen saturation looks good day and night."))
        }
        if wristTemp != nil {
            r.positives.append(tr("ساعتك تسجل حرارة معصمك أثناء النوم، وتغيرها المفاجئ قد ينبهك قبل ما تحس بالتعب.",
                                  "Your watch tracks sleeping wrist temperature; sudden changes can warn you before you feel unwell."))
        }
        if r.positives.isEmpty && r.negatives.isEmpty {
            r.tips.append(tr("نام بساعتك عشان تتسجل قراءات التنفس والأكسجين وحرارة المعصم.",
                             "Sleep with your watch to record breathing, oxygen and wrist temperature."))
        }
        if r.tips.isEmpty {
            r.tips.append(tr("غرفة نوم باردة وهواء نقي يحسّنان تنفسك الليلي.",
                             "A cool room and fresh air improve nighttime breathing."))
        }
        return r
    }

    static func analyzeActivity(steps: Double, stepGoal: Int, exerciseMinutes: Double,
                                standHours: Double, activeKcal: Double,
                                exerciseGoal: Double = 30, standGoal: Double = 12) -> SleepAnalysisResult {
        var r = SleepAnalysisResult()
        if steps >= Double(stepGoal) {
            r.positives.append(tr("حققت هدف خطواتك اليوم كاملًا 🎉", "You hit your full step goal today 🎉"))
        } else if steps >= Double(stepGoal) * 0.6 {
            r.negatives.append(tr("باقي لك \(Format.number(Double(stepGoal) - steps)) خطوة على هدفك.",
                                  "\(Format.number(Double(stepGoal) - steps)) steps left to your goal."))
            r.tips.append(tr("مشي ١٠ دقائق بعد وجبتك الجاية يقرّبك كثير من الهدف ويساعد هضمك.",
                             "A 10-minute walk after your next meal gets you much closer and aids digestion."))
        } else if steps > 0 {
            r.negatives.append(tr("خطواتك اليوم قليلة حتى الآن، جسمك يحتاج حركة أكثر.",
                                  "Steps are low so far today; your body needs more movement."))
            r.tips.append(tr("قسّم الحركة: ٥ دقائق مشي كل ساعة أفضل من جلسة طويلة وحدة.",
                             "Break movement up: 5 minutes of walking each hour beats one long sit."))
        }
        if exerciseMinutes >= exerciseGoal {
            r.positives.append(tr("دقائق تمرينك \(Int(exerciseMinutes.rounded())) وتجاوزت هدفك اليومي.",
                                  "Exercise minutes \(Int(exerciseMinutes.rounded())), beyond your daily goal."))
        } else if exerciseMinutes > 0 {
            r.tips.append(tr("أي مشي سريع ينحسب تمرينًا، باقي لك \(max(0, Int(exerciseGoal.rounded()) - Int(exerciseMinutes.rounded()))) دقيقة.",
                             "Any brisk walk counts as exercise; \(max(0, Int(exerciseGoal.rounded()) - Int(exerciseMinutes.rounded()))) minutes to go."))
        }
        if standHours >= standGoal {
            r.positives.append(tr("وقفت وتحركت في \(Int(standHours.rounded())) ساعة اليوم، ممتاز ضد الجلوس الطويل.",
                                  "You stood and moved in \(Int(standHours.rounded())) hours today, great against long sitting."))
        } else if standHours > 0 {
            r.negatives.append(tr("ساعات وقوفك \(Int(standHours.rounded())) من \(Int(standGoal.rounded()))، الجلوس الطويل يجهد ظهرك ودورتك الدموية.",
                                  "Stand hours \(Int(standHours.rounded())) of \(Int(standGoal.rounded())); long sitting strains your back and circulation."))
        }
        if activeKcal >= 500 {
            r.positives.append(tr("حرقت \(Format.number(activeKcal)) سعرة نشطة اليوم، يومك نشيط.",
                                  "You burned \(Format.number(activeKcal)) active calories; an active day."))
        }
        if r.tips.isEmpty {
            r.tips.append(tr("حافظ على نفس إيقاعك بكرة، الثبات يبني اللياقة.",
                             "Keep the same rhythm tomorrow; consistency builds fitness."))
        }
        return r
    }

    /// درجة طاقة اليوم ٠...١٠٠ من النوم والاستشفاء والحركة
    static func energyScore(sleepScore: Int?, recovery: Int?, steps: Double, stepGoal: Int) -> Int? {
        var parts: [(Double, Double)] = []
        if let sleepScore { parts.append((Double(sleepScore), 0.4)) }
        if let recovery { parts.append((Double(recovery), 0.4)) }
        if stepGoal > 0 { parts.append((min(100, steps / Double(stepGoal) * 100), 0.2)) }
        guard parts.count >= 2 else { return nil }
        let w = parts.reduce(0) { $0 + $1.1 }
        return Int((parts.reduce(0) { $0 + $1.0 * $1.1 } / w).rounded())
    }
    static func energyLabel(_ score: Int?) -> String {
        guard let score else { return "—" }
        switch score {
        case 85...: return tr("طاقة عالية ⚡", "High energy ⚡")
        case 65..<85: return tr("طاقة جيدة", "Good energy")
        case 45..<65: return tr("طاقة متوسطة", "Moderate energy")
        default: return tr("طاقة منخفضة، ارتاح", "Low energy, rest up")
        }
    }
    /// مؤشر انتظام النوم ٠...١٠٠ من ثبات موعدي النوم والاستيقاظ
    static func sleepRegularity(nights: [SleepNightSummary]) -> Int? {
        guard nights.count > 2,
              let bedDev = Insights.bedtimeConsistencyMinutes(nights: nights) else { return nil }
        let wakeMins = nights.compactMap { n -> Double? in
            guard let w = n.wakeTime else { return nil }
            let c = Calendar.current.dateComponents([.hour, .minute], from: w)
            return Double((c.hour ?? 0) * 60 + (c.minute ?? 0))
        }
        guard wakeMins.count > 2 else { return SleepAnalyzer.consistencyScore(deviationMinutes: bedDev) }
        let mean = wakeMins.reduce(0, +) / Double(wakeMins.count)
        let wakeDev = (wakeMins.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(wakeMins.count)).squareRoot()
        return SleepAnalyzer.consistencyScore(deviationMinutes: (bedDev + wakeDev) / 2)
    }
}

// MARK: - قائمة المميزات الرسمية (تظهر داخل التطبيق وتُختبر) — فقط بيانات تسجلها الساعة
// كل مقياس من مقاييس الساعة له ٧ تحليلات حقيقية ظاهرة في صفحة تفاصيله، وتُعدّ كل واحدة ميزة مستقلة لأنها رقم مختلف من بيانات مختلفة.
enum FeatureCatalog {
    private static let base: [(ar: String, en: String)] = [
        // النوم وتحليلاته
        ("درجة النوم من ١٠٠", "Sleep score out of 100"),
        ("تحليل النوم: إيجابيات", "Sleep analysis: positives"),
        ("تحليل النوم: سلبيات", "Sleep analysis: negatives"),
        ("تحليل النوم: نصائح لليلة الجاية", "Sleep analysis: tips for tonight"),
        ("مدة النوم الكلية وهدفها", "Total sleep duration vs goal"),
        ("كفاءة النوم", "Sleep efficiency"),
        ("وقت في السرير", "Time in bed"),
        ("وقت النوم والاستيقاظ", "Bedtime and wake time"),
        ("مراحل النوم ونسبها", "Sleep stages and percentages"),
        ("النوم العميق", "Deep sleep"),
        ("النوم الأساسي", "Core sleep"),
        ("نوم الأحلام REM", "REM sleep"),
        ("اليقظة أثناء الليل", "Awake during night"),
        ("الخط الزمني لليلة", "Night timeline"),
        ("وقت الغفو", "Time to fall asleep"),
        ("عدد الاستيقاظات", "Awakenings count"),
        ("دين النوم ٧ ليالٍ", "7-night sleep debt"),
        ("ثبات موعد النوم", "Bedtime consistency"),
        ("درجة ثبات الموعد", "Consistency score"),
        ("مؤشر انتظام النوم", "Sleep regularity index"),
        ("موعد النوم المثالي", "Ideal bedtime"),
        ("رسم نوم الأسبوع ومتوسطه", "Weekly sleep chart and average"),
        ("مقارنة نوم الأسبوع بالماضي", "Sleep week-over-week comparison"),
        ("سلسلة هدف النوم", "Sleep-goal streak"),
        ("أطول ليلة نوم", "Longest night"),
        ("تقويم حراري للنوم", "Sleep heat calendar"),
        ("تصفح ليالي سابقة وتفاصيلها", "Browse past nights with details"),
        ("متوسط موعد النوم آخر أسبوع", "Average bedtime this week"),
        ("متوسط وقت الاستيقاظ آخر أسبوع", "Average wake time this week"),
        ("منتصف النوم (نقطة الوسط الليلية)", "Sleep midpoint"),
        ("متوسط نوم ليالي العطلة", "Weekend sleep average"),
        ("متوسط نوم ليالي الدوام", "Weekday sleep average"),
        ("فارق نوم العطلة عن الدوام", "Weekend vs weekday sleep gap"),
        ("دورات النوم التقديرية الليلة", "Estimated sleep cycles tonight"),
        ("متوسط درجة النوم أسبوعيًا", "Weekly average sleep score"),
        ("اتجاه درجة النوم", "Sleep score trend"),
        ("أفضل ليلة بدرجة النوم", "Best night by sleep score"),
        ("أضعف ليلة بدرجة النوم", "Weakest night by sleep score"),
        ("نسبة ليالي تحقيق هدف النوم بالشهر", "Share of nights hitting sleep goal"),
        ("متوسط النوم العميق أسبوعيًا", "Weekly average deep sleep"),
        ("متوسط نوم الأحلام أسبوعيًا", "Weekly average REM sleep"),
        ("متوسط النوم الأساسي أسبوعيًا", "Weekly average core sleep"),
        ("متوسط اليقظة الليلية أسبوعيًا", "Weekly average night awakenings time"),
        ("متوسط كفاءة النوم أسبوعيًا", "Weekly average sleep efficiency"),
        ("دين النوم ١٤ ليلة", "14-night sleep debt"),
        ("دين النوم ٣٠ ليلة", "30-night sleep debt"),
        ("ثبات وقت الاستيقاظ", "Wake-time consistency"),
        ("اتجاه موعد النوم أسبوعيًا", "Bedtime drift per week"),
        ("موعد النوم المتوقع الليلة", "Predicted bedtime tonight"),
        ("درجة توازن مراحل النوم", "Sleep stage balance score"),
        ("أقصر ليلة نوم بالشهر", "Shortest night this month"),
        ("أفضل كفاءة نوم بالشهر", "Best sleep efficiency this month"),
        ("أكثر ليلة نوم عميق", "Most deep sleep in a night"),
        // درجات وتحليلات
        ("درجة الاستشفاء والجاهزية", "Recovery and readiness score"),
        ("درجة طاقة اليوم", "Daily energy score"),
        ("إجهاد اليوم من ٢١", "Daily strain out of 21"),
        ("تحليل القلب: إيجابيات وسلبيات ونصائح", "Heart analysis: positives, negatives, tips"),
        ("تحليل التنفس: إيجابيات وسلبيات ونصائح", "Breathing analysis: positives, negatives, tips"),
        ("تحليل النشاط: إيجابيات وسلبيات ونصائح", "Activity analysis: positives, negatives, tips"),
        ("تفصيل مكوّنات الاستشفاء", "Recovery components breakdown"),
        ("موازنة الإجهاد مع الاستشفاء", "Strain vs recovery balance advice"),
        ("وصف مستوى طاقة اليوم", "Energy level label"),
        // القلب والتنفس
        ("مناطق النبض الخمس", "Five heart-rate zones"),
        ("حدود مناطق النبض بالنبضة والنسبة من الأقصى", "Heart-rate zone bounds in bpm and percent of max"),
        ("آخر نبض مسجل ومنطقته الحالية", "Latest heart rate and its current zone"),
        ("توزيع وقت التمارين على مناطق النبض", "Workout time distribution across heart-rate zones"),
        ("أعلى منطقة نبض بأطول تمرين", "Peak zone in your longest workout"),
        ("نصيحة إرشادية لكل منطقة نبض", "Guidance tip for each heart-rate zone"),
        ("تقدير النبض الأقصى من العمر", "Estimated max heart rate from age"),
        ("تحديد عمرك يدويًا لحساب زونات القلب بدقة", "Set your age manually for accurate heart-rate zones"),
        ("إعداد أول مرة: عمر وأهداف ولغة وثيم وشرح صلاحيات", "First-time setup: age, goals, language, theme and permissions explained"),
        ("قفل اختياري بالبصمة أو الوجه", "Optional Face ID / Touch ID app lock"),
        ("إخفاء المحتوى في مبدّل التطبيقات", "Hide content in the app switcher"),
        ("تشفير بيانات الويدجت AES-GCM بمفتاح محمي", "Widget data AES-GCM encrypted with a key under complete iOS file protection"),
        ("صفحة خصوصية وتشفير داخل التطبيق", "In-app privacy & encryption page"),
        ("اختيار رياضتك وبدء تمرين من التطبيق", "Choose your sport and start a workout in-app"),
        ("مؤقّت تمرين حي مع إيقاف مؤقت واستئناف", "Live workout timer with pause and resume"),
        ("منطقة نبضك لحظيًا أثناء التمرين", "Live heart-rate zone during your workout"),
        ("وقت كل منطقة نبض أثناء الجلسة", "Time in each zone during the session"),
        ("حفظ التمرين في تطبيق الصحة عند الإنهاء", "Save finished workouts to Health"),
        ("ملخص التمرين والمنطقة الغالبة", "Workout summary and dominant zone"),
        ("تنبيه غياب قراءات النبض الحية", "No-live-heart-rate warning"),
        ("ويدجت شاشة رئيسية صغير ومتوسط", "Small and medium home-screen widget"),
        ("درجة النوم والخطوات بالويدجت", "Sleep score and steps in the widget"),
        ("آخر نبض ومنطقته بالويدجت", "Latest heart rate and zone in the widget"),
        ("تطبيق ساعة: نوم وخطوات ونبض ومنطقة", "Watch app: sleep, steps, heart rate and zone"),
        ("تمرين حي من الساعة بنبض ومناطق لحظية", "Live watch workout with real-time zones"),
        ("منطقة النبض الغالبة اليوم", "Dominant heart-rate zone today"),
        ("دقائق النبض العالي فوق ١٤٠", "Minutes above 140 bpm"),
        ("مدى النبض اليوم", "Heart-rate range today"),
        ("متوسط نبض النوم", "Average sleeping heart rate"),
        ("أدنى نبض أثناء النوم", "Lowest sleeping heart rate"),
        ("فارق نبض النهار عن نبض النوم", "Day vs sleep heart-rate gap"),
        ("متوسط نبض الراحة أسبوعيًا واتجاهه", "Weekly resting HR average and trend"),
        ("متوسط HRV أسبوعيًا واتجاهه", "Weekly HRV average and trend"),
        ("انحراف HRV عن خط أساسك", "HRV deviation from your baseline"),
        ("متوسط أكسجين الدم أسبوعيًا", "Weekly blood oxygen average"),
        ("متوسط التنفس أسبوعيًا واتجاهه", "Weekly respiratory average and trend"),
        ("انحراف حرارة المعصم عن متوسطك", "Wrist temperature deviation from your average"),
        ("تصنيف لياقة القلب VO2 Max", "VO2 Max fitness category"),
        // النشاط والتمارين
        ("حلقات النشاط الثلاث", "Three activity rings"),
        ("تحديات وأهداف الأسبوع", "Challenges and weekly goals"),
        ("هدف خطوات الأسبوع", "Weekly step goal"),
        ("سلسلة هدف الخطوات", "Step-goal streak"),
        ("أفضل يوم خطوات بالشهر", "Best step day of the month"),
        ("رؤى ذكية من بياناتك", "Smart insights from your data"),
        ("مشاركة ملخص اليوم", "Share today's summary"),
        ("تصدير ملخص الأسبوع", "Export weekly summary"),
        ("تصدير ملخص الشهر", "Export monthly summary"),
        ("تنبيه وقت النوم اليومي", "Daily bedtime reminder"),
        ("خطوات اليوم وهدفها ونسبتها", "Today's steps, goal and percentage"),
        ("تصنيف مشي وركض ودرج", "Walk, run and stairs split"),
        ("رسم خطوات الأسبوع ومتوسطها", "Weekly steps chart and average"),
        ("مقارنة خطوات الأسبوع بالماضي", "Steps week-over-week comparison"),
        ("تقويم حراري للخطوات", "Steps heat calendar"),
        ("السعرات الكلية", "Total calories"),
        ("تمارين اليوم بتفاصيلها", "Today's workouts with details"),
        ("تمارين الأسبوع: عدد ومدة وحرق ومسافة", "Weekly workouts: count, duration, burn, distance"),
        ("أنواع تمارينك وتوزيعها", "Workout types breakdown"),
        ("متوسط سرعة التمرين", "Average workout pace"),
        ("رسم خطوات اليوم بالساعات", "Hourly steps chart today"),
        ("ساعة الذروة للخطوات", "Peak step hour"),
        ("ساعات النشاط اليوم", "Active hours today"),
        ("أطول فترة خمول تقديرية", "Longest sedentary stretch estimate"),
        ("خطوات الصباح", "Morning steps"),
        ("خطوات العصر", "Afternoon steps"),
        ("خطوات المساء", "Evening steps"),
        ("إيقاع الخطوات التقديري", "Estimated step cadence"),
        ("سرعة اليوم لكل كيلومتر", "Today's pace per kilometer"),
        ("مسافة الأسبوع الكلية", "Weekly total distance"),
        ("مسافة الشهر الكلية", "Monthly total distance"),
        ("طوابق الأسبوع", "Weekly flights climbed"),
        ("سعرات نشطة الأسبوع", "Weekly active calories"),
        ("دقائق تمرين الأسبوع", "Weekly exercise minutes"),
        ("متوسط وقوف الأسبوع", "Weekly stand average"),
        ("أيام تحقيق هدف الخطوات بالشهر", "Days hitting step goal this month"),
        ("نسبة تحقيق هدف الخطوات بالشهر", "Step-goal hit rate this month"),
        ("مجموع خطوات الشهر", "Monthly total steps"),
        ("أطول تمرين بالشهر", "Longest workout this month"),
        ("أعلى تمرين حرقًا بالشهر", "Highest-burn workout this month"),
        ("أسرع تمرين بالشهر", "Fastest workout this month"),
        ("متوسط مدة التمرين", "Average workout duration"),
        ("متوسط حرق التمرين", "Average workout burn"),
        ("أيام النشاط هذا الأسبوع", "Active days this week"),
        ("أيام الراحة هذا الأسبوع", "Rest days this week"),
        ("اتجاه حمل التدريب أسبوعيًا", "Weekly training load trend"),
        ("أكثر نوع تمرين تكرارًا", "Most frequent workout type"),
        ("سلسلة أيام التمرين", "Workout day streak"),
        // أرقام قياسية وتحديات واتجاهات
        ("سجل الأرقام القياسية الشخصية", "Personal records board"),
        ("تحدي خطوات الأسبوع بتقدمه", "Weekly steps challenge progress"),
        ("تحدي ليالي هدف النوم", "Sleep-goal nights challenge"),
        ("تحدي دقائق تمرين الأسبوع", "Weekly exercise minutes challenge"),
        ("تحدي مسافة الأسبوع", "Weekly distance challenge"),
        ("تحدي أيام الوقوف الكامل", "Full stand days challenge"),
        ("شارات الإنجاز المكتسبة", "Earned achievement badges"),
        ("شارة ١٠ آلاف خطوة بيوم", "10k steps in a day badge"),
        ("شارة سلسلة أسبوع كامل", "Full week streak badge"),
        ("شارة نوم عميق ممتاز", "Great deep sleep badge"),
        ("شارة كفاءة نوم عالية", "High sleep efficiency badge"),
        ("شارة تمرين منتظم", "Consistent training badge"),
        ("اتجاهات ٧ و١٤ و٣٠ يومًا للمقاييس الأساسية", "7, 14 and 30-day trends for key metrics"),
        ("أكثر مقياس تحسنًا هذا الأسبوع", "Most improved metric this week"),
        ("أكثر مقياس تراجعًا هذا الأسبوع", "Most declined metric this week"),
        ("اكتمال بيانات كل قسم", "Data completeness per section"),
        // الإعدادات
        ("إعدادات لغة عربي وإنجليزي ونظام", "Arabic, English and system language"),
        ("إعدادات مظهر داكن وفاتح ونظام", "Dark, light and system appearance"),
        ("وحدة مسافة كم وميل", "Kilometers and miles units"),
        ("وحدة سعرات وكيلوجول", "Calories and kilojoules units"),
        ("أهداف خطوات ونوم وحركة قابلة للتعديل", "Editable step, sleep and move goals"),
        ("هدف دقائق التمرين اليومي", "Daily exercise minutes goal"),
        ("هدف ساعات الوقوف اليومي", "Daily stand hours goal"),
        ("مدة رسم المقاييس ١٤ أو ٣٠ يومًا", "Metric chart range 14 or 30 days"),
        ("تشغيل وإيقاف الاهتزاز الخفيف", "Haptics on and off"),
        ("إظهار وإخفاء أقسام التطبيق", "Show and hide app sections"),
        ("إعادة طلب كل صلاحيات الصحة", "Re-request all health permissions"),
        ("صفحة كل المميزات المرقمة", "Numbered all-features page"),
        ("٢١ ثيم ألوان جاهزًا: ليليات وبحري وصحراوي وغابات وقطبي وناري وباستيل ونيون وكلاسيكي وغيرها", "21 ready color themes: nights, ocean, desert, forest, arctic, lava, pastel, neon, classic and more"),
        ("لون أساسي مخصص من اختيارك يبني تدرجات التطبيق", "Custom primary color that builds the app gradients"),
        ("معاينة حية للثيم قبل اعتماده", "Live theme preview"),
        ("حفظ الثيم واللون على جهازك وتطبيقه فورًا على كل الشاشات", "Theme saved on device and applied instantly everywhere"),
        // تحليلات مراحل ومناطق وارتباطات
        ("متوسط النوم العميق ونسبته وأفضل ليلة له", "Deep sleep average, share and best night"),
        ("متوسط النوم الأساسي ونسبته وأفضل ليلة له", "Core sleep average, share and best night"),
        ("متوسط نوم الأحلام ونسبته وأفضل ليلة له", "REM sleep average, share and best night"),
        ("متوسط اليقظة الليلية ونسبتها وأهدأ ليلة", "Night awake average, share and calmest night"),
        ("نسبة كل منطقة نبض من يومك", "Each heart-rate zone share of your day"),
        ("متوسط خطواتك حسب يوم الأسبوع", "Average steps by weekday"),
        ("متوسط نومك حسب يوم الأسبوع", "Average sleep by weekday"),
        ("أنشط يوم أسبوع عندك", "Your most active weekday"),
        ("أفضل يوم نوم بالأسبوع", "Your best sleep weekday"),
        ("ارتباط مدة النوم بخطوات اليوم التالي", "Sleep duration vs next-day steps correlation"),
        ("ارتباط درجة النوم بتقلب النبض HRV", "Sleep score vs HRV correlation"),
        ("ارتباط التمرين بالنوم العميق", "Exercise vs deep sleep correlation"),
        ("ارتباط نبض الراحة بمدة النوم", "Resting HR vs sleep duration correlation"),
        ("تحليل كل نوع تمرين: عدد ومدة وحرق ومسافة وسرعة", "Per workout type: count, duration, burn, distance, pace"),
        ("أطول سلسلة أيام نشطة بالشهر", "Longest active-day streak this month"),
        ("مقارنة الشهر الحالي بالماضي للخطوات والنوم", "This month vs last month steps and sleep"),
    ]
    private static let perMetric: [(ar: String, en: String)] = MetricCatalog.all.flatMap { def in
        [
            ("\(def.ar): قيمة اليوم والأمس", "\(def.en): today and yesterday"),
            ("\(def.ar): متوسط ٧ أيام", "\(def.en): 7-day average"),
            ("\(def.ar): متوسط ١٤ يومًا", "\(def.en): 14-day average"),
            ("\(def.ar): متوسط ٣٠ يومًا ومجموع الأسبوع والشهر", "\(def.en): 30-day average and weekly/monthly totals"),
            ("\(def.ar): اتجاه الأسبوع و١٤ يومًا", "\(def.en): weekly and 14-day trends"),
            ("\(def.ar): أفضل وأدنى قيمة وتاريخهما ومدى الشهر", "\(def.en): best, lowest, their dates and monthly range"),
            ("\(def.ar): ثبات ومرتبة اليوم وتوقع الغد ورسم ٣٠ يومًا", "\(def.en): consistency, today percentile, tomorrow forecast and 30-day chart"),
        ]
    }
    static let all: [(ar: String, en: String)] = base + perMetric
    static var count: Int { all.count }
}
