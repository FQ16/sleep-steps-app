import Foundation
import HealthKit

struct DayValue: Identifiable, Equatable, DayValueLike {
    var id: Double { date.timeIntervalSince1970 }
    let date: Date
    let value: Double
}

struct WorkoutInfo: Identifiable {
    let id = UUID()
    let name: String
    let start: Date
    let duration: TimeInterval
    let distanceMeters: Double
    let energyKcal: Double
    var speedKmh: Double { StepClassifier.speedKmh(distanceMeters: distanceMeters, duration: duration) }
}

@MainActor
final class HealthKitManager: ObservableObject {
    @Published var isAuthorized = false
    @Published var authorizationDenied = false
    @Published var isLoading = false
    @Published var lastNight: SleepNightSummary?
    @Published var lastNightSegments: [SleepSegment] = []
    @Published var weeklySleep: [SleepNightSummary] = []
    @Published var stepsToday: Double = 0
    @Published var weeklySteps: [DayValue] = []
    @Published var activeEnergyToday: Double = 0
    @Published var basalEnergyToday: Double = 0
    @Published var flightsToday: Double = 0
    @Published var distanceTodayMeters: Double = 0
    @Published var workoutsToday: [WorkoutInfo] = []
    @Published var breakdown = ActivityBreakdown(walkingSteps: 0, runningSteps: 0, stairSteps: 0)
    @Published var hasAnyData = false
    @Published var restingHeartRate: Double? = nil
    @Published var hrvSDNN: Double? = nil
    @Published var bloodOxygen: Double? = nil
    @Published var respiratoryRate: Double? = nil
    @Published var exerciseMinutesToday: Double = 0
    @Published var standHoursToday: Double = 0
    @Published var previousWeekSteps: [DayValue] = []
    @Published var previousWeekSleep: [SleepNightSummary] = []
    @Published var allNights: [SleepNightSummary] = []
    @Published var monthlySteps: [DayValue] = []
    @Published var heartRateZonesMinutes: [Double] = [0,0,0,0,0]
    @Published var maxHeartRateToday: Double? = nil
    @Published var avgHeartRateToday: Double? = nil
    @Published var workoutsWeek: [WorkoutInfo] = []
    @Published var authStatusText: String = ""
    @Published var awakeningsCount: Int? = nil
    @Published var sleepLatencyMinutes: Double? = nil
    @Published var vo2Max: Double? = nil
    @Published var walkingSpeedKmh: Double? = nil
    @Published var metricData: [String: MetricData] = [:]
    @Published var minHeartRateToday: Double? = nil
    @Published var hourlyStepsToday: [DayValue] = []
    @Published var workoutsMonth: [WorkoutInfo] = []
    @Published var sleepHeartRateAverage: Double? = nil
    @Published var sleepHeartRateMinimum: Double? = nil
    @Published var latestHeartRate: Double? = nil
    @Published var latestHeartRateDate: Date? = nil
    @Published var estimatedMaxHeartRate: Double = 190
    @Published var maxHeartRateFromAge = false
    @Published var zoneAgeUsed: Int? = nil
    @Published var zoneAgeSource: String = "default"
    @Published var workoutZoneMinutes: [Double] = [0,0,0,0,0]
    @Published var workoutZonesFromWorkouts = false
    @Published var longestWorkoutPeakBpm: Double? = nil

    private let store = HKHealthStore()
    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }
    private var lastRefreshDate: Date? = nil
    private var lastMetricsDate: Date? = nil
    private var refreshInFlight = false

    private var readTypes: Set<HKObjectType> {
        var types: Set<HKObjectType> = [HKObjectType.workoutType()]
        let ids: [HKQuantityTypeIdentifier] = [
            .stepCount, .activeEnergyBurned, .basalEnergyBurned,
            .flightsClimbed, .distanceWalkingRunning, .walkingSpeed, .runningSpeed,
            .restingHeartRate, .heartRateVariabilitySDNN, .oxygenSaturation, .respiratoryRate,
            .appleExerciseTime, .appleStandTime, .heartRate, .vo2Max
        ]
        for id in ids {
            if let t = HKObjectType.quantityType(forIdentifier: id) { types.insert(t) }
        }
        for def in MetricCatalog.all {
            if let t = HKObjectType.quantityType(forIdentifier: def.identifier) { types.insert(t) }
        }
        if let sleep = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) { types.insert(sleep) }
        if let dob = HKObjectType.characteristicType(forIdentifier: .dateOfBirth) { types.insert(dob) }
        return types
    }

    func requestAuthorization() async {
        guard isAvailable else { authorizationDenied = true; return }
        do {
            try await store.requestAuthorization(toShare: [], read: readTypes)
            isAuthorized = true
            await refresh()
        } catch {
            authorizationDenied = true
        }
    }

    /// تحديث البيانات. بدون force يُتخطى إن حدث تحديث قبل أقل من ٤٥ ثانية
    /// أو كان تحديث جارٍ، حتى لا تتراكم استعلامات الصحة وتثقل الواجهة.
    func refresh(force: Bool = false) async {
        guard isAvailable, !refreshInFlight else { return }
        if !force, hasAnyData, let last = lastRefreshDate,
           Date().timeIntervalSince(last) < 45 { return }
        refreshInFlight = true
        isLoading = true
        defer { isLoading = false; refreshInFlight = false }
        let metricsStale = force || lastMetricsDate.map { Date().timeIntervalSince($0) > 300 } ?? true
        async let sleep: () = loadSleep()
        async let activity: () = loadActivity()
        if metricsStale {
            async let metrics: () = loadMetrics()
            _ = await (sleep, activity, metrics)
            lastMetricsDate = Date()
        } else {
            _ = await (sleep, activity)
        }
        lastRefreshDate = Date()
        hasAnyData = lastNight != nil || stepsToday > 0 || !weeklySteps.isEmpty
    }

    // MARK: النوم — آخر ٨ أيام، مجمّعة بالليالي
    private func loadSleep() async {
        guard let type = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else { return }
        let start = Calendar.current.date(byAdding: .day, value: -36, to: Date()) ?? Date()
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)
        let samples: [HKCategorySample] = await withCheckedContinuation { cont in
            let query = HKSampleQuery(sampleType: type, predicate: predicate,
                                      limit: HKObjectQueryNoLimit, sortDescriptors: [sort]) { _, results, _ in
                cont.resume(returning: (results as? [HKCategorySample]) ?? [])
            }
            store.execute(query)
        }
        var segmentsByNight: [Date: [SleepSegment]] = [:]
        var inBedByNight: [Date: [(start: Date, end: Date)]] = [:]
        for s in samples {
            let key = SleepLogic.nightKey(for: s.startDate)
            if s.value == HKCategoryValueSleepAnalysis.inBed.rawValue {
                inBedByNight[key, default: []].append((s.startDate, s.endDate))
            } else {
                let stage = SleepStageKind(healthKitRawValue: s.value)
                segmentsByNight[key, default: []].append(
                    SleepSegment(stage: stage, start: s.startDate, end: s.endDate))
            }
        }
        let nights = segmentsByNight.keys.sorted().compactMap { key -> SleepNightSummary? in
            let segs = segmentsByNight[key] ?? []
            guard segs.contains(where: { $0.stage.isAsleep }) else { return nil }
            return SleepLogic.summarize(segments: segs, inBed: inBedByNight[key] ?? [], nightDate: key)
        }
        allNights = nights
        weeklySleep = Array(nights.suffix(7))
        previousWeekSleep = Array(nights.dropLast(7).suffix(7))
        lastNight = nights.last
        if let last = nights.last {
            lastNightSegments = (segmentsByNight[last.nightDate] ?? []).sorted { $0.start < $1.start }
            let awakeSegs = lastNightSegments.filter { $0.stage == .awake && $0.duration >= 60 }
            awakeningsCount = awakeSegs.count
            if let bed = last.bedtime,
               let firstAsleep = lastNightSegments.first(where: { $0.stage.isAsleep }) {
                let mins = firstAsleep.start.timeIntervalSince(bed) / 60
                sleepLatencyMinutes = (mins >= 0 && mins < 180) ? mins : nil
            } else { sleepLatencyMinutes = nil }
        } else {
            lastNightSegments = []
            awakeningsCount = nil
            sleepLatencyMinutes = nil
        }
        await loadSleepHeartRate()
    }

    /// متوسط وأدنى نبض أثناء نوم الليلة الماضية من قراءات الساعة
    private func loadSleepHeartRate() async {
        guard let night = lastNight, let bed = night.bedtime, let wake = night.wakeTime,
              let type = HKObjectType.quantityType(forIdentifier: .heartRate) else {
            sleepHeartRateAverage = nil; sleepHeartRateMinimum = nil; return
        }
        let predicate = HKQuery.predicateForSamples(withStart: bed, end: wake, options: .strictStartDate)
        let samples: [HKQuantitySample] = await withCheckedContinuation { cont in
            let q = HKSampleQuery(sampleType: type, predicate: predicate,
                                  limit: HKObjectQueryNoLimit, sortDescriptors: nil) { _, r, _ in
                cont.resume(returning: (r as? [HKQuantitySample]) ?? [])
            }
            store.execute(q)
        }
        let unit = HKUnit.count().unitDivided(by: .minute())
        let values = samples.map { $0.quantity.doubleValue(for: unit) }
        sleepHeartRateAverage = Stats.mean(values)
        sleepHeartRateMinimum = values.min()
    }

    // MARK: النشاط
    private func loadActivity() async {
        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: Date())
        let weekStart = cal.date(byAdding: .day, value: -6, to: todayStart) ?? todayStart

        // استعلامات اليوم متوازية بدل متتابعة: زمن تحديث أقصر بكثير
        async let stepsQ = sum(.stepCount, unit: .count(), from: todayStart, to: Date())
        async let activeQ = sum(.activeEnergyBurned, unit: .kilocalorie(), from: todayStart, to: Date())
        async let basalQ = sum(.basalEnergyBurned, unit: .kilocalorie(), from: todayStart, to: Date())
        async let flightsQ = sum(.flightsClimbed, unit: .count(), from: todayStart, to: Date())
        async let distanceQ = sum(.distanceWalkingRunning, unit: .meter(), from: todayStart, to: Date())
        async let weeklyQ = dailySums(.stepCount, unit: .count(), from: weekStart, days: 7)
        let prevStart = cal.date(byAdding: .day, value: -13, to: todayStart) ?? todayStart
        async let prevWeeklyQ = dailySums(.stepCount, unit: .count(), from: prevStart, days: 7)
        async let exerciseQ = sum(.appleExerciseTime, unit: .minute(), from: todayStart, to: Date())
        async let standQ = sum(.appleStandTime, unit: .minute(), from: todayStart, to: Date())
        stepsToday = await stepsQ
        activeEnergyToday = await activeQ
        basalEnergyToday = await basalQ
        flightsToday = await flightsQ
        distanceTodayMeters = await distanceQ
        weeklySteps = await weeklyQ
        previousWeekSteps = await prevWeeklyQ
        exerciseMinutesToday = await exerciseQ
        let standMinutes = await standQ
        standHoursToday = standMinutes > 0 ? min(24, (standMinutes / 60).rounded(.up)) : 0
        async let restingQ = latestAverage(.restingHeartRate, unit: HKUnit.count().unitDivided(by: .minute()))
        async let hrvQ = latestAverage(.heartRateVariabilitySDNN, unit: .secondUnit(with: .milli))
        async let spo2Q = latestAverage(.oxygenSaturation, unit: .percent())
        async let respQ = latestAverage(.respiratoryRate, unit: HKUnit.count().unitDivided(by: .minute()))
        restingHeartRate = await restingQ
        hrvSDNN = await hrvQ
        if let spo2 = await spo2Q { bloodOxygen = spo2 * 100 }
        respiratoryRate = await respQ
        let vo2Unit = HKUnit.literUnit(with: .milli)
            .unitDivided(by: HKUnit.gramUnit(with: .kilo).unitMultiplied(by: .minute()))
        vo2Max = await latestAverage(.vo2Max, unit: vo2Unit)
        if let speed = await average(.walkingSpeed, unit: .meter().unitDivided(by: .second()),
                                     from: todayStart, to: Date()) {
            walkingSpeedKmh = speed * 3.6
        } else { walkingSpeedKmh = nil }
        let monthStart = cal.date(byAdding: .day, value: -29, to: todayStart) ?? todayStart
        async let workoutsTodayQ = loadWorkouts(from: todayStart)
        async let workoutsWeekQ = loadWorkouts(from: weekStart)
        async let workoutsMonthQ = loadWorkouts(from: monthStart)
        async let monthlyQ = dailySums(.stepCount, unit: .count(), from: monthStart, days: 30)
        async let hourlyQ = hourlySums(.stepCount, unit: .count(), from: todayStart)
        workoutsToday = await workoutsTodayQ
        workoutsWeek = await workoutsWeekQ
        workoutsMonth = await workoutsMonthQ
        monthlySteps = await monthlyQ
        hourlyStepsToday = await hourlyQ
        await loadHeartRateZones(from: todayStart)

        let runningDistance = workoutsToday
            .filter { $0.name == tr("ركض", "Running") }
            .reduce(0) { $0 + $1.distanceMeters }
        breakdown = StepClassifier.classify(totalSteps: Int(stepsToday.rounded()),
                                            runningDistanceMeters: runningDistance,
                                            flightsClimbed: flightsToday)
    }

    /// متوسط آخر عينة متاحة خلال ٧ أيام (نبض الراحة، HRV، الأكسجين، التنفس)
    private func latestAverage(_ id: HKQuantityTypeIdentifier, unit: HKUnit) async -> Double? {
        guard let type = HKObjectType.quantityType(forIdentifier: id) else { return nil }
        let start = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)
        let samples: [HKQuantitySample] = await withCheckedContinuation { cont in
            let query = HKSampleQuery(sampleType: type, predicate: predicate,
                                      limit: 1, sortDescriptors: [sort]) { _, results, _ in
                cont.resume(returning: (results as? [HKQuantitySample]) ?? [])
            }
            store.execute(query)
        }
        return samples.first?.quantity.doubleValue(for: unit)
    }

    private func sum(_ id: HKQuantityTypeIdentifier, unit: HKUnit, from: Date, to: Date) async -> Double {
        guard let type = HKObjectType.quantityType(forIdentifier: id) else { return 0 }
        let predicate = HKQuery.predicateForSamples(withStart: from, end: to, options: .strictStartDate)
        return await withCheckedContinuation { cont in
            let query = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: predicate,
                                          options: .cumulativeSum) { _, stats, _ in
                cont.resume(returning: stats?.sumQuantity()?.doubleValue(for: unit) ?? 0)
            }
            store.execute(query)
        }
    }

    private func average(_ id: HKQuantityTypeIdentifier, unit: HKUnit, from: Date, to: Date) async -> Double? {
        guard let type = HKObjectType.quantityType(forIdentifier: id) else { return nil }
        let predicate = HKQuery.predicateForSamples(withStart: from, end: to, options: .strictStartDate)
        return await withCheckedContinuation { cont in
            let query = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: predicate,
                                          options: .discreteAverage) { _, stats, _ in
                cont.resume(returning: stats?.averageQuantity()?.doubleValue(for: unit))
            }
            store.execute(query)
        }
    }

    private func dailySums(_ id: HKQuantityTypeIdentifier, unit: HKUnit,
                           from start: Date, days: Int) async -> [DayValue] {
        guard let type = HKObjectType.quantityType(forIdentifier: id) else { return [] }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        let interval = DateComponents(day: 1)
        return await withCheckedContinuation { cont in
            let query = HKStatisticsCollectionQuery(quantityType: type, quantitySamplePredicate: predicate,
                                                    options: .cumulativeSum, anchorDate: start,
                                                    intervalComponents: interval)
            query.initialResultsHandler = { _, collection, _ in
                var values: [DayValue] = []
                if let collection {
                    let end = Calendar.current.date(byAdding: .day, value: days, to: start) ?? Date()
                    collection.enumerateStatistics(from: start, to: end) { stats, _ in
                        values.append(DayValue(date: stats.startDate,
                                               value: stats.sumQuantity()?.doubleValue(for: unit) ?? 0))
                    }
                }
                cont.resume(returning: values)
            }
            store.execute(query)
        }
    }

    private func hourlySums(_ id: HKQuantityTypeIdentifier, unit: HKUnit,
                            from start: Date) async -> [DayValue] {
        guard let type = HKObjectType.quantityType(forIdentifier: id) else { return [] }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        return await withCheckedContinuation { cont in
            let query = HKStatisticsCollectionQuery(quantityType: type, quantitySamplePredicate: predicate,
                                                    options: .cumulativeSum, anchorDate: start,
                                                    intervalComponents: DateComponents(hour: 1))
            query.initialResultsHandler = { _, collection, _ in
                var values: [DayValue] = []
                if let collection {
                    collection.enumerateStatistics(from: start, to: Date()) { stats, _ in
                        values.append(DayValue(date: stats.startDate,
                                               value: stats.sumQuantity()?.doubleValue(for: unit) ?? 0))
                    }
                }
                cont.resume(returning: values)
            }
            store.execute(query)
        }
    }

    private func loadWorkouts(from: Date) async -> [WorkoutInfo] {
        let predicate = HKQuery.predicateForSamples(withStart: from, end: Date(), options: .strictStartDate)
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)
        let workouts: [HKWorkout] = await withCheckedContinuation { cont in
            let query = HKSampleQuery(sampleType: HKObjectType.workoutType(), predicate: predicate,
                                      limit: HKObjectQueryNoLimit, sortDescriptors: [sort]) { _, results, _ in
                cont.resume(returning: (results as? [HKWorkout]) ?? [])
            }
            store.execute(query)
        }
        return workouts.map { w in
            let name: String
            switch w.workoutActivityType {
            case .running: name = tr("ركض", "Running")
            case .walking: name = tr("مشي", "Walking")
            case .hiking: name = tr("مشي جبلي", "Hiking")
            case .stairClimbing, .stairs: name = tr("درج", "Stairs")
            default: name = tr("تمرين", "Workout")
            }
            let distance = w.statistics(for: HKQuantityType(.distanceWalkingRunning))?
                .sumQuantity()?.doubleValue(for: .meter()) ?? w.totalDistance?.doubleValue(for: .meter()) ?? 0
            let energy = w.statistics(for: HKQuantityType(.activeEnergyBurned))?
                .sumQuantity()?.doubleValue(for: .kilocalorie()) ?? 0
            return WorkoutInfo(name: name, start: w.startDate, duration: w.duration,
                               distanceMeters: distance, energyKcal: energy)
        }
    }
}


extension HealthKitManager {
    /// إعادة طلب كل الصلاحيات صراحة (النوم والخطوات وكل الأنواع).
    /// يرجع true إن كانت كلها محسومة سابقًا فلا تظهر شاشة نظام جديدة،
    /// حتى تعرض الواجهة رسالة واضحة بدل الصمت.
    func requestAllPermissions() async -> Bool {
        guard isAvailable else { return false }
        let status: HKAuthorizationRequestStatus = await withCheckedContinuation { cont in
            store.getRequestStatusForAuthorization(toShare: [], read: readTypes) { status, _ in
                cont.resume(returning: status)
            }
        }
        if status == .unnecessary {
            await refresh(force: true)
            return true
        }
        await requestAuthorization()
        return false
    }
    func loadHeartRateZones(from todayStart: Date) async {
        guard let type = HKObjectType.quantityType(forIdentifier: .heartRate) else { return }
        let cal = Calendar.current
        let weekStart = cal.date(byAdding: .day, value: -6, to: todayStart) ?? todayStart
        // العمر لتقدير النبض الأقصى (٢٢٠ - العمر): اليدوي أولًا، ثم تاريخ الميلاد من الصحة
        var age: Int? = nil
        var ageSource = "default"
        let manualAge = UserDefaults.standard.object(forKey: "manualAge") as? Int ?? 0
        if (10...100).contains(manualAge) {
            age = manualAge
            ageSource = "manual"
        } else if let dob = try? store.dateOfBirthComponents().date,
                  let healthAge = cal.dateComponents([.year], from: dob, to: Date()).year,
                  (10...100).contains(healthAge) {
            age = healthAge
            ageSource = "health"
        }
        let intervals: [(start: Date, end: Date, duration: TimeInterval)] = workoutsWeek.map {
            ($0.start, $0.start.addingTimeInterval($0.duration), $0.duration)
        }
        let longest = intervals.max { $0.duration < $1.duration }
        let predicate = HKQuery.predicateForSamples(withStart: weekStart, end: Date(),
                                                    options: .strictStartDate)
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)
        // كل الحساب داخل معالج الاستعلام (خلفية) حتى لا يثقل الواجهة
        struct ZonesResult {
            var today: [Double]; var workout: [Double]; var fromWorkouts: Bool
            var maxToday: Double?; var minToday: Double?; var avgToday: Double?
            var latest: Double?; var latestDate: Date?
            var estimatedMax: Double; var fromAge: Bool; var longestPeak: Double?
            var ageUsed: Int?; var ageSource: String
        }
        let result: ZonesResult = await withCheckedContinuation { cont in
            let q = HKSampleQuery(sampleType: type, predicate: predicate,
                                  limit: HKObjectQueryNoLimit, sortDescriptors: [sort]) { _, r, _ in
                let samples = (r as? [HKQuantitySample]) ?? []
                let unit = HKUnit.count().unitDivided(by: .minute())
                // دقائق كل عينة = الفاصل للعينة التالية بحد أقصى دقيقتين
                var points: [(date: Date, bpm: Double, minutes: Double)] = []
                points.reserveCapacity(samples.count)
                for (i, sample) in samples.enumerated() {
                    let gap = i + 1 < samples.count
                        ? samples[i + 1].startDate.timeIntervalSince(sample.startDate)
                        : sample.endDate.timeIntervalSince(sample.startDate)
                    points.append((sample.startDate,
                                   sample.quantity.doubleValue(for: unit),
                                   min(max(gap, 0), 120) / 60))
                }
                let observedMax = points.map(\.bpm).max()
                let estimatedMax = HeartZones.estimatedMaxHeartRate(age: age,
                                                                     observedMax: observedMax)
                let todayPoints = points.filter { $0.date >= todayStart }
                let workoutPoints = points.filter { point in
                    intervals.contains { point.date >= $0.start && point.date <= $0.end }
                }
                let fromWorkouts = !workoutPoints.isEmpty
                let longestPeak = longest.flatMap { iv in
                    points.filter { $0.date >= iv.start && $0.date <= iv.end }
                        .map(\.bpm).max()
                }
                cont.resume(returning: ZonesResult(
                    today: HeartZones.zoneMinutes(
                        samples: todayPoints.map { ($0.bpm, $0.minutes) },
                        maxHeartRate: estimatedMax),
                    workout: HeartZones.zoneMinutes(
                        samples: (fromWorkouts ? workoutPoints : todayPoints)
                            .map { ($0.bpm, $0.minutes) },
                        maxHeartRate: estimatedMax),
                    fromWorkouts: fromWorkouts,
                    maxToday: todayPoints.map(\.bpm).max(),
                    minToday: todayPoints.map(\.bpm).min(),
                    avgToday: todayPoints.isEmpty ? nil
                        : todayPoints.reduce(0) { $0 + $1.bpm } / Double(todayPoints.count),
                    latest: points.last?.bpm,
                    latestDate: points.last?.date,
                    estimatedMax: estimatedMax,
                    fromAge: age != nil,
                    longestPeak: longestPeak,
                    ageUsed: age,
                    ageSource: ageSource))
            }
            store.execute(q)
        }
        heartRateZonesMinutes = result.today
        workoutZoneMinutes = result.workout
        workoutZonesFromWorkouts = result.fromWorkouts
        maxHeartRateToday = result.maxToday
        minHeartRateToday = result.minToday
        avgHeartRateToday = result.avgToday
        latestHeartRate = result.latest
        latestHeartRateDate = result.latestDate
        estimatedMaxHeartRate = result.estimatedMax
        maxHeartRateFromAge = result.fromAge
        zoneAgeUsed = result.ageUsed
        zoneAgeSource = result.ageSource
        longestWorkoutPeakBpm = result.longestPeak
    }
}


extension HealthKitManager {
    /// قراءة كل مقاييس الساعة: سلسلة ٣٠ يومًا وقيمة اليوم/الأحدث لكل مقياس
    func loadMetrics() async {
        let cal = Calendar.current
        let todayStart = cal.startOfDay(for: Date())
        let start = cal.date(byAdding: .day, value: -29, to: todayStart) ?? todayStart
        var results: [String: MetricData] = [:]
        await withTaskGroup(of: (String, MetricData).self) { group in
            for def in MetricCatalog.all {
                group.addTask { [weak self] in
                    guard let self else { return (def.id, MetricData()) }
                    return (def.id, await self.loadMetric(def, from: start, todayStart: todayStart))
                }
            }
            for await (id, data) in group { results[id] = data }
        }
        metricData = results
    }

    private func loadMetric(_ def: MetricDef, from start: Date, todayStart: Date) async -> MetricData {
        guard let type = HKObjectType.quantityType(forIdentifier: def.identifier) else { return MetricData() }
        let options: HKStatisticsOptions = def.kind == .sum ? .cumulativeSum : .discreteAverage
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        let series: [DayValue] = await withCheckedContinuation { cont in
            let query = HKStatisticsCollectionQuery(quantityType: type, quantitySamplePredicate: predicate,
                                                    options: options, anchorDate: start,
                                                    intervalComponents: DateComponents(day: 1))
            query.initialResultsHandler = { _, collection, _ in
                var values: [DayValue] = []
                if let collection {
                    let end = Calendar.current.date(byAdding: .day, value: 30, to: start) ?? Date()
                    collection.enumerateStatistics(from: start, to: end) { stats, _ in
                        let q = def.kind == .sum ? stats.sumQuantity() : stats.averageQuantity()
                        if let q {
                            values.append(DayValue(date: stats.startDate,
                                                   value: q.doubleValue(for: def.unit) * def.scale))
                        } else if def.kind == .sum {
                            values.append(DayValue(date: stats.startDate, value: 0))
                        }
                    }
                }
                cont.resume(returning: values)
            }
            store.execute(query)
        }
        var data = MetricData(series: series)
        if def.kind == .latest {
            data.today = await latestValue(def, days: 30)
        } else {
            data.today = series.last(where: { Calendar.current.isDate($0.date, inSameDayAs: todayStart) })?.value
            if def.kind == .average && data.today == 0 { data.today = nil }
        }
        return data
    }

    private func latestValue(_ def: MetricDef, days: Int) async -> Double? {
        guard let type = HKObjectType.quantityType(forIdentifier: def.identifier) else { return nil }
        let start = Calendar.current.date(byAdding: .day, value: -days, to: Date()) ?? Date()
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)
        let samples: [HKQuantitySample] = await withCheckedContinuation { cont in
            let query = HKSampleQuery(sampleType: type, predicate: predicate,
                                      limit: 1, sortDescriptors: [sort]) { _, results, _ in
                cont.resume(returning: (results as? [HKQuantitySample]) ?? [])
            }
            store.execute(query)
        }
        guard let sample = samples.first else { return nil }
        return sample.quantity.doubleValue(for: def.unit) * def.scale
    }
}
