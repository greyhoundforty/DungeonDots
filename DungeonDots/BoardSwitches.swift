import Foundation

/// Which of Dad's boards a parent has switched OFF in settings. Pure Foundation, so it is unit tested.
///
/// We remember the boards that are off, not the ones that are on. That way a board Dad adds later is on by
/// default, and a fresh install (nothing saved) has every board on, exactly like before this switch existed.
/// A board is identified by its file name (`heart.json`), because that is the one thing about a board that
/// stays put while its name or room number are edited.
struct BoardSwitches: Equatable {
    /// File names of the boards that are switched off
    private(set) var disabled: Set<String> = []

    static let defaultsKey = "dd-boards-off"

    init(disabled: Set<String> = []) { self.disabled = disabled }

    /// Is this board used in its room? (Every board is, until a parent switches it off.)
    func isOn(_ file: String) -> Bool { !disabled.contains(file) }

    /// Flip one board on <-> off
    mutating func toggle(_ file: String) {
        if disabled.contains(file) { disabled.remove(file) } else { disabled.insert(file) }
    }

    /// Read the saved switches. Nothing saved (or something that isn't a list of names) means everything is on.
    static func load(_ defaults: UserDefaults = .standard) -> BoardSwitches {
        BoardSwitches(disabled: Set(defaults.stringArray(forKey: defaultsKey) ?? []))
    }

    /// Remember the switches for next launch (sorted, so the saved value is stable)
    func save(_ defaults: UserDefaults = .standard) {
        defaults.set(disabled.sorted(), forKey: Self.defaultsKey)
    }
}

/// One square of a board's little picture in settings. A picture, not text, so it needs no reading.
enum BoardPreviewCell: Equatable {
    case treasure(Int)   // 0-4, the same numbers as `Palette.items`
    case rubble
    case bomb
    case key
}

extension RoomLayout {
    /// The board as rows of picture cells (row-major, top row first), for the small preview in settings.
    /// A layout that doesn't fit an `n` x `n` board gives an empty picture rather than crashing.
    func preview(n: Int) -> [[BoardPreviewCell]] {
        guard let tiles = try? tiles(n: n) else { return [] }
        // `tiles` is [col][row]; a picture reads row by row, so flip it
        return (0..<n).map { r in
            (0..<n).map { c in
                let t = tiles[c][r]
                if t.flags & TileSnapshot.rock != 0 { return .rubble }
                if t.flags & TileSnapshot.bomb != 0 { return .bomb }
                if t.flags & TileSnapshot.key != 0 { return .key }
                return .treasure(t.type)
            }
        }
    }
}
