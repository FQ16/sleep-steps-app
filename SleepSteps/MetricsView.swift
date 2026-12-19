import SwiftUI
import Charts

// MARK: - ألوان المقاييس
func metricColor(_ def: MetricDef) -> Color {
    switch def.section {
    case .heart: return .red
    case .breathing: return .teal
    case .body: return .purple
    case .activity: return .green
    }
}

// MARK: - بطاقة تحليل (إيجابيات/سلبيات/نصائح)
struct AnalysisCard: View {
    let title: String
    let icon: String
    let result: SleepAnalysisResult
    var body: some View {
        GlassCard(title: title, icon: icon,
                  footnote: tr("تحليل تلقائي من بياناتك الفعلية، للإرشاد العام وليس تشخيصًا طبيًا.",
                               "Automatic analysis from your real data. General guidance, not a diagnosis.")) {
            section(tr("إيجابيات ✅", "Positives ✅"), result.positives, "checkmark.circle.fill", .green)
            section(tr("سلبيات تحتاج انتباه ⚠️", "Needs attention ⚠️"), result.negatives, "exclamationmark.triangle.fill", .orange)
            section(tr("نصائح 💡", "Tips 💡"), result.tips, "lightbulb.fill", .cyan)
        }
    }
    @ViewBuilder
    private func section(_ title: String, _ lines: [String], _ icon: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.title3.bold()).foregroundStyle(color)
            if lines.isEmpty {
                Text(tr("لا شي يذكر هنا، وضعك تمام.", "Nothing to flag here."))
                    .foregroundStyle(.primary.opacity(0.80))
            } else {
                ForEach(lines, id: \.self) { line in
                    Label {
                        Text(line).foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: icon).foregroundStyle(color)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(color.opacity(0.13), in: RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(color.opacity(0.35), lineWidth: 0.8))
                }
            }
        }
    }
}

// MARK: - شبكة مقاييس قسم كامل
struct MetricGridCard: View {
    @ObservedObject var health: HealthKitManager
    @ObservedObject var settings: AppSettings
    let section: MetricSection
    @State private var selected: MetricDef? = nil

    var body: some View {
        GlassCard(title: section.title, icon: sectionIcon,
                  footnote: tr("اضغط أي مقياس لعرض تحليلاته كاملة: متوسطات ٧ و١٤ و٣٠ يومًا واتجاهات وأفضل وأدنى قيمة وتوقع الغد ورسم ٣٠ يومًا. الشرطة تعني لا بيانات أو الصلاحية غير مفعّلة.",
                               "Tap any metric for full analytics: 7, 14 and 30-day averages, trends, best and lowest, tomorrow forecast and a 30-day chart. A dash means no data or permission is off.")) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                      spacing: 12) {
                ForEach(MetricCatalog.defs(in: section)) { def in
                    Button { selected = def } label: {
                        metricTile(def)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .sheet(item: $selected) { def in
            MetricDetailView(def: def, data: health.metricData[def.id] ?? MetricData(),
                             chartDays: settings.chartDays)
                .presentationDetents([.medium, .large])
        }
    }

    private var sectionIcon: String {
        switch section {
        case .heart: return "heart.fill"
        case .breathing: return "wind"
        case .body: return "person.fill"
        case .activity: return "figure.walk.motion"
        }
    }

    private func metricTile(_ def: MetricDef) -> some View {
        let data = health.metricData[def.id] ?? MetricData()
        let color = metricColor(def)
        return VStack(alignment: .leading, spacing: 6) {
            Label(def.title, systemImage: def.icon)
                .font(.subheadline.bold()).foregroundStyle(color)
                .lineLimit(2).minimumScaleFactor(0.8)
            Text(def.format(data.today))
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundStyle(.primary).lineLimit(1).minimumScaleFactor(0.55)
            if let trend = data.trendPercent, abs(trend) >= 1 {
                Label(tr("\(trend >= 0 ? "+" : "")\(Int(trend.rounded()))٪ عن الأسبوع الماضي",
                         "\(trend >= 0 ? "+" : "")\(Int(trend.rounded()))% vs last week"),
                      systemImage: trend >= 0 ? "arrow.up.right" : "arrow.down.right")
                    .font(.caption.bold()).foregroundStyle(trend >= 0 ? .green : .orange)
                    .lineLimit(1).minimumScaleFactor(0.7)
            } else if data.hasData {
                Text(tr("مستقر هذا الأسبوع", "Stable this week"))
                    .font(.caption).foregroundStyle(.primary.opacity(0.65))
            } else {
                Text(tr("لا بيانات بعد", "No data yet"))
                    .font(.caption).foregroundStyle(.primary.opacity(0.55))
            }
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 20)
                .fill(LinearGradient(colors: [color.opacity(0.26), .white.opacity(0.10)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
        }
        .overlay(RoundedRectangle(cornerRadius: 20)
            .stroke(LinearGradient(colors: [.white.opacity(0.65), color.opacity(0.30)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.1))
        .shadow(color: color.opacity(0.14), radius: 6, y: 3)
    }
}

// MARK: - تفاصيل مقياس
struct MetricDetailView: View {
    let def: MetricDef
    let data: MetricData
    var chartDays: Int = 30
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            GlassBackground()
            ScrollView {
                LazyVStack(spacing: 18) {
                    HStack {
                        Spacer()
                        Button { dismiss() } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.title2).foregroundStyle(.primary.opacity(0.7))
                        }
                    }
                    header(def.title, def.icon)
                    GlassCard(title: tr("قيمة اليوم", "Today's value"), icon: def.icon,
                              footnote: tr("من تطبيق الصحة وساعة آبل على جهازك فقط.",
                                           "From the Health app and Apple Watch on your device only.")) {
                        Text(def.format(data.today))
                            .font(.system(size: 46, weight: .bold, design: .rounded))
                            .foregroundStyle(metricColor(def))
                            .minimumScaleFactor(0.5).lineLimit(1)
                        StatRow(label: tr("قيمة أمس", "Yesterday"), value: def.format(data.yesterday),
                                color: metricColor(def))
                        if !data.hasData {
                            EmptyState(message: tr("لا توجد بيانات لهذا المقياس بعد. تأكد أن الصلاحية مفعّلة وأن ساعتك تسجله وتلبسها بإحكام.",
                                                   "No data for this metric yet. Check the permission is on, your watch records it, and wear it snugly."))
                        }
                    }
                    if data.hasData {
                        GlassCard(title: tr("تحليلات آخر ٣٠ يومًا", "Last 30 days analytics"),
                                  icon: "chart.line.uptrend.xyaxis",
                                  footnote: tr("توقع الغد تقدير من اتجاه آخر شهر، ليس وعدًا ولا تشخيصًا.",
                                               "Tomorrow forecast is an estimate from the monthly trend, not a promise or diagnosis.")) {
                            Chart(Array(data.series.suffix(chartDays)).filter { $0.value != 0 }) { day in
                                BarMark(x: .value(tr("اليوم", "Day"), day.date, unit: .day),
                                        y: .value(def.title, day.value))
                                .foregroundStyle(metricColor(def).gradient).cornerRadius(5)
                            }
                            .frame(height: 190)
                            StatRow(label: tr("متوسط ٧ أيام", "7-day average"),
                                    value: def.format(data.average(days: 7)), color: metricColor(def))
                            StatRow(label: tr("متوسط ١٤ يومًا", "14-day average"),
                                    value: def.format(data.average(days: 14)), color: metricColor(def))
                            StatRow(label: tr("متوسط ٣٠ يومًا", "30-day average"),
                                    value: def.format(data.average(days: 30)), color: metricColor(def))
                            if def.kind == .sum {
                                StatRow(label: tr("مجموع الأسبوع", "Weekly total"),
                                        value: def.format(data.total(days: 7)), color: .green)
                                StatRow(label: tr("مجموع الشهر", "Monthly total"),
                                        value: def.format(data.total(days: 30)), color: .green)
                            }
                            VStack(alignment: .leading, spacing: 10) {
                            StatRow(label: tr("اتجاه الأسبوع", "Weekly trend"),
                                    value: trendText(data.trendPercent), color: .cyan)
                            StatRow(label: tr("اتجاه ١٤ يومًا", "14-day trend"),
                                    value: trendText(data.trend14Percent), color: .cyan)
                            StatRow(label: tr("أفضل قيمة", "Best value"),
                                    value: data.best.map { "\(def.format($0.value)) • \($0.date.formatted(date: .abbreviated, time: .omitted))" } ?? "—",
                                    color: .green)
                            StatRow(label: tr("أدنى قيمة", "Lowest value"),
                                    value: data.lowest.map { "\(def.format($0.value)) • \($0.date.formatted(date: .abbreviated, time: .omitted))" } ?? "—",
                                    color: .orange)
                            StatRow(label: tr("مدى الشهر", "Monthly range"),
                                    value: def.format(data.range30), color: .purple)
                            StatRow(label: tr("درجة ثبات القيم", "Value consistency"),
                                    value: data.consistencyScore.map { "\($0)/100" } ?? "—", color: .teal)
                            StatRow(label: tr("أيام التسجيل", "Recorded days"),
                                    value: tr("\(data.daysRecorded) من ٣٠", "\(data.daysRecorded) of 30"), color: .blue)
                            StatRow(label: tr("مرتبة اليوم بالشهر", "Today percentile"),
                                    value: data.todayPercentile.map { "\($0)٪" } ?? "—", color: .pink)
                            StatRow(label: tr("توقع الغد التقديري", "Estimated tomorrow"),
                                    value: def.format(data.forecastTomorrow), color: .yellow)
                            }
                        }
                    }
                }
                .padding(.horizontal, 18).padding(.top, 18).padding(.bottom, 112)
            }
            .scrollContentBackground(.hidden)
        }
    }
}

// MARK: - تبويب القلب
struct HeartView: View {
    @ObservedObject var health: HealthKitManager
    @ObservedObject var settings: AppSettings
    var body: some View {
        ScrollView {
            LazyVStack(spacing: 18) {
                header(tr("قلبك", "Your heart"), "heart.fill")
                GlassCard(title: tr("نبضك اليوم", "Your heart rate today"), icon: "waveform.path.ecg",
                          footnote: tr("متوسط وأعلى وأدنى نبض سجلته ساعتك اليوم.", "Average, highest and lowest heart rate your watch recorded today.")) {
                    HStack(spacing: 14) {
                        BigStat(label: tr("المتوسط", "Average"),
                                value: health.avgHeartRateToday.map { "\(Int($0.rounded())) " + tr("ن/د", "bpm") } ?? "—", color: .pink)
                        BigStat(label: tr("الأعلى", "Highest"),
                                value: health.maxHeartRateToday.map { "\(Int($0.rounded())) " + tr("ن/د", "bpm") } ?? "—", color: .red)
                        BigStat(label: tr("الأدنى", "Lowest"),
                                value: health.minHeartRateToday.map { "\(Int($0.rounded())) " + tr("ن/د", "bpm") } ?? "—", color: .cyan)
                    }
                }
                AnalysisCard(title: tr("تحليل قلبك", "Heart analysis"), icon: "heart.text.square.fill",
                             result: BodyAnalyzer.analyzeHeart(
                                restingHR: health.restingHeartRate, hrv: health.hrvSDNN,
                                spo2: health.bloodOxygen, avgHR: health.avgHeartRateToday,
                                maxHR: health.maxHeartRateToday))
                HeartAnalyticsCard(health: health)
                HeartZonesCard(health: health, settings: settings)
                MetricGridCard(health: health, settings: settings, section: .heart)
                MetricGridCard(health: health, settings: settings, section: .breathing)
                AnalysisCard(title: tr("تحليل تنفسك", "Breathing analysis"), icon: "wind",
                             result: BodyAnalyzer.analyzeBreathing(
                                respiratory: health.respiratoryRate, spo2: health.bloodOxygen,
                                wristTemp: health.metricData["wristTemp"]?.today))
            }
            .padding(.horizontal, 18).padding(.top, 18).padding(.bottom, 112)
        }
        .scrollContentBackground(.hidden)
        .refreshable { await health.refresh(force: true) }
    }
}

// MARK: - تبويب الجسم
struct BodyView: View {
    @ObservedObject var health: HealthKitManager
    @ObservedObject var settings: AppSettings
    var body: some View {
        ScrollView {
            LazyVStack(spacing: 18) {
                header(tr("جسمك", "Your body"), "person.fill")
                GlassCard(title: tr("كل ما تسجله ساعتك عن جسمك", "Everything your watch records about your body"),
                          icon: "applewatch",
                          footnote: tr("كل المقاييس هنا تسجلها ساعة آبل أو الآيفون تلقائيًا فقط، بدون إدخال يدوي وبدون أجهزة خارجية.",
                                       "Every metric here is recorded automatically by Apple Watch or iPhone only, with no manual entry and no external devices.")) {
                    let withData = MetricCatalog.all.filter { (health.metricData[$0.id]?.hasData ?? false) }.count
                    BigStat(label: tr("مقاييس عندك بياناتها", "Metrics with your data"),
                            value: tr("\(withData) من \(MetricCatalog.all.count)", "\(withData) of \(MetricCatalog.all.count)"),
                            color: .purple)
                    ProgressBar(fraction: Double(withData) / Double(max(1, MetricCatalog.all.count)), color: .purple)
                    ForEach(MetricSection.allCases, id: \.rawValue) { section in
                        let defs = MetricCatalog.defs(in: section)
                        let count = defs.filter { health.metricData[$0.id]?.hasData ?? false }.count
                        StatRow(label: tr("اكتمال قسم \(section.title)", "\(section.title) completeness"),
                                value: tr("\(count) من \(defs.count)", "\(count) of \(defs.count)"),
                                color: .purple)
                    }
                }
                MetricGridCard(health: health, settings: settings, section: .body)
                MetricGridCard(health: health, settings: settings, section: .activity)
            }
            .padding(.horizontal, 18).padding(.top, 18).padding(.bottom, 112)
        }
        .scrollContentBackground(.hidden)
        .refreshable { await health.refresh(force: true) }
    }
}

// MARK: - صفحة كل المميزات
struct FeaturesView: View {
    var body: some View {
        ZStack {
            GlassBackground()
            ScrollView {
                LazyVStack(spacing: 18) {
                    header(tr("كل مميزات قمر", "All Qamar features"), "list.star")
                    GlassCard(title: tr("\(FeatureCatalog.count) ميزة", "\(FeatureCatalog.count) features"),
                              icon: "sparkles",
                              footnote: tr("كلها ببيانات تطبيق الصحة وساعة آبل على جهازك، وبحالة فارغة واضحة إن غابت البيانات.",
                                           "All powered by Health app and Apple Watch data on your device, with clear empty states when data is missing.")) {
                        LazyVStack(alignment: .leading, spacing: 6) {
                        ForEach(Array(FeatureCatalog.all.enumerated()), id: \.offset) { index, feature in
                            HStack(spacing: 12) {
                                Text("\(index + 1)")
                                    .font(.subheadline.bold())
                                    .foregroundStyle(.white)
                                    .frame(width: 34, height: 34)
                                    .background(LinearGradient(colors: [.indigo, .cyan],
                                                               startPoint: .topLeading, endPoint: .bottomTrailing),
                                                in: Circle())
                                Text(tr(feature.ar, feature.en))
                                    .font(.body).foregroundStyle(.primary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer()
                            }
                            .padding(.vertical, 3)
                        }
                        }
                    }
                    VStack(spacing: 6) {
                        Text(tr("قمر • الإصدار ٣.١.١", "Qamar • Version 3.1.1"))
                            .font(.headline).foregroundStyle(.primary)
                        Text(tr("تم تصميمه وتطويره من قبل XPLZ", "Designed & developed by XPLZ"))
                            .font(.subheadline.bold()).foregroundStyle(.cyan)
                    }
                    .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 18).padding(.top, 18).padding(.bottom, 112)
            }
            .scrollContentBackground(.hidden)
        }
    }
}

// MARK: - مناطق نبض القلب وقت الرياضة
struct HeartZonesCard: View {
    @ObservedObject var health: HealthKitManager
    @ObservedObject var settings: AppSettings
    private let colors: [Color] = [.blue, .green, .yellow, .orange, .red]
    var body: some View {
        GlassCard(title: tr("مناطق نبضك وقت الرياضة", "Your workout heart-rate zones"),
                  icon: "heart.circle.fill",
                  footnote: tr("المناطق نسبة من نبضك الأقصى التقديري \(Int(health.estimatedMaxHeartRate.rounded())) ن/د\(health.zoneAgeUsed.map { " (٢٢٠ ناقص عمرك \($0))" } ?? " (تقدير افتراضي، حدّد عمرك تحت)")، للإرشاد العام وليست تشخيصًا طبيًا.",
                               "Zones are a share of your estimated max HR \(Int(health.estimatedMaxHeartRate.rounded())) bpm\(health.zoneAgeUsed.map { " (220 minus your age \($0))" } ?? " (default estimate; set your age below)"). General guidance, not a diagnosis.")) {
            AgePickerRow(settings: settings, health: health)
            Divider()
            if let latest = health.latestHeartRate {
                let zone = HeartZones.zoneIndex(bpm: latest,
                                                maxHeartRate: health.estimatedMaxHeartRate)
                HStack(spacing: 12) {
                    BigStat(label: tr("آخر نبض مسجل", "Latest heart rate"),
                            value: "\(Int(latest.rounded())) " + tr("ن/د", "bpm"), color: .red)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(tr("منطقتك الحالية", "Your current zone"))
                            .font(.subheadline).foregroundStyle(.primary.opacity(0.88))
                        Text(HeartZones.zoneName(zone))
                            .font(.headline.bold()).foregroundStyle(colors[zone])
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                if let date = health.latestHeartRateDate {
                    Text(tr("آخر قراءة: \(date.formatted(date: .omitted, time: .shortened))",
                            "Last reading: \(date.formatted(date: .omitted, time: .shortened))"))
                        .font(.footnote).foregroundStyle(.primary.opacity(0.88))
                }
            } else {
                EmptyState(message: tr("لا قراءات نبض بعد. البس ساعتك وستظهر منطقتك هنا.",
                                       "No heart-rate readings yet. Wear your watch and your zone will appear here."))
            }
            Divider()
            Text(health.workoutZonesFromWorkouts
                 ? tr("توزيع وقت تمارينك آخر ٧ أيام على المناطق:", "Your workout time by zone, last 7 days:")
                 : tr("لا تمارين مسجلة آخر ٧ أيام، فهذا توزيع نبضك اليوم:", "No workouts in the last 7 days, so this is today's heart-rate spread:"))
                .font(.headline).foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
            let total = max(1, health.workoutZoneMinutes.reduce(0, +))
            ForEach(0..<5, id: \.self) { i in
                let bounds = HeartZones.bpmBounds(zone: i,
                                                  maxHeartRate: health.estimatedMaxHeartRate)
                let pct = HeartZones.percentBounds[i]
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Circle().fill(colors[i]).frame(width: 12, height: 12)
                        Text(HeartZones.zoneName(i)).font(.headline).foregroundStyle(.primary)
                        Spacer()
                        Text(tr("\(Int(health.workoutZoneMinutes[i].rounded())) د",
                                "\(Int(health.workoutZoneMinutes[i].rounded())) min"))
                            .font(.headline).foregroundStyle(colors[i])
                    }
                    Text(tr("\(bounds.low)–\(bounds.high) ن/د • \(Int(pct.low))–\(Int(pct.high))٪ من الأقصى • \(HeartZones.zoneTip(i))",
                            "\(bounds.low)–\(bounds.high) bpm • \(Int(pct.low))–\(Int(pct.high))% of max • \(HeartZones.zoneTip(i))"))
                        .font(.footnote).foregroundStyle(.primary.opacity(0.88))
                        .fixedSize(horizontal: false, vertical: true)
                    ProgressBar(fraction: health.workoutZoneMinutes[i] / total, color: colors[i])
                }
            }
            if let peak = health.longestWorkoutPeakBpm,
               let longest = health.workoutsWeek.max(by: { $0.duration < $1.duration }) {
                let zone = HeartZones.zoneIndex(bpm: peak,
                                                maxHeartRate: health.estimatedMaxHeartRate)
                Divider()
                Text(tr("أطول تمرين آخر ٧ أيام: \(longest.name) \(Format.duration(longest.duration))، وأعلى نبض فيه \(Int(peak.rounded())) ن/د ووصل \(HeartZones.zoneName(zone)).",
                        "Longest workout in 7 days: \(longest.name), \(Format.duration(longest.duration)); peak \(Int(peak.rounded())) bpm, reaching \(HeartZones.zoneName(zone))."))
                    .font(.subheadline.bold()).foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
