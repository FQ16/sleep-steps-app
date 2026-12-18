import Foundation

// MARK: - محرك تحليلات مشتقة من بيانات الساعة فقط (منطق نقي قابل للاختبار)
enum Stats {
    static func mean(_ values: [Double]) -> Double? {
        values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }
    static func stdDev(_ values: [Double]) -> Double? {
        guard values.count > 1, let m = mean(values) else { return nil }
        return (values.reduce(0) { $0 + ($1 - m) * ($1 - m) } / Double(values.count)).squareRoot()
    }
    /// درجة ثبات ٠...١٠٠: كل ما قل التشتت النسبي زادت
    static func consistencyScore(_ values: [Double]) -> Int? {
        let clean = values.filter { $0 != 0 }
        guard clean.count > 2, let m = mean(clean), m != 0, let sd = stdDev(clean) else { return nil }
        let cv = abs(sd / m)
        return max(0, min(100, Int((100 - cv * 100).rounded())))
    }
    /// مرتبة قيمة بين قيم ٠...١٠٠
    static func percentile(of value: Double, in values: [Double]) -> Int? {
        let clean = values.filter { $0 != 0 }
        guard clean.count > 2 else { return nil }
        let below = clean.filter { $0 <= value }.count
        return Int((Double(below) / Double(clean.count) * 100).rounded())
    }
    /// توقع القيمة التالية بانحدار خطي بسيط (تقديري معلن)
    static func linearForecast(_ values: [Double]) -> Double? {
        let clean = values.filter { $0 != 0 }
        guard clean.count > 3 else { return nil }
        let n = Double(clean.count)
        let xs = (0..<clean.count).map(Double.init)
        let mx = xs.reduce(0, +) / n
        guard let my = mean(clean) else { return nil }
        let denom = xs.reduce(0) { $0 + ($1 - mx) * ($1 - mx) }
        guard denom > 0 else { return my }
        let slope = zip(xs, clean).reduce(0) { $0 + ($1.0 - mx) * ($1.1 - my) } / denom
        return max(0, my + slope * (n - mx))
    }
    static func trendPercent(current: Double?, previous: Double?) -> Double? {
        guard let current, let previous, previous != 0 else { return nil }
        return (current - previous) / abs(previous) * 100
    }
}

enum SleepAnalytics {
    /// دقائق من منتصف الليل لوقت، مع لفّ ما بعد منتصف الليل لليوم التالي عند الحاجة
    static func minutesOfDay(_ date: Date, wrapAfterMidnight: Bool = false) -> Double {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        var v = Double((c.hour ?? 0) * 60 + (c.minute ?? 0))
        if wrapAfterMidnight && v < 720 { v += 1440 }
        return v
    }
    static func averageBedtimeMinutes(_ nights: [SleepNightSummary]) -> Double? {
        Stats.mean(nights.compactMap { $0.bedtime.map { minutesOfDay($0, wrapAfterMidnight: true) } })
    }
    static func averageWakeMinutes(_ nights: [SleepNightSummary]) -> Double? {
        Stats.mean(nights.compactMap { $0.wakeTime.map { minutesOfDay($0) } })
    }
    /// منتصف النوم بالدقائق من منتصف الليل
    static func midpointMinutes(_ night: SleepNightSummary) -> Double? {
        guard let bed = night.bedtime, let wake = night.wakeTime, wake > bed else { return nil }
        let mid = bed.addingTimeInterval(wake.timeIntervalSince(bed) / 2)
        return minutesOfDay(mid)
    }
    static func clockText(minutes: Double?) -> String {
        guard let minutes else { return "—" }
        let total = Int(minutes.rounded()) % 1440
        let h = total / 60, m = total % 60
        let date = Calendar.current.date(bySettingHour: h, minute: m, second: 0, of: Date()) ?? Date()
        return date.formatted(date: .omitted, time: .shortened)
    }
    /// ليالي العطلة في السعودية: الجمعة والسبت (يوم الليلة)
    static func isWeekendNight(_ night: SleepNightSummary) -> Bool {
        let weekday = Calendar.current.component(.weekday, from: night.nightDate)
        return weekday == 6 || weekday == 7
    }
    static func weekendAverage(_ nights: [SleepNightSummary]) -> TimeInterval? {
        Stats.mean(nights.filter(isWeekendNight).map(\.totalAsleep))
    }
    static func weekdayAverage(_ nights: [SleepNightSummary]) -> TimeInterval? {
        Stats.mean(nights.filter { !isWeekendNight($0) }.map(\.totalAsleep))
    }
    /// دورات نوم تقديرية (الدورة ~٩٠ دقيقة)
    static func estimatedCycles(_ night: SleepNightSummary) -> Double {
        night.totalAsleep / (90 * 60)
    }
    static func scoreAverage(_ nights: [SleepNightSummary], goalHours: Double) -> Double? {
        Stats.mean(nights.map { Double(Insights.sleepScore($0, goalHours: goalHours)) })
    }
    static func bestScoreNight(_ nights: [SleepNightSummary], goalHours: Double) -> SleepNightSummary? {
        nights.max { Insights.sleepScore($0, goalHours: goalHours) < Insights.sleepScore($1, goalHours: goalHours) }
    }
    static func worstScoreNight(_ nights: [SleepNightSummary], goalHours: Double) -> SleepNightSummary? {
        nights.min { Insights.sleepScore($0, goalHours: goalHours) < Insights.sleepScore($1, goalHours: goalHours) }
    }
    static func goalHitPercent(_ nights: [SleepNightSummary], goalHours: Double) -> Double? {
        guard !nights.isEmpty else { return nil }
        let hits = nights.filter { $0.totalAsleep >= goalHours * 3600 }.count
        return Double(hits) / Double(nights.count) * 100
    }
    static func wakeConsistencyMinutes(_ nights: [SleepNightSummary]) -> Double? {
        Stats.stdDev(nights.compactMap { $0.wakeTime.map { minutesOfDay($0) } })
    }
    /// انحراف موعد النوم بالدقائق كل أسبوع (موجب = يتأخر)
    static func bedtimeDriftPerWeek(_ nights: [SleepNightSummary]) -> Double? {
        let values = nights.compactMap { $0.bedtime.map { minutesOfDay($0, wrapAfterMidnight: true) } }
        guard values.count > 3, let forecast = Stats.linearForecast(values),
              let last = values.last else { return nil }
        return (forecast - last) * 7
    }
    /// درجة توازن المراحل: قرب العميق من ١٥٪ والأحلام من ٢٢٪
    static func stageBalanceScore(_ night: SleepNightSummary) -> Int? {
        guard night.totalAsleep > 0 else { return nil }
        let deepShare = night.deep / night.totalAsleep
        let remShare = night.rem / night.totalAsleep
        let penalty = abs(deepShare - 0.15) * 200 + abs(remShare - 0.22) * 200
        return max(0, min(100, Int((100 - penalty).rounded())))
    }
}

enum ActivityAnalytics {
    static func peakHour(_ hourly: [DayValue]) -> DayValue? { hourly.max { $0.value < $1.value } }
    static func activeHours(_ hourly: [DayValue], threshold: Double = 100) -> Int {
        hourly.filter { $0.value >= threshold }.count
    }
    /// أطول تتابع ساعات بخطوات شبه صفرية (تقديري)
    static func longestSedentaryHours(_ hourly: [DayValue], threshold: Double = 50) -> Int {
        var best = 0, run = 0
        for hour in hourly {
            if hour.value < threshold { run += 1; best = max(best, run) } else { run = 0 }
        }
        return best
    }
    static func periodSteps(_ hourly: [DayValue], hours: ClosedRange<Int>) -> Double {
        hourly.filter { hours.contains(Calendar.current.component(.hour, from: $0.date)) }
            .reduce(0) { $0 + $1.value }
    }
    /// إيقاع خطوات تقديري: خطوات اليوم على دقائق التمرين
    static func cadence(steps: Double, exerciseMinutes: Double) -> Double? {
        guard exerciseMinutes > 0, steps > 0 else { return nil }
        return steps / exerciseMinutes
    }
    /// دقائق لكل كيلومتر اليوم
    static func paceMinutesPerKm(distanceMeters: Double, exerciseMinutes: Double) -> Double? {
        guard distanceMeters > 100, exerciseMinutes > 0 else { return nil }
        return exerciseMinutes / (distanceMeters / 1000)
    }
    static func daysHittingGoal(_ days: [DayValue], goal: Int) -> Int {
        days.filter { $0.value >= Double(goal) }.count
    }
}

enum HeartAnalytics {
    static func dominantZoneIndex(_ zones: [Double]) -> Int? {
        guard let max = zones.max(), max > 0 else { return nil }
        return zones.firstIndex(of: max)
    }
    static func minutesAbove(_ zones: [Double], fromZone index: Int) -> Double {
        zones.enumerated().filter { $0.offset >= index }.reduce(0) { $0 + $1.element }
    }
    static func vo2Category(_ value: Double?) -> String {
        guard let value else { return "—" }
        switch value {
        case 45...: return tr("ممتازة", "Excellent")
        case 38..<45: return tr("جيدة", "Good")
        case 30..<38: return tr("متوسطة", "Fair")
        default: return tr("تحتاج تطوير", "Needs work")
        }
    }
    static func deviationPercent(value: Double?, baseline: Double?) -> Double? {
        Stats.trendPercent(current: value, previous: baseline)
    }
}

// MARK: - تحديات وشارات من البيانات الفعلية
struct Challenge: Identifiable {
    let id: String
    let title: String
    let icon: String
    let progress: Double   // ٠...١
    let detail: String
}
struct Badge: Identifiable {
    let id: String
    let title: String
    let icon: String
    let earned: Bool
}

enum Correlation {
    /// معامل ارتباط بيرسون -١...١
    static func pearson(_ pairs: [(Double, Double)]) -> Double? {
        guard pairs.count > 4 else { return nil }
        let xs = pairs.map(\.0), ys = pairs.map(\.1)
        guard let mx = Stats.mean(xs), let my = Stats.mean(ys),
              let sx = Stats.stdDev(xs), let sy = Stats.stdDev(ys), sx > 0, sy > 0 else { return nil }
        let cov = zip(xs, ys).reduce(0) { $0 + ($1.0 - mx) * ($1.1 - my) } / Double(pairs.count)
        return max(-1, min(1, cov / (sx * sy)))
    }
    static func label(_ r: Double?) -> String {
        guard let r else { return "—" }
        let strength: String
        switch abs(r) {
        case 0.6...: strength = tr("قوي", "strong")
        case 0.35..<0.6: strength = tr("متوسط", "moderate")
        case 0.15..<0.35: strength = tr("ضعيف", "weak")
        default: return tr("لا ارتباط يذكر", "no clear link")
        }
        return tr("\(strength) \(r >= 0 ? "طردي" : "عكسي") (\(String(format: "%.2f", r)))",
                  "\(strength) \(r >= 0 ? "positive" : "negative") (\(String(format: "%.2f", r)))")
    }
}

enum WeekdayPatterns {
    /// متوسط قيمة لكل يوم أسبوع (١=الأحد ... ٧=السبت)
    static func averages(_ days: [DayValue]) -> [(weekday: Int, average: Double)] {
        (1...7).compactMap { weekday in
            let vals = days.filter { Calendar.current.component(.weekday, from: $0.date) == weekday }
                .map(\.value).filter { $0 != 0 }
            guard let avg = Stats.mean(vals) else { return nil }
            return (weekday, avg)
        }
    }
    static func sleepAverages(_ nights: [SleepNightSummary]) -> [(weekday: Int, average: Double)] {
        (1...7).compactMap { weekday in
            let vals = nights.filter { Calendar.current.component(.weekday, from: $0.nightDate) == weekday }
                .map { $0.totalAsleep / 3600 }
            guard let avg = Stats.mean(vals) else { return nil }
            return (weekday, avg)
        }
    }
    static func name(_ weekday: Int) -> String {
        let namesAr = ["", "الأحد", "الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت"]
        let namesEn = ["", "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
        guard (1...7).contains(weekday) else { return "" }
        return tr(namesAr[weekday], namesEn[weekday])
    }
}

// MARK: - مناطق نبض القلب وقت الرياضة (نسبة من النبض الأقصى التقديري)
enum HeartZones {
    /// حدود كل منطقة كنسبة من النبض الأقصى
    static let percentBounds: [(low: Double, high: Double)] =
        [(50, 60), (60, 70), (70, 80), (80, 90), (90, 100)]

    /// النبض الأقصى التقديري: ٢٢٠ ناقص العمر، وإلا الأعلى المشاهد أو ١٩٠
    static func estimatedMaxHeartRate(age: Int?, observedMax: Double?) -> Double {
        if let age, age > 5, age < 110 { return Double(220 - age) }
        return max(190, observedMax ?? 0)
    }
    /// منطقة نبض معين ٠...٤، وتحت ٥٠٪ تُحسب بالأولى
    static func zoneIndex(bpm: Double, maxHeartRate: Double) -> Int {
        guard maxHeartRate > 0 else { return 0 }
        let pct = bpm / maxHeartRate * 100
        switch pct {
        case ..<60: return 0
        case ..<70: return 1
        case ..<80: return 2
        case ..<90: return 3
        default: return 4
        }
    }
    /// حدود المنطقة بالنبضة/دقيقة
    static func bpmBounds(zone: Int, maxHeartRate: Double) -> (low: Int, high: Int) {
        let b = percentBounds[min(4, max(0, zone))]
        return (Int((maxHeartRate * b.low / 100).rounded()),
                Int((maxHeartRate * b.high / 100).rounded()))
    }
    /// دقائق كل منطقة من عينات (نبض، دقائق)
    static func zoneMinutes(samples: [(bpm: Double, minutes: Double)],
                            maxHeartRate: Double) -> [Double] {
        var zones = [Double](repeating: 0, count: 5)
        for s in samples where s.minutes > 0 {
            zones[zoneIndex(bpm: s.bpm, maxHeartRate: maxHeartRate)] += s.minutes
        }
        return zones
    }
    static func zoneName(_ zone: Int) -> String {
        switch zone {
        case 0: return tr("المنطقة ١ • إحماء واستشفاء", "Zone 1 • Warm-up & recovery")
        case 1: return tr("المنطقة ٢ • خفيف وحرق دهون", "Zone 2 • Light & fat burn")
        case 2: return tr("المنطقة ٣ • هوائي متوسط", "Zone 3 • Aerobic")
        case 3: return tr("المنطقة ٤ • عتبة عالية", "Zone 4 • Threshold")
        default: return tr("المنطقة ٥ • أقصى جهد", "Zone 5 • Peak")
        }
    }
    static func zoneTip(_ zone: Int) -> String {
        switch zone {
        case 0: return tr("مثالية للإحماء والتهدئة وأيام الاستشفاء.", "Ideal for warm-ups, cool-downs and recovery days.")
        case 1: return tr("جهد تقدر تتكلم فيه براحة، يبني قاعدة التحمل.", "Conversational effort that builds your endurance base.")
        case 2: return tr("جهد متوسط يحسّن لياقة القلب والتحمل.", "Moderate effort that improves cardio fitness.")
        case 3: return tr("جهد عالٍ قصير نسبيًا، يحتاج استشفاء بعده.", "Hard effort for shorter stretches; recover well after.")
        default: return tr("أقصى جهد لدفعات قصيرة جدًا فقط.", "Maximum effort for very short bursts only.")
        }
    }
}

// MARK: - منطق جلسة التمرين (قابل للاختبار)
enum WorkoutSessionLogic {
    /// زمن الجلسة الفعلي دون فترات الإيقاف المؤقت
    static func elapsed(start: Date?, pausedAccumulated: TimeInterval,
                        pauseStart: Date?, now: Date) -> TimeInterval {
        guard let start else { return 0 }
        var paused = pausedAccumulated
        if let pauseStart { paused += now.timeIntervalSince(pauseStart) }
        return max(0, now.timeIntervalSince(start) - paused)
    }
    /// إضافة ثوانٍ لمنطقة النبض الحالية
    static func addingZoneSeconds(_ zones: [Double], bpm: Double?,
                                  seconds: Double, maxHeartRate: Double) -> [Double] {
        var result = zones
        guard let bpm, seconds > 0, result.count == 5 else { return result }
        result[HeartZones.zoneIndex(bpm: bpm, maxHeartRate: maxHeartRate)] += seconds
        return result
    }
    static func clockText(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded())
        return String(format: "%d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
    }
}

