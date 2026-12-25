import Foundation

/// Pure decision logic for automatic sending, unit-tested.
///
/// Battery rule (Ayoub's requirement): full sending only in the car.
/// Outside it, only low-power movement monitoring runs; sending and
/// high accuracy stop when still or when the car screen is unreachable,
/// and resume by themselves on movement / network return.
enum AutoMode {
    enum State: Equatable {
        case off            // user stopped everything
        case monitoring     // low-power watch, not sending
        case sending        // in the car, full accuracy + sending
        case waitingNetwork // moving but screen unreachable: probe rarely
        case still          // parked: paused, low-power watch only
    }

    /// Speed above this (m/s, ~7 km/h) counts as driving.
    static let drivingSpeedMps = 2.0
    /// Below this (m/s) counts as still.
    static let stillSpeedMps = 0.5
    /// Still this long before pausing sending.
    static let stillPauseSeconds: TimeInterval = 180
    /// Failed sends in a row before backing off to rare probes.
    static let failureBackoffCount = 5
    /// Probe interval while waiting for the screen's network.
    static let probeIntervalSeconds: TimeInterval = 30

    static func isDriving(speedMps: Double?) -> Bool {
        guard let speed = speedMps, speed >= 0 else { return false }
        return speed >= drivingSpeedMps
    }

    static func isStill(speedMps: Double?) -> Bool {
        guard let speed = speedMps, speed >= 0 else { return false }
        return speed < stillSpeedMps
    }

    /// Decide the next state from the current facts.
    static func decide(autoEnabled: Bool,
                       paired: Bool,
                       driving: Bool,
                       stillFor: TimeInterval,
                       screenReachable: Bool,
                       consecutiveFailures: Int) -> State {
        guard autoEnabled, paired else { return .off }
        if !screenReachable
            || consecutiveFailures >= failureBackoffCount {
            // Moving but the screen is not there: keep watching
            // cheaply and probe rarely instead of hammering GPS+Wi-Fi.
            return driving ? .waitingNetwork : .monitoring
        }
        if driving { return .sending }
        if stillFor >= stillPauseSeconds { return .still }
        return .sending
    }

    static func label(_ state: State) -> String {
        switch state {
        case .off: return "موقوف"
        case .monitoring:
            return "يراقب الحركة بخفة — ما يرسل ولا يستهلك بطارية"
        case .sending: return "يرسل لشاشة السيارة ✓"
        case .waitingNetwork:
            return "بانتظار شبكة الشاشة — يجرب كل شوي بخفة"
        case .still:
            return "واقف — الإرسال موقوف لتوفير البطارية،"
                + " يرجع مع الحركة"
        }
    }
}
