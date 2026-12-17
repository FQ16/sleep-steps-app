import SwiftUI
import Charts

struct ContentView: View {
    @StateObject private var health = HealthKitManager()

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.04, green: 0.06, blue: 0.16),
                                    Color(red: 0.10, green: 0.08, blue: 0.28)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            if !health.isAuthorized {
                PermissionView(health: health)
            } else if health.isLoading && !health.hasAnyData {
                ProgressView("جارٍ قراءة بيانات الصحة…").tint(.white).foregroundStyle(.white)
            } else {
                TabView {
                    SleepView(health: health)
                        .tabItem { Label("النوم", systemImage: "moon.zzz.fill") }
                    ActivityView(health: health)
                        .tabItem { Label("النشاط", systemImage: "figure.walk") }
                }
                .tint(.indigo)
            }
        }
        .task {
            if health.isAvailable { await health.refresh() }
        }
    }
}

struct PermissionView: View {
    @ObservedObject var health: HealthKitManager
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "moon.stars.fill")
                .font(.system(size: 64)).foregroundStyle(.indigo)
            Text("نومك وخطواتك").font(.largeTitle.bold()).foregroundStyle(.white)
            Text("يقرأ التطبيق بيانات النوم والخطوات والسعرات من تطبيق الصحة وساعة آبل، قراءة فقط، ولا يرسل أي بيانات خارج جهازك.")
                .multilineTextAlignment(.center).foregroundStyle(.white.opacity(0.85))
                .padding(.horizontal)
            if !health.isAvailable {
                Text("HealthKit غير متاح على هذا الجهاز.").foregroundStyle(.orange)
            } else if health.authorizationDenied {
                Text("لم يتم منح الصلاحية. فعّلها من الإعدادات ← الخصوصية ← الصحة ← نومك وخطواتك.")
                    .multilineTextAlignment(.center).foregroundStyle(.orange).padding(.horizontal)
            }
            Button("السماح بقراءة بيانات الصحة") {
                Task { await health.requestAuthorization() }
            }
            .buttonStyle(.borderedProminent).tint(.indigo).controlSize(.large)
        }
        .padding()
    }
}

struct Card<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline).foregroundStyle(.white)
            content
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 20))
    }
}

struct EmptyState: View {
    let message: String
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "tray").font(.largeTitle).foregroundStyle(.white.opacity(0.5))
            Text(message).multilineTextAlignment(.center).foregroundStyle(.white.opacity(0.8))
        }
        .frame(maxWidth: .infinity).padding(.vertical, 30)
    }
}

// MARK: - النوم
struct SleepView: View {
    @ObservedObject var health: HealthKitManager
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Text("نوم الليلة الماضية").font(.title.bold()).foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let night = health.lastNight {
                    Card(title: "الملخص") {
                        HStack(spacing: 24) {
                            stat("مدة النوم", Format.duration(night.totalAsleep))
                            stat("الكفاءة", "\(Int((night.efficiency * 100).rounded()))٪")
                            stat("في السرير", Format.duration(night.timeInBed))
                        }
                        HStack(spacing: 24) {
                            stat("النوم", time(night.bedtime))
                            stat("الاستيقاظ", time(night.wakeTime))
                        }
                    }
                    Card(title: "مراحل النوم") {
                        stageRow("عميق", night.deep, .indigo)
                        stageRow("أساسي", night.core, .blue)
                        stageRow("أحلام (REM)", night.rem, .purple)
                        stageRow("يقظة", night.awake, .orange)
                    }
                    if !health.lastNightSegments.isEmpty {
                        Card(title: "خط زمني لليلة") {
                            Chart(health.lastNightSegments) { seg in
                                RectangleMark(
                                    xStart: .value("البداية", seg.start),
                                    xEnd: .value("النهاية", seg.end),
                                    y: .value("المرحلة", seg.stage.arabicName))
                                .foregroundStyle(color(seg.stage))
                                .cornerRadius(3)
                            }
                            .chartYAxis { AxisMarks(position: .leading) }
                            .frame(height: 170)
                        }
                    }
                } else {
                    EmptyState(message: "لا توجد بيانات نوم بعد. البس ساعة آبل أثناء النوم وتأكد أن تتبع النوم مفعّل في تطبيق الصحة.")
                }
                if health.weeklySleep.count > 1 {
                    Card(title: "اتجاه الأسبوع (ساعات النوم)") {
                        Chart(health.weeklySleep, id: \.nightDate) { night in
                            BarMark(x: .value("اليوم", night.nightDate, unit: .day),
                                    y: .value("ساعات", night.totalAsleep / 3600))
                            .foregroundStyle(.indigo.gradient).cornerRadius(5)
                        }
                        .frame(height: 180)
                    }
                }
            }
            .padding()
        }
        .refreshable { await health.refresh() }
    }

    private func stat(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption).foregroundStyle(.white.opacity(0.65))
            Text(value).font(.title3.bold()).foregroundStyle(.white)
        }
    }
    private func stageRow(_ name: String, _ seconds: TimeInterval, _ color: Color) -> some View {
        HStack {
            Circle().fill(color).frame(width: 10, height: 10)
            Text(name).foregroundStyle(.white)
            Spacer()
            Text(Format.duration(seconds)).foregroundStyle(.white.opacity(0.85))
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

// MARK: - النشاط
struct ActivityView: View {
    @ObservedObject var health: HealthKitManager
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Text("نشاط اليوم").font(.title.bold()).foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if health.stepsToday == 0 && health.workoutsToday.isEmpty {
                    EmptyState(message: "لا توجد خطوات مسجلة اليوم بعد. تحرّك بساعتك أو جوالك وستظهر البيانات هنا.")
                }
                Card(title: "الخطوات والسعرات") {
                    HStack(spacing: 24) {
                        stat("خطوات اليوم", Format.number(health.stepsToday))
                        stat("طوابق درج", Format.number(health.flightsToday))
                    }
                    HStack(spacing: 24) {
                        stat("سعرات نشطة", "\(Format.number(health.activeEnergyToday)) سعرة")
                        stat("سعرات راحة", "\(Format.number(health.basalEnergyToday)) سعرة")
                        stat("المجموع", "\(Format.number(health.activeEnergyToday + health.basalEnergyToday)) سعرة")
                    }
                }
                Card(title: "الخطوات حسب النوع (تصنيف تقريبي)") {
                    Chart {
                        SectorMark(angle: .value("مشي", health.breakdown.walkingSteps),
                                   innerRadius: .ratio(0.55))
                            .foregroundStyle(.green)
                        SectorMark(angle: .value("ركض", health.breakdown.runningSteps),
                                   innerRadius: .ratio(0.55))
                            .foregroundStyle(.red)
                        SectorMark(angle: .value("درج", health.breakdown.stairSteps),
                                   innerRadius: .ratio(0.55))
                            .foregroundStyle(.orange)
                    }
                    .frame(height: 200)
                    legend("مشي عادي", health.breakdown.walkingSteps, .green)
                    legend("ركض", health.breakdown.runningSteps, .red)
                    legend("صعود درج", health.breakdown.stairSteps, .orange)
                    Text("التقدير: خطوات الركض من مسافة تمارين الركض، والدرج من عدد الطوابق × ١٦ درجة تقريبًا، والباقي مشي عادي.")
                        .font(.caption).foregroundStyle(.white.opacity(0.65))
                }
                if health.weeklySteps.count > 1 {
                    Card(title: "خطوات الأسبوع") {
                        Chart(health.weeklySteps) { day in
                            BarMark(x: .value("اليوم", day.date, unit: .day),
                                    y: .value("خطوات", day.value))
                            .foregroundStyle(.green.gradient).cornerRadius(5)
                        }
                        .frame(height: 180)
                    }
                }
                if !health.workoutsToday.isEmpty {
                    Card(title: "تمارين اليوم") {
                        ForEach(health.workoutsToday) { w in
                            HStack {
                                Text(w.name).foregroundStyle(.white).bold()
                                Spacer()
                                Text("\(Format.duration(w.duration)) • \(String(format: "%.1f", w.distanceMeters / 1000)) كم • \(String(format: "%.1f", w.speedKmh)) كم/س • \(Format.number(w.energyKcal)) سعرة")
                                    .font(.caption).foregroundStyle(.white.opacity(0.85))
                            }
                        }
                    }
                }
            }
            .padding()
        }
        .refreshable { await health.refresh() }
    }

    private func stat(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption).foregroundStyle(.white.opacity(0.65))
            Text(value).font(.title3.bold()).foregroundStyle(.white)
        }
    }
    private func legend(_ name: String, _ steps: Int, _ color: Color) -> some View {
        HStack {
            Circle().fill(color).frame(width: 10, height: 10)
            Text(name).foregroundStyle(.white)
            Spacer()
            Text("\(Format.number(Double(steps))) خطوة").foregroundStyle(.white.opacity(0.85))
        }
    }
}
