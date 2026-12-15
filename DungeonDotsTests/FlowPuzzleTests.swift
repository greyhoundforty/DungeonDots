//  FlowPuzzleTests.swift
//  Unit tests for the light-puzzle rules in FlowPuzzle.swift (no SpriteKit, no screen needed).

import XCTest
@testable import DungeonDots

/// A small seedable random generator so "random" tests repeat exactly.
struct SplitMix64: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

final class FlowPuzzleTests: XCTestCase {
    func c(_ c: Int, _ r: Int) -> Cell { Cell(c: c, r: r) }

    /// 4x4. Pair 0 along the top row, pair 1 along row 2 (rows 1 and 3 are free for detours).
    func makePuzzle() -> FlowPuzzle {
        let p0 = FlowPair(color: 0, a: c(0, 0), b: c(3, 0))
        let p1 = FlowPair(color: 1, a: c(0, 2), b: c(3, 2))
        let s0 = (0..<4).map { c($0, 0) }, s1 = (0..<4).map { c($0, 2) }
        return FlowPuzzle(n: 4, pairs: [p0, p1], solution: [s0, s1])
    }

    func draw(_ p: inout FlowPuzzle, _ i: Int, _ cells: [Cell]) {
        p.begin(at: cells[0])
        for cell in cells.dropFirst() { p.extend(i, to: cell) }
    }

    func testConnectingAPair() {
        var p = makePuzzle()
        XCTAssertEqual(p.begin(at: c(0, 0)), 0)
        XCTAssertEqual(p.extend(0, to: c(1, 0)), .extended)
        XCTAssertEqual(p.extend(0, to: c(2, 0)), .extended)
        XCTAssertFalse(p.isConnected(0))
        XCTAssertEqual(p.extend(0, to: c(3, 0)), .completed)
        XCTAssertTrue(p.isConnected(0))
        XCTAssertEqual(p.connectedCount, 1)
        XCTAssertFalse(p.isSolved)
    }

    func testDrawingFromTheOtherLightWorks() {
        var p = makePuzzle()
        draw(&p, 0, [c(3, 0), c(2, 0), c(1, 0), c(0, 0)])
        XCTAssertTrue(p.isConnected(0))
    }

    func testNoDiagonalsAndNoJumps() {
        var p = makePuzzle()
        p.begin(at: c(0, 0))
        XCTAssertEqual(p.extend(0, to: c(1, 1)), .rejected)
        XCTAssertEqual(p.extend(0, to: c(2, 0)), .rejected)
        XCTAssertEqual(p.paths[0], [c(0, 0)])
    }

    func testOtherColoursLightIsOffLimits() {
        var p = makePuzzle()
        p.begin(at: c(0, 0))
        p.extend(0, to: c(0, 1))
        XCTAssertEqual(p.extend(0, to: c(0, 2)), .rejected)
        XCTAssertEqual(p.paths[0].last, c(0, 1))
    }

    func testCrossingCutsTheOtherPathBack() {
        var p = makePuzzle()
        draw(&p, 1, [c(0, 2), c(1, 2), c(2, 2)])
        draw(&p, 0, [c(0, 0), c(1, 0), c(1, 1), c(1, 2)])      // steps onto pair 1's path
        XCTAssertEqual(p.paths[1], [c(0, 2)], "pair 1 is cut back to just before the crossing")
        XCTAssertEqual(p.paths[0].last, c(1, 2))
    }

    func testGoingBackShrinksAndUturnTrims() {
        var p = makePuzzle()
        draw(&p, 0, [c(0, 0), c(1, 0), c(1, 1)])
        XCTAssertEqual(p.extend(0, to: c(1, 0)), .shrunk)
        XCTAssertEqual(p.paths[0], [c(0, 0), c(1, 0)])
        draw(&p, 0, [c(0, 0), c(1, 0), c(1, 1), c(0, 1)])
        XCTAssertEqual(p.extend(0, to: c(0, 0)), .shrunk, "touching your own trail trims back to it")
        XCTAssertEqual(p.paths[0], [c(0, 0)])
    }

    func testFinishedPathCannotGrowButCanBeTrimmedAndRestarted() {
        var p = makePuzzle()
        draw(&p, 0, (0..<4).map { c($0, 0) })
        XCTAssertEqual(p.extend(0, to: c(3, 1)), .rejected)
        XCTAssertEqual(p.begin(at: c(2, 0)), 0, "touching the middle trims back to it")
        XCTAssertEqual(p.paths[0], [c(0, 0), c(1, 0), c(2, 0)])
        XCTAssertFalse(p.isConnected(0))
        XCTAssertEqual(p.begin(at: c(0, 0)), 0, "tapping a light clears its path")
        XCTAssertEqual(p.paths[0], [c(0, 0)])
    }

    func testBeginOnEmptyCellDoesNothing() {
        var p = makePuzzle()
        XCTAssertNil(p.begin(at: c(2, 3)))
        XCTAssertNil(p.begin(at: c(9, 9)))
    }

    func testRewardIsClaimedOnceEvenIfReconnected() {
        var p = makePuzzle()
        XCTAssertEqual(p.claimNewlyConnected(), [])
        draw(&p, 0, (0..<4).map { c($0, 0) })
        XCTAssertEqual(p.claimNewlyConnected(), [0])
        XCTAssertEqual(p.claimNewlyConnected(), [])
        p.begin(at: c(0, 0))                                   // clear it...
        draw(&p, 0, (0..<4).map { c($0, 0) })                  // ...and connect again
        XCTAssertEqual(p.claimNewlyConnected(), [], "no second beam for the same pair")
    }

    func testHintPointsAtNextUnconnectedPair() {
        var p = makePuzzle()
        XCTAssertEqual(p.hint()?.pair, 0)
        draw(&p, 0, (0..<4).map { c($0, 0) })
        let h = p.hint()
        XCTAssertEqual(h?.pair, 1)
        XCTAssertEqual(h?.route.first, c(0, 2))
        draw(&p, 1, (0..<4).map { c($0, 2) })
        XCTAssertTrue(p.isSolved)
        XCTAssertNil(p.hint())
    }

    func testSplitAddsUpExactly() {
        for total in 1...80 {
            for parts in 1...5 {
                let s = FlowPuzzle.split(total, into: parts)
                XCTAssertEqual(s.count, parts)
                XCTAssertEqual(s.reduce(0, +), total)
                XCTAssertTrue(s.max()! - s.min()! <= 1, "shares are even")
            }
        }
    }

    func testPairsGrowWithTheRoom() {
        XCTAssertEqual([8, 16, 24, 32].map { FlowPuzzle.pairCount(forRoom: $0) }, [4, 5, 5, 5])
    }

    func testBossesAlternate() {
        let light = (1...40).filter { FlowPuzzle.isLightBoss(room: $0, bossEvery: 4) }
        XCTAssertEqual(light, [8, 16, 24, 32, 40])
    }

    func testSolverFindsRoutesAndSaysNoWhenBlocked() {
        let ok = FlowPuzzle.solve(n: 4, pairs: makePuzzle().pairs)
        XCTAssertNotNil(ok)
        // two diagonal pairs on a 2x2 grid: each route would have to pass through the other's light
        let swapped = [FlowPair(color: 0, a: c(0, 0), b: c(1, 1)), FlowPair(color: 1, a: c(1, 0), b: c(0, 1))]
        XCTAssertNil(FlowPuzzle.solve(n: 2, pairs: swapped))
    }

    /// Whatever sequence of drags happens, no cell is ever covered by two paths and no path ever
    /// runs over another colour's light.
    func testRandomDraggingNeverOverlaps() {
        var rng = SplitMix64(seed: 7)
        for seed in 0..<40 {
            var gen = SplitMix64(seed: UInt64(seed))
            var p = FlowPuzzle.generate(n: 5, pairs: 4, using: &gen)
            var drawing: Int?
            for _ in 0..<400 {
                let cell = Cell(c: Int.random(in: 0..<5, using: &rng), r: Int.random(in: 0..<5, using: &rng))
                if Int.random(in: 0..<8, using: &rng) == 0 || drawing == nil {
                    drawing = p.begin(at: cell)
                } else if let i = drawing {
                    p.extend(i, to: cell)
                }
                var seen = Set<Cell>()
                for (i, path) in p.paths.enumerated() {
                    for cell in path {
                        XCTAssertTrue(seen.insert(cell).inserted, "cell \(cell) is on two paths")
                        if let j = p.pairIndex(atLight: cell) { XCTAssertEqual(i, j, "path over another colour's light") }
                    }
                }
            }
        }
    }

    func testGeneratorAlwaysYieldsSolvableBoards() {
        for (n, k) in [(5, 3), (6, 3), (6, 4), (6, 5)] {
            for seed in 0..<150 {
                var rng = SplitMix64(seed: UInt64(seed))
                let p = FlowPuzzle.generate(n: n, pairs: k, using: &rng)
                XCTAssertEqual(p.pairs.count, k)
                XCTAssertEqual(Set(p.pairs.map { $0.color }).count, k, "every pair has its own colour")
                // the stored solution is a valid answer: right ends, one step at a time, no overlaps
                var used = Set<Cell>()
                for (i, route) in p.solution.enumerated() {
                    XCTAssertEqual(route.first, p.pairs[i].a)
                    XCTAssertEqual(route.last, p.pairs[i].b)
                    XCTAssertGreaterThan(route.count, 2, "endpoints are not next to each other")
                    for (a, b) in zip(route, route.dropFirst()) { XCTAssertEqual(abs(a.c - b.c) + abs(a.r - b.r), 1) }
                    for cell in route { XCTAssertTrue(used.insert(cell).inserted); XCTAssertTrue(p.contains(cell)) }
                }
                // replaying the solution through the real rules solves the puzzle
                var play = p
                for (i, route) in p.solution.enumerated() {
                    play.begin(at: route[0])
                    for cell in route.dropFirst() { play.extend(i, to: cell) }
                }
                XCTAssertTrue(play.isSolved)
                if seed < 25 { XCTAssertNotNil(FlowPuzzle.solve(n: n, pairs: p.pairs), "solver agrees (n=\(n) k=\(k) seed=\(seed))") }
            }
        }
    }

    // MARK: - Harder boards (dd-9m1)

    func testTiersGetTighterWithTheRoom() {
        let cover = [8, 16, 24].map { FlowPuzzle.tier(forRoom: $0).coverage }
        XCTAssertEqual(cover, cover.sorted())
        XCTAssertGreaterThan(cover[0], 0.5, "even the first light boss fills over half the board")
        XCTAssertLessThan(cover[2], 1, "never demands a perfect fill, so generation stays quick")
    }

    func testNaiveCheckSpotsAnEasyBoard() {
        // two straight rows: shortest routes never collide, so it is trivially beaten
        let easy = [FlowPair(color: 0, a: Cell(c: 0, r: 0), b: Cell(c: 3, r: 0)),
                    FlowPair(color: 1, a: Cell(c: 0, r: 2), b: Cell(c: 3, r: 2))]
        XCTAssertTrue(FlowPuzzle.isNaivelySolvable(n: 4, pairs: easy))
        // a light on the only straight way through: A's straight route is blocked, B's lights are walls
        let walled = [FlowPair(color: 0, a: Cell(c: 0, r: 1), b: Cell(c: 2, r: 1)),
                      FlowPair(color: 1, a: Cell(c: 1, r: 0), b: Cell(c: 1, r: 2))]
        XCTAssertNil(FlowPuzzle.solve(n: 3, pairs: walled), "a plus shape is genuinely unsolvable on a 3x3")
        XCTAssertFalse(FlowPuzzle.isNaivelySolvable(n: 3, pairs: walled), "and the naive check agrees nothing works")
    }

    func testHarderTiersAreSolvableAndTight() {
        for room in [8, 16, 24] {
            let tier = FlowPuzzle.tier(forRoom: room)
            let k = FlowPuzzle.pairCount(forRoom: room)
            for seed in 0..<60 {
                var rng = SplitMix64(seed: UInt64(seed))
                let p = FlowPuzzle.generate(n: FlowPuzzle.gridSize, pairs: k, tier: tier, using: &rng)
                XCTAssertGreaterThanOrEqual(p.coverage, tier.coverage, "room \(room) seed \(seed): no fall back to loose rows")
                // still solvable: the stored solution plays through the real rules
                var play = p
                for (i, route) in p.solution.enumerated() {
                    play.begin(at: route[0])
                    for cell in route.dropFirst() { play.extend(i, to: cell) }
                }
                XCTAssertTrue(play.isSolved)
                if seed < 10 { XCTAssertNotNil(FlowPuzzle.solve(n: p.n, pairs: p.pairs)) }
            }
        }
    }

    func testHarderTiersAreHarderThanTheOldGenerator() {
        // The old loose boards were (nearly) all beatable by drawing each shortest route in some order, and covered
        // under 60% of the grid with 4 pairs. The tougher tiers should beat that on both counts.
        func stats(_ tier: FlowPuzzle.Tier, pairs k: Int) -> (naive: Int, coverage: Double) {
            var naive = 0, cover = 0.0
            for seed in 0..<80 {
                var rng = SplitMix64(seed: UInt64(seed))
                let p = FlowPuzzle.generate(n: 6, pairs: k, tier: tier, using: &rng)
                if FlowPuzzle.isNaivelySolvable(n: p.n, pairs: p.pairs) { naive += 1 }
                cover += p.coverage
            }
            return (naive, cover / 80)
        }
        let old = stats(.easy, pairs: 4)
        let new = stats(FlowPuzzle.tier(forRoom: 16), pairs: 4)
        XCTAssertLessThan(new.naive, old.naive, "fewer boards a greedy player can just draw")
        XCTAssertGreaterThan(new.coverage, old.coverage + 0.15, "and a much tighter fill")
    }

    /// A cut path keeps its beam. Hints should help with the remaining lights.
    func testHintPrefersAnUnclaimedBeam() {
        var puzzle = makePuzzle()
        draw(&puzzle, 0, puzzle.solution[0])
        XCTAssertEqual(puzzle.claimNewlyConnected(), [0])
        puzzle.begin(at: c(0, 0))
        XCTAssertEqual(puzzle.hint()?.pair, 1)
    }

    /// The baseline used one breadth-first route per colour. Keep that metric
    /// comparable with dd-9m1, using the actual pair count for each room.
    func testShortestPathWinRate() {
        for room in [8, 16, 24] {
            let boards = (0..<200).map { seed -> FlowPuzzle in
                var rng = SplitMix64(seed: UInt64(seed))
                return FlowPuzzle.generate(n: 6, pairs: FlowPuzzle.pairCount(forRoom: room),
                                           tier: FlowPuzzle.tier(forRoom: room), using: &rng)
            }
            let wins = boards.filter { FlowPuzzle.isNaivelySolvable(n: 6, pairs: $0.pairs) }.count
            XCTAssertEqual(wins, 0, "Room \(room): \(wins) of 200 shortest-path wins")
            // Ignore colour and endpoint order when counting distinct boards.
            let shapes = Set(boards.map { $0.pairs.map { pair in
                [pair.a.r * 6 + pair.a.c, pair.b.r * 6 + pair.b.c].sorted()
            }.sorted { $0[0] < $1[0] } })
            XCTAssertGreaterThan(shapes.count, 50)
        }
    }

    /// Try every equally short path too. A breadth-first layer contains all
    /// paths of one length, so only mark the layer visited after expanding it.
    /// Stop at the first layer to reach the goal. This is deliberately test-only.
    private func greedyWithTies(_ pairs: [FlowPair], occupied: Set<Cell>) -> Bool {
        if pairs.isEmpty { return true }
        for (i, pair) in pairs.enumerated() {
            var seen = occupied.subtracting([pair.b])
            var layer = [[pair.a]]
            while !layer.isEmpty {
                var next: [[Cell]] = []
                for path in layer {
                    let end = path.last!
                    for (dx, dy) in [(1,0), (-1,0), (0,1), (0,-1)] {
                        let cell = Cell(c: end.c + dx, r: end.r + dy)
                        guard (0..<6).contains(cell.c), (0..<6).contains(cell.r), !seen.contains(cell) else { continue }
                        next.append(path + [cell])
                    }
                }
                seen.formUnion(next.map { $0.last! })
                if seen.contains(pair.b) {
                    var rest = pairs
                    rest.remove(at: i)
                    for path in next where path.last == pair.b {
                        if greedyWithTies(rest, occupied: occupied.union(path)) { return true }
                    }
                    break
                }
                layer = next
            }
        }
        return false
    }

    /// Independently verify every source layout. A rotation or reflection
    /// preserves distances, so the all-ties check only needs one orientation.
    func testEveryDetourHasAnAnswerButNeedsPlanning() {
        for (index, layout) in FlowPuzzle.detours.enumerated() {
            let routes = FlowPuzzle.orient(layout, symmetry: 0)
            let lights = routes.enumerated().map { FlowPair(color: $0.offset, a: $0.element.first!, b: $0.element.last!) }
            let occupied = Set(lights.flatMap { [$0.a, $0.b] })
            XCTAssertFalse(greedyWithTies(lights, occupied: occupied), "layout \(index)")
            XCTAssertNotNil(FlowPuzzle.solve(n: 6, pairs: lights), "layout \(index)")
            var puzzle = FlowPuzzle(n: 6, pairs: lights, solution: routes)
            for i in lights.indices {
                XCTAssertEqual(puzzle.hint()?.pair, i)
                draw(&puzzle, i, routes[i])
                XCTAssertEqual(puzzle.claimNewlyConnected(), [i])
            }
            XCTAssertTrue(puzzle.isSolved)
        }
    }
}
