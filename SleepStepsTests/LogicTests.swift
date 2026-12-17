import XCTest
@testable import SleepSteps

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
}
