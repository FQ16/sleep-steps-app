import SwiftUI
import UIKit
import Charts
import UserNotifications
import WidgetKit
import LocalAuthentication

// MARK: - إعدادات المستخدم (كل تغيير يؤثر فورًا ويُحفظ)
@MainActor
final class AppSettings: ObservableObject {
    @Published var stepGoal: Int { didSet { UserDefaults.standard.set(stepGoal, forKey: "stepGoal") } }
    @Published var sleepGoalHours: Double { didSet { UserDefaults.standard.set(sleepGoalHours, forKey: "sleepGoalHours") } }
    @Published var showSleep: Bool { didSet { UserDefaults.standard.set(showSleep, forKey: "showSleep") } }
    @Published var showActivity: Bool { didSet { UserDefaults.standard.set(showActivity, forKey: "showActivity") } }
    @Published var showWorkouts: Bool { didSet { UserDefaults.standard.set(showWorkouts, forKey: "showWorkouts") } }
    @Published var useKilojoules: Bool { didSet { UserDefaults.standard.set(useKilojoules, forKey: "useKilojoules") } }
    @Published var appLanguage: String { didSet { UserDefaults.standard.set(appLanguage, forKey: "appLanguage") } }
    @Published var appearance: String { didSet { UserDefaults.standard.set(appearance, forKey: "appearance") } }
    @Published var useMiles: Bool { didSet { UserDefaults.standard.set(useMiles, forKey: "useMiles") } }
    @Published var moveGoalKcal: Int { didSet { UserDefaults.standard.set(moveGoalKcal, forKey: "moveGoalKcal") } }
    @Published var bedtimeReminder: Bool { didSet { UserDefaults.standard.set(bedtimeReminder, forKey: "bedtimeReminder") } }
    @Published var bedtimeHour: Int { didSet { UserDefaults.standard.set(bedtimeHour, forKey: "bedtimeHour") } }
    @Published var bedtimeMinute: Int { didSet { UserDefaults.standard.set(bedtimeMinute, forKey: "bedtimeMinute") } }
    @Published var weeklyStepGoal: Int { didSet { UserDefaults.standard.set(weeklyStepGoal, forKey: "weeklyStepGoal") } }
    @Published var showHeart: Bool { didSet { UserDefaults.standard.set(showHeart, forKey: "showHeart") } }
    @Published var showBody: Bool { didSet { UserDefaults.standard.set(showBody, forKey: "showBody") } }
    @Published var exerciseGoalMinutes: Int { didSet { UserDefaults.standard.set(exerciseGoalMinutes, forKey: "exerciseGoalMinutes") } }
    @Published var standGoalHours: Int { didSet { UserDefaults.standard.set(standGoalHours, forKey: "standGoalHours") } }
    @Published var chartDays: Int { didSet { UserDefaults.standard.set(chartDays, forKey: "chartDays") } }
    @Published var hapticsEnabled: Bool { didSet { UserDefaults.standard.set(hapticsEnabled, forKey: "hapticsEnabled") } }
    @Published var themeID: String { didSet { UserDefaults.standard.set(themeID, forKey: "themeID") } }
    @Published var customColorHex: String { didSet { UserDefaults.standard.set(customColorHex, forKey: "customColorHex") } }
    /// العمر اليدوي لحساب زونات القلب (٠ = غير محدد، فيُستخدم تاريخ الميلاد من الصحة)
    @Published var hasCompletedOnboarding: Bool { didSet { UserDefaults.standard.set(hasCompletedOnboarding, forKey: "hasCompletedOnboarding") } }
    @Published var biometricLockEnabled: Bool { didSet { UserDefaults.standard.set(biometricLockEnabled, forKey: "biometricLockEnabled") } }
    @Published var hideInAppSwitcher: Bool { didSet { UserDefaults.standard.set(hideInAppSwitcher, forKey: "hideInAppSwitcher") } }
    @Published var manualAge: Int { didSet {
        UserDefaults.standard.set(manualAge, forKey: "manualAge")
        UserDefaults(suiteName: "group.com.ayoub.sleepsteps")?.set(manualAge, forKey: "manualAge")
    } }

    init() {
        let d = UserDefaults.standard
        stepGoal = d.object(forKey: "stepGoal") as? Int ?? 8000
        sleepGoalHours = d.object(forKey: "sleepGoalHours") as? Double ?? 8
        showSleep = d.object(forKey: "showSleep") as? Bool ?? true
        showActivity = d.object(forKey: "showActivity") as? Bool ?? true
        showWorkouts = d.object(forKey: "showWorkouts") as? Bool ?? true
        useKilojoules = d.object(forKey: "useKilojoules") as? Bool ?? false
        appLanguage = d.string(forKey: "appLanguage") ?? "system"
        appearance = d.string(forKey: "appearance") ?? "system"
        useMiles = d.object(forKey: "useMiles") as? Bool ?? false
        moveGoalKcal = d.object(forKey: "moveGoalKcal") as? Int ?? 400
        bedtimeReminder = d.object(forKey: "bedtimeReminder") as? Bool ?? false
        bedtimeHour = d.object(forKey: "bedtimeHour") as? Int ?? 23
        bedtimeMinute = d.object(forKey: "bedtimeMinute") as? Int ?? 0
        weeklyStepGoal = d.object(forKey: "weeklyStepGoal") as? Int ?? 56000
        showHeart = d.object(forKey: "showHeart") as? Bool ?? true
        showBody = d.object(forKey: "showBody") as? Bool ?? true
        exerciseGoalMinutes = d.object(forKey: "exerciseGoalMinutes") as? Int ?? 30
        standGoalHours = d.object(forKey: "standGoalHours") as? Int ?? 12
        chartDays = d.object(forKey: "chartDays") as? Int ?? 30
        hapticsEnabled = d.object(forKey: "hapticsEnabled") as? Bool ?? true
        themeID = d.string(forKey: "themeID") ?? "violet"
        customColorHex = d.string(forKey: "customColorHex") ?? "8C5CF6"
        manualAge = d.object(forKey: "manualAge") as? Int ?? 0
        hasCompletedOnboarding = d.object(forKey: "hasCompletedOnboarding") as? Bool ?? false
        biometricLockEnabled = d.object(forKey: "biometricLockEnabled") as? Bool ?? false
        hideInAppSwitcher = d.object(forKey: "hideInAppSwitcher") as? Bool ?? true
    }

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

// MARK: - الثيم الحالي (يُقرأ من الإعدادات المحفوظة عند كل رسم)
extension Color {
    init(_ rgb: RGBColor) { self.init(red: rgb.r, green: rgb.g, blue: rgb.b) }
}
extension RGBColor {
    var color: Color { Color(self) }
}
var currentPalette: QamarPalette {
    let d = UserDefaults.standard
    return QamarThemes.palette(id: d.string(forKey: "themeID") ?? "violet",
                               customHex: d.string(forKey: "customColorHex") ?? "8C5CF6")
}
var themePrimary: Color { Color(currentPalette.primary) }
var themeSecondary: Color { Color(currentPalette.secondary) }
var themeAccent: Color { Color(currentPalette.accent) }
var themeGradient: LinearGradient {
    LinearGradient(colors: [themePrimary, themeSecondary],
                   startPoint: .topLeading, endPoint: .bottomTrailing)
}

struct ContentView: View {
    @StateObject private var health = HealthKitManager()
    @StateObject private var settings = AppSettings()
    @State private var selectedTab = 0
    @Environment(\.scenePhase) private var scenePhase
    @State private var isLocked = UserDefaults.standard.bool(forKey: "biometricLockEnabled")
    @State private var unlockFailed = false

    private func unlock() {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            isLocked = false
            return
        }
        context.evaluatePolicy(.deviceOwnerAuthentication,
                               localizedReason: tr("افتح قمر لعرض بياناتك الصحية", "Unlock Qamar to view your health data")) { success, _ in
            DispatchQueue.main.async {
                if success { isLocked = false; unlockFailed = false }
                else { unlockFailed = true }
            }
        }
    }

    private var tabItems: [(tag: Int, title: String, icon: String)] {
        var items: [(tag: Int, title: String, icon: String)] = [
            (0, tr("اليوم", "Today"), "sparkles")
        ]
        if settings.showSleep { items.append((1, tr("النوم", "Sleep"), "moon.zzz.fill")) }
        if settings.showHeart { items.append((5, tr("القلب", "Heart"), "heart.fill")) }
        if settings.showBody { items.append((6, tr("الجسم", "Body"), "person.fill")) }
        if settings.showActivity { items.append((2, tr("النشاط", "Activity"), "figure.walk")) }
        items.append((3, tr("السجل", "History"), "calendar"))
        items.append((4, tr("الإعدادات", "Settings"), "gearshape.fill"))
        return items
    }
    private var effectiveTab: Int {
        tabItems.contains { $0.tag == selectedTab } ? selectedTab : 0
    }

    /// كتابة آخر القيم لمجموعة التطبيق المشتركة حتى يقرأها الويدجت
    private func writeWidgetSnapshot() {
        let score = health.lastNight.map {
            Insights.sleepScore($0, goalHours: settings.sleepGoalHours)
        }
        SecureSnapshotStore.save(WidgetSnapshot(
            sleepScore: score ?? -1,
            stepsToday: health.stepsToday,
            stepGoal: settings.stepGoal,
            latestHeartRate: health.latestHeartRate ?? -1,
            heartZone: health.latestHeartRate.map {
                HeartZones.zoneIndex(bpm: $0, maxHeartRate: health.estimatedMaxHeartRate)
            } ?? -1,
            appLanguage: settings.appLanguage,
            updatedAt: Date().timeIntervalSince1970))
        WidgetCenter.shared.reloadAllTimelines()
    }

    @ViewBuilder
    private func pageView(tag: Int) -> some View {
        if tag == 1 {
            SleepView(health: health, settings: settings)
        } else if tag == 5 {
            HeartView(health: health, settings: settings)
        } else if tag == 6 {
            BodyView(health: health, settings: settings)
        } else if tag == 2 {
            ActivityView(health: health, settings: settings)
        } else if tag == 3 {
            HistoryView(health: health, settings: settings)
        } else if tag == 4 {
            SettingsView(settings: settings, health: health)
        } else {
            HomeView(health: health, settings: settings)
        }
    }

    var body: some View {
        ZStack {
            GlassBackground()
            if !settings.hasCompletedOnboarding && !health.isAuthorized {
                OnboardingView(settings: settings, health: health)
            } else if !health.isAuthorized {
                PermissionView(health: health)
            } else if health.isLoading && !health.hasAnyData {
                VStack(spacing: 16) {
                    ProgressView().tint(themeSecondary).scaleEffect(1.4)
                    Text(tr("جارٍ قراءة بيانات الصحة…", "Reading health data…")).font(.headline).foregroundStyle(.primary)
                }
            } else {
                ZStack(alignment: .bottom) {
                    // سحب بالإصبع بين القوائم بمسحّب مخصص يتبع الإصبع،
                    // متزامن مع الشريط الزجاجي واتجاه اللغة، دون تعارض مع التمرير العمودي
                    SwipePager(tags: tabItems.map(\.tag),
                               titles: Dictionary(uniqueKeysWithValues: tabItems.map { ($0.tag, $0.title) }),
                               selection: Binding(get: { effectiveTab },
                                                  set: { selectedTab = $0 }),
                               isRTL: !isEnglishUI) { tag in
                        pageView(tag: tag)
                    }
                    GlassTabBar(items: tabItems, selection: Binding(get: { effectiveTab }, set: { selectedTab = $0 }))
                        .padding(.horizontal, 14)
                        .padding(.bottom, 10)
                }
                .sensoryFeedback(.selection, trigger: settings.hapticsEnabled ? selectedTab : -1)
            }
        }
        .environment(\.layoutDirection, isEnglishUI ? .leftToRight : .rightToLeft)
        .environment(\.locale, Locale(identifier: isEnglishUI ? "en" : "ar"))
        .preferredColorScheme(settings.appearance == "light" ? .light : (settings.appearance == "dark" ? .dark : nil))
        .tint(themePrimary)
        .dynamicTypeSize(.small ... .accessibility2)
        .id(settings.appLanguage + settings.appearance)
        .overlay {
            if isLocked {
                ZStack {
                    GlassBackground()
                    VStack(spacing: 16) {
                        Image(systemName: "lock.shield.fill").font(.system(size: 56))
                            .foregroundStyle(themeSecondary)
                        Text(tr("قمر مقفل", "Qamar is locked")).font(.title.bold()).foregroundStyle(.primary)
                        if unlockFailed {
                            Text(tr("لم يتم التحقق. حاول مرة أخرى.", "Verification failed. Try again."))
                                .foregroundStyle(.orange)
                        }
                        Button(tr("فتح بالبصمة أو رمز الجهاز", "Unlock with biometrics or passcode")) { unlock() }
                            .buttonStyle(.borderedProminent).tint(themePrimary).controlSize(.large)
                    }
                    .padding(24)
                }
            } else if scenePhase != .active && settings.hideInAppSwitcher {
                ZStack {
                    GlassBackground()
                    Image(systemName: "moon.stars.fill").font(.system(size: 64))
                        .foregroundStyle(themeSecondary)
                        .accessibilityHidden(true)
                }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background && settings.biometricLockEnabled { isLocked = true }
            if phase == .active && isLocked { unlock() }
        }
        .task {
            if isLocked { unlock() }
            if health.isAvailable { await health.refresh() }
        }
        .onChange(of: health.stepsToday) { _, _ in writeWidgetSnapshot() }
        .onChange(of: health.latestHeartRate) { _, _ in writeWidgetSnapshot() }
        .onChange(of: settings.stepGoal) { _, _ in writeWidgetSnapshot() }
    }
}

// MARK: - مسحّب صفحات بالإصبع بين القوائم
/// بديل موثوق عن TabView بأسلوب الصفحات، الذي تعارض عند أيوب مع اتجاه RTL
/// والتمرير العمودي داخل الصفحات فلم يستجب للسحب. هنا الصفحة تتبع الإصبع
/// لحظيًا، والسحب الأفقي الواضح ينقل للتبويب التالي/السابق بحركة ناعمة،
/// والسحب العمودي يُترك للتمرير داخل الصفحة دون أي تدخل.
struct SwipePager<Content: View>: View {
    let tags: [Int]
    var titles: [Int: String] = [:]
    @Binding var selection: Int
    let isRTL: Bool
    @ViewBuilder var content: (Int) -> Content

    @State private var dragX: CGFloat = 0
    @State private var axisLocked: Int = 0 // 0 غير محسوم، 1 أفقي، 2 عمودي

    private var currentPos: Int { tags.firstIndex(of: selection) ?? 0 }

    private func pageOffset(pos: Int, width: CGFloat) -> CGFloat {
        // في العربية التبويب التالي على اليسار فيدخل من اليسار، والعكس بالإنجليزية
        let direction: CGFloat = isRTL ? -1 : 1
        return CGFloat(pos - currentPos) * width * direction + dragX
    }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            ZStack {
                ForEach(Array(tags.enumerated()), id: \.offset) { pos, tag in
                    if pos == currentPos {
                        content(tag)
                            .frame(width: width, height: geo.size.height)
                            .offset(x: pageOffset(pos: pos, width: width))
                            .zIndex(1)
                    } else if abs(dragX) > 4 && abs(pos - currentPos) == 1 {
                        // صفحة مجاورة خفيفة أثناء السحب فقط حتى لا يُبنى تبويب
                        // كامل ببطاقاته ورسومه لحظة بدء السحب فيتقطع؛ الصفحة
                        // الحقيقية تُبنى بعد الاستقرار
                        VStack(spacing: 14) {
                            Image(systemName: "moon.stars.fill").font(.system(size: 44))
                                .foregroundStyle(themeSecondary.opacity(0.85))
                            Text(titles[tag] ?? "").font(.title.bold()).foregroundStyle(.primary)
                        }
                        .frame(width: width, height: geo.size.height)
                        .offset(x: pageOffset(pos: pos, width: width))
                        .zIndex(0)
                    }
                }
            }
            .frame(width: width, height: geo.size.height)
            .clipped()
            .contentShape(Rectangle())
            .simultaneousGesture(
                // عتبة أعلى وسيطرة أفقية واضحة: النقر على الأزرار والتمرير
                // العمودي والصفوف الداخلية لا تُسرق، والسحب بين القوائم
                // لا يبدأ إلا بحركة أفقية مقصودة
                DragGesture(minimumDistance: 26, coordinateSpace: .local)
                    .onChanged { value in
                        if axisLocked == 0 {
                            axisLocked = abs(value.translation.width) > abs(value.translation.height) * 1.5 ? 1 : 2
                        }
                        guard axisLocked == 1 else { return }
                        var x = value.translation.width - (value.translation.width > 0 ? 26 : -26)
                        // مقاومة عند أول وآخر تبويب حتى لا تنسحب الصفحة للفراغ
                        let towardNext = isRTL ? x > 0 : x < 0
                        if (towardNext && currentPos >= tags.count - 1)
                            || (!towardNext && currentPos <= 0) {
                            x *= 0.32
                        }
                        dragX = x
                    }
                    .onEnded { value in
                        let wasHorizontal = axisLocked == 1
                        axisLocked = 0
                        guard wasHorizontal else { dragX = 0; return }
                        let predicted = value.predictedEndTranslation.width
                        let effective = dragX + predicted * 0.35
                        var newPos = currentPos
                        if isRTL {
                            if effective > 56 { newPos = min(tags.count - 1, currentPos + 1) }
                            else if effective < -56 { newPos = max(0, currentPos - 1) }
                        } else {
                            if effective < -56 { newPos = min(tags.count - 1, currentPos + 1) }
                            else if effective > 56 { newPos = max(0, currentPos - 1) }
                        }
                        withAnimation(.spring(response: 0.27, dampingFraction: 0.92)) {
                            if tags.indices.contains(newPos) { selection = tags[newPos] }
                            dragX = 0
                        }
                    }
            )
        }
    }
}

// MARK: - شريط تنقل زجاجي عائم على شكل كبسولة بفقاعة اختيار منزلقة
struct GlassTabBar: View {
    let items: [(tag: Int, title: String, icon: String)]
    @Binding var selection: Int
    @Namespace private var bubble

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                let selected = selection == item.tag
                Button {
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.78)) {
                        selection = item.tag
                    }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: item.icon)
                            .font(.system(size: 20, weight: selected ? .bold : .regular))
                        Text(item.title)
                            .font(.caption2.weight(selected ? .bold : .semibold))
                            .lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .foregroundStyle(selected ? Color.primary : Color.primary.opacity(0.88))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background {
                        if selected {
                            Capsule()
                                .fill(LinearGradient(
                                    colors: [.white.opacity(0.42), themeSecondary.opacity(0.34), themePrimary.opacity(0.20)],
                                    startPoint: .topLeading, endPoint: .bottomTrailing))
                                .overlay(Capsule().stroke(
                                    LinearGradient(colors: [.white.opacity(0.95), themeSecondary.opacity(0.55)],
                                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                                    lineWidth: 1.2))
                                .shadow(color: themePrimary.opacity(0.45), radius: 10, y: 3)
                                .matchedGeometryEffect(id: "tabBubble", in: bubble)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(selected ? AccessibilityTraits.isSelected : AccessibilityTraits())
            }
        }
        .padding(6)
        .background {
            ZStack {
                Capsule().fill(LinearGradient(colors: [currentPalette.bgDark[1].mixed(with: RGBColor(0, 0, 0), 0.25).color.opacity(0.90), currentPalette.bgDark[2].mixed(with: RGBColor(0, 0, 0), 0.15).color.opacity(0.90)], startPoint: .topLeading, endPoint: .bottomTrailing))
                Capsule().fill(LinearGradient(
                    colors: [.white.opacity(0.20), .white.opacity(0.03), themePrimary.opacity(0.16)],
                    startPoint: .topLeading, endPoint: .bottomTrailing))
                // انعكاس زجاجي علوي
                Capsule().fill(LinearGradient(colors: [.white.opacity(0.30), .clear],
                                              startPoint: .top, endPoint: .center))
                    .padding(.horizontal, 18).padding(.top, 3).frame(height: 22)
                    .frame(maxHeight: .infinity, alignment: .top)
            }
        }
        .overlay(Capsule().stroke(
            LinearGradient(colors: [.white.opacity(0.85), themeSecondary.opacity(0.45), .white.opacity(0.12)],
                           startPoint: .topLeading, endPoint: .bottomTrailing),
            lineWidth: 1.3))
        .shadow(color: .black.opacity(0.28), radius: 8, y: 4)
    }
}

// MARK: - خلفية زجاجية ليلية تملأ الشاشة (ثابتة: لا إعادة رسم مستمرة)
struct GlassBackground: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        // التدرج هو الأساس الذي يحدد الحجم، والتوهجات والنجوم طبقة overlay
        // لا تؤثر في التخطيط أبدًا — سابقًا كانت دوائر بعرض ٦٢٠ داخل ZStack
        // فوسّعت التخطيط كله عن الشاشة وقُصّ المحتوى من الطرفين والأسفل.
        LinearGradient(colors: (scheme == .dark ? currentPalette.bgDark : currentPalette.bgLight).map(\.color),
                       startPoint: .topLeading, endPoint: .bottomTrailing)
            .overlay {
                ZStack {
                    orb(currentPalette.orbs[0].color, 620, -140, -340)
                    orb(currentPalette.orbs[1].color, 560, 165, 330)
                    orb(currentPalette.orbs[2].color, 480, 135, -60)
                    orb(currentPalette.orbs[3].color, 360, -170, 210)
                    orb(currentPalette.orbs[4].color, 420, 60, 430)
                    LinearGradient(colors: [.white.opacity(scheme == .dark ? 0.10 : 0.25), .clear, themeAccent.opacity(0.12)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                    LinearGradient(colors: [.clear, .black.opacity(scheme == .dark ? 0.34 : 0.10)],
                                   startPoint: .center, endPoint: .bottom)
                    if scheme == .dark {
                        Canvas { context, size in
                            for i in 0..<42 {
                                let x = Double((i * 173) % 390) / 390 * size.width
                                let y = Double((i * 271) % 780) / 780 * size.height
                                let r: Double = i % 5 == 0 ? 1.6 : 1.1
                                let opacity = 0.30 + 0.45 * abs(sin(Double(i) * 1.7))
                                context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r,
                                                                    width: r * 2, height: r * 2)),
                                             with: .color(.white.opacity(opacity)))
                            }
                        }
                        Image(systemName: "moon.fill")
                            .font(.system(size: 46))
                            .foregroundStyle(LinearGradient(colors: [.yellow, .orange],
                                                            startPoint: .top, endPoint: .bottom))
                            .shadow(color: .yellow.opacity(0.55), radius: 16)
                            .opacity(0.90)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                            .padding(.top, 64).padding(.trailing, 26)
                    }
                }
            }
            .clipped()
            .ignoresSafeArea()
            .drawingGroup()
    }
    private func orb(_ color: Color, _ size: CGFloat, _ x: Double, _ y: Double) -> some View {
        Circle()
            .fill(RadialGradient(colors: [color.opacity(0.52), color.opacity(0)],
                                 center: .center, startRadius: 0, endRadius: size / 2))
            .frame(width: size, height: size)
            .offset(x: x, y: y)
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
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(themeGradient, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12)
                        .stroke(.white.opacity(0.55), lineWidth: 0.8))
                    .shadow(color: themePrimary.opacity(0.45), radius: 6, y: 3)
                Text(title).font(.title3.bold()).foregroundStyle(.primary)
                    .lineLimit(2).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
            }
            content
            if let footnote {
                Text(footnote).font(.footnote).foregroundStyle(.primary.opacity(0.80))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            // زجاج حقيقي: مادة ضبابية فوق خلفية ثابتة (الخفة محفوظة لأن
            // الخلفية لا تتحرك فلا إعادة ضبابية كل إطار) مع لمعة وتدرج
            ZStack {
                // زجاج خفيف: تدرج شفاف بدل ultraThinMaterial — الضبابية على
                // عشرات البطاقات كانت سبب البطء الشديد عند التمرير
                RoundedRectangle(cornerRadius: 28)
                    .fill(LinearGradient(colors: [.white.opacity(0.22), .white.opacity(0.06), themePrimary.opacity(0.16)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                // انعكاس زجاجي علوي
                RoundedRectangle(cornerRadius: 28)
                    .fill(LinearGradient(colors: [.white.opacity(0.20), .clear],
                                         startPoint: .top, endPoint: .center))
                    .padding(.horizontal, 14).padding(.top, 2).frame(height: 44)
                    .frame(maxHeight: .infinity, alignment: .top)
            }
        }
        .overlay(RoundedRectangle(cornerRadius: 28)
            .stroke(LinearGradient(colors: [.white.opacity(0.95), themeSecondary.opacity(0.55), themePrimary.opacity(0.20)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.4))
        .shadow(color: themePrimary.opacity(0.18), radius: 5, y: 3)
    }
}

struct BigStat: View {
    let label: String
    let value: String
    var color: Color = .white
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.subheadline).foregroundStyle(.primary.opacity(0.88))
            Text(value).font(.system(size: 30, weight: .bold, design: .rounded))
                .foregroundStyle(color).minimumScaleFactor(0.6).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ProgressBar: View {
    let fraction: Double
    var color: Color = .cyan
    @State private var shown: Double = 0
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.18))
                Capsule().fill(LinearGradient(colors: [color, color.opacity(0.55)],
                                              startPoint: .leading, endPoint: .trailing))
                    .frame(width: geo.size.width * min(1, max(0, shown)))
            }
        }
        .frame(height: 12)
        .onAppear { withAnimation(.easeOut(duration: 0.9)) { shown = fraction } }
        .onChange(of: fraction) { _, new in
            withAnimation(.easeOut(duration: 0.6)) { shown = new }
        }
    }
}

struct ScoreRing: View {
    let score: Int
    @State private var progress: Double = 0
    var body: some View {
        ZStack {
            Circle().stroke(Color.primary.opacity(0.15), lineWidth: 16)
            Circle().trim(from: 0, to: progress)
                .stroke(LinearGradient(colors: [themePrimary, themeSecondary, themeAccent],
                                       startPoint: .top, endPoint: .bottom),
                        style: StrokeStyle(lineWidth: 16, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: themePrimary.opacity(0.55), radius: 10)
            VStack(spacing: 0) {
                Text("\(score)").font(.system(size: 52, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
                Text(tr("من ١٠٠", "of 100")).font(.caption).foregroundStyle(.primary.opacity(0.7))
            }
        }
        .frame(width: 170, height: 170)
        .frame(maxWidth: .infinity)
        .onAppear {
            withAnimation(.easeOut(duration: 1.1)) { progress = Double(score) / 100 }
        }
        .onChange(of: score) { _, new in
            withAnimation(.easeOut(duration: 0.8)) { progress = Double(new) / 100 }
        }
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


// MARK: - إعداد أول مرة لعامة المستخدمين
struct OnboardingView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var health: HealthKitManager
    var body: some View {
        ScrollView {
            LazyVStack(spacing: 18) {
                VStack(spacing: 10) {
                    Image(systemName: "moon.stars.fill")
                        .font(.system(size: 64)).foregroundStyle(themeSecondary)
                        .accessibilityHidden(true)
                    Text(tr("أهلًا بك في قمر", "Welcome to Qamar"))
                        .font(.largeTitle.bold()).foregroundStyle(.primary)
                        .multilineTextAlignment(.center)
                    Text(tr("نومك ونشاطك وقلبك في مكان واحد، من بيانات تطبيق الصحة على جهازك. كل الحسابات تتم على جهازك، ولا تُرسل بياناتك إلى أي خادم.",
                            "Your sleep, activity and heart in one place, from Health app data on your device. Everything is computed on-device; your data is never sent to a server."))
                        .font(.body).foregroundStyle(.primary.opacity(0.92))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                GlassCard(title: tr("اللغة والمظهر", "Language & appearance"), icon: "globe",
                          footnote: tr("تقدر تغيّرها لاحقًا من الإعدادات.", "You can change these later in Settings.")) {
                    Picker(tr("لغة التطبيق", "App language"), selection: $settings.appLanguage) {
                        Text(tr("العربية", "Arabic")).tag("ar")
                        Text("English").tag("en")
                        Text(tr("حسب النظام", "System")).tag("system")
                    }.pickerStyle(.segmented)
                    Picker(tr("المظهر", "Appearance"), selection: $settings.appearance) {
                        Text(tr("داكن", "Dark")).tag("dark")
                        Text(tr("فاتح", "Light")).tag("light")
                        Text(tr("حسب النظام", "System")).tag("system")
                    }.pickerStyle(.segmented)
                    Picker(tr("وحدة المسافة", "Distance unit"), selection: $settings.useMiles) {
                        Text(tr("كيلومتر", "Kilometers")).tag(false)
                        Text(tr("ميل", "Miles")).tag(true)
                    }.pickerStyle(.segmented)
                }
                GlassCard(title: tr("عمرك لزونات القلب", "Your age for heart zones"), icon: "heart.circle.fill",
                          footnote: tr("نستخدم العمر لتقدير نبضك الأقصى (٢٢٠ ناقص العمر) وحساب مناطق نبض القلب. يُحفظ على جهازك فقط، وتقدر تتركه غير محدد.",
                                       "Age estimates your max heart rate (220 minus age) for heart-rate zones. It stays on your device only, and you may leave it unset.")) {
                    AgePickerRow(settings: settings, health: health)
                }
                GlassCard(title: tr("أهدافك", "Your goals"), icon: "target",
                          footnote: tr("قيم بداية مناسبة لعامة الناس، عدّلها بما يناسبك.", "Sensible starting values for most people; adjust them to fit you.")) {
                    Stepper(value: $settings.stepGoal, in: 1000...30000, step: 500) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(tr("هدف الخطوات اليومي", "Daily step goal")).foregroundStyle(.primary)
                            Text(tr("\(Format.number(Double(settings.stepGoal))) خطوة", "\(Format.number(Double(settings.stepGoal))) steps"))
                                .font(.title3.bold()).foregroundStyle(.green)
                        }
                    }.tint(.green)
                    Stepper(value: $settings.sleepGoalHours, in: 5...12, step: 0.5) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(tr("هدف النوم", "Sleep goal")).foregroundStyle(.primary)
                            Text(tr("\(Format.number(settings.sleepGoalHours)) ساعات", "\(Format.number(settings.sleepGoalHours)) hours"))
                                .font(.title3.bold()).foregroundStyle(.cyan)
                        }
                    }.tint(.cyan)
                }
                GlassCard(title: tr("ألوان التطبيق", "App colors"), icon: "paintpalette.fill",
                          footnote: tr("اختر ثيمك، وتقدر تخصص لونك لاحقًا من الإعدادات.", "Pick your theme; you can customize your own color later in Settings.")) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 74), spacing: 12)], spacing: 14) {
                        ForEach(QamarThemes.all, id: \.id) { palette in
                            ThemeSwatch(palette: palette, selected: settings.themeID == palette.id) {
                                withAnimation(.easeInOut(duration: 0.35)) { settings.themeID = palette.id }
                            }
                        }
                    }
                }
                GlassCard(title: tr("صلاحيات الصحة والخصوصية", "Health permissions & privacy"), icon: "lock.shield.fill",
                          footnote: tr("الدرجات والتحليلات تقديرات إرشادية عامة وليست تشخيصًا أو علاجًا طبيًا. استشر مختصًا صحيًا لأي قلق صحي.",
                                       "Scores and analyses are general guidance estimates, not medical diagnosis or treatment. Consult a health professional for any health concern.")) {
                    Text(tr("سيطلب قمر قراءة بيانات النوم والنشاط والقلب من تطبيق الصحة، وكتابة التمارين التي تبدأها منه فقط. أي ساعة أو تطبيق يزامن بياناته مع الصحة ستظهر بياناته هنا. بدون الصلاحية لن تظهر بيانات، وتقدر تعدّلها أي وقت من إعدادات النظام.",
                            "Qamar will ask to read sleep, activity and heart data from Health, and to write only workouts you start in the app. Any watch or app that syncs to Health will show its data here. Without permission no data appears, and you can change it anytime in system Settings."))
                        .font(.body).foregroundStyle(.primary.opacity(0.92))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Button {
                    settings.hasCompletedOnboarding = true
                    Task { await health.requestAuthorization() }
                } label: {
                    Text(tr("ابدأ واسمح بقراءة بيانات الصحة", "Start and allow Health access"))
                        .font(.headline).frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent).tint(themePrimary).controlSize(.large)
                Button(tr("تخطي الآن", "Skip for now")) {
                    settings.hasCompletedOnboarding = true
                }
                .font(.headline).foregroundStyle(.primary)
            }
            .padding(.horizontal, 18).padding(.top, 24).padding(.bottom, 40)
        }
        .scrollContentBackground(.hidden)
    }
}

struct PermissionView: View {
    @ObservedObject var health: HealthKitManager
    var body: some View {
        VStack(spacing: 22) {
            Image(systemName: "moon.stars.fill")
                .font(.system(size: 72)).foregroundStyle(.yellow)
                .shadow(color: .yellow.opacity(0.5), radius: 18)
            Text(tr("قمر", "Qamar")).font(.system(size: 38, weight: .bold)).foregroundStyle(.primary)
            Text(tr("يقرأ التطبيق بيانات النوم والخطوات والسعرات من تطبيق الصحة وساعة آبل، قراءة فقط، ولا يرسل أي بيانات خارج جهازك.", "The app reads sleep, steps and calories from the Health app and Apple Watch, read-only, and sends nothing off your device."))
                .font(.body).multilineTextAlignment(.center)
                .foregroundStyle(.primary.opacity(0.90)).padding(.horizontal)
            if !health.isAvailable {
                Text(tr("HealthKit غير متاح على هذا الجهاز.", "HealthKit is not available on this device.")).foregroundStyle(.orange).bold()
            } else if health.authorizationDenied {
                Text(tr("لم يتم منح الصلاحية. فعّلها من الإعدادات ← الخصوصية والأمان ← الصحة ← قمر، وفعّل كل الخيارات.", "Permission was not granted. Enable it in Settings → Privacy & Security → Health → Qamar, and turn on all options."))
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
    @ObservedObject var settings: AppSettings

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 18) {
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

                    GlassCard(title: tr("تحليل نومك: إيجابيات وسلبيات ونصائح", "Sleep analysis: positives, negatives & tips"), icon: "text.magnifyingglass",
                              footnote: tr("تحليل تلقائي من بيانات نومك الفعلية آخر ليلة وأسبوع، للإرشاد العام وليس تشخيصًا طبيًا.", "Automatic analysis from your real last-night and weekly data. General guidance, not a diagnosis.")) {
                        let analysis = SleepAnalyzer.analyze(
                            night: night, weekly: health.weeklySleep,
                            goalHours: settings.sleepGoalHours,
                            awakenings: health.awakeningsCount,
                            latencyMinutes: health.sleepLatencyMinutes)
                        analysisSection(tr("إيجابيات نومك ✅", "Positives ✅"), analysis.positives, "checkmark.circle.fill", .green)
                        analysisSection(tr("سلبيات تحتاج انتباه ⚠️", "Needs attention ⚠️"), analysis.negatives, "exclamationmark.triangle.fill", .orange)
                        analysisSection(tr("نصائح لليلة الجاية 💡", "Tips for tonight 💡"), analysis.tips, "lightbulb.fill", .cyan)
                        Divider()
                        HStack(spacing: 14) {
                            BigStat(label: tr("وقت الغفو", "Time to fall asleep"),
                                    value: health.sleepLatencyMinutes.map { tr("\(Int($0.rounded())) د", "\(Int($0.rounded())) min") } ?? "—", color: .purple)
                            BigStat(label: tr("عدد الاستيقاظات", "Awakenings"),
                                    value: health.awakeningsCount.map { "\($0)" } ?? "—", color: .orange)
                        }
                        HStack(spacing: 14) {
                            if let wake = night.wakeTime {
                                BigStat(label: tr("موعد نومك المثالي", "Your ideal bedtime"),
                                        value: SleepAnalyzer.idealBedtime(wakeTime: wake, goalHours: settings.sleepGoalHours)
                                            .formatted(date: .omitted, time: .shortened), color: .indigo)
                            }
                            if let dev = Insights.bedtimeConsistencyMinutes(nights: health.weeklySleep) {
                                BigStat(label: tr("درجة ثبات الموعد", "Consistency score"),
                                        value: "\(SleepAnalyzer.consistencyScore(deviationMinutes: dev))/100", color: .teal)
                            }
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
                SleepAnalyticsCard(health: health, settings: settings)
                StageAnalyticsCard(health: health)
            }
            .padding(.horizontal, 18).padding(.top, 18).padding(.bottom, 112)
        }
        .scrollContentBackground(.hidden)
        .refreshable { await health.refresh(force: true) }
    }

    @ViewBuilder
    private func analysisSection(_ title: String, _ lines: [String], _ icon: String, _ color: Color) -> some View {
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
    HStack(spacing: 12) {
        Image(systemName: icon).font(.system(size: 30, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 58, height: 58)
            .background(LinearGradient(colors: [themePrimary, themeAccent, themeSecondary],
                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: RoundedRectangle(cornerRadius: 19))
            .overlay(RoundedRectangle(cornerRadius: 19)
                .stroke(.white.opacity(0.6), lineWidth: 1))
            .shadow(color: themePrimary.opacity(0.55), radius: 12, y: 5)
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.system(size: 32, weight: .bold, design: .rounded))
                .foregroundStyle(.primary)
            Text(Date().formatted(Date.FormatStyle(date: .complete, time: .omitted,
                                                   locale: Locale(identifier: isEnglishUI ? "en" : "ar"))))
                .font(.subheadline).foregroundStyle(.primary.opacity(0.72))
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        Spacer()
    }
}

func percent(_ fraction: Double) -> String {
    tr("\(Int((fraction * 100).rounded()))٪", "\(Int((fraction * 100).rounded()))%")
}

// MARK: - النشاط
struct ActivityView: View {
    @ObservedObject var health: HealthKitManager
    @ObservedObject var settings: AppSettings

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 18) {
                header(tr("نشاط اليوم", "Today's activity"), "figure.walk")
                WorkoutSessionCard(health: health)
                GlassCard(title: tr("حلقات النشاط", "Activity rings"), icon: "circle.circle.fill",
                          footnote: tr("الحركة مقابل هدف السعرات النشطة، والتمرين مقابل ٣٠ دقيقة، والوقوف مقابل ١٢ ساعة.", "Move vs your active-calorie goal, exercise vs 30 minutes, stand vs 12 hours.")) {
                    ActivityRings(move: health.activeEnergyToday / Double(max(1, settings.moveGoalKcal)),
                                  exercise: health.exerciseMinutesToday / Double(max(1, settings.exerciseGoalMinutes)),
                                  stand: health.standHoursToday / Double(max(1, settings.standGoalHours)))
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
                VStack(spacing: 18) {
                GlassCard(title: tr("رؤى من بياناتك", "Insights from your data"), icon: "lightbulb.fill") {
                    ForEach(insightLines(), id: \.self) { line in
                        Label(line, systemImage: "sparkles").foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                AnalysisCard(title: tr("تحليل نشاطك", "Activity analysis"), icon: "figure.run.circle.fill",
                             result: BodyAnalyzer.analyzeActivity(
                                steps: health.stepsToday, stepGoal: settings.stepGoal,
                                exerciseMinutes: health.exerciseMinutesToday,
                                standHours: health.standHoursToday,
                                activeKcal: health.activeEnergyToday,
                                exerciseGoal: Double(settings.exerciseGoalMinutes),
                                standGoal: Double(settings.standGoalHours)))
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

                GlassCard(title: tr("لياقة القلب وسرعة المشي", "Cardio fitness & walking speed"), icon: "heart.circle.fill",
                          footnote: tr("VO2 Max تقدير لياقة قلبك من ساعة آبل، وسرعة مشيك متوسط اليوم. شرطة تعني بيانات غير متاحة بعد.", "VO2 Max is your Apple Watch cardio-fitness estimate; walking speed is today's average. A dash means no data yet.")) {
                    HStack(spacing: 14) {
                        BigStat(label: tr("لياقة القلب VO2 Max", "Cardio fitness VO2 Max"),
                                value: health.vo2Max.map { String(format: "%.1f", $0) } ?? "—", color: .red)
                        BigStat(label: tr("سرعة المشي", "Walking speed"),
                                value: health.walkingSpeedKmh.map {
                                    settings.useMiles
                                        ? String(format: "%.1f ", $0 * 0.621371) + tr("ميل/س", "mph")
                                        : String(format: "%.1f ", $0) + tr("كم/س", "km/h")
                                } ?? "—", color: .teal)
                    }
                    HStack(spacing: 14) {
                        BigStat(label: tr("متوسط النبض اليوم", "Average HR today"),
                                value: health.avgHeartRateToday.map { "\(Int($0.rounded())) " + tr("ن/د", "bpm") } ?? "—", color: .pink)
                        BigStat(label: tr("أعلى نبض اليوم", "Max HR today"),
                                value: health.maxHeartRateToday.map { "\(Int($0.rounded())) " + tr("ن/د", "bpm") } ?? "—", color: .orange)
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
                                            .foregroundStyle(.primary.opacity(0.88))
                                    }
                                    Text(settings.workoutLine(w))
                                        .font(.subheadline).foregroundStyle(.primary.opacity(0.90))
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    }
                }
                if settings.showWorkouts {
                    GlassCard(title: tr("تمارين الأسبوع", "Weekly workouts"), icon: "calendar.badge.checkmark",
                              footnote: tr("مجموع تمارينك آخر ٧ أيام وأنواعها ومتوسط سرعتها.",
                                           "Your last 7 days of workouts, their types and average pace.")) {
                        let totalDuration = health.workoutsWeek.reduce(0) { $0 + $1.duration }
                        let totalKcal = health.workoutsWeek.reduce(0) { $0 + $1.energyKcal }
                        let totalDistance = health.workoutsWeek.reduce(0) { $0 + $1.distanceMeters }
                        HStack(spacing: 14) {
                            BigStat(label: tr("عدد التمارين", "Workouts"), value: "\(health.workoutsWeek.count)", color: .green)
                            BigStat(label: tr("المدة الكلية", "Total duration"), value: Format.duration(totalDuration), color: .cyan)
                        }
                        HStack(spacing: 14) {
                            BigStat(label: tr("الحرق الكلي", "Total burn"), value: settings.energy(totalKcal), color: .red)
                            BigStat(label: tr("المسافة الكلية", "Total distance"), value: settings.distance(totalDistance), color: .orange)
                        }
                        let avgSpeed = StepClassifier.speedKmh(distanceMeters: totalDistance, duration: totalDuration)
                        BigStat(label: tr("متوسط سرعة التمارين", "Average workout pace"),
                                value: settings.useMiles
                                    ? String(format: "%.1f ", avgSpeed * 0.621371) + tr("ميل/س", "mph")
                                    : String(format: "%.1f ", avgSpeed) + tr("كم/س", "km/h"), color: .purple)
                        let types = Dictionary(grouping: health.workoutsWeek, by: \.name)
                            .map { (name: $0.key, count: $0.value.count) }
                            .sorted { $0.count > $1.count }
                        if types.isEmpty {
                            Text(tr("لا تمارين مسجلة هذا الأسبوع.", "No workouts recorded this week."))
                                .foregroundStyle(.primary.opacity(0.85))
                        } else {
                            ForEach(types, id: \.name) { t in
                                HStack {
                                    Text(t.name).font(.headline).foregroundStyle(.primary)
                                    Spacer()
                                    Text(tr("\(t.count) مرة", "\(t.count)x")).foregroundStyle(.primary.opacity(0.85))
                                }
                            }
                        }
                    }
                }
                ActivityAnalyticsCard(health: health, settings: settings)
                if settings.showWorkouts {
                    WorkoutAnalyticsCard(health: health, settings: settings)
                }
            }
            .padding(.horizontal, 18).padding(.top, 18).padding(.bottom, 112)
        }
        .scrollContentBackground(.hidden)
        .refreshable { await health.refresh(force: true) }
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
        if health.exerciseMinutesToday < Double(settings.exerciseGoalMinutes) {
            lines.append(tr("دقائق تمرينك \(Int(health.exerciseMinutesToday.rounded())) من \(settings.exerciseGoalMinutes)، أي حركة سريعة تنحسب.",
                            "Exercise minutes: \(Int(health.exerciseMinutesToday.rounded())) of \(settings.exerciseGoalMinutes). Any brisk movement counts."))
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
// MARK: - اختيار الثيم ومعاينته الحية
struct ThemeSwatch: View {
    let palette: QamarPalette
    let selected: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: 7) {
                ZStack {
                    Circle()
                        .fill(LinearGradient(colors: [palette.primary.color, palette.secondary.color, palette.accent.color],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 52, height: 52)
                        .overlay(Circle().stroke(.white.opacity(selected ? 0.95 : 0.35),
                                                 lineWidth: selected ? 3 : 1))
                        .shadow(color: palette.primary.color.opacity(0.55), radius: selected ? 10 : 4, y: 3)
                    if selected {
                        Image(systemName: "checkmark")
                            .font(.system(size: 20, weight: .black)).foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.4), radius: 3)
                    }
                }
                Text(tr(palette.arName, palette.enName))
                    .font(.caption.bold()).foregroundStyle(.primary)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(selected ? themePrimary.opacity(0.16) : Color.white.opacity(0.05),
                        in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18)
                .stroke(selected ? themeSecondary.opacity(0.8) : Color.white.opacity(0.12),
                        lineWidth: selected ? 1.6 : 0.8))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tr(palette.arName, palette.enName))
        .accessibilityAddTraits(selected ? AccessibilityTraits.isSelected : AccessibilityTraits())
    }
}

struct ThemePreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(tr("معاينة حية", "Live preview")).font(.subheadline.bold())
                .foregroundStyle(.primary.opacity(0.8))
            ZStack {
                LinearGradient(colors: currentPalette.bgDark.map(\.color),
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                Circle().fill(RadialGradient(colors: [themeAccent.opacity(0.55), .clear],
                                             center: .center, startRadius: 0, endRadius: 90))
                    .frame(width: 180, height: 180).offset(x: 90, y: -40)
                HStack(spacing: 14) {
                    ZStack {
                        Circle().stroke(.white.opacity(0.2), lineWidth: 9)
                        Circle().trim(from: 0, to: 0.82)
                            .stroke(LinearGradient(colors: [themePrimary, themeSecondary],
                                                   startPoint: .top, endPoint: .bottom),
                                    style: StrokeStyle(lineWidth: 9, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        Image(systemName: "moon.stars.fill").foregroundStyle(.white)
                    }
                    .frame(width: 72, height: 72)
                    VStack(alignment: .leading, spacing: 8) {
                        Capsule().fill(themeGradient).frame(width: 130, height: 14)
                        Capsule().fill(.white.opacity(0.35)).frame(width: 90, height: 10)
                        HStack(spacing: 6) {
                            ForEach(0..<4, id: \.self) { i in
                                Capsule()
                                    .fill(i == 1 ? themeSecondary.opacity(0.85) : Color.white.opacity(0.22))
                                    .frame(width: 34, height: 22)
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(16)
            }
            .frame(height: 118)
            .clipShape(RoundedRectangle(cornerRadius: 22))
            .overlay(RoundedRectangle(cornerRadius: 22)
                .stroke(LinearGradient(colors: [.white.opacity(0.8), themeSecondary.opacity(0.5)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing),
                        lineWidth: 1.2))
        }
    }
}


// MARK: - منتقي العمر لحساب زونات القلب
struct AgePickerRow: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var health: HealthKitManager
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker(tr("عمرك", "Your age"), selection: $settings.manualAge) {
                Text(tr("غير محدد (من تطبيق الصحة)", "Not set (from Health)")).tag(0)
                ForEach(10...100, id: \.self) { age in
                    Text(tr("\(age) سنة", "\(age) years")).tag(age)
                }
            }
            .pickerStyle(.menu)
            .foregroundStyle(.primary)
            .onChange(of: settings.manualAge) { _, newAge in
                // تحديث فوري لحدود المناطق، ثم إعادة حساب الدقائق بالخلفية
                if (10...100).contains(newAge) {
                    health.estimatedMaxHeartRate = Double(220 - newAge)
                    health.maxHeartRateFromAge = true
                    health.zoneAgeUsed = newAge
                    health.zoneAgeSource = "manual"
                }
                Task { await health.refresh(force: true) }
            }
            if settings.manualAge > 0 {
                Text(tr("العمر المستخدم: \(settings.manualAge) سنة • نبضك الأقصى التقديري: \(220 - settings.manualAge) ن/د (٢٢٠ ناقص العمر)، وحدود الزونات تتحدث فورًا.",
                        "Age used: \(settings.manualAge) • Estimated max HR: \(220 - settings.manualAge) bpm (220 minus age); zone bounds update instantly."))
                    .font(.footnote).foregroundStyle(.primary.opacity(0.80))
                    .fixedSize(horizontal: false, vertical: true)
            } else if let used = health.zoneAgeUsed {
                Text(tr("العمر المستخدم من تطبيق الصحة: \(used) سنة • نبضك الأقصى التقديري: \(Int(health.estimatedMaxHeartRate.rounded())) ن/د. حدّد عمرك هنا إن أردت حسابًا أدق لك.",
                        "Age from Health: \(used) • Estimated max HR: \(Int(health.estimatedMaxHeartRate.rounded())) bpm. Set your age here for a more personal calculation."))
                    .font(.footnote).foregroundStyle(.primary.opacity(0.80))
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(tr("حدّد عمرك عشان تنحسب زونات قلبك بشكل صحيح؛ بدون عمر نستخدم تقديرًا افتراضيًا \(Int(health.estimatedMaxHeartRate.rounded())) ن/د.",
                        "Set your age so your heart-rate zones are calculated correctly; without it we use a default estimate of \(Int(health.estimatedMaxHeartRate.rounded())) bpm."))
                    .font(.footnote).foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var health: HealthKitManager
    @State private var permissionMessage: String? = nil
    @State private var requestingPermissions = false
    @State private var refreshingData = false
    @State private var refreshMessage: String? = nil

    var body: some View {
        NavigationStack {
        ScrollView {
            LazyVStack(spacing: 18) {
                header(tr("الإعدادات", "Settings"), "gearshape.fill")
                GlassCard(title: tr("ألوان التطبيق", "App colors"), icon: "paintpalette.fill",
                          footnote: tr("اختر ثيمًا جاهزًا أو لونك الخاص، ويتغير شكل التطبيق كله فورًا ويُحفظ اختيارك على جهازك.",
                                       "Pick a ready theme or your own color; the whole app changes instantly and your choice is saved on your device.")) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 74), spacing: 12)], spacing: 14) {
                        ForEach(QamarThemes.all, id: \.id) { palette in
                            ThemeSwatch(palette: palette, selected: settings.themeID == palette.id) {
                                withAnimation(.easeInOut(duration: 0.35)) { settings.themeID = palette.id }
                            }
                        }
                    }
                    Divider()
                    ColorPicker(selection: Binding(
                        get: { Color(RGBColor(hex: settings.customColorHex) ?? RGBColor(0.55, 0.36, 0.96)) },
                        set: { newColor in
                            if let c = UIColor(newColor).cgColor.components, c.count >= 3 {
                                settings.customColorHex = RGBColor(Double(c[0]), Double(c[1]), Double(c[2])).hex
                                settings.themeID = "custom"
                            }
                        }),
                        supportsOpacity: false) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(tr("لوني الخاص", "My own color")).font(.headline).foregroundStyle(.primary)
                            Text(tr("اختر أي لون وسيبني التطبيق تدرجاته حوله",
                                    "Pick any color and the app builds its gradients around it"))
                                .font(.footnote).foregroundStyle(.primary.opacity(0.88))
                        }
                    }
                    if settings.themeID == "custom" {
                        Label(tr("الثيم الحالي: لونك الخاص", "Current theme: your own color"),
                              systemImage: "checkmark.circle.fill")
                            .font(.subheadline.bold()).foregroundStyle(themePrimary)
                    }
                    ThemePreview()
                }
                GlassCard(title: tr("عمرك وزونات القلب", "Your age & heart zones"), icon: "heart.circle.fill",
                          footnote: tr("مناطق نبض القلب تنحسب من نبضك الأقصى التقديري (٢٢٠ ناقص عمرك)، وتُستخدم بالقلب والتمرين والساعة. العمر يُحفظ على جهازك فقط.",
                                       "Heart-rate zones come from your estimated max HR (220 minus your age) and apply in Heart, workouts and the watch. Your age stays on your device only.")) {
                    AgePickerRow(settings: settings, health: health)
                }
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
                GlassCard(title: tr("أهداف التمرين والوقوف", "Exercise & stand goals"), icon: "figure.run",
                          footnote: tr("تظهر في حلقات النشاط وتحليل النشاط والتحديات والشارات.", "They drive the activity rings, activity analysis, challenges and badges.")) {
                    Stepper(value: $settings.exerciseGoalMinutes, in: 10...120, step: 5) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(tr("هدف دقائق التمرين اليومي", "Daily exercise minutes goal")).foregroundStyle(.primary)
                            Text(tr("\(settings.exerciseGoalMinutes) دقيقة", "\(settings.exerciseGoalMinutes) minutes"))
                                .font(.title3.bold()).foregroundStyle(.green)
                        }
                    }.tint(.green)
                    Stepper(value: $settings.standGoalHours, in: 6...16, step: 1) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(tr("هدف ساعات الوقوف اليومي", "Daily stand hours goal")).foregroundStyle(.primary)
                            Text(tr("\(settings.standGoalHours) ساعة", "\(settings.standGoalHours) hours"))
                                .font(.title3.bold()).foregroundStyle(.cyan)
                        }
                    }.tint(.cyan)
                }
                GlassCard(title: tr("العرض والاهتزاز", "Display & haptics"), icon: "chart.bar.fill",
                          footnote: tr("مدة رسم المقاييس تظهر في صفحة تفاصيل كل مقياس، والاهتزاز عند تبديل التبويبات.",
                                       "Chart range applies to each metric detail page; haptics fire when switching tabs.")) {
                    Picker(tr("مدة رسم المقاييس", "Metric chart range"), selection: $settings.chartDays) {
                        Text(tr("١٤ يومًا", "14 days")).tag(14)
                        Text(tr("٣٠ يومًا", "30 days")).tag(30)
                    }
                    .pickerStyle(.segmented)
                    Toggle(tr("الاهتزاز الخفيف عند التنقل", "Haptics when switching tabs"),
                           isOn: $settings.hapticsEnabled)
                        .tint(.cyan).foregroundStyle(.primary)
                }
                GlassCard(title: tr("الهدف الأسبوعي", "Weekly goal"), icon: "calendar.badge.checkmark",
                          footnote: tr("هدف خطوات الأسبوع يظهر في تبويب اليوم والسجل.", "The weekly step goal appears in Today and History.")) {
                    Stepper(value: $settings.weeklyStepGoal, in: 10000...200000, step: 5000) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(tr("هدف خطوات الأسبوع", "Weekly step goal")).foregroundStyle(.primary)
                            Text(tr("\(Format.number(Double(settings.weeklyStepGoal))) خطوة", "\(Format.number(Double(settings.weeklyStepGoal))) steps"))
                                .font(.title3.bold()).foregroundStyle(.green)
                        }
                    }.tint(.green)
                }
                VStack(spacing: 18) {
                GlassCard(title: tr("الأقسام الظاهرة", "Visible sections"), icon: "rectangle.3.group.fill",
                          footnote: tr("أخفِ أي قسم ما تحتاجه، ويبقى تبويب الإعدادات ظاهرًا دائمًا.", "Hide any section you do not need. Settings always stays visible.")) {
                    Toggle(tr("قسم النوم", "Sleep section"), isOn: $settings.showSleep).tint(.indigo)
                    Toggle(tr("قسم النشاط", "Activity section"), isOn: $settings.showActivity).tint(.green)
                    Toggle(tr("تمارين اليوم", "Today's workouts"), isOn: $settings.showWorkouts).tint(.orange)
                    Toggle(tr("قسم القلب والتنفس", "Heart & breathing section"), isOn: $settings.showHeart).tint(.red)
                    Toggle(tr("قسم الجسم", "Body section"), isOn: $settings.showBody).tint(.purple)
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
                }
                GlassCard(title: tr("صلاحيات الصحة", "Health permissions"), icon: "heart.fill",
                          footnote: tr("لازم كل الخيارات مفعّلة (النوم، الخطوات، السعرات، الطوابق، المسافة، التمارين) عشان تظهر كل البيانات.", "All options must be on (sleep, steps, calories, flights, distance, workouts) for all data to appear.")) {
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url) { ok in
                                if !ok {
                                    permissionMessage = tr("تعذّر فتح الإعدادات تلقائيًا، افتح إعدادات الآيفون ثم قمر ثم الصحة.",
                                                           "Could not open Settings automatically; open iPhone Settings, then Qamar, then Health.")
                                }
                            }
                        }
                    } label: {
                        Label(tr("فتح إعدادات التطبيق وصلاحيات الصحة", "Open app settings and health permissions"), systemImage: "arrow.up.forward.app.fill")
                            .font(.headline).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent).tint(.pink).controlSize(.large)
                    Button {
                        guard !requestingPermissions else { return }
                        requestingPermissions = true
                        permissionMessage = tr("جارٍ طلب الصلاحيات…", "Requesting permissions…")
                        Task {
                            let alreadyDecided = await health.requestAllPermissions()
                            requestingPermissions = false
                            permissionMessage = alreadyDecided
                                ? tr("كل الصلاحيات محسومة سابقًا فلا تظهر شاشة جديدة. عدّلها من الزر الأحمر فوق: إعدادات التطبيق ثم الصحة، وتأكد أن كل الخيارات مفعّلة.",
                                     "All permissions were already decided, so no new sheet appears. Edit them via the red button above: app settings, then Health, and make sure every option is on.")
                                : tr("تم طلب الصلاحيات وتحديث البيانات.", "Permissions requested and data refreshed.")
                        }
                    } label: {
                        HStack(spacing: 8) {
                            if requestingPermissions { ProgressView().tint(.white) }
                            Label(tr("إعادة طلب كل صلاحيات الصحة (النوم والخطوات والكل)", "Re-request all health permissions (sleep, steps & all)"), systemImage: "heart.text.square.fill")
                                .font(.headline)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent).tint(.indigo).controlSize(.large)
                    .disabled(requestingPermissions)
                    if let permissionMessage {
                        Text(permissionMessage)
                            .font(.subheadline.bold()).foregroundStyle(.cyan)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text(tr("إذا سبق منح بعض الصلاحيات فلن تظهر من جديد في الشاشة، وتقدر تعدّلها من إعدادات الصحة. تأكد أن النوم والخطوات مفعّلة.", "Previously granted permissions will not reappear in the sheet; edit them in Health settings. Make sure Sleep and Steps are on."))
                        .font(.footnote).foregroundStyle(.primary.opacity(0.88))
                    Button {
                        guard !refreshingData else { return }
                        refreshingData = true
                        refreshMessage = tr("جارٍ تحديث البيانات…", "Refreshing data…")
                        Task {
                            await health.refresh(force: true)
                            refreshingData = false
                            let time = Date().formatted(date: .omitted, time: .shortened)
                            refreshMessage = tr("تم التحديث \(time)", "Updated \(time)")
                        }
                    } label: {
                        HStack(spacing: 8) {
                            if refreshingData { ProgressView() }
                            Label(tr("تحديث البيانات الآن", "Refresh data now"), systemImage: "arrow.clockwise")
                                .font(.headline)
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered).tint(.primary).controlSize(.large)
                    .disabled(refreshingData)
                    if let refreshMessage {
                        Text(refreshMessage)
                            .font(.subheadline.bold()).foregroundStyle(.green)
                    }
                }
                GlassCard(title: tr("كل مميزات قمر", "All Qamar features"), icon: "list.star") {
                    Text(tr("التطبيق فيه \(FeatureCatalog.count) ميزة مرقمة، من النوم والقلب والتنفس إلى كل مقاييس جسمك.",
                            "The app has \(FeatureCatalog.count) numbered features, from sleep, heart and breathing to every body metric."))
                        .foregroundStyle(.primary)
                    NavigationLink {
                        FeaturesView()
                    } label: {
                        Label(tr("عرض كل المميزات", "View all features"), systemImage: "sparkles")
                            .font(.headline).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent).tint(.indigo).controlSize(.large)
                }
                GlassCard(title: tr("خصوصيتك: كل شي على جهازك", "Your privacy: everything stays on your device"),
                          icon: "lock.shield.fill") {
                    Label(tr("كل شي يشتغل على جهازك: البيانات من تطبيق الصحة وساعتك، والحسابات محليًا، والإعدادات على جهازك فقط.",
                             "Everything runs on your device: data comes from Health and your watch, calculations are local, and settings stay on your device."),
                          systemImage: "iphone").foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    Label(tr("لا خوادم، لا حسابات، لا تخزين سحابي، ولا يُرسَل أو يُخزَّن أي شي خارجيًا، ولا تتبّع ولا إعلانات.",
                             "No servers, no accounts, no cloud storage, and nothing is sent or stored externally. No tracking, no ads."),
                          systemImage: "network.slash").foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    Label(tr("بيانات الويدجت المشتركة مشفرة AES-GCM بمفتاح في Keychain، وإعداداتك محمية بتشفير جهازك وحماية ملفات iOS.",
                             "Shared widget data is AES-GCM encrypted with a Keychain key, and your settings are protected by your device encryption and iOS file protection."),
                          systemImage: "lock.fill").foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    Toggle(tr("قفل التطبيق بالبصمة أو الوجه", "Lock app with Face ID / Touch ID"),
                           isOn: $settings.biometricLockEnabled).tint(.cyan).foregroundStyle(.primary)
                    Toggle(tr("إخفاء المحتوى في مبدّل التطبيقات", "Hide content in the app switcher"),
                           isOn: $settings.hideInAppSwitcher).tint(.cyan).foregroundStyle(.primary)
                    NavigationLink {
                        PrivacyView()
                    } label: {
                        Label(tr("صفحة الخصوصية والتشفير", "Privacy & encryption page"), systemImage: "doc.text.magnifyingglass")
                            .font(.headline).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent).tint(.indigo).controlSize(.large)
                }
                VStack(spacing: 6) {
                    Text(tr("قمر • الإصدار ٣.١.١", "Qamar • Version 3.1.1"))
                        .font(.headline).foregroundStyle(.primary)
                    Text(tr("تم تصميمه وتطويره من قبل XPLZ", "Designed & developed by XPLZ"))
                        .font(.subheadline.bold()).foregroundStyle(.cyan)
                }
                .multilineTextAlignment(.center)
                    .font(.footnote).multilineTextAlignment(.center)
                    .foregroundStyle(.primary.opacity(0.65))
            }
            .padding(.horizontal, 18).padding(.top, 18).padding(.bottom, 112)
        }
        .scrollContentBackground(.hidden)
        }
    }
}



// MARK: - صفحة الخصوصية والتشفير
struct PrivacyView: View {
    var body: some View {
        ZStack {
            GlassBackground()
            ScrollView {
                LazyVStack(spacing: 18) {
                    header(tr("الخصوصية والتشفير", "Privacy & encryption"), "lock.shield.fill")
                    GlassCard(title: tr("كل شي على جهازك", "Everything stays on your device"), icon: "iphone",
                              footnote: tr("قمر لا يتصل بأي خادم: لا شبكة، لا حسابات، لا تخزين سحابي، لا تتبّع، لا إعلانات، ولا مكتبات تحليلات.",
                                           "Qamar never contacts a server: no network, no accounts, no cloud storage, no tracking, no ads, and no analytics libraries.")) {
                        Text(tr("يقرأ قمر بياناتك من تطبيق الصحة على هذا الجهاز فقط، ويحسب الدرجات والتحليلات محليًا. التمرين الذي تبدأه من التطبيق يُحفظ في تطبيق الصحة عند إنهائه، ولا يغادر أي شي جهازك.",
                                "Qamar reads your data from the Health app on this device only and computes scores and analyses locally. A workout you start in the app is saved to Health when you finish it, and nothing leaves your device."))
                            .font(.body).foregroundStyle(.primary).fixedSize(horizontal: false, vertical: true)
                    }
                    GlassCard(title: tr("التشفير عند السكون", "Encryption at rest"), icon: "lock.fill",
                              footnote: tr("بيانات HealthKit نفسها تحميها Apple بتشفير الجهاز وصلاحيات الصحة، ولا يستطيع قمر تغيير حمايتها.",
                                           "HealthKit data itself is protected by Apple with device encryption and Health permissions; Qamar cannot change that protection.")) {
                        Text(tr("بيانات الويدجت المشتركة (درجة النوم والخطوات والنبض والمنطقة) تُحفظ مشفرة AES-GCM بمفتاح عشوائي في Keychain لا يغادر الجهاز، وإن تعذّر Keychain المشترك تُحفظ بملف بحماية ملفات iOS الكاملة. إعداداتك وعمرك محليان ومحميان بتشفير جهازك. تقدر تفعّل قفل البصمة وإخفاء المحتوى في مبدّل التطبيقات من الإعدادات.",
                                "Shared widget data (sleep score, steps, heart rate and zone) is stored AES-GCM encrypted with a random Keychain key that never leaves the device; if shared Keychain is unavailable it falls back to a file with complete iOS file protection. Your settings and age are local and protected by your device encryption. You can enable the biometric lock and app-switcher hiding in Settings."))
                            .font(.body).foregroundStyle(.primary).fixedSize(horizontal: false, vertical: true)
                    }
                    GlassCard(title: tr("صلاحياتك وتحكمك", "Your permissions & control"), icon: "hand.raised.fill",
                              footnote: tr("الدرجات والتحليلات تقديرات إرشادية عامة وليست تشخيصًا أو علاجًا طبيًا.",
                                           "Scores and analyses are general guidance estimates, not medical diagnosis or treatment.")) {
                        Text(tr("تقدر تعدّل أو تلغي صلاحيات الصحة أي وقت من إعدادات النظام، وحذف التطبيق يحذف إعداداته وبيانات الويدجت المشفرة ومفتاحها من جهازك. بيانات الصحة نفسها تبقى تحت تحكمك في تطبيق الصحة.",
                                "You can change or revoke Health permissions anytime in system Settings, and deleting the app removes its settings, encrypted widget data and its key from your device. Your Health data itself remains under your control in the Health app."))
                            .font(.body).foregroundStyle(.primary).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, 18).padding(.top, 18).padding(.bottom, 112)
            }
            .scrollContentBackground(.hidden)
        }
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

// MARK: - اليوم: استشفاء وإجهاد وتحديات ومشاركة
struct HomeView: View {
    @ObservedObject var health: HealthKitManager
    @ObservedObject var settings: AppSettings
    var body: some View {
        ScrollView {
            LazyVStack(spacing: 18) {
                header(tr("قمر", "Qamar"), "moon.stars.fill")
                if !health.hasAnyData && !health.isLoading {
                    GlassCard(title: tr("لا توجد بيانات بعد", "No data yet"), icon: "applewatch",
                              footnote: tr("قمر يقرأ ما يصل إلى تطبيق الصحة على هذا الجهاز. إن كانت ساعتك أو تطبيقك الصحي يزامن مع الصحة فستظهر البيانات هنا تلقائيًا.",
                                           "Qamar reads whatever reaches the Health app on this device. If your watch or health app syncs to Health, its data will appear here automatically.")) {
                        EmptyState(message: tr("تأكد من منح صلاحيات الصحة، ولبس ساعتك وشحنها، وتفعيل تتبع النوم إن أردت بيانات النوم. يمكنك تعديل الصلاحيات من الإعدادات داخل قمر.",
                                               "Make sure Health permissions are granted, your watch is worn and charged, and sleep tracking is on if you want sleep data. You can adjust permissions in Qamar Settings."))
                    }
                }
                HStack(spacing: 12) {
                    quickStat("shoeprints.fill", .green,
                              tr("خطوات", "Steps"), Format.number(health.stepsToday))
                    quickStat("moon.zzz.fill", .indigo,
                              tr("نوم", "Sleep"),
                              health.lastNight.map { Format.duration($0.totalAsleep) } ?? "—")
                    quickStat("flame.fill", .red,
                              tr("سعرات نشطة", "Active kcal"),
                              Format.number(health.activeEnergyToday))
                }
                let sleepScore = health.lastNight.map { Insights.sleepScore($0, goalHours: settings.sleepGoalHours) }
                let recovery = RecoveryLogic.recoveryScore(sleepScore: sleepScore, hrv: health.hrvSDNN, restingHR: health.restingHeartRate)
                let strain = RecoveryLogic.strainScore(activeKcal: health.activeEnergyToday,
                                                       exerciseMinutes: health.exerciseMinutesToday,
                                                       steps: health.stepsToday)
                GlassCard(title: tr("استشفاؤك وجاهزيتك", "Recovery & readiness"), icon: "battery.100percent",
                          footnote: tr("تقدير من نومك وتقلب النبض ونبض الراحة مقارنة بخط أساس تقريبي، ليس تشخيصًا طبيًا.", "Estimated from sleep, HRV and resting heart rate vs an approximate baseline. Not a diagnosis.")) {
                    if let recovery {
                        ScoreRing(score: recovery)
                        Text(RecoveryLogic.recoveryLabel(recovery)).font(.title2.bold())
                            .foregroundStyle(.primary).frame(maxWidth: .infinity)
                    } else {
                        EmptyState(message: tr("لا توجد بيانات نوم أو نبض كافية لحساب الاستشفاء بعد.", "Not enough sleep or heart data to compute recovery yet."))
                    }
                    HStack(spacing: 14) {
                        BigStat(label: tr("درجة النوم", "Sleep score"), value: sleepScore.map { "\($0)" } ?? "—", color: .indigo)
                        BigStat(label: tr("إجهاد اليوم", "Today's strain"),
                                value: String(format: "%.1f", strain) + " • " + RecoveryLogic.strainLabel(strain), color: .orange)
                    }
                    ProgressBar(fraction: strain / 21, color: .orange)
                    Group {
                    Divider()
                    Text(tr("مكوّنات استشفائك", "Your recovery components")).font(.headline).foregroundStyle(.primary)
                    StatRow(label: tr("من نومك", "From sleep"),
                            value: sleepScore.map { "\($0)/100" } ?? "—", color: .indigo)
                    StatRow(label: tr("من تقلب النبض HRV", "From HRV"),
                            value: health.hrvSDNN.map { "\(Int($0.rounded())) " + tr("مللي ثانية", "ms") } ?? "—", color: .pink)
                    StatRow(label: tr("من نبض الراحة", "From resting heart rate"),
                            value: health.restingHeartRate.map { "\(Int($0.rounded())) " + tr("ن/د", "bpm") } ?? "—", color: .red)
                    if let recovery {
                        Text(strain >= 15 && recovery < 60
                             ? tr("إجهادك عالٍ واستشفاؤك منخفض، خذ اليوم خفيفًا.", "High strain with low recovery; take today easy.")
                             : tr("إجهادك متوازن مع استشفائك، كمل على نفس الإيقاع.", "Your strain balances your recovery; keep the rhythm."))
                            .font(.subheadline.bold()).foregroundStyle(.primary)
                    }
                    Text(tr("الإجهاد من ٢١، من سعراتك النشطة ودقائق تمرينك وخطواتك. وازن إجهادك مع استشفائك.", "Strain out of 21, from active calories, exercise minutes and steps. Balance strain with recovery."))
                        .font(.footnote).foregroundStyle(.primary.opacity(0.88))
                    }
                }
                GlassCard(title: tr("مناطق النبض اليوم", "Heart-rate zones today"), icon: "heart.fill",
                          footnote: tr("دقائق قضيتها في كل منطقة نبض اليوم من قراءات الساعة، حدود تقريبية.", "Minutes in each heart-rate zone today from watch readings. Approximate bounds.")) {
                    let names = (0..<5).map { i -> String in
                        let b = HeartZones.bpmBounds(zone: i,
                                                     maxHeartRate: health.estimatedMaxHeartRate)
                        return "\(HeartZones.zoneName(i)) • \(b.low)–\(b.high)"
                    }
                    let colors: [Color] = [.blue, .green, .yellow, .orange, .red]
                    ForEach(0..<5, id: \.self) { i in
                        VStack(spacing: 5) {
                            HStack {
                                Circle().fill(colors[i]).frame(width: 11, height: 11)
                                Text(names[i]).foregroundStyle(.primary).font(.headline)
                                Spacer()
                                Text(tr("\(Int(health.heartRateZonesMinutes[i].rounded())) د • \(percent(health.heartRateZonesMinutes[i] / max(1, health.heartRateZonesMinutes.reduce(0, +))))",
                                        "\(Int(health.heartRateZonesMinutes[i].rounded())) min • \(percent(health.heartRateZonesMinutes[i] / max(1, health.heartRateZonesMinutes.reduce(0, +))))"))
                                    .foregroundStyle(.primary).font(.headline)
                            }
                            ProgressBar(fraction: health.heartRateZonesMinutes[i] / max(1, health.heartRateZonesMinutes.max() ?? 1),
                                        color: colors[i])
                        }
                    }
                    HStack(spacing: 14) {
                        BigStat(label: tr("متوسط النبض", "Average HR"),
                                value: health.avgHeartRateToday.map { "\(Int($0.rounded())) " + tr("ن/د", "bpm") } ?? "—", color: .pink)
                        BigStat(label: tr("أعلى نبض", "Max HR"),
                                value: health.maxHeartRateToday.map { "\(Int($0.rounded())) " + tr("ن/د", "bpm") } ?? "—", color: .red)
                    }
                }
                GlassCard(title: tr("تحديات وأهداف الأسبوع", "Challenges & weekly goals"), icon: "trophy.fill") {
                    let weekSteps = health.weeklySteps.reduce(0) { $0 + $1.value }
                    BigStat(label: tr("خطوات الأسبوع", "Weekly steps"),
                            value: "\(Format.number(weekSteps)) / \(Format.number(Double(settings.weeklyStepGoal)))", color: .green)
                    ProgressBar(fraction: weekSteps / Double(max(1, settings.weeklyStepGoal)), color: .green)
                    let streak = Insights.stepStreak(days: health.monthlySteps, goal: settings.stepGoal)
                    let sleepStreak = health.allNights.reversed().prefix { $0.totalAsleep >= settings.sleepGoalHours * 3600 }.count
                    HStack(spacing: 14) {
                        BigStat(label: tr("سلسلة هدف الخطوات", "Step-goal streak"), value: tr("\(streak) يوم 🔥", "\(streak) days 🔥"), color: .orange)
                        BigStat(label: tr("سلسلة هدف النوم", "Sleep-goal streak"), value: tr("\(sleepStreak) ليلة 🌙", "\(sleepStreak) nights 🌙"), color: .indigo)
                    }
                    if let best = health.monthlySteps.max(by: { $0.value < $1.value }), best.value > 0 {
                        Text(tr("أفضل يوم خطوات آخر شهر: \(Format.number(best.value)) خطوة يوم \(best.date.formatted(date: .abbreviated, time: .omitted)) 🏆",
                                "Best step day last month: \(Format.number(best.value)) steps on \(best.date.formatted(date: .abbreviated, time: .omitted)) 🏆"))
                            .foregroundStyle(.primary).font(.headline)
                    }
                    if let bestNight = health.allNights.max(by: { $0.totalAsleep < $1.totalAsleep }) {
                        Text(tr("أطول ليلة نوم: \(Format.duration(bestNight.totalAsleep)) ليلة \(bestNight.nightDate.formatted(date: .abbreviated, time: .omitted)) 😴",
                                "Longest night: \(Format.duration(bestNight.totalAsleep)) on \(bestNight.nightDate.formatted(date: .abbreviated, time: .omitted)) 😴"))
                            .foregroundStyle(.primary).font(.headline)
                    }
                    Text(tr("تمارين هذا الأسبوع: \(health.workoutsWeek.count) تمرين", "Workouts this week: \(health.workoutsWeek.count)"))
                        .foregroundStyle(.primary).font(.headline)
                }
                GlassCard(title: tr("طاقة اليوم وانتظام نومك", "Today's energy & sleep regularity"), icon: "bolt.heart.fill",
                          footnote: tr("الطاقة من نومك واستشفائك وحركتك، والانتظام من ثبات موعدي نومك واستيقاظك آخر أسبوع.",
                                       "Energy from sleep, recovery and movement; regularity from bedtime and wake-time stability this week.")) {
                    HStack(spacing: 14) {
                        BigStat(label: tr("درجة طاقة اليوم", "Energy score"),
                                value: BodyAnalyzer.energyScore(sleepScore: sleepScore, recovery: recovery,
                                                                steps: health.stepsToday, stepGoal: settings.stepGoal)
                                    .map { "\($0)/100" } ?? "—", color: .yellow)
                        BigStat(label: tr("مؤشر انتظام النوم", "Sleep regularity"),
                                value: BodyAnalyzer.sleepRegularity(nights: health.weeklySleep)
                                    .map { "\($0)/100" } ?? "—", color: .indigo)
                    }
                    Text(BodyAnalyzer.energyLabel(BodyAnalyzer.energyScore(
                        sleepScore: sleepScore, recovery: recovery,
                        steps: health.stepsToday, stepGoal: settings.stepGoal)))
                        .font(.headline).foregroundStyle(.yellow)
                }
                ChallengesBadgesCard(health: health, settings: settings)
                GlassCard(title: tr("ملخصك للمشاركة", "Share your summary"), icon: "square.and.arrow.up") {
                    ShareLink(item: summaryText(recovery: recovery, sleepScore: sleepScore, strain: strain)) {
                        Label(tr("مشاركة ملخص اليوم", "Share today's summary"), systemImage: "square.and.arrow.up")
                            .font(.headline).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent).tint(.indigo).controlSize(.large)
                    ShareLink(item: weeklySummaryText()) {
                        Label(tr("تصدير ملخص الأسبوع", "Export weekly summary"), systemImage: "calendar.badge.plus")
                            .font(.headline).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered).tint(.cyan).controlSize(.large)
                    ShareLink(item: monthlySummaryText()) {
                        Label(tr("تصدير ملخص الشهر", "Export monthly summary"), systemImage: "calendar")
                            .font(.headline).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered).tint(.purple).controlSize(.large)
                }
            }
            .padding(.horizontal, 18).padding(.top, 18).padding(.bottom, 112)
        }
        .scrollContentBackground(.hidden)
        .refreshable { await health.refresh(force: true) }
    }
    private func quickStat(_ icon: String, _ color: Color, _ label: String, _ value: String) -> some View {
        VStack(spacing: 5) {
            Image(systemName: icon).font(.title3).foregroundStyle(color)
            Text(value).font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(.primary).lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(.caption).foregroundStyle(.primary.opacity(0.72))
        }
        .frame(maxWidth: .infinity).padding(.vertical, 14)
        .background(LinearGradient(colors: [.white.opacity(0.24), .white.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22)
            .stroke(LinearGradient(colors: [.white.opacity(0.7), color.opacity(0.35)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.1))
        .shadow(color: .black.opacity(0.25), radius: 12, y: 5)
    }
    private func summaryText(recovery: Int?, sleepScore: Int?, strain: Double) -> String {
        tr("""
        🌙 قمر — ملخص اليوم
        الاستشفاء: \(recovery.map(String.init) ?? "—")/١٠٠ • درجة النوم: \(sleepScore.map(String.init) ?? "—")/١٠٠
        الخطوات: \(Format.number(health.stepsToday)) • الإجهاد: \(String(format: "%.1f", strain))/٢١
        السعرات النشطة: \(settings.energy(health.activeEnergyToday))
        تم تصميمه وتطويره من قبل XPLZ
        """, """
        🌙 Qamar — Today's summary
        Recovery: \(recovery.map(String.init) ?? "—")/100 • Sleep score: \(sleepScore.map(String.init) ?? "—")/100
        Steps: \(Format.number(health.stepsToday)) • Strain: \(String(format: "%.1f", strain))/21
        Active calories: \(settings.energy(health.activeEnergyToday))
        Designed & developed by XPLZ
        """)
    }
    private func monthlySummaryText() -> String {
        let monthSteps = health.monthlySteps.reduce(0) { $0 + $1.value }
        let avgSleep = health.allNights.isEmpty ? 0
            : health.allNights.reduce(0) { $0 + $1.totalAsleep } / Double(health.allNights.count)
        return tr("""
        🌙 قمر — ملخص الشهر
        خطوات الشهر: \(Format.number(monthSteps)) • متوسط النوم: \(Format.duration(avgSleep))
        تمارين الشهر: \(health.workoutsMonth.count) تمرين • ليالٍ مسجلة: \(health.allNights.count)
        تم تصميمه وتطويره من قبل XPLZ
        """, """
        🌙 Qamar — Monthly summary
        Monthly steps: \(Format.number(monthSteps)) • Average sleep: \(Format.duration(avgSleep))
        Workouts this month: \(health.workoutsMonth.count) • Recorded nights: \(health.allNights.count)
        Designed & developed by XPLZ
        """)
    }
    private func weeklySummaryText() -> String {
        let weekSteps = health.weeklySteps.reduce(0) { $0 + $1.value }
        let avgSleep = health.weeklySleep.isEmpty ? 0
            : health.weeklySleep.reduce(0) { $0 + $1.totalAsleep } / Double(health.weeklySleep.count)
        return tr("""
        🌙 قمر — ملخص الأسبوع
        خطوات الأسبوع: \(Format.number(weekSteps)) • متوسط النوم: \(Format.duration(avgSleep))
        تمارين الأسبوع: \(health.workoutsWeek.count) تمرين
        تم تصميمه وتطويره من قبل XPLZ
        """, """
        🌙 Qamar — Weekly summary
        Weekly steps: \(Format.number(weekSteps)) • Average sleep: \(Format.duration(avgSleep))
        Workouts this week: \(health.workoutsWeek.count)
        Designed & developed by XPLZ
        """)
    }
}

// MARK: - السجل: تقويم شهري وتصفح أيام سابقة
struct HistoryView: View {
    @ObservedObject var health: HealthKitManager
    @ObservedObject var settings: AppSettings
    @State private var selectedNight: SleepNightSummary? = nil
    var body: some View {
        ScrollView {
            LazyVStack(spacing: 18) {
                header(tr("سجل آخر شهر", "Last month"), "calendar")
                GlassCard(title: tr("تقويم النوم", "Sleep calendar"), icon: "moon.fill",
                          footnote: tr("كل مربع ليلة، وكل ما زاد اللون كان نومك أطول. اضغط ليلة لعرض تفاصيلها.", "Each square is a night; stronger color means longer sleep. Tap a night for details.")) {
                    if health.allNights.isEmpty {
                        EmptyState(message: tr("لا توجد ليالٍ مسجلة بعد.", "No recorded nights yet."))
                    } else {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 7), spacing: 8) {
                            ForEach(health.allNights.suffix(35), id: \.nightDate) { night in
                                Button { selectedNight = night } label: {
                                    VStack(spacing: 2) {
                                        Text("\(Calendar.current.component(.day, from: night.nightDate))")
                                            .font(.caption.bold())
                                        Text(String(format: "%.1f", night.totalAsleep / 3600))
                                            .font(.caption2)
                                    }
                                    .frame(maxWidth: .infinity).padding(.vertical, 8)
                                    .background(Color.indigo.opacity(0.15 + 0.75 * SleepAnalyzer.heatFraction(value: night.totalAsleep, goal: settings.sleepGoalHours * 3600)),
                                                in: RoundedRectangle(cornerRadius: 12))
                                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(.white.opacity(0.35), lineWidth: 0.8))
                                    .foregroundStyle(.white)
                                }
                            }
                        }
                        if let n = selectedNight {
                            Divider()
                            Text(tr("ليلة \(n.nightDate.formatted(date: .abbreviated, time: .omitted)): نوم \(Format.duration(n.totalAsleep))، كفاءة \(percent(n.efficiency))، عميق \(Format.duration(n.deep))، أحلام \(Format.duration(n.rem))، درجة \(Insights.sleepScore(n, goalHours: settings.sleepGoalHours))/١٠٠",
                                    "Night of \(n.nightDate.formatted(date: .abbreviated, time: .omitted)): \(Format.duration(n.totalAsleep)) sleep, \(percent(n.efficiency)) efficiency, deep \(Format.duration(n.deep)), REM \(Format.duration(n.rem)), score \(Insights.sleepScore(n, goalHours: settings.sleepGoalHours))/100"))
                                .foregroundStyle(.primary).font(.headline)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                GlassCard(title: tr("تقويم الخطوات", "Steps calendar"), icon: "shoeprints.fill",
                          footnote: tr("كل مربع يوم وعدد خطواته بالألف، واللون الأقوى خطوات أكثر.", "Each square is a day with steps in thousands; stronger color means more steps.")) {
                    if health.monthlySteps.isEmpty {
                        EmptyState(message: tr("لا توجد خطوات مسجلة بعد.", "No recorded steps yet."))
                    } else {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 7), spacing: 8) {
                            ForEach(health.monthlySteps) { day in
                                VStack(spacing: 2) {
                                    Text("\(Calendar.current.component(.day, from: day.date))").font(.caption.bold())
                                    Text(String(format: "%.1fk", day.value / 1000)).font(.caption2)
                                }
                                .frame(maxWidth: .infinity).padding(.vertical, 8)
                                .background(Color.green.opacity(0.12 + 0.78 * SleepAnalyzer.heatFraction(value: day.value, goal: Double(max(1, settings.stepGoal)))),
                                            in: RoundedRectangle(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(.white.opacity(0.35), lineWidth: 0.8))
                                .foregroundStyle(.white)
                            }
                        }
                        let avg = health.monthlySteps.reduce(0) { $0 + $1.value } / Double(max(1, health.monthlySteps.count))
                        Text(tr("متوسط خطواتك آخر شهر: \(Format.number(avg)) خطوة يوميًا", "Monthly average: \(Format.number(avg)) steps/day"))
                            .foregroundStyle(.primary).font(.headline)
                    }
                }
                GlassCard(title: tr("لياليك السابقة", "Previous nights"), icon: "list.bullet") {
                    ForEach(Array(health.allNights.suffix(14).reversed()), id: \.nightDate) { night in
                        HStack {
                            Text(night.nightDate.formatted(date: .abbreviated, time: .omitted))
                                .foregroundStyle(.primary)
                            Spacer()
                            Text("\(Format.duration(night.totalAsleep)) • \(Insights.sleepScore(night, goalHours: settings.sleepGoalHours))/100")
                                .foregroundStyle(.primary).bold()
                        }
                        .padding(.vertical, 3)
                    }
                }
                RecordsTrendsCard(health: health, settings: settings)
                WeekdayCorrelationCard(health: health, settings: settings)
            }
            .padding(.horizontal, 18).padding(.top, 18).padding(.bottom, 112)
        }
        .scrollContentBackground(.hidden)
        .refreshable { await health.refresh(force: true) }
    }
}
