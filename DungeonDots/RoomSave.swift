import Foundation

/// One tile as it is saved: its colour plus a bit-set for the special states.
/// Pure data (no SpriteKit), so it can be unit tested and written as JSON.
struct TileSnapshot: Codable, Equatable {
    var type: Int
    var flags: Int

    // Bit positions in `flags`
    static let rock = 1, bomb = 2, key = 4, goo = 8, ghosted = 16
    static let allFlags = rock | bomb | key | goo | ghosted
}

/// Everything needed to put a half-played room back: the grid, the monster's health and the move count.
/// If the app is closed mid-room (or he's pulled away by a phone call), the room is just as he left it.
struct RoomSnapshot: Codable, Equatable {
    var version = 1
    var level: Int
    var colors: Int
    var hp: Int
    var maxHp: Int
    var moves: Int
    var weak: Int                    // a boss's hated treasure, so the x3 bubble stays the same
    var tiles: [[TileSnapshot]]      // tiles[col][row], like Board.grid
    var regained: Int?               // hp the monster has healed so far in this room (`Recovery`), so its cap survives a relaunch; nil in older saves

    /// Is this snapshot safe to load into a room of this shape? Anything odd (an old version, a different
    /// grid size, an out-of-range colour) is rejected so a bad save can never break the board.
    func isValid(level: Int, n: Int, colors: Int, maxHp: Int) -> Bool {
        // Before moons, later boards had five colours. Keep every saved tile and
        // introduce the sixth only on refills. Validate against the original palette.
        let legacy = level >= 13 && self.colors == 5 && colors == 6
        guard version == 1, self.level == level, self.colors == colors || legacy, self.maxHp == maxHp else { return false }
        guard hp > 0, hp <= maxHp, moves >= 0, weak >= 0, weak < max(1, self.colors) else { return false }
        guard (regained ?? 0) >= 0 else { return false }
        guard tiles.count == n else { return false }
        for column in tiles {
            guard column.count == n else { return false }
            for t in column {
                guard t.type >= 0, t.type < self.colors, t.flags & ~TileSnapshot.allFlags == 0 else { return false }
            }
        }
        return true
    }
}

/// Reads and writes the single saved room in UserDefaults (key `dd-room`, JSON).
enum RoomSave {
    static let key = "dd-room"

    static func write(_ snapshot: RoomSnapshot, to defaults: UserDefaults = .standard) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: key)
    }

    /// The saved room, or nil if there isn't one or it can't be read.
    static func read(from defaults: UserDefaults = .standard) -> RoomSnapshot? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(RoomSnapshot.self, from: data)
    }

    /// Forget the saved room (a fresh room started, or the room was won).
    static func clear(from defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: key)
    }
}

extension Board {
    /// The grid as saveable data.
    func snapshotTiles() -> [[TileSnapshot]] {
        grid.map { column in
            column.map { t in
                var f = 0
                if t.rock { f |= TileSnapshot.rock }
                if t.bomb { f |= TileSnapshot.bomb }
                if t.key { f |= TileSnapshot.key }
                if t.goo { f |= TileSnapshot.goo }
                if t.ghosted { f |= TileSnapshot.ghosted }
                return TileSnapshot(type: t.type, flags: f)
            }
        }
    }

    /// Overwrite this (freshly made) board with saved tiles. The tile objects and ids stay, only their
    /// colour and flags change, so the scene's pictures still match. Then make sure a move exists.
    /// Returns false (and changes nothing) if the saved grid doesn't fit.
    @discardableResult
    func restore(_ tiles: [[TileSnapshot]]) -> Bool {
        guard tiles.count == n, tiles.allSatisfy({ $0.count == n }),
              tiles.joined().allSatisfy({ $0.type >= 0 && $0.type < colors }) else { return false }
        for c in 0..<n {
            for r in 0..<n {
                let s = tiles[c][r], t = grid[c][r]
                t.type = s.type
                t.rock = s.flags & TileSnapshot.rock != 0
                t.bomb = s.flags & TileSnapshot.bomb != 0
                t.key = s.flags & TileSnapshot.key != 0
                t.goo = s.flags & TileSnapshot.goo != 0
                t.ghosted = s.flags & TileSnapshot.ghosted != 0
            }
        }
        _ = ensureMove()
        return true
    }
}
