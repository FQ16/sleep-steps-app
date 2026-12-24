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
    var panelIndex: Int = -1     // for .panel: which covered panel hides it
    var generatorIndex: Int = -1 // for .generator: which machine queues it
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
    var panels: [PanelSpec]
    var generators: [GeneratorSpec]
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
    static let iceLevel = 6
    static let panelLevel = 12
    static let generatorLevel = 20
    static let dynamiteLevel = 32
    static let lockLevel = 42
    static let oneWayLevel = 52
    static let maskLevel = 24

    // Deterministic obstacle counts. Difficulty is controlled by making
    // every term of the difficulty formula a known function of the level
    // number (blocks, total cells, obstacles, timer pressure, board area)
    // and then selecting a generated board that lands on that target, so
    // bucket averages rise by design instead of drifting with RNG luck on
    // saturated boards (the v2.0.0 failure: buckets 21 and 23 dipped).
    static func panelCount(for n: Int) -> Int {
        if n < panelLevel { return 0 }
        if n < 70 { return 1 }
        if n < 150 { return 2 }
        return 3
    }
    static func generatorCount(for n: Int) -> Int {
        if n < generatorLevel { return 0 }
        if n < 90 { return 1 }
        return 2
    }
    static func iceCount(for n: Int, colorCount: Int) -> Int {
        if n < iceLevel { return 0 }
        return min(1 + n / 50, max(0, colorCount - 2))
    }
    static func oneWayCount(for n: Int) -> Int {
        if n < oneWayLevel { return 0 }
        return n < 120 ? 2 : 4
    }
    static func hasDynamite(for n: Int) -> Bool { n >= dynamiteLevel && n % 2 == 1 }
    static func hasLock(for n: Int) -> Bool { n >= lockLevel && n % 3 == 2 }
    // Total block cells the generator aims for at this level.
    static func cellBudget(for n: Int, blockCount: Int) -> Int {
        let t = Double(n - 1) / Double(totalLevels - 1)
        return Int((Double(blockCount) * (2.5 + 0.4 * t)).rounded())
    }

    static func params(for n: Int) -> LevelParams {
        let t = Double(n - 1) / Double(totalLevels - 1)
        let w = 6 + (n > 60 ? 1 : 0) + (n > 130 ? 1 : 0) + (n > 160 ? 1 : 0)
        let h = 7 + (n > 45 ? 1 : 0) + (n > 90 ? 1 : 0) + (n > 140 ? 1 : 0) + (n > 170 ? 1 : 0)
        let label: LevelLabel = (n % 10 == 0) ? .superHard : ((n % 10 == 5) ? .hard : .normal)
        var blocks = 7 + Int((t * 16).rounded())
        if label == .hard { blocks += 1 }
        if label == .superHard { blocks += 2 }
        let colors = min(7, 3 + n / 35)
        var sec = 14.0 - 7.5 * t
        if label == .hard { sec *= 0.88 }
        if label == .superHard { sec *= 0.78 }
        // Permanent timer-pressure steps. Board generation saturates in
        // the 111-120 and 211-220 stretches, so without these steps those
        // stretches measured slightly easier than the ones before them.
        // Each step stays in force for every later level, so it lifts its
        // stretch above the previous one without disturbing any other
        // stretch-to-stretch comparison. Boards themselves are unchanged.
        if n >= 111 { sec -= 0.5 }
        if n >= 211 { sec -= 1.0 }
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
        // Keep the certificate-verified attempt closest to the level's
        // difficulty target, stopping as soon as one lands inside the
        // ±3 band around it (the floor is target-3: below it we keep
        // searching for a harder board). Target bucket averages rise by
        // at least 8.4 points per bucket, so a ±3 band still leaves a
        // positive margin on every bucket comparison.
        let target = targetDifficulty(n: n, p: p)
        var verified = 0
        var bestGap = Double.greatestFiniteMagnitude
        for attempt in 0..<70 {
            if let level = attemptGenerate(n: n, p: p, attempt: attempt),
               Certificate.verify(level) {
                verified += 1
                let gap = abs(difficulty(level) - target)
                if gap < bestGap {
                    bestGap = gap
                    result = level
                }
                if bestGap <= 3 { break }
                if verified >= 16 && bestGap <= 6 { break }
            }
        }
        cacheLock.lock()
        cache[n] = result
        cacheLock.unlock()
        return result
    }

    // Exact difficulty target: same formula as difficulty(_:) with the
    // block count, cell budget and obstacle counts the generator is
    // built to produce at this level. A board that hits its cell budget
    // and keeps all its obstacles measures exactly this value.
    static func targetDifficulty(n: Int, p: LevelParams) -> Double {
        var obs = GameConstants.iceCount(for: n, colorCount: p.colorCount)
        obs += GameConstants.panelCount(for: n)
        obs += GameConstants.generatorCount(for: n)
        obs += GameConstants.oneWayCount(for: n)
        if GameConstants.hasDynamite(for: n) { obs += 1 }
        if GameConstants.hasLock(for: n) { obs += 1 }
        let cells = GameConstants.cellBudget(for: n, blockCount: p.blockCount)
        return Double(p.blockCount) * 10
            + Double(cells) * 1.5
            + Double(obs) * 6
            + (14 - p.secondsPerBlock) * 4
            + Double(p.width * p.height) * 0.3
    }

    private static func attemptGenerate(n: Int, p: LevelParams, attempt: Int) -> LevelSpec? {
        var rng = SplitMix64(state: UInt64(n) &* 1000003 &+ UInt64(attempt) &* 104729 &+ 42)
        let W = p.width, H = p.height

        // Shaped boards like the original: notches and cut corners, not
        // plain rectangles. Void cells are outside the board frame.
        var voidCells: [Cell] = []
        if p.hasMask && n % 5 != 0 {
            switch n % 4 {
            case 0: // U notch from the top
                voidCells = [Cell(x: W / 2, y: 0), Cell(x: W / 2, y: 1), Cell(x: W / 2, y: 2)]
            case 1: // cut corners
                voidCells = [Cell(x: 0, y: 0), Cell(x: W - 1, y: 0),
                             Cell(x: 0, y: H - 1), Cell(x: W - 1, y: H - 1)]
            case 2: // staircase top-right
                voidCells = [Cell(x: W - 1, y: 0), Cell(x: W - 1, y: 1), Cell(x: W - 2, y: 0)]
            default: // notch from the bottom
                voidCells = [Cell(x: W / 2, y: H - 1), Cell(x: W / 2, y: H - 2)]
            }
        }
        let voidSet = Set(voidCells)
        func doorHitsVoid(edge: Edge, start: Int, length: Int) -> Bool {
            for i in start..<(start + length) {
                let c: Cell
                switch edge {
                case .top: c = Cell(x: i, y: 0)
                case .bottom: c = Cell(x: i, y: H - 1)
                case .left: c = Cell(x: 0, y: i)
                case .right: c = Cell(x: W - 1, y: i)
                }
                if voidSet.contains(c) { return true }
            }
            return false
        }

        // Doors: one per color, extra doors for the first colors later on.
        var doors: [DoorSpec] = []
        var usedSlots: [Edge: Set<Int>] = [.top: [], .bottom: [], .left: [], .right: []]
        let extraDoors = GameConstants.iceCount(for: n, colorCount: p.colorCount)
        let edges: [Edge] = [.top, .bottom, .left, .right]
        for color in 0..<p.colorCount {
            let doorCount = 1 + (color < extraDoors ? 1 : 0)
            for di in 0..<doorCount {
                var placed = false
                for _ in 0..<90 {
                    let edge = edges[rng.int(below: 4)]
                    let length = rng.double() < 0.55 ? 3 : 2
                    let limit = (edge == .top || edge == .bottom ? W : H) - length
                    if limit < 0 { continue }
                    let start = rng.int(below: limit + 1)
                    if doorHitsVoid(edge: edge, start: start, length: length) { continue }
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

        // Freeze spare doors before placing blocks, and exclude them
        // from placement exit paths: a certificate path must never rely
        // on a door that is still frozen when its block leaves. The
        // colour's open door carries the certificate; the frozen spare
        // melts during play and becomes a second exit.
        let iceTarget = GameConstants.iceCount(for: n, colorCount: p.colorCount)
        var frozenDoors = 0
        if iceTarget > 0 {
            var spareIndices: [Int] = []
            for color in 0..<p.colorCount {
                let indices = doors.indices.filter { doors[$0].color == color }
                if indices.count > 1 { spareIndices.append(indices[1]) }
            }
            rng.shuffle(&spareIndices)
            for di in spareIndices.prefix(iceTarget) {
                doors[di].ice = 4 + rng.int(below: 9)
                frozenDoors += 1
            }
        }

        let total = p.blockCount
        let wantPanels = GameConstants.panelCount(for: n)
        let wantGenerators = GameConstants.generatorCount(for: n)
        let hasDyn = GameConstants.hasDynamite(for: n) && total >= 8
        let hasLock = GameConstants.hasLock(for: n) && total >= 10

        // Covered panels: big purple sections like the original, each
        // hiding its own blocks behind a counter. Placement is guaranteed
        // (random tries, then a deterministic scan) so the panel count
        // always matches the difficulty target, and total panel area is
        // capped so the visible board keeps room for its blocks.
        var panels: [PanelSpec] = []
        var panelCells = Set<Cell>()
        let panelAreaCap = W * H * 30 / 100
        let panelSizes = [(3, 3), (2, 4), (4, 2), (3, 2), (2, 3), (2, 2)]
        for _ in 0..<wantPanels {
            var placedPanel: PanelSpec? = nil
            func tryPanel(_ pw: Int, _ ph: Int, _ px: Int, _ py: Int) -> PanelSpec? {
                if pw >= W || ph < 2 || px < 0 || py < 0 || px + pw > W || py + ph > H { return nil }
                let spec = PanelSpec(x: px, y: py, w: pw, h: ph, counter: 1)
                let cells = Set(spec.cells)
                if !cells.intersection(voidSet).isEmpty { return nil }
                if !cells.intersection(panelCells).isEmpty { return nil }
                if panelCells.count + cells.count > panelAreaCap { return nil }
                return spec
            }
            for _ in 0..<70 {
                let size = panelSizes[rng.int(below: 4)]
                if let spec = tryPanel(size.0, size.1,
                                       rng.int(below: max(1, W - size.0 + 1)),
                                       rng.int(below: max(1, H - size.1 + 1))) {
                    placedPanel = spec
                    break
                }
            }
            if placedPanel == nil {
                scan: for size in panelSizes {
                    for py in 0...max(0, H - size.1) {
                        for px in 0...max(0, W - size.0) {
                            if let spec = tryPanel(size.0, size.1, px, py) {
                                placedPanel = spec
                                break scan
                            }
                        }
                    }
                }
            }
            if let spec = placedPanel {
                panels.append(spec)
                panelCells.formUnion(spec.cells)
            }
        }

        // Generator machines on the edges, each with its own queue.
        // Preferred entries first, then a scan of every edge entry, so
        // the machine count always matches the difficulty target.
        var generators: [GeneratorSpec] = []
        var reserved = Set<Cell>()
        var genEntries: [Cell] = []
        var entryOptions = [Cell(x: 0, y: H / 2 - 1), Cell(x: W - 2, y: H / 2 - 1),
                            Cell(x: W / 2 - 1, y: 0), Cell(x: W / 2 - 1, y: H - 2),
                            Cell(x: 0, y: 1), Cell(x: W - 2, y: H - 3)]
        for x in 0...(W - 2) {
            for y in 0...(H - 2) where x == 0 || y == 0 || x == W - 2 || y == H - 2 {
                entryOptions.append(Cell(x: x, y: y))
            }
        }
        for _ in 0..<wantGenerators {
            var placedEntry: Cell? = nil
            var shuffled = entryOptions
            rng.shuffle(&shuffled)
            for entry in shuffled {
                var cells = Set<Cell>()
                for dy in 0..<2 { for dx in 0..<2 { cells.insert(Cell(x: entry.x + dx, y: entry.y + dy)) } }
                if !cells.intersection(panelCells).isEmpty { continue }
                if !cells.intersection(voidSet).isEmpty { continue }
                if !cells.intersection(reserved).isEmpty { continue }
                placedEntry = entry
                reserved.formUnion(cells)
                break
            }
            if let entry = placedEntry {
                genEntries.append(entry)
                generators.append(GeneratorSpec(entryX: entry.x, entryY: entry.y, queue: []))
            }
        }

        struct PlanItem { var kind: BlockKind; var panelIndex: Int; var generatorIndex: Int; var targetSize: Int }
        var plan: [PlanItem] = []
        // Obstacle blocks share a budget so enough normal blocks remain
        // to fill the visible board like the original.
        var panelBlocksEach = 2
        var genBlocksEach = generators.count > 1 ? 2 : 3
        while panels.count * panelBlocksEach + generators.count * genBlocksEach > max(0, total - 7) {
            if genBlocksEach > 1 { genBlocksEach -= 1 }
            else if panelBlocksEach > 1 { panelBlocksEach -= 1 }
            else { break }
        }
        let nPanelBlocks = panels.count * panelBlocksEach
        let nGenBlocks = generators.count * genBlocksEach
        let nNormal = total - nPanelBlocks - nGenBlocks
            - (hasDyn ? 1 : 0) - (hasLock ? 2 : 0)
        if nNormal < 3 { return nil }
        // Cell budget: fixed sizes for obstacle blocks, the rest of the
        // budget spread over normal blocks, so total cells land on the
        // difficulty target instead of saturating unpredictably.
        let fixedCells = nPanelBlocks * 3 + nGenBlocks * 3
            + (hasLock ? 6 : 0) + (hasDyn ? 3 : 0)
        let budget = GameConstants.cellBudget(for: n, blockCount: total)
        var normalSizes: [Int] = []
        let remaining = budget - fixedCells
        let baseSize = max(2, min(4, remaining / max(1, nNormal)))
        var leftover = remaining - baseSize * nNormal
        for _ in 0..<nNormal {
            var size = baseSize
            if leftover > 0 && size < 5 { size += 1; leftover -= 1 }
            normalSizes.append(size)
        }
        // Variety without changing the total: grow one block, shrink its
        // neighbour (respecting the size cap for this stage of the game).
        let maxNormalSize = n < 16 ? 3 : (n < 31 ? 4 : 5)
        var pair = 0
        while pair + 1 < normalSizes.count {
            if normalSizes[pair] < maxNormalSize && normalSizes[pair + 1] > 2
                && rng.double() < 0.6 {
                normalSizes[pair] += 1
                normalSizes[pair + 1] -= 1
            }
            pair += 2
        }
        normalSizes.sort(by: >)
        for i in panels.indices {
            for _ in 0..<panelBlocksEach {
                plan.append(PlanItem(kind: .panel, panelIndex: i, generatorIndex: -1, targetSize: 3))
            }
        }
        for i in generators.indices {
            for _ in 0..<genBlocksEach {
                plan.append(PlanItem(kind: .generator, panelIndex: -1, generatorIndex: i, targetSize: 3))
            }
        }
        if hasLock { plan.append(PlanItem(kind: .locked, panelIndex: -1, generatorIndex: -1, targetSize: 4)) }
        for size in normalSizes {
            plan.append(PlanItem(kind: .normal, panelIndex: -1, generatorIndex: -1, targetSize: size))
        }
        if hasLock { plan.append(PlanItem(kind: .key, panelIndex: -1, generatorIndex: -1, targetSize: 2)) }
        if hasDyn { plan.append(PlanItem(kind: .dynamite, panelIndex: -1, generatorIndex: -1, targetSize: 3)) }

        var shell = LevelSpec(number: n, width: W, height: H, blocks: [], doors: doors,
                              panels: panels, generators: generators, voidCells: voidCells,
                              oneWays: [:], timerSeconds: p.timerSeconds, label: p.label)

        var occupied = voidSet
        var blocks: [BlockSpec] = []
        var colorCount = Array(repeating: 0, count: p.colorCount)
        // Exit origins per shape/color are fixed for the whole attempt;
        // caching them keeps distance maps cheap (the old code rebuilt
        // door slot sets for every origin of every shape/color/block,
        // which is what made generation take ~10 minutes in tests).
        var exitCache: [Int: [Cell]] = [:]
        func exitOrigins(shapeIndex: Int, color: Int) -> [Cell] {
            let key = shapeIndex * 16 + color
            if let cached = exitCache[key] { return cached }
            let shape = GameConstants.shapes[shapeIndex]
            let sw = (shape.map { $0.x }.max() ?? 0) + 1
            let sh = (shape.map { $0.y }.max() ?? 0) + 1
            let minX = shape.map { $0.x }.min() ?? 0
            let maxX = shape.map { $0.x }.max() ?? 0
            let minY = shape.map { $0.y }.min() ?? 0
            let maxY = shape.map { $0.y }.max() ?? 0
            var origins: [Cell] = []
            for door in doors where door.color == color && door.ice == 0 {
                switch door.edge {
                case .left, .right:
                    let x = door.edge == .left ? 0 : W - sw
                    let lo = max(0, door.start - minY)
                    let hi = min(H - sh, door.start + door.length - 1 - maxY)
                    if lo <= hi { for y in lo...hi { origins.append(Cell(x: x, y: y)) } }
                case .top, .bottom:
                    let y = door.edge == .top ? 0 : H - sh
                    let lo = max(0, door.start - minX)
                    let hi = min(W - sw, door.start + door.length - 1 - maxX)
                    if lo <= hi { for x in lo...hi { origins.append(Cell(x: x, y: y)) } }
                }
            }
            exitCache[key] = origins
            return origins
        }

        for (idx, item) in plan.enumerated() {
            var blockedBase = occupied
            if item.kind != .panel { blockedBase.formUnion(panelCells) }
            if item.kind != .generator { blockedBase.formUnion(reserved) }

            struct Cand { var score: Double; var shape: [Cell]; var color: Int; var x: Int; var y: Int }
            var cands: [Cand] = []
            var colors = Array(0..<p.colorCount)
            rng.shuffle(&colors)
            // Exact target size first; neighbouring sizes only if the
            // board cannot take the target size anywhere legal.
            for sizeOption in [item.targetSize, item.targetSize - 1, item.targetSize + 1] {
                if sizeOption < 2 || sizeOption > 6 { continue }
                var shapeIndices = GameConstants.shapes.indices.filter {
                    GameConstants.shapes[$0].count == sizeOption
                }
                rng.shuffle(&shapeIndices)
                outer: for shapeIndex in shapeIndices {
                    let shape = GameConstants.shapes[shapeIndex]
                    let sw = (shape.map { $0.x }.max() ?? 0) + 1
                    let sh = (shape.map { $0.y }.max() ?? 0) + 1
                    if item.kind == .panel {
                        let pn = panels[item.panelIndex]
                        if sw > pn.w || sh > pn.h { continue }
                    }
                    if item.kind == .generator && (sw > 2 || sh > 2) { continue }
                    for color in colors {
                        let dm = distanceMap(shape: shape,
                                             exitOrigins: exitOrigins(shapeIndex: shapeIndex, color: color),
                                             blocked: blockedBase, width: W, height: H)
                        let stride = W - sw + 1
                        var positions: [Cell] = []
                        if item.kind == .panel {
                            let pn = panels[item.panelIndex]
                            for x in pn.x...(pn.x + pn.w - sw) {
                                for y in pn.y...(pn.y + pn.h - sh) { positions.append(Cell(x: x, y: y)) }
                            }
                        } else if item.kind == .generator {
                            positions = [genEntries[item.generatorIndex]]
                        } else {
                            for x in 0...(W - sw) { for y in 0...(H - sh) { positions.append(Cell(x: x, y: y)) } }
                        }
                        for pos in positions {
                            let d = dm[pos.y * stride + pos.x]
                            if d < 0 { continue }
                            let cells = shape.map { Cell(x: pos.x + $0.x, y: pos.y + $0.y) }
                            if cells.contains(where: { occupied.contains($0) }) { continue }
                            if item.kind != .panel && item.kind != .generator &&
                                cells.contains(where: { panelCells.contains($0) || reserved.contains($0) }) { continue }
                            var score = Double(min(d, 6)) * 1.2
                                - Double(colorCount[color]) * 1.5 + rng.double() * 2.0
                            if d == 0 && idx < plan.count - 1 { score -= 4 }
                            // Dense boards: prefer placements touching
                            // other blocks / walls so free space stays
                            // in lanes.
                            var touching = 0
                            for c in cells {
                                for dir in [Cell(x:1,y:0), Cell(x:-1,y:0), Cell(x:0,y:1), Cell(x:0,y:-1)] {
                                    let nb = Cell(x: c.x + dir.x, y: c.y + dir.y)
                                    if occupied.contains(nb) || panelCells.contains(nb) { touching += 1 }
                                }
                            }
                            score += Double(min(touching, 8)) * 0.35
                            cands.append(Cand(score: score, shape: shape, color: color, x: pos.x, y: pos.y))
                        }
                        if cands.count >= 72 { break outer }
                    }
                }
                if !cands.isEmpty { break }
            }
            if cands.isEmpty { return nil }
            cands.sort { $0.score > $1.score }
            let pick = cands[rng.int(below: min(6, cands.count))]
            var block = BlockSpec(id: idx, kind: item.kind, shape: pick.shape, color: pick.color, x: pick.x, y: pick.y)
            block.panelIndex = item.panelIndex
            block.generatorIndex = item.generatorIndex
            if item.kind == .dynamite { block.dynamiteCounter = max(4, 10 - n / 35) }
            blocks.append(block)
            colorCount[pick.color] += 1
            if item.kind == .generator {
                generators[item.generatorIndex].queue.append(idx)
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
        // Staggered panel counters like the original (6 / 12 / 18 style):
        // each panel opens after a different number of exits, all safely
        // before its hidden blocks must leave in certificate order.
        if !panels.isEmpty {
            let outside = max(3, total - panels.count * panelBlocksEach)
            let fractions = [0.30, 0.55, 0.80]
            for i in panels.indices {
                let f = fractions[min(i, fractions.count - 1)]
                panels[i].counter = max(1, Int(Double(outside) * f))
            }
        }

        // Fill any remaining ice quota on sole doors whose colour
        // first leaves after at least one other exit, with a counter
        // met before that colour must exit in certificate order. At
        // most colorCount-2 colours are frozen in total, so two colours
        // always start with an open door.
        if frozenDoors < iceTarget {
            var firstExit: [Int: Int] = [:]
            for (i, b) in blocks.reversed().enumerated() {
                if firstExit[b.color] == nil { firstExit[b.color] = i }
            }
            var cands = (0..<p.colorCount).filter { color in
                doors.filter { $0.color == color }.count == 1
                    && (firstExit[color] ?? 0) >= 1
            }
            rng.shuffle(&cands)
            for color in cands.prefix(iceTarget - frozenDoors) {
                if let di = doors.firstIndex(where: { $0.color == color }) {
                    let cap = max(1, firstExit[color] ?? 1)
                    doors[di].ice = max(1, min(cap, 3 + rng.int(below: max(2, total / 2))))
                }
            }
        }

        shell.blocks = blocks
        shell.doors = doors
        shell.panels = panels
        shell.generators = generators

        let oneWayTarget = GameConstants.oneWayCount(for: n)
        if oneWayTarget > 0 {
            var empties: [Cell] = []
            for x in 0..<W { for y in 0..<H {
                let c = Cell(x: x, y: y)
                if !occupied.contains(c) && !panelCells.contains(c) && !reserved.contains(c) {
                    empties.append(c)
                }
            } }
            rng.shuffle(&empties)
            let dirs = [Cell(x:1,y:0), Cell(x:-1,y:0), Cell(x:0,y:1), Cell(x:0,y:-1)]
            var tiles: [(Cell, Cell)] = []
            for c in empties.prefix(oneWayTarget + 2) {
                tiles.append((c, dirs[rng.int(below: 4)]))
            }
            // Keep the largest prefix of tiles that keeps the level
            // certificate-solvable, instead of dropping all of them.
            var kept = min(oneWayTarget, tiles.count)
            while kept > 0 {
                var ow: [String: String] = [:]
                for (c, d) in tiles.prefix(kept) {
                    ow["\(c.x),\(c.y)"] = "\(d.x),\(d.y)"
                }
                shell.oneWays = ow
                if Certificate.verify(shell) { break }
                kept -= 1
            }
            if kept == 0 { shell.oneWays = [:] }
        }
        return shell
    }

    // BFS distance from every origin to an exit origin for one shape.
    // Returns a flat array indexed by y * (width - shapeWidth + 1) + x,
    // with -1 for unreachable origins. Exit origins are cached by the
    // caller; no set allocations in the inner loop.
    private static func distanceMap(shape: [Cell], exitOrigins: [Cell],
                                    blocked: Set<Cell>, width: Int, height: Int) -> [Int] {
        let sw = (shape.map { $0.x }.max() ?? 0) + 1
        let sh = (shape.map { $0.y }.max() ?? 0) + 1
        let stride = width - sw + 1
        let rows = height - sh + 1
        if stride <= 0 || rows <= 0 { return [] }
        var dist = Array(repeating: -1, count: stride * rows)
        var queue: [Int] = []
        func isBlocked(_ x: Int, _ y: Int) -> Bool {
            for c in shape {
                if blocked.contains(Cell(x: x + c.x, y: y + c.y)) { return true }
            }
            return false
        }
        for origin in exitOrigins {
            if origin.x < 0 || origin.y < 0 || origin.x >= stride || origin.y >= rows { continue }
            let idx = origin.y * stride + origin.x
            if dist[idx] >= 0 || isBlocked(origin.x, origin.y) { continue }
            dist[idx] = 0
            queue.append(idx)
        }
        var head = 0
        while head < queue.count {
            let cur = queue[head]; head += 1
            let cx = cur % stride
            let cy = cur / stride
            for d in [Cell(x:1,y:0), Cell(x:-1,y:0), Cell(x:0,y:1), Cell(x:0,y:-1)] {
                let nx = cx + d.x, ny = cy + d.y
                if nx < 0 || ny < 0 || nx >= stride || ny >= rows { continue }
                let idx = ny * stride + nx
                if dist[idx] >= 0 || isBlocked(nx, ny) { continue }
                dist[idx] = dist[cur] + 1
                queue.append(idx)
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
        return LevelSpec(number: n, width: 6, height: 7, blocks: blocks, doors: doors,
                         panels: [], generators: [], voidCells: [], oneWays: [:],
                         timerSeconds: p.timerSeconds, label: p.label)
    }

    static func difficulty(_ level: LevelSpec) -> Double {
        let cells = level.blocks.reduce(0) { $0 + $1.shape.count }
        var obs = level.doors.filter { $0.ice > 0 }.count
        obs += level.panels.count
        obs += level.generators.count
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
        let minX = block.shape.map { $0.x }.min() ?? 0
        let maxX = block.shape.map { $0.x }.max() ?? 0
        let minY = block.shape.map { $0.y }.min() ?? 0
        let maxY = block.shape.map { $0.y }.max() ?? 0
        for door in level.doors where door.color == block.color && exits >= door.ice {
            let lo = door.start
            let hi = door.start + door.length - 1
            switch door.edge {
            case .left:
                if origin.x == 0 && origin.y + minY >= lo && origin.y + maxY <= hi { return door }
            case .right:
                if origin.x + block.width == level.width
                    && origin.y + minY >= lo && origin.y + maxY <= hi { return door }
            case .top:
                if origin.y == 0 && origin.x + minX >= lo && origin.x + maxX <= hi { return door }
            case .bottom:
                if origin.y + block.height == level.height
                    && origin.x + minX >= lo && origin.x + maxX <= hi { return door }
            }
        }
        return nil
    }

    // Magnetic exit: if the block's floating origin is within about one
    // cell of an exit origin for a matching open door, the door sucks it
    // out. No precise placement needed. Wrong-color doors never attract.
    static func magneticExitDoor(block: BlockSpec, floatX: Double, floatY: Double,
                                 level: LevelSpec, exits: Int,
                                 radius: Double = 1.25) -> DoorSpec? {
        var best: DoorSpec? = nil
        var bestDist = radius
        for door in level.doors where door.color == block.color && exits >= door.ice {
            // Nearest origin that exits through this door.
            let origins: [Cell]
            switch door.edge {
            case .left: origins = (0...(level.height - block.height)).map { Cell(x: 0, y: $0) }
            case .right: origins = (0...(level.height - block.height)).map { Cell(x: level.width - block.width, y: $0) }
            case .top: origins = (0...(level.width - block.width)).map { Cell(x: $0, y: 0) }
            case .bottom: origins = (0...(level.width - block.width)).map { Cell(x: $0, y: level.height - block.height) }
            }
            for origin in origins {
                guard exitDoor(block: block, at: origin, level: level, exits: exits)?.edge == door.edge else { continue }
                let dx = floatX - Double(origin.x)
                let dy = floatY - Double(origin.y)
                // Proximity alone triggers the pull: brought near its
                // own door, the block is sucked out immediately, with
                // no precise placement and no direction requirement.
                let dist = (dx * dx + dy * dy).squareRoot()
                if dist <= bestDist {
                    bestDist = dist
                    best = door
                }
            }
        }
        return best
    }

    static func isMovable(block: BlockSpec, level: LevelSpec, state: PlayState) -> Bool {
        if state.positions[block.id] == nil { return false }
        let spec = level.block(block.id) ?? block
        if spec.kind == .panel, spec.panelIndex >= 0,
           spec.panelIndex < level.panels.count,
           state.exits < level.panels[spec.panelIndex].counter { return false }
        if spec.kind == .locked && !state.exited.contains(spec.keyId) { return false }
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
        for panel in level.panels where state.exits < panel.counter {
            panelSet.formUnion(panel.cells)
        }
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
    var genSpawned: [Int] = []
    var moves: Int = 0

    init() {}

    init(level: LevelSpec) {
        for b in level.blocks { positions[b.id] = Cell(x: b.x, y: b.y) }
        genSpawned = level.generators.map { $0.queue.isEmpty ? 0 : 1 }
        for gen in level.generators {
            for id in gen.queue.dropFirst() { positions[id] = nil }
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
        let closedBefore = level.panels.filter { exits < $0.counter }.count
        positions[id] = nil
        exited.insert(id)
        exits += 1
        moves += 1
        if level.panels.filter({ exits < $0.counter }).count < closedBefore {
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
        if genSpawned.count != level.generators.count {
            genSpawned = level.generators.map { $0.queue.isEmpty ? 0 : 1 }
        }
        var spawned: Int? = nil
        for gi in level.generators.indices {
            let gen = level.generators[gi]
            guard genSpawned[gi] < gen.queue.count else { continue }
            let nextId = gen.queue[genSpawned[gi]]
            guard let block = level.block(nextId) else { continue }
            let entry = Cell(x: gen.entryX, y: gen.entryY)
            if Rules.canPlace(block: block, at: entry, level: level, state: self) {
                positions[nextId] = entry
                genSpawned[gi] += 1
                spawned = nextId
            }
        }
        return spawned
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
        for block in level.blocks.reversed() {
            if block.kind == .panel, block.panelIndex >= 0,
               block.panelIndex < level.panels.count,
               exits < level.panels[block.panelIndex].counter { return false }
            if block.kind == .locked && present[block.keyId] != nil { return false }
            if block.kind == .dynamite && exits >= block.dynamiteCounter { return false }
            var blocked = Set(level.voidCells)
            for other in present.values where other.id != block.id && other.kind != .generator {
                for c in other.homeCells { blocked.insert(c) }
            }
            for (pi, panel) in level.panels.enumerated() where exits < panel.counter {
                if block.kind == .panel && block.panelIndex == pi { continue }
                blocked.formUnion(panel.cells)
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
                if b.kind == .panel, b.panelIndex >= 0, b.panelIndex < level.panels.count,
                   level.panels[b.panelIndex].counter > exitsAvailable { continue }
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

        // Cheap guaranteed-progress path: any movable block with a clear
        // single-block path to its door. In a certificate-solvable state
        // at least one block always has such a path, so the hint never
        // comes back empty on a fresh board, even when dense.
        var bestPath: (block: BlockSpec, path: [Cell])? = nil
        for b in level.blocks where Rules.isMovable(block: b, level: level, state: state) {
            guard let pos = state.positions[b.id] else { continue }
            if let path = Rules.pathToExit(block: b, from: pos, level: level, state: state),
               path.count > 1 {
                if bestPath == nil || path.count < (bestPath?.path.count ?? Int.max) {
                    bestPath = (b, path)
                }
            }
        }
        if let found = bestPath, let pos = state.positions[found.block.id] {
            let next = found.path[1]
            let dx = next.x - pos.x
            let dy = next.y - pos.y
            if dx != 0 || dy != 0 {
                return .move(HintMove(blockId: found.block.id, dx: dx, dy: dy, isExit: false))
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
            k.append(contentsOf: s.genSpawned)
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
