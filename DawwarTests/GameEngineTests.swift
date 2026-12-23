import XCTest

final class GameEngineTests: XCTestCase {

    // MARK: Gate math

    func testMultiplyGate() {
        let gate = Gate(row: 0, y: 0.32, isLeft: true, kind: .multiply, value: 3,
                        moving: false, phase: 0)
        XCTAssertEqual(gate.applied(to: 7), 21)
        XCTAssertEqual(gate.label, "×3")
    }

    func testAddGate() {
        let gate = Gate(row: 0, y: 0.32, isLeft: false, kind: .add, value: 12,
                        moving: false, phase: 0)
        XCTAssertEqual(gate.applied(to: 5), 17)
    }

    func testDivideGateFloorsAndKeepsOne() {
        let gate = Gate(row: 2, y: 0.78, isLeft: false, kind: .divide, value: 2,
                        moving: false, phase: 0)
        XCTAssertEqual(gate.applied(to: 9), 4)
        XCTAssertEqual(gate.applied(to: 1), 1)
    }

    func testSubtractGateCanWipeSquad() {
        let gate = Gate(row: 2, y: 0.78, isLeft: false, kind: .subtract, value: 10,
                        moving: false, phase: 0)
        XCTAssertEqual(gate.applied(to: 4), 0)
        XCTAssertEqual(gate.applied(to: 25), 15)
    }

    func testMovingGateSlidesAndHitTestFollows() {
        let gate = Gate(row: 1, y: 0.55, isLeft: true, kind: .multiply, value: 2,
                        moving: true, phase: 0)
        let early = gate.centerX(at: 0)
        let later = gate.centerX(at: 1.0)
        XCTAssertNotEqual(early, later, accuracy: 0.001)
        XCTAssertTrue(gate.contains(x: later, at: 1.0))
        XCTAssertFalse(gate.contains(x: 0.98, at: 1.0))
        let still = Gate(row: 1, y: 0.55, isLeft: true, kind: .multiply, value: 2,
                         moving: false, phase: 0)
        XCTAssertEqual(still.centerX(at: 99), 0.25, accuracy: 0.0001)
    }

    func testEveryLevelHasGoodGateEachRow() {
        for level in 1...240 {
            let spec = LevelSpec.make(level: level)
            XCTAssertEqual(spec.gates.count, 6, "level \(level)")
            for row in 0...2 {
                let rowGates = spec.gates.filter { $0.row == row }
                XCTAssertEqual(rowGates.count, 2)
                XCTAssertTrue(rowGates.contains { $0.kind.isGood },
                              "level \(level) row \(row) has no good gate")
            }
            // A sensible lane always beats a single un-multiplied shot.
            let best = max(spec.chainResult(x: 0.25, shot: 1),
                           spec.chainResult(x: 0.75, shot: 1))
            XCTAssertGreaterThan(best, 4, "level \(level) best chain too weak")
        }
    }

    // MARK: Levels

    func testBossEveryTenLevels() {
        for level in 1...240 {
            XCTAssertEqual(LevelSpec.make(level: level).isBoss, level % 10 == 0,
                           "level \(level)")
        }
    }

    func testDifficultyStrictlyIncreases() {
        var previous = 0.0
        for level in 1...240 {
            let difficulty = LevelSpec.make(level: level).difficulty
            XCTAssertGreaterThan(difficulty, previous, "level \(level)")
            previous = difficulty
        }
    }

    func testEnemyStrengthGrowsWithLevel() {
        let early = LevelSpec.make(level: 1)
        let mid = LevelSpec.make(level: 50)
        let late = LevelSpec.make(level: 200)
        XCTAssertLessThan(early.enemyBaseHP, mid.enemyBaseHP)
        XCTAssertLessThan(mid.enemyBaseHP, late.enemyBaseHP)
        XCTAssertLessThan(early.enemyCount, late.enemyCount)
        XCTAssertLessThan(early.reward, late.reward)
    }

    func testThemesRotate() {
        XCTAssertEqual(LevelSpec.make(level: 1).themeIndex, 0)
        XCTAssertEqual(LevelSpec.make(level: 11).themeIndex, 1)
        XCTAssertEqual(LevelSpec.make(level: 81).themeIndex, 0)
    }

    func testLevelGenerationDeterministic() {
        XCTAssertEqual(LevelSpec.make(level: 37), LevelSpec.make(level: 37))
    }

    // MARK: Upgrades & economy

    func testUpgradeCostsScale() {
        var u = Upgrades()
        let first = u.cost(of: .power)
        u.increment(.power)
        XCTAssertGreaterThan(u.cost(of: .power), first)
        for kind in UpgradeKind.allCases {
            XCTAssertGreaterThan(Upgrades().cost(of: kind), 0)
        }
    }

    func testUpgradeEffects() {
        let base = PlayerStats.make(upgrades: Upgrades(), growth: 1)
        var u = Upgrades()
        u.power = 5; u.rate = 5; u.start = 3; u.base = 4; u.champion = 4
        let boosted = PlayerStats.make(upgrades: u, growth: 1)
        XCTAssertGreaterThan(boosted.power, base.power)
        XCTAssertGreaterThan(boosted.fireRate, base.fireRate)
        XCTAssertGreaterThan(boosted.shotCount, base.shotCount)
        XCTAssertGreaterThan(boosted.baseHP, base.baseHP)
        XCTAssertLessThan(boosted.championPeriod, base.championPeriod)
        XCTAssertGreaterThan(boosted.championHP, base.championHP)
        XCTAssertGreaterThan(boosted.championKillRate, base.championKillRate)
    }

    func testEconomyKeepsUpgradesAffordable() {
        let result = EconomySim.run(levels: 200)
        // A steady stream of purchases, never a dead economy.
        XCTAssertGreaterThan(result.purchases, 120)
        XCTAssertGreaterThan(result.upgrades.totalLevels, 120)
        // Every track gets bought by the greedy buyer.
        for kind in UpgradeKind.allCases {
            XCTAssertGreaterThan(result.upgrades.level(of: kind), 10, "\(kind)")
        }
    }

    func testFirstRewardBuysAnUpgrade() {
        let reward = LevelSpec.make(level: 1).reward
        let cheapest = UpgradeKind.allCases.map { Upgrades().cost(of: $0) }.min() ?? 0
        XCTAssertGreaterThanOrEqual(reward, cheapest)
    }

    // MARK: Simulation / balance

    func testAutoplayWinsEarlyLevelsWithoutUpgrades() {
        let result = GameEngine.simulate(level: 1, upgrades: Upgrades())
        XCTAssertEqual(result.status, .won)
        XCTAssertLessThan(result.seconds, 90)
    }

    func testAutoplayWinsSampledLevelsWithEarnedUpgrades() {
        for level in [10, 30, 50, 100, 150, 200] {
            let earned = EconomySim.run(levels: level - 1).upgrades
            let result = GameEngine.simulate(level: level, upgrades: earned)
            XCTAssertEqual(result.status, .won,
                           "level \(level) should be winnable, took \(result.seconds)s")
            XCTAssertLessThan(result.seconds, 120, "level \(level) too slow")
        }
    }

    func testNoUpgradesEventuallyLoses() {
        // Upgrades must matter: a fresh player cannot coast deep into the game.
        let result = GameEngine.simulate(level: 50, upgrades: Upgrades())
        XCTAssertEqual(result.status, .lost)
    }

    func testSimulationDeterministic() {
        let a = GameEngine.simulate(level: 12, upgrades: EconomySim.run(levels: 11).upgrades)
        let b = GameEngine.simulate(level: 12, upgrades: EconomySim.run(levels: 11).upgrades)
        XCTAssertEqual(a.status, b.status)
        XCTAssertEqual(a.seconds, b.seconds, accuracy: 0.001)
    }

    // MARK: Combat & bases

    func testCannonClampedToArena() {
        var engine = GameEngine(level: 1, upgrades: Upgrades())
        engine.setCannon(x: -5)
        XCTAssertEqual(engine.cannonX, 0.08, accuracy: 0.0001)
        engine.setCannon(x: 5)
        XCTAssertEqual(engine.cannonX, 0.92, accuracy: 0.0001)
    }

    func testMobGrowsThroughGates() {
        var engine = GameEngine(level: 1, upgrades: Upgrades())
        engine.setCannon(x: 0.25)
        engine.start()
        var peak = 0.0
        for _ in 0..<(30 * 20) {
            engine.tick(dt: 1.0 / 30.0)
            peak = max(peak, engine.blueMobTotal)
            if engine.status != .playing { break }
        }
        XCTAssertGreaterThan(peak, 20, "mob should multiply well past the starting burst")
    }

    func testChampionSpawnsAndFights() {
        var u = Upgrades()
        u.champion = 10
        var engine = GameEngine(level: 1, upgrades: u)
        engine.setCannon(x: 0.25)
        engine.start()
        var sawChampion = false
        for _ in 0..<(30 * 30) {
            engine.tick(dt: 1.0 / 30.0)
            if engine.squads.contains(where: { $0.isChampion && $0.side == .blue }) {
                sawChampion = true
                break
            }
            if engine.status != .playing { break }
        }
        XCTAssertTrue(sawChampion)
    }

    func testEntityCapAndMerging() {
        var engine = GameEngine(level: 200, upgrades: EconomySim.run(levels: 199).upgrades)
        engine.setCannon(x: 0.25)
        engine.start()
        var peakEntities = 0
        for _ in 0..<(30 * 60) {
            engine.tick(dt: 1.0 / 30.0)
            peakEntities = max(peakEntities, engine.squads.count)
            if engine.status != .playing { break }
        }
        XCTAssertLessThanOrEqual(peakEntities, GameEngine.maxEntities + 12)
    }

    func testDrawnCountCapped() {
        let huge = Squad(id: 1, side: .blue, x: 0.5, y: 0.5, count: 5_000_000,
                         hp: 5_000_000, power: 1, speed: 0.1, isChampion: false,
                         gateMask: 0, wobble: 0)
        XCTAssertEqual(GameEngine.drawnCount(for: huge), GameEngine.maxDrawnPerSquad)
        let small = Squad(id: 2, side: .blue, x: 0.5, y: 0.5, count: 3,
                          hp: 3, power: 1, speed: 0.1, isChampion: false,
                          gateMask: 0, wobble: 0)
        XCTAssertEqual(GameEngine.drawnCount(for: small), 3)
    }

    func testWinWhenEnemyBaseDestroyed() {
        var u = Upgrades()
        u.power = 30; u.start = 20; u.rate = 20
        let result = GameEngine.simulate(level: 1, upgrades: u)
        XCTAssertEqual(result.status, .won)
        XCTAssertLessThan(result.seconds, 30)
    }

    func testReadyEngineDoesNotTick() {
        var engine = GameEngine(level: 1, upgrades: Upgrades())
        engine.tick(dt: 1)
        XCTAssertEqual(engine.status, .ready)
        XCTAssertEqual(engine.time, 0, accuracy: 0.0001)
        XCTAssertTrue(engine.squads.isEmpty)
    }

    // MARK: Save round-trip

    func testSaveRoundTrip() {
        var save = SaveData()
        save.level = 42
        save.coins = 12345
        save.upgrades.power = 7
        save.upgrades.champion = 3
        save.language = "en"
        save.soundOn = false
        save.wins = 41
        let restored = SaveData.decoded(from: save.encoded())
        XCTAssertEqual(restored, save)
    }

    func testCorruptSaveFallsBackToDefaults() {
        let restored = SaveData.decoded(from: Data("not json".utf8))
        XCTAssertEqual(restored.level, 1)
        XCTAssertEqual(restored.language, "ar")
        XCTAssertEqual(SaveData.decoded(from: nil).level, 1)
    }

    func testFormatNumber() {
        XCTAssertEqual(formatNumber(950), "950")
        XCTAssertEqual(formatNumber(12_500), "12.5K")
        XCTAssertEqual(formatNumber(3_400_000), "3.4M")
        XCTAssertEqual(formatNumber(2_000_000_000), "2.0B")
    }
}
