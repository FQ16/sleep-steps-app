import Foundation

// MARK: - Core models (pure logic, no UI; unit-tested directly)

struct Cell: Hashable, Codable, Equatable {
    var x: Int
    var y: Int
}

enum Edge: String, Codable {
    case top, bottom, left, right
}

enum BlockKind: String, Codable {
    case normal, panel, generator, locked, key, dynamite
}

enum LevelLabel: String, Codable {
    case normal, hard, superHard
}

struct DoorSpec: Codable, Equatable {
    var color: Int
    var edge: Edge
    var start: Int
    var length: Int
    var ice: Int // 0 = open; otherwise opens after this many exits
}

struct BlockSpec: Codable, Equatable, Identifiable {
    var id: Int
    var kind: BlockKind
    var shape: [Cell]
    var color: Int
    var x: Int
    var y: Int
    var keyId: Int = -1          // for .locked: id of the key block
    var dynamiteCounter: Int = 0 // for .dynamite: exits allowed before it blows
    var width: Int { (shape.map { $0.x }.max() ?? 0) + 1 }
    var height: Int { (shape.map { $0.y }.max() ?? 0) + 1 }
    func cells(at origin: Cell) -> [Cell] { shape.map { Cell(x: origin.x + $0.x, y: origin.y + $0.y) } }
    var homeCells: [Cell] { cells(at: Cell(x: x, y: y)) }
}

struct PanelSpec: Codable, Equatable {
    var x: Int; var y: Int; var w: Int; var h: Int
    var counter: Int // opens after this many exits
    var cells: [Cell] {
        var out: [Cell] = []
        for dy in 0..<h { for dx in 0..<w { out.append(Cell(x: x + dx, y: y + dy)) } }
        return out
    }
}

struct GeneratorSpec: Codable, Equatable {
    var entryX: Int
    var entryY: Int
    var queue: [Int] // block ids, spawned in order at the entry
}

struct LevelSpec: Codable, Equatable {
    var number: Int
    var width: Int
    var height: Int
    var blocks: [BlockSpec]
    var doors: [DoorSpec]
    var panel: PanelSpec?
    var generator: GeneratorSpec?
    var voidCells: [Cell]
    var oneWays: [String: String] // "x,y" -> "dx,dy" allowed entry direction
    var timerSeconds: Int
    var label: LevelLabel

    func block(_ id: Int) -> BlockSpec? { blocks.first { $0.id == id } }
    func oneWay(at cell: Cell) -> Cell? {
        guard let s = oneWays["\(cell.x),\(cell.y)"] else { return nil }
        let parts = s.split(separator: ",")
        guard parts.count == 2, let dx = Int(parts[0]), let dy = Int(parts[1]) else { return nil }
        return Cell(x: dx, y: dy)
    }
}

struct LevelParams {
    var width: Int; var height: Int; var blockCount: Int; var colorCount: Int
    var timerSeconds: Int; var label: LevelLabel; var secondsPerBlock: Double
    var hasIce: Bool; var hasPanel: Bool; var hasGenerator: Bool
    var hasDynamite: Bool; var hasLock: Bool; var hasOneWay: Bool; var hasMask: Bool
}

enum GameConstants {
    static let totalLevels = 240
    static let colorCount = 8
    // obstacle introduction levels (tutorial banners)
    static let iceLevel = 8
    static let panelLevel = 18
    static let generatorLevel = 28
    static let dynamiteLevel = 38
    static let lockLevel = 48
    static let oneWayLevel = 58
    static let maskLevel = 68

    static func params(for n: Int) -> LevelParams {
        let t = Double(n - 1) / Double(totalLevels - 1)
        // Board keeps growing all game (5x6 -> 8x11) so later buckets
        // never plateau on a saturated board.
        let w = 5 + (n > 35 ? 1 : 0) + (n > 85 ? 1 : 0) + (n > 145 ? 1 : 0)
        let h = 6 + (n > 20 ? 1 : 0) + (n > 60 ? 1 : 0) + (n > 110 ? 1 : 0)
            + (n > 175 ? 1 : 0) + (n > 225 ? 1 : 0)
        let label: LevelLabel = (n % 10 == 0) ? .superHard : ((n % 10 == 5) ? .hard : .normal)
        var blocks = 4 + Int((t * 12).rounded())
        if label == .hard { blocks += 1 }
        if label == .superHard { blocks += 2 }
        let colors = min(7, 3 + n / 25)
        var sec = 18.0 - 12.0 * t
        if label == .hard { sec *= 0.88 }
        if label == .superHard { sec *= 0.78 }
        return LevelParams(
            width: w, height: h, blockCount: blocks, colorCount: colors,
            timerSeconds: max(45, Int(Double(blocks) * sec)), label: label,
            secondsPerBlock: sec,
            hasIce: n >= iceLevel, hasPanel: n >= panelLevel,
            hasGenerator: n >= generatorLevel, hasDynamite: n >= dynamiteLevel,
            hasLock: n >= lockLevel, hasOneWay: n >= oneWayLevel, hasMask: n >= maskLevel)
    }

    static let shapes: [[Cell]] = [
        [Cell(x:0,y:0),Cell(x:1,y:0)], [Cell(x:0,y:0),Cell(x:0,y:1)],
        [Cell(x:0,y:0),Cell(x:1,y:0),Cell(x:2,y:0)], [Cell(x:0,y:0),Cell(x:0,y:1),Cell(x:0,y:2)],
        [Cell(x:0,y:0),Cell(x:1,y:0),Cell(x:0,y:1)], [Cell(x:0,y:0),Cell(x:1,y:0),Cell(x:1,y:1)],
        [Cell(x:0,y:0),Cell(x:1,y:0),Cell(x:0,y:1),Cell(x:1,y:1)],
        [Cell(x:0,y:0),Cell(x:1,y:0),Cell(x:2,y:0),Cell(x:1,y:1)],
        [Cell(x:0,y:0),Cell(x:0,y:1),Cell(x:0,y:2),Cell(x:1,y:2)],
        [Cell(x:0,y:0),Cell(x:1,y:0),Cell(x:2,y:0),Cell(x:2,y:1)],
        [Cell(x:0,y:0),Cell(x:1,y:0),Cell(x:2,y:0),Cell(x:3,y:0)],
        [Cell(x:0,y:0),Cell(x:0,y:1),Cell(x:0,y:2),Cell(x:0,y:3)],
        [Cell(x:0,y:0),Cell(x:1,y:0),Cell(x:2,y:0),Cell(x:0,y:1),Cell(x:1,y:1),Cell(x:2,y:1)],
        [Cell(x:0,y:0),Cell(x:1,y:0),Cell(x:0,y:1),Cell(x:0,y:2)],
        [Cell(x:0,y:0),Cell(x:1,y:0),Cell(x:1,y:1),Cell(x:2,y:1)],
        [Cell(x:0,y:0),Cell(x:1,y:0),Cell(x:2,y:0),Cell(x:0,y:1),Cell(x:0,y:2)],
    ]
}

// MARK: - Deterministic RNG

struct SplitMix64 {
    var state: UInt64
    mutating func next() -> UInt64 {
        state = state &+ 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    mutating func int(below bound: Int) -> Int {
        if bound <= 0 { return 0 }
        return Int(next() % UInt64(bound))
    }
    mutating func double() -> Double { Double(next() % 100000) / 100000.0 }
    mutating func shuffle<T>(_ array: inout [T]) {
        if array.count < 2 { return }
        for i in stride(from: array.count - 1, through: 1, by: -1) {
            array.swapAt(i, int(below: i + 1))
        }
    }
}

// MARK: - Level generation
// Construction guarantee: blocks are placed in an order where each block has a
// clear path to its door avoiding earlier-placed blocks. Removing them in
// reverse placement order therefore always solves the level (the certificate
// verified in tests). Obstacles are assigned so their counters are met by
// that removal order.

enum LevelGenerator {

    private static var cache: [Int: LevelSpec] = [:]
    private static let cacheLock = NSLock()

    static func generate(_ n: Int) -> LevelSpec {
        cacheLock.lock()
        if let cached = cache[n] {
            cacheLock.unlock()
            return cached
        }
        cacheLock.unlock()
        let p = GameConstants.params(for: n)
        var result = fallbackLevel(n: n, p: p)
        // Difficulty floor: keep the hardest verified attempt until one
        // clears the expected difficulty for this level (minus a small
        // margin), up to 6 attempts. This truncates the low tail of the
        // RNG so every 10-level stretch is measurably harder than the
        // one before, instead of dipping when shapes come out small.
        let floorScore = expectedDifficulty(n: n, p: p) - 8
        var best: LevelSpec? = nil
        var bestScore = -Double.infinity
        for attempt in 0..<140 {
            if let level = attemptGenerate(n: n, p: p, attempt: attempt),
               Certificate.verify(level) {
                let score = difficulty(level)
                if score > bestScore {
                    bestScore = score
                    best = level
                }
                if score >= floorScore || attempt >= 5 {
                    result = best ?? level
                    break
                }
            }
        }
        cacheLock.lock()
        cache[n] = result
        cacheLock.unlock()
        return result
    }

    // Expected difficulty from the level parameters alone (mirrors the
    // difficulty() weights). Used only as the generation floor above.
    private static func expectedDifficulty(n: Int, p: LevelParams) -> Double {
        let t = Double(n - 1) / Double(GameConstants.totalLevels - 1)
        let avgShape: Double
        if n < 6 { avgShape = 2.0 }
        else if n < 16 { avgShape = 2.7 }
        else if n < 31 { avgShape = 3.4 }
        else { avgShape = 3.7 + 1.1 * t }
        let cells = min(Double(p.blockCount) * avgShape,
                        Double(p.width * p.height) * 0.78 + 8)
        var obs = 0.0
        if p.hasIce { obs += Double(min(1 + n / 25, max(0, p.colorCount - 2))) }
        if p.hasPanel { obs += 0.5 }
        if p.hasGenerator { obs += 0.67 }
        if p.hasDynamite { obs += 0.5 }
        if p.hasLock { obs += 0.33 }
        if p.hasOneWay { obs += Double(2 + n / 20) }
        return Double(p.blockCount) * 10 + cells * 1.5 + obs * 6
            + (14 - p.secondsPerBlock) * 4 + Double(p.width * p.height) * 0.3
    }

    private static func attemptGenerate(n: Int, p: LevelParams, attempt: Int) -> LevelSpec? {
        var rng = SplitMix64(state: UInt64(n) &* 1000003 &+ UInt64(attempt) &* 104729 &+ 42)
        let W = p.width, H = p.height
        var voidCells: [Cell] = []
        if p.hasMask && n % 3 == 0 {
            voidCells = [Cell(x: W / 2, y: 0), Cell(x: W / 2, y: 1)]
        }
        let voidSet = Set(voidCells)

        // Doors: one per color, extra doors for the first few colors later on.
        var doors: [DoorSpec] = []
        var usedSlots: [Edge: Set<Int>] = [.top: [], .bottom: [], .left: [], .right: []]
        let extraDoors = n < 30 ? 0 : min(3, 1 + (n - 30) / 70)
        let edges: [Edge] = [.top, .bottom, .left, .right]
        for color in 0..<p.colorCount {
            let doorCount = 1 + (color < extraDoors ? 1 : 0)
            for di in 0..<doorCount {
                var placed = false
                for _ in 0..<80 {
                    let edge = edges[rng.int(below: 4)]
                    let length = rng.double() < 0.55 ? 3 : 2
                    let limit = (edge == .top || edge == .bottom ? W : H) - length
                    if limit < 0 { continue }
                    let start = rng.int(below: limit + 1)
                    let slots = Set(start..<(start + length))
                    if !slots.intersection(usedSlots[edge] ?? []).isEmpty { continue }
                    usedSlots[edge]?.formUnion(slots)
                    doors.append(DoorSpec(color: color, edge: edge, start: start, length: length, ice: 0))
                    placed = true
                    break
                }
                if !placed && di == 0 { return nil }
            }
        }

        let total = p.blockCount
        let nPanel = (p.hasPanel && n % 2 == 0 && total >= 7) ? 2 : 0
        let nGen = (p.hasGenerator && n % 3 != 1 && total >= 8) ? 2 : 0
        let hasDyn = p.hasDynamite && n % 2 == 1 && total >= 6
        let hasLock = p.hasLock && n % 3 == 2 && total >= 9

        var panel: PanelSpec? = nil
        var panelCells = Set<Cell>()
        if nPanel > 0 {
            let pw = rng.double() < 0.5 ? 3 : 2
            let ph = pw == 3 ? 2 : 3
            let px = rng.double() < 0.5 ? 0 : W - pw
            let py = rng.double() < 0.5 ? 0 : H - ph
            let spec = PanelSpec(x: px, y: py, w: pw, h: ph, counter: 1)
            if !Set(spec.cells).intersection(voidSet).isEmpty { return nil }
            panel = spec
            panelCells = Set(spec.cells)
        }

        var generator: GeneratorSpec? = nil
        var reserved = Set<Cell>()
        var genEntry = Cell(x: 0, y: 0)
        if nGen > 0 {
            let options = [Cell(x: W - 2, y: H / 2 - 1), Cell(x: 0, y: H / 2 - 1),
                           Cell(x: W / 2 - 1, y: 0), Cell(x: W / 2 - 1, y: H - 2)]
            genEntry = options[rng.int(below: options.count)]
            var entryCells = Set<Cell>()
            for dy in 0..<2 { for dx in 0..<2 { entryCells.insert(Cell(x: genEntry.x + dx, y: genEntry.y + dy)) } }
            if !entryCells.intersection(panelCells).isEmpty || !entryCells.intersection(voidSet).isEmpty { return nil }
            reserved = entryCells
            generator = GeneratorSpec(entryX: genEntry.x, entryY: genEntry.y, queue: [])
        }

        var plan: [BlockKind] = []
        plan += Array(repeating: .panel, count: nPanel)
        plan += Array(repeating: .generator, count: nGen)
        if hasLock { plan.append(.locked) }
        let nNormal = total - plan.count - (hasDyn ? 1 : 0) - (hasLock ? 1 : 0)
        if nNormal < 2 { return nil }
        plan += Array(repeating: .normal, count: nNormal)
        if hasLock { plan.append(.key) }
        if hasDyn { plan.append(.dynamite) }

        // Provisional level shell for exit checks during placement.
        var shell = LevelSpec(number: n, width: W, height: H, blocks: [], doors: doors,
                              panel: panel, generator: generator, voidCells: voidCells,
                              oneWays: [:], timerSeconds: p.timerSeconds, label: p.label)

        var occupied = voidSet
        var blocks: [BlockSpec] = []
        var colorCount = Array(repeating: 0, count: p.colorCount)
        // Shape-size ramp: the opening levels use only dominoes, then
        // 3-cell shapes, then 4-cell shapes, and the full pool from level
        // 31. Without this the generator picked big shapes on the empty
        // early boards and smaller ones as boards filled, so the first
        // levels were measurably harder than the ones after them.
        let shapePool: [[Cell]]
        if n < 6 {
            shapePool = Array(GameConstants.shapes.prefix(2))
        } else if n < 16 {
            shapePool = Array(GameConstants.shapes.prefix(6))
        } else if n < 31 {
            shapePool = Array(GameConstants.shapes.prefix(8))
        } else if n < 120 {
            shapePool = GameConstants.shapes
        } else if n < 180 {
            shapePool = GameConstants.shapes.filter { $0.count >= 3 }
        } else {
            shapePool = GameConstants.shapes.filter { $0.count >= 4 }
        }
        let sizeWeight = 0.5 + 2.6 * Double(n - 1) / Double(GameConstants.totalLevels - 1)

        for (idx, kind) in plan.enumerated() {
            var blockedBase = occupied
            if kind != .panel { blockedBase.formUnion(panelCells) }
            if kind != .generator { blockedBase.formUnion(reserved) }

            struct Cand { var score: Double; var shape: [Cell]; var color: Int; var x: Int; var y: Int }
            var cands: [Cand] = []
            // Panel/generator blocks must fit their machines, so they
            // keep the full pool even when normal blocks grow.
            let pool = (kind == .panel || kind == .generator)
                ? GameConstants.shapes : shapePool
            for shape in pool {
                let sw = (shape.map { $0.x }.max() ?? 0) + 1
                let sh = (shape.map { $0.y }.max() ?? 0) + 1
                if kind == .panel, let pn = panel, (sw > pn.w || sh > pn.h) { continue }
                if kind == .generator && (sw > 2 || sh > 2) { continue }
                for color in 0..<p.colorCount {
                    let dm = distanceMap(shape: shape, color: color, blocked: blockedBase, level: shell)
                    if dm.isEmpty { continue }
                    var positions: [Cell] = []
                    if kind == .panel, let pn = panel {
                        for x in pn.x...(pn.x + pn.w - sw) {
                            for y in pn.y...(pn.y + pn.h - sh) { positions.append(Cell(x: x, y: y)) }
                        }
                    } else if kind == .generator {
                        positions = [genEntry]
                    } else {
                        for x in 0...(W - sw) { for y in 0...(H - sh) { positions.append(Cell(x: x, y: y)) } }
                    }
                    for pos in positions {
                        guard let d = dm[pos] else { continue }
                        let cells = shape.map { Cell(x: pos.x + $0.x, y: pos.y + $0.y) }
                        if cells.contains(where: { occupied.contains($0) }) { continue }
                        if kind != .panel && kind != .generator &&
                            cells.contains(where: { panelCells.contains($0) || reserved.contains($0) }) { continue }
                        var score = Double(min(d, 6)) * 1.2 + Double(shape.count) * sizeWeight
                            - Double(colorCount[color]) * 1.5 + rng.double() * 2.0
                        if d == 0 && idx < plan.count - 1 { score -= 4 }
                        cands.append(Cand(score: score, shape: shape, color: color, x: pos.x, y: pos.y))
                    }
                }
            }
            if cands.isEmpty { return nil }
            cands.sort { $0.score > $1.score }
            let pick = cands[rng.int(below: min(8, cands.count))]
            var block = BlockSpec(id: idx, kind: kind, shape: pick.shape, color: pick.color, x: pick.x, y: pick.y)
            if kind == .dynamite { block.dynamiteCounter = max(3, 8 - n / 40) }
            blocks.append(block)
            colorCount[pick.color] += 1
            if kind == .generator {
                generator?.queue.append(idx)
            } else {
                for c in block.homeCells { occupied.insert(c) }
            }
        }

        if hasLock {
            if let li = blocks.firstIndex(where: { $0.kind == .locked }),
               let key = blocks.first(where: { $0.kind == .key }) {
                blocks[li].keyId = key.id
            }
        }
        if panel != nil {
            panel?.counter = max(1, (total - nPanel) / 2)
        }

        // Ice on some doors, counters met by the certificate order.
        if p.hasIce {
            var firstExit: [Int: Int] = [:]
            for (i, b) in blocks.reversed().enumerated() {
                if firstExit[b.color] == nil { firstExit[b.color] = i }
            }
            var cands = (0..<p.colorCount).filter { (firstExit[$0] ?? 0) >= 3 }
            rng.shuffle(&cands)
            let nIce = min(cands.count, 1 + n / 25)
            for color in cands.prefix(nIce) {
                if let di = doors.firstIndex(where: { $0.color == color }) {
                    doors[di].ice = max(1, min((firstExit[color] ?? 1) - 1, 2 + rng.int(below: 5)))
                }
            }
            func openColors() -> Int {
                (0..<p.colorCount).filter { c in doors.contains { $0.color == c && $0.ice == 0 } }.count
            }
            if openColors() < 2 {
                for c in 0..<p.colorCount {
                    for i in doors.indices where doors[i].color == c { doors[i].ice = 0 }
                    if openColors() >= 2 { break }
                }
            }
        }

        shell.blocks = blocks
        shell.doors = doors
        shell.panel = panel
        shell.generator = generator

        if p.hasOneWay {
            var empties: [Cell] = []
            for x in 0..<W { for y in 0..<H {
                let c = Cell(x: x, y: y)
                if !occupied.contains(c) && !panelCells.contains(c) && !reserved.contains(c) {
                    empties.append(c)
                }
            } }
            rng.shuffle(&empties)
            let dirs = [Cell(x:1,y:0), Cell(x:-1,y:0), Cell(x:0,y:1), Cell(x:0,y:-1)]
            // One-way tiles scale with the level (3 at introduction, 14
            // by level 240). Each tile is kept only if the certificate
            // still verifies, so the count grows without ever making a
            // level unsolvable.
            let target = 2 + n / 20
            var ow: [String: String] = [:]
            for c in empties.prefix(target * 4) {
                if ow.count >= target { break }
                let d = dirs[rng.int(below: 4)]
                let key = "\(c.x),\(c.y)"
                ow[key] = "\(d.x),\(d.y)"
                shell.oneWays = ow
                if !Certificate.verify(shell) {
                    ow.removeValue(forKey: key)
                    shell.oneWays = ow
                }
            }
        }
        return shell
    }

    // BFS distance from every origin to an exit origin for one shape/color.
    private static func distanceMap(shape: [Cell], color: Int, blocked: Set<Cell>, level: LevelSpec) -> [Cell: Int] {
        let W = level.width, H = level.height
        let sw = (shape.map { $0.x }.max() ?? 0) + 1
        let sh = (shape.map { $0.y }.max() ?? 0) + 1
        var dist: [Cell: Int] = [:]
        var queue: [Cell] = []
        for x in 0...(W - sw) {
            for y in 0...(H - sh) {
                let cells = shape.map { Cell(x: x + $0.x, y: y + $0.y) }
                if cells.contains(where: { blocked.contains($0) }) { continue }
                let probe = BlockSpec(id: -1, kind: .normal, shape: shape, color: color, x: x, y: y)
                if Rules.exitDoor(block: probe, at: Cell(x: x, y: y), level: level, exits: Int.max) != nil {
                    dist[Cell(x: x, y: y)] = 0
                    queue.append(Cell(x: x, y: y))
                }
            }
        }
        var head = 0
        while head < queue.count {
            let cur = queue[head]; head += 1
            for d in [Cell(x:1,y:0), Cell(x:-1,y:0), Cell(x:0,y:1), Cell(x:0,y:-1)] {
                let nx = cur.x + d.x, ny = cur.y + d.y
                if nx < 0 || ny < 0 || nx > W - sw || ny > H - sh { continue }
                let key = Cell(x: nx, y: ny)
                if dist[key] != nil { continue }
                let cells = shape.map { Cell(x: nx + $0.x, y: ny + $0.y) }
                if cells.contains(where: { blocked.contains($0) }) { continue }
                dist[key] = (dist[cur] ?? 0) + 1
                queue.append(key)
            }
        }
        return dist
    }

    private static func fallbackLevel(n: Int, p: LevelParams) -> LevelSpec {
        // Simple guaranteed board; only used if generation ever exhausts attempts.
        let doors = [
            DoorSpec(color: 0, edge: .left, start: 1, length: 3, ice: 0),
            DoorSpec(color: 1, edge: .right, start: 1, length: 3, ice: 0),
            DoorSpec(color: 2, edge: .bottom, start: 1, length: 3, ice: 0),
        ]
        let blocks = [
            BlockSpec(id: 0, kind: .normal, shape: GameConstants.shapes[6], color: 0, x: 0, y: 1),
            BlockSpec(id: 1, kind: .normal, shape: GameConstants.shapes[6], color: 1, x: 3, y: 1),
            BlockSpec(id: 2, kind: .normal, shape: GameConstants.shapes[0], color: 2, x: 1, y: 5),
        ]
        return LevelSpec(number: n, width: 5, height: 6, blocks: blocks, doors: doors,
                         panel: nil, generator: nil, voidCells: [], oneWays: [:],
                         timerSeconds: p.timerSeconds, label: p.label)
    }

    static func difficulty(_ level: LevelSpec) -> Double {
        let cells = level.blocks.reduce(0) { $0 + $1.shape.count }
        var obs = level.doors.filter { $0.ice > 0 }.count
        if level.panel != nil { obs += 1 }
        if level.generator != nil { obs += 1 }
        obs += level.oneWays.count
        obs += level.blocks.filter { $0.kind == .dynamite || $0.kind == .locked }.count
        let p = GameConstants.params(for: level.number)
        return Double(level.blocks.count) * 10 + Double(cells) * 1.5 + Double(obs) * 6
            + (14 - p.secondsPerBlock) * 4 + Double(level.width * level.height) * 0.3
    }
}

// MARK: - Rules

enum Rules {

    static func exitDoor(block: BlockSpec, at origin: Cell, level: LevelSpec, exits: Int) -> DoorSpec? {
        for door in level.doors where door.color == block.color && exits >= door.ice {
            let slots = Set(door.start..<(door.start + door.length))
            switch door.edge {
            case .left:
                if origin.x == 0 && Set(block.shape.map { origin.y + $0.y }).isSubset(of: slots) { return door }
            case .right:
                if origin.x + block.width == level.width &&
                    Set(block.shape.map { origin.y + $0.y }).isSubset(of: slots) { return door }
            case .top:
                if origin.y == 0 && Set(block.shape.map { origin.x + $0.x }).isSubset(of: slots) { return door }
            case .bottom:
                if origin.y + block.height == level.height &&
                    Set(block.shape.map { origin.x + $0.x }).isSubset(of: slots) { return door }
            }
        }
        return nil
    }

    static func isMovable(block: BlockSpec, level: LevelSpec, state: PlayState) -> Bool {
        if state.positions[block.id] == nil { return false }
        if block.kind == .panel, let panel = level.panel, state.exits < panel.counter { return false }
        if block.kind == .locked && !state.exited.contains(block.keyId) { return false }
        return true
    }

    static func occupiedCells(level: LevelSpec, state: PlayState, ignoring: Int = -1) -> [Cell: Int] {
        var occ: [Cell: Int] = [:]
        for b in level.blocks where b.id != ignoring {
            if let pos = state.positions[b.id] {
                for c in b.cells(at: pos) { occ[c] = b.id }
            }
        }
        return occ
    }

    static func canPlace(block: BlockSpec, at origin: Cell, level: LevelSpec, state: PlayState) -> Bool {
        let occ = occupiedCells(level: level, state: state, ignoring: block.id)
        return canPlace(block: block, at: origin, level: level, state: state, occupied: occ)
    }

    static func canPlace(block: BlockSpec, at origin: Cell, level: LevelSpec, state: PlayState, occupied: [Cell: Int]) -> Bool {
        let voidSet = Set(level.voidCells)
        var panelSet = Set<Cell>()
        if let panel = level.panel, state.exits < panel.counter { panelSet = Set(panel.cells) }
        for c in block.cells(at: origin) {
            if c.x < 0 || c.y < 0 || c.x >= level.width || c.y >= level.height { return false }
            if voidSet.contains(c) || panelSet.contains(c) { return false }
            if occupied[c] != nil { return false }
        }
        return true
    }

    // One step in a direction, respecting one-way entry tiles.
    static func canStep(block: BlockSpec, from: Cell, dx: Int, dy: Int, level: LevelSpec, state: PlayState) -> Bool {
        let to = Cell(x: from.x + dx, y: from.y + dy)
        if !canPlace(block: block, at: to, level: level, state: state) { return false }
        let current = Set(block.cells(at: from))
        for c in block.cells(at: to) where !current.contains(c) {
            if let ow = level.oneWay(at: c), ow.x != dx || ow.y != dy { return false }
        }
        return true
    }

    // Single-block BFS path to an exit origin (other blocks are static walls).
    static func pathToExit(block: BlockSpec, from: Cell, level: LevelSpec, state: PlayState,
                           blockedOverride: Set<Cell>? = nil) -> [Cell]? {
        var prev: [Cell: Cell] = [:]
        var queue: [Cell] = [from]
        var seen: Set<Cell> = [from]
        var head = 0
        while head < queue.count {
            let cur = queue[head]; head += 1
            if exitDoor(block: block, at: cur, level: level, exits: state.exits) != nil {
                var path: [Cell] = [cur]
                var c = cur
                while let p = prev[c] { path.append(p); c = p }
                return path.reversed()
            }
            for d in [Cell(x:1,y:0), Cell(x:-1,y:0), Cell(x:0,y:1), Cell(x:0,y:-1)] {
                let nxt = Cell(x: cur.x + d.x, y: cur.y + d.y)
                if seen.contains(nxt) { continue }
                let ok: Bool
                if let blocked = blockedOverride {
                    let cells = block.cells(at: nxt)
                    ok = cells.allSatisfy { $0.x >= 0 && $0.y >= 0 && $0.x < level.width && $0.y < level.height && !blocked.contains($0) }
                        && oneWayOK(block: block, from: cur, dx: d.x, dy: d.y, level: level)
                } else {
                    ok = canStep(block: block, from: cur, dx: d.x, dy: d.y, level: level, state: state)
                }
                if !ok { continue }
                seen.insert(nxt)
                prev[nxt] = cur
                queue.append(nxt)
            }
        }
        return nil
    }

    static func oneWayOK(block: BlockSpec, from: Cell, dx: Int, dy: Int, level: LevelSpec) -> Bool {
        let to = Cell(x: from.x + dx, y: from.y + dy)
        let current = Set(block.cells(at: from))
        for c in block.cells(at: to) where !current.contains(c) {
            if let ow = level.oneWay(at: c), ow.x != dx || ow.y != dy { return false }
        }
        return true
    }
}

// MARK: - Play state

struct ExitEvents: Equatable {
    var spawnedId: Int? = nil
    var panelOpened = false
    var exploded = false
    var won = false
}

struct PlayState: Codable, Equatable {
    var positions: [Int: Cell] = [:] // present blocks only
    var exited: Set<Int> = []
    var exits: Int = 0
    var genSpawned: Int = 0
    var moves: Int = 0

    init() {}

    init(level: LevelSpec) {
        for b in level.blocks { positions[b.id] = Cell(x: b.x, y: b.y) }
        if let gen = level.generator, gen.queue.count > 1 {
            for id in gen.queue.dropFirst() { positions[id] = nil }
            genSpawned = 1
        } else if let gen = level.generator, !gen.queue.isEmpty {
            genSpawned = 1
        }
    }

    func isWon(level: LevelSpec) -> Bool { exited.count == level.blocks.count }
    func remaining(level: LevelSpec) -> Int { level.blocks.count - exited.count }

    // Remove a block through its door or by a booster. Counts as an exit for
    // ice/panel/dynamite counters and may spawn the next generator block.
    @discardableResult
    mutating func removeBlock(id: Int, level: LevelSpec) -> ExitEvents {
        var events = ExitEvents()
        guard positions[id] != nil else { return events }
        let panelWasClosed = level.panel.map { exits < $0.counter } ?? false
        positions[id] = nil
        exited.insert(id)
        exits += 1
        moves += 1
        if panelWasClosed, let panel = level.panel, exits >= panel.counter {
            events.panelOpened = true
        }
        for b in level.blocks where b.kind == .dynamite && positions[b.id] != nil {
            if exits >= b.dynamiteCounter { events.exploded = true }
        }
        events.spawnedId = trySpawn(level: level)
        events.won = isWon(level: level)
        return events
    }

    @discardableResult
    mutating func trySpawn(level: LevelSpec) -> Int? {
        guard let gen = level.generator, genSpawned < gen.queue.count else { return nil }
        let nextId = gen.queue[genSpawned]
        guard let block = level.block(nextId) else { return nil }
        let entry = Cell(x: gen.entryX, y: gen.entryY)
        if Rules.canPlace(block: block, at: entry, level: level, state: self) {
            positions[nextId] = entry
            genSpawned += 1
            return nextId
        }
        return nil
    }

    // Slide a block to a new origin along a straight line (validated stepwise).
    @discardableResult
    mutating func moveBlock(id: Int, to: Cell, level: LevelSpec) -> Bool {
        guard let block = level.block(id), let from = positions[id] else { return false }
        if from == to { return true }
        let dx = to.x == from.x ? 0 : (to.x > from.x ? 1 : -1)
        let dy = to.y == from.y ? 0 : (to.y > from.y ? 1 : -1)
        if dx != 0 && dy != 0 { return false }
        var cur = from
        while cur != to {
            if !Rules.canStep(block: block, from: cur, dx: dx, dy: dy, level: level, state: self) { return false }
            cur = Cell(x: cur.x + dx, y: cur.y + dy)
        }
        positions[id] = to
        moves += 1
        _ = trySpawn(level: level)
        return true
    }
}

// MARK: - Certificate solver (proves generated levels solvable)

enum Certificate {
    static func verify(_ level: LevelSpec) -> Bool {
        var present: [Int: BlockSpec] = [:]
        for b in level.blocks { present[b.id] = b }
        var exits = 0
        var panelCells = Set<Cell>()
        if let panel = level.panel { panelCells = Set(panel.cells) }
        for block in level.blocks.reversed() {
            if block.kind == .panel, let panel = level.panel, exits < panel.counter { return false }
            if block.kind == .locked && present[block.keyId] != nil { return false }
            if block.kind == .dynamite && exits >= block.dynamiteCounter { return false }
            var blocked = Set(level.voidCells)
            for other in present.values where other.id != block.id && other.kind != .generator {
                for c in other.homeCells { blocked.insert(c) }
            }
            if block.kind != .panel, let panel = level.panel, exits < panel.counter {
                blocked.formUnion(panelCells)
            }
            var probe = PlayState()
            probe.exits = exits
            probe.positions[block.id] = Cell(x: block.x, y: block.y)
            if Rules.pathToExit(block: block, from: Cell(x: block.x, y: block.y),
                                level: level, state: probe, blockedOverride: blocked) == nil {
                return false
            }
            present[block.id] = nil
            exits += 1
        }
        return true
    }
}

// MARK: - Hint solver (weighted best-first search; free, unlimited)

struct HintMove: Equatable {
    var blockId: Int
    var dx: Int
    var dy: Int
    var isExit: Bool
}

enum HintResult: Equatable {
    case move(HintMove)
    case unsolvable
    case unknown
}

enum HintSolver {

    // Quick proof that some block can never exit (ice/panel/lock deadlock),
    // ignoring positions.
    static func isProvablyUnsolvable(level: LevelSpec, state: PlayState) -> Bool {
        if state.isWon(level: level) { return false }
        for b in level.blocks where b.kind == .dynamite && state.positions[b.id] != nil {
            if state.exits >= b.dynamiteCounter { return true }
        }
        var canExit = Set<Int>()
        var changed = true
        while changed {
            changed = false
            for b in level.blocks where !state.exited.contains(b.id) && !canExit.contains(b.id) {
                let exitsAvailable = state.exits + canExit.count
                if b.kind == .panel, let panel = level.panel, panel.counter > exitsAvailable { continue }
                if b.kind == .locked && !state.exited.contains(b.keyId) && !canExit.contains(b.keyId) { continue }
                let hasDoor = level.doors.contains { $0.color == b.color && $0.ice <= exitsAvailable }
                if !hasDoor { continue }
                canExit.insert(b.id)
                changed = true
            }
        }
        return level.blocks.contains { !state.exited.contains($0.id) && !canExit.contains($0.id) }
    }

    static func hint(level: LevelSpec, state: PlayState, expansionCap: Int = 90000) -> HintResult {
        if state.isWon(level: level) { return .unknown }
        if isProvablyUnsolvable(level: level, state: state) { return .unsolvable }

        // Greedy fast path: a block that can exit right now (unless that would
        // blow the dynamite — then the search below handles priority).
        let dynamiteAtRisk = level.blocks.contains {
            $0.kind == .dynamite && state.positions[$0.id] != nil && state.exits + 1 >= $0.dynamiteCounter
        }
        if !dynamiteAtRisk {
            for b in level.blocks where Rules.isMovable(block: b, level: level, state: state) {
                if let pos = state.positions[b.id],
                   let door = Rules.exitDoor(block: b, at: pos, level: level, exits: state.exits) {
                    let d = direction(for: door.edge)
                    return .move(HintMove(blockId: b.id, dx: d.x, dy: d.y, isExit: true))
                }
            }
        }

        return search(level: level, state: state, cap: expansionCap)
    }

    static func direction(for edge: Edge) -> Cell {
        switch edge {
        case .left: return Cell(x: -1, y: 0)
        case .right: return Cell(x: 1, y: 0)
        case .top: return Cell(x: 0, y: -1)
        case .bottom: return Cell(x: 0, y: 1)
        }
    }

    private struct Node {
        var priority: Double
        var g: Int
        var state: PlayState
        var first: HintMove?
    }

    private static func search(level: LevelSpec, state: PlayState, cap: Int) -> HintResult {
        func key(_ s: PlayState) -> [Int] {
            var k: [Int] = []
            for b in level.blocks {
                if s.exited.contains(b.id) { k.append(-1) }
                else if let pos = s.positions[b.id] { k.append(pos.y * level.width + pos.x) }
                else { k.append(-2) }
            }
            k.append(min(s.exits, 16))
            k.append(s.genSpawned)
            return k
        }
        var heap: [Node] = []
        func push(_ node: Node) {
            heap.append(node)
            var i = heap.count - 1
            while i > 0 {
                let parent = (i - 1) / 2
                if heap[parent].priority <= heap[i].priority { break }
                heap.swapAt(parent, i)
                i = parent
            }
        }
        func pop() -> Node? {
            if heap.isEmpty { return nil }
            let top = heap[0]
            let last = heap.removeLast()
            if !heap.isEmpty {
                heap[0] = last
                var i = 0
                while true {
                    let l = 2 * i + 1, r = l + 1
                    var smallest = i
                    if l < heap.count && heap[l].priority < heap[smallest].priority { smallest = l }
                    if r < heap.count && heap[r].priority < heap[smallest].priority { smallest = r }
                    if smallest == i { break }
                    heap.swapAt(i, smallest)
                    i = smallest
                }
            }
            return top
        }

        var visited: [[Int]: Int] = [key(state): 0]
        push(Node(priority: Double(state.remaining(level: level)) * 10, g: 0, state: state, first: nil))
        var expansions = 0
        func enqueue(_ ns: PlayState, g: Int, first: HintMove) {
            let k = key(ns)
            if let seen = visited[k], seen <= g { return }
            visited[k] = g
            let priority = Double(g) * 0.2 + Double(ns.remaining(level: level)) * 10
            push(Node(priority: priority, g: g, state: ns, first: first))
        }
        while let node = pop() {
            if node.state.isWon(level: level) {
                if let first = node.first { return .move(first) }
                return .unknown
            }
            expansions += 1
            if expansions > cap { return .unknown }
            let s = node.state
            for block in level.blocks where Rules.isMovable(block: block, level: level, state: s) {
                guard let pos = s.positions[block.id] else { continue }
                // Exit move
                if let door = Rules.exitDoor(block: block, at: pos, level: level, exits: s.exits) {
                    var ns = s
                    let events = ns.removeBlock(id: block.id, level: level)
                    if !events.exploded {
                        let d = direction(for: door.edge)
                        let mv = HintMove(blockId: block.id, dx: d.x, dy: d.y, isExit: true)
                        enqueue(ns, g: node.g + 1, first: node.first ?? mv)
                    }
                }
                // Slide moves (each reachable cell along each axis)
                for d in [Cell(x:1,y:0), Cell(x:-1,y:0), Cell(x:0,y:1), Cell(x:0,y:-1)] {
                    var cur = pos
                    while Rules.canStep(block: block, from: cur, dx: d.x, dy: d.y, level: level, state: s) {
                        cur = Cell(x: cur.x + d.x, y: cur.y + d.y)
                        var ns = s
                        ns.positions[block.id] = cur
                        ns.moves += 1
                        _ = ns.trySpawn(level: level)
                        let mv = HintMove(blockId: block.id, dx: d.x, dy: d.y, isExit: false)
                        enqueue(ns, g: node.g + 1, first: node.first ?? mv)
                    }
                }
            }
        }
        return .unsolvable
    }
}
