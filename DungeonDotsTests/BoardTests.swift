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
