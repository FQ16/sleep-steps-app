import XCTest
import CryptoKit

final class LogicTests: XCTestCase {
    func testStageMapping() {
        XCTAssertEqual(SleepStageKind(healthKitRawValue: 4), .deep)
        XCTAssertEqual(SleepStageKind(healthKitRawValue: 3), .core)
        XCTAssertEqual(SleepStageKind(healthKitRawValue: 5), .rem)
        XCTAssertEqual(SleepStageKind(healthKitRawValue: 2), .awake)
    }

    func testSleepSummaryAndEfficiency() {
        let base = Date(timeIntervalSince1970: 1_700_000_000)
        func seg(_ stage: SleepStageKind, _ from: Double, _ to: Double) -> SleepSegment {
            SleepSegment(stage: stage, start: base.addingTimeInterval(from * 3600),
                         end: base.addingTimeInterval(to * 3600))
        }
        let segments = [seg(.core, 0, 3), seg(.deep, 3, 4.5), seg(.rem, 4.5, 6), seg(.awake, 6, 6.5)]
        let summary = SleepLogic.summarize(
            segments: segments,
            inBed: [(base, base.addingTimeInterval(6.5 * 3600))],
            nightDate: base)
        XCTAssertEqual(summary.totalAsleep, 6 * 3600, accuracy: 1)
        XCTAssertEqual(summary.deep, 1.5 * 3600, accuracy: 1)
        XCTAssertEqual(summary.efficiency, 6.0 / 6.5, accuracy: 0.001)
    }

    func testNightKeyAfterMidnightBelongsToPreviousNight() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let afterMidnight = cal.date(from: DateComponents(year: 2026, month: 12, day: 17, hour: 2))!
        let key = SleepLogic.nightKey(for: afterMidnight, calendar: cal)
        XCTAssertEqual(cal.component(.day, from: key), 16)
    }

    func testStepClassification() {
        // ١٠٠٠٠ خطوة، ركض ٣٠٠٠م ≈ ٣٠٠٠ خطوة، ١٠ طوابق ≈ ١٦٠ درجة
        let b = StepClassifier.classify(totalSteps: 10_000, runningDistanceMeters: 3000, flightsClimbed: 10)
        XCTAssertEqual(b.runningSteps, 3000)
        XCTAssertEqual(b.stairSteps, 160)
        XCTAssertEqual(b.walkingSteps, 6840)
        XCTAssertEqual(b.totalSteps, 10_000)
    }

    func testClassificationNeverExceedsTotal() {
        let b = StepClassifier.classify(totalSteps: 100, runningDistanceMeters: 50_000, flightsClimbed: 500)
        XCTAssertEqual(b.totalSteps, 100)
        XCTAssertGreaterThanOrEqual(b.walkingSteps, 0)
    }

    func testSleepScoreAndDebt() {
        let base = Date(timeIntervalSince1970: 1_700_000_000)
        let night = SleepNightSummary(nightDate: base, bedtime: base, wakeTime: base.addingTimeInterval(8*3600),
                                      totalAsleep: 8*3600, timeInBed: 8*3600,
                                      deep: 1.5*3600, core: 4.5*3600, rem: 2*3600, awake: 0)
        XCTAssertEqual(Insights.sleepScore(night, goalHours: 8), 100)
        XCTAssertEqual(Insights.sleepDebt(nights: [night], goalHours: 9), 3600, accuracy: 1)
    }
    func testSpeed() {
        XCTAssertEqual(StepClassifier.speedKmh(distanceMeters: 5000, duration: 1800), 10, accuracy: 0.001)
        XCTAssertEqual(StepClassifier.speedKmh(distanceMeters: 5000, duration: 0), 0)
    }

    func testRecoveryAndStrain() {
        XCTAssertEqual(RecoveryLogic.recoveryScore(sleepScore: 100, hrv: 50, restingHR: 60), 87)
        XCTAssertNil(RecoveryLogic.recoveryScore(sleepScore: nil, hrv: nil, restingHR: nil))
        XCTAssertEqual(RecoveryLogic.strainScore(activeKcal: 600, exerciseMinutes: 60, steps: 8000), 21)
        XCTAssertEqual(RecoveryLogic.strainScore(activeKcal: 0, exerciseMinutes: 0, steps: 0), 0)
    }
    func testHeartRateZones() {
        let zones = RecoveryLogic.heartRateZones(samples: [(80, 10), (110, 5), (130, 3), (150, 2), (170, 1)])
        XCTAssertEqual(zones, [10, 5, 3, 2, 1])
    }

    private func night(asleep: Double, inBed: Double, deep: Double, rem: Double,
                       awake: Double, bedHour: Int = 23) -> SleepNightSummary {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 3 * 3600)!
        let bed = cal.date(from: DateComponents(year: 2026, month: 12, day: 17, hour: bedHour))!
        return SleepNightSummary(nightDate: bed, bedtime: bed,
                                 wakeTime: bed.addingTimeInterval(inBed * 3600),
                                 totalAsleep: asleep * 3600, timeInBed: inBed * 3600,
                                 deep: deep * 3600, core: max(0, asleep - deep - rem) * 3600,
                                 rem: rem * 3600, awake: awake * 3600)
    }

    func testAnalyzerGoodNight() {
        let good = night(asleep: 8, inBed: 8.4, deep: 1.4, rem: 1.8, awake: 0.2)
        let r = SleepAnalyzer.analyze(night: good, weekly: [good, good, good],
                                      goalHours: 8, awakenings: 1, latencyMinutes: 10)
        XCTAssertFalse(r.positives.isEmpty)
        XCTAssertTrue(r.negatives.isEmpty, "negatives: \(r.negatives)")
        XCTAssertFalse(r.tips.isEmpty)
    }

    func testAnalyzerBadNight() {
        let bad = night(asleep: 5, inBed: 7, deep: 0.3, rem: 0.5, awake: 1, bedHour: 2)
        let r = SleepAnalyzer.analyze(night: bad, weekly: [bad, bad, bad],
                                      goalHours: 8, awakenings: 7, latencyMinutes: 45)
        XCTAssertGreaterThanOrEqual(r.negatives.count, 4)
        XCTAssertGreaterThanOrEqual(r.tips.count, 3)
    }

    func testIdealBedtimeAndConsistencyAndHeat() {
        let wake = Date(timeIntervalSince1970: 1_700_000_000)
        let bed = SleepAnalyzer.idealBedtime(wakeTime: wake, goalHours: 8)
        XCTAssertEqual(wake.timeIntervalSince(bed), 8.25 * 3600, accuracy: 1)
        XCTAssertEqual(SleepAnalyzer.consistencyScore(deviationMinutes: 0), 100)
        XCTAssertEqual(SleepAnalyzer.consistencyScore(deviationMinutes: 130), 0)
        XCTAssertEqual(SleepAnalyzer.heatFraction(value: 5000, goal: 10000), 0.5, accuracy: 0.001)
        XCTAssertEqual(SleepAnalyzer.heatFraction(value: 20000, goal: 10000), 1)
        XCTAssertEqual(SleepAnalyzer.heatFraction(value: 5, goal: 0), 0)
    }

    func testStreakAndConsistency() {
        struct D: DayValueLike { let value: Double }
        let days = [D(value: 12000), D(value: 11000), D(value: 3000)]
        XCTAssertEqual(Insights.stepStreak(days: days, goal: 10000), 2)
        let n1 = night(asleep: 8, inBed: 8.4, deep: 1.4, rem: 1.8, awake: 0.2, bedHour: 23)
        let n2 = night(asleep: 8, inBed: 8.4, deep: 1.4, rem: 1.8, awake: 0.2, bedHour: 23)
        let dev = Insights.bedtimeConsistencyMinutes(nights: [n1, n2])
        XCTAssertNotNil(dev)
        XCTAssertEqual(dev ?? -1, 0, accuracy: 1)
    }

    func testRecoveryNilAndStrainCap() {
        XCTAssertNil(RecoveryLogic.recoveryScore(sleepScore: nil, hrv: nil, restingHR: nil))
        XCTAssertLessThanOrEqual(RecoveryLogic.strainScore(activeKcal: 5000, exerciseMinutes: 600, steps: 100000), 21)
        XCTAssertEqual(RecoveryLogic.heartRateZones(samples: []), [0, 0, 0, 0, 0])
    }

    // MARK: - v3.0.0: ٤٠٠ ميزة ومقاييس ساعة فقط
    func testFeatureCatalogAtLeast400Unique() {
        XCTAssertGreaterThanOrEqual(FeatureCatalog.count, 400)
        let arabic = FeatureCatalog.all.map(\.ar)
        XCTAssertEqual(Set(arabic).count, arabic.count, "أسماء المميزات العربية مكررة")
        let english = FeatureCatalog.all.map(\.en)
        XCTAssertEqual(Set(english).count, english.count, "Feature names duplicated")
    }

    func testMetricCatalogWatchOnly() {
        XCTAssertEqual(MetricCatalog.all.count, 36)
        let ids = MetricCatalog.all.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count)
        for section in MetricSection.allCases {
            XCTAssertFalse(MetricCatalog.defs(in: section).isEmpty, "قسم فارغ: \(section)")
        }
        for required in ["heartRate", "restingHR", "hrv", "respiratory", "spo2", "wristTemp",
                         "daylight", "envAudio", "steps", "distanceCycling", "flights",
                         "walkingSpeed", "steadiness", "distanceSwimming"] {
            XCTAssertNotNil(MetricCatalog.def(id: required), "مقياس مفقود: \(required)")
        }
        // كل ما لا تسجّله الساعة محذوف نهائيًا
        for removed in ["weight", "height", "bmi", "bodyFat", "leanMass", "waist",
                        "bpSystolic", "bpDiastolic", "glucose", "water", "caffeine",
                        "bodyTemp", "uv"] {
            XCTAssertNil(MetricCatalog.def(id: removed), "مقياس محذوف ما زال موجودًا: \(removed)")
        }
        let featureText = FeatureCatalog.all.map { $0.ar + $0.en }.joined(separator: " ")
        for banned in ["الوزن", "ضغط الدم", "سكر الدم", "الكافيين", "BMI", "Blood glucose", "Caffeine"] {
            XCTAssertFalse(featureText.contains(banned), "بقايا مقياس محذوف بالمميزات: \(banned)")
        }
    }

    func testMetricDataTrendBestLowest() {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        var series: [DayValue] = []
        for i in 0..<30 {
            let d = cal.date(byAdding: .day, value: i - 29, to: today)!
            series.append(DayValue(date: d, value: i < 23 ? 50 : 100))
        }
        let data = MetricData(today: 100, series: series)
        XCTAssertEqual(data.weekAverage ?? 0, 100, accuracy: 0.01)
        XCTAssertEqual(data.previousWeekAverage ?? 0, 50, accuracy: 0.01)
        XCTAssertEqual(data.trendPercent ?? 0, 100, accuracy: 0.01)
        XCTAssertEqual(data.best?.value ?? 0, 100)
        XCTAssertEqual(data.lowest?.value ?? 0, 50)
        XCTAssertEqual(data.average(days: 30) ?? 0, 1850.0 / 30.0, accuracy: 0.01)
        XCTAssertEqual(data.total(days: 7), 700, accuracy: 0.01)
        XCTAssertEqual(data.daysRecorded, 30)
        XCTAssertEqual(data.range30 ?? 0, 50, accuracy: 0.01)
        XCTAssertNotNil(data.consistencyScore)
        XCTAssertNotNil(data.todayPercentile)
        XCTAssertNotNil(data.forecastTomorrow)
        XCTAssertNotNil(data.trend14Percent)
        XCTAssertTrue(data.hasData)
        XCTAssertFalse(MetricData().hasData)
        XCTAssertNil(MetricData().trendPercent)
        XCTAssertNil(MetricData().forecastTomorrow)
    }

    func testStatsAndCorrelation() {
        XCTAssertEqual(Stats.mean([2, 4, 6]) ?? 0, 4, accuracy: 0.001)
        XCTAssertNil(Stats.mean([]))
        XCTAssertEqual(Stats.percentile(of: 10, in: [1, 2, 3, 10]) ?? 0, 100)
        let forecast = Stats.linearForecast([10, 20, 30, 40, 50])
        XCTAssertEqual(forecast ?? 0, 60, accuracy: 0.01)
        XCTAssertNil(Stats.linearForecast([1, 2]))
        let perfect = Correlation.pearson([(1, 2), (2, 4), (3, 6), (4, 8), (5, 10)])
        XCTAssertEqual(perfect ?? 0, 1, accuracy: 0.001)
        let inverse = Correlation.pearson([(1, 10), (2, 8), (3, 6), (4, 4), (5, 2)])
        XCTAssertEqual(inverse ?? 0, -1, accuracy: 0.001)
        XCTAssertNil(Correlation.pearson([(1, 1), (2, 2)]))
    }

    func testSleepAnalytics() {
        let nights = (0..<7).map { _ in
            night(asleep: 8, inBed: 8.4, deep: 1.4, rem: 1.8, awake: 0.2, bedHour: 23)
        }
        let expectedBed = SleepAnalytics.minutesOfDay(nights[0].bedtime!, wrapAfterMidnight: true)
        XCTAssertEqual(SleepAnalytics.averageBedtimeMinutes(nights) ?? 0, expectedBed, accuracy: 1)
        XCTAssertEqual(SleepAnalytics.estimatedCycles(nights[0]), 8.0 / 1.5, accuracy: 0.01)
        XCTAssertEqual(SleepAnalytics.goalHitPercent(nights, goalHours: 8) ?? 0, 100, accuracy: 0.01)
        XCTAssertEqual(SleepAnalytics.goalHitPercent(nights, goalHours: 9) ?? 0, 0, accuracy: 0.01)
        let balance = SleepAnalytics.stageBalanceScore(nights[0])
        XCTAssertNotNil(balance)
        XCTAssertTrue((0...100).contains(balance ?? -1))
        XCTAssertEqual(SleepAnalytics.clockText(minutes: nil), "—")
        XCTAssertNotNil(SleepAnalytics.bestScoreNight(nights, goalHours: 8))
        XCTAssertNotNil(SleepAnalytics.worstScoreNight(nights, goalHours: 8))
    }

    func testActivityAndHeartAnalytics() {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let hourly = (0..<24).map { h in
            DayValue(date: cal.date(byAdding: .hour, value: h, to: today)!,
                     value: h == 18 ? 3000 : (h < 6 ? 0 : 200))
        }
        XCTAssertEqual(ActivityAnalytics.peakHour(hourly).map { cal.component(.hour, from: $0.date) }, 18)
        XCTAssertGreaterThan(ActivityAnalytics.activeHours(hourly), 10)
        XCTAssertEqual(ActivityAnalytics.longestSedentaryHours(hourly), 6)
        XCTAssertGreaterThan(ActivityAnalytics.periodSteps(hourly, hours: 18...23), 3000)
        XCTAssertEqual(ActivityAnalytics.cadence(steps: 6000, exerciseMinutes: 60) ?? 0, 100, accuracy: 0.01)
        XCTAssertNil(ActivityAnalytics.cadence(steps: 100, exerciseMinutes: 0))
        XCTAssertEqual(HeartAnalytics.dominantZoneIndex([10, 50, 20, 5, 1]), 1)
        XCTAssertNil(HeartAnalytics.dominantZoneIndex([0, 0, 0, 0, 0]))
        XCTAssertEqual(HeartAnalytics.minutesAbove([10, 50, 20, 5, 1], fromZone: 3), 6, accuracy: 0.01)
        XCTAssertFalse(HeartAnalytics.vo2Category(50).isEmpty)
        XCTAssertEqual(HeartAnalytics.vo2Category(nil), "—")
    }

    func testWeekdayPatterns() {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let days = (0..<14).map { i in
            DayValue(date: cal.date(byAdding: .day, value: -i, to: today)!, value: 8000)
        }
        let averages = WeekdayPatterns.averages(days)
        XCTAssertEqual(averages.count, 7)
        XCTAssertTrue(averages.allSatisfy { $0.average == 8000 })
        XCTAssertFalse(WeekdayPatterns.name(6).isEmpty)
        XCTAssertEqual(WeekdayPatterns.name(9), "")
    }

    func testBodyAnalyzersProduceGuidance() {
        let heart = BodyAnalyzer.analyzeHeart(restingHR: 55, hrv: 70, spo2: 98, avgHR: 72, maxHR: 150)
        XCTAssertFalse(heart.positives.isEmpty)
        XCTAssertFalse(heart.tips.isEmpty)
        let weakHeart = BodyAnalyzer.analyzeHeart(restingHR: 92, hrv: 20, spo2: 92, avgHR: 90, maxHR: 120)
        XCTAssertFalse(weakHeart.negatives.isEmpty)
        XCTAssertFalse(weakHeart.tips.isEmpty)
        let breathing = BodyAnalyzer.analyzeBreathing(respiratory: 15, spo2: 97, wristTemp: 36.5)
        XCTAssertFalse(breathing.positives.isEmpty)
        let activity = BodyAnalyzer.analyzeActivity(steps: 12000, stepGoal: 10000,
                                                    exerciseMinutes: 45, standHours: 13, activeKcal: 700)
        XCTAssertGreaterThanOrEqual(activity.positives.count, 3)
        let lazy = BodyAnalyzer.analyzeActivity(steps: 1000, stepGoal: 10000,
                                                exerciseMinutes: 5, standHours: 4, activeKcal: 100)
        XCTAssertFalse(lazy.negatives.isEmpty)
        XCTAssertFalse(lazy.tips.isEmpty)
    }

    func testEnergyAndRegularityBounds() {
        let energy = BodyAnalyzer.energyScore(sleepScore: 90, recovery: 80, steps: 10000, stepGoal: 10000)
        XCTAssertNotNil(energy)
        XCTAssertTrue((0...100).contains(energy ?? -1))
        XCTAssertNil(BodyAnalyzer.energyScore(sleepScore: nil, recovery: nil, steps: 0, stepGoal: 10000))
        let nights = (0..<5).map { _ in
            night(asleep: 8, inBed: 8.4, deep: 1.4, rem: 1.8, awake: 0.2, bedHour: 23)
        }
        let regularity = BodyAnalyzer.sleepRegularity(nights: nights)
        XCTAssertNotNil(regularity)
        XCTAssertTrue((0...100).contains(regularity ?? -1))
        XCTAssertNil(BodyAnalyzer.sleepRegularity(nights: []))
    }

    func testHeartZonesByPercentOfMax() {
        XCTAssertEqual(HeartZones.estimatedMaxHeartRate(age: 25, observedMax: nil), 195)
        XCTAssertEqual(HeartZones.estimatedMaxHeartRate(age: nil, observedMax: 180), 190)
        XCTAssertEqual(HeartZones.zoneIndex(bpm: 100, maxHeartRate: 200), 0)
        XCTAssertEqual(HeartZones.zoneIndex(bpm: 130, maxHeartRate: 200), 1)
        XCTAssertEqual(HeartZones.zoneIndex(bpm: 150, maxHeartRate: 200), 2)
        XCTAssertEqual(HeartZones.zoneIndex(bpm: 185, maxHeartRate: 200), 4)
        let bounds = HeartZones.bpmBounds(zone: 2, maxHeartRate: 200)
        XCTAssertEqual(bounds.low, 140)
        XCTAssertEqual(bounds.high, 160)
        let minutes = HeartZones.zoneMinutes(
            samples: [(110, 10), (150, 5), (185, 2)], maxHeartRate: 200)
        XCTAssertEqual(minutes, [10, 0, 5, 0, 2])
        // عمر محدد ٣٠: الأقصى ١٩٠ وحدود المنطقة الثالثة ١٣٣–١٥٢
        let max30 = HeartZones.estimatedMaxHeartRate(age: 30, observedMax: nil)
        XCTAssertEqual(max30, 190)
        let bounds30 = HeartZones.bpmBounds(zone: 2, maxHeartRate: max30)
        XCTAssertEqual(bounds30.low, 133)
        XCTAssertEqual(bounds30.high, 152)
        XCTAssertEqual(HeartZones.zoneIndex(bpm: 140, maxHeartRate: max30), 2)
        // عمر ٢٠ مقابل ٦٠ يغيّر المنطقة لنفس النبض
        XCTAssertEqual(HeartZones.zoneIndex(bpm: 150, maxHeartRate: HeartZones.estimatedMaxHeartRate(age: 20, observedMax: nil)), 2)
        XCTAssertEqual(HeartZones.zoneIndex(bpm: 150, maxHeartRate: HeartZones.estimatedMaxHeartRate(age: 60, observedMax: nil)), 4)
    }

    func testWorkoutSessionLogic() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let elapsed = WorkoutSessionLogic.elapsed(
            start: start, pausedAccumulated: 60, pauseStart: nil,
            now: start.addingTimeInterval(660))
        XCTAssertEqual(elapsed, 600)
        let paused = WorkoutSessionLogic.elapsed(
            start: start, pausedAccumulated: 0,
            pauseStart: start.addingTimeInterval(300),
            now: start.addingTimeInterval(660))
        XCTAssertEqual(paused, 300)
        let zones = WorkoutSessionLogic.addingZoneSeconds(
            [0, 0, 0, 0, 0], bpm: 150, seconds: 30, maxHeartRate: 200)
        XCTAssertEqual(zones, [0, 0, 30, 0, 0])
        XCTAssertEqual(WorkoutSessionLogic.clockText(3661), "1:01:01")
    }
}

extension LogicTests {
    func testThemesCatalogAndCustomColor() {
        XCTAssertEqual(QamarThemes.all.count, 21)
        XCTAssertEqual(Set(QamarThemes.all.map(\.id)).count, 21)
        for palette in QamarThemes.all {
            XCTAssertEqual(palette.bgDark.count, 4)
            XCTAssertEqual(palette.bgLight.count, 3)
            XCTAssertEqual(palette.orbs.count, 5)
        }
        // لون مخصص من سداسي واشتقاق تدرجاته
        let custom = QamarThemes.palette(id: "custom", customHex: "FF8800")
        XCTAssertEqual(custom.id, "custom")
        XCTAssertEqual(custom.primary.hex, "FF8800")
        XCTAssertNotEqual(custom.secondary.hex, custom.primary.hex)
        XCTAssertEqual(custom.bgDark.count, 4)
        // سداسي غير صالح أو ثيم مجهول يرجع للافتراضي
        XCTAssertEqual(QamarThemes.palette(id: "custom", customHex: "xyz").id, "violet")
        XCTAssertEqual(QamarThemes.palette(id: "unknown", customHex: "").id, "violet")
        XCTAssertEqual(RGBColor(hex: "#0A84FF")?.hex, "0A84FF")
        XCTAssertNil(RGBColor(hex: "12345"))
    }

    func testSecureSnapshotEncryptionRoundTrip() throws {
        let key = SymmetricKey(size: .bits256)
        let plain = Data("sleepScore=95;steps=8000".utf8)
        let blob = try SecureSnapshotStore.encrypt(plain, key: key)
        XCTAssertNotEqual(blob, plain)
        XCTAssertEqual(try SecureSnapshotStore.decrypt(blob, key: key), plain)
        XCTAssertThrowsError(try SecureSnapshotStore.decrypt(blob, key: SymmetricKey(size: .bits256)))
    }
}
