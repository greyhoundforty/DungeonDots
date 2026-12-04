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
    var rerolled = false                           // ensureMove had to re-colour the board
}

final class Board {
    let n: Int                  // the board is n x n
    let colors: Int             // how many treasure types are in play
    let maxRocks: Int           // never more rubble than this
    let maxBombs: Int           // never more bombs waiting on the board than this

    /// grid[col][row]; row 0 is the top. Always full: clearing and refilling happen in one step.
    private(set) var grid: [[Tile]] = []
    private var nextID = 0

    init(n: Int, colors: Int, maxRocks: Int, maxBombs: Int = 3) {
        self.n = n
        self.colors = colors
        self.maxRocks = maxRocks
        self.maxBombs = maxBombs
        grid = (0..<n).map { _ in (0..<n).map { _ in makeTile() } }
        ensureMove()
    }

    private func makeTile() -> Tile {
        defer { nextID += 1 }
        return Tile(id: nextID, type: Int.random(in: 0..<colors))
    }

    subscript(cell: Cell) -> Tile { grid[cell.c][cell.r] }

    func contains(_ cell: Cell) -> Bool { cell.c >= 0 && cell.c < n && cell.r >= 0 && cell.r < n }

    var rockCount: Int { grid.joined().filter { $0.rock }.count }
    var bombCount: Int { grid.joined().filter { $0.bomb }.count }

    /// Does a chain this long earn a bomb? (Only if the board isn't already full of them.)
    func earnsBomb(chainLength: Int, needed: Int) -> Bool { chainLength >= needed && bombCount < maxBombs }

    // MARK: - Finding moves

    /// Two neighbouring matching treasures (never rubble), if there are any
    func findPair() -> [Cell]? {
        func match(_ a: Tile, _ b: Tile) -> Bool { !a.rock && !b.rock && !a.bomb && !b.bomb && a.type == b.type }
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
        while findPair() == nil {
            for tile in grid.joined() where !tile.rock && !tile.bomb { tile.type = Int.random(in: 0..<colors) }
            changed = true
        }
        return changed
    }

    // MARK: - Clearing

    /// Every treasure of one colour (what a square grabs). Rubble is never included.
    func cells(ofType type: Int) -> [Cell] {
        var all: [Cell] = []
        for c in 0..<n { for r in 0..<n where !grid[c][r].rock && !grid[c][r].bomb && grid[c][r].type == type { all.append(Cell(c: c, r: r)) } }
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

        var bomb: Tile?
        if let at = bombAt, cells.contains(at) {
            cells.removeAll { $0 == at }          // the bomb stays on the board...
            bomb = self[at]
            bomb?.bomb = true                     // ...and falls with its column like any survivor
        }
        var result = remove(cells)
        result.cracked = result.removed.filter { $0.tile.rock }.count     // rubble can't be chained, so these were all cracked
        result.newBomb = bomb
        return result
    }

    /// Tap a bomb: it and everything in the 3x3 around it (rubble included) goes.
    /// Other bombs caught in the blast just clear; they don't set each other off.
    func detonate(at cell: Cell) -> ClearResult {
        var cells: [Cell] = []
        for dc in -1...1 {
            for dr in -1...1 {
                let nb = Cell(c: cell.c + dc, r: cell.r + dr)
                if contains(nb) { cells.append(nb) }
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
        for c in 0..<n {
            let keep = (0..<n).filter { !gone.contains(Cell(c: c, r: $0)) }.map { grid[c][$0] }
            let missing = n - keep.count
            let fresh = (0..<missing).map { _ in makeTile() }
            grid[c] = fresh + keep
            for (i, tile) in fresh.enumerated() {
                result.spawned.append(Spawn(tile: tile, cell: Cell(c: c, r: i), offset: i - missing))
            }
        }
        result.rerolled = ensureMove()
        return result
    }

    // MARK: - Boss rubble

    /// Turn up to `count` treasures into rubble, skipping `avoiding` (the chain being dragged)
    /// and never going over `maxRocks`. Returns the cells that changed.
    @discardableResult
    func addRubble(count: Int, avoiding: [Cell] = []) -> [Cell] {
        var free: [Cell] = []
        for c in 0..<n {
            for r in 0..<n where !grid[c][r].rock && !grid[c][r].bomb && !avoiding.contains(Cell(c: c, r: r)) { free.append(Cell(c: c, r: r)) }
        }
        free.shuffle()
        let picked = Array(free.prefix(max(0, min(count, maxRocks - rockCount))))
        for cell in picked { self[cell].rock = true }
        ensureMove()
        return picked
    }
}
