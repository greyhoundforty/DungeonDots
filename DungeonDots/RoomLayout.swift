import Foundation

/// A hand-designed board ("Room editor for Dad"). Pure Foundation, so it is unit tested like the other rules.
///
/// It is a small JSON file Dad can write by hand or make with `web/editor.html`:
///
///     { "name": "Heart", "room": 3,
///       "rows": ["001100",
///                "012210",
///                "0122R0",
///                "B1221K",
///                "001100",
///                "000000"] }
///
/// `room` is the room number the board is used in. `rows` has one string per board row (top first), one
/// character per column. The characters are:
///   `0`-`5`  a treasure (the same numbers as `Palette.items`: 0 potion, 1 gem, 2 slime, 3 coin, 4 mushroom, 5 moon)
///   `R`      rubble (cracks when a treasure next to it clears)
///   `B`      a bomb (tap it to clear the 3x3 around it)
///   `K`      a key (drop it to the bottom row for a bonus chest)
/// Room 1 only has colours 0-2, rooms 2-3 colours 0-3, rooms 4-12 have 0-4 and rooms 13+ have 0-5. After the first move the board fills
/// in with random treasures as usual. Light-puzzle boss rooms ignore custom boards.
struct RoomLayout: Codable, Equatable {
    var name: String?
    var room: Int
    var rows: [String]

    enum LayoutError: Error, Equatable, CustomStringConvertible {
        case notJSON
        case badRoom
        case wrongRowCount(Int)
        case wrongRowLength(row: Int, length: Int)
        case badCharacter(row: Int, column: Int, character: Character)
        case colourNotInRoom(row: Int, column: Int, colour: Int, available: Int)

        /// Plain-English reason, for the editor and the logs
        var description: String {
            switch self {
            case .notJSON: return "not valid room JSON"
            case .badRoom: return "\"room\" must be 1 or more"
            case .wrongRowCount(let n): return "needs one row per board row, found \(n)"
            case .wrongRowLength(let r, let l): return "row \(r + 1) has \(l) characters, expected one per column"
            case .badCharacter(let r, let c, let ch): return "row \(r + 1), column \(c + 1): '\(ch)' isn't 0-5, R, B or K"
            case .colourNotInRoom(let r, let c, let colour, let n):
                return "row \(r + 1), column \(c + 1): treasure \(colour) isn't in this room (it only has 0-\(n - 1))"
            }
        }
    }

    /// How many treasure types a room uses (the same rule as `GameScene.startLevel`).
    static func colours(forRoom room: Int) -> Int { room == 1 ? 3 : (room < 4 ? 4 : (room < 13 ? 5 : 6)) }

    /// Read a layout from JSON data and check its shape (not the colours: that needs the room, see `tiles`).
    static func parse(_ data: Data, n: Int) throws -> RoomLayout {
        guard let layout = try? JSONDecoder().decode(RoomLayout.self, from: data) else { throw LayoutError.notJSON }
        guard layout.room >= 1 else { throw LayoutError.badRoom }
        _ = try layout.tiles(n: n)
        return layout
    }

    /// The board as saveable tiles (`tiles[col][row]`, like `Board.grid`), or the first thing that is wrong with it.
    func tiles(n: Int) throws -> [[TileSnapshot]] {
        guard rows.count == n else { throw LayoutError.wrongRowCount(rows.count) }
        let available = Self.colours(forRoom: room)
        var out = Array(repeating: Array(repeating: TileSnapshot(type: 0, flags: 0), count: n), count: n)
        for (r, row) in rows.enumerated() {
            let chars = Array(row)
            guard chars.count == n else { throw LayoutError.wrongRowLength(row: r, length: chars.count) }
            for (c, ch) in chars.enumerated() {
                switch ch {
                case "0"..."5":
                    let colour = Int(String(ch))!
                    guard colour < available else {
                        throw LayoutError.colourNotInRoom(row: r, column: c, colour: colour, available: available)
                    }
                    out[c][r] = TileSnapshot(type: colour, flags: 0)
                case "R", "r": out[c][r] = TileSnapshot(type: 0, flags: TileSnapshot.rock)
                case "B", "b": out[c][r] = TileSnapshot(type: 0, flags: TileSnapshot.bomb)
                case "K", "k": out[c][r] = TileSnapshot(type: 0, flags: TileSnapshot.key)
                default: throw LayoutError.badCharacter(row: r, column: c, character: ch)
                }
            }
        }
        return out
    }
}

/// Dad's boards, read from a folder (the app's Documents/Rooms, which shows up in the Files app).
enum RoomLayouts {
    /// A valid board and the file it came from (the file name is how a parent's on/off switch finds it)
    struct Entry: Equatable {
        var file: String
        var layout: RoomLayout
    }

    /// Every valid `*.json` layout in `folder`, in file-name order, each with its file name. Files that don't
    /// parse are skipped (and named in `skipped`, so a typo is easy to find). The settings list shows these.
    static func entries(from folder: URL, n: Int) -> (entries: [Entry], skipped: [String]) {
        let files = ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension.lowercased() == "json" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        var entries: [Entry] = []
        var skipped: [String] = []
        for file in files {
            guard let data = try? Data(contentsOf: file), let layout = try? RoomLayout.parse(data, n: n) else {
                skipped.append(file.lastPathComponent)
                continue
            }
            entries.append(Entry(file: file.lastPathComponent, layout: layout))
        }
        return (entries, skipped)
    }

    /// Every valid, switched-on layout in `folder`, by room number. If two files claim a room, the later file
    /// name wins. A board in `disabled` (a parent switched it off) is left out BEFORE that choice, so turning
    /// off the later file hands the room back to the earlier one.
    static func load(from folder: URL, n: Int, disabled: Set<String> = []) -> (layouts: [Int: RoomLayout], skipped: [String]) {
        let found = entries(from: folder, n: n)
        var layouts: [Int: RoomLayout] = [:]
        for entry in found.entries where !disabled.contains(entry.file) {
            layouts[entry.layout.room] = entry.layout
        }
        return (layouts, found.skipped)
    }

    /// The app's Documents/Rooms folder
    static var folder: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("Rooms")
    }
}

#if DEBUG
extension RoomLayouts {
    /// The file name the UI tests' board is written under. It sorts last, and the later file wins a room, so while it
    /// exists it overrides any real board for the same room (which is what a test wants). A normal launch deletes it
    /// before the scene loads, so it never reaches real play.
    static let testBoardFile = "zz-ui-test.json"

    /// Debug only. The UI tests pass a board as JSON in the launch environment (`DD_TEST_BOARD`) so they don't depend
    /// on whatever happens to be in a simulator's Documents/Rooms: it is written there. With no JSON (any normal
    /// launch) a leftover test board is removed, so it never lingers in the settings list. Other boards are untouched.
    static func applyTestBoard(json: String?, in folder: URL = RoomLayouts.folder) {
        let file = folder.appendingPathComponent(testBoardFile)
        if let json {
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try? Data(json.utf8).write(to: file)
        } else {
            try? FileManager.default.removeItem(at: file)
        }
    }
}
#endif
