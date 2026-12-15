//  Board.swift
//  The rules of the board with no pictures: what's where, which dots match, what clears,
//  how the columns refill. GameScene only draws it and feeds it touches.
//
//  Keep this file free of SpriteKit/UIKit. That is the whole point: it can be unit tested
//  (dd-mmj) and the scene can't accidentally hide game rules inside animation code.

import Foundation

/// A board position: column c (0 = left), row r (0 = top)
struct Cell: Hashable { let c: Int; let r: Int }

/// One treasure (or a lump of rubble). It's a class so the scene can keep a stable
/// picture for it: the scene looks its sprite up by `id` while the tile moves around the grid.
final class Tile {
    let id: Int
    var type: Int
    var rock = false
    var bomb = false        // a power-up: can't be chained, tap it to clear the 3x3 around it
    var key = false         // a power-up: can't be chained; drop it to the bottom row to open a bonus chest
    /// Hidden by the ghost boss for one move: shown as a faint shimmer, but still an ordinary treasure.
    var ghosted = false
    var goo = false         // covered in slime by the slime boss: keeps its colour, but can't be chained until a neighbour clears
    /// An ordinary treasure: the only kind that can be matched, re-coloured or turned to rubble
    var plain: Bool { !rock && !bomb && !key && !goo }
    init(id: Int, type: Int) { self.id = id; self.type = type }
}

/// A brand-new tile that refills the top of a column. `offset` says how far above its
/// final row it should start (a negative row number), so the scene can make it fall in.
struct Spawn {
    let tile: Tile
    let cell: Cell
    let offset: Int
}

/// Everything that happened in one `clear`, so the scene can animate it.
struct ClearResult {
    var removed: [(cell: Cell, tile: Tile)] = []   // in the order they should fly, chain first
    var cracked = 0                                // how many of `removed` were rubble
    var spawned: [Spawn] = []                      // new tiles that dropped in from above
    var newBomb: Tile?                             // the bomb this clear left behind, if any
    var cleaned: [Tile] = []                       // goo-covered treasures that just got wiped clean (they stay on the board)
    var rerolled = false                           // ensureMove had to re-colour the board
}

final class Board {
    let n: Int                  // the board is n x n
    let colors: Int             // how many treasure types are in play
    let maxRocks: Int           // never more rubble than this
    let maxBombs: Int           // never more bombs waiting on the board than this
    let maxGoo: Int             // never more goo-covered treasures than this
    /// Chance that each new treasure that drops in is a key (0 = never). At most one key is on the board at a time.
    var keyChance: Double

    /// grid[col][row]; row 0 is the top. Always full: clearing and refilling happen in one step.
    private(set) var grid: [[Tile]] = []
    private var nextID = 0
    private let refillScatter: Double

    /// How hard to break up same-colour neighbours on a room's opening board (refills use a fraction of this) (0 = plain random, 1 = never touching if
    /// it can be helped). Rooms 1-5 stay at 0 so the first rooms are easy; later rooms ramp up so the opening board has
    /// fewer easy pairs and the child has to look for the matches. Capped below 1 so there are still some to find.
    static func scatter(forRoom room: Int) -> Double {
        guard room > 5 else { return 0 }
        return min(0.75, 0.45 + 0.06 * Double(room - 6))   // room 6: 0.45 ... room 11 and later: 0.75
    }

    init(n: Int, colors: Int, maxRocks: Int, maxBombs: Int = 3, maxGoo: Int = 4, keyChance: Double = 0, scatter: Double = 0) {
        refillScatter = scatter * 0.65   // gentler than the opening: keep long chains within reach
        self.n = n
        self.colors = colors
        self.maxRocks = maxRocks
        self.maxBombs = maxBombs
        self.maxGoo = maxGoo
        self.keyChance = keyChance
        grid = (0..<n).map { _ in (0..<n).map { _ in makeTile() } }
        if scatter > 0 { spreadOut(chance: scatter) }
        if findPair() == nil { plantPair() }   // spreading can leave no pair at all: add one gently, not a full re-roll
        ensureMove()
    }

    /// Walk the board left-to-right, top-to-bottom. Where a treasure matches the one to its left or above it, re-colour it
    /// (with probability `chance`) to something that matches neither. Only looks at neighbours already placed, so it
    /// is one pass, and with 3+ colours there is always a colour left to pick.
    private func spreadOut(chance: Double) {
        for c in 0..<n {
            for r in 0..<n {
                let tile = grid[c][r]
                let left = c > 0 ? grid[c - 1][r].type : -1
                let up = r > 0 ? grid[c][r - 1].type : -1
                guard tile.type == left || tile.type == up, Double.random(in: 0..<1) < chance else { continue }
                tile.type = (0..<colors).filter { $0 != left && $0 != up }.randomElement() ?? tile.type
            }
        }
    }

    /// Give a board with no matching neighbours exactly one pair: copy one treasure's colour onto its right-hand neighbour.
    private func plantPair() {
        let c = Int.random(in: 0..<(n - 1)), r = Int.random(in: 0..<n)
        grid[c + 1][r].type = grid[c][r].type
    }

    private func makeTile() -> Tile {
        defer { nextID += 1 }
        return Tile(id: nextID, type: Int.random(in: 0..<colors))
    }

    subscript(cell: Cell) -> Tile { grid[cell.c][cell.r] }

    func contains(_ cell: Cell) -> Bool { cell.c >= 0 && cell.c < n && cell.r >= 0 && cell.r < n }

    var rockCount: Int { grid.joined().filter { $0.rock }.count }
    var bombCount: Int { grid.joined().filter { $0.bomb }.count }
    var keyCount: Int { grid.joined().filter { $0.key }.count }
    var gooCount: Int { grid.joined().filter { $0.goo }.count }

    /// Does a chain this long earn a bomb? (Only if the board isn't already full of them.)
    func earnsBomb(chainLength: Int, needed: Int) -> Bool { chainLength >= needed && bombCount < maxBombs }

    // MARK: - Finding moves

    /// Two neighbouring matching treasures (never rubble), if there are any
    func findPair() -> [Cell]? {
        func match(_ a: Tile, _ b: Tile) -> Bool { a.plain && b.plain && a.type == b.type }
        for c in 0..<n {
            for r in 0..<n {
                if c < n - 1, match(grid[c][r], grid[c + 1][r]) { return [Cell(c: c, r: r), Cell(c: c + 1, r: r)] }
                if r < n - 1, match(grid[c][r], grid[c][r + 1]) { return [Cell(c: c, r: r), Cell(c: c, r: r + 1)] }
            }
        }
        return nil
    }

    /// Make sure he's never stuck: re-roll the treasures until a move exists.
    /// Returns true if it had to change any colours (so the scene knows to redraw them).
    @discardableResult
    func ensureMove() -> Bool {
        var changed = false
        // Re-colouring can never help if no two ordinary treasures even touch (a board that is mostly rubble, say a
        // chequerboard of it from a hand-made layout): the loop below would spin forever. Free one pair first.
        if !hasRoomForAPair { freeAPair(); changed = true }
        while findPair() == nil {
            for tile in grid.joined() where tile.plain { tile.type = Int.random(in: 0..<colors) }
            changed = true
        }
        return changed
    }

    /// Are there two neighbouring cells that are both ordinary treasures? (If not, no colouring can make a move.)
    private var hasRoomForAPair: Bool {
        for c in 0..<n {
            for r in 0..<n where grid[c][r].plain {
                if c < n - 1, grid[c + 1][r].plain { return true }
                if r < n - 1, grid[c][r + 1].plain { return true }
            }
        }
        return false
    }

    /// Turn two neighbouring cells back into ordinary treasures (rubble crumbles, a bomb, key or goo is wiped off).
    /// Only reached from a hand-made layout; with the usual caps on rubble, goo, bombs and keys a pair always fits.
    private func freeAPair() {
        let c = Int.random(in: 0..<(n - 1)), r = Int.random(in: 0..<n)
        for t in [grid[c][r], grid[c + 1][r]] { t.rock = false; t.bomb = false; t.key = false; t.goo = false }
    }

    // MARK: - Clearing

    /// Every treasure of one colour (what a square grabs). Rubble is never included.
    func cells(ofType type: Int) -> [Cell] {
        var all: [Cell] = []
        for c in 0..<n { for r in 0..<n where grid[c][r].plain && grid[c][r].type == type { all.append(Cell(c: c, r: r)) } }
        return all
    }

    /// Clear a chain: rubble touching (up/down/left/right) any cleared dot cracks open too,
    /// then gravity pulls the survivors down and new treasures fill the gaps from above.
    /// `bombAt`: instead of clearing that cell (it must be in the chain), turn it into a bomb.
    func clear(_ chosen: [Cell], bombAt: Cell? = nil) -> ClearResult {
        var cells: [Cell] = []
        var seen = Set<Cell>()
        for cell in chosen where seen.insert(cell).inserted { cells.append(cell) }   // a square visits a cell twice

        let chainCount = cells.count
        for cell in cells.prefix(chainCount) {
            for (dc, dr) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
                let nb = Cell(c: cell.c + dc, r: cell.r + dr)
                guard contains(nb), self[nb].rock, seen.insert(nb).inserted else { continue }
                cells.append(nb)
            }
        }

        let touched = cells                          // everything the chain and its cracked rubble reached, bomb cell included
        var bomb: Tile?
        if let at = bombAt, cells.contains(at) {
            cells.removeAll { $0 == at }          // the bomb stays on the board...
            bomb = self[at]
            bomb?.bomb = true                     // ...and falls with its column like any survivor
        }
        // Goo next to anything that cleared (the chain or the rubble it cracked) gets wiped off.
        // Work it out BEFORE gravity moves things around. The goo-covered treasure itself stays.
        var cleaned: [Tile] = []
        for cell in touched {
            for (dc, dr) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
                let nb = Cell(c: cell.c + dc, r: cell.r + dr)
                guard contains(nb), self[nb].goo else { continue }
                self[nb].goo = false
                cleaned.append(self[nb])
            }
        }
        var result = remove(cells)
        result.cracked = result.removed.filter { $0.tile.rock }.count     // rubble can't be chained, so these were all cracked
        result.newBomb = bomb
        result.cleaned = cleaned
        return result
    }

    /// Tap a bomb: it and everything in the 3x3 around it (rubble included) goes.
    /// Other bombs caught in the blast just clear; they don't set each other off.
    func detonate(at cell: Cell) -> ClearResult {
        var cells: [Cell] = []
        for dc in -1...1 {
            for dr in -1...1 {
                let nb = Cell(c: cell.c + dc, r: cell.r + dr)
                if contains(nb), !self[nb].key { cells.append(nb) }     // a blast never destroys a key
            }
        }
        var result = remove(cells)
        result.cracked = result.removed.filter { $0.tile.rock }.count
        return result
    }

    /// Take these cells off the board, let each column fall, refill from above, and make sure a move exists.
    private func remove(_ cells: [Cell]) -> ClearResult {
        var result = ClearResult()
        result.removed = cells.map { (cell: $0, tile: self[$0]) }

        let gone = Set(cells)
        // is a key still waiting on the board once these cells are gone?
        var haveKey = (0..<n).contains { c in (0..<n).contains { r in grid[c][r].key && !gone.contains(Cell(c: c, r: r)) } }
        for c in 0..<n {
            let keep = (0..<n).filter { !gone.contains(Cell(c: c, r: $0)) }.map { grid[c][$0] }
            let missing = n - keep.count
            let fresh = (0..<missing).map { _ in makeTile() }
            // Sometimes a new treasure is a key. Never when one is already waiting, and never straight into
            // the bottom row (that would open the chest before he even sees the key).
            for (i, tile) in fresh.enumerated() where !haveKey && keyChance > 0 && !(missing == n && i == n - 1) {
                if Double.random(in: 0..<1) < keyChance { tile.key = true; haveKey = true }
            }
            grid[c] = fresh + keep
            for (i, tile) in fresh.enumerated() {
                result.spawned.append(Spawn(tile: tile, cell: Cell(c: c, r: i), offset: i - missing))
            }
        }
        // Wait until every column has landed. Only the new arrivals can change,
        // and going bottom-up means the treasure underneath is already final.
        if refillScatter > 0 {
            for spawn in result.spawned.reversed() where spawn.tile.plain {
                let c = spawn.cell.c, r = spawn.cell.r
                var nearby: [Int] = []
                if r + 1 < n, grid[c][r+1].plain { nearby.append(grid[c][r+1].type) }
                for x in [c-1, c+1] where grid.indices.contains(x) && grid[x][r].plain {
                    nearby.append(grid[x][r].type)
                }
                guard nearby.contains(spawn.tile.type), Double.random(in: 0..<1) < refillScatter else { continue }
                spawn.tile.type = (0..<colors).filter { !nearby.contains($0) }.randomElement() ?? spawn.tile.type
            }
        }
        result.rerolled = ensureMove()
        return result
    }

    // MARK: - Keys

    /// Any key that has dropped to the bottom row opens its chest: the key is used up and the column refills.
    /// Returns nil when no key is down there yet. (The scene calls this once everything has landed.)
    func collectKeys() -> ClearResult? {
        let cells = (0..<n).map { Cell(c: $0, r: n - 1) }.filter { self[$0].key }
        guard !cells.isEmpty else { return nil }
        return remove(cells)
    }

    // MARK: - Boss scramble

    /// A boss re-deals the treasures: the ordinary ones trade colours around (the same colours, new places), so the board
    /// looks shuffled. Rubble, bombs, keys and goo stay put, and so does anything in `avoiding` (a chain being dragged).
    /// Returns the cells whose colour changed. Never leaves him stuck (`ensureMove`).
    @discardableResult
    func scramble(avoiding: [Cell] = []) -> [Cell] {
        var cells: [Cell] = []
        for c in 0..<n {
            for r in 0..<n where grid[c][r].plain && !avoiding.contains(Cell(c: c, r: r)) { cells.append(Cell(c: c, r: r)) }
        }
        let before = cells.map { self[$0].type }
        guard Set(before).count > 1 else { return [] }               // all one colour: nothing to shuffle
        var dealt = before
        for _ in 0..<8 {                                              // a shuffle can land on the same order: try again
            dealt.shuffle()
            if dealt != before { break }
        }
        for (cell, type) in zip(cells, dealt) { self[cell].type = type }
        ensureMove()
        return zip(cells, before).filter { self[$0.0].type != $0.1 }.map { $0.0 }
    }

    // MARK: - Bat boss swap

    /// The bat boss swaps two ordinary treasures of different colours (they trade colours). Returns the two cells,
    /// or nil if there is nothing to swap. Avoids the chain being dragged. Never leaves him stuck.
    @discardableResult
    func swapTwo(avoiding: [Cell] = []) -> (Cell, Cell)? {
        var free: [Cell] = []
        for c in 0..<n {
            for r in 0..<n where grid[c][r].plain && !avoiding.contains(Cell(c: c, r: r)) { free.append(Cell(c: c, r: r)) }
        }
        free.shuffle()
        guard let a = free.first, let b = free.first(where: { self[$0].type != self[a].type }) else { return nil }
        let t = self[a].type
        self[a].type = self[b].type
        self[b].type = t
        ensureMove()
        return (a, b)
    }

    // MARK: - Ghost boss

    /// The ghost boss hides up to `count` ordinary treasures for one move. They are still there (and still
    /// chainable), just faint. Returns the cells hidden.
    @discardableResult
    func ghostify(count: Int, avoiding: [Cell] = []) -> [Cell] {
        var free: [Cell] = []
        for c in 0..<n {
            for r in 0..<n where grid[c][r].plain && !grid[c][r].ghosted && !avoiding.contains(Cell(c: c, r: r)) { free.append(Cell(c: c, r: r)) }
        }
        free.shuffle()
        let picked = Array(free.prefix(max(0, count)))
        for cell in picked { self[cell].ghosted = true }
        return picked
    }

    /// The move is over: everything the ghost hid comes back. Returns the tiles that were hidden.
    @discardableResult
    func revealGhosts() -> [Tile] {
        let hidden = grid.joined().filter { $0.ghosted }
        hidden.forEach { $0.ghosted = false }
        return Array(hidden)
    }

    // MARK: - Slime boss goo

    /// The slime boss covers up to `count` ordinary treasures in goo (never over `maxGoo`, never the chain
    /// being dragged). They can't be chained until a neighbouring clear wipes the goo off. Returns the cells covered.
    @discardableResult
    func addGoo(count: Int, avoiding: [Cell] = []) -> [Cell] {
        var free: [Cell] = []
        for c in 0..<n {
            for r in 0..<n where grid[c][r].plain && !avoiding.contains(Cell(c: c, r: r)) { free.append(Cell(c: c, r: r)) }
        }
        free.shuffle()
        let picked = Array(free.prefix(max(0, min(count, maxGoo - gooCount))))
        for cell in picked { self[cell].goo = true }
        ensureMove()
        return picked
    }

    // MARK: - Boss rubble

    /// Turn up to `count` treasures into rubble, skipping `avoiding` (the chain being dragged)
    /// and never going over `maxRocks`. Returns the cells that changed.
    @discardableResult
    func addRubble(count: Int, avoiding: [Cell] = []) -> [Cell] {
        var free: [Cell] = []
        for c in 0..<n {
            for r in 0..<n where grid[c][r].plain && !avoiding.contains(Cell(c: c, r: r)) { free.append(Cell(c: c, r: r)) }
        }
        free.shuffle()
        let picked = Array(free.prefix(max(0, min(count, maxRocks - rockCount))))
        for cell in picked { self[cell].rock = true }
        ensureMove()
        return picked
    }
}
