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
    let section: MetricSection
    @State private var selected: MetricDef? = nil

    var body: some View {
        GlassCard(title: section.title, icon: sectionIcon,
                  footnote: tr("اضغط أي مقياس لعرض متوسط الأسبوع والاتجاه وأفضل قيمة ورسم آخر ١٤ يومًا. الشرطة تعني لا بيانات أو الصلاحية غير مفعّلة.",
                               "Tap any metric for weekly average, trend, best value and a 14-day chart. A dash means no data or permission is off.")) {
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
            MetricDetailView(def: def, data: health.metricData[def.id] ?? MetricData())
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
            ZStack {
                RoundedRectangle(cornerRadius: 20).fill(.ultraThinMaterial)
                RoundedRectangle(cornerRadius: 20)
                    .fill(LinearGradient(colors: [color.opacity(0.22), .white.opacity(0.05)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
            }
        }
        .overlay(RoundedRectangle(cornerRadius: 20)
            .stroke(LinearGradient(colors: [.white.opacity(0.65), color.opacity(0.30)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.1))
        .shadow(color: color.opacity(0.18), radius: 10, y: 4)
    }
}

// MARK: - تفاصيل مقياس
struct MetricDetailView: View {
    let def: MetricDef
    let data: MetricData
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            GlassBackground()
            ScrollView {
                VStack(spacing: 18) {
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
                        if !data.hasData {
                            EmptyState(message: tr("لا توجد بيانات لهذا المقياس بعد. تأكد أن الصلاحية مفعّلة وأن ساعتك تسجله، وبعض المقاييس تحتاج إدخالًا يدويًا في تطبيق الصحة.",
                                                   "No data for this metric yet. Check the permission is on and your watch records it; some metrics need manual entry in the Health app."))
                        }
                    }
                    if data.hasData {
                        GlassCard(title: tr("آخر ١٤ يومًا", "Last 14 days"), icon: "chart.line.uptrend.xyaxis") {
                            Chart(data.series.filter { $0.value != 0 }) { day in
                                BarMark(x: .value(tr("اليوم", "Day"), day.date, unit: .day),
                                        y: .value(def.title, day.value))
                                .foregroundStyle(metricColor(def).gradient).cornerRadius(5)
                            }
                            .frame(height: 190)
                            HStack(spacing: 14) {
                                BigStat(label: tr("متوسط الأسبوع", "Weekly average"),
                                        value: def.format(data.weekAverage), color: metricColor(def))
                                BigStat(label: tr("الأسبوع الماضي", "Last week"),
                                        value: def.format(data.previousWeekAverage))
                            }
                            HStack(spacing: 14) {
                                BigStat(label: tr("أفضل قيمة", "Best value"),
                                        value: def.format(data.best?.value), color: .green)
                                BigStat(label: tr("أدنى قيمة", "Lowest value"),
                                        value: def.format(data.lowest?.value), color: .orange)
                            }
                            if let trend = data.trendPercent {
                                Text(tr("الاتجاه: \(trend >= 0 ? "+" : "")\(Int(trend.rounded()))٪ مقارنة بالأسبوع الماضي",
                                        "Trend: \(trend >= 0 ? "+" : "")\(Int(trend.rounded()))% vs last week"))
                                    .font(.headline).foregroundStyle(.primary)
                            }
                            if let best = data.best {
                                Text(tr("أفضل قيمة كانت يوم \(best.date.formatted(date: .abbreviated, time: .omitted))",
                                        "Best value was on \(best.date.formatted(date: .abbreviated, time: .omitted))"))
                                    .font(.subheadline).foregroundStyle(.primary.opacity(0.80))
                            }
                        }
                    }
                }
                .padding(18)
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
            VStack(spacing: 18) {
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
                MetricGridCard(health: health, section: .heart)
                MetricGridCard(health: health, section: .breathing)
                AnalysisCard(title: tr("تحليل تنفسك", "Breathing analysis"), icon: "wind",
                             result: BodyAnalyzer.analyzeBreathing(
                                respiratory: health.respiratoryRate, spo2: health.bloodOxygen,
                                wristTemp: health.metricData["wristTemp"]?.today))
            }
            .padding(18)
        }
        .scrollContentBackground(.hidden)
        .refreshable { await health.refresh() }
    }
}

// MARK: - تبويب الجسم
struct BodyView: View {
    @ObservedObject var health: HealthKitManager
    @ObservedObject var settings: AppSettings
    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                header(tr("جسمك", "Your body"), "person.fill")
                GlassCard(title: tr("كل ما تقراه ساعتك عن جسمك", "Everything your watch reads about your body"),
                          icon: "applewatch",
                          footnote: tr("بعض المقاييس تسجلها الساعة تلقائيًا، وبعضها يظهر إذا أدخلته أو ربطته في تطبيق الصحة مثل الوزن وضغط الدم والماء.",
                                       "Some metrics are recorded automatically by the watch; others appear if entered or connected in the Health app, like weight, blood pressure and water.")) {
                    let withData = MetricCatalog.all.filter { (health.metricData[$0.id]?.hasData ?? false) }.count
                    BigStat(label: tr("مقاييس عندك بياناتها", "Metrics with your data"),
                            value: tr("\(withData) من \(MetricCatalog.all.count)", "\(withData) of \(MetricCatalog.all.count)"),
                            color: .purple)
                    ProgressBar(fraction: Double(withData) / Double(max(1, MetricCatalog.all.count)), color: .purple)
                }
                MetricGridCard(health: health, section: .body)
                MetricGridCard(health: health, section: .activity)
            }
            .padding(18)
        }
        .scrollContentBackground(.hidden)
        .refreshable { await health.refresh() }
    }
}

// MARK: - صفحة كل المميزات
struct FeaturesView: View {
    var body: some View {
        ZStack {
            GlassBackground()
            ScrollView {
                VStack(spacing: 18) {
                    header(tr("كل مميزات قمر", "All Qamar features"), "list.star")
                    GlassCard(title: tr("\(FeatureCatalog.count) ميزة", "\(FeatureCatalog.count) features"),
                              icon: "sparkles",
                              footnote: tr("كلها ببيانات تطبيق الصحة وساعة آبل على جهازك، وبحالة فارغة واضحة إن غابت البيانات.",
                                           "All powered by Health app and Apple Watch data on your device, with clear empty states when data is missing.")) {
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
                    VStack(spacing: 6) {
                        Text(tr("قمر • الإصدار ٢.٠.٠", "Qamar • Version 2.0.0"))
                            .font(.headline).foregroundStyle(.primary)
                        Text(tr("تم تصميمه وتطويره من قبل XPLZ", "Designed & developed by XPLZ"))
                            .font(.subheadline.bold()).foregroundStyle(.cyan)
                    }
                    .multilineTextAlignment(.center)
                }
                .padding(18)
            }
            .scrollContentBackground(.hidden)
        }
    }
}
