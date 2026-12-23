import XCTest

final class GameEngineTests: XCTestCase {

    func testStartingCostsMatchReference() {
        let s = GameState()
        XCTAssertEqual(s.cost(of: .promotion), 3)
        XCTAssertEqual(s.cost(of: .gear), 5)
        XCTAssertEqual(s.cost(of: .blade), 25)
        XCTAssertEqual(s.cost(of: .automaticDrive), 40)
    }

    func testBuyDeductsAndLevelsUp() {
        var s = GameState()
        s.rings = 100
        XCTAssertTrue(s.buy(.promotion))
        XCTAssertEqual(s.promotionLevel, 1)
        XCTAssertEqual(s.rings, 97)
        XCTAssertGreaterThan(s.cost(of: .promotion), 3)
    }

    func testCannotBuyWithoutRings() {
        var s = GameState()
        s.rings = 2
        XCTAssertFalse(s.buy(.promotion))
        XCTAssertEqual(s.promotionLevel, 0)
        XCTAssertEqual(s.rings, 2)
    }

    func testPromotionArrivalAndGroups() {
        var s = GameState()
        XCTAssertEqual(s.arrivalPerMinute, 12, accuracy: 0.01)
        s.promotionLevel = 1
        XCTAssertEqual(s.arrivalPerMinute, 20.52, accuracy: 0.1)
        XCTAssertEqual(s.groupSize, 2)
        s.promotionLevel = 2
        XCTAssertGreaterThan(s.arrivalPerMinute, 34)
    }

    func testGearRatioAndSpeedLimit() {
        var s = GameState()
        XCTAssertEqual(s.crankTurnsPerDoorTurn, 5)
        s.gearLevel = 1
        XCTAssertEqual(s.crankTurnsPerDoorTurn, 4)
        XCTAssertGreaterThan(s.maxAngularVelocity, GameState().maxAngularVelocity)
        s.gearLevel = 9
        XCTAssertEqual(s.crankTurnsPerDoorTurn, 1)
    }

    func testBladeShapesAndCapacity() {
        var s = GameState()
        XCTAssertEqual(s.bladeShape, .straight)
        XCTAssertEqual(s.capacityPerChamber, 1)
        s.bladeLevel = 4
        XCTAssertEqual(s.bladeShape, .turbine)
        XCTAssertEqual(s.capacityPerChamber, 6)
        s.groupAdmissionLevel = 3
        XCTAssertEqual(s.capacityPerChamber, 9)
    }

    func testMaxLevels() {
        var s = GameState()
        s.rings = 1e18
        s.promotionLevel = 20
        XCTAssertFalse(s.buy(.promotion))
        s.gearLevel = 9
        XCTAssertFalse(s.buy(.gear))
        s.bladeLevel = 4
        XCTAssertFalse(s.buy(.blade))
    }

    func testAdmitPaysFee() {
        var s = GameState()
        let earned = s.admit(visitors: 10)
        XCTAssertEqual(earned, 10)
        XCTAssertEqual(s.rings, 10)
        XCTAssertEqual(s.totalAdmitted, 10)
        s.admissionFeeLevel = 2
        XCTAssertGreaterThan(s.admit(visitors: 10), 10)
    }

    func testFlywheelDecay() {
        var s = GameState()
        let plain = s.decayedVelocity(6, dt: 1)
        s.flywheelLevel = 5
        let heavy = s.decayedVelocity(6, dt: 1)
        XCTAssertGreaterThan(heavy, plain)
        XCTAssertEqual(s.decayedVelocity(0.0001, dt: 1), 0)
    }

    func testFlingThresholdAndBonus() {
        var s = GameState()
        XCTAssertGreaterThan(s.flingThreshold, 5)
        XCTAssertGreaterThan(s.flingBonus(combo: 10), s.flingBonus(combo: 1))
        XCTAssertEqual(GameState.onlookerBonusPercent(combo: 5), 20)
        XCTAssertEqual(GameState.onlookerBonusPercent(combo: 10_000), 100)
    }

    func testAutomaticDriveBuyTurnsOn() {
        var s = GameState()
        s.rings = 1_000
        XCTAssertTrue(s.buy(.automaticDrive))
        XCTAssertTrue(s.automaticDriveOn)
        XCTAssertGreaterThan(s.automaticSpeed, 0)
    }

    func testOfflineProgressRequiresAutomaticDrive() {
        var s = GameState()
        XCTAssertEqual(s.offlineProgress(secondsAway: 3600).visitors, 0)
        s.automaticDriveLevel = 3
        s.automaticDriveOn = true
        let off = s.offlineProgress(secondsAway: 3600)
        XCTAssertGreaterThan(off.visitors, 0)
        XCTAssertGreaterThan(off.rings, 0)
        // Capped at 8 hours.
        let capped = s.offlineProgress(secondsAway: 100 * 3600)
        XCTAssertEqual(capped.visitors, s.offlineProgress(secondsAway: 8 * 3600).visitors, accuracy: 0.001)
    }

    func testStagesAndPercent() {
        XCTAssertEqual(Stage.forAdmitted(10), .cornerShop)
        XCTAssertEqual(Stage.forAdmitted(600), .store)
        XCTAssertEqual(Stage.forAdmitted(20_000), .mall)
        XCTAssertEqual(Stage.forAdmitted(300_000), .tower)
        var s = GameState()
        s.totalAdmitted = GameState.humanity / 2
        XCTAssertEqual(s.admittedPercent, 50, accuracy: 0.001)
        s.totalAdmitted = GameState.humanity * 2
        XCTAssertEqual(s.admittedPercent, 100)
        XCTAssertTrue(s.branchComplete)
    }

    func testFormatting() {
        XCTAssertEqual(Format.number(999), "999")
        XCTAssertEqual(Format.number(1_500), "1.50K")
        XCTAssertEqual(Format.number(2_500_000), "2.50M")
        XCTAssertEqual(Format.number(8_200_000_000), "8.20B")
        XCTAssertTrue(Format.percent(0.00000037).contains("%"))
    }

    func testSaveRoundTrip() {
        var s = GameState()
        s.rings = 1234
        s.promotionLevel = 4
        s.spinEnergy = 7
        s.ownedPerks = ["wreath"]
        s.languageArabic = true
        let defaults = UserDefaults(suiteName: "dawwar.tests")!
        defaults.removePersistentDomain(forName: "dawwar.tests")
        SaveStore.save(s, defaults: defaults)
        let loaded = SaveStore.load(defaults: defaults)
        XCTAssertEqual(loaded, s)
    }

    func testResetKeepsSettings() {
        var s = GameState()
        s.rings = 500
        s.languageArabic = true
        s.darkTheme = true
        s.resetProgress()
        XCTAssertEqual(s.rings, 0)
        XCTAssertTrue(s.languageArabic)
    }

    func testGuestRoutes() {
        var s = GameState()
        XCTAssertFalse(s.routeUnlocked(1))
        s.promotionLevel = 4
        XCTAssertTrue(s.routeUnlocked(1))
        s.rings = 100_000
        XCTAssertTrue(s.buyRoute(1))
        XCTAssertEqual(s.busLevel, 1)
        XCTAssertGreaterThan(s.routeArrivalPerMinute, s.arrivalPerMinute)
        s.busLevel = 3
        XCTAssertTrue(s.routeUnlocked(2))
    }

    func testReopenAndSpinEnergy() {
        var s = GameState()
        XCTAssertFalse(s.canReopen)
        s.totalAdmitted = 100_000
        s.rings = 999
        s.promotionLevel = 6
        let pending = s.pendingSpinEnergy
        XCTAssertGreaterThan(pending, 0)
        let gained = s.reopen()
        XCTAssertEqual(gained, pending)
        XCTAssertEqual(s.spinEnergy, pending)
        XCTAssertEqual(s.totalAdmitted, 0)
        XCTAssertEqual(s.promotionLevel, 0)
        XCTAssertEqual(s.rebirths, 1)
    }

    func testPerksAndContracts() {
        var s = GameState()
        s.spinEnergy = 10
        let wreath = PerkCatalog.all.first { $0.id == "wreath" }!
        XCTAssertTrue(s.buyPerk(wreath))
        XCTAssertFalse(s.buyPerk(wreath))
        XCTAssertTrue(s.hasPerk("wreath"))
        s.franchisePoints = 1
        let contract = ContractCatalog.all.first { $0.id == "handsOff" }!
        XCTAssertTrue(s.signContract(contract))
        XCTAssertTrue(s.contractActive("handsOff"))
        XCTAssertGreaterThan(s.arrivalMultiplier, 1)
        s.toggleContract("handsOff")
        XCTAssertFalse(s.contractActive("handsOff"))
    }

    func testBranchCompletionAndSiteChoice() {
        var s = GameState()
        s.totalAdmitted = GameState.humanity
        XCTAssertTrue(s.branchComplete)
        _ = s.reopen(chooseSite: .luxury)
        XCTAssertEqual(s.branch, 2)
        XCTAssertEqual(s.site, .luxury)
        XCTAssertEqual(s.franchisePoints, 1)
        XCTAssertEqual(s.feeMultiplier, 1.8, accuracy: 0.001)
    }

    func testOrbitalGate() {
        var s = GameState()
        XCTAssertEqual(s.orbitalStage, 0)
        XCTAssertFalse(s.addOrbitalCharge(0.4))
        XCTAssertTrue(s.addOrbitalCharge(0.7))
        XCTAssertEqual(s.orbitalShips, 1)
        for _ in 0..<30 { _ = s.addOrbitalCharge(1) }
        XCTAssertGreaterThan(s.orbitalStars, 0)
        XCTAssertGreaterThanOrEqual(s.orbitalStage, 1)
    }

    func testAchievements() {
        var s = GameState()
        XCTAssertFalse(s.achievements.first { $0.id == "open" }!.unlocked)
        s.totalAdmitted = 5
        XCTAssertTrue(s.achievements.first { $0.id == "open" }!.unlocked)
        XCTAssertEqual(s.achievements.count, 20)
    }

    func testEconomySimulation() {
        // Simulate a first run: admit, buy in order, never go negative.
        var s = GameState()
        var minutes = 0
        while s.totalAdmitted < 5_000, minutes < 600 {
            minutes += 1
            let visitors = s.arrivalRate * 60
            s.admit(visitors: visitors)
            for upgrade in Upgrade.allCases where s.canAfford(upgrade) {
                _ = s.buy(upgrade)
            }
            for route in 1...3 where s.routeUnlocked(route) {
                _ = s.buyRoute(route)
            }
            XCTAssertGreaterThanOrEqual(s.rings, 0)
        }
        XCTAssertGreaterThanOrEqual(s.totalAdmitted, 5_000)
    }
}
