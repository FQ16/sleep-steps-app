import Foundation

/// Pure game logic for Dawwar. No UI, no timers: fully unit-testable.
enum Upgrade: String, CaseIterable, Codable {
    case promotion, gear, automaticDrive, blade, expansion, admissionFee, flywheel, groupAdmission

    var baseCost: Double {
        switch self {
        case .promotion: return 3
        case .gear: return 5
        case .automaticDrive: return 40
        case .blade: return 25
        case .expansion: return 150
        case .admissionFee: return 90
        case .flywheel: return 70
        case .groupAdmission: return 250
        }
    }
    var growth: Double {
        switch self {
        case .promotion: return 2.60
        case .gear: return 3.60
        case .automaticDrive: return 2.40
        case .blade: return 8.00
        case .expansion: return 2.40
        case .admissionFee: return 1.85
        case .flywheel: return 1.90
        case .groupAdmission: return 2.60
        }
    }
    var maxLevel: Int {
        switch self {
        case .blade: return 4          // straight -> scoop -> spiral -> turbine
        case .promotion: return 20
        case .gear: return 9
        case .expansion: return 12
        case .automaticDrive: return 15
        default: return 999
        }
    }
    var symbol: String {
        switch self {
        case .promotion: return "megaphone.fill"
        case .gear: return "gearshape.fill"
        case .automaticDrive: return "bolt.fill"
        case .blade: return "fanblades.fill"
        case .expansion: return "arrow.up.left.and.arrow.down.right"
        case .admissionFee: return "ticket.fill"
        case .flywheel: return "circle.dotted.circle"
        case .groupAdmission: return "person.3.fill"
        }
    }
}

enum BladeShape: Int, CaseIterable {
    case straight = 0, scoop, impeller, spiral, turbine
    var capacityPerChamber: Int { [1, 2, 3, 4, 6][rawValue] }
}

enum Stage: Int, CaseIterable {
    case cornerShop = 0, store, mall, tower
    static func forAdmitted(_ admitted: Double) -> Stage {
        switch admitted {
        case ..<500: return .cornerShop
        case ..<10_000: return .store
        case ..<250_000: return .mall
        default: return .tower
        }
    }
}

struct GameState: Codable, Equatable {
    var rings: Double = 0
    var totalAdmitted: Double = 0
    var totalEarned: Double = 0
    var totalFlings: Double = 0
    var bestCombo: Int = 0

    var promotionLevel = 0
    var gearLevel = 0
    var automaticDriveLevel = 0
    var bladeLevel = 0
    var expansionLevel = 0
    var admissionFeeLevel = 0
    var flywheelLevel = 0
    var groupAdmissionLevel = 0

    var automaticDriveOn = false
    var languageArabic = false
    var soundOn = true
    var hapticsOn = true
    var crowdLimit = 120
    var seenIntro = false
    var busLevel = 0
    var trainLevel = 0
    var planeLevel = 0
    var spinEnergy: Double = 0
    var totalSpinEnergy: Double = 0
    var rebirths = 0
    var branch = 1
    var siteRaw = 0
    var franchisePoints = 0
    var ownedPerks: [String] = []
    var ownedContracts: [String] = []
    var activeContracts: [String] = []
    var adminTeamOn = false
    var adminSkipped: [String] = []
    var darkTheme = false
    var whiteBrightness: Double = 0.93
    var holdToTurn = false
    var drawTickets = 0
    var rushHoursSeen = 0
    var crankTurnsTotal: Double = 0
    var playSeconds: Double = 0
    var orbitalCharge: Double = 0
    var orbitalShips = 0
    var orbitalStars = 0
    var orbitalSpecialShips = 0
    var seenGuests: [String] = []
    var endingSeen = false
    var lastSeen: Double = 0   // seconds since 1970

    static let humanity: Double = 8_200_000_000

    func hasPerk(_ id: String) -> Bool { ownedPerks.contains(id) }
    func contractActive(_ id: String) -> Bool { activeContracts.contains(id) }
    var arrivalMultiplier: Double {
        var m = 1.0
        if hasPerk("regulars") { m *= 1.35 }
        if contractActive("promotionDeal") { m *= 1.25 }
        if contractActive("handsOff") { m *= 1.15 }
        if siteRaw == 2 { m *= 0.65 }        // luxury: fewer walk-ins
        return m
    }
    var feeMultiplier: Double {
        var m = 1.0
        if hasPerk("trustFund") { m *= 1.40 }
        if contractActive("grandOpening") { m *= 1.20 }
        if siteRaw == 2 { m *= 1.8 }          // luxury store
        if siteRaw == 3 { m *= 1.5 }          // airport deadlines
        return m
    }
    var costMultiplier: Double {
        var m = 1.0
        if hasPerk("promotionDealPerk") { m *= 0.85 }
        if contractActive("gearGuild") { m *= 0.90 }
        return m
    }

    func level(of upgrade: Upgrade) -> Int {
        switch upgrade {
        case .promotion: return promotionLevel
        case .gear: return gearLevel
        case .automaticDrive: return automaticDriveLevel
        case .blade: return bladeLevel
        case .expansion: return expansionLevel
        case .admissionFee: return admissionFeeLevel
        case .flywheel: return flywheelLevel
        case .groupAdmission: return groupAdmissionLevel
        }
    }

    mutating func setLevel(_ level: Int, of upgrade: Upgrade) {
        switch upgrade {
        case .promotion: promotionLevel = level
        case .gear: gearLevel = level
        case .automaticDrive: automaticDriveLevel = level
        case .blade: bladeLevel = level
        case .expansion: expansionLevel = level
        case .admissionFee: admissionFeeLevel = level
        case .flywheel: flywheelLevel = level
        case .groupAdmission: groupAdmissionLevel = level
        }
    }

    func cost(of upgrade: Upgrade) -> Double {
        let lvl = level(of: upgrade)
        guard lvl < upgrade.maxLevel else { return .infinity }
        return max(1, (upgrade.baseCost * pow(upgrade.growth, Double(lvl)) * costMultiplier).rounded())
    }

    func canAfford(_ upgrade: Upgrade) -> Bool { rings >= cost(of: upgrade) }

    @discardableResult
    mutating func buy(_ upgrade: Upgrade) -> Bool {
        let price = cost(of: upgrade)
        guard price.isFinite, rings >= price else { return false }
        rings -= price
        setLevel(level(of: upgrade) + 1, of: upgrade)
        if upgrade == .automaticDrive { automaticDriveOn = true }
        return true
    }

    // MARK: Derived rates
    /// Visitors arriving per second before onlooker bonus.
    var arrivalPerMinute: Double { 12.0 * pow(1.71, Double(promotionLevel)) }
    var routeArrivalPerMinute: Double {
        arrivalPerMinute
            + (busLevel > 0 ? 90.0 * pow(1.8, Double(busLevel - 1)) : 0)
            + (trainLevel > 0 ? 600.0 * pow(1.9, Double(trainLevel - 1)) : 0)
            + (planeLevel > 0 ? 4000.0 * pow(2.0, Double(planeLevel - 1)) : 0)
    }
    var arrivalRate: Double { routeArrivalPerMinute / 60.0 * arrivalMultiplier }
    var groupSize: Int { 1 + promotionLevel }
    /// Crank turns needed for one door turn (5 at start, 4 after first gear, as shown in-game).
    var crankTurnsPerDoorTurn: Double { max(1.0, 5.0 - Double(gearLevel)) }
    /// Rings paid by each admitted visitor.
    var admissionFee: Double { pow(1.55, Double(admissionFeeLevel)) * feeMultiplier }
    /// How many real visitors one on-screen person represents as the crowd scales.
    var batchSize: Double { max(1, pow(1.65, Double(promotionLevel + busLevel + trainLevel * 2 + planeLevel * 3)).rounded()) }
    var bladeShape: BladeShape { BladeShape(rawValue: min(bladeLevel, 4)) ?? .straight }
    var capacityPerChamber: Int { bladeShape.capacityPerChamber + groupAdmissionLevel }
    /// Door radius multiplier from expansion.
    var doorScale: Double { min(1.72, 1.0 + Double(expansionLevel) * 0.06) }
    /// Hand torque multiplier from gears (applied to release velocity and velocity cap).
    var gearMultiplier: Double { 5.0 / crankTurnsPerDoorTurn }
    var maxAngularVelocity: Double { 8.0 * pow(1.05, Double(gearLevel)) + Double(gearLevel) * 0.35 }
    /// Automatic drive target speed in rad/s.
    var automaticSpeed: Double { automaticDriveLevel == 0 ? 0 : 1.1 + Double(automaticDriveLevel) * 0.38 }
    /// Speed above which loaded visitors get flung instead of admitted normally.
    var flingThreshold: Double { 7.2 + Double(bladeLevel) * 0.8 + Double(expansionLevel) * 0.08 }
    var stage: Stage { Stage.forAdmitted(totalAdmitted) }
    var admittedPercent: Double { min(100, totalAdmitted / GameState.humanity * 100) }

    /// Angular velocity after friction for dt seconds (flywheel upgrade slows decay).
    func decayedVelocity(_ velocity: Double, dt: Double) -> Double {
        let friction = 0.55 / (1.0 + Double(flywheelLevel) * 0.30)
        let v = velocity * exp(-friction * dt)
        return abs(v) < 0.001 ? 0 : v
    }

    /// Onlooker walk-in bonus percent for a fling combo (capped at +100%).
    static func onlookerBonusPercent(combo: Int) -> Double {
        min(100, Double(max(0, combo)) * 4)
    }

    /// Bonus rings for one flung visitor at the given combo.
    func flingBonus(combo: Int) -> Double {
        admissionFee * (1.0 + Double(max(1, combo)) * 0.25)
    }

    @discardableResult
    mutating func admit(visitors: Double) -> Double {
        guard visitors > 0 else { return 0 }
        let earned = visitors * admissionFee
        totalAdmitted += visitors
        rings += earned
        totalEarned += earned
        return earned
    }

    /// Conservative offline progress while the app was closed (automatic drive only).
    /// Returns (visitors, rings) without mutating; caller applies via admit().
    func offlineProgress(secondsAway: Double) -> (visitors: Double, rings: Double) {
        guard automaticDriveOn, automaticDriveLevel > 0, secondsAway > 60 else { return (0, 0) }
        let capped = min(secondsAway, 8 * 3600)
        let revolutionsPerSecond = automaticSpeed / (2 * Double.pi)
        let throughput = revolutionsPerSecond * 4 * Double(capacityPerChamber) * batchSize
        let visitors = min(arrivalRate * batchSize, throughput) * capped * 0.5
        return (visitors, visitors * admissionFee)
    }

    mutating func resetProgress() {
        let keepArabic = languageArabic, keepSound = soundOn, keepHaptics = hapticsOn
        let keepCrowd = crowdLimit, keepIntro = seenIntro
        self = GameState()
        languageArabic = keepArabic; soundOn = keepSound; hapticsOn = keepHaptics
        crowdLimit = keepCrowd; seenIntro = keepIntro
    }
}

enum Format {
    static func number(_ value: Double) -> String {
        let v = abs(value)
        let sign = value < 0 ? "-" : ""
        switch v {
        case ..<1_000:
            return sign + (v == v.rounded() ? String(Int(v)) : String(format: "%.1f", v))
        case ..<1_000_000:
            return sign + trim(v / 1_000) + "K"
        case ..<1_000_000_000:
            return sign + trim(v / 1_000_000) + "M"
        case ..<1_000_000_000_000:
            return sign + trim(v / 1_000_000_000) + "B"
        default:
            return sign + trim(v / 1_000_000_000_000) + "T"
        }
    }
    private static func trim(_ v: Double) -> String {
        if v >= 100 { return String(format: "%.0f", v) }
        if v >= 10 { return String(format: "%.1f", v) }
        return String(format: "%.2f", v)
    }
    static func percent(_ value: Double) -> String {
        if value == 0 { return "0%" }
        if value < 0.000001 { return String(format: "%.9f%%", value) }
        if value < 0.01 { return String(format: "%.7f%%", value) }
        if value < 1 { return String(format: "%.4f%%", value) }
        return String(format: "%.2f%%", value)
    }
    static func rate(_ value: Double) -> String {
        value < 10 ? String(format: "%.1f", value) : number(value)
    }
}

enum SaveStore {
    static let key = "dawwar.save.v1"
    static func save(_ state: GameState, defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(state) {
            defaults.set(data, forKey: key)
        }
    }
    static func load(defaults: UserDefaults = .standard) -> GameState? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(GameState.self, from: data)
    }
}
