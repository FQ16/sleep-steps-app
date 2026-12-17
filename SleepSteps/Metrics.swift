import Foundation
import HealthKit

// MARK: - محرك مقاييس الجسم: كل ما تقرأه ساعة آبل وتطبيق الصحة
enum MetricSection: String, CaseIterable {
    case heart, breathing, body, activity
    var title: String {
        switch self {
        case .heart: return tr("القلب", "Heart")
        case .breathing: return tr("التنفس والأكسجين", "Breathing & oxygen")
        case .body: return tr("الجسم والبيئة", "Body & environment")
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
        MetricDef(id: "bodyTemp", ar: "حرارة الجسم", en: "Body temperature", icon: "thermometer.high", section: .breathing,
                  identifier: .bodyTemperature, unit: .degreeCelsius(), decimals: 1,
                  suffixAr: "°م", suffixEn: "°C", kind: .latest),
        // الجسم والبيئة
        MetricDef(id: "weight", ar: "الوزن", en: "Weight", icon: "scalemass.fill", section: .body,
                  identifier: .bodyMass, unit: .gramUnit(with: .kilo), decimals: 1,
                  suffixAr: "كغ", suffixEn: "kg", kind: .latest),
        MetricDef(id: "height", ar: "الطول", en: "Height", icon: "ruler.fill", section: .body,
                  identifier: .height, unit: .meterUnit(with: .centi), suffixAr: "سم", suffixEn: "cm", kind: .latest),
        MetricDef(id: "bmi", ar: "مؤشر كتلة الجسم BMI", en: "Body mass index", icon: "person.fill", section: .body,
                  identifier: .bodyMassIndex, unit: .count(), decimals: 1, suffixAr: "", suffixEn: "", kind: .latest),
        MetricDef(id: "bodyFat", ar: "نسبة الدهون", en: "Body fat percentage", icon: "percent", section: .body,
                  identifier: .bodyFatPercentage, unit: percent, scale: 100, decimals: 1,
                  suffixAr: "٪", suffixEn: "%", kind: .latest),
        MetricDef(id: "leanMass", ar: "الكتلة العضلية الصافية", en: "Lean body mass", icon: "figure.strengthtraining.traditional", section: .body,
                  identifier: .leanBodyMass, unit: .gramUnit(with: .kilo), decimals: 1,
                  suffixAr: "كغ", suffixEn: "kg", kind: .latest),
        MetricDef(id: "waist", ar: "محيط الخصر", en: "Waist circumference", icon: "circle.dashed", section: .body,
                  identifier: .waistCircumference, unit: .meterUnit(with: .centi),
                  suffixAr: "سم", suffixEn: "cm", kind: .latest),
        MetricDef(id: "bpSystolic", ar: "ضغط الدم الانقباضي", en: "Blood pressure (systolic)", icon: "gauge.with.needle.fill", section: .body,
                  identifier: .bloodPressureSystolic, unit: .millimeterOfMercury(),
                  suffixAr: "مم زئبق", suffixEn: "mmHg", kind: .latest),
        MetricDef(id: "bpDiastolic", ar: "ضغط الدم الانبساطي", en: "Blood pressure (diastolic)", icon: "gauge.with.needle", section: .body,
                  identifier: .bloodPressureDiastolic, unit: .millimeterOfMercury(),
                  suffixAr: "مم زئبق", suffixEn: "mmHg", kind: .latest),
        MetricDef(id: "glucose", ar: "سكر الدم", en: "Blood glucose", icon: "drop.circle.fill", section: .body,
                  identifier: .bloodGlucose,
                  unit: HKUnit.gramUnit(with: .milli).unitDivided(by: .literUnit(with: .deci)),
                  suffixAr: "ملغ/دل", suffixEn: "mg/dL", kind: .latest),
        MetricDef(id: "water", ar: "شرب الماء اليوم", en: "Water intake today", icon: "cup.and.saucer.fill", section: .body,
                  identifier: .dietaryWater, unit: .liter(), decimals: 2,
                  suffixAr: "لتر", suffixEn: "L", kind: .sum),
        MetricDef(id: "caffeine", ar: "الكافيين اليوم", en: "Caffeine today", icon: "mug.fill", section: .body,
                  identifier: .dietaryCaffeine, unit: .gramUnit(with: .milli),
                  suffixAr: "ملغ", suffixEn: "mg", kind: .sum),
        MetricDef(id: "daylight", ar: "ضوء النهار اليوم", en: "Time in daylight today", icon: "sun.max.fill", section: .body,
                  identifier: .timeInDaylight, unit: .minute(), suffixAr: "دقيقة", suffixEn: "min", kind: .sum),
        MetricDef(id: "envAudio", ar: "ضوضاء البيئة", en: "Environmental sound level", icon: "ear.fill", section: .body,
                  identifier: .environmentalAudioExposure, unit: .decibelAWeightedSoundPressureLevel(),
                  suffixAr: "ديسيبل", suffixEn: "dB"),
        MetricDef(id: "headphoneAudio", ar: "صوت السماعات", en: "Headphone audio level", icon: "headphones", section: .body,
                  identifier: .headphoneAudioExposure, unit: .decibelAWeightedSoundPressureLevel(),
                  suffixAr: "ديسيبل", suffixEn: "dB"),
        MetricDef(id: "uv", ar: "الأشعة فوق البنفسجية UV", en: "UV exposure", icon: "sun.and.horizon.fill", section: .body,
                  identifier: .uvExposure, unit: .count(), decimals: 1, suffixAr: "", suffixEn: "", kind: .latest),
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
                r.negatives.append(tr("نبض راحتك \(Int(restingHR.rounded())) مرتفع نسبيًا، قد يرتبط بقلة نوم أو إجهاد أو كافيين.",
                                      "Resting heart rate \(Int(restingHR.rounded())) is relatively high; sleep, stress or caffeine can play a role."))
                r.tips.append(tr("راقب نومك وكافيينك أسبوعًا وقارن، والمشي اليومي المنتظم يخفض نبض الراحة تدريجيًا.",
                                 "Watch sleep and caffeine for a week; regular daily walking gradually lowers resting heart rate."))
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
                                standHours: Double, activeKcal: Double) -> SleepAnalysisResult {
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
        if exerciseMinutes >= 30 {
            r.positives.append(tr("دقائق تمرينك \(Int(exerciseMinutes.rounded())) وتجاوزت هدف ٣٠ دقيقة.",
                                  "Exercise minutes \(Int(exerciseMinutes.rounded())), beyond the 30-minute goal."))
        } else if exerciseMinutes > 0 {
            r.tips.append(tr("أي مشي سريع ينحسب تمرينًا، باقي لك \(max(0, 30 - Int(exerciseMinutes.rounded()))) دقيقة.",
                             "Any brisk walk counts as exercise; \(max(0, 30 - Int(exerciseMinutes.rounded()))) minutes to go."))
        }
        if standHours >= 12 {
            r.positives.append(tr("وقفت وتحركت في \(Int(standHours.rounded())) ساعة اليوم، ممتاز ضد الجلوس الطويل.",
                                  "You stood and moved in \(Int(standHours.rounded())) hours today, great against long sitting."))
        } else if standHours > 0 {
            r.negatives.append(tr("ساعات وقوفك \(Int(standHours.rounded())) من ١٢، الجلوس الطويل يجهد ظهرك ودورتك الدموية.",
                                  "Stand hours \(Int(standHours.rounded())) of 12; long sitting strains your back and circulation."))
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

// MARK: - قائمة المميزات الرسمية (تظهر داخل التطبيق وتُختبر)
enum FeatureCatalog {
    static let all: [(ar: String, en: String)] = [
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
        ("درجة الاستشفاء والجاهزية", "Recovery and readiness score"),
        ("درجة طاقة اليوم", "Daily energy score"),
        ("إجهاد اليوم من ٢١", "Daily strain out of 21"),
        ("تحليل القلب: إيجابيات وسلبيات ونصائح", "Heart analysis: positives, negatives, tips"),
        ("تحليل التنفس: إيجابيات وسلبيات ونصائح", "Breathing analysis: positives, negatives, tips"),
        ("تحليل النشاط: إيجابيات وسلبيات ونصائح", "Activity analysis: positives, negatives, tips"),
        ("مناطق النبض الخمس", "Five heart-rate zones"),
        ("حلقات النشاط الثلاث", "Three activity rings"),
        ("تحديات وأهداف الأسبوع", "Challenges and weekly goals"),
        ("هدف خطوات الأسبوع", "Weekly step goal"),
        ("سلسلة هدف الخطوات", "Step-goal streak"),
        ("أفضل يوم خطوات بالشهر", "Best step day of the month"),
        ("رؤى ذكية من بياناتك", "Smart insights from your data"),
        ("مشاركة ملخص اليوم", "Share today's summary"),
        ("تصدير ملخص الأسبوع", "Export weekly summary"),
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
        ("إعدادات لغة عربي وإنجليزي ونظام", "Arabic, English and system language"),
        ("إعدادات مظهر داكن وفاتح ونظام", "Dark, light and system appearance"),
        ("وحدة مسافة كم وميل", "Kilometers and miles units"),
        ("وحدة سعرات وكيلوجول", "Calories and kilojoules units"),
        ("أهداف خطوات ونوم وحركة قابلة للتعديل", "Editable step, sleep and move goals"),
        ("إظهار وإخفاء أقسام التطبيق", "Show and hide app sections"),
        ("إعادة طلب كل صلاحيات الصحة", "Re-request all health permissions"),
        ("صفحة كل المميزات المرقمة", "Numbered all-features page"),
        // مقاييس الجسم من الساعة والصحة (كل مقياس: اليوم + متوسط أسبوع + اتجاه + أفضل قيمة + رسم ١٤ يومًا)
        ("نبض القلب", "Heart rate"),
        ("نبض الراحة", "Resting heart rate"),
        ("متوسط نبض المشي", "Walking heart-rate average"),
        ("تقلب النبض HRV", "HRV"),
        ("استشفاء النبض بعد دقيقة", "Heart-rate recovery"),
        ("لياقة القلب VO2 Max", "VO2 Max cardio fitness"),
        ("متوسط النبض اليوم", "Average heart rate today"),
        ("أعلى نبض اليوم", "Max heart rate today"),
        ("معدل التنفس", "Respiratory rate"),
        ("أكسجين الدم", "Blood oxygen"),
        ("حرارة المعصم أثناء النوم", "Sleeping wrist temperature"),
        ("حرارة الجسم", "Body temperature"),
        ("الوزن", "Weight"),
        ("الطول", "Height"),
        ("مؤشر كتلة الجسم BMI", "BMI"),
        ("نسبة الدهون", "Body fat percentage"),
        ("الكتلة العضلية الصافية", "Lean body mass"),
        ("محيط الخصر", "Waist circumference"),
        ("ضغط الدم الانقباضي", "Systolic blood pressure"),
        ("ضغط الدم الانبساطي", "Diastolic blood pressure"),
        ("سكر الدم", "Blood glucose"),
        ("شرب الماء", "Water intake"),
        ("الكافيين", "Caffeine"),
        ("ضوء النهار", "Time in daylight"),
        ("ضوضاء البيئة", "Environmental sound"),
        ("صوت السماعات", "Headphone audio level"),
        ("الأشعة فوق البنفسجية", "UV exposure"),
        ("مسافة المشي والركض", "Walking and running distance"),
        ("مسافة الدراجة", "Cycling distance"),
        ("مسافة السباحة", "Swimming distance"),
        ("ضربات السباحة", "Swimming strokes"),
        ("طوابق الدرج", "Flights climbed"),
        ("سعرات نشطة", "Active calories"),
        ("سعرات راحة", "Resting calories"),
        ("دقائق التمرين", "Exercise minutes"),
        ("دقائق الوقوف وساعاته", "Stand minutes and hours"),
        ("سرعة المشي", "Walking speed"),
        ("سرعة الركض", "Running speed"),
        ("طول الخطوة", "Step length"),
        ("الدعم المزدوج بالمشي", "Double support time"),
        ("عدم تناسق المشي", "Walking asymmetry"),
        ("ثبات المشي", "Walking steadiness"),
        ("سرعة صعود الدرج", "Stair ascent speed"),
        ("سرعة نزول الدرج", "Stair descent speed"),
        ("مسافة مشي ٦ دقائق", "Six-minute walk distance"),
        ("طول خطوة الركض", "Running stride length"),
        ("الاهتزاز العمودي بالركض", "Running vertical oscillation"),
        ("وقت تماس القدم", "Ground contact time"),
        ("قوة الركض", "Running power"),
        ("دفعات الكرسي المتحرك", "Wheelchair pushes"),
        ("لكل مقياس: متوسط أسبوع واتجاه وأفضل وأدنى قيمة ورسم ١٤ يومًا", "Per metric: weekly average, trend, best, lowest and 14-day chart"),
    ]
    static var count: Int { all.count }
}
