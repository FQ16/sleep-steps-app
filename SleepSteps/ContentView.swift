import SwiftUI
import Charts
import UserNotifications

// MARK: - إعدادات المستخدم
struct AppSettings {
    @AppStorage("stepGoal") var stepGoal: Int = 10000
    @AppStorage("sleepGoalHours") var sleepGoalHours: Double = 8
    @AppStorage("showSleep") var showSleep: Bool = true
    @AppStorage("showActivity") var showActivity: Bool = true
    @AppStorage("showWorkouts") var showWorkouts: Bool = true
    @AppStorage("useKilojoules") var useKilojoules: Bool = false
    @AppStorage("appLanguage") var appLanguage: String = "ar"
    @AppStorage("appearance") var appearance: String = "dark"
    @AppStorage("useMiles") var useMiles: Bool = false
    @AppStorage("moveGoalKcal") var moveGoalKcal: Int = 500
    @AppStorage("bedtimeReminder") var bedtimeReminder: Bool = false
    @AppStorage("bedtimeHour") var bedtimeHour: Int = 23
    @AppStorage("bedtimeMinute") var bedtimeMinute: Int = 0

    func distance(_ meters: Double) -> String {
        if useMiles { return String(format: tr("%.2f ميل", "%.2f mi"), meters / 1609.34) }
        return String(format: tr("%.2f كم", "%.2f km"), meters / 1000)
    }
    func workoutLine(_ w: WorkoutInfo) -> String {
        let speed = useMiles ? w.speedKmh * 0.621371 : w.speedKmh
        let speedUnit = useMiles ? tr("ميل/س", "mph") : tr("كم/س", "km/h")
        return tr("المدة \(Format.duration(w.duration)) • المسافة \(distance(w.distanceMeters)) • السرعة \(String(format: "%.1f", speed)) \(speedUnit) • الحرق \(energy(w.energyKcal))",
                  "Duration \(Format.duration(w.duration)) • Distance \(distance(w.distanceMeters)) • Speed \(String(format: "%.1f", speed)) \(speedUnit) • Burn \(energy(w.energyKcal))")
    }

    func energy(_ kcal: Double) -> String {
        if useKilojoules { return tr("\(Format.number(kcal * 4.184)) كيلوجول", "\(Format.number(kcal * 4.184)) kJ") }
        return tr("\(Format.number(kcal)) سعرة", "\(Format.number(kcal)) kcal")
    }
}

struct ContentView: View {
    @StateObject private var health = HealthKitManager()
    @State private var settings = AppSettings()

    var body: some View {
        ZStack {
            GlassBackground()
            if !health.isAuthorized {
                PermissionView(health: health)
            } else if health.isLoading && !health.hasAnyData {
                VStack(spacing: 16) {
                    ProgressView().tint(.cyan).scaleEffect(1.4)
                    Text(tr("جارٍ قراءة بيانات الصحة…", "Reading health data…")).font(.headline).foregroundStyle(.primary)
                }
            } else {
                TabView {
                    if settings.showSleep {
                        SleepView(health: health, settings: $settings)
                            .tabItem { Label(tr("النوم", "Sleep"), systemImage: "moon.zzz.fill") }
                    }
                    if settings.showActivity {
                        ActivityView(health: health, settings: $settings)
                            .tabItem { Label(tr("النشاط", "Activity"), systemImage: "figure.walk") }
                    }
                    SettingsView(settings: $settings, health: health)
                        .tabItem { Label(tr("الإعدادات", "Settings"), systemImage: "gearshape.fill") }
                }
                .tint(.cyan)
                .toolbarBackground(.ultraThinMaterial, for: .tabBar)
                .toolbarBackground(.visible, for: .tabBar)
            }
        }
        .environment(\.layoutDirection, isEnglishUI ? .leftToRight : .rightToLeft)
        .environment(\.locale, Locale(identifier: isEnglishUI ? "en" : "ar"))
        .preferredColorScheme(settings.appearance == "light" ? .light : (settings.appearance == "dark" ? .dark : nil))
        .id(settings.appLanguage + settings.appearance)
        .task { if health.isAvailable { await health.refresh() } }
    }
}

// MARK: - خلفية زجاجية ليلية تملأ الشاشة
struct GlassBackground: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        ZStack {
            LinearGradient(colors: scheme == .dark
                ? [Color(red: 0.03, green: 0.05, blue: 0.18),
                   Color(red: 0.16, green: 0.10, blue: 0.42),
                   Color(red: 0.02, green: 0.20, blue: 0.32)]
                : [Color(red: 0.82, green: 0.88, blue: 1.0),
                   Color(red: 0.92, green: 0.85, blue: 1.0),
                   Color(red: 0.80, green: 0.95, blue: 0.98)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Circle().fill(Color.purple.opacity(0.45)).frame(width: 340, height: 340)
                .blur(radius: 90).offset(x: -130, y: -320)
            Circle().fill(Color.cyan.opacity(0.35)).frame(width: 300, height: 300)
                .blur(radius: 90).offset(x: 150, y: 300)
            Circle().fill(Color.indigo.opacity(0.40)).frame(width: 260, height: 260)
                .blur(radius: 80).offset(x: 120, y: -80)
        }
        .ignoresSafeArea()
    }
}

// MARK: - بطاقة زجاجية
struct GlassCard<Content: View>: View {
    let title: String
    let icon: String
    var footnote: String? = nil
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(title, systemImage: icon)
                .font(.title3.bold()).foregroundStyle(.primary)
            content
            if let footnote {
                Text(footnote).font(.footnote).foregroundStyle(.primary.opacity(0.70))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 26))
        .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 26))
        .overlay(RoundedRectangle(cornerRadius: 26)
            .stroke(LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0.08)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1))
        .shadow(color: .black.opacity(0.25), radius: 14, y: 6)
    }
}

struct BigStat: View {
    let label: String
    let value: String
    var color: Color = .white
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.subheadline).foregroundStyle(.primary.opacity(0.75))
            Text(value).font(.system(size: 30, weight: .bold, design: .rounded))
                .foregroundStyle(color).minimumScaleFactor(0.6).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ProgressBar: View {
    let fraction: Double
    var color: Color = .cyan
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.18))
                Capsule().fill(LinearGradient(colors: [color, color.opacity(0.55)],
                                              startPoint: .leading, endPoint: .trailing))
                    .frame(width: geo.size.width * min(1, max(0, fraction)))
            }
        }
        .frame(height: 12)
    }
}

struct ScoreRing: View {
    let score: Int
    var body: some View {
        ZStack {
            Circle().stroke(Color.primary.opacity(0.15), lineWidth: 16)
            Circle().trim(from: 0, to: Double(score) / 100)
                .stroke(LinearGradient(colors: [.indigo, .cyan], startPoint: .top, endPoint: .bottom),
                        style: StrokeStyle(lineWidth: 16, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text("\(score)").font(.system(size: 52, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
                Text(tr("من ١٠٠", "of 100")).font(.caption).foregroundStyle(.primary.opacity(0.7))
            }
        }
        .frame(width: 170, height: 170)
        .frame(maxWidth: .infinity)
    }
}

struct ActivityRings: View {
    let move: Double; let exercise: Double; let stand: Double
    var body: some View {
        ZStack {
            ring(move, .red, 170)
            ring(exercise, .green, 128)
            ring(stand, .cyan, 86)
        }
        .frame(maxWidth: .infinity)
    }
    private func ring(_ fraction: Double, _ color: Color, _ size: CGFloat) -> some View {
        ZStack {
            Circle().stroke(color.opacity(0.20), lineWidth: 17)
            Circle().trim(from: 0, to: min(1, max(0, fraction)))
                .stroke(color.gradient, style: StrokeStyle(lineWidth: 17, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: size, height: size)
    }
}

struct PermissionView: View {
    @ObservedObject var health: HealthKitManager
    var body: some View {
        VStack(spacing: 22) {
            Image(systemName: "moon.stars.fill")
                .font(.system(size: 72)).foregroundStyle(.yellow)
                .shadow(color: .yellow.opacity(0.5), radius: 18)
            Text(tr("نومك وخطواتك", "Sleep & Steps")).font(.system(size: 38, weight: .bold)).foregroundStyle(.primary)
            Text(tr("يقرأ التطبيق بيانات النوم والخطوات والسعرات من تطبيق الصحة وساعة آبل، قراءة فقط، ولا يرسل أي بيانات خارج جهازك.", "The app reads sleep, steps and calories from the Health app and Apple Watch, read-only, and sends nothing off your device."))
                .font(.body).multilineTextAlignment(.center)
                .foregroundStyle(.primary.opacity(0.90)).padding(.horizontal)
            if !health.isAvailable {
                Text(tr("HealthKit غير متاح على هذا الجهاز.", "HealthKit is not available on this device.")).foregroundStyle(.orange).bold()
            } else if health.authorizationDenied {
                Text(tr("لم يتم منح الصلاحية. فعّلها من الإعدادات ← الخصوصية والأمان ← الصحة ← نومك وخطواتك، وفعّل كل الخيارات.", "Permission was not granted. Enable it in Settings → Privacy & Security → Health → Sleep & Steps, and turn on all options."))
                    .multilineTextAlignment(.center).foregroundStyle(.orange).padding(.horizontal)
            }
            Button {
                Task { await health.requestAuthorization() }
            } label: {
                Text(tr("السماح بقراءة بيانات الصحة", "Allow reading health data")).font(.headline).frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent).tint(.indigo).controlSize(.large)
        }
        .padding(24)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 30))
        .overlay(RoundedRectangle(cornerRadius: 30).stroke(.white.opacity(0.30), lineWidth: 1))
        .padding(20)
    }
}

struct EmptyState: View {
    let message: String
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "applewatch").font(.system(size: 44)).foregroundStyle(.primary.opacity(0.6))
            Text(message).font(.body).multilineTextAlignment(.center)
                .foregroundStyle(.primary.opacity(0.88))
        }
        .frame(maxWidth: .infinity).padding(.vertical, 26)
    }
}

// MARK: - النوم
struct SleepView: View {
    @ObservedObject var health: HealthKitManager
    @Binding var settings: AppSettings

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                header(tr("نوم الليلة الماضية", "Last night's sleep"), "moon.zzz.fill")
                if let night = health.lastNight {
                    let goalSeconds = settings.sleepGoalHours * 3600
                    GlassCard(title: tr("درجة نومك", "Your sleep score"), icon: "star.circle.fill",
                              footnote: tr("درجة تقديرية من مدة نومك وكفاءته ونسبة النوم العميق والأحلام، ليست تشخيصًا طبيًا.", "An estimate from sleep duration, efficiency, and deep/REM share. Not a medical diagnosis.")) {
                        let score = Insights.sleepScore(night, goalHours: settings.sleepGoalHours)
                        ScoreRing(score: score)
                        Text(Insights.scoreLabel(score)).font(.title2.bold())
                            .foregroundStyle(.primary).frame(maxWidth: .infinity)
                        let debt = Insights.sleepDebt(nights: health.weeklySleep, goalHours: settings.sleepGoalHours)
                        HStack(spacing: 14) {
                            BigStat(label: tr("دين النوم (٧ ليالٍ)", "Sleep debt (7 nights)"),
                                    value: debt > 0 ? Format.duration(debt) : tr("لا دين 🎉", "No debt 🎉"),
                                    color: debt > 0 ? .orange : .green)
                            if let cons = Insights.bedtimeConsistencyMinutes(nights: health.weeklySleep) {
                                BigStat(label: tr("ثبات موعد النوم", "Bedtime consistency"),
                                        value: tr("±\(Int(cons.rounded())) د", "±\(Int(cons.rounded())) min"), color: .purple)
                            }
                        }
                        if !health.previousWeekSleep.isEmpty {
                            let cur = health.weeklySleep.reduce(0) { $0 + $1.totalAsleep } / Double(max(1, health.weeklySleep.count))
                            let prev = health.previousWeekSleep.reduce(0) { $0 + $1.totalAsleep } / Double(health.previousWeekSleep.count)
                            Text(tr("متوسط نومك هذا الأسبوع \(Format.duration(cur)) مقابل \(Format.duration(prev)) الأسبوع الماضي",
                                    "This week you average \(Format.duration(cur)) vs \(Format.duration(prev)) last week"))
                                .font(.subheadline.bold()).foregroundStyle(.primary)
                        }
                    }
                    GlassCard(title: tr("حيويات الليل", "Overnight vitals"), icon: "heart.fill",
                              footnote: tr("أحدث قراءات من ساعة آبل خلال آخر ٧ أيام. إذا ظهرت شرطة فالبيانات غير متاحة أو الصلاحية غير مفعّلة.", "Latest Apple Watch readings from the last 7 days. A dash means unavailable or permission is off.")) {
                        HStack(spacing: 14) {
                            BigStat(label: tr("نبض الراحة", "Resting heart rate"),
                                    value: health.restingHeartRate.map { "\(Int($0.rounded())) " + tr("ن/د", "bpm") } ?? "—", color: .red)
                            BigStat(label: tr("تقلب النبض HRV", "HRV (SDNN)"),
                                    value: health.hrvSDNN.map { "\(Int($0.rounded())) " + tr("مللي ثانية", "ms") } ?? "—", color: .pink)
                        }
                        HStack(spacing: 14) {
                            BigStat(label: tr("أكسجين الدم", "Blood oxygen"),
                                    value: health.bloodOxygen.map { "\(Int($0.rounded()))٪" } ?? "—", color: .cyan)
                            BigStat(label: tr("معدل التنفس", "Respiratory rate"),
                                    value: health.respiratoryRate.map { String(format: "%.1f ", $0) + tr("نفس/د", "breaths/min") } ?? "—", color: .teal)
                        }
                    }
                    GlassCard(title: tr("ملخص النوم", "Sleep summary"), icon: "bed.double.fill",
                              footnote: tr("هدفك \(Format.number(settings.sleepGoalHours)) ساعات. الكفاءة هي نسبة وقت النوم الفعلي من كل وقتك في السرير، وكل ما قربت من ١٠٠٪ كان نومك أعمق وأقل تقطعًا.", "Your goal is \(Format.number(settings.sleepGoalHours)) hours. Efficiency is actual sleep as a share of time in bed; closer to 100% means deeper, less broken sleep.")) {
                        BigStat(label: tr("مدة النوم الكلية", "Total sleep"), value: Format.duration(night.totalAsleep), color: .cyan)
                        ProgressBar(fraction: night.totalAsleep / goalSeconds, color: .cyan)
                        Text(tr("حققت \(percent(night.totalAsleep / goalSeconds)) من هدف النوم", "You reached \(percent(night.totalAsleep / goalSeconds)) of your sleep goal"))
                            .font(.subheadline.bold()).foregroundStyle(.primary)
                        HStack(spacing: 14) {
                            BigStat(label: tr("الكفاءة", "Efficiency"), value: percent(night.efficiency), color: .green)
                            BigStat(label: tr("في السرير", "In bed"), value: Format.duration(night.timeInBed))
                        }
                        HStack(spacing: 14) {
                            BigStat(label: tr("وقت النوم", "Bedtime"), value: time(night.bedtime), color: .indigo)
                            BigStat(label: tr("وقت الاستيقاظ", "Wake time"), value: time(night.wakeTime), color: .orange)
                        }
                    }
                    GlassCard(title: tr("مراحل النوم ونسبها", "Sleep stages and percentages"), icon: "chart.bar.fill",
                              footnote: tr("النوم العميق يرمم الجسم، والأساسي هو أغلب نومك، والأحلام (REM) مهم للذاكرة والمزاج، واليقظة القصيرة بين المراحل طبيعية.", "Deep sleep restores the body, core is most of your sleep, REM matters for memory and mood, and brief awakenings between stages are normal.")) {
                        stageRow(tr("عميق", "Deep"), night.deep, night.totalAsleep, .indigo)
                        stageRow(tr("أساسي", "Core"), night.core, night.totalAsleep, .blue)
                        stageRow(tr("أحلام (REM)", "REM (dreams)"), night.rem, night.totalAsleep, .purple)
                        stageRow(tr("يقظة أثناء الليل", "Awake during night"), night.awake, night.timeInBed, .orange)
                    }
                    if !health.lastNightSegments.isEmpty {
                        GlassCard(title: tr("خط زمني لليلة", "Night timeline"), icon: "clock.fill",
                                  footnote: tr("كل شريط يوضح متى كنت في كل مرحلة من أول الليل إلى الاستيقاظ.", "Each bar shows when you were in each stage, from bedtime to waking.")) {
                            Chart(health.lastNightSegments) { seg in
                                RectangleMark(
                                    xStart: .value(tr("البداية", "Start"), seg.start),
                                    xEnd: .value(tr("النهاية", "End"), seg.end),
                                    y: .value(tr("المرحلة", "Stage"), seg.stage.arabicName))
                                .foregroundStyle(color(seg.stage))
                                .cornerRadius(3)
                            }
                            .chartYAxis { AxisMarks(position: .leading) }
                            .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) }
                            .frame(height: 190)
                        }
                    }
                } else {
                    GlassCard(title: tr("لا توجد بيانات نوم", "No sleep data"), icon: "moon.slash") {
                        EmptyState(message: tr("البس ساعة آبل أثناء النوم وتأكد أن «تتبع النوم» مفعّل في تطبيق Watch، واشحن الساعة قبل النوم.", "Wear your Apple Watch while sleeping, make sure Sleep Tracking is on in the Watch app, and charge it before bed."))
                    }
                }
                if health.weeklySleep.count > 1 {
                    GlassCard(title: tr("نوم الأسبوع", "Weekly sleep"), icon: "calendar",
                              footnote: tr("ساعات النوم كل ليلة في آخر ٧ ليالٍ. الخط المستهدف هو هدف النوم من الإعدادات.", "Sleep hours for the last 7 nights. The dashed line is your sleep goal from Settings.")) {
                        Chart {
                            ForEach(health.weeklySleep, id: \.nightDate) { night in
                                BarMark(x: .value(tr("اليوم", "Day"), night.nightDate, unit: .day),
                                        y: .value(tr("ساعات", "Hours"), night.totalAsleep / 3600))
                                .foregroundStyle(.cyan.gradient).cornerRadius(6)
                            }
                            RuleMark(y: .value(tr("الهدف", "Goal"), settings.sleepGoalHours))
                                .foregroundStyle(.yellow).lineStyle(StrokeStyle(lineWidth: 2, dash: [6, 4]))
                        }
                        .frame(height: 200)
                        let avg = health.weeklySleep.reduce(0) { $0 + $1.totalAsleep } / Double(health.weeklySleep.count)
                        Text(tr("متوسط نومك: \(Format.duration(avg)) في الليلة", "Your average sleep: \(Format.duration(avg)) per night"))
                            .font(.headline).foregroundStyle(.primary)
                    }
                }
            }
            .padding(18)
        }
        .scrollContentBackground(.hidden)
        .refreshable { await health.refresh() }
    }

    private func stageRow(_ name: String, _ seconds: TimeInterval, _ total: TimeInterval, _ color: Color) -> some View {
        VStack(spacing: 6) {
            HStack {
                Circle().fill(color).frame(width: 12, height: 12)
                Text(name).font(.headline).foregroundStyle(.primary)
                Spacer()
                Text("\(Format.duration(seconds)) • \(percent(total > 0 ? seconds / total : 0))")
                    .font(.headline).foregroundStyle(.primary.opacity(0.92))
            }
            ProgressBar(fraction: total > 0 ? seconds / total : 0, color: color)
        }
    }
    private func time(_ date: Date?) -> String {
        guard let date else { return "—" }
        return date.formatted(date: .omitted, time: .shortened)
    }
    private func color(_ stage: SleepStageKind) -> Color {
        switch stage {
        case .deep: return .indigo
        case .core: return .blue
        case .rem: return .purple
        case .awake: return .orange
        case .unspecified: return .gray
        }
    }
}

func header(_ title: String, _ icon: String) -> some View {
    HStack(spacing: 10) {
        Image(systemName: icon).font(.title).foregroundStyle(.cyan)
        Text(title).font(.system(size: 32, weight: .bold)).foregroundStyle(.primary)
        Spacer()
    }
}

func percent(_ fraction: Double) -> String {
    tr("\(Int((fraction * 100).rounded()))٪", "\(Int((fraction * 100).rounded()))%")
}

// MARK: - النشاط
struct ActivityView: View {
    @ObservedObject var health: HealthKitManager
    @Binding var settings: AppSettings

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                header(tr("نشاط اليوم", "Today's activity"), "figure.walk")
                GlassCard(title: tr("حلقات النشاط", "Activity rings"), icon: "circle.circle.fill",
                          footnote: tr("الحركة مقابل هدف السعرات النشطة، والتمرين مقابل ٣٠ دقيقة، والوقوف مقابل ١٢ ساعة.", "Move vs your active-calorie goal, exercise vs 30 minutes, stand vs 12 hours.")) {
                    ActivityRings(move: health.activeEnergyToday / Double(max(1, settings.moveGoalKcal)),
                                  exercise: health.exerciseMinutesToday / 30,
                                  stand: health.standHoursToday / 12)
                    HStack(spacing: 14) {
                        BigStat(label: tr("حركة", "Move"), value: settings.energy(health.activeEnergyToday), color: .red)
                        BigStat(label: tr("تمرين", "Exercise"), value: tr("\(Int(health.exerciseMinutesToday.rounded())) د", "\(Int(health.exerciseMinutesToday.rounded())) min"), color: .green)
                        BigStat(label: tr("وقوف", "Stand"), value: tr("\(Int(health.standHoursToday.rounded())) س", "\(Int(health.standHoursToday.rounded())) h"), color: .cyan)
                    }
                    let streak = Insights.stepStreak(days: health.weeklySteps, goal: settings.stepGoal)
                    Text(tr("سلسلة تحقيق هدف الخطوات: \(streak) يوم متتالٍ 🔥", "Step-goal streak: \(streak) days in a row 🔥"))
                        .font(.headline).foregroundStyle(.primary)
                    if !health.previousWeekSteps.isEmpty {
                        let cur = health.weeklySteps.reduce(0) { $0 + $1.value }
                        let prev = health.previousWeekSteps.reduce(0) { $0 + $1.value }
                        let diff = prev > 0 ? Int(((cur - prev) / prev * 100).rounded()) : 0
                        Text(tr("خطوات هذا الأسبوع \(Format.number(cur)) مقابل \(Format.number(prev)) الأسبوع الماضي (\(diff >= 0 ? "+" : "")\(diff)٪)",
                                "This week \(Format.number(cur)) steps vs \(Format.number(prev)) last week (\(diff >= 0 ? "+" : "")\(diff)%)"))
                            .font(.subheadline.bold()).foregroundStyle(.primary)
                    }
                }
                GlassCard(title: tr("رؤى من بياناتك", "Insights from your data"), icon: "lightbulb.fill") {
                    ForEach(insightLines(), id: \.self) { line in
                        Label(line, systemImage: "sparkles").foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                GlassCard(title: tr("خطوات اليوم وهدفك", "Today's steps and goal"), icon: "shoeprints.fill",
                          footnote: tr("هدفك اليومي \(Format.number(Double(settings.stepGoal))) خطوة، تقدر تغيّره من الإعدادات.", "Your daily goal is \(Format.number(Double(settings.stepGoal))) steps. Change it in Settings.")) {
                    BigStat(label: tr("الخطوات حتى الآن", "Steps so far"), value: Format.number(health.stepsToday), color: .green)
                    ProgressBar(fraction: health.stepsToday / Double(max(1, settings.stepGoal)), color: .green)
                    Text(tr("حققت \(percent(health.stepsToday / Double(max(1, settings.stepGoal)))) من هدفك", "You reached \(percent(health.stepsToday / Double(max(1, settings.stepGoal)))) of your goal"))
                        .font(.subheadline.bold()).foregroundStyle(.primary)
                    HStack(spacing: 14) {
                        BigStat(label: tr("المسافة", "Distance"), value: settings.distance(health.distanceTodayMeters), color: .cyan)
                        BigStat(label: tr("طوابق درج", "Flights climbed"), value: Format.number(health.flightsToday), color: .orange)
                    }
                    if health.stepsToday == 0 {
                        Text(tr("لا توجد خطوات مسجلة اليوم بعد. تحرّك بساعتك أو جوالك وستظهر هنا.", "No steps recorded today yet. Move with your watch or phone and they will appear here."))
                            .foregroundStyle(.orange)
                    }
                }
                GlassCard(title: tr("السعرات المحروقة", "Calories burned"), icon: "flame.fill",
                          footnote: tr("النشطة هي حرق حركتك وتمارينك، والراحة هي حرق جسمك الأساسي وهو ساكن، والمجموع هو كل حرقك اليوم.", "Active is burn from movement and workouts, resting is your body baseline burn, and total is all of today's burn.")) {
                    BigStat(label: tr("المجموع الكلي", "Total"), value: settings.energy(health.activeEnergyToday + health.basalEnergyToday), color: .red)
                    HStack(spacing: 14) {
                        BigStat(label: tr("سعرات نشطة", "Active calories"), value: settings.energy(health.activeEnergyToday), color: .orange)
                        BigStat(label: tr("سعرات راحة", "Resting calories"), value: settings.energy(health.basalEnergyToday), color: .yellow)
                    }
                }
                GlassCard(title: tr("كيف جاءت خطواتك؟", "How did your steps happen?"), icon: "chart.pie.fill",
                          footnote: tr("تصنيف تقريبي: خطوات الركض من مسافة تمارين الركض، والدرج من عدد الطوابق × ١٦ درجة تقريبًا، والباقي مشي عادي.", "Approximate split: running steps from running workout distance, stairs from flights × about 16 steps, the rest is normal walking.")) {
                    if health.breakdown.totalSteps > 0 {
                        Chart {
                            SectorMark(angle: .value(tr("مشي", "Walking"), health.breakdown.walkingSteps), innerRadius: .ratio(0.55))
                                .foregroundStyle(.green)
                            SectorMark(angle: .value(tr("ركض", "Running"), health.breakdown.runningSteps), innerRadius: .ratio(0.55))
                                .foregroundStyle(.red)
                            SectorMark(angle: .value(tr("درج", "Stairs"), health.breakdown.stairSteps), innerRadius: .ratio(0.55))
                                .foregroundStyle(.orange)
                        }
                        .frame(height: 210)
                    }
                    legend(tr("مشي عادي", "Normal walking"), health.breakdown.walkingSteps, .green)
                    legend(tr("ركض", "Running"), health.breakdown.runningSteps, .red)
                    legend(tr("صعود درج", "Stair climbing"), health.breakdown.stairSteps, .orange)
                }
                if health.weeklySteps.count > 1 {
                    GlassCard(title: tr("خطوات الأسبوع", "Weekly steps"), icon: "calendar",
                              footnote: tr("خطواتك كل يوم في آخر ٧ أيام، والخط الأصفر هو هدفك اليومي.", "Your steps each day for the last 7 days. The yellow line is your daily goal.")) {
                        Chart {
                            ForEach(health.weeklySteps) { day in
                                BarMark(x: .value(tr("اليوم", "Day"), day.date, unit: .day),
                                        y: .value(tr("خطوات", "Steps"), day.value))
                                .foregroundStyle(.green.gradient).cornerRadius(6)
                            }
                            RuleMark(y: .value(tr("الهدف", "Goal"), Double(settings.stepGoal)))
                                .foregroundStyle(.yellow).lineStyle(StrokeStyle(lineWidth: 2, dash: [6, 4]))
                        }
                        .frame(height: 200)
                        let avg = health.weeklySteps.reduce(0) { $0 + $1.value } / Double(health.weeklySteps.count)
                        Text(tr("متوسط خطواتك: \(Format.number(avg)) خطوة في اليوم", "Your average: \(Format.number(avg)) steps per day"))
                            .font(.headline).foregroundStyle(.primary)
                    }
                }
                if settings.showWorkouts {
                    GlassCard(title: tr("تمارين اليوم", "Today's workouts"), icon: "figure.run",
                              footnote: tr("التمارين المسجلة من ساعة آبل اليوم مع مدتها ومسافتها وسرعتها وحرقها.", "Workouts recorded by Apple Watch today, with duration, distance, speed and burn.")) {
                        if health.workoutsToday.isEmpty {
                            Text(tr("لا توجد تمارين مسجلة اليوم.", "No workouts recorded today.")).foregroundStyle(.primary.opacity(0.85))
                        } else {
                            ForEach(health.workoutsToday) { w in
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(w.name).font(.headline).foregroundStyle(.primary)
                                        Spacer()
                                        Text(w.start.formatted(date: .omitted, time: .shortened))
                                            .foregroundStyle(.primary.opacity(0.75))
                                    }
                                    Text(settings.workoutLine(w))
                                        .font(.subheadline).foregroundStyle(.primary.opacity(0.90))
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    }
                }
            }
            .padding(18)
        }
        .scrollContentBackground(.hidden)
        .refreshable { await health.refresh() }
    }

    private func insightLines() -> [String] {
        var lines: [String] = []
        if let night = health.lastNight {
            let score = Insights.sleepScore(night, goalHours: settings.sleepGoalHours)
            lines.append(tr("درجة نومك الليلة الماضية \(score) من ١٠٠ (\(Insights.scoreLabel(score))).",
                            "Last night's sleep score was \(score) of 100 (\(Insights.scoreLabel(score)))."))
            let debt = Insights.sleepDebt(nights: health.weeklySleep, goalHours: settings.sleepGoalHours)
            if debt > 3600 {
                lines.append(tr("عندك دين نوم \(Format.duration(debt)) آخر أسبوع، جرّب تنام أبكر الليلة.",
                                "You carry \(Format.duration(debt)) of sleep debt this week; try an earlier bedtime tonight."))
            }
        }
        let remaining = max(0, settings.stepGoal - Int(health.stepsToday))
        if remaining > 0 {
            lines.append(tr("باقي لك \(Format.number(Double(remaining))) خطوة على هدف اليوم، مشي قصير يقرّبك.",
                            "\(Format.number(Double(remaining))) steps left to today's goal; a short walk gets you closer."))
        } else {
            lines.append(tr("حققت هدف خطواتك اليوم، أحسنت 🎉", "You hit today's step goal. Well done 🎉"))
        }
        if health.exerciseMinutesToday < 30 {
            lines.append(tr("دقائق تمرينك \(Int(health.exerciseMinutesToday.rounded())) من ٣٠، أي حركة سريعة تنحسب.",
                            "Exercise minutes: \(Int(health.exerciseMinutesToday.rounded())) of 30. Any brisk movement counts."))
        }
        return lines
    }
    private func legend(_ name: String, _ steps: Int, _ color: Color) -> some View {
        let total = max(1, health.breakdown.totalSteps)
        return VStack(spacing: 6) {
            HStack {
                Circle().fill(color).frame(width: 12, height: 12)
                Text(name).font(.headline).foregroundStyle(.primary)
                Spacer()
                Text(tr("\(Format.number(Double(steps))) خطوة • \(percent(Double(steps) / Double(total)))", "\(Format.number(Double(steps))) steps • \(percent(Double(steps) / Double(total)))"))
                    .font(.headline).foregroundStyle(.primary.opacity(0.92))
            }
            ProgressBar(fraction: Double(steps) / Double(total), color: color)
        }
    }
}

// MARK: - الإعدادات
struct SettingsView: View {
    @Binding var settings: AppSettings
    @ObservedObject var health: HealthKitManager
    @Environment(\.openURL) private var openURL

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                header(tr("الإعدادات", "Settings"), "gearshape.fill")
                GlassCard(title: tr("الأهداف اليومية", "Daily goals"), icon: "target",
                          footnote: tr("الأهداف تظهر كأشرطة تقدم وخطوط في رسوم الأسبوع.", "Goals appear as progress bars and lines in the weekly charts.")) {
                    Stepper(value: $settings.stepGoal, in: 1000...30000, step: 500) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(tr("هدف الخطوات", "Step goal")).foregroundStyle(.primary)
                            Text(tr("\(Format.number(Double(settings.stepGoal))) خطوة", "\(Format.number(Double(settings.stepGoal))) steps"))
                                .font(.title3.bold()).foregroundStyle(.green)
                        }
                    }
                    .tint(.green)
                    Stepper(value: $settings.sleepGoalHours, in: 5...12, step: 0.5) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(tr("هدف النوم", "Sleep goal")).foregroundStyle(.primary)
                            Text(tr("\(Format.number(settings.sleepGoalHours)) ساعات", "\(Format.number(settings.sleepGoalHours)) hours"))
                                .font(.title3.bold()).foregroundStyle(.cyan)
                        }
                    }
                    .tint(.cyan)
                    Stepper(value: $settings.moveGoalKcal, in: 100...2000, step: 50) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(tr("هدف الحركة (سعرات نشطة)", "Move goal (active kcal)")).foregroundStyle(.primary)
                            Text(settings.energy(Double(settings.moveGoalKcal)))
                                .font(.title3.bold()).foregroundStyle(.red)
                        }
                    }
                    .tint(.red)
                }
                GlassCard(title: tr("الأقسام الظاهرة", "Visible sections"), icon: "rectangle.3.group.fill",
                          footnote: tr("أخفِ أي قسم ما تحتاجه، ويبقى تبويب الإعدادات ظاهرًا دائمًا.", "Hide any section you do not need. Settings always stays visible.")) {
                    Toggle(tr("قسم النوم", "Sleep section"), isOn: $settings.showSleep).tint(.indigo)
                    Toggle(tr("قسم النشاط", "Activity section"), isOn: $settings.showActivity).tint(.green)
                    Toggle(tr("تمارين اليوم", "Today's workouts"), isOn: $settings.showWorkouts).tint(.orange)
                }
                .foregroundStyle(.primary)
                GlassCard(title: tr("اللغة والمظهر", "Language & appearance"), icon: "globe",
                          footnote: tr("تتغير اللغة واتجاه الواجهة فورًا ويُحفظ اختيارك.", "Language and layout direction change instantly and your choice is saved.")) {
                    Picker(tr("لغة التطبيق", "App language"), selection: $settings.appLanguage) {
                        Text(tr("العربية", "Arabic")).tag("ar")
                        Text("English").tag("en")
                        Text(tr("حسب النظام", "System")).tag("system")
                    }
                    .pickerStyle(.segmented)
                    Picker(tr("المظهر", "Appearance"), selection: $settings.appearance) {
                        Text(tr("داكن", "Dark")).tag("dark")
                        Text(tr("فاتح", "Light")).tag("light")
                        Text(tr("حسب النظام", "System")).tag("system")
                    }
                    .pickerStyle(.segmented)
                    Picker(tr("وحدة المسافة", "Distance unit"), selection: $settings.useMiles) {
                        Text(tr("كيلومتر", "Kilometers")).tag(false)
                        Text(tr("ميل", "Miles")).tag(true)
                    }
                    .pickerStyle(.segmented)
                }
                GlassCard(title: tr("وحدة السعرات", "Calorie unit"), icon: "flame.fill") {
                    Picker(tr("الوحدة", "Unit"), selection: $settings.useKilojoules) {
                        Text(tr("سعرة حرارية", "Calories (kcal)")).tag(false)
                        Text(tr("كيلوجول", "Kilojoules")).tag(true)
                    }
                    .pickerStyle(.segmented)
                }
                GlassCard(title: tr("تنبيه وقت النوم", "Bedtime reminder"), icon: "bell.fill",
                          footnote: tr("تنبيه يومي يذكّرك تستعد للنوم وتلبس الساعة وتشحنها قبلها.", "A daily reminder to wind down, wear your watch, and charge it beforehand.")) {
                    Toggle(tr("تفعيل التنبيه اليومي", "Enable daily reminder"), isOn: $settings.bedtimeReminder)
                        .tint(.indigo).foregroundStyle(.primary)
                        .onChange(of: settings.bedtimeReminder) { _, on in
                            BedtimeReminder.schedule(enabled: on, hour: settings.bedtimeHour, minute: settings.bedtimeMinute)
                        }
                    DatePicker(tr("وقت التنبيه", "Reminder time"),
                               selection: Binding(
                                   get: { Calendar.current.date(bySettingHour: settings.bedtimeHour, minute: settings.bedtimeMinute, second: 0, of: Date()) ?? Date() },
                                   set: { d in
                                       let c = Calendar.current.dateComponents([.hour, .minute], from: d)
                                       settings.bedtimeHour = c.hour ?? 23
                                       settings.bedtimeMinute = c.minute ?? 0
                                       BedtimeReminder.schedule(enabled: settings.bedtimeReminder, hour: settings.bedtimeHour, minute: settings.bedtimeMinute)
                                   }),
                               displayedComponents: .hourAndMinute)
                    .foregroundStyle(.primary)
                }
                GlassCard(title: tr("صلاحيات الصحة", "Health permissions"), icon: "heart.fill",
                          footnote: tr("لازم كل الخيارات مفعّلة (النوم، الخطوات، السعرات، الطوابق، المسافة، التمارين) عشان تظهر كل البيانات.", "All options must be on (sleep, steps, calories, flights, distance, workouts) for all data to appear.")) {
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            openURL(url)
                        }
                    } label: {
                        Label(tr("فتح إعدادات التطبيق وصلاحيات الصحة", "Open app settings and health permissions"), systemImage: "arrow.up.forward.app.fill")
                            .font(.headline).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent).tint(.pink).controlSize(.large)
                    Button {
                        Task { await health.refresh() }
                    } label: {
                        Label(tr("تحديث البيانات الآن", "Refresh data now"), systemImage: "arrow.clockwise")
                            .font(.headline).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered).tint(.primary).controlSize(.large)
                }
                Text(tr("نومك وخطواتك • الإصدار ١.٠.١\nالبيانات تُقرأ من تطبيق الصحة على جهازك فقط.", "Sleep & Steps • Version 1.0.1\nData is read from the Health app on your device only."))
                    .font(.footnote).multilineTextAlignment(.center)
                    .foregroundStyle(.primary.opacity(0.65))
            }
            .padding(18)
        }
        .scrollContentBackground(.hidden)
    }
}


enum BedtimeReminder {
    static func schedule(enabled: Bool, hour: Int, minute: Int) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: ["bedtime"])
        guard enabled else { return }
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = tr("وقت الاستعداد للنوم 🌙", "Time to wind down 🌙")
            content.body = tr("البس ساعتك وتأكد من شحنها عشان يتسجل نومك الليلة.",
                              "Wear your watch and check its charge so tonight's sleep is recorded.")
            content.sound = .default
            var comps = DateComponents(); comps.hour = hour; comps.minute = minute
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
            center.add(UNNotificationRequest(identifier: "bedtime", content: content, trigger: trigger))
        }
    }
}
