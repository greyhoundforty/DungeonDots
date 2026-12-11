//  PlaythroughTests.swift
//  The play-through soak test (dd-zdz): a simulated player plays whole rooms against the pure rules, and checks the two
//  promises that matter most for a 5-year-old: he is NEVER stuck (design rule 3, `ensureMove`) and every room CAN be won.
//
//  It uses the real rules and the real numbers (`GameRules`), the real boss tricks (`BossTricks` + `Board`'s goo, swap,
//  rubble, ghost and scramble) and the real health and damage maths, but no SpriteKit, so it runs in a few seconds.
//  The player is random: it drags random chains, now and then draws a square or taps a bomb, which shakes out odd boards.
//  The board itself uses system randomness, so a failure can't be replayed by seed: the message dumps the board instead.

import XCTest
@testable import DungeonDots

final class PlaythroughTests: XCTestCase {
    private let n = GameRules.boardSize

    // MARK: - The simulated player

    /// A board as text (one character per cell, row by row) for failure messages: 0-4 treasure, R rubble, G goo, B bomb, K key.
    private func dump(_ b: Board) -> String {
        (0..<n).map { r in
            String((0..<n).map { c -> Character in
                let t = b.grid[c][r]
                return t.rock ? "R" : t.bomb ? "B" : t.key ? "K" : t.goo ? "G" : Character(String(t.type))
            })
        }.joined(separator: "/")
    }

    /// What must be true of the board after EVERY change.
    private func checkBoard(_ b: Board, colors: Int, capped: Bool, _ context: String, file: StaticString = #filePath, line: UInt = #line) {
        let note = "\(context) board \(dump(b))"
        XCTAssertNotNil(b.findPair(), "never stuck: no move left. \(note)", file: file, line: line)
        XCTAssertEqual(Set(b.grid.joined().map { $0.id }).count, n * n, "every cell holds its own tile. \(note)", file: file, line: line)
        XCTAssertTrue(b.grid.joined().allSatisfy { $0.type >= 0 && $0.type < colors }, "colours stay in range. \(note)", file: file, line: line)
        if capped {
            XCTAssertLessThanOrEqual(b.rockCount, GameRules.maxRocks, note, file: file, line: line)
            XCTAssertLessThanOrEqual(b.gooCount, GameRules.maxGoo, note, file: file, line: line)
            XCTAssertLessThanOrEqual(b.bombCount, b.maxBombs, note, file: file, line: line)
            XCTAssertLessThanOrEqual(b.keyCount, 1, note, file: file, line: line)
        }
    }

    /// A random chain of 2...8 same-coloured neighbours, never crossing itself (nil if the board has no pair at all).
    private func randomChain(_ b: Board) -> [Cell]? {
        var starts = (0..<n).flatMap { c in (0..<n).map { Cell(c: c, r: $0) } }.filter { b[$0].plain }
        starts.shuffle()
        let want = Int.random(in: 2...8)
        for start in starts {
            var path = [start]
            while path.count < want {
                let cur = path[path.count - 1]
                let next = [(1, 0), (-1, 0), (0, 1), (0, -1)]
                    .map { Cell(c: cur.c + $0.0, r: cur.r + $0.1) }
                    .filter { b.contains($0) && b[$0].plain && b[$0].type == b[start].type && !path.contains($0) }
                guard let pick = next.randomElement() else { break }
                path.append(pick)
            }
            if path.count >= 2 { return path }
        }
        return nil
    }

    /// Is there a 2x2 block of one colour? (Drawing a square grabs the whole colour.)
    private func squareColour(_ b: Board) -> Int? {
        for c in 0..<(n - 1) {
            for r in 0..<(n - 1) {
                let cells = [b.grid[c][r], b.grid[c + 1][r], b.grid[c][r + 1], b.grid[c + 1][r + 1]]
                if cells.allSatisfy({ $0.plain }), Set(cells.map { $0.type }).count == 1 { return cells[0].type }
            }
        }
        return nil
    }

    /// Damage of what just left the board, exactly as `GameScene.play` + `fly` count it: 1 per treasure, rubble or bomb,
    /// and 3 for a treasure of a boss's weakness colour.
    private func damage(_ result: ClearResult, boss: Bool, weak: Int) -> Int {
        result.removed.reduce(0) { sum, gone in
            let t = gone.tile.bomb ? -2 : (gone.tile.rock ? -1 : gone.tile.type)
            return sum + (boss && t == weak ? 3 : 1)
        }
    }

    /// One boss turn, as `GameScene.stomp` does it (heal is a parent opt-in, so it is off here).
    private func bossTurn(_ b: Board, _ spec: MonsterSpec, last: inout BossTrick?) {
        let trick = BossTricks.roll(Double.random(in: 0..<1), odds: spec.odds, healAllowed: false, last: last)
        last = trick
        switch trick {
        case .scramble: b.scramble()
        case .heal: break
        case .signature:
            switch spec.attack {
            case .goo: b.addGoo(count: GameRules.attackCount)
            case .swap: b.swapTwo()
            case .ghost: b.ghostify(count: GameRules.attackCount)
            case .stomp: b.addRubble(count: GameRules.attackCount)
            }
        }
    }

    /// Play one dot-board room from `board` until the monster is beaten. Returns the number of moves taken.
    @discardableResult
    private func play(room: Int, board b: Board, colors: Int, capped: Bool = true, file: StaticString = #filePath, line: UInt = #line) -> Int {
        let spec = MonsterSpec.forRoom(room, bossEvery: GameRules.bossEvery)
        let weak = Int.random(in: 0..<colors)
        var hp = GameRules.maxHp(forRoom: room, boss: spec.boss)
        var moves = 0, last: BossTrick?
        checkBoard(b, colors: colors, capped: capped, "room \(room) start", file: file, line: line)

        while hp > 0 {
            moves += 1
            guard moves <= 600 else {
                XCTFail("room \(room) (\(spec.name)) not won in 600 moves, hp left \(hp). board \(dump(b))", file: file, line: line)
                return moves
            }
            b.revealGhosts()                                            // anything the ghost hid last move is back
            var result: ClearResult?
            if let bomb = (0..<n).flatMap({ c in (0..<n).map { Cell(c: c, r: $0) } }).first(where: { b[$0].bomb }), Bool.random() {
                result = b.detonate(at: bomb)                           // tap a bomb
            } else if let colour = squareColour(b), Int.random(in: 0..<10) == 0 {
                result = b.clear(b.cells(ofType: colour))               // draw a square: the whole colour goes
            } else if let chain = randomChain(b) {
                let bomb = b.earnsBomb(chainLength: chain.count, needed: GameRules.bombChain)
                result = b.clear(chain, bombAt: bomb ? chain.last : nil)
            }
            guard let r = result else {
                XCTFail("room \(room): the player found nothing to do. board \(dump(b))", file: file, line: line); return moves
            }
            hp -= damage(r, boss: spec.boss, weak: weak)
            if let chest = b.collectKeys() { _ = chest }                // a key at the bottom opens its chest
            if spec.boss && moves % GameRules.stompEvery == 0 { bossTurn(b, spec, last: &last) }
            checkBoard(b, colors: colors, capped: capped, "room \(room) move \(moves)", file: file, line: line)
        }
        return moves
    }

    private func newBoard(room: Int) -> (board: Board, colors: Int) {
        let colors = RoomLayout.colours(forRoom: room)
        let b = Board(n: n, colors: colors, maxRocks: GameRules.maxRocks, maxGoo: GameRules.maxGoo,
                      keyChance: GameRules.keyChance, scatter: Board.scatter(forRoom: room))
        return (b, colors)
    }

    // MARK: - The tests

    /// Every dot-board room up to 40 (bosses included, with all four boss tricks and the scramble) can be played to a win,
    /// and the board never runs out of moves on the way.
    func testEveryDotBoardRoomCanBeWonAndNeverGetsStuck() {
        var rooms = 0
        for room in 1...40 where !FlowPuzzle.isLightBoss(room: room, bossEvery: GameRules.bossEvery) {
            for _ in 0..<12 {
                let (b, colors) = newBoard(room: room)
                play(room: room, board: b, colors: colors)
            }
            rooms += 1
        }
        XCTAssertEqual(rooms, 40 - 5, "rooms 8, 16, 24, 32 and 40 are light-puzzle bosses")
    }

    /// The light-puzzle boss rooms: the puzzle can be solved through the real rules, and its beams add up to the boss's health.
    func testEveryLightBossRoomCanBeSolvedAndItsBeamsBeatTheBoss() {
        for room in stride(from: 8, through: 80, by: 8) {
            XCTAssertTrue(FlowPuzzle.isLightBoss(room: room, bossEvery: GameRules.bossEvery))
            let pairs = FlowPuzzle.pairCount(forRoom: room)
            let maxHp = GameRules.maxHp(forRoom: room, boss: true)
            XCTAssertEqual(FlowPuzzle.split(maxHp, into: pairs).reduce(0, +), maxHp, "room \(room): the beams together beat the boss")
            for _ in 0..<15 {
                var rng = SystemRandomNumberGenerator()
                var puzzle = FlowPuzzle.generate(n: FlowPuzzle.gridSize, pairs: pairs, tier: FlowPuzzle.tier(forRoom: room), using: &rng)
                for (i, route) in puzzle.solution.enumerated() {
                    puzzle.begin(at: route[0])
                    for cell in route.dropFirst() { puzzle.extend(i, to: cell) }
                }
                XCTAssertTrue(puzzle.isSolved, "room \(room)")
                XCTAssertEqual(puzzle.claimNewlyConnected().count, pairs, "room \(room): one beam per pair")
            }
        }
    }

    /// Dad's example boards in `rooms/`: each starts a room that can be played to a win.
    func testDadsBoardsCanBePlayedToAWin() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let found = RoomLayouts.entries(from: root.appendingPathComponent("rooms"), n: n)
        XCTAssertFalse(found.entries.isEmpty)
        for entry in found.entries {
            let room = entry.layout.room
            guard !FlowPuzzle.isLightBoss(room: room, bossEvery: GameRules.bossEvery) else { continue }
            for _ in 0..<6 {
                let (b, colors) = newBoard(room: room)
                XCTAssertTrue(b.restore(try entry.layout.tiles(n: n)), entry.file)
                play(room: room, board: b, colors: colors, capped: false)     // a hand-made board may start with more rubble than the cap
            }
        }
    }

    /// A saved half-played room restores into a board that still has a move, at any point of a game.
    func testARoomResumedFromASaveIsNeverStuck() {
        for room in [3, 7, 12, 20] {
            for _ in 0..<20 {
                let (b, colors) = newBoard(room: room)
                for _ in 0..<Int.random(in: 0..<10) { if let chain = randomChain(b) { _ = b.clear(chain) } }
                if room % GameRules.bossEvery == 0 { b.addRubble(count: 3); b.addGoo(count: 2); b.ghostify(count: 2) }
                let copy = Board(n: n, colors: colors, maxRocks: GameRules.maxRocks)
                XCTAssertTrue(copy.restore(b.snapshotTiles()))
                checkBoard(copy, colors: colors, capped: true, "resumed room \(room)")
            }
        }
    }

    /// A hand-made layout can hold ANY amount of rubble, bombs and keys. Whatever it holds, loading it must not hang and must
    /// leave a move. (A chequerboard of rubble used to spin `ensureMove` forever: no two treasures could ever touch.)
    func testAnyHandMadeLayoutLoadsWithAMoveAndNeverHangs() {
        let flags = [0, TileSnapshot.rock, TileSnapshot.bomb, TileSnapshot.key, TileSnapshot.goo]
        func grid(_ pick: (Int, Int) -> Int) -> [[TileSnapshot]] {
            (0..<n).map { c in (0..<n).map { r in TileSnapshot(type: Int.random(in: 0..<4), flags: pick(c, r)) } }
        }
        var layouts: [(String, [[TileSnapshot]])] = [
            ("all rubble", grid { _, _ in TileSnapshot.rock }),
            ("all bombs", grid { _, _ in TileSnapshot.bomb }),
            ("all keys", grid { _, _ in TileSnapshot.key }),
            ("all goo", grid { _, _ in TileSnapshot.goo }),
            ("rubble chequerboard", grid { c, r in (c + r) % 2 == 0 ? TileSnapshot.rock : 0 }),
            ("rubble chequerboard, other way", grid { c, r in (c + r) % 2 == 1 ? TileSnapshot.rock : 0 }),
            ("rubble columns", grid { c, _ in c % 2 == 0 ? TileSnapshot.rock : 0 }),
            ("one lonely treasure", grid { c, r in c == 2 && r == 3 ? 0 : TileSnapshot.rock }),
        ]
        for i in 0..<40 { layouts.append(("random \(i)", grid { _, _ in flags.randomElement()! })) }

        for (name, tiles) in layouts {
            let done = expectation(description: name)
            DispatchQueue.global().async {
                let b = Board(n: GameRules.boardSize, colors: 4, maxRocks: GameRules.maxRocks)
                XCTAssertTrue(b.restore(tiles), name)
                XCTAssertNotNil(b.findPair(), "\(name): loading it leaves a move")
                done.fulfill()
            }
            wait(for: [done], timeout: 5)     // a hang fails here after 5 s instead of freezing the whole test run
        }
    }
}
