//  BoardTests.swift
//  Unit tests for the pure game rules in Board.swift (no SpriteKit, no screen needed).
//  Run with `mise run test`.

import XCTest
@testable import DungeonDots

final class BoardTests: XCTestCase {
    let n = 6

    /// A board where no two neighbours match (colour = (col + row) % 3), so tests start from a known layout.
    /// ensureMove() in init may re-roll it, so we overwrite the tiles afterwards.
    func makeBoard(maxRocks: Int = 8) -> Board {
        let b = Board(n: n, colors: 3, maxRocks: maxRocks)
        for c in 0..<n { for r in 0..<n { b.grid[c][r].type = (c + r) % 3; b.grid[c][r].rock = false } }
        return b
    }

    func testSquareClearsWholeColour() {
        let b = makeBoard()
        let all = b.cells(ofType: 0)
        XCTAssertEqual(all.count, n * n / 3, "a 3-colour diagonal pattern has 12 of each colour")
        XCTAssertTrue(all.allSatisfy { b[$0].type == 0 && !b[$0].rock })

        let result = b.clear(all)
        XCTAssertEqual(result.removed.count, all.count)
        XCTAssertEqual(result.cracked, 0)
        // every removed tile is gone from the grid
        let ids = Set(b.grid.joined().map { $0.id })
        for gone in result.removed { XCTAssertFalse(ids.contains(gone.tile.id)) }
    }

    func testSquareSkipsRubble() {
        let b = makeBoard()
        let rocked = b.cells(ofType: 1)[0]
        b[rocked].rock = true
        XCTAssertFalse(b.cells(ofType: 1).contains(rocked))
    }

    func testRubbleNextToClearCracks() {
        let b = makeBoard()
        b[Cell(c: 2, r: 1)].rock = true      // touches (1,1)
        b[Cell(c: 5, r: 5)].rock = true      // far away
        let farTile = b[Cell(c: 5, r: 5)]

        let result = b.clear([Cell(c: 1, r: 1), Cell(c: 1, r: 2)])
        XCTAssertEqual(result.cracked, 1)
        XCTAssertEqual(result.removed.count, 3)
        XCTAssertTrue(result.removed.last!.tile.rock, "cracked rubble flies after the chain")
        XCTAssertTrue(b.grid.joined().contains { $0 === farTile }, "distant rubble is untouched")
    }

    func testDiagonalRubbleDoesNotCrack() {
        let b = makeBoard()
        b[Cell(c: 2, r: 2)].rock = true      // diagonal to (1,1)
        XCTAssertEqual(b.clear([Cell(c: 1, r: 1)]).cracked, 0)
    }

    func testRepeatedCellIsClearedOnce() {
        // a square visits its first cell twice
        let b = makeBoard()
        let chain = [Cell(c: 0, r: 0), Cell(c: 1, r: 0), Cell(c: 1, r: 1), Cell(c: 0, r: 1), Cell(c: 0, r: 0)]
        XCTAssertEqual(b.clear(chain).removed.count, 4)
    }

    func testGravityRefillsEveryColumn() {
        let b = makeBoard()
        let survivor = b[Cell(c: 3, r: 5)]          // bottom of column 3, never cleared
        let above = b[Cell(c: 3, r: 4)]
        let chain = (0..<3).map { Cell(c: 3, r: $0) } // top three of column 3
        let result = b.clear(chain)

        for c in 0..<n { XCTAssertEqual(b.grid[c].count, n, "column \(c) is full again") }
        XCTAssertEqual(result.spawned.count, result.removed.count)
        XCTAssertEqual(result.spawned.filter { $0.cell.c == 3 }.count, 3)
        XCTAssertTrue(b.grid[3][5] === survivor, "bottom survivor stays at the bottom")
        XCTAssertTrue(b.grid[3][4] === above, "survivors keep their order")
        XCTAssertTrue(result.spawned.allSatisfy { $0.offset < 0 }, "new tiles start above the board")
        XCTAssertEqual(Set(b.grid.joined().map { $0.id }).count, n * n, "no tile appears twice")
    }

    func testEnsureMoveFixesAStuckBoard() {
        let b = makeBoard()
        XCTAssertNil(b.findPair(), "the diagonal pattern has no matching neighbours")
        XCTAssertTrue(b.ensureMove())
        XCTAssertNotNil(b.findPair())
    }

    func testEnsureMoveAlwaysLeavesAPairAfterClears() {
        for _ in 0..<200 {
            let b = Board(n: n, colors: Int.random(in: 2...5), maxRocks: 8)
            XCTAssertNotNil(b.findPair(), "a fresh board always has a move")
            for _ in 0..<5 {
                guard let pair = b.findPair() else { return XCTFail() }
                _ = b.clear(pair)
                XCTAssertNotNil(b.findPair(), "never stuck after a clear")
            }
        }
    }

    func testRubbleNeverExceedsMaxRocks() {
        let b = Board(n: n, colors: 4, maxRocks: 8)
        for _ in 0..<20 {
            b.addRubble(count: 2)
            XCTAssertLessThanOrEqual(b.rockCount, 8)
            XCTAssertNotNil(b.findPair(), "rubble never leaves him stuck")
        }
        XCTAssertEqual(b.rockCount, 8, "it fills up to the cap and stops")
    }

    func testRubbleAvoidsTheChainBeingDragged() {
        let b = makeBoard()
        let chain = (0..<n).flatMap { c in (0..<n - 2).map { Cell(c: c, r: $0) } }   // everything but 2 rows
        let rocked = b.addRubble(count: 2, avoiding: chain)
        XCTAssertEqual(rocked.count, 2)
        XCTAssertTrue(rocked.allSatisfy { !chain.contains($0) })
    }
}

// MARK: - Bomb power-up

final class BombTests: XCTestCase {
    let n = 6

    /// Same no-matching-neighbours layout as BoardTests: colour = (col + row) % 3
    func makeBoard() -> Board {
        let b = Board(n: n, colors: 3, maxRocks: 8)
        for c in 0..<n { for r in 0..<n { b.grid[c][r].type = (c + r) % 3; b.grid[c][r].rock = false; b.grid[c][r].bomb = false } }
        return b
    }

    func testOnlyLongChainsEarnABomb() {
        let b = makeBoard()
        XCTAssertFalse(b.earnsBomb(chainLength: 5, needed: 6))
        XCTAssertTrue(b.earnsBomb(chainLength: 6, needed: 6))
    }

    func testBombIsLeftWhereTheChainEndedAndFalls() {
        let b = makeBoard()
        let last = Cell(c: 2, r: 3)
        let tile = b[last]
        let chain = [Cell(c: 2, r: 0), Cell(c: 2, r: 1), Cell(c: 2, r: 2), last]
        let result = b.clear(chain, bombAt: last)

        XCTAssertTrue(result.newBomb === tile)
        XCTAssertTrue(tile.bomb)
        XCTAssertEqual(result.removed.count, 3, "the bomb's own cell is not cleared")
        // it kept its place in the column order: 3 new tiles on top, the bomb in row 3, survivors below
        XCTAssertTrue(b.grid[2][3] === tile, "cleared cells above it refill; it stays above the survivors")
        XCTAssertEqual(b.bombCount, 1)
    }

    func testBombsCannotBeChainedOrMatched() {
        let b = makeBoard()
        // make two neighbours the same colour, but one is a bomb
        // (5,5) is colour 1; give its neighbour (5,4) the same colour but make that one a bomb
        b[Cell(c: 5, r: 4)].type = 1; b[Cell(c: 5, r: 4)].bomb = true
        XCTAssertFalse(b.cells(ofType: 1).contains(Cell(c: 5, r: 4)))
        XCTAssertNil(b.findPair(), "a bomb never makes a pair")
    }

    func testDetonateClearsThe3x3() {
        let b = makeBoard()
        let centre = Cell(c: 3, r: 3)
        b[centre].bomb = true
        let result = b.detonate(at: centre)
        XCTAssertEqual(result.removed.count, 9)
        XCTAssertEqual(result.spawned.count, 9)
        for c in 0..<n { XCTAssertEqual(b.grid[c].count, n) }
    }

    func testDetonateAtCornerAndEdgeStaysOnTheBoard() {
        let b = makeBoard()
        XCTAssertEqual(b.detonate(at: Cell(c: 0, r: 0)).removed.count, 4)
        XCTAssertEqual(b.detonate(at: Cell(c: 3, r: 5)).removed.count, 6)
    }

    func testBlastCracksRubbleAndOtherBombsJustClear() {
        let b = makeBoard()
        let centre = Cell(c: 2, r: 2)
        b[centre].bomb = true
        b[Cell(c: 3, r: 2)].rock = true
        b[Cell(c: 1, r: 1)].bomb = true
        let result = b.detonate(at: centre)
        XCTAssertEqual(result.cracked, 1)
        XCTAssertEqual(b.bombCount, 0, "the other bomb in the blast cleared too; no chain reaction")
    }

    func testBombsAreNeverRerolledOrTurnedToRubble() {
        let b = makeBoard()
        b[Cell(c: 0, r: 0)].bomb = true
        let ids = b.grid.joined().filter { $0.bomb }.map { $0.id }
        for _ in 0..<10 { b.addRubble(count: 2); b.ensureMove() }
        XCTAssertEqual(b.grid.joined().filter { $0.bomb }.map { $0.id }, ids)
        XCTAssertFalse(b.grid.joined().contains { $0.bomb && $0.rock })
    }
}

// MARK: - Key power-up

final class KeyTests: XCTestCase {
    let n = 6

    func makeBoard(keyChance: Double = 0) -> Board {
        let b = Board(n: n, colors: 3, maxRocks: 8, keyChance: keyChance)
        for c in 0..<n { for r in 0..<n { b.grid[c][r].type = (c + r) % 3; b.grid[c][r].rock = false; b.grid[c][r].bomb = false; b.grid[c][r].key = false } }
        return b
    }

    func testKeysNeverAppearWhenChanceIsZero() {
        let b = makeBoard()
        for _ in 0..<50 { if let pair = b.findPair() { _ = b.clear(pair) } }
        XCTAssertEqual(b.keyCount, 0)
    }

    func testAtMostOneKeyAtATimeAndNeverStraightToTheBottom() {
        let b = makeBoard(keyChance: 1)
        for _ in 0..<60 {
            guard let pair = b.findPair() else { break }
            let result = b.clear(pair)
            XCTAssertLessThanOrEqual(b.keyCount, 1)
            for s in result.spawned where s.tile.key { XCTAssertLessThan(s.cell.r, n - 1) }
            _ = b.collectKeys()
        }
    }

    func testKeysAreNeverMatchedChainedOrTurnedToRubble() {
        let b = makeBoard()
        // (5,5) is colour 1; make its neighbour (5,4) a key of the same colour
        b[Cell(c: 5, r: 4)].type = 1; b[Cell(c: 5, r: 4)].key = true
        XCTAssertNil(b.findPair())
        XCTAssertFalse(b.cells(ofType: 1).contains(Cell(c: 5, r: 4)))
        for _ in 0..<10 { b.addRubble(count: 2) }
        XCTAssertTrue(b[Cell(c: 5, r: 4)].key && !b[Cell(c: 5, r: 4)].rock)
    }

    func testCollectKeysOnlyFiresOnTheBottomRow() {
        let b = makeBoard()
        XCTAssertNil(b.collectKeys())
        b[Cell(c: 2, r: 3)].key = true
        XCTAssertNil(b.collectKeys(), "a key still in mid-air does nothing")

        let tile = b[Cell(c: 4, r: 5)]
        tile.key = true
        let result = b.collectKeys()
        XCTAssertEqual(result?.removed.count, 1)
        XCTAssertTrue(result?.removed.first?.tile === tile)
        XCTAssertEqual(result?.spawned.count, 1, "the column refills")
        XCTAssertEqual(b.keyCount, 1, "only the mid-air key is left")
    }

    func testBombBlastLeavesKeysAlone() {
        let b = makeBoard()
        let key = b[Cell(c: 3, r: 3)]
        key.key = true
        b[Cell(c: 2, r: 2)].bomb = true
        let result = b.detonate(at: Cell(c: 2, r: 2))
        XCTAssertEqual(result.removed.count, 8, "3x3 minus the key")
        XCTAssertTrue(b.grid.joined().contains { $0 === key }, "the key survives and falls with its column")
    }
}

// MARK: - Slime boss goo

final class GooTests: XCTestCase {
    let n = 6

    /// Same no-matching-neighbours layout as the other tests: colour = (col + row) % 3
    func makeBoard() -> Board {
        let b = Board(n: n, colors: 3, maxRocks: 8)
        for c in 0..<n { for r in 0..<n { b.grid[c][r].type = (c + r) % 3; b.grid[c][r].rock = false; b.grid[c][r].bomb = false; b.grid[c][r].key = false; b.grid[c][r].goo = false } }
        return b
    }

    func testGooIsCappedAndAvoidsTheChainBeingDragged() {
        let b = makeBoard()
        let avoid = [Cell(c: 0, r: 0), Cell(c: 1, r: 0)]
        for _ in 0..<10 {
            let covered = b.addGoo(count: 2, avoiding: avoid)
            XCTAssertTrue(covered.allSatisfy { !avoid.contains($0) })
            XCTAssertLessThanOrEqual(b.gooCount, b.maxGoo)
        }
        XCTAssertEqual(b.gooCount, b.maxGoo, "it fills up to the cap and stops")
        XCTAssertNotNil(b.findPair(), "goo never leaves him stuck")
    }

    func testGooCoveredTreasuresCannotBeChainedOrMatched() {
        let b = makeBoard()
        // (5,5) is colour 1; its neighbour (5,4) gets the same colour but is covered in goo
        b[Cell(c: 5, r: 4)].type = 1; b[Cell(c: 5, r: 4)].goo = true
        XCTAssertNil(b.findPair(), "a goo-covered treasure never makes a pair")
        XCTAssertFalse(b.cells(ofType: 1).contains(Cell(c: 5, r: 4)))
        XCTAssertFalse(b[Cell(c: 5, r: 4)].plain)
    }

    func testGooKeepsItsColourWhenTheBoardIsReRolled() {
        let b = makeBoard()
        let covered = b[Cell(c: 2, r: 2)]
        covered.goo = true
        let colour = covered.type
        b.ensureMove()          // the layout has no pair, so every plain treasure gets re-rolled
        XCTAssertEqual(covered.type, colour)
    }

    func testClearingNextToGooWipesItOffAndTheTreasureStays() {
        let b = makeBoard()
        let covered = b[Cell(c: 3, r: 3)]
        covered.goo = true
        let result = b.clear([Cell(c: 2, r: 3), Cell(c: 1, r: 3)])      // (2,3) touches (3,3)
        XCTAssertEqual(result.cleaned.count, 1)
        XCTAssertTrue(result.cleaned.first === covered)
        XCTAssertFalse(covered.goo)
        XCTAssertTrue(b.grid.joined().contains { $0 === covered }, "the treasure is not removed, only the goo")
    }

    func testDistantAndDiagonalGooIsLeftAlone() {
        let b = makeBoard()
        let diagonal = b[Cell(c: 2, r: 2)]; diagonal.goo = true      // diagonal to (1,1)
        let far = b[Cell(c: 5, r: 5)]; far.goo = true
        _ = b.clear([Cell(c: 1, r: 1)])
        XCTAssertTrue(diagonal.goo)
        XCTAssertTrue(far.goo)
    }

    func testBombBlastClearsGooCoveredTreasuresLikeAnyOther() {
        let b = makeBoard()
        let covered = b[Cell(c: 3, r: 3)]
        covered.goo = true
        b[Cell(c: 2, r: 2)].bomb = true
        let result = b.detonate(at: Cell(c: 2, r: 2))
        XCTAssertEqual(result.removed.count, 9)
        XCTAssertFalse(b.grid.joined().contains { $0 === covered })
    }

    func testGooNeverCoversRubbleBombsOrKeys() {
        let b = makeBoard()
        b[Cell(c: 0, r: 0)].rock = true
        b[Cell(c: 1, r: 0)].bomb = true
        b[Cell(c: 2, r: 0)].key = true
        for _ in 0..<10 { b.addGoo(count: 2) }
        XCTAssertFalse(b[Cell(c: 0, r: 0)].goo || b[Cell(c: 1, r: 0)].goo || b[Cell(c: 2, r: 0)].goo)
    }
}

// MARK: - Bat swap and ghost hiding

final class BossAttackTests: XCTestCase {
    let n = 6

    func makeBoard() -> Board {
        let b = Board(n: n, colors: 3, maxRocks: 8)
        for c in 0..<n { for r in 0..<n {
            let t = b.grid[c][r]
            t.type = (c + r) % 3; t.rock = false; t.bomb = false; t.key = false; t.goo = false; t.ghosted = false
        } }
        return b
    }

    func testSwapTradesTwoColoursAndKeepsEverythingElse() {
        let b = makeBoard()
        let before = b.grid.joined().map { $0.type }
        guard let (a, c) = b.swapTwo() else { return XCTFail("a swap was possible") }
        XCTAssertNotEqual(a, c)
        // ensureMove may re-roll afterwards, so check the swap on a fresh pair of tiles instead of every cell
        XCTAssertEqual(b.grid.joined().count, before.count)
        XCTAssertNotNil(b.findPair(), "swapping never leaves him stuck")
    }

    func testSwapExchangesTheTwoTypes() {
        // 2 colours only, and a layout that already has pairs, so ensureMove never re-rolls
        let b = Board(n: 6, colors: 2, maxRocks: 8)
        for c in 0..<6 { for r in 0..<6 { b.grid[c][r].type = c < 3 ? 0 : 1 } }
        let types = b.grid.joined().map { $0.type }
        let (x, y) = b.swapTwo()!
        XCTAssertEqual(b[x].type, 1 - types[x.c * 6 + x.r])
        XCTAssertEqual(b[y].type, 1 - types[y.c * 6 + y.r])
        XCTAssertNotEqual(b[x].type, b[y].type)
    }

    func testSwapLeavesSpecialTilesAndTheChainAlone() {
        let b = makeBoard()
        b[Cell(c: 0, r: 0)].rock = true; b[Cell(c: 1, r: 0)].bomb = true
        b[Cell(c: 2, r: 0)].key = true; b[Cell(c: 3, r: 0)].goo = true
        let avoid = [Cell(c: 4, r: 0), Cell(c: 5, r: 0)]
        let special = [Cell(c: 0, r: 0), Cell(c: 1, r: 0), Cell(c: 2, r: 0), Cell(c: 3, r: 0)] + avoid
        for _ in 0..<30 {
            let (a, c) = b.swapTwo(avoiding: avoid)!
            XCTAssertFalse(special.contains(a) || special.contains(c))
        }
    }

    func testSwapDoesNothingWhenEverythingIsOneColour() {
        let b = Board(n: 6, colors: 1, maxRocks: 8)
        XCTAssertNil(b.swapTwo())
    }

    func testGhostHidesTilesButTheyStayChainable() {
        let b = makeBoard()
        let hidden = b.ghostify(count: 2)
        XCTAssertEqual(hidden.count, 2)
        for cell in hidden {
            XCTAssertTrue(b[cell].ghosted)
            XCTAssertTrue(b[cell].plain, "still an ordinary treasure")
        }
    }

    func testGhostSkipsSpecialsAndTheChain() {
        let b = makeBoard()
        b[Cell(c: 0, r: 0)].rock = true; b[Cell(c: 1, r: 0)].bomb = true; b[Cell(c: 2, r: 0)].goo = true
        let avoid = [Cell(c: 5, r: 5)]
        for _ in 0..<30 {
            for cell in b.ghostify(count: 2, avoiding: avoid) {
                XCTAssertFalse([Cell(c: 0, r: 0), Cell(c: 1, r: 0), Cell(c: 2, r: 0)].contains(cell) || avoid.contains(cell))
            }
            b.revealGhosts()
        }
    }

    func testRevealBringsEveryHiddenTileBack() {
        let b = makeBoard()
        b.ghostify(count: 2)
        XCTAssertEqual(b.grid.joined().filter { $0.ghosted }.count, 2)
        XCTAssertEqual(b.revealGhosts().count, 2)
        XCTAssertEqual(b.grid.joined().filter { $0.ghosted }.count, 0)
        XCTAssertTrue(b.revealGhosts().isEmpty)
    }
}

// MARK: - Boss line-up

final class BossLineupTests: XCTestCase {
    func bossName(_ room: Int) -> String { MonsterSpec.forRoom(room, bossEvery: 4).name }

    func testClassicBossesAreTheOnesWithTheMatchingAttack() {
        let classic = [4, 12, 20, 28].map { MonsterSpec.forRoom($0, bossEvery: 4) }
        XCTAssertEqual(classic.map { $0.name }, ["King Gloop", "King Batty", "King Rocky", "King Boo"])
        XCTAssertEqual(classic.map { $0.attack }, [.goo, .swap, .stomp, .ghost])
        XCTAssertTrue(classic.allSatisfy { $0.boss })
    }

    func testLightBossesAreTheOtherMonsters() {
        XCTAssertEqual([8, 16, 24, 32].map(bossName), ["King Cyclops", "King Dragon Pup", "King Cyclops", "King Dragon Pup"])
        for room in [8, 16, 24] { XCTAssertTrue(FlowPuzzle.isLightBoss(room: room, bossEvery: 4)) }
    }

    func testTheCycleRepeats() {
        XCTAssertEqual(bossName(36), "King Gloop", "the 5th classic boss starts the cycle again")
        XCTAssertEqual(bossName(44), "King Batty")
    }

    func testEveryBossRoomGetsABossAndNormalRoomsDont() {
        for room in 1...60 {
            XCTAssertEqual(MonsterSpec.forRoom(room, bossEvery: 4).boss, room % 4 == 0, "room \(room)")
        }
    }

    func testBossIndexNeverLeavesTheMonsterList() {
        for room in stride(from: 4, through: 400, by: 4) {
            XCTAssertTrue(MonsterSpec.all.indices.contains(MonsterSpec.bossIndex(room: room, bossEvery: 4)))
        }
    }
}
