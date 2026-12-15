//  FlowPuzzle.swift
//  The rules of the "power the light" boss puzzle, with no pictures (Flow Free style).
//
//  Pairs of matching lights sit on a grid. You drag from one light to its twin to lay a path of
//  glowing floor between them. Paths can't overlap. There is NO fail state: dragging over another
//  colour's path simply cuts that path back (it can be drawn again), and nothing is ever "wrong".
//
//  Keep this file free of SpriteKit/UIKit so it can be unit tested (FlowPuzzleTests) and the scene
//  can't hide rules inside animation code. It reuses `Cell` from Board.swift.

import Foundation

/// Two matching lights. `color` indexes the treasure art/palette (0..<5).
struct FlowPair: Equatable {
    let color: Int
    let a: Cell
    let b: Cell
}

/// What happened when a drag tried to step onto a cell.
enum FlowMove: Equatable {
    case rejected      // nothing changed (not next door, or it's another colour's light)
    case extended      // the path grew by one cell (it may have cut another path back)
    case shrunk        // the path got shorter (finger went back over its own trail)
    case completed     // the path just reached its twin light
}

struct FlowPuzzle {
    let n: Int                         // the grid is n x n
    let pairs: [FlowPair]
    /// One known-good set of routes (one per pair, endpoint to endpoint). Used for hints.
    let solution: [[Cell]]
    /// `paths[i]` is the path laid for `pairs[i]`; empty until you touch its light.
    private(set) var paths: [[Cell]]
    /// Pairs whose beam has already been fired. Un-connecting later never undoes it (no punishment).
    private(set) var rewarded: Set<Int> = []

    init(n: Int, pairs: [FlowPair], solution: [[Cell]]) {
        self.n = n
        self.pairs = pairs
        self.solution = solution
        paths = Array(repeating: [], count: pairs.count)
    }

    // MARK: - Looking things up

    func contains(_ cell: Cell) -> Bool { cell.c >= 0 && cell.c < n && cell.r >= 0 && cell.r < n }

    /// Which pair has a light on this cell?
    func pairIndex(atLight cell: Cell) -> Int? {
        pairs.firstIndex { $0.a == cell || $0.b == cell }
    }

    /// Which pair's path covers this cell right now?
    func pathOwner(of cell: Cell) -> Int? {
        paths.firstIndex { $0.contains(cell) }
    }

    /// Is this pair joined up (the path runs from one of its lights to the other)?
    func isConnected(_ i: Int) -> Bool {
        guard let first = paths[i].first, let last = paths[i].last, paths[i].count >= 2 else { return false }
        return (first == pairs[i].a && last == pairs[i].b) || (first == pairs[i].b && last == pairs[i].a)
    }

    var connectedCount: Int { pairs.indices.filter { isConnected($0) }.count }
    var isSolved: Bool { connectedCount == pairs.count }

    private func adjacent(_ p: Cell, _ q: Cell) -> Bool { abs(p.c - q.c) + abs(p.r - q.r) == 1 }

    // MARK: - Drawing paths

    /// Finger goes down on `cell`. On a light: that colour's path starts again from there (so tapping
    /// a light clears its path). On the middle of a path: it is trimmed back to that cell and you
    /// carry on from there. Anywhere else: nothing. Returns the pair being drawn.
    @discardableResult
    mutating func begin(at cell: Cell) -> Int? {
        guard contains(cell) else { return nil }
        if let i = pairIndex(atLight: cell) {
            paths[i] = [cell]
            return i
        }
        if let i = pathOwner(of: cell), let k = paths[i].firstIndex(of: cell) {
            paths[i] = Array(paths[i].prefix(k + 1))
            return i
        }
        return nil
    }

    /// Finger slides onto `cell` while drawing pair `i`.
    @discardableResult
    mutating func extend(_ i: Int, to cell: Cell) -> FlowMove {
        guard contains(cell), let last = paths[i].last, cell != last else { return .rejected }

        // Going back over the cell before the last one just shortens the path
        if paths[i].count >= 2, cell == paths[i][paths[i].count - 2] {
            paths[i].removeLast()
            return .shrunk
        }
        guard adjacent(last, cell) else { return .rejected }       // one step at a time, no diagonals
        guard !isConnected(i) else { return .rejected }            // a finished path only shrinks

        // Touching your own earlier trail trims back to it (a U-turn), never a crossing
        if let k = paths[i].firstIndex(of: cell) {
            paths[i] = Array(paths[i].prefix(k + 1))
            return .shrunk
        }
        if let j = pairIndex(atLight: cell), j != i { return .rejected }   // other colours' lights are off limits

        if let j = pathOwner(of: cell), j != i, let k = paths[j].firstIndex(of: cell) {
            paths[j] = Array(paths[j].prefix(k))                   // cut that path back to just before here
        }
        paths[i].append(cell)
        let start = paths[i][0]
        let twin = start == pairs[i].a ? pairs[i].b : pairs[i].a
        return cell == twin ? .completed : .extended
    }

    /// Pairs that have become connected since the last call, each reported exactly once.
    /// The scene fires one beam per pair returned.
    mutating func claimNewlyConnected() -> [Int] {
        let fresh = pairs.indices.filter { isConnected($0) && !rewarded.contains($0) }
        rewarded.formUnion(fresh)
        return fresh
    }

    /// The next pair to nudge the player towards, with a route that works from scratch.
    func hint() -> (pair: Int, route: [Cell])? {
        // Cutting a completed line never takes its beam back. Guide the child
        // to a fresh beam first, even when a previous route has been cut.
        let open = pairs.indices.filter { !isConnected($0) }
        guard let i = open.first(where: { !rewarded.contains($0) }) ?? open.first else { return nil }
        return (i, solution[i])
    }

    // MARK: - Damage

    /// Cut `total` into `parts` shares that add up to exactly `total` (the last pair finishes the boss).
    static func split(_ total: Int, into parts: Int) -> [Int] {
        guard parts > 0 else { return [] }
        let base = total / parts, extra = total % parts
        return (0..<parts).map { base + ($0 >= parts - extra ? 1 : 0) }
    }

    // MARK: - Which rooms, how big

    /// Bosses alternate: the 1st boss (room 4) is classic, the 2nd (room 8) is the light puzzle, and so on.
    static func isLightBoss(room: Int, bossEvery: Int) -> Bool {
        room % bossEvery == 0 && (room / bossEvery) % 2 == 0
    }

    /// The grid is always 6x6 so it fits the same slab and layout as the dot board.
    static let gridSize = 6

    /// How many pairs of lights (rooms 8, 16, 24...). 3 pairs can't be made hard enough (nearly any 3-pair board can be
    /// beaten by drawing the shortest routes in the right order), so the first light boss already has 4. 5 is the cap:
    /// one per treasure colour. After that the boards just get tighter (`tier(forRoom:)`).
    static func pairCount(forRoom room: Int) -> Int {
        room < 9 ? 4 : 5
    }

    // MARK: - Solver

    /// Find routes for every pair that don't touch (backtracking). Returns nil if there are none.
    /// Used by the tests to double check the generator, and for puzzles not made by it.
    static func solve(n: Int, pairs: [FlowPair]) -> [[Cell]]? {
        var used = Set(pairs.flatMap { [$0.a, $0.b] })      // every light is off limits to other colours
        var result = [[Cell]](repeating: [], count: pairs.count)

        func routeFrom(pair k: Int) -> Bool {
            if k == pairs.count { return true }
            let p = pairs[k]
            var trail = [p.a]
            var seen: Set<Cell> = [p.a]

            func walk(_ cur: Cell) -> Bool {
                for (dc, dr) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
                    let nb = Cell(c: cur.c + dc, r: cur.r + dr)
                    guard nb.c >= 0, nb.c < n, nb.r >= 0, nb.r < n else { continue }
                    if nb == p.b {
                        result[k] = trail + [nb]
                        let mine = Set(trail.dropFirst())          // cells this route takes
                        used.formUnion(mine)
                        if routeFrom(pair: k + 1) { return true }
                        used.subtract(mine)
                        continue
                    }
                    guard !used.contains(nb), !seen.contains(nb) else { continue }
                    seen.insert(nb); trail.append(nb)
                    if walk(nb) { return true }
                    seen.remove(nb); trail.removeLast()
                }
                return false
            }
            return walk(p.a)
        }
        return routeFrom(pair: 0) ? result : nil
    }

    // MARK: - Difficulty

    /// How hard a generated board must be. Harder tiers fill more of the grid (so there is less empty space to
    /// wander round and the routes have to snake past each other) and refuse any board a "just draw the shortest
    /// route for each colour" player could beat. `easy` is the original loose behaviour.
    struct Tier: Equatable {
        /// Fraction of the grid the hidden solution must cover (0...1).
        let coverage: Double
        /// Reject boards where drawing each colour's shortest route, in some order, already solves it.
        let rejectNaive: Bool

        static let easy = Tier(coverage: 0, rejectNaive: false)
    }

    /// Difficulty by room: the first light boss (room 8) is already a step up from the old puzzle, and each later one
    /// fills more of the board. Pair count is capped at 5 (one per treasure colour), so coverage does the rest.
    static func tier(forRoom room: Int) -> Tier {
        switch room {
        case ..<9: return Tier(coverage: 0.62, rejectNaive: true)
        case ..<17: return Tier(coverage: 0.78, rejectNaive: true)
        default: return Tier(coverage: 0.90, rejectNaive: true)
        }
    }

    /// How much of the grid the hidden solution covers (0...1): a quick measure of how tight the board is.
    var coverage: Double {
        Double(Set(solution.joined()).count) / Double(n * n)
    }

    /// Could a player win just by laying each colour's shortest route, one colour after another, in some order?
    /// If so the board has no real puzzle in it. (Tries every order; at most 5 pairs, so at most 120.)
    static func isNaivelySolvable(n: Int, pairs: [FlowPair]) -> Bool {
        let lights = Set(pairs.flatMap { [$0.a, $0.b] })

        func attempt(_ remaining: [Int], used: Set<Cell>) -> Bool {
            if remaining.isEmpty { return true }
            for k in remaining {
                let p = pairs[k]
                // other colours' lights and everything already laid are walls; this pair's own lights are fine
                let blocked = used.union(lights.subtracting([p.a, p.b]))
                guard let route = shortestRoute(n: n, from: p.a, to: p.b, blocked: blocked) else { continue }
                if attempt(remaining.filter { $0 != k }, used: used.union(route)) { return true }
            }
            return false
        }
        return attempt(Array(pairs.indices), used: [])
    }

    /// Breadth-first shortest route between two cells that never steps on `blocked`.
    private static func shortestRoute(n: Int, from start: Cell, to goal: Cell, blocked: Set<Cell>) -> [Cell]? {
        var came: [Cell: Cell] = [:]
        var queue = [start], head = 0
        var seen: Set<Cell> = [start]
        while head < queue.count {
            let cur = queue[head]; head += 1
            if cur == goal {
                var route = [cur]
                while let prev = came[route[0]] { route.insert(prev, at: 0) }
                return route
            }
            for (dc, dr) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
                let nb = Cell(c: cur.c + dc, r: cur.r + dr)
                guard nb.c >= 0, nb.c < n, nb.r >= 0, nb.r < n, !seen.contains(nb), !blocked.contains(nb) else { continue }
                seen.insert(nb); came[nb] = cur; queue.append(nb)
            }
        }
        return nil
    }

    // MARK: - Generator

    /// The three game tiers have ten interlocking layouts each. These were
    /// built by splitting walks across the grid, removing loops and keeping
    /// only boards that require a detour even when shortest paths tie.
    /// Each list traces a hint in reading order coordinates (top row 0...5,
    /// second row 6...11, etc.). The first and last cells are the two lights.
    /// Keeping the routes lets us verify every layout in tests instead of
    /// searching for a rare puzzle while a child waits for the room to load.
    static let detours: [[[Int]]] = [
        // Room 8
        [[33, 27, 21, 15], [16, 10, 9, 8, 14, 20, 19, 18, 12], [13, 7, 1, 2, 3, 4, 5, 11, 17], [23, 29, 35, 34]],
        [[8, 2, 3, 4], [5, 11, 17, 23, 29, 35, 34, 33, 32, 31, 25, 19], [18, 12, 13, 14, 20, 26, 27, 28, 22], [16, 15, 21]],
        [[26, 25, 19, 13, 14, 15, 9, 3, 2], [8, 7, 6, 12, 18, 24, 30, 31, 32, 33], [27, 28, 34], [35, 29, 23, 22, 21, 20]],
        [[33, 32, 31, 30, 24, 18], [12, 6, 0, 1, 2, 3, 4, 5, 11, 17, 16, 22], [23, 29, 28, 27, 21, 15, 14, 13, 19], [25, 26, 20]],
        [[21, 15, 9], [10, 16, 22, 28, 27, 26, 20, 19, 18, 12, 6], [0, 1, 2, 3, 4, 5, 11, 17, 23, 29, 35, 34, 33], [32, 31, 25]],
        [[6, 0, 1], [2, 3, 4, 5, 11, 17, 23, 29, 35, 34, 33, 27], [21, 20, 26, 32, 31, 30, 24], [25, 19, 13, 14, 15, 16, 22, 28]],
        [[30, 31, 32, 33, 34, 35, 29, 23, 17, 16, 10], [11, 5, 4, 3, 9, 15, 21], [22, 28, 27, 26, 25, 24, 18, 12, 6, 0, 1], [7, 8, 2]],
        [[13, 14, 20], [19, 25, 26, 27, 21, 15, 9, 8, 7, 1], [0, 6, 12, 18, 24, 30, 31, 32, 33, 34, 28, 22, 16], [10, 11, 17, 23, 29, 35]],
        [[4, 5, 11, 17, 23, 29, 35, 34, 33, 32, 31, 30], [24, 18, 12, 6, 7, 8, 2], [3, 9, 15, 14, 13, 19, 25, 26, 27, 28], [22, 21, 20]],
        [[4, 5, 11, 17, 23, 29, 35, 34, 33], [32, 31, 30, 24, 18, 12, 13], [19, 20, 14, 8, 7, 6, 0], [1, 2, 3, 9, 15, 21, 27, 26, 25]],
        // Room 16
        [[14, 15, 16, 22, 28, 34, 33, 32], [26, 25, 24, 18, 12, 6, 0, 1], [2, 3, 4], [5, 11, 10], [9, 8, 7, 13, 19, 20, 21, 27]],
        [[12, 6, 0, 1, 2, 3, 4, 10, 16], [17, 23, 22, 21, 15, 9, 8, 7, 13], [14, 20, 19, 18], [24, 30, 31, 32], [33, 34, 35, 29]],
        [[15, 9, 8], [7, 13, 14, 20, 21, 22, 16, 10, 11], [5, 4, 3, 2, 1, 0, 6, 12, 18, 24, 30, 31], [32, 26, 27, 28, 29], [35, 34, 33]],
        [[25, 26, 32, 33, 34, 35, 29, 23, 17, 11], [5, 4, 3, 2, 1], [0, 6, 12], [13, 14, 15, 16, 22, 28, 27], [21, 20, 19, 18, 24, 30, 31]],
        [[27, 21, 20], [26, 25, 19, 13, 14, 15, 16, 17, 23], [29, 35, 34, 33, 32, 31, 30, 24, 18, 12], [6, 0, 1, 2, 3], [4, 10, 9, 8, 7]],
        [[25, 26, 32, 33, 34, 35, 29, 23, 17, 11, 5, 4], [3, 2, 1], [0, 6, 12], [13, 14, 15], [9, 10, 16, 22, 21, 20, 19, 18, 24, 30, 31]],
        [[28, 22, 16, 15, 14, 13, 12, 18, 24], [30, 31, 32, 26], [25, 19, 20, 21, 27, 33, 34, 35, 29, 23, 17, 11, 5], [4, 3, 2], [1, 7, 8]],
        [[32, 26, 25], [31, 30, 24, 18], [19, 20, 21], [27, 28, 22, 16, 15, 14, 13, 12, 6, 0, 1], [7, 8, 9, 10, 11, 17, 23, 29, 35, 34, 33]],
        [[7, 8, 2, 3, 4, 5, 11, 17, 23, 29, 28, 27], [33, 32, 31], [30, 24, 25], [26, 20, 21, 22, 16, 10, 9], [15, 14, 13, 12, 6, 0, 1]],
        [[18, 12, 13, 14, 20, 26, 27, 28, 22], [21, 15, 16], [10, 9, 8], [7, 1, 2, 3, 4, 5, 11, 17, 23], [29, 35, 34, 33, 32, 31, 25, 19]],
        // Room 24 onward
        [[20, 14, 15], [16, 10, 9, 8, 7, 13, 19, 25, 31], [30, 24, 18, 12, 6, 0, 1], [2, 3, 4, 5, 11, 17, 23, 22, 21, 27, 33, 34], [35, 29, 28]],
        [[31, 30, 24, 18, 12, 6, 7, 8], [2, 3, 9, 15, 14, 13, 19, 25, 26, 32], [33, 27, 28], [34, 35, 29, 23, 17, 11], [5, 4, 10, 16, 22, 21, 20]],
        [[16, 10, 9], [15, 21, 27, 33, 34, 35, 29], [28, 22, 23, 17, 11, 5, 4, 3, 2, 8, 7], [1, 0, 6, 12, 13, 19, 25], [26, 32, 31, 30, 24, 18]],
        [[14, 20, 19], [13, 7, 8, 9, 15, 21, 27, 26, 25, 31], [32, 33, 34, 35], [29, 28, 22], [23, 17, 11, 5, 4, 3, 2, 1, 0, 6, 12, 18, 24, 30]],
        [[6, 0, 1, 2, 8, 14, 20], [19, 25, 26, 27, 28, 22, 16, 10], [9, 3, 4, 5], [11, 17, 23], [29, 35, 34, 33, 32, 31, 30, 24, 18, 12, 13, 7]],
        [[0, 6, 12, 18, 19, 20, 14, 8, 9, 10, 16], [15, 21, 27, 26, 25, 24, 30], [31, 32, 33, 34, 28], [22, 23, 17], [11, 5, 4, 3, 2, 1, 7, 13]],
        [[2, 3, 4, 5], [11, 10, 9, 8, 7, 6, 12, 18, 19, 25], [24, 30, 31, 32, 26, 20, 21], [22, 28, 27], [33, 34, 35, 29, 23, 17, 16, 15, 14, 13]],
        [[35, 29, 23, 17, 11, 5, 4, 3, 9, 15, 14, 20], [21, 27, 26, 25, 19, 13, 7], [8, 2, 1], [0, 6, 12], [18, 24, 30, 31, 32, 33, 34, 28, 22]],
        [[32, 33, 34, 35, 29], [28, 27, 26], [25, 24, 18, 12, 6, 0, 1, 2, 8, 14, 15, 16, 10], [9, 3, 4, 5], [11, 17, 23, 22, 21, 20, 19, 13, 7]],
        [[34, 35, 29, 23, 22, 21, 20], [26, 25, 19, 13, 7, 8, 9, 10, 16], [17, 11, 5, 4, 3], [2, 1, 0], [6, 12, 18, 24, 30, 31, 32, 33, 27, 28]],
    ]

    /// Reflect and rotate the entire puzzle together. These eight symmetries
    /// preserve adjacency, the answer and the need to leave room for a twin.
    static func orient(_ layout: [[Int]], symmetry: Int) -> [[Cell]] {
        let last = gridSize - 1
        return layout.map { route in
            route.map { index in
                var x = index % gridSize, y = index / gridSize
                if symmetry & 1 != 0 { swap(&x, &y) }
                if symmetry & 2 != 0 { x = last - x }
                if symmetry & 4 != 0 { y = last - y }
                return Cell(c: x, r: y)
            }
        }
    }

    /// Pick a different arrangement of lights and colours on each visit.
    /// Other board sizes and custom tiers still use the general walk generator.
    private static func interlocking<G: RandomNumberGenerator>(pairs k: Int, tier: Tier, colours: [Int],
                                                               using rng: inout G) -> FlowPuzzle? {
        let choices = detours.filter { layout in
            guard layout.count == k else { return false }
            let filled = layout.reduce(0) { $0 + $1.count }
            let coverage = Double(filled) / Double(gridSize * gridSize)
            return coverage >= tier.coverage && (k == 4 || tier.coverage >= 0.9 || coverage < 0.9)
        }
        guard let layout = choices.randomElement(using: &rng) else { return nil }
        var routes = orient(layout, symmetry: Int.random(in: 0..<8, using: &rng))
        routes.shuffle(using: &rng)
        let lights = zip(colours, routes).map { FlowPair(color: $0, a: $1.first!, b: $1.last!) }
        return FlowPuzzle(n: gridSize, pairs: lights, solution: routes)
    }

    /// Make a puzzle that is solvable BY CONSTRUCTION: lay random non-touching walks first, then
    /// put a light on each end. (The walks are the stored `solution`.) A tougher `tier` makes the walks long enough
    /// to fill the grid and throws away boards that are too easy; if every try fails, it falls back to straight
    /// rows, which are always solvable.
    static func generate<G: RandomNumberGenerator>(n: Int, pairs k: Int, tier: Tier = .easy, using rng: inout G) -> FlowPuzzle {
        precondition(k >= 1 && k <= min(5, n), "need 1...min(5, n) pairs")
        let colours = Array(0..<5).shuffled(using: &rng)
        if n == gridSize, tier.rejectNaive,
           let puzzle = interlocking(pairs: k, tier: tier, colours: colours, using: &rng) {
            return puzzle
        }
        // each walk should be about this long for the whole solution to reach the wanted coverage
        let target = Int((tier.coverage * Double(n * n)).rounded(.up))
        let perWalk = max(3, target / k)
        // Rejecting too-easy boards can be slow on small boards, so only insist on it for the first tries; after that
        // a tight board that a clever greedy player could beat is still much better than falling back to plain rows.
        for attempt in 0..<1500 {
            var taken = Set<Cell>()
            var routes: [[Cell]] = []
            for _ in 0..<k {
                let range = tier.coverage > 0 ? perWalk...(perWalk + 3) : 3...(n + 2)
                guard let route = randomWalk(n: n, length: range, tightWalks: tier.coverage > 0, taken: taken, using: &rng) else { break }
                routes.append(route)
                taken.formUnion(route)
            }
            guard routes.count == k, Double(taken.count) >= tier.coverage * Double(n * n) else { continue }
            let made = zip(colours, routes).map { FlowPair(color: $0, a: $1[0], b: $1[$1.count - 1]) }
            if tier.rejectNaive, attempt < 250, isNaivelySolvable(n: n, pairs: made) { continue }
            return FlowPuzzle(n: n, pairs: made, solution: routes)
        }
        let rows = (0..<k).map { r in (0..<n).map { Cell(c: $0, r: r) } }
        let made = zip(colours, rows).map { FlowPair(color: $0, a: $1[0], b: $1[n - 1]) }
        return FlowPuzzle(n: n, pairs: made, solution: rows)
    }

    /// One random self-avoiding walk, `length` cells long (it may stop short if it boxes itself in), over free cells
    /// whose two ends are not next to each other (otherwise the puzzle would be a single tap).
    private static func randomWalk<G: RandomNumberGenerator>(n: Int, length: ClosedRange<Int>, tightWalks: Bool, taken: Set<Cell>, using rng: inout G) -> [Cell]? {
        let free = (0..<n).flatMap { c in (0..<n).map { Cell(c: c, r: $0) } }.filter { !taken.contains($0) }
        guard let start = free.randomElement(using: &rng) else { return nil }
        let want = Int.random(in: length, using: &rng)
        var route = [start]
        while route.count < want {
            let cur = route[route.count - 1]
            let options = [(1, 0), (-1, 0), (0, 1), (0, -1)]
                .map { Cell(c: cur.c + $0.0, r: cur.r + $0.1) }
                .filter { $0.c >= 0 && $0.c < n && $0.r >= 0 && $0.r < n && !taken.contains($0) && !route.contains($0) }
            // Mostly hug the walls and fill corners (step to the neighbour with the fewest free cells beyond it), so a
            // walk doesn't box itself in and strand empty cells; a dash of randomness keeps the routes from all looking alike.
            func freeBeyond(_ cell: Cell) -> Int {
                [(1, 0), (-1, 0), (0, 1), (0, -1)].filter {
                    let nb = Cell(c: cell.c + $0.0, r: cell.r + $0.1)
                    return nb.c >= 0 && nb.c < n && nb.r >= 0 && nb.r < n && !taken.contains(nb) && !route.contains(nb)
                }.count
            }
            let tight = tightWalks && Double.random(in: 0..<1, using: &rng) < 0.75
            let pick = tight ? options.min { freeBeyond($0) < freeBeyond($1) } : options.randomElement(using: &rng)
            guard let next = pick else { break }
            route.append(next)
        }
        guard route.count >= 3 else { return nil }
        let first = route[0], last = route[route.count - 1]
        return abs(first.c - last.c) + abs(first.r - last.r) > 1 ? route : nil
    }
}
