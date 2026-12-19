import SwiftUI
import HealthKit

// MARK: - قمر على الساعة: نوم وخطوات ونبض ومنطقة وتمرين حي
@main
struct QamarWatchApp: App {
    var body: some Scene {
        WindowGroup { WatchHomeView() }
    }
}

enum WatchZones {
    static let colors: [Color] = [.blue, .green, .yellow, .orange, .red]
    static func index(bpm: Double, maxHeartRate: Double) -> Int {
        guard maxHeartRate > 0 else { return 0 }
        switch bpm / maxHeartRate * 100 {
        case ..<60: return 0
        case ..<70: return 1
        case ..<80: return 2
        case ..<90: return 3
        default: return 4
        }
    }
    static func name(_ zone: Int) -> String {
        ["إحماء", "خفيف", "هوائي", "عتبة", "أقصى"][min(4, max(0, zone))]
    }
}

@MainActor
final class WatchHealth: ObservableObject {
    @Published var stepsToday: Double = 0
    @Published var sleepHours: Double? = nil
    @Published var latestBpm: Double? = nil
    @Published var authorized = false
    let store = HKHealthStore()
    var estimatedMax: Double = 190

    func requestAndLoad() async {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        var read: Set<HKObjectType> = [HKObjectType.workoutType()]
        for id: HKQuantityTypeIdentifier in [.stepCount, .heartRate, .activeEnergyBurned] {
            if let t = HKObjectType.quantityType(forIdentifier: id) { read.insert(t) }
        }
        if let sleep = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) {
            read.insert(sleep)
        }
        if let dob = HKObjectType.characteristicType(forIdentifier: .dateOfBirth) {
            read.insert(dob)
        }
        try? await store.requestAuthorization(
            toShare: [HKObjectType.workoutType(),
                      HKQuantityType(.heartRate), HKQuantityType(.activeEnergyBurned)],
            read: read)
        authorized = true
        let manualAge = UserDefaults(suiteName: "group.com.ayoub.sleepsteps")?
            .object(forKey: "manualAge") as? Int ?? 0
        if (10...100).contains(manualAge) {
            estimatedMax = Double(220 - manualAge)
        } else if let dob = try? store.dateOfBirthComponents().date,
           let age = Calendar.current.dateComponents([.year], from: dob, to: Date()).year,
           age > 5, age < 110 {
            estimatedMax = Double(220 - age)
        }
        await load()
    }

    func load() async {
        let todayStart = Calendar.current.startOfDay(for: Date())
        stepsToday = await sum(.stepCount, unit: .count(), from: todayStart)
        latestBpm = await latest(.heartRate,
                                 unit: HKUnit.count().unitDivided(by: .minute()))
        sleepHours = await lastNightSleepHours()
    }

    private func sum(_ id: HKQuantityTypeIdentifier, unit: HKUnit, from: Date) async -> Double {
        guard let type = HKObjectType.quantityType(forIdentifier: id) else { return 0 }
        let predicate = HKQuery.predicateForSamples(withStart: from, end: Date(),
                                                    options: .strictStartDate)
        return await withCheckedContinuation { cont in
            let q = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: predicate,
                                      options: .cumulativeSum) { _, stats, _ in
                cont.resume(returning: stats?.sumQuantity()?.doubleValue(for: unit) ?? 0)
            }
            store.execute(q)
        }
    }

    private func latest(_ id: HKQuantityTypeIdentifier, unit: HKUnit) async -> Double? {
        guard let type = HKObjectType.quantityType(forIdentifier: id) else { return nil }
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)
        return await withCheckedContinuation { cont in
            let q = HKSampleQuery(sampleType: type, predicate: nil,
                                  limit: 1, sortDescriptors: [sort]) { _, r, _ in
                cont.resume(returning: (r as? [HKQuantitySample])?.first?
                    .quantity.doubleValue(for: unit))
            }
            store.execute(q)
        }
    }

    private func lastNightSleepHours() async -> Double? {
        guard let type = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else { return nil }
        let start = Calendar.current.date(byAdding: .day, value: -2, to: Date()) ?? Date()
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(),
                                                    options: .strictStartDate)
        let samples: [HKCategorySample] = await withCheckedContinuation { cont in
            let q = HKSampleQuery(sampleType: type, predicate: predicate,
                                  limit: HKObjectQueryNoLimit, sortDescriptors: nil) { _, r, _ in
                cont.resume(returning: (r as? [HKCategorySample]) ?? [])
            }
            store.execute(q)
        }
        // آخر ليلة: عينات النوم الفعلي (أساسي/عميق/أحلام) خلال آخر ٢٤ ساعة
        let cutoff = Date().addingTimeInterval(-24 * 3600)
        let asleep = samples.filter {
            $0.endDate > cutoff &&
            [HKCategoryValueSleepAnalysis.asleepCore.rawValue,
             HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
             HKCategoryValueSleepAnalysis.asleepREM.rawValue,
             HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue].contains($0.value)
        }
        guard !asleep.isEmpty else { return nil }
        return asleep.reduce(0) { $0 + $1.endDate.timeIntervalSince($1.startDate) } / 3600
    }
}

// MARK: - تمرين حي على الساعة
@MainActor
final class WatchWorkout: NSObject, ObservableObject {
    @Published var running = false
    @Published var bpm: Double? = nil
    @Published var zoneSeconds: [Double] = [0, 0, 0, 0, 0]
    @Published var startDate: Date? = nil
    @Published var finishedSummary: String? = nil
    var maxHeartRate: Double = 190

    private let store = HKHealthStore()
    private var session: HKWorkoutSession?
    private var builder: HKLiveWorkoutBuilder?
    private var lastTick: Date?

    func start(activity: HKWorkoutActivityType) {
        let config = HKWorkoutConfiguration()
        config.activityType = activity
        config.locationType = .outdoor
        do {
            let session = try HKWorkoutSession(healthStore: store, configuration: config)
            let builder = session.associatedWorkoutBuilder()
            builder.dataSource = HKLiveWorkoutDataSource(healthStore: store,
                                                         workoutConfiguration: config)
            session.delegate = self
            builder.delegate = self
            self.session = session
            self.builder = builder
            zoneSeconds = [0, 0, 0, 0, 0]
            bpm = nil
            finishedSummary = nil
            startDate = Date()
            lastTick = Date()
            session.startActivity(with: Date())
            builder.beginCollection(withStart: Date()) { _, _ in }
            running = true
        } catch {
            finishedSummary = "تعذّر بدء التمرين"
        }
    }

    func end() {
        guard let session, let builder else { return }
        running = false
        session.end()
        builder.endCollection(withEnd: Date()) { [weak self] _, _ in
            builder.finishWorkout { _, _ in
                Task { @MainActor in
                    guard let self else { return }
                    let dominant = self.zoneSeconds.enumerated()
                        .max { $0.element < $1.element }?.offset ?? 0
                    self.finishedSummary = "حُفظ التمرين ✓ أكثر وقتك: منطقة \(WatchZones.name(dominant))"
                    self.session = nil
                    self.builder = nil
                }
            }
        }
    }

    fileprivate func ingest(bpm newBpm: Double) {
        let now = Date()
        if let lastTick {
            let zone = WatchZones.index(bpm: newBpm, maxHeartRate: maxHeartRate)
            zoneSeconds[zone] += min(now.timeIntervalSince(lastTick), 30)
        }
        lastTick = now
        bpm = newBpm
    }
}

extension WatchWorkout: HKWorkoutSessionDelegate {
    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession,
                                    didChangeTo toState: HKWorkoutSessionState,
                                    from fromState: HKWorkoutSessionState,
                                    date: Date) {}
    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession,
                                    didFailWithError error: Error) {}
}

extension WatchWorkout: HKLiveWorkoutBuilderDelegate {
    nonisolated func workoutBuilderDidCollectEvent(_ workoutBuilder: HKLiveWorkoutBuilder) {}
    nonisolated func workoutBuilder(_ workoutBuilder: HKLiveWorkoutBuilder,
                                    didCollectDataOf collectedTypes: Set<HKSampleType>) {
        guard let type = HKObjectType.quantityType(forIdentifier: .heartRate),
              collectedTypes.contains(type),
              let stats = workoutBuilder.statistics(for: type),
              let quantity = stats.mostRecentQuantity() else { return }
        let bpm = quantity.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
        Task { @MainActor in self.ingest(bpm: bpm) }
    }
}

struct WatchHomeView: View {
    @StateObject private var health = WatchHealth()
    @StateObject private var workout = WatchWorkout()
    @State private var sportIndex = 1
    private let sports: [(name: String, icon: String, activity: HKWorkoutActivityType)] = [
        ("مشي", "figure.walk", .walking),
        ("ركض", "figure.run", .running),
        ("دراجة", "bicycle", .cycling),
        ("قوة", "dumbbell.fill", .traditionalStrengthTraining),
        ("كرة قدم", "soccerball", .soccer),
        ("هيت", "flame.fill", .highIntensityIntervalTraining),
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                Label("قمر", systemImage: "moon.stars.fill")
                    .font(.headline).foregroundStyle(.yellow)
                if workout.running {
                    liveWorkout
                } else {
                    summaryCards
                    Picker("الرياضة", selection: $sportIndex) {
                        ForEach(Array(sports.enumerated()), id: \.offset) { i, sport in
                            Label(sport.name, systemImage: sport.icon).tag(i)
                        }
                    }
                    .frame(height: 64)
                    Button {
                        workout.maxHeartRate = health.estimatedMax
                        workout.start(activity: sports[sportIndex].activity)
                    } label: {
                        Label("ابدأ التمرين", systemImage: "play.fill")
                            .font(.headline)
                    }
                    .tint(.green)
                    if let summary = workout.finishedSummary {
                        Text(summary).font(.footnote).foregroundStyle(.green)
                            .multilineTextAlignment(.center)
                    }
                }
            }
            .padding(.horizontal, 4)
        }
        .task { await health.requestAndLoad() }
    }

    private var summaryCards: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                statCard(icon: "moon.zzz.fill", color: .indigo,
                         value: health.sleepHours.map { String(format: "%.1f س", $0) } ?? "—",
                         label: "نومك")
                statCard(icon: "shoeprints.fill", color: .green,
                         value: "\(Int(health.stepsToday))", label: "خطوات")
            }
            if let bpm = health.latestBpm {
                let zone = WatchZones.index(bpm: bpm, maxHeartRate: health.estimatedMax)
                statCard(icon: "heart.fill", color: WatchZones.colors[zone],
                         value: "\(Int(bpm.rounded())) ن/د",
                         label: "منطقة \(WatchZones.name(zone))")
            } else {
                statCard(icon: "heart.slash", color: .gray,
                         value: "—", label: "لا قراءة نبض بعد")
            }
        }
    }

    private func statCard(icon: String, color: Color, value: String, label: String) -> some View {
        VStack(spacing: 3) {
            Image(systemName: icon).foregroundStyle(color)
            Text(value).font(.headline).minimumScaleFactor(0.6).lineLimit(1)
            Text(label).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 8)
        .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
    }

    private var liveWorkout: some View {
        VStack(spacing: 8) {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                Text(clock(context.date.timeIntervalSince(workout.startDate ?? context.date)))
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .monospacedDigit()
            }
            if let bpm = workout.bpm {
                let zone = WatchZones.index(bpm: bpm, maxHeartRate: workout.maxHeartRate)
                Text("\(Int(bpm.rounded())) ن/د")
                    .font(.title2.bold()).foregroundStyle(WatchZones.colors[zone])
                Text("منطقة \(WatchZones.name(zone))")
                    .font(.headline).foregroundStyle(WatchZones.colors[zone])
            } else {
                Text("بانتظار قراءة النبض…").font(.footnote).foregroundStyle(.orange)
            }
            ForEach(0..<5, id: \.self) { i in
                HStack(spacing: 6) {
                    Circle().fill(WatchZones.colors[i]).frame(width: 8, height: 8)
                    Text(WatchZones.name(i)).font(.caption)
                    Spacer()
                    Text(clock(workout.zoneSeconds[i]))
                        .font(.caption.bold()).monospacedDigit()
                        .foregroundStyle(WatchZones.colors[i])
                }
            }
            Button(role: .destructive) { workout.end() } label: {
                Label("إنهاء وحفظ", systemImage: "stop.fill").font(.headline)
            }
            .tint(.red)
        }
    }

    private func clock(_ seconds: TimeInterval) -> String {
        let total = Int(max(0, seconds).rounded())
        return String(format: "%d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
    }
}
