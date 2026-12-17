import SwiftUI
import Charts

// MARK: - إعدادات المستخدم
struct AppSettings {
    @AppStorage("stepGoal") var stepGoal: Int = 10000
    @AppStorage("sleepGoalHours") var sleepGoalHours: Double = 8
    @AppStorage("showSleep") var showSleep: Bool = true
    @AppStorage("showActivity") var showActivity: Bool = true
    @AppStorage("showWorkouts") var showWorkouts: Bool = true
    @AppStorage("useKilojoules") var useKilojoules: Bool = false

    func energy(_ kcal: Double) -> String {
        if useKilojoules { return "\(Format.number(kcal * 4.184)) كيلوجول" }
        return "\(Format.number(kcal)) سعرة"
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
                    ProgressView().tint(.white).scaleEffect(1.4)
                    Text("جارٍ قراءة بيانات الصحة…").font(.headline).foregroundStyle(.white)
                }
            } else {
                TabView {
                    if settings.showSleep {
                        SleepView(health: health, settings: $settings)
                            .tabItem { Label("النوم", systemImage: "moon.zzz.fill") }
                    }
                    if settings.showActivity {
                        ActivityView(health: health, settings: $settings)
                            .tabItem { Label("النشاط", systemImage: "figure.walk") }
                    }
                    SettingsView(settings: $settings, health: health)
                        .tabItem { Label("الإعدادات", systemImage: "gearshape.fill") }
                }
                .tint(.cyan)
                .toolbarBackground(.ultraThinMaterial, for: .tabBar)
                .toolbarBackground(.visible, for: .tabBar)
            }
        }
        .task { if health.isAvailable { await health.refresh() } }
    }
}

// MARK: - خلفية زجاجية ليلية تملأ الشاشة
struct GlassBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.03, green: 0.05, blue: 0.18),
                                    Color(red: 0.16, green: 0.10, blue: 0.42),
                                    Color(red: 0.02, green: 0.20, blue: 0.32)],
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
                .font(.title3.bold()).foregroundStyle(.white)
            content
            if let footnote {
                Text(footnote).font(.footnote).foregroundStyle(.white.opacity(0.70))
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
            Text(label).font(.subheadline).foregroundStyle(.white.opacity(0.75))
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

struct PermissionView: View {
    @ObservedObject var health: HealthKitManager
    var body: some View {
        VStack(spacing: 22) {
            Image(systemName: "moon.stars.fill")
                .font(.system(size: 72)).foregroundStyle(.yellow)
                .shadow(color: .yellow.opacity(0.5), radius: 18)
            Text("نومك وخطواتك").font(.system(size: 38, weight: .bold)).foregroundStyle(.white)
            Text("يقرأ التطبيق بيانات النوم والخطوات والسعرات من تطبيق الصحة وساعة آبل، قراءة فقط، ولا يرسل أي بيانات خارج جهازك.")
                .font(.body).multilineTextAlignment(.center)
                .foregroundStyle(.white.opacity(0.90)).padding(.horizontal)
            if !health.isAvailable {
                Text("HealthKit غير متاح على هذا الجهاز.").foregroundStyle(.orange).bold()
            } else if health.authorizationDenied {
                Text("لم يتم منح الصلاحية. فعّلها من الإعدادات ← الخصوصية والأمان ← الصحة ← نومك وخطواتك، وفعّل كل الخيارات.")
                    .multilineTextAlignment(.center).foregroundStyle(.orange).padding(.horizontal)
            }
            Button {
                Task { await health.requestAuthorization() }
            } label: {
                Text("السماح بقراءة بيانات الصحة").font(.headline).frame(maxWidth: .infinity)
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
            Image(systemName: "applewatch").font(.system(size: 44)).foregroundStyle(.white.opacity(0.6))
            Text(message).font(.body).multilineTextAlignment(.center)
                .foregroundStyle(.white.opacity(0.88))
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
                header("نوم الليلة الماضية", "moon.zzz.fill")
                if let night = health.lastNight {
                    let goalSeconds = settings.sleepGoalHours * 3600
                    GlassCard(title: "ملخص النوم", icon: "bed.double.fill",
                              footnote: "هدفك \(Format.number(settings.sleepGoalHours)) ساعات. الكفاءة هي نسبة وقت النوم الفعلي من كل وقتك في السرير، وكل ما قربت من ١٠٠٪ كان نومك أعمق وأقل تقطعًا.") {
                        BigStat(label: "مدة النوم الكلية", value: Format.duration(night.totalAsleep), color: .cyan)
                        ProgressBar(fraction: night.totalAsleep / goalSeconds, color: .cyan)
                        Text("حققت \(percent(night.totalAsleep / goalSeconds)) من هدف النوم")
                            .font(.subheadline.bold()).foregroundStyle(.white)
                        HStack(spacing: 14) {
                            BigStat(label: "الكفاءة", value: percent(night.efficiency), color: .green)
                            BigStat(label: "في السرير", value: Format.duration(night.timeInBed))
                        }
                        HStack(spacing: 14) {
                            BigStat(label: "وقت النوم", value: time(night.bedtime), color: .indigo)
                            BigStat(label: "وقت الاستيقاظ", value: time(night.wakeTime), color: .orange)
                        }
                    }
                    GlassCard(title: "مراحل النوم ونسبها", icon: "chart.bar.fill",
                              footnote: "النوم العميق يرمم الجسم، والأساسي هو أغلب نومك، والأحلام (REM) مهم للذاكرة والمزاج، واليقظة القصيرة بين المراحل طبيعية.") {
                        stageRow("عميق", night.deep, night.totalAsleep, .indigo)
                        stageRow("أساسي", night.core, night.totalAsleep, .blue)
                        stageRow("أحلام (REM)", night.rem, night.totalAsleep, .purple)
                        stageRow("يقظة أثناء الليل", night.awake, night.timeInBed, .orange)
                    }
                    if !health.lastNightSegments.isEmpty {
                        GlassCard(title: "خط زمني لليلة", icon: "clock.fill",
                                  footnote: "كل شريط يوضح متى كنت في كل مرحلة من أول الليل إلى الاستيقاظ.") {
                            Chart(health.lastNightSegments) { seg in
                                RectangleMark(
                                    xStart: .value("البداية", seg.start),
                                    xEnd: .value("النهاية", seg.end),
                                    y: .value("المرحلة", seg.stage.arabicName))
                                .foregroundStyle(color(seg.stage))
                                .cornerRadius(3)
                            }
                            .chartYAxis { AxisMarks(position: .leading) }
                            .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) }
                            .frame(height: 190)
                        }
                    }
                } else {
                    GlassCard(title: "لا توجد بيانات نوم", icon: "moon.slash") {
                        EmptyState(message: "البس ساعة آبل أثناء النوم وتأكد أن «تتبع النوم» مفعّل في تطبيق Watch، واشحن الساعة قبل النوم.")
                    }
                }
                if health.weeklySleep.count > 1 {
                    GlassCard(title: "نوم الأسبوع", icon: "calendar",
                              footnote: "ساعات النوم كل ليلة في آخر ٧ ليالٍ. الخط المستهدف هو هدف النوم من الإعدادات.") {
                        Chart {
                            ForEach(health.weeklySleep, id: \.nightDate) { night in
                                BarMark(x: .value("اليوم", night.nightDate, unit: .day),
                                        y: .value("ساعات", night.totalAsleep / 3600))
                                .foregroundStyle(.cyan.gradient).cornerRadius(6)
                            }
                            RuleMark(y: .value("الهدف", settings.sleepGoalHours))
                                .foregroundStyle(.yellow).lineStyle(StrokeStyle(lineWidth: 2, dash: [6, 4]))
                        }
                        .frame(height: 200)
                        let avg = health.weeklySleep.reduce(0) { $0 + $1.totalAsleep } / Double(health.weeklySleep.count)
                        Text("متوسط نومك: \(Format.duration(avg)) في الليلة")
                            .font(.headline).foregroundStyle(.white)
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
                Text(name).font(.headline).foregroundStyle(.white)
                Spacer()
                Text("\(Format.duration(seconds)) • \(percent(total > 0 ? seconds / total : 0))")
                    .font(.headline).foregroundStyle(.white.opacity(0.92))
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
        Text(title).font(.system(size: 32, weight: .bold)).foregroundStyle(.white)
        Spacer()
    }
}

func percent(_ fraction: Double) -> String {
    "\(Int((fraction * 100).rounded()))٪"
}

// MARK: - النشاط
struct ActivityView: View {
    @ObservedObject var health: HealthKitManager
    @Binding var settings: AppSettings

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                header("نشاط اليوم", "figure.walk")
                GlassCard(title: "خطوات اليوم وهدفك", icon: "shoeprints.fill",
                          footnote: "هدفك اليومي \(Format.number(Double(settings.stepGoal))) خطوة، تقدر تغيّره من الإعدادات.") {
                    BigStat(label: "الخطوات حتى الآن", value: Format.number(health.stepsToday), color: .green)
                    ProgressBar(fraction: health.stepsToday / Double(max(1, settings.stepGoal)), color: .green)
                    Text("حققت \(percent(health.stepsToday / Double(max(1, settings.stepGoal)))) من هدفك")
                        .font(.subheadline.bold()).foregroundStyle(.white)
                    HStack(spacing: 14) {
                        BigStat(label: "المسافة", value: String(format: "%.2f كم", health.distanceTodayMeters / 1000), color: .cyan)
                        BigStat(label: "طوابق درج", value: Format.number(health.flightsToday), color: .orange)
                    }
                    if health.stepsToday == 0 {
                        Text("لا توجد خطوات مسجلة اليوم بعد. تحرّك بساعتك أو جوالك وستظهر هنا.")
                            .foregroundStyle(.orange)
                    }
                }
                GlassCard(title: "السعرات المحروقة", icon: "flame.fill",
                          footnote: "النشطة هي حرق حركتك وتمارينك، والراحة هي حرق جسمك الأساسي وهو ساكن، والمجموع هو كل حرقك اليوم.") {
                    BigStat(label: "المجموع الكلي", value: settings.energy(health.activeEnergyToday + health.basalEnergyToday), color: .red)
                    HStack(spacing: 14) {
                        BigStat(label: "سعرات نشطة", value: settings.energy(health.activeEnergyToday), color: .orange)
                        BigStat(label: "سعرات راحة", value: settings.energy(health.basalEnergyToday), color: .yellow)
                    }
                }
                GlassCard(title: "كيف جاءت خطواتك؟", icon: "chart.pie.fill",
                          footnote: "تصنيف تقريبي: خطوات الركض من مسافة تمارين الركض، والدرج من عدد الطوابق × ١٦ درجة تقريبًا، والباقي مشي عادي.") {
                    if health.breakdown.totalSteps > 0 {
                        Chart {
                            SectorMark(angle: .value("مشي", health.breakdown.walkingSteps), innerRadius: .ratio(0.55))
                                .foregroundStyle(.green)
                            SectorMark(angle: .value("ركض", health.breakdown.runningSteps), innerRadius: .ratio(0.55))
                                .foregroundStyle(.red)
                            SectorMark(angle: .value("درج", health.breakdown.stairSteps), innerRadius: .ratio(0.55))
                                .foregroundStyle(.orange)
                        }
                        .frame(height: 210)
                    }
                    legend("مشي عادي", health.breakdown.walkingSteps, .green)
                    legend("ركض", health.breakdown.runningSteps, .red)
                    legend("صعود درج", health.breakdown.stairSteps, .orange)
                }
                if health.weeklySteps.count > 1 {
                    GlassCard(title: "خطوات الأسبوع", icon: "calendar",
                              footnote: "خطواتك كل يوم في آخر ٧ أيام، والخط الأصفر هو هدفك اليومي.") {
                        Chart {
                            ForEach(health.weeklySteps) { day in
                                BarMark(x: .value("اليوم", day.date, unit: .day),
                                        y: .value("خطوات", day.value))
                                .foregroundStyle(.green.gradient).cornerRadius(6)
                            }
                            RuleMark(y: .value("الهدف", Double(settings.stepGoal)))
                                .foregroundStyle(.yellow).lineStyle(StrokeStyle(lineWidth: 2, dash: [6, 4]))
                        }
                        .frame(height: 200)
                        let avg = health.weeklySteps.reduce(0) { $0 + $1.value } / Double(health.weeklySteps.count)
                        Text("متوسط خطواتك: \(Format.number(avg)) خطوة في اليوم")
                            .font(.headline).foregroundStyle(.white)
                    }
                }
                if settings.showWorkouts {
                    GlassCard(title: "تمارين اليوم", icon: "figure.run",
                              footnote: "التمارين المسجلة من ساعة آبل اليوم مع مدتها ومسافتها وسرعتها وحرقها.") {
                        if health.workoutsToday.isEmpty {
                            Text("لا توجد تمارين مسجلة اليوم.").foregroundStyle(.white.opacity(0.85))
                        } else {
                            ForEach(health.workoutsToday) { w in
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(w.name).font(.headline).foregroundStyle(.white)
                                        Spacer()
                                        Text(w.start.formatted(date: .omitted, time: .shortened))
                                            .foregroundStyle(.white.opacity(0.75))
                                    }
                                    Text("المدة \(Format.duration(w.duration)) • المسافة \(String(format: "%.2f", w.distanceMeters / 1000)) كم • السرعة \(String(format: "%.1f", w.speedKmh)) كم/س • الحرق \(settings.energy(w.energyKcal))")
                                        .font(.subheadline).foregroundStyle(.white.opacity(0.90))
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

    private func legend(_ name: String, _ steps: Int, _ color: Color) -> some View {
        let total = max(1, health.breakdown.totalSteps)
        return VStack(spacing: 6) {
            HStack {
                Circle().fill(color).frame(width: 12, height: 12)
                Text(name).font(.headline).foregroundStyle(.white)
                Spacer()
                Text("\(Format.number(Double(steps))) خطوة • \(percent(Double(steps) / Double(total)))")
                    .font(.headline).foregroundStyle(.white.opacity(0.92))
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
                header("الإعدادات", "gearshape.fill")
                GlassCard(title: "الأهداف اليومية", icon: "target",
                          footnote: "الأهداف تظهر كأشرطة تقدم وخطوط في رسوم الأسبوع.") {
                    Stepper(value: $settings.stepGoal, in: 1000...30000, step: 500) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("هدف الخطوات").foregroundStyle(.white)
                            Text("\(Format.number(Double(settings.stepGoal))) خطوة")
                                .font(.title3.bold()).foregroundStyle(.green)
                        }
                    }
                    .tint(.green)
                    Stepper(value: $settings.sleepGoalHours, in: 5...12, step: 0.5) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("هدف النوم").foregroundStyle(.white)
                            Text("\(Format.number(settings.sleepGoalHours)) ساعات")
                                .font(.title3.bold()).foregroundStyle(.cyan)
                        }
                    }
                    .tint(.cyan)
                }
                GlassCard(title: "الأقسام الظاهرة", icon: "rectangle.3.group.fill",
                          footnote: "أخفِ أي قسم ما تحتاجه، ويبقى تبويب الإعدادات ظاهرًا دائمًا.") {
                    Toggle("قسم النوم", isOn: $settings.showSleep).tint(.indigo)
                    Toggle("قسم النشاط", isOn: $settings.showActivity).tint(.green)
                    Toggle("تمارين اليوم", isOn: $settings.showWorkouts).tint(.orange)
                }
                .foregroundStyle(.white)
                GlassCard(title: "وحدة السعرات", icon: "flame.fill") {
                    Picker("الوحدة", selection: $settings.useKilojoules) {
                        Text("سعرة حرارية").tag(false)
                        Text("كيلوجول").tag(true)
                    }
                    .pickerStyle(.segmented)
                }
                GlassCard(title: "صلاحيات الصحة", icon: "heart.fill",
                          footnote: "لازم كل الخيارات مفعّلة (النوم، الخطوات، السعرات، الطوابق، المسافة، التمارين) عشان تظهر كل البيانات.") {
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            openURL(url)
                        }
                    } label: {
                        Label("فتح إعدادات التطبيق وصلاحيات الصحة", systemImage: "arrow.up.forward.app.fill")
                            .font(.headline).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent).tint(.pink).controlSize(.large)
                    Button {
                        Task { await health.refresh() }
                    } label: {
                        Label("تحديث البيانات الآن", systemImage: "arrow.clockwise")
                            .font(.headline).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered).tint(.white).controlSize(.large)
                }
                Text("نومك وخطواتك • الإصدار ١.٠.١\nالبيانات تُقرأ من تطبيق الصحة على جهازك فقط.")
                    .font(.footnote).multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.65))
            }
            .padding(18)
        }
        .scrollContentBackground(.hidden)
    }
}
