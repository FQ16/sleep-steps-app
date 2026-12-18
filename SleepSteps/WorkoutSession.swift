import SwiftUI
import HealthKit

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

struct WorkoutSport: Identifiable, Equatable {
    let id: String
    let ar: String
    let en: String
    let icon: String
    let activity: HKWorkoutActivityType
    var title: String { tr(ar, en) }
    static let all: [WorkoutSport] = [
        WorkoutSport(id: "walking", ar: "مشي", en: "Walking", icon: "figure.walk", activity: .walking),
        WorkoutSport(id: "running", ar: "ركض", en: "Running", icon: "figure.run", activity: .running),
        WorkoutSport(id: "cycling", ar: "دراجة", en: "Cycling", icon: "bicycle", activity: .cycling),
        WorkoutSport(id: "swimming", ar: "سباحة", en: "Swimming", icon: "figure.pool.swim", activity: .swimming),
        WorkoutSport(id: "strength", ar: "قوة", en: "Strength", icon: "dumbbell.fill", activity: .traditionalStrengthTraining),
        WorkoutSport(id: "soccer", ar: "كرة قدم", en: "Soccer", icon: "soccerball", activity: .soccer),
        WorkoutSport(id: "hiking", ar: "مشي جبلي", en: "Hiking", icon: "figure.hiking", activity: .hiking),
        WorkoutSport(id: "hiit", ar: "هيت", en: "HIIT", icon: "flame.fill", activity: .highIntensityIntervalTraining),
        WorkoutSport(id: "yoga", ar: "يوغا", en: "Yoga", icon: "figure.yoga", activity: .yoga),
        WorkoutSport(id: "stairs", ar: "درج", en: "Stairs", icon: "figure.stairs", activity: .stairClimbing),
        WorkoutSport(id: "rowing", ar: "تجديف", en: "Rowing", icon: "figure.rower", activity: .rowing),
        WorkoutSport(id: "other", ar: "أخرى", en: "Other", icon: "figure.mixed.cardio", activity: .other),
    ]
}

// MARK: - مدير جلسة التمرين
@MainActor
final class WorkoutSessionManager: ObservableObject {
    enum Phase { case idle, running, paused, finished }
    @Published var phase: Phase = .idle
    @Published var sport: WorkoutSport = WorkoutSport.all[1]
    @Published var currentBpm: Double? = nil
    @Published var lastSampleDate: Date? = nil
    @Published var zoneSeconds: [Double] = [0, 0, 0, 0, 0]
    @Published var summaryText: String? = nil
    @Published var saveFailed = false

    private(set) var startDate: Date? = nil
    private var pausedAccumulated: TimeInterval = 0
    private var pauseStart: Date? = nil
    private var lastPollDate: Date? = nil
    private var pollTask: Task<Void, Never>? = nil
    private let store = HKHealthStore()
    var maxHeartRate: Double = 190

    func elapsed(now: Date = Date()) -> TimeInterval {
        WorkoutSessionLogic.elapsed(start: startDate,
                                    pausedAccumulated: pausedAccumulated,
                                    pauseStart: pauseStart, now: now)
    }

    func start() {
        startDate = Date()
        pausedAccumulated = 0
        pauseStart = nil
        zoneSeconds = [0, 0, 0, 0, 0]
        currentBpm = nil
        lastSampleDate = nil
        summaryText = nil
        saveFailed = false
        lastPollDate = Date()
        phase = .running
        Task { await requestWritePermission() }
        startPolling()
    }

    func pause() {
        guard phase == .running else { return }
        pauseStart = Date()
        phase = .paused
        pollTask?.cancel()
    }

    func resume() {
        guard phase == .paused, let pauseStart else { return }
        pausedAccumulated += Date().timeIntervalSince(pauseStart)
        self.pauseStart = nil
        lastPollDate = Date()
        phase = .running
        startPolling()
    }

    func finish() {
        guard let startDate, phase == .running || phase == .paused else { return }
        let end = Date()
        let duration = elapsed(now: end)
        pollTask?.cancel()
        phase = .finished
        let dominant = HeartZones.dominantZoneName(zoneSeconds)
        summaryText = tr("انتهى تمرين \(sport.title): \(WorkoutSessionLogic.clockText(duration))، وأكثر وقتك كان في \(dominant).",
                         "\(sport.title) finished: \(WorkoutSessionLogic.clockText(duration)), mostly in \(dominant).")
        Task { await saveWorkout(start: startDate, end: end) }
    }

    func reset() {
        pollTask?.cancel()
        phase = .idle
        startDate = nil
        summaryText = nil
    }

    private func requestWritePermission() async {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        try? await store.requestAuthorization(toShare: [HKObjectType.workoutType()], read: [])
    }

    private func saveWorkout(start: Date, end: Date) async {
        guard HKHealthStore.isHealthDataAvailable() else { saveFailed = true; return }
        let config = HKWorkoutConfiguration()
        config.activityType = sport.activity
        let builder = HKWorkoutBuilder(healthStore: store, configuration: config, device: nil)
        do {
            try await builder.beginCollection(at: start)
            try await builder.endCollection(at: end)
            _ = try await builder.finishWorkout()
        } catch {
            saveFailed = true
        }
    }

    /// تحديث خفيف كل ٥ ثوانٍ: أحدث عينة نبض من الساعة إن وُجدت
    private func startPolling() {
        pollTask?.cancel()
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.pollHeartRate()
                try? await Task.sleep(nanoseconds: 5_000_000_000)
            }
        }
    }

    private func pollHeartRate() async {
        guard phase == .running,
              let type = HKObjectType.quantityType(forIdentifier: .heartRate) else { return }
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)
        let sample: HKQuantitySample? = await withCheckedContinuation { cont in
            let q = HKSampleQuery(sampleType: type, predicate: nil,
                                  limit: 1, sortDescriptors: [sort]) { _, r, _ in
                cont.resume(returning: (r as? [HKQuantitySample])?.first)
            }
            store.execute(q)
        }
        let now = Date()
        if let sample {
            let bpm = sample.quantity.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
            currentBpm = bpm
            lastSampleDate = sample.startDate
            if let lastPollDate, now.timeIntervalSince(sample.startDate) < 90 {
                zoneSeconds = WorkoutSessionLogic.addingZoneSeconds(
                    zoneSeconds, bpm: bpm,
                    seconds: now.timeIntervalSince(lastPollDate),
                    maxHeartRate: maxHeartRate)
            }
        }
        lastPollDate = now
    }
}

extension HeartZones {
    static func dominantZoneName(_ zoneSeconds: [Double]) -> String {
        guard let max = zoneSeconds.max(), max > 0,
              let idx = zoneSeconds.firstIndex(of: max) else {
            return tr("لا منطقة مسجلة", "no recorded zone")
        }
        return zoneName(idx)
    }
}

// MARK: - بطاقة بدء تمرين
struct WorkoutSessionCard: View {
    @ObservedObject var health: HealthKitManager
    @StateObject private var session = WorkoutSessionManager()
    private let colors: [Color] = [.blue, .green, .yellow, .orange, .red]

    var body: some View {
        GlassCard(title: tr("ابدأ تمرينك", "Start your workout"), icon: "figure.run.circle.fill",
                  footnote: tr("بدء التمرين من الآيفون لا يشغّل تمرين الساعة نفسه. النبض الحي ومنطقته يظهران إذا ساعتك تسجّل قراءات، وعند الإنهاء يُحفظ التمرين في تطبيق الصحة.",
                               "Starting here does not start a workout on your watch. Live heart rate and zone appear while your watch records readings, and finishing saves the workout to Health.")) {
            if session.phase == .idle || session.phase == .finished {
                Text(tr("اختر رياضتك:", "Choose your sport:"))
                    .font(.headline).foregroundStyle(.primary)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(WorkoutSport.all) { sport in
                            Button { session.sport = sport } label: {
                                VStack(spacing: 5) {
                                    Image(systemName: sport.icon).font(.title3)
                                    Text(sport.title).font(.caption.bold())
                                }
                                .foregroundStyle(session.sport == sport ? .white : .primary)
                                .padding(.horizontal, 14).padding(.vertical, 10)
                                .background(session.sport == sport
                                            ? AnyShapeStyle(LinearGradient(colors: [.indigo, .cyan],
                                                                           startPoint: .topLeading,
                                                                           endPoint: .bottomTrailing))
                                            : AnyShapeStyle(Color.white.opacity(0.14)),
                                            in: RoundedRectangle(cornerRadius: 16))
                                .overlay(RoundedRectangle(cornerRadius: 16)
                                    .stroke(.white.opacity(0.35), lineWidth: 0.8))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                if let summary = session.summaryText {
                    Text(summary).font(.headline).foregroundStyle(.green)
                        .fixedSize(horizontal: false, vertical: true)
                    if session.saveFailed {
                        Text(tr("تعذّر حفظ التمرين في الصحة، تأكد من صلاحية الكتابة.",
                                "Could not save to Health; check the write permission."))
                            .font(.footnote).foregroundStyle(.orange)
                    }
                }
                Button {
                    session.maxHeartRate = health.estimatedMaxHeartRate
                    session.start()
                } label: {
                    Label(tr("بدء \(session.sport.title)", "Start \(session.sport.title)"),
                          systemImage: "play.fill")
                        .font(.headline).frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent).tint(.green).controlSize(.large)
            } else {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    VStack(spacing: 12) {
                        Text(session.sport.title).font(.headline).foregroundStyle(.primary)
                        Text(WorkoutSessionLogic.clockText(session.elapsed(now: context.date)))
                            .font(.system(size: 54, weight: .bold, design: .rounded))
                            .foregroundStyle(.primary).monospacedDigit()
                        liveZone(now: context.date)
                    }
                    .frame(maxWidth: .infinity)
                }
                ForEach(0..<5, id: \.self) { i in
                    HStack(spacing: 8) {
                        Circle().fill(colors[i]).frame(width: 11, height: 11)
                        Text(HeartZones.zoneName(i)).font(.subheadline).foregroundStyle(.primary)
                        Spacer()
                        Text(WorkoutSessionLogic.clockText(session.zoneSeconds[i]))
                            .font(.subheadline.bold()).foregroundStyle(colors[i]).monospacedDigit()
                    }
                }
                HStack(spacing: 12) {
                    if session.phase == .running {
                        Button { session.pause() } label: {
                            Label(tr("إيقاف مؤقت", "Pause"), systemImage: "pause.fill")
                                .font(.headline).frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent).tint(.orange).controlSize(.large)
                    } else {
                        Button { session.resume() } label: {
                            Label(tr("استئناف", "Resume"), systemImage: "play.fill")
                                .font(.headline).frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent).tint(.green).controlSize(.large)
                    }
                    Button { session.finish() } label: {
                        Label(tr("إنهاء", "Finish"), systemImage: "stop.fill")
                            .font(.headline).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent).tint(.red).controlSize(.large)
                }
            }
        }
    }

    @ViewBuilder
    private func liveZone(now: Date) -> some View {
        if let bpm = session.currentBpm, let date = session.lastSampleDate,
           now.timeIntervalSince(date) < 90 {
            let zone = HeartZones.zoneIndex(bpm: bpm, maxHeartRate: session.maxHeartRate)
            VStack(spacing: 3) {
                Text("\(Int(bpm.rounded())) " + tr("ن/د", "bpm"))
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(colors[zone])
                Text(HeartZones.zoneName(zone))
                    .font(.headline.bold()).foregroundStyle(colors[zone])
            }
        } else {
            Label(tr("لا قراءات نبض حديثة من الساعة. شغّل تمرينًا من ساعتك أو تأكد أنها على معصمك.",
                     "No recent heart-rate readings from your watch. Start a workout on the watch or check it is on your wrist."),
                  systemImage: "applewatch.slash")
                .font(.subheadline).foregroundStyle(.orange)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
