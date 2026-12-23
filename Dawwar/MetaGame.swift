import Foundation

enum BranchSite: Int, CaseIterable {
    case main = 0, seaside, luxury, airport
    var nameEN: String { ["Main Branch", "Seaside", "Luxury Store", "Airport"][rawValue] }
    var nameAR: String { ["الفرع الرئيسي", "الشاطئ", "المتجر الفاخر", "المطار"][rawValue] }
    var descEN: String {
        ["The corner shop where it all began.",
         "Guests arrive along the beach; water taxis and cruise ships bring more. Wind helps or hinders the door.",
         "Admission pays 1.8x, fewer walk-ins. VIP motorcades tip extra — if the door stays calm.",
         "Half walk the terminal, half arrive by helicopter and plane. Boarding deadlines pay 1.5x."][rawValue]
    }
}

struct Perk: Identifiable {
    let id: String
    let group: String
    let nameEN: String
    let nameAR: String
    let descEN: String
    let cost: Double
}

enum PerkCatalog {
    static let all: [Perk] = [
        Perk(id: "wreath", group: "Opening", nameEN: "Grand Opening Wreath", nameAR: "إكليل الافتتاح", descEN: "Start every run with bonus Rings.", cost: 1),
        Perk(id: "regulars", group: "Opening", nameEN: "Regulars", nameAR: "الزبائن الدائمون", descEN: "All guest routes arrive 35% faster.", cost: 3),
        Perk(id: "promotionDealPerk", group: "Opening", nameEN: "Promotion Deal", nameAR: "صفقة الترويج", descEN: "Every upgrade costs 15% less.", cost: 5),
        Perk(id: "gearGuild", group: "Crank", nameEN: "Gear Guild", nameAR: "نقابة التروس", descEN: "Start with Gear Replacement Lv.1.", cost: 2),
        Perk(id: "flywheelPro", group: "Crank", nameEN: "Heavy Flywheel", nameAR: "حدافة ثقيلة", descEN: "Start with Flywheel Lv.2; momentum lasts longer.", cost: 3),
        Perk(id: "gulpMaster", group: "Crank", nameEN: "Gulp Master", nameAR: "سيد البلع", descEN: "Gulp charges twice as fast.", cost: 4),
        Perk(id: "groupHeadStart", group: "Scale", nameEN: "Group Head Start", nameAR: "بداية جماعية", descEN: "Start with Group Admission Lv.2.", cost: 3),
        Perk(id: "giantInvitation", group: "Scale", nameEN: "Giant Invitation", nameAR: "دعوة العمالقة", descEN: "Giant guests visit far more often.", cost: 6),
        Perk(id: "adDrone", group: "Scale", nameEN: "Ad Drone", nameAR: "درون الإعلانات", descEN: "A drone pops ad balloons for you.", cost: 5),
        Perk(id: "adminTeam", group: "Head Office", nameEN: "Admin Team", nameAR: "الفريق الإداري", descEN: "The Admin Team auto-buys upgrades for you.", cost: 4),
        Perk(id: "trustFund", group: "Head Office", nameEN: "Head Office Trust", nameAR: "ثقة الإدارة", descEN: "Admission pays 40% more.", cost: 6),
        Perk(id: "nightShift", group: "Head Office", nameEN: "Night Shift", nameAR: "الوردية الليلية", descEN: "Offline automatic-drive progress doubles.", cost: 4),
    ]
    static let groups = ["Opening", "Crank", "Scale", "Head Office"]
}

struct Contract: Identifiable {
    let id: String
    let nameEN: String
    let descEN: String
}

enum ContractCatalog {
    static let all: [Contract] = [
        Contract(id: "handsOn", nameEN: "Hands-On", descEN: "Hand cranking is stronger; fling combos pay more."),
        Contract(id: "handsOff", nameEN: "Hands-Off", descEN: "Guests arrive 15% faster while you idle."),
        Contract(id: "grandOpening", nameEN: "Grand Opening", descEN: "Admission pays 20% more."),
        Contract(id: "groupHeadStartC", nameEN: "Group Head Start", descEN: "Start each branch with Group Admission Lv.2."),
        Contract(id: "promotionDeal", nameEN: "Promotion Deal", descEN: "All guest routes arrive 25% faster."),
        Contract(id: "giantRegulars", nameEN: "Giant Regulars", descEN: "Giants visit regularly from the first branch."),
        Contract(id: "gearGuild", nameEN: "Gear Guild", descEN: "Upgrades cost 10% less."),
        Contract(id: "busRoutes", nameEN: "Bus Routes", descEN: "Start with the bus route open."),
        Contract(id: "expansionFestival", nameEN: "Expansion Festival", descEN: "Door Expansion starts at Lv.2."),
        Contract(id: "rushHourClub", nameEN: "Rush Hour Club", descEN: "Rush hours come twice as often."),
        Contract(id: "balloonFleet", nameEN: "Balloon Fleet", descEN: "Ad balloons drift by far more often."),
    ]
}

enum GuestKind: String, CaseIterable {
    case visitor, idol, tourGuide, parade, courier, repairRobot, delivery, giant, vip
    var nameEN: String {
        switch self {
        case .visitor: return "Visitor"
        case .idol: return "Idol"
        case .tourGuide: return "Tour Guide"
        case .parade: return "Festival Parade"
        case .courier: return "Courier"
        case .repairRobot: return "Repair Robot"
        case .delivery: return "Big Delivery"
        case .giant: return "Giant Guest"
        case .vip: return "VIP"
        }
    }
    var payMultiplier: Double {
        switch self {
        case .visitor: return 1
        case .idol: return 25
        case .tourGuide: return 8
        case .parade: return 15
        case .courier: return 5
        case .repairRobot: return 10
        case .delivery: return 20
        case .giant: return 300
        case .vip: return 50
        }
    }
}

extension GameState {
    var site: BranchSite { BranchSite(rawValue: siteRaw) ?? .main }

    /// Spin Energy this run would pay out on Reopen.
    var pendingSpinEnergy: Double {
        guard totalAdmitted >= 1_000 else { return 0 }
        return max(1, (pow(totalAdmitted / 1_000, 0.42)).rounded())
    }
    var canReopen: Bool { pendingSpinEnergy > 0 }
    var branchComplete: Bool { totalAdmitted >= GameState.humanity }

    /// Reopen the company: reset the run, keep permanent progress, gain Spin Energy.
    @discardableResult
    mutating func reopen(chooseSite: BranchSite? = nil) -> Double {
        let gained = pendingSpinEnergy
        guard gained > 0 else { return 0 }
        let completed = branchComplete
        spinEnergy += gained
        totalSpinEnergy += gained
        rebirths += 1
        if completed {
            branch += 1
            franchisePoints += 1
            if let chooseSite { siteRaw = chooseSite.rawValue }
        }
        // Reset run-only progress.
        rings = hasPerk("wreath") ? 50 : 0
        totalAdmitted = 0
        promotionLevel = 0
        gearLevel = hasPerk("gearGuild") ? 1 : 0
        automaticDriveLevel = 0
        automaticDriveOn = false
        bladeLevel = 0
        expansionLevel = contractActive("expansionFestival") ? 2 : 0
        admissionFeeLevel = 0
        flywheelLevel = hasPerk("flywheelPro") ? 2 : 0
        groupAdmissionLevel = (hasPerk("groupHeadStart") || contractActive("groupHeadStartC")) ? 2 : 0
        busLevel = contractActive("busRoutes") ? 1 : 0
        trainLevel = 0
        planeLevel = 0
        endingSeen = false
        return gained
    }

    @discardableResult
    mutating func buyPerk(_ perk: Perk) -> Bool {
        guard !ownedPerks.contains(perk.id), spinEnergy >= perk.cost else { return false }
        spinEnergy -= perk.cost
        ownedPerks.append(perk.id)
        return true
    }

    @discardableResult
    mutating func signContract(_ contract: Contract) -> Bool {
        guard !ownedContracts.contains(contract.id), franchisePoints > 0 else { return false }
        franchisePoints -= 1
        ownedContracts.append(contract.id)
        if !activeContracts.contains(contract.id) { activeContracts.append(contract.id) }
        return true
    }

    mutating func toggleContract(_ id: String) {
        if let i = activeContracts.firstIndex(of: id) { activeContracts.remove(at: i) }
        else if ownedContracts.contains(id) { activeContracts.append(id) }
    }

    // Guest routes (walk-ins = Promotion, then bus / train / plane).
    func routeLevel(_ route: Int) -> Int { [promotionLevel, busLevel, trainLevel, planeLevel][route] }
    func routeCost(_ route: Int) -> Double {
        switch route {
        case 1: return (400.0 * pow(2.6, Double(busLevel)) * costMultiplier).rounded()
        case 2: return (20_000.0 * pow(2.8, Double(trainLevel)) * costMultiplier).rounded()
        case 3: return (800_000.0 * pow(3.0, Double(planeLevel)) * costMultiplier).rounded()
        default: return cost(of: .promotion)
        }
    }
    func routeUnlocked(_ route: Int) -> Bool {
        switch route {
        case 1: return promotionLevel >= 4 || busLevel > 0
        case 2: return busLevel >= 3 || trainLevel > 0
        case 3: return trainLevel >= 3 || planeLevel > 0
        default: return true
        }
    }
    @discardableResult
    mutating func buyRoute(_ route: Int) -> Bool {
        guard routeUnlocked(route) else { return false }
        let price = routeCost(route)
        guard rings >= price else { return false }
        rings -= price
        switch route {
        case 1: busLevel += 1
        case 2: trainLevel += 1
        case 3: planeLevel += 1
        default: promotionLevel += 1
        }
        return true
    }

    // Orbital Gate side story.
    var orbitalStage: Int {
        switch orbitalShips {
        case ..<10: return 0
        case ..<40: return 1
        case ..<120: return 2
        default: return 3
        }
    }
    var orbitalStageName: String {
        ["50 m Launch Ring", "400 m Orbital Ring", "2 km Warp Gate", "8 km Faster-Than-Light Gate"][orbitalStage]
    }
    /// Add ring charge; returns true when a ship launches.
    @discardableResult
    mutating func addOrbitalCharge(_ amount: Double) -> Bool {
        orbitalCharge += amount
        guard orbitalCharge >= 1 else { return false }
        orbitalCharge -= 1
        orbitalShips += 1
        if orbitalShips % 3 == 0, orbitalStars < 33 { orbitalStars += 1 }
        if orbitalShips % 7 == 0, orbitalSpecialShips < 16 { orbitalSpecialShips += 1 }
        return true
    }
}

struct Achievement: Identifiable {
    let id: String
    let nameEN: String
    let descEN: String
    let unlocked: Bool
}

extension GameState {
    var achievements: [Achievement] {
        [
            Achievement(id: "open", nameEN: "Open for Business", descEN: "Let your first visitor through the door.", unlocked: totalAdmitted >= 1),
            Achievement(id: "local", nameEN: "Local", descEN: "Admit 100 visitors.", unlocked: totalAdmitted >= 100),
            Achievement(id: "bus", nameEN: "Bus Stop", descEN: "Open the bus route.", unlocked: busLevel > 0),
            Achievement(id: "subway", nameEN: "Subway", descEN: "Open the train route.", unlocked: trainLevel > 0),
            Achievement(id: "department", nameEN: "Department", descEN: "Grow into a department store.", unlocked: stage.rawValue >= 1),
            Achievement(id: "tower", nameEN: "Landmark", descEN: "Grow into the headquarters tower.", unlocked: stage.rawValue >= 3),
            Achievement(id: "fling1", nameEN: "Fling ×1", descEN: "Fling your first guest.", unlocked: totalFlings >= 1),
            Achievement(id: "fling100", nameEN: "Fling ×100", descEN: "Reach a Fling combo of 100.", unlocked: bestCombo >= 100),
            Achievement(id: "cannon", nameEN: "Human Cannon", descEN: "Reach a Fling combo of 1,000.", unlocked: bestCombo >= 1_000),
            Achievement(id: "rush", nameEN: "Rush Hour", descEN: "Get your first rush hour.", unlocked: rushHoursSeen >= 1),
            Achievement(id: "gulp", nameEN: "Gulp", descEN: "Fill the Gulp by turning the crank.", unlocked: drawTickets > 0 || totalFlings >= 50),
            Achievement(id: "calluses", nameEN: "Calluses", descEN: "Turn the crank 1,000 times by hand.", unlocked: crankTurnsTotal >= 1_000),
            Achievement(id: "master", nameEN: "Master's Hand", descEN: "Turn the crank 10,000 times by hand.", unlocked: crankTurnsTotal >= 10_000),
            Achievement(id: "billion", nameEN: "A Billion Visitors", descEN: "Admit 1,000,000,000 visitors.", unlocked: totalAdmitted >= 1_000_000_000),
            Achievement(id: "rings10b", nameEN: "Ten Billion Rings", descEN: "Take in 10,000,000,000 Rings in total.", unlocked: totalEarned >= 10_000_000_000),
            Achievement(id: "reopen10", nameEN: "Tenth Opening", descEN: "Reopen 10 times.", unlocked: rebirths >= 10),
            Achievement(id: "contracts5", nameEN: "Growing Franchise", descEN: "Sign 5 contracts.", unlocked: ownedContracts.count >= 5),
            Achievement(id: "collection", nameEN: "Complete Collection", descEN: "Fill the guest, building and blade collections.", unlocked: seenGuests.count >= GuestKind.allCases.count && bladeLevel >= 4),
            Achievement(id: "orbital", nameEN: "Orbital Gate", descEN: "Launch your first ship at the Orbital Gate.", unlocked: orbitalShips >= 1),
            Achievement(id: "closing", nameEN: "Closing Time", descEN: "Admit all of humanity.", unlocked: branchComplete),
        ]
    }
}
