import SwiftUI
import Charts

// MARK: - صف إحصائية صغير موحّد
struct StatRow: View {
    let label: String
    let value: String
    var color: Color = .primary
    var body: some View {
        HStack {
            Text(label).foregroundStyle(.primary.opacity(0.85))
            Spacer()
            Text(value).font(.headline).foregroundStyle(color)
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 2)
    }
}

func trendText(_ percent: Double?) -> String {
    guard let percent else { return "—" }
    return "\(percent >= 0 ? "+" : "")\(Int(percent.rounded()))٪"
}

// MARK: - تحليلات نوم عميقة
struct SleepAnalyticsCard: View {
    @ObservedObject var health: HealthKitManager
    @ObservedObject var settings: AppSettings
    var body: some View {
        let nights = health.allNights
        let week = health.weeklySleep
        GlassCard(title: tr("تحليلات نوم عميقة", "Deep sleep analytics"), icon: "moon.stars.fill",
                  footnote: tr("من لياليك المسجلة بساعة آبل آخر شهر، تقديرات إرشادية ليست تشخيصًا طبيًا.",
                               "From your Apple Watch nights this month. Guidance estimates, not a diagnosis.")) {
            if nights.isEmpty {
                EmptyState(message: tr("لا ليالٍ مسجلة بعد لحساب التحليلات.", "No recorded nights yet for analytics."))
            } else {
              VStack(alignment: .leading, spacing: 10) {
                Group {
                StatRow(label: tr("متوسط موعد النوم (أسبوع)", "Average bedtime (week)"),
                        value: SleepAnalytics.clockText(minutes: SleepAnalytics.averageBedtimeMinutes(week)), color: .indigo)
                StatRow(label: tr("متوسط الاستيقاظ (أسبوع)", "Average wake time (week)"),
                        value: SleepAnalytics.clockText(minutes: SleepAnalytics.averageWakeMinutes(week)), color: .orange)
                if let last = health.lastNight {
                    StatRow(label: tr("منتصف نومك الليلة الماضية", "Last night sleep midpoint"),
                            value: SleepAnalytics.clockText(minutes: SleepAnalytics.midpointMinutes(last)), color: .purple)
                    StatRow(label: tr("دورات النوم التقديرية", "Estimated sleep cycles"),
                            value: String(format: "%.1f", SleepAnalytics.estimatedCycles(last)), color: .cyan)
                    StatRow(label: tr("درجة توازن المراحل", "Stage balance score"),
                            value: SleepAnalytics.stageBalanceScore(last).map { "\($0)/100" } ?? "—", color: .teal)
                }
                }
                Group {
                StatRow(label: tr("متوسط نوم العطلة", "Weekend sleep average"),
                        value: SleepAnalytics.weekendAverage(nights).map { Format.duration($0) } ?? "—")
                StatRow(label: tr("متوسط نوم الدوام", "Weekday sleep average"),
                        value: SleepAnalytics.weekdayAverage(nights).map { Format.duration($0) } ?? "—")
                if let weekend = SleepAnalytics.weekendAverage(nights),
                   let weekday = SleepAnalytics.weekdayAverage(nights) {
                    StatRow(label: tr("فارق العطلة عن الدوام", "Weekend vs weekday gap"),
                            value: Format.duration(abs(weekend - weekday)), color: .pink)
                }
                StatRow(label: tr("متوسط درجة النوم (أسبوع)", "Average sleep score (week)"),
                        value: SleepAnalytics.scoreAverage(week, goalHours: settings.sleepGoalHours)
                            .map { "\(Int($0.rounded()))/100" } ?? "—", color: .yellow)
                StatRow(label: tr("اتجاه درجة النوم", "Sleep score trend"),
                        value: trendText(Stats.trendPercent(
                            current: SleepAnalytics.scoreAverage(week, goalHours: settings.sleepGoalHours),
                            previous: SleepAnalytics.scoreAverage(health.previousWeekSleep, goalHours: settings.sleepGoalHours))),
                        color: .green)
                if let best = SleepAnalytics.bestScoreNight(nights, goalHours: settings.sleepGoalHours) {
                    StatRow(label: tr("أفضل ليلة بالدرجة", "Best night by score"),
                            value: "\(Insights.sleepScore(best, goalHours: settings.sleepGoalHours))/100 • \(best.nightDate.formatted(date: .abbreviated, time: .omitted))",
                            color: .green)
                }
                if let worst = SleepAnalytics.worstScoreNight(nights, goalHours: settings.sleepGoalHours) {
                    StatRow(label: tr("أضعف ليلة بالدرجة", "Weakest night by score"),
                            value: "\(Insights.sleepScore(worst, goalHours: settings.sleepGoalHours))/100 • \(worst.nightDate.formatted(date: .abbreviated, time: .omitted))",
                            color: .orange)
                }
                }
              }
              VStack(alignment: .leading, spacing: 10) {
                StatRow(label: tr("ليالي تحقيق الهدف بالشهر", "Nights hitting goal this month"),
                        value: SleepAnalytics.goalHitPercent(nights, goalHours: settings.sleepGoalHours)
                            .map { "\(Int($0.rounded()))٪" } ?? "—", color: .cyan)
                StatRow(label: tr("متوسط العميق (أسبوع)", "Average deep (week)"),
                        value: Stats.mean(week.map(\.deep)).map { Format.duration($0) } ?? "—", color: .indigo)
                StatRow(label: tr("متوسط الأحلام (أسبوع)", "Average REM (week)"),
                        value: Stats.mean(week.map(\.rem)).map { Format.duration($0) } ?? "—", color: .purple)
                StatRow(label: tr("متوسط الأساسي (أسبوع)", "Average core (week)"),
                        value: Stats.mean(week.map(\.core)).map { Format.duration($0) } ?? "—", color: .blue)
                StatRow(label: tr("متوسط اليقظة الليلية (أسبوع)", "Average night awake (week)"),
                        value: Stats.mean(week.map(\.awake)).map { Format.duration($0) } ?? "—", color: .orange)
                StatRow(label: tr("متوسط الكفاءة (أسبوع)", "Average efficiency (week)"),
                        value: Stats.mean(week.map(\.efficiency)).map { percent($0) } ?? "—", color: .green)
                let debt14 = Insights.sleepDebt(nights: Array(nights.suffix(14)), goalHours: settings.sleepGoalHours)
                let debt30 = Insights.sleepDebt(nights: nights, goalHours: settings.sleepGoalHours)
                StatRow(label: tr("دين النوم ١٤ ليلة", "14-night sleep debt"),
                        value: debt14 > 0 ? Format.duration(debt14) : tr("لا دين 🎉", "No debt 🎉"),
                        color: debt14 > 0 ? .orange : .green)
                StatRow(label: tr("دين النوم ٣٠ ليلة", "30-night sleep debt"),
                        value: debt30 > 0 ? Format.duration(debt30) : tr("لا دين 🎉", "No debt 🎉"),
                        color: debt30 > 0 ? .orange : .green)
              }
              VStack(alignment: .leading, spacing: 10) {
                StatRow(label: tr("ثبات وقت الاستيقاظ", "Wake-time consistency"),
                        value: SleepAnalytics.wakeConsistencyMinutes(week).map { "±\(Int($0.rounded())) " + tr("د", "min") } ?? "—",
                        color: .teal)
                StatRow(label: tr("انحراف موعد النوم أسبوعيًا", "Bedtime drift per week"),
                        value: SleepAnalytics.bedtimeDriftPerWeek(nights).map {
                            tr("\($0 >= 0 ? "يتأخر" : "يتقدم") \(Int(abs($0).rounded())) د", "\($0 >= 0 ? "later" : "earlier") \(Int(abs($0).rounded())) min")
                        } ?? "—", color: .pink)
                StatRow(label: tr("موعد نومك المتوقع الليلة", "Predicted bedtime tonight"),
                        value: SleepAnalytics.clockText(minutes: SleepAnalytics.averageBedtimeMinutes(week)), color: .indigo)
                if let shortest = nights.min(by: { $0.totalAsleep < $1.totalAsleep }) {
                    StatRow(label: tr("أقصر ليلة بالشهر", "Shortest night this month"),
                            value: "\(Format.duration(shortest.totalAsleep)) • \(shortest.nightDate.formatted(date: .abbreviated, time: .omitted))",
                            color: .orange)
                }
                if let bestEff = nights.max(by: { $0.efficiency < $1.efficiency }) {
                    StatRow(label: tr("أفضل كفاءة بالشهر", "Best efficiency this month"),
                            value: "\(percent(bestEff.efficiency)) • \(bestEff.nightDate.formatted(date: .abbreviated, time: .omitted))",
                            color: .green)
                }
                if let mostDeep = nights.max(by: { $0.deep < $1.deep }) {
                    StatRow(label: tr("أكثر ليلة نوم عميق", "Most deep sleep night"),
                            value: "\(Format.duration(mostDeep.deep)) • \(mostDeep.nightDate.formatted(date: .abbreviated, time: .omitted))",
                            color: .indigo)
                }
              }
            }
        }
    }
}

// MARK: - تحليل كل مرحلة نوم
struct StageAnalyticsCard: View {
    @ObservedObject var health: HealthKitManager
    var body: some View {
        let nights = health.allNights
        GlassCard(title: tr("تحليل كل مرحلة نوم", "Per-stage sleep analysis"), icon: "chart.bar.xaxis",
                  footnote: tr("متوسط كل مرحلة ونسبتها من نومك وأفضل ليلة لها آخر شهر.",
                               "Each stage average, share of sleep, and its best night this month.")) {
            if nights.isEmpty {
                EmptyState(message: tr("لا ليالٍ مسجلة بعد.", "No recorded nights yet."))
            } else {
                stageRow(name: tr("عميق", "Deep"), values: nights.map(\.deep), total: nights, color: .indigo)
                stageRow(name: tr("أساسي", "Core"), values: nights.map(\.core), total: nights, color: .blue)
                stageRow(name: tr("أحلام REM", "REM"), values: nights.map(\.rem), total: nights, color: .purple)
                stageRow(name: tr("يقظة ليلية", "Night awake"), values: nights.map(\.awake), total: nights, color: .orange)
            }
        }
    }
    private func stageRow(name: String, values: [TimeInterval], total nights: [SleepNightSummary], color: Color) -> some View {
        let avg = Stats.mean(values) ?? 0
        let avgTotal = Stats.mean(nights.map(\.totalAsleep)) ?? 1
        let best = values.max() ?? 0
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Circle().fill(color).frame(width: 11, height: 11)
                Text(name).font(.headline).foregroundStyle(.primary)
                Spacer()
                Text("\(Format.duration(avg)) • \(percent(avgTotal > 0 ? avg / avgTotal : 0))")
                    .font(.headline).foregroundStyle(color)
            }
            Text(tr("أفضل ليلة: \(Format.duration(best))", "Best night: \(Format.duration(best))"))
                .font(.subheadline).foregroundStyle(.primary.opacity(0.75))
            ProgressBar(fraction: avgTotal > 0 ? avg / avgTotal : 0, color: color)
        }
    }
}

// MARK: - تحليلات قلب وتنفس إضافية
struct HeartAnalyticsCard: View {
    @ObservedObject var health: HealthKitManager
    var body: some View {
        GlassCard(title: tr("تحليلات قلبك وتنفسك", "Heart & breathing analytics"), icon: "waveform.path.ecg",
                  footnote: tr("من قراءات ساعة آبل آخر ٣٠ يومًا، للإرشاد العام وليس تشخيصًا طبيًا.",
                               "From Apple Watch readings over 30 days. General guidance, not a diagnosis.")) {
            let zones = health.heartRateZonesMinutes
            let zoneNames = [tr("راحة", "Rest"), tr("خفيف", "Light"), tr("متوسط", "Moderate"),
                             tr("عالٍ", "High"), tr("أقصى", "Peak")]
            StatRow(label: tr("منطقة النبض الغالبة اليوم", "Dominant zone today"),
                    value: HeartAnalytics.dominantZoneIndex(zones).map { zoneNames[$0] } ?? "—", color: .red)
            StatRow(label: tr("دقائق فوق ١٤٠ نبضة", "Minutes above 140 bpm"),
                    value: tr("\(Int(HeartAnalytics.minutesAbove(zones, fromZone: 3).rounded())) د",
                              "\(Int(HeartAnalytics.minutesAbove(zones, fromZone: 3).rounded())) min"), color: .orange)
            if let minHR = health.minHeartRateToday, let maxHR = health.maxHeartRateToday {
                StatRow(label: tr("مدى نبضك اليوم", "Heart-rate range today"),
                        value: "\(Int(minHR.rounded()))–\(Int(maxHR.rounded())) " + tr("ن/د", "bpm"), color: .pink)
            }
            StatRow(label: tr("متوسط نبض نومك", "Average sleeping heart rate"),
                    value: health.sleepHeartRateAverage.map { "\(Int($0.rounded())) " + tr("ن/د", "bpm") } ?? "—", color: .indigo)
            StatRow(label: tr("أدنى نبض أثناء النوم", "Lowest sleeping heart rate"),
                    value: health.sleepHeartRateMinimum.map { "\(Int($0.rounded())) " + tr("ن/د", "bpm") } ?? "—", color: .cyan)
            if let day = health.avgHeartRateToday, let night = health.sleepHeartRateAverage {
                StatRow(label: tr("فارق نبض النهار عن النوم", "Day vs sleep HR gap"),
                        value: "\(Int((day - night).rounded())) " + tr("ن/د", "bpm"), color: .purple)
            }
            VStack(alignment: .leading, spacing: 10) {
            metricTrendRow(id: "restingHR", label: tr("نبض الراحة: متوسط أسبوع واتجاه", "Resting HR: weekly average & trend"))
            metricTrendRow(id: "hrv", label: tr("HRV: متوسط أسبوع واتجاه", "HRV: weekly average & trend"))
            if let hrv = health.hrvSDNN, let baseline = health.metricData["hrv"]?.average(days: 30) {
                StatRow(label: tr("انحراف HRV عن خط أساسك", "HRV vs your baseline"),
                        value: trendText(HeartAnalytics.deviationPercent(value: hrv, baseline: baseline)), color: .teal)
            }
            metricTrendRow(id: "spo2", label: tr("أكسجين الدم: متوسط أسبوع", "Blood oxygen: weekly average"))
            metricTrendRow(id: "respiratory", label: tr("التنفس: متوسط أسبوع واتجاه", "Respiratory: weekly average & trend"))
            if let temp = health.metricData["wristTemp"]?.today,
               let avgTemp = health.metricData["wristTemp"]?.average(days: 14) {
                StatRow(label: tr("انحراف حرارة المعصم عن متوسطك", "Wrist temp vs your average"),
                        value: String(format: "%+.1f°", temp - avgTemp), color: .orange)
            }
            StatRow(label: tr("تصنيف لياقة قلبك", "Cardio fitness category"),
                    value: HeartAnalytics.vo2Category(health.vo2Max), color: .green)
            }
        }
    }
    @ViewBuilder
    private func metricTrendRow(id: String, label: String) -> some View {
        if let def = MetricCatalog.def(id: id) {
            let data = health.metricData[id] ?? MetricData()
            StatRow(label: label,
                    value: "\(def.format(data.weekAverage)) • \(trendText(data.trendPercent))", color: metricColor(def))
        }
    }
}

// MARK: - نشاط اليوم بالساعات وتحليلاته
struct ActivityAnalyticsCard: View {
    @ObservedObject var health: HealthKitManager
    @ObservedObject var settings: AppSettings
    var body: some View {
        GlassCard(title: tr("يومك بالساعات", "Your day by the hour"), icon: "clock.fill",
                  footnote: tr("خطوات كل ساعة اليوم من ساعتك وجوالك، والخمول تقديري من الساعات شبه الصفرية.",
                               "Steps each hour today from watch and phone; sedentary stretch is estimated from near-zero hours.")) {
            if health.hourlyStepsToday.isEmpty {
                EmptyState(message: tr("لا خطوات مسجلة اليوم بعد.", "No steps recorded today yet."))
            } else {
                Chart(health.hourlyStepsToday) { hour in
                    BarMark(x: .value(tr("الساعة", "Hour"), hour.date, unit: .hour),
                            y: .value(tr("خطوات", "Steps"), hour.value))
                    .foregroundStyle(.green.gradient).cornerRadius(4)
                }
                .frame(height: 170)
                if let peak = ActivityAnalytics.peakHour(health.hourlyStepsToday), peak.value > 0 {
                    StatRow(label: tr("ساعة ذروتك", "Peak hour"),
                            value: "\(peak.date.formatted(date: .omitted, time: .shortened)) • \(Format.number(peak.value))",
                            color: .green)
                }
                StatRow(label: tr("ساعات نشاطك اليوم", "Active hours today"),
                        value: tr("\(ActivityAnalytics.activeHours(health.hourlyStepsToday)) ساعة",
                                  "\(ActivityAnalytics.activeHours(health.hourlyStepsToday)) hours"), color: .cyan)
                StatRow(label: tr("أطول خمول تقديري", "Longest sedentary stretch"),
                        value: tr("\(ActivityAnalytics.longestSedentaryHours(health.hourlyStepsToday)) ساعة",
                                  "\(ActivityAnalytics.longestSedentaryHours(health.hourlyStepsToday)) hours"), color: .orange)
                VStack(alignment: .leading, spacing: 10) {
                StatRow(label: tr("خطوات الصباح", "Morning steps"),
                        value: Format.number(ActivityAnalytics.periodSteps(health.hourlyStepsToday, hours: 5...11)), color: .yellow)
                StatRow(label: tr("خطوات العصر", "Afternoon steps"),
                        value: Format.number(ActivityAnalytics.periodSteps(health.hourlyStepsToday, hours: 12...17)), color: .orange)
                StatRow(label: tr("خطوات المساء", "Evening steps"),
                        value: Format.number(ActivityAnalytics.periodSteps(health.hourlyStepsToday, hours: 18...23)), color: .purple)
                StatRow(label: tr("إيقاع خطواتك التقديري", "Estimated cadence"),
                        value: ActivityAnalytics.cadence(steps: health.stepsToday, exerciseMinutes: health.exerciseMinutesToday)
                            .map { tr("\(Int($0.rounded())) خطوة/د", "\(Int($0.rounded())) steps/min") } ?? "—", color: .teal)
                StatRow(label: tr("سرعتك لكل كيلومتر", "Pace per kilometer"),
                        value: ActivityAnalytics.paceMinutesPerKm(distanceMeters: health.distanceTodayMeters,
                                                                 exerciseMinutes: health.exerciseMinutesToday)
                            .map { String(format: "%.1f ", $0) + tr("د/كم", "min/km") } ?? "—", color: .pink)
                }
            }
            Divider()
            VStack(alignment: .leading, spacing: 10) {
            StatRow(label: tr("مسافة الأسبوع", "Weekly distance"),
                    value: settings.distance((health.metricData["distanceWalkRun"]?.total(days: 7) ?? 0) * 1000), color: .cyan)
            StatRow(label: tr("مسافة الشهر", "Monthly distance"),
                    value: settings.distance((health.metricData["distanceWalkRun"]?.total(days: 30) ?? 0) * 1000), color: .cyan)
            StatRow(label: tr("طوابق الأسبوع", "Weekly flights"),
                    value: Format.number(health.metricData["flights"]?.total(days: 7) ?? 0), color: .orange)
            StatRow(label: tr("سعرات نشطة الأسبوع", "Weekly active calories"),
                    value: settings.energy(health.metricData["activeKcal"]?.total(days: 7) ?? 0), color: .red)
            StatRow(label: tr("دقائق تمرين الأسبوع", "Weekly exercise minutes"),
                    value: tr("\(Int((health.metricData["exerciseMin"]?.total(days: 7) ?? 0).rounded())) د",
                              "\(Int((health.metricData["exerciseMin"]?.total(days: 7) ?? 0).rounded())) min"), color: .green)
            StatRow(label: tr("متوسط وقوف الأسبوع", "Weekly stand average"),
                    value: tr("\(Int(((health.metricData["standMin"]?.average(days: 7) ?? 0) / 60).rounded())) س",
                              "\(Int(((health.metricData["standMin"]?.average(days: 7) ?? 0) / 60).rounded())) h"), color: .cyan)
            let hitDays = ActivityAnalytics.daysHittingGoal(health.monthlySteps, goal: settings.stepGoal)
            StatRow(label: tr("أيام تحقيق هدف الخطوات بالشهر", "Goal-hit days this month"),
                    value: tr("\(hitDays) يوم", "\(hitDays) days"), color: .green)
            StatRow(label: tr("نسبة تحقيق الهدف بالشهر", "Goal hit rate this month"),
                    value: health.monthlySteps.isEmpty ? "—"
                        : "\(Int((Double(hitDays) / Double(health.monthlySteps.count) * 100).rounded()))٪", color: .green)
            StatRow(label: tr("مجموع خطوات الشهر", "Monthly total steps"),
                    value: Format.number(health.monthlySteps.reduce(0) { $0 + $1.value }), color: .teal)
            }
        }
    }
}

// MARK: - تحليل التمارين بالشهر وكل نوع
struct WorkoutAnalyticsCard: View {
    @ObservedObject var health: HealthKitManager
    @ObservedObject var settings: AppSettings
    var body: some View {
        let month = health.workoutsMonth
        GlassCard(title: tr("تحليل تمارين الشهر", "Monthly workout analysis"), icon: "figure.run.circle.fill",
                  footnote: tr("من تمارينك المسجلة بساعة آبل آخر ٣٠ يومًا.",
                               "From your Apple Watch workouts over 30 days.")) {
            if month.isEmpty {
                EmptyState(message: tr("لا تمارين مسجلة آخر شهر.", "No workouts recorded this month."))
            } else {
                if let longest = month.max(by: { $0.duration < $1.duration }) {
                    StatRow(label: tr("أطول تمرين", "Longest workout"),
                            value: "\(longest.name) • \(Format.duration(longest.duration))", color: .green)
                }
                if let burn = month.max(by: { $0.energyKcal < $1.energyKcal }) {
                    StatRow(label: tr("أعلى تمرين حرقًا", "Highest-burn workout"),
                            value: "\(burn.name) • \(settings.energy(burn.energyKcal))", color: .red)
                }
                if let fastest = month.filter({ $0.distanceMeters > 0 }).max(by: { $0.speedKmh < $1.speedKmh }) {
                    StatRow(label: tr("أسرع تمرين", "Fastest workout"),
                            value: "\(fastest.name) • \(String(format: "%.1f", fastest.speedKmh)) " + tr("كم/س", "km/h"), color: .orange)
                }
                let types = Dictionary(grouping: month, by: \.name)
                    .map { (name: $0.key, workouts: $0.value) }
                    .sorted { $0.workouts.count > $1.workouts.count }
                VStack(alignment: .leading, spacing: 10) {
                StatRow(label: tr("متوسط مدة التمرين", "Average workout duration"),
                        value: Format.duration(month.reduce(0) { $0 + $1.duration } / Double(month.count)), color: .cyan)
                StatRow(label: tr("متوسط حرق التمرين", "Average workout burn"),
                        value: settings.energy(month.reduce(0) { $0 + $1.energyKcal } / Double(month.count)), color: .pink)
                let activeDays = Set(health.workoutsWeek.map { Calendar.current.startOfDay(for: $0.start) }).count
                StatRow(label: tr("أيام نشاطك هذا الأسبوع", "Active days this week"),
                        value: tr("\(activeDays) يوم", "\(activeDays) days"), color: .green)
                StatRow(label: tr("أيام راحتك هذا الأسبوع", "Rest days this week"),
                        value: tr("\(max(0, 7 - activeDays)) يوم", "\(max(0, 7 - activeDays)) days"), color: .purple)
                let thisWeekLoad = health.workoutsWeek.reduce(0) { $0 + $1.duration }
                let monthWeeklyAvg = month.reduce(0) { $0 + $1.duration } / 4
                StatRow(label: tr("حمل تدريبك مقابل متوسط الشهر", "Training load vs monthly average"),
                        value: trendText(Stats.trendPercent(current: thisWeekLoad, previous: monthWeeklyAvg)), color: .yellow)
                if let top = types.first {
                    StatRow(label: tr("أكثر نوع تمرين", "Most frequent workout"),
                            value: tr("\(top.name) • \(top.workouts.count) مرة", "\(top.name) • \(top.workouts.count)x"), color: .teal)
                }
                }
                Divider()
                Text(tr("كل نوع تمرين بالشهر", "Each workout type this month"))
                    .font(.headline).foregroundStyle(.primary)
                ForEach(Array(types.enumerated()), id: \.offset) { _, type in
                    let duration = type.workouts.reduce(0) { $0 + $1.duration }
                    let distance = type.workouts.reduce(0) { $0 + $1.distanceMeters }
                    let burn = type.workouts.reduce(0) { $0 + $1.energyKcal }
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(type.name).font(.headline).foregroundStyle(.primary)
                            Spacer()
                            Text(tr("\(type.workouts.count) مرة", "\(type.workouts.count)x")).foregroundStyle(.primary.opacity(0.8))
                        }
                        Text(tr("مدة \(Format.duration(duration)) • مسافة \(settings.distance(distance)) • حرق \(settings.energy(burn)) • سرعة \(String(format: "%.1f", StepClassifier.speedKmh(distanceMeters: distance, duration: duration))) كم/س",
                                "Duration \(Format.duration(duration)) • Distance \(settings.distance(distance)) • Burn \(settings.energy(burn)) • Pace \(String(format: "%.1f", StepClassifier.speedKmh(distanceMeters: distance, duration: duration))) km/h"))
                            .font(.subheadline).foregroundStyle(.primary.opacity(0.85))
                    }
                    .padding(.vertical, 3)
                }
            }
        }
    }
}

// MARK: - تحديات وشارات
struct ChallengesBadgesCard: View {
    @ObservedObject var health: HealthKitManager
    @ObservedObject var settings: AppSettings
    var body: some View {
        GlassCard(title: tr("تحديات الأسبوع وشاراتك", "Weekly challenges & badges"), icon: "trophy.fill",
                  footnote: tr("تحديات وشارات محسوبة من بيانات ساعتك الفعلية.",
                               "Challenges and badges computed from your real watch data.")) {
            ForEach(challenges) { challenge in
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Label(challenge.title, systemImage: challenge.icon)
                            .font(.headline).foregroundStyle(.primary)
                        Spacer()
                        Text(challenge.detail).font(.subheadline.bold()).foregroundStyle(.cyan)
                    }
                    ProgressBar(fraction: challenge.progress, color: challenge.progress >= 1 ? .green : .cyan)
                }
            }
            Divider()
            Text(tr("شاراتك", "Your badges")).font(.headline).foregroundStyle(.primary)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(badges) { badge in
                    HStack(spacing: 8) {
                        Image(systemName: badge.icon)
                            .foregroundStyle(badge.earned ? .yellow : .primary.opacity(0.35))
                        Text(badge.title).font(.subheadline.bold())
                            .foregroundStyle(badge.earned ? .primary : .primary.opacity(0.45))
                            .lineLimit(2).minimumScaleFactor(0.75)
                        Spacer()
                        if badge.earned {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                        }
                    }
                    .padding(10)
                    .background((badge.earned ? Color.yellow.opacity(0.16) : Color.white.opacity(0.06)),
                                in: RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16)
                        .stroke(badge.earned ? Color.yellow.opacity(0.55) : Color.white.opacity(0.18), lineWidth: 1))
                }
            }
        }
    }
    private var challenges: [Challenge] {
        let weekSteps = health.weeklySteps.reduce(0) { $0 + $1.value }
        let sleepNights = health.weeklySleep.filter { $0.totalAsleep >= settings.sleepGoalHours * 3600 }.count
        let exercise = health.metricData["exerciseMin"]?.total(days: 7) ?? 0
        let distanceKm = health.metricData["distanceWalkRun"]?.total(days: 7) ?? 0
        let standDays = Array((health.metricData["standMin"]?.series ?? []).suffix(7))
            .filter { $0.value >= Double(settings.standGoalHours) * 60 }.count
        return [
            Challenge(id: "steps", title: tr("تحدي خطوات الأسبوع", "Weekly steps challenge"), icon: "shoeprints.fill",
                      progress: weekSteps / Double(max(1, settings.weeklyStepGoal)),
                      detail: "\(Format.number(weekSteps))/\(Format.number(Double(settings.weeklyStepGoal)))"),
            Challenge(id: "sleep", title: tr("تحدي ليالي هدف النوم", "Sleep-goal nights challenge"), icon: "moon.zzz.fill",
                      progress: Double(sleepNights) / 5,
                      detail: tr("\(sleepNights)/٥ ليالٍ", "\(sleepNights)/5 nights")),
            Challenge(id: "exercise", title: tr("تحدي تمرين الأسبوع", "Weekly exercise challenge"), icon: "figure.run",
                      progress: exercise / Double(max(1, settings.exerciseGoalMinutes * 5)),
                      detail: tr("\(Int(exercise.rounded()))/\(settings.exerciseGoalMinutes * 5) د",
                                 "\(Int(exercise.rounded()))/\(settings.exerciseGoalMinutes * 5) min")),
            Challenge(id: "distance", title: tr("تحدي مسافة الأسبوع", "Weekly distance challenge"), icon: "map.fill",
                      progress: distanceKm / 30,
                      detail: String(format: "%.1f/30 ", distanceKm) + tr("كم", "km")),
            Challenge(id: "stand", title: tr("تحدي أيام الوقوف الكامل", "Full stand days challenge"), icon: "figure.stand",
                      progress: Double(standDays) / 5,
                      detail: tr("\(standDays)/٥ أيام", "\(standDays)/5 days")),
        ]
    }
    private var badges: [Badge] {
        let streak = Insights.stepStreak(days: health.monthlySteps, goal: settings.stepGoal)
        let sleepStreak = health.allNights.reversed().prefix { $0.totalAsleep >= settings.sleepGoalHours * 3600 }.count
        return [
            Badge(id: "10k", title: tr("١٠ آلاف خطوة بيوم", "10k steps in a day"), icon: "shoeprints.fill",
                  earned: health.monthlySteps.contains { $0.value >= 10000 }),
            Badge(id: "weekStreak", title: tr("سلسلة أسبوع كامل", "Full week streak"), icon: "flame.fill",
                  earned: streak >= 7),
            Badge(id: "sleepStreak", title: tr("٥ ليالي هدف نوم", "5 sleep-goal nights"), icon: "moon.fill",
                  earned: sleepStreak >= 5),
            Badge(id: "deep", title: tr("نوم عميق ممتاز", "Great deep sleep"), icon: "bed.double.fill",
                  earned: health.allNights.contains { $0.deep >= 1.5 * 3600 }),
            Badge(id: "efficiency", title: tr("كفاءة نوم عالية", "High sleep efficiency"), icon: "sparkles",
                  earned: health.allNights.contains { $0.efficiency >= 0.92 }),
            Badge(id: "training", title: tr("تمرين منتظم", "Consistent training"), icon: "figure.run",
                  earned: health.workoutsWeek.count >= 3),
            Badge(id: "stand", title: tr("وقوف كامل بيوم", "Full stand day"), icon: "figure.stand",
                  earned: health.standHoursToday >= Double(settings.standGoalHours)),
            Badge(id: "exercise", title: tr("هدف التمرين اليوم", "Exercise goal today"), icon: "bolt.fill",
                  earned: health.exerciseMinutesToday >= Double(settings.exerciseGoalMinutes)),
        ]
    }
}

// MARK: - أرقام قياسية واتجاهات وأنماط أسبوع وارتباطات
struct RecordsTrendsCard: View {
    @ObservedObject var health: HealthKitManager
    @ObservedObject var settings: AppSettings
    var body: some View {
        GlassCard(title: tr("أرقامك القياسية واتجاهاتك", "Your records & trends"), icon: "chart.line.uptrend.xyaxis",
                  footnote: tr("أفضل قيمك واتجاهات ٧ و١٤ و٣٠ يومًا من بيانات ساعتك آخر شهر.",
                               "Your best values and 7, 14 and 30-day trends from watch data this month.")) {
            if let best = health.monthlySteps.max(by: { $0.value < $1.value }), best.value > 0 {
                StatRow(label: tr("رقم الخطوات القياسي", "Steps record"),
                        value: "\(Format.number(best.value)) • \(best.date.formatted(date: .abbreviated, time: .omitted))", color: .green)
            }
            if let longest = health.allNights.max(by: { $0.totalAsleep < $1.totalAsleep }) {
                StatRow(label: tr("أطول نوم", "Longest sleep"),
                        value: "\(Format.duration(longest.totalAsleep)) • \(longest.nightDate.formatted(date: .abbreviated, time: .omitted))", color: .indigo)
            }
            if let bestScore = SleepAnalytics.bestScoreNight(health.allNights, goalHours: settings.sleepGoalHours) {
                StatRow(label: tr("أعلى درجة نوم", "Highest sleep score"),
                        value: "\(Insights.sleepScore(bestScore, goalHours: settings.sleepGoalHours))/100", color: .yellow)
            }
            VStack(alignment: .leading, spacing: 10) {
            recordRow(id: "heartRate", label: tr("أعلى نبض بالشهر", "Highest heart rate this month"))
            recordRow(id: "restingHR", label: tr("أدنى نبض راحة", "Lowest resting heart rate"), lowest: true)
            recordRow(id: "hrv", label: tr("أعلى HRV", "Highest HRV"))
            recordRow(id: "distanceWalkRun", label: tr("أطول مسافة بيوم", "Longest distance day"))
            recordRow(id: "flights", label: tr("أكثر طوابق بيوم", "Most flights in a day"))
            recordRow(id: "activeKcal", label: tr("أعلى حرق نشط بيوم", "Highest active burn day"))
            }
            Divider()
            VStack(alignment: .leading, spacing: 10) {
            trendRow(id: "steps", label: tr("اتجاه الخطوات", "Steps trend"))
            trendRow(id: "restingHR", label: tr("اتجاه نبض الراحة", "Resting HR trend"))
            trendRow(id: "hrv", label: tr("اتجاه HRV", "HRV trend"))
            StatRow(label: tr("اتجاه مدة النوم", "Sleep duration trend"),
                    value: trendText(Stats.trendPercent(
                        current: Stats.mean(health.weeklySleep.map(\.totalAsleep)),
                        previous: Stats.mean(health.previousWeekSleep.map(\.totalAsleep)))), color: .indigo)
            if let improving = mostChangedMetric(improving: true) {
                StatRow(label: tr("أكثر مقياس ارتفع هالأسبوع", "Most risen metric this week"),
                        value: "\(improving.0) \(trendText(improving.1))", color: .green)
            }
            if let declining = mostChangedMetric(improving: false) {
                StatRow(label: tr("أكثر مقياس نزل هالأسبوع", "Most fallen metric this week"),
                        value: "\(declining.0) \(trendText(declining.1))", color: .orange)
            }
            let activeStreak = longestActiveStreak()
            StatRow(label: tr("أطول سلسلة أيام نشطة بالشهر", "Longest active streak this month"),
                    value: tr("\(activeStreak) يوم", "\(activeStreak) days"), color: .teal)
            }
        }
    }
    @ViewBuilder
    private func recordRow(id: String, label: String, lowest: Bool = false) -> some View {
        if let def = MetricCatalog.def(id: id) {
            let data = health.metricData[id] ?? MetricData()
            let record = lowest ? data.lowest : data.best
            StatRow(label: label,
                    value: record.map { "\(def.format($0.value)) • \($0.date.formatted(date: .abbreviated, time: .omitted))" } ?? "—",
                    color: metricColor(def))
        }
    }
    @ViewBuilder
    private func trendRow(id: String, label: String) -> some View {
        if let def = MetricCatalog.def(id: id) {
            let data = health.metricData[id] ?? MetricData()
            StatRow(label: label,
                    value: tr("٧ أيام \(trendText(data.trendPercent)) • ١٤ يومًا \(trendText(data.trend14Percent))",
                              "7d \(trendText(data.trendPercent)) • 14d \(trendText(data.trend14Percent))"),
                    color: metricColor(def))
        }
    }
    private func mostChangedMetric(improving: Bool) -> (String, Double)? {
        let changes: [(String, Double)] = MetricCatalog.all.compactMap { def in
            guard let trend = health.metricData[def.id]?.trendPercent, abs(trend) < 300 else { return nil }
            return (def.title, trend)
        }
        return improving ? changes.max { $0.1 < $1.1 } : changes.min { $0.1 < $1.1 }
    }
    private func longestActiveStreak() -> Int {
        var best = 0, run = 0
        for day in health.monthlySteps {
            if day.value >= Double(settings.stepGoal) / 2 { run += 1; best = max(best, run) }
            else { run = 0 }
        }
        return best
    }
}

struct WeekdayCorrelationCard: View {
    @ObservedObject var health: HealthKitManager
    @ObservedObject var settings: AppSettings
    var body: some View {
        GlassCard(title: tr("أنماط أسبوعك وارتباطات جسمك", "Weekday patterns & body correlations"), icon: "calendar.badge.clock",
                  footnote: tr("متوسطات حسب يوم الأسبوع وارتباطات إحصائية من بياناتك، للإرشاد وليست علاقة سببية مؤكدة.",
                               "Weekday averages and statistical correlations from your data; guidance, not proven causation.")) {
            let stepDays = WeekdayPatterns.averages(health.monthlySteps)
            if !stepDays.isEmpty {
                Text(tr("متوسط خطواتك حسب اليوم", "Average steps by weekday")).font(.headline).foregroundStyle(.primary)
                Chart(Array(stepDays.enumerated()), id: \.offset) { pair in
                    let item = pair.element
                    BarMark(x: .value(tr("اليوم", "Day"), WeekdayPatterns.name(item.weekday)),
                            y: .value(tr("خطوات", "Steps"), item.average))
                    .foregroundStyle(.green.gradient).cornerRadius(5)
                }
                .frame(height: 160)
                if let top = stepDays.max(by: { $0.average < $1.average }) {
                    StatRow(label: tr("أنشط يوم أسبوع عندك", "Most active weekday"),
                            value: "\(WeekdayPatterns.name(top.weekday)) • \(Format.number(top.average))", color: .green)
                }
            }
            let sleepDays = WeekdayPatterns.sleepAverages(health.allNights)
            if !sleepDays.isEmpty {
                Text(tr("متوسط نومك حسب اليوم", "Average sleep by weekday")).font(.headline).foregroundStyle(.primary)
                Chart(Array(sleepDays.enumerated()), id: \.offset) { pair in
                    let item = pair.element
                    BarMark(x: .value(tr("اليوم", "Day"), WeekdayPatterns.name(item.weekday)),
                            y: .value(tr("ساعات", "Hours"), item.average))
                    .foregroundStyle(.indigo.gradient).cornerRadius(5)
                }
                .frame(height: 160)
                if let top = sleepDays.max(by: { $0.average < $1.average }) {
                    StatRow(label: tr("أفضل يوم نوم بالأسبوع", "Best sleep weekday"),
                            value: "\(WeekdayPatterns.name(top.weekday)) • \(String(format: "%.1f", top.average)) " + tr("ساعة", "h"),
                            color: .indigo)
                }
            }
            Divider()
            StatRow(label: tr("نومك وخطوات اليوم التالي", "Sleep vs next-day steps"),
                    value: Correlation.label(sleepNextDayStepsCorrelation()), color: .cyan)
            StatRow(label: tr("درجة نومك وHRV", "Sleep score vs HRV"),
                    value: Correlation.label(scoreHRVCorrelation()), color: .pink)
            StatRow(label: tr("تمرينك ونومك العميق", "Exercise vs deep sleep"),
                    value: Correlation.label(exerciseDeepCorrelation()), color: .purple)
            StatRow(label: tr("نبض راحتك ومدة نومك", "Resting HR vs sleep duration"),
                    value: Correlation.label(restingSleepCorrelation()), color: .red)
        }
    }
    private func sleepNextDayStepsCorrelation() -> Double? {
        let cal = Calendar.current
        var pairs: [(Double, Double)] = []
        for night in health.allNights {
            let nextDay = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: night.nightDate)) ?? night.nightDate
            if let steps = health.monthlySteps.first(where: { cal.isDate($0.date, inSameDayAs: nextDay) }) {
                pairs.append((night.totalAsleep / 3600, steps.value))
            }
        }
        return Correlation.pearson(pairs)
    }
    private func alignedPairs(metricId: String, nightValue: (SleepNightSummary) -> Double) -> [(Double, Double)] {
        let cal = Calendar.current
        let series = health.metricData[metricId]?.series ?? []
        return health.allNights.compactMap { night in
            guard let day = series.first(where: { cal.isDate($0.date, inSameDayAs: night.nightDate) }),
                  day.value != 0 else { return nil }
            return (nightValue(night), day.value)
        }
    }
    private func scoreHRVCorrelation() -> Double? {
        Correlation.pearson(alignedPairs(metricId: "hrv") {
            Double(Insights.sleepScore($0, goalHours: settings.sleepGoalHours))
        })
    }
    private func exerciseDeepCorrelation() -> Double? {
        Correlation.pearson(alignedPairs(metricId: "exerciseMin") { $0.deep / 3600 })
    }
    private func restingSleepCorrelation() -> Double? {
        Correlation.pearson(alignedPairs(metricId: "restingHR") { $0.totalAsleep / 3600 })
    }
}
