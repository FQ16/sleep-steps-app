import XCTest

final class GameEngineTests: XCTestCase {

    // MARK: Level generation & solvability

    func testAllLevelsGenerateAndAreSolverVerified() {
        for n in 1...GameConstants.totalLevels {
            let level = LevelGenerator.generate(n)
            XCTAssertEqual(level.number, n)
            XCTAssertGreaterThanOrEqual(level.blocks.count, 3, "level \(n) too empty")
            XCTAssertTrue(Certificate.verify(level), "level \(n) not solvable by certificate solver")
            // Every color used has at least one door.
            for block in level.blocks {
                XCTAssertTrue(level.doors.contains { $0.color == block.color },
                              "level \(n) block \(block.id) has no door")
            }
            // No overlapping blocks at start (generator queue blocks share the entry).
            var occupied: [Cell: Int] = [:]
            for block in level.blocks where block.kind != .generator {
                for cell in block.homeCells {
                    XCTAssertNil(occupied[cell], "level \(n) overlap at \(cell)")
                    occupied[cell] = block.id
                    XCTAssertTrue(cell.x >= 0 && cell.y >= 0 && cell.x < level.width && cell.y < level.height,
                                  "level \(n) block out of bounds")
                    XCTAssertFalse(level.voidCells.contains(cell), "level \(n) block on void")
                }
            }
        }
    }

    func testGenerationIsDeterministic() {
        XCTAssertEqual(LevelGenerator.generate(119), LevelGenerator.generate(119))
        XCTAssertEqual(LevelGenerator.generate(7), LevelGenerator.generate(7))
    }

    func testDifficultyRampsUpInTrend() {
        var scores: [Double] = []
        for n in 1...GameConstants.totalLevels {
            scores.append(LevelGenerator.difficulty(LevelGenerator.generate(n)))
        }
        // 10-level moving averages must strictly increase: every stretch of
        // the game is measurably harder than the one before.
        var averages: [Double] = []
        for start in stride(from: 0, to: GameConstants.totalLevels, by: 10) {
            let slice = scores[start..<(start + 10)]
            averages.append(slice.reduce(0, +) / 10)
        }
        for i in 1..<averages.count {
            XCTAssertGreaterThan(averages[i], averages[i - 1],
                                 "difficulty average must rise (bucket \(i))")
        }
        // Timer pressure (seconds per block) tightens over the game.
        XCTAssertLessThan(GameConstants.params(for: 240).secondsPerBlock,
                          GameConstants.params(for: 1).secondsPerBlock)
        XCTAssertGreaterThan(GameConstants.params(for: 240).blockCount,
                             GameConstants.params(for: 1).blockCount)
    }

    func testHardAndSuperHardLabels() {
        XCTAssertEqual(GameConstants.params(for: 5).label, .hard)
        XCTAssertEqual(GameConstants.params(for: 10).label, .superHard)
        XCTAssertEqual(GameConstants.params(for: 119).label, .normal)
        XCTAssertEqual(GameConstants.params(for: 120).label, .superHard)
    }

    func testObstaclesAppearAfterIntroduction() {
        var sawIce = false, sawPanel = false, sawGenerator = false
        var sawDynamite = false, sawLock = false, sawOneWay = false
        for n in 1...GameConstants.totalLevels {
            let level = LevelGenerator.generate(n)
            if level.doors.contains(where: { $0.ice > 0 }) { sawIce = true }
            if !level.panels.isEmpty { sawPanel = true }
            if !level.generators.isEmpty { sawGenerator = true }
            if level.blocks.contains(where: { $0.kind == .dynamite }) { sawDynamite = true }
            if level.blocks.contains(where: { $0.kind == .locked }) { sawLock = true }
            if !level.oneWays.isEmpty { sawOneWay = true }
        }
        XCTAssertTrue(sawIce && sawPanel && sawGenerator && sawDynamite && sawLock && sawOneWay)
    }

    // MARK: Hand-built board helpers

    private func makeLevel(blocks: [BlockSpec], doors: [DoorSpec],
                           panel: PanelSpec? = nil, generator: GeneratorSpec? = nil,
                           oneWays: [String: String] = [:]) -> LevelSpec {
        var adjusted = blocks
        for i in adjusted.indices {
            if adjusted[i].kind == .panel { adjusted[i].panelIndex = 0 }
            if adjusted[i].kind == .generator { adjusted[i].generatorIndex = 0 }
        }
        return LevelSpec(number: 1, width: 5, height: 6, blocks: adjusted, doors: doors,
                         panels: panel.map { [$0] } ?? [],
                         generators: generator.map { [$0] } ?? [],
                         voidCells: [], oneWays: oneWays,
                         timerSeconds: 120, label: .normal)
    }

    private var square: [Cell] { GameConstants.shapes[6] } // 2x2
    private var dominoH: [Cell] { GameConstants.shapes[0] }

    // MARK: Movement & collision

    func testSlideBlockedByOtherBlockAndWall() {
        let a = BlockSpec(id: 0, kind: .normal, shape: dominoH, color: 0, x: 0, y: 0)
        let b = BlockSpec(id: 1, kind: .normal, shape: dominoH, color: 1, x: 2, y: 0)
        let level = makeLevel(blocks: [a, b], doors: [
            DoorSpec(color: 0, edge: .left, start: 0, length: 2, ice: 0),
            DoorSpec(color: 1, edge: .right, start: 0, length: 2, ice: 0),
        ])
        var state = PlayState(level: level)
        XCTAssertFalse(state.moveBlock(id: 0, to: Cell(x: 1, y: 0), level: level),
                       "cannot slide into another block")
        XCTAssertTrue(state.moveBlock(id: 0, to: Cell(x: 0, y: 3), level: level))
        XCTAssertEqual(state.positions[0], Cell(x: 0, y: 3))
        XCTAssertFalse(state.moveBlock(id: 0, to: Cell(x: 4, y: 3), level: level),
                       "cannot slide through the wall")
        XCTAssertFalse(state.moveBlock(id: 0, to: Cell(x: 1, y: 4), level: level),
                       "diagonal moves are not allowed")
    }

    func testDoorColorMatching() {
        let red = BlockSpec(id: 0, kind: .normal, shape: square, color: 5, x: 0, y: 1)
        let level = makeLevel(blocks: [red], doors: [
            DoorSpec(color: 0, edge: .left, start: 1, length: 3, ice: 0),
            DoorSpec(color: 5, edge: .right, start: 1, length: 3, ice: 0),
        ])
        XCTAssertNil(Rules.exitDoor(block: red, at: Cell(x: 0, y: 1), level: level, exits: 0),
                     "wrong-color door must not let the block out")
        XCTAssertNotNil(Rules.exitDoor(block: red, at: Cell(x: 3, y: 1), level: level, exits: 0))
        XCTAssertNil(Rules.exitDoor(block: red, at: Cell(x: 3, y: 4), level: level, exits: 0),
                     "door span must cover the block")
    }

    func testTopEdgeDominoExitsThroughMatchingDoor() {
        // Screenshot scenario: domino at the top edge, door above it.
        let purple = BlockSpec(id: 0, kind: .normal, shape: dominoH, color: 1, x: 0, y: 0)
        let orange = BlockSpec(id: 1, kind: .normal, shape: dominoH, color: 0, x: 3, y: 0)
        let level = makeLevel(blocks: [purple, orange], doors: [
            DoorSpec(color: 1, edge: .top, start: 0, length: 3, ice: 0),
            DoorSpec(color: 0, edge: .top, start: 3, length: 2, ice: 0),
        ])
        XCTAssertEqual(Rules.exitDoor(block: purple, at: Cell(x: 0, y: 0),
                                      level: level, exits: 0)?.edge, .top)
        XCTAssertEqual(Rules.exitDoor(block: orange, at: Cell(x: 3, y: 0),
                                      level: level, exits: 0)?.edge, .top)
        XCTAssertNil(Rules.exitDoor(block: purple, at: Cell(x: 3, y: 0),
                                    level: level, exits: 0),
                     "purple must not exit through the orange door")
    }

    // MARK: Obstacle counters

    func testIceDoorOpensAfterExits() {
        let a = BlockSpec(id: 0, kind: .normal, shape: square, color: 0, x: 0, y: 0)
        let b = BlockSpec(id: 1, kind: .normal, shape: square, color: 1, x: 3, y: 0)
        let level = makeLevel(blocks: [a, b], doors: [
            DoorSpec(color: 0, edge: .left, start: 0, length: 3, ice: 1),
            DoorSpec(color: 1, edge: .right, start: 0, length: 3, ice: 0),
        ])
        var state = PlayState(level: level)
        XCTAssertNil(Rules.exitDoor(block: a, at: Cell(x: 0, y: 0), level: level, exits: state.exits))
        state.removeBlock(id: 1, level: level)
        XCTAssertNotNil(Rules.exitDoor(block: a, at: Cell(x: 0, y: 0), level: level, exits: state.exits))
    }

    func testPanelOpensAndRevealsBlocks() {
        let hidden = BlockSpec(id: 0, kind: .panel, shape: dominoH, color: 0, x: 0, y: 0)
        let outside = BlockSpec(id: 1, kind: .normal, shape: square, color: 1, x: 3, y: 3)
        let panel = PanelSpec(x: 0, y: 0, w: 3, h: 2, counter: 1)
        let level = makeLevel(blocks: [hidden, outside], doors: [
            DoorSpec(color: 0, edge: .left, start: 0, length: 2, ice: 0),
            DoorSpec(color: 1, edge: .right, start: 3, length: 3, ice: 0),
        ], panel: panel)
        var state = PlayState(level: level)
        XCTAssertFalse(Rules.isMovable(block: hidden, level: level, state: state))
        XCTAssertFalse(Rules.canPlace(block: outside, at: Cell(x: 1, y: 0), level: level, state: state),
                       "closed panel area is walled off")
        let events = state.removeBlock(id: 1, level: level)
        XCTAssertTrue(events.panelOpened)
        XCTAssertTrue(Rules.isMovable(block: hidden, level: level, state: state))
    }

    func testGeneratorSpawnsQueuedBlocks() {
        let first = BlockSpec(id: 0, kind: .generator, shape: dominoH, color: 0, x: 3, y: 2)
        let second = BlockSpec(id: 1, kind: .generator, shape: dominoH, color: 1, x: 3, y: 2)
        let level = makeLevel(blocks: [first, second], doors: [
            DoorSpec(color: 0, edge: .right, start: 2, length: 2, ice: 0),
            DoorSpec(color: 1, edge: .right, start: 2, length: 2, ice: 0),
        ], generator: GeneratorSpec(entryX: 3, entryY: 2, queue: [0, 1]))
        var state = PlayState(level: level)
        XCTAssertNotNil(state.positions[0])
        XCTAssertNil(state.positions[1], "second block waits in the machine")
        let events = state.removeBlock(id: 0, level: level)
        XCTAssertEqual(events.spawnedId, 1)
        XCTAssertEqual(state.positions[1], Cell(x: 3, y: 2))
        let winEvents = state.removeBlock(id: 1, level: level)
        XCTAssertTrue(winEvents.won)
    }

    func testLockedBlockNeedsKey() {
        var locked = BlockSpec(id: 0, kind: .locked, shape: square, color: 0, x: 0, y: 0)
        locked.keyId = 1
        let key = BlockSpec(id: 1, kind: .key, shape: dominoH, color: 1, x: 3, y: 4)
        let level = makeLevel(blocks: [locked, key], doors: [
            DoorSpec(color: 0, edge: .left, start: 0, length: 3, ice: 0),
            DoorSpec(color: 1, edge: .right, start: 4, length: 2, ice: 0),
        ])
        var state = PlayState(level: level)
        XCTAssertFalse(Rules.isMovable(block: locked, level: level, state: state))
        state.removeBlock(id: 1, level: level)
        XCTAssertTrue(Rules.isMovable(block: locked, level: level, state: state))
    }

    func testDynamiteExplodesWhenCounterRunsOut() {
        var dynamite = BlockSpec(id: 0, kind: .dynamite, shape: dominoH, color: 0, x: 0, y: 0)
        dynamite.dynamiteCounter = 2
        let a = BlockSpec(id: 1, kind: .normal, shape: dominoH, color: 1, x: 3, y: 0)
        let b = BlockSpec(id: 2, kind: .normal, shape: dominoH, color: 2, x: 3, y: 2)
        let level = makeLevel(blocks: [dynamite, a, b], doors: [
            DoorSpec(color: 0, edge: .left, start: 0, length: 2, ice: 0),
            DoorSpec(color: 1, edge: .right, start: 0, length: 2, ice: 0),
            DoorSpec(color: 2, edge: .right, start: 2, length: 2, ice: 0),
        ])
        var state = PlayState(level: level)
        XCTAssertFalse(state.removeBlock(id: 1, level: level).exploded)
        XCTAssertTrue(state.removeBlock(id: 2, level: level).exploded,
                      "second exit reaches the dynamite counter")
    }

    func testOneWayTileEntryDirection() {
        let a = BlockSpec(id: 0, kind: .normal, shape: dominoH, color: 0, x: 0, y: 2)
        let level = makeLevel(blocks: [a], doors: [
            DoorSpec(color: 0, edge: .left, start: 2, length: 2, ice: 0),
        ], oneWays: ["2,2": "1,0"])
        var state = PlayState(level: level)
        XCTAssertTrue(state.moveBlock(id: 0, to: Cell(x: 1, y: 2), level: level),
                      "entering with the arrow is allowed")
        XCTAssertTrue(state.moveBlock(id: 0, to: Cell(x: 3, y: 2), level: level))
        XCTAssertFalse(state.moveBlock(id: 0, to: Cell(x: 1, y: 2), level: level),
                       "entering against the arrow is blocked")
    }

    // MARK: Boosters (core removal semantics)

    func testBoosterRemovalCountsAsExit() {
        let a = BlockSpec(id: 0, kind: .normal, shape: square, color: 0, x: 0, y: 0)
        let b = BlockSpec(id: 1, kind: .normal, shape: square, color: 0, x: 3, y: 0)
        let level = makeLevel(blocks: [a, b], doors: [
            DoorSpec(color: 0, edge: .left, start: 0, length: 3, ice: 0),
        ])
        var state = PlayState(level: level)
        // Rocket removes one; UFO removes every block of the color.
        state.removeBlock(id: 0, level: level)
        XCTAssertEqual(state.exits, 1)
        let events = state.removeBlock(id: 1, level: level)
        XCTAssertTrue(events.won)
    }

    // MARK: Hint solver

    func testHintReturnsLegalMoveOnSampleLevels() {
        for n in [1, 5, 10, 30, 50, 80, 100, 119, 150, 200, 240] {
            let level = LevelGenerator.generate(n)
            let state = PlayState(level: level)
            let result = HintSolver.hint(level: level, state: state)
            switch result {
            case .move(let move):
                XCTAssertNotNil(state.positions[move.blockId], "level \(n) hint block must be present")
                if let block = level.block(move.blockId) {
                    XCTAssertTrue(Rules.isMovable(block: block, level: level, state: state),
                                  "level \(n) hint block must be movable")
                }
            case .unsolvable:
                XCTFail("level \(n) initial state must not be unsolvable")
            case .unknown:
                XCTFail("level \(n) hint solver should find a move")
            }
        }
    }

    func testFollowingHintsSolvesEarlyLevel() {
        let level = LevelGenerator.generate(3)
        var state = PlayState(level: level)
        var steps = 0
        while !state.isWon(level: level) && steps < 200 {
            steps += 1
            guard case .move(let move) = HintSolver.hint(level: level, state: state) else {
                XCTFail("hint failed at step \(steps)")
                return
            }
            guard let block = level.block(move.blockId), let pos = state.positions[move.blockId] else {
                XCTFail("hint block missing")
                return
            }
            if move.isExit {
                XCTAssertNotNil(Rules.exitDoor(block: block, at: pos, level: level, exits: state.exits),
                                "hint exit must be through a matching open door")
                let events = state.removeBlock(id: move.blockId, level: level)
                XCTAssertFalse(events.exploded)
            } else {
                let target = Cell(x: pos.x + move.dx, y: pos.y + move.dy)
                XCTAssertTrue(state.moveBlock(id: move.blockId, to: target, level: level),
                              "hint slide must be legal")
            }
        }
        XCTAssertTrue(state.isWon(level: level), "following free hints must solve the level")
    }

    func testHintDetectsIceDeadlockAsUnsolvable() {
        // Both doors frozen behind counters that can never be reached.
        let a = BlockSpec(id: 0, kind: .normal, shape: square, color: 0, x: 0, y: 0)
        let b = BlockSpec(id: 1, kind: .normal, shape: square, color: 1, x: 3, y: 0)
        let level = makeLevel(blocks: [a, b], doors: [
            DoorSpec(color: 0, edge: .left, start: 0, length: 3, ice: 5),
            DoorSpec(color: 1, edge: .right, start: 0, length: 3, ice: 5),
        ])
        let state = PlayState(level: level)
        XCTAssertTrue(HintSolver.isProvablyUnsolvable(level: level, state: state))
        XCTAssertEqual(HintSolver.hint(level: level, state: state), .unsolvable)
    }

    // MARK: Magnetic exit & release stays in place

    func testMagneticExitTriggersNearMatchingDoorOnly() {
        let purple = BlockSpec(id: 0, kind: .normal, shape: dominoH, color: 1, x: 0, y: 1)
        let level = makeLevel(blocks: [purple], doors: [
            DoorSpec(color: 1, edge: .top, start: 0, length: 3, ice: 0),
            DoorSpec(color: 0, edge: .left, start: 0, length: 3, ice: 0),
        ])
        // Within ~1 cell of the top exit origin, pulled toward the door.
        XCTAssertEqual(Rules.magneticExitDoor(block: purple, floatX: 0.2, floatY: 0.55,
                                              level: level, exits: 0)?.edge, .top)
        XCTAssertEqual(Rules.magneticExitDoor(block: purple, floatX: 0, floatY: -0.4,
                                              level: level, exits: 0)?.edge, .top)
        // Far inside the board: no attraction.
        XCTAssertNil(Rules.magneticExitDoor(block: purple, floatX: 0, floatY: 3,
                                             level: level, exits: 0))
        // Near the wrong-color (orange) left door: never sucked out there.
        let orangeDoorOnly = makeLevel(blocks: [purple], doors: [
            DoorSpec(color: 0, edge: .left, start: 0, length: 3, ice: 0),
        ])
        XCTAssertNil(Rules.magneticExitDoor(block: purple, floatX: -0.4, floatY: 0,
                                             level: orangeDoorOnly, exits: 0))
        // Frozen matching door does not attract until the ice melts.
        let frozen = makeLevel(blocks: [purple], doors: [
            DoorSpec(color: 1, edge: .top, start: 0, length: 3, ice: 3),
        ])
        XCTAssertNil(Rules.magneticExitDoor(block: purple, floatX: 0, floatY: -0.4,
                                             level: frozen, exits: 0))
        XCTAssertNotNil(Rules.magneticExitDoor(block: purple, floatX: 0, floatY: -0.4,
                                                level: frozen, exits: 3))
    }

    func testReleasedBlockStaysWhereDropped() {
        let a = BlockSpec(id: 0, kind: .normal, shape: dominoH, color: 0, x: 0, y: 0)
        let level = makeLevel(blocks: [a], doors: [
            DoorSpec(color: 0, edge: .left, start: 0, length: 2, ice: 0),
        ])
        var state = PlayState(level: level)
        let origin = state.positions[0]
        // Drag path: right two cells, then down three, release there.
        XCTAssertTrue(state.moveBlock(id: 0, to: Cell(x: 2, y: 0), level: level))
        XCTAssertTrue(state.moveBlock(id: 0, to: Cell(x: 2, y: 3), level: level))
        XCTAssertEqual(state.positions[0], Cell(x: 2, y: 3),
                       "block stays where dropped, never springs back")
        XCTAssertNotEqual(state.positions[0], origin)
    }

    func testBoardsAreDenseAndShapedLikeOriginal() {
        func occupancy(_ level: LevelSpec) -> Double {
            let cells = level.blocks.filter { $0.kind != .panel }
                .reduce(0) { $0 + $1.shape.count }
            let panelCells = level.panels.reduce(0) { $0 + $1.w * $1.h }
            let boardCells = level.width * level.height - level.voidCells.count
            return Double(cells + panelCells) / Double(max(1, boardCells))
        }
        var early = 0.0, late = 0.0
        for n in 1...20 { early += occupancy(LevelGenerator.generate(n)) }
        for n in 201...240 { late += occupancy(LevelGenerator.generate(n)) }
        XCTAssertGreaterThan(late / 40, early / 20,
                             "later boards must be denser than early boards")
        XCTAssertGreaterThan(late / 40, 0.45,
                             "late boards should look filled like the original")
        let level119 = LevelGenerator.generate(119)
        XCTAssertGreaterThanOrEqual(level119.panels.count, 2,
                                    "level 119 should have multiple covered panels")
        XCTAssertFalse(level119.voidCells.isEmpty,
                       "level 119 board should be shaped, not a plain rectangle")
    }

    // MARK: Save / load

    func testPlayStateCodableRoundTrip() throws {
        let level = LevelGenerator.generate(42)
        var state = PlayState(level: level)
        if let first = level.blocks.first(where: { state.positions[$0.id] != nil }) {
            state.removeBlock(id: first.id, level: level)
        }
        let data = try JSONEncoder().encode(state)
        let decoded = try JSONDecoder().decode(PlayState.self, from: data)
        XCTAssertEqual(decoded, state)
    }

    func testUndoSnapshotRestoresState() {
        let level = LevelGenerator.generate(9)
        var state = PlayState(level: level)
        let snapshot = state
        if let first = level.blocks.first(where: { state.positions[$0.id] != nil }) {
            state.removeBlock(id: first.id, level: level)
        }
        XCTAssertNotEqual(state, snapshot)
        state = snapshot
        XCTAssertEqual(state.exits, 0)
        XCTAssertEqual(state.positions.count, snapshot.positions.count)
    }
}
