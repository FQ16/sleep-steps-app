import Foundation

// MARK: - Pure game logic for «جيش البوابات | Mob Rush»
// No SwiftUI here: the whole simulation is unit-testable and deterministic.
// Coordinates are normalised: x 0...1 left-to-right, y 0 = player base,
// y 1 = enemy base. Squads carry an aggregated `count`, so a mob of millions
// is still a handful of entities (hard cap + merging below).

public struct SplitMix64: RandomNumberGenerator {
    private var state: UInt64
    public init(seed: UInt64) { state = seed }
    public mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    public mutating func nextDouble() -> Double {
        Double(next() >> 11) / Double(1 << 53)
    }
}

public enum Side: String, Codable { case blue, red }

public enum GateKind: String, Codable {
    case multiply, add, divide, subtract
    public var isGood: Bool { self == .multiply || self == .add }
}

public struct Gate: Equatable {
    public var row: Int
    public var y: Double
    public var isLeft: Bool
    public var kind: GateKind
    public var value: Double
    public var moving: Bool
    public var phase: Double

    public var label: String {
        switch kind {
        case .multiply: return "×\(Int(value))"
        case .add: return "+\(formatNumber(value))"
        case .divide: return "÷\(Int(value))"
        case .subtract: return "−\(formatNumber(value))"
        }
    }
    /// Horizontal centre at a given time (moving gates slide side to side).
    public func centerX(at time: Double) -> Double {
        let base = isLeft ? 0.25 : 0.75
        guard moving else { return base }
        return base + sin(time * 1.6 + phase) * 0.07
    }
    public func contains(x: Double, at time: Double) -> Bool {
        abs(x - centerX(at: time)) <= 0.24
    }
    public func applied(to count: Double) -> Double {
        switch kind {
        case .multiply: return count * value
        case .add: return count + value
        case .divide: return max(1, (count / value).rounded(.down))
        case .subtract: return max(0, count - value)
        }
    }
}

public struct SpeedStrip: Equatable {
    public var y: Double
    public var x0: Double
    public var x1: Double
    public func contains(x: Double, y: Double) -> Bool {
        x >= x0 && x <= x1 && abs(y - self.y) < 0.03
    }
}

public struct LevelSpec: Equatable {
    public var level: Int
    public var isBoss: Bool
    public var growth: Double
    public var gates: [Gate]
    public var strips: [SpeedStrip]
    public var enemyRate: Double
    public var enemyCount: Double
    public var enemyPower: Double
    public var enemyBaseHP: Double
    public var reward: Double
    public var themeIndex: Int
    public var difficulty: Double

    public static let generatedLevels = 240

    public static func make(level rawLevel: Int) -> LevelSpec {
        let level = max(1, rawLevel)
        let g = pow(1.06, Double(level - 1))
        let boss = level % 10 == 0
        let tier = min(4, (level - 1) / 30)
        let mult = Double(2 + tier)
        let add = max(2, (2 * g).rounded())
        let add2 = max(3, (3 * g).rounded())
        let sub = max(1, (2 * g).rounded())
        var rng = SplitMix64(seed: UInt64(level) &* 2654435761)
        // Rows alternate which side is generous; the good lane always exists.
        let flip = level % 2 == 0
        let movingRow = level >= 4 ? Int(rng.next() % 3) : -1
        func gate(_ row: Int, _ y: Double, _ left: Bool, _ kind: GateKind, _ v: Double) -> Gate {
            Gate(row: row, y: y, isLeft: left, kind: kind, value: v,
                 moving: row == movingRow, phase: rng.nextDouble() * 6.28)
        }
        // Row 2's bad side is a divider every 4th level, a subtractor otherwise.
        let badKind: GateKind = level % 4 == 0 ? .divide : .subtract
        let badValue: Double = level % 4 == 0 ? 2 : sub
        let gates: [Gate] = [
            gate(0, 0.32, true,  flip ? .add : .multiply, flip ? add : mult),
            gate(0, 0.32, false, flip ? .multiply : .add, flip ? mult : add),
            gate(1, 0.55, true,  flip ? .multiply : .add, flip ? mult : add2),
            gate(1, 0.55, false, flip ? .add : .multiply, flip ? add2 : mult),
            gate(2, 0.78, true,  flip ? badKind : .multiply, flip ? badValue : mult),
            gate(2, 0.78, false, flip ? .multiply : badKind, flip ? mult : badValue),
        ]
        var strips: [SpeedStrip] = []
        if level >= 3 {
            let left = rng.next() % 2 == 0
            strips.append(SpeedStrip(y: 0.44, x0: left ? 0.04 : 0.54, x1: left ? 0.46 : 0.96))
        }
        if level >= 12 {
            let left = rng.next() % 2 == 0
            strips.append(SpeedStrip(y: 0.67, x0: left ? 0.04 : 0.54, x1: left ? 0.46 : 0.96))
        }
        return LevelSpec(
            level: level, isBoss: boss, growth: g, gates: gates, strips: strips,
            enemyRate: 1.8,
            enemyCount: max(6, 6 * g),
            enemyPower: pow(1.01, Double(level - 1)),
            enemyBaseHP: 720 * g * (boss ? 1.03 : 1),
            reward: (55 * pow(1.065, Double(level - 1)) * (boss ? 1.6 : 1)).rounded(),
            themeIndex: ((level - 1) / 10) % 8,
            difficulty: g * (boss ? 1.03 : 1))
    }

    /// Gate a blue squad at `x` passes in `row` at `time` (nearest centre).
    public func gate(row: Int, x: Double, at time: Double) -> Gate? {
        let rowGates = gates.filter { $0.row == row }
        return rowGates.min(by: { abs($0.centerX(at: time) - x) < abs($1.centerX(at: time) - x) })
    }

    /// Resulting count if a squad of `shot` travels the whole lane at `x`.
    public func chainResult(x: Double, shot: Double) -> Double {
        var count = shot
        for row in 0...2 {
            if let g = gate(row: row, x: x, at: 0) { count = g.applied(to: count) }
        }
        return count
    }
}

// MARK: - Upgrades & economy

public enum UpgradeKind: String, CaseIterable, Codable {
    case power, rate, start, base, champion
    public var baseCost: Double {
        switch self {
        case .power, .rate: return 40
        case .start: return 55
        case .base: return 35
        case .champion: return 70
        }
    }
}

public struct Upgrades: Codable, Equatable {
    public var power = 0
    public var rate = 0
    public var start = 0
    public var base = 0
    public var champion = 0
    public init() {}
    public func level(of kind: UpgradeKind) -> Int {
        switch kind {
        case .power: return power
        case .rate: return rate
        case .start: return start
        case .base: return base
        case .champion: return champion
        }
    }
    public mutating func increment(_ kind: UpgradeKind) {
        switch kind {
        case .power: power += 1
        case .rate: rate += 1
        case .start: start += 1
        case .base: base += 1
        case .champion: champion += 1
        }
    }
    public func cost(of kind: UpgradeKind) -> Double {
        (kind.baseCost * pow(1.60, Double(level(of: kind)))).rounded()
    }
    public var totalLevels: Int { power + rate + start + base + champion }
}

public struct PlayerStats: Equatable {
    public var fireRate: Double
    public var shotCount: Double
    public var power: Double
    public var baseHP: Double
    public var championPeriod: Double
    public var championHP: Double
    public var championKillRate: Double

    public static func make(upgrades u: Upgrades, growth g: Double) -> PlayerStats {
        PlayerStats(
            fireRate: 2.0 + 2.2 * (1 - exp(-Double(u.rate) / 8.0)),
            shotCount: Double(1 + u.start),
            power: pow(1.15, Double(u.power)),
            baseHP: 170 + g * Double(30 + 12 * u.base),
            championPeriod: max(8, 20 - 1.5 * Double(u.champion)),
            championHP: 40 * g * (1 + 0.7 * Double(u.champion)),
            championKillRate: 6 * g * (1 + 0.7 * Double(u.champion)))
    }
}

/// Greedy economy: win every level, always buy the cheapest upgrade.
/// Used by tests (and balance checks) to prove upgrades stay affordable.
public enum EconomySim {
    public static func run(levels: Int) -> (upgrades: Upgrades, coins: Double, purchases: Int) {
        var u = Upgrades()
        var coins = 0.0
        var purchases = 0
        for level in 1...max(1, levels) {
            coins += LevelSpec.make(level: level).reward
            while let kind = UpgradeKind.allCases.min(by: { u.cost(of: $0) < u.cost(of: $1) }),
                  coins >= u.cost(of: kind) {
                coins -= u.cost(of: kind)
                u.increment(kind)
                purchases += 1
            }
        }
        return (u, coins, purchases)
    }
}

// MARK: - Save data

public struct SaveData: Codable, Equatable {
    public var level = 1
    public var coins = 0.0
    public var upgrades = Upgrades()
    public var language = "ar"
    public var soundOn = true
    public var hapticsOn = true
    public var wins = 0
    public init() {}

    public func encoded() -> Data? { try? JSONEncoder().encode(self) }
    public static func decoded(from data: Data?) -> SaveData {
        guard let data, let value = try? JSONDecoder().decode(SaveData.self, from: data)
        else { return SaveData() }
        return value
    }
}

// MARK: - Simulation

public struct Squad: Identifiable, Equatable {
    public var id: Int
    public var side: Side
    public var x: Double
    public var y: Double
    public var count: Double
    public var hp: Double
    public var power: Double
    public var speed: Double
    public var isChampion: Bool
    public var gateMask: Int
    public var wobble: Double
}

public struct Pop: Identifiable, Equatable {
    public var id: Int
    public var x: Double
    public var y: Double
    public var side: Side
    public var ttl: Double
}

public enum GameEvent: Equatable {
    case gateGood, gateBad, clash, baseHitBlue, baseHitRed, champion, win, lose
}

public enum GameStatus: Equatable { case ready, playing, won, lost }

public struct GameEngine {
    public static let maxEntities = 140
    public static let maxDrawnPerSquad = 26

    public private(set) var spec: LevelSpec
    public private(set) var stats: PlayerStats
    public private(set) var status: GameStatus = .ready
    public private(set) var squads: [Squad] = []
    public private(set) var pops: [Pop] = []
    public private(set) var events: [GameEvent] = []
    public private(set) var time = 0.0
    public private(set) var enemyBaseHP: Double
    public private(set) var playerBaseHP: Double
    public var cannonX = 0.5

    private var rng: SplitMix64
    private var nextID = 1
    private var fireAcc = 0.0
    private var enemyAcc = 0.0
    private var championTimer = 7.0
    private var enemyChampionTimer = 9.0
    private var accumulator = 0.0
    private var clashCooldown = 0.0

    public init(level: Int, upgrades: Upgrades) {
        spec = LevelSpec.make(level: level)
        stats = PlayerStats.make(upgrades: upgrades, growth: spec.growth)
        enemyBaseHP = spec.enemyBaseHP
        playerBaseHP = stats.baseHP
        rng = SplitMix64(seed: UInt64(level) &* 40503 &+ 7)
    }

    public var enemyBaseFraction: Double { max(0, enemyBaseHP / spec.enemyBaseHP) }
    public var playerBaseFraction: Double { max(0, playerBaseHP / stats.baseHP) }
    public var blueMobTotal: Double {
        squads.filter { $0.side == .blue && !$0.isChampion }.reduce(0) { $0 + $1.count }
    }
    public var redMobTotal: Double {
        squads.filter { $0.side == .red && !$0.isChampion }.reduce(0) { $0 + $1.count }
    }

    public mutating func start() {
        guard status == .ready else { return }
        status = .playing
        spawn(side: .blue, x: cannonX, y: 0.06,
              count: 5 + 3 * (stats.shotCount - 1), power: stats.power, speed: 0.115)
    }

    public mutating func setCannon(x: Double) {
        cannonX = min(0.92, max(0.08, x))
    }

    /// Advance with a fixed timestep (1/60), at most 5 steps per call.
    public mutating func tick(dt rawDt: Double) {
        events = []
        guard status == .playing else { return }
        accumulator += min(rawDt, 0.1)
        var steps = 0
        while accumulator >= 1.0 / 60.0 && steps < 5 {
            step(dt: 1.0 / 60.0)
            accumulator -= 1.0 / 60.0
            steps += 1
            if status != .playing { break }
        }
        if steps == 5 { accumulator = 0 }
    }

    private mutating func spawn(side: Side, x: Double, y: Double, count: Double,
                                power: Double, speed: Double, champion: Bool = false,
                                hp: Double? = nil) {
        squads.append(Squad(id: nextID, side: side, x: min(0.96, max(0.04, x)), y: y,
                            count: count, hp: hp ?? count, power: power, speed: speed,
                            isChampion: champion, gateMask: 0, wobble: rng.nextDouble() * 6.28))
        nextID += 1
    }

    private mutating func step(dt: Double) {
        time += dt
        clashCooldown = max(0, clashCooldown - dt)

        // Spawning
        fireAcc += dt * stats.fireRate
        while fireAcc >= 1 {
            fireAcc -= 1
            spawn(side: .blue, x: cannonX + (rng.nextDouble() - 0.5) * 0.06, y: 0.06,
                  count: stats.shotCount, power: stats.power, speed: 0.115)
        }
        enemyAcc += dt * spec.enemyRate
        while enemyAcc >= 1 {
            enemyAcc -= 1
            spawn(side: .red, x: 0.5 + (rng.nextDouble() - 0.5) * 0.3, y: 0.94,
                  count: spec.enemyCount, power: spec.enemyPower, speed: 0.095)
        }
        championTimer -= dt
        if championTimer <= 0 {
            championTimer = stats.championPeriod
            spawn(side: .blue, x: cannonX, y: 0.06, count: 1, power: stats.championKillRate,
                  speed: 0.10, champion: true, hp: stats.championHP)
            events.append(.champion)
        }
        if spec.isBoss {
            enemyChampionTimer -= dt
            if enemyChampionTimer <= 0 {
                enemyChampionTimer = 17
                spawn(side: .red, x: 0.5, y: 0.94, count: 1, power: 5 * spec.growth,
                      speed: 0.09, champion: true, hp: 45 * spec.growth)
            }
        }

        mergeIfNeeded()
        moveSquads(dt: dt)
        resolveCombat(dt: dt)
        resolveBases()
        updatePops(dt: dt)
    }

    /// Keep entity count bounded by merging nearby same-side squads.
    public mutating func mergeIfNeeded() {
        guard squads.count > GameEngine.maxEntities else { return }
        squads.sort { ($0.side.rawValue, $0.y) < ($1.side.rawValue, $1.y) }
        var merged: [Squad] = []
        merged.reserveCapacity(squads.count)
        var i = 0
        while i < squads.count {
            if i + 1 < squads.count {
                var a = squads[i]
                let b = squads[i + 1]
                if a.side == b.side && !a.isChampion && !b.isChampion && abs(a.y - b.y) < 0.03 {
                    a.count += b.count
                    a.hp += b.hp
                    a.y = (a.y + b.y) / 2
                    a.x = (a.x + b.x) / 2
                    a.gateMask |= b.gateMask
                    merged.append(a)
                    i += 2
                    continue
                }
            }
            merged.append(squads[i])
            i += 1
        }
        squads = merged
    }

    private mutating func moveSquads(dt: Double) {
        // Band presence for opponent-ahead slowdown (clumps fight, still push).
        var bandSides: [Int: (blue: Bool, red: Bool)] = [:]
        for s in squads {
            let band = Int(s.y / 0.05)
            var entry = bandSides[band] ?? (false, false)
            if s.side == .blue { entry.blue = true } else { entry.red = true }
            bandSides[band] = entry
        }
        for idx in squads.indices {
            var s = squads[idx]
            let band = Int(s.y / 0.05)
            let ahead = band + (s.side == .blue ? 1 : -1)
            let opponentAhead = (bandSides[band].map { s.side == .blue ? $0.red : $0.blue } ?? false)
                || (bandSides[ahead].map { s.side == .blue ? $0.red : $0.blue } ?? false)
            var speed = s.speed * (opponentAhead ? 0.25 : 1)
            if s.side == .blue && spec.strips.contains(where: { $0.contains(x: s.x, y: s.y) }) {
                speed *= 1.7
            }
            s.y += (s.side == .blue ? speed : -speed) * dt
            if s.side == .blue && !s.isChampion {
                for row in 0...2 where (s.gateMask >> row) & 1 == 0 {
                    guard let rowY = spec.gates.first(where: { $0.row == row })?.y, s.y >= rowY,
                          let gate = spec.gate(row: row, x: s.x, at: time) else { continue }
                    s.gateMask |= 1 << row
                    s.count = gate.applied(to: s.count)
                    s.hp = s.count
                    if gate.kind.isGood { events.append(.gateGood) } else { events.append(.gateBad) }
                }
            }
            squads[idx] = s
        }
    }

    /// Distributed band attrition: opposing strength in a y-band is shared
    /// across the squads standing in it. O(n), no pair explosion.
    private mutating func resolveCombat(dt: Double) {
        var bands: [Int: [Int]] = [:]
        for (idx, s) in squads.enumerated() {
            bands[Int(s.y / 0.05), default: []].append(idx)
        }
        var damage = [Double](repeating: 0, count: squads.count)
        var clashed = false
        for (_, members) in bands {
            let blues = members.filter { squads[$0].side == .blue }
            let reds = members.filter { squads[$0].side == .red }
            guard !blues.isEmpty && !reds.isEmpty else { continue }
            clashed = true
            let blueStrength = blues.reduce(0.0) {
                $0 + (squads[$1].isChampion ? squads[$1].power : squads[$1].count * squads[$1].power * 0.8)
            }
            let redStrength = reds.reduce(0.0) {
                $0 + (squads[$1].isChampion ? squads[$1].power : squads[$1].count * squads[$1].power * 0.8)
            }
            for idx in blues { damage[idx] += redStrength * dt / Double(blues.count) }
            for idx in reds { damage[idx] += blueStrength * dt / Double(reds.count) }
        }
        if clashed && clashCooldown == 0 {
            events.append(.clash)
            clashCooldown = 0.25
            if let front = squads.filter({ $0.side == .blue }).max(by: { $0.y < $1.y }) {
                addPop(x: front.x, y: front.y, side: .blue)
            }
            if let front = squads.filter({ $0.side == .red }).min(by: { $0.y < $1.y }) {
                addPop(x: front.x, y: front.y, side: .red)
            }
        }
        for idx in squads.indices where damage[idx] > 0 {
            squads[idx].hp -= damage[idx]
            if !squads[idx].isChampion {
                squads[idx].count = max(0, squads[idx].hp.rounded(.up))
            }
        }
    }

    private mutating func resolveBases() {
        var keep: [Squad] = []
        keep.reserveCapacity(squads.count)
        for s in squads {
            if s.hp <= 0 || (!s.isChampion && s.count <= 0) {
                addPop(x: s.x, y: s.y, side: s.side)
                continue
            }
            if s.side == .blue && s.y >= 0.96 {
                enemyBaseHP -= s.isChampion ? s.hp * 0.7 : s.count * s.power * 2
                events.append(.baseHitRed)
                continue
            }
            if s.side == .red && s.y <= 0.04 {
                playerBaseHP -= s.isChampion ? s.hp * 0.7 : s.count * s.power * 2
                events.append(.baseHitBlue)
                continue
            }
            keep.append(s)
        }
        squads = keep
        if enemyBaseHP <= 0 && status == .playing {
            enemyBaseHP = 0
            status = .won
            events.append(.win)
        } else if playerBaseHP <= 0 && status == .playing {
            playerBaseHP = 0
            status = .lost
            events.append(.lose)
        }
    }

    private mutating func addPop(x: Double, y: Double, side: Side) {
        guard pops.count < 40 else { return }
        pops.append(Pop(id: nextID, x: x, y: y, side: side, ttl: 0.35))
        nextID += 1
    }

    private mutating func updatePops(dt: Double) {
        for idx in pops.indices { pops[idx].ttl -= dt }
        pops.removeAll { $0.ttl <= 0 }
    }

    /// How many stickmen to actually draw for a squad (visual cap).
    public static func drawnCount(for squad: Squad) -> Int {
        if squad.isChampion { return 1 }
        return max(1, min(maxDrawnPerSquad, Int(squad.count.rounded())))
    }

    /// Autoplay with a sensible player: park the cannon on the best gate lane.
    public static func simulate(level: Int, upgrades: Upgrades,
                                maxSeconds: Double = 150) -> (status: GameStatus, seconds: Double) {
        var engine = GameEngine(level: level, upgrades: upgrades)
        let left = engine.spec.chainResult(x: 0.25, shot: engine.stats.shotCount)
        let right = engine.spec.chainResult(x: 0.75, shot: engine.stats.shotCount)
        engine.setCannon(x: left >= right ? 0.25 : 0.75)
        engine.start()
        var t = 0.0
        while engine.status == .playing && t < maxSeconds {
            engine.tick(dt: 1.0 / 30.0)
            t += 1.0 / 30.0
        }
        return (engine.status, t)
    }
}

public func formatNumber(_ value: Double) -> String {
    let v = abs(value)
    func trimmed(_ x: Double) -> String {
        x >= 100 ? String(Int(x.rounded())) : String(format: "%.1f", x)
    }
    switch v {
    case 1_000_000_000...: return trimmed(value / 1_000_000_000) + "B"
    case 1_000_000...: return trimmed(value / 1_000_000) + "M"
    case 10_000...: return trimmed(value / 1_000) + "K"
    case 1_000...: return String(Int(value.rounded()))
    default: return String(Int(value.rounded()))
    }
}
