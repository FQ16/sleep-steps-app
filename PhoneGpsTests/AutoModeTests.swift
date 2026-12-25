import XCTest

final class AutoModeTests: XCTestCase {
    func testOffWhenDisabledOrUnpaired() {
        XCTAssertEqual(AutoMode.decide(autoEnabled: false, paired: true,
                                       driving: true, stillFor: 0,
                                       screenReachable: true,
                                       consecutiveFailures: 0), .off)
        XCTAssertEqual(AutoMode.decide(autoEnabled: true, paired: false,
                                       driving: true, stillFor: 0,
                                       screenReachable: true,
                                       consecutiveFailures: 0), .off)
    }

    func testDrivingReachableSends() {
        XCTAssertEqual(AutoMode.decide(autoEnabled: true, paired: true,
                                       driving: true, stillFor: 0,
                                       screenReachable: true,
                                       consecutiveFailures: 0), .sending)
    }

    func testStillLongPausesForBattery() {
        XCTAssertEqual(AutoMode.decide(autoEnabled: true, paired: true,
                                       driving: false,
                                       stillFor: AutoMode
                                           .stillPauseSeconds,
                                       screenReachable: true,
                                       consecutiveFailures: 0), .still)
        // Briefly stopped at a light: keep sending.
        XCTAssertEqual(AutoMode.decide(autoEnabled: true, paired: true,
                                       driving: false, stillFor: 30,
                                       screenReachable: true,
                                       consecutiveFailures: 0), .sending)
    }

    func testUnreachableBacksOff() {
        XCTAssertEqual(AutoMode.decide(autoEnabled: true, paired: true,
                                       driving: true, stillFor: 0,
                                       screenReachable: false,
                                       consecutiveFailures: 0),
                       .waitingNetwork)
        XCTAssertEqual(AutoMode.decide(autoEnabled: true, paired: true,
                                       driving: false, stillFor: 0,
                                       screenReachable: false,
                                       consecutiveFailures: 0),
                       .monitoring)
        XCTAssertEqual(AutoMode.decide(
            autoEnabled: true, paired: true, driving: true,
            stillFor: 0, screenReachable: true,
            consecutiveFailures: AutoMode.failureBackoffCount),
            .waitingNetwork)
    }

    func testSpeedClassification() {
        XCTAssertTrue(AutoMode.isDriving(speedMps: 10))
        XCTAssertFalse(AutoMode.isDriving(speedMps: 1))
        XCTAssertFalse(AutoMode.isDriving(speedMps: nil))
        XCTAssertFalse(AutoMode.isDriving(speedMps: -1))
        XCTAssertTrue(AutoMode.isStill(speedMps: 0))
        XCTAssertFalse(AutoMode.isStill(speedMps: nil))
    }
}
