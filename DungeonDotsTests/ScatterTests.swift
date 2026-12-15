//  ScatterTests.swift
//  The "less grouped starting board" rule (dd-rks): later rooms open with fewer neighbouring matches.

import XCTest
@testable import DungeonDots

final class ScatterTests: XCTestCase {
    /// How many neighbouring pairs of the same colour a board has (each pair counted once).
    private func pairCount(_ b: Board) -> Int {
        var count = 0
        for c in 0..<b.n { for r in 0..<b.n {
            if c < b.n - 1, b.grid[c][r].type == b.grid[c + 1][r].type { count += 1 }
            if r < b.n - 1, b.grid[c][r].type == b.grid[c][r + 1].type { count += 1 }
        } }
        return count
    }

    private func averagePairs(room: Int, boards: Int = 300) -> Double {
        let colors = RoomLayout.colours(forRoom: room)
        let total = (0..<boards).reduce(0) { sum, _ in
            sum + pairCount(Board(n: 6, colors: colors, maxRocks: 8, scatter: Board.scatter(forRoom: room)))
        }
        return Double(total) / Double(boards)
    }

    func testEarlyRoomsAreUnchanged() {
        for room in 1...5 { XCTAssertEqual(Board.scatter(forRoom: room), 0, "room \(room) stays plain random") }
    }

    func testScatterRisesThenLevelsOff() {
        var last = 0.0
        for room in 6...30 {
            let s = Board.scatter(forRoom: room)
            XCTAssertGreaterThanOrEqual(s, last)
            XCTAssertLessThanOrEqual(s, 0.75)
            XCTAssertGreaterThan(s, 0)
            last = s
        }
    }

    func testLaterBoardsHaveFewerNeighbouringMatches() {
        // room 5 and room 12 both have 5 colours, so any difference is down to the spreading
        XCTAssertLessThan(averagePairs(room: 12), averagePairs(room: 5) * 0.6)
    }

    func testScatteredBoardsAlwaysHaveAMove() {
        for _ in 0..<500 {
            let b = Board(n: 6, colors: 5, maxRocks: 8, scatter: 0.75)
            XCTAssertNotNil(b.findPair())
        }
    }

    /// Discard the opening moves so we're measuring the refill rule itself.
    func testRefillsStayLessClumped() {
        let means = [5, 12].map { room -> Double in
            var total = 0
            for _ in 0..<160 {
                let board = Board(n: 6, colors: 5, maxRocks: 8, scatter: Board.scatter(forRoom: room))
                for move in 0..<60 {
                    guard let pair = board.findPair() else { XCTFail("No move"); return 0 }
                    _ = board.clear(pair)
                    if move >= 20 { total += pairCount(board) }
                }
            }
            return Double(total) / 6400
        }
        print("Mean neighbouring pairs in rooms 5 and 12:", means)
        XCTAssertLessThan(means[1], means[0] * 0.94)
    }
}
