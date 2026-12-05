import XCTest
@testable import DungeonDots

final class RoomLayoutTests: XCTestCase {
    private let n = 6
    private func rows(_ fill: String = "0") -> [String] { Array(repeating: String(repeating: Character(fill), count: n), count: n) }
    private func json(room: Int, rows: [String]) -> Data {
        let list = rows.map { "\"\($0)\"" }.joined(separator: ",")
        return Data("{\"name\":\"t\",\"room\":\(room),\"rows\":[\(list)]}".utf8)
    }

    func testParsesAndMapsRowsToColumns() throws {
        var r = rows()
        r[0] = "12R0BK"          // top row
        let layout = try RoomLayout.parse(json(room: 5, rows: r), n: n)
        let t = try layout.tiles(n: n)
        // tiles[col][row]: the top row is row 0
        XCTAssertEqual(t[0][0], TileSnapshot(type: 1, flags: 0))
        XCTAssertEqual(t[1][0], TileSnapshot(type: 2, flags: 0))
        XCTAssertEqual(t[2][0].flags, TileSnapshot.rock)
        XCTAssertEqual(t[4][0].flags, TileSnapshot.bomb)
        XCTAssertEqual(t[5][0].flags, TileSnapshot.key)
        XCTAssertEqual(t[0][1], TileSnapshot(type: 0, flags: 0))
    }

    func testRejectsWrongShape() {
        XCTAssertThrowsError(try RoomLayout.parse(json(room: 1, rows: Array(rows().dropLast())), n: n)) {
            XCTAssertEqual($0 as? RoomLayout.LayoutError, .wrongRowCount(5))
        }
        var r = rows(); r[2] = "000"
        XCTAssertThrowsError(try RoomLayout.parse(json(room: 1, rows: r), n: n)) {
            XCTAssertEqual($0 as? RoomLayout.LayoutError, .wrongRowLength(row: 2, length: 3))
        }
    }

    func testRejectsUnknownCharacterAndBadJSON() {
        var r = rows(); r[1] = "00X000"
        XCTAssertThrowsError(try RoomLayout.parse(json(room: 1, rows: r), n: n)) {
            XCTAssertEqual($0 as? RoomLayout.LayoutError, .badCharacter(row: 1, column: 2, character: "X"))
        }
        XCTAssertThrowsError(try RoomLayout.parse(Data("nope".utf8), n: n))
        XCTAssertThrowsError(try RoomLayout.parse(json(room: 0, rows: rows()), n: n))
    }

    func testColoursMustExistInTheRoom() {
        var r = rows(); r[0] = "300000"      // colour 3 doesn't exist in room 1 (only 0-2)
        XCTAssertThrowsError(try RoomLayout.parse(json(room: 1, rows: r), n: n)) {
            XCTAssertEqual($0 as? RoomLayout.LayoutError, .colourNotInRoom(row: 0, column: 0, colour: 3, available: 3))
        }
        XCTAssertNoThrow(try RoomLayout.parse(json(room: 2, rows: r), n: n))
        XCTAssertEqual(RoomLayout.colours(forRoom: 1), 3)
        XCTAssertEqual(RoomLayout.colours(forRoom: 3), 4)
        XCTAssertEqual(RoomLayout.colours(forRoom: 9), 5)
    }

    func testLoadsAFolderAndSkipsBadFiles() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("rooms-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        try json(room: 2, rows: rows()).write(to: dir.appendingPathComponent("a.json"))
        try json(room: 2, rows: rows("1")).write(to: dir.appendingPathComponent("b.json"))   // later name wins
        try Data("{ broken".utf8).write(to: dir.appendingPathComponent("c.json"))
        try Data("ignored".utf8).write(to: dir.appendingPathComponent("notes.txt"))
        let result = RoomLayouts.load(from: dir, n: n)
        XCTAssertEqual(result.layouts.keys.sorted(), [2])
        XCTAssertEqual(result.layouts[2]?.rows.first, "111111")
        XCTAssertEqual(result.skipped, ["c.json"])
        XCTAssertTrue(RoomLayouts.load(from: dir.appendingPathComponent("missing"), n: n).layouts.isEmpty)
    }

    func testBoardTakesTheLayout() throws {
        var r = rows(); r[5] = "B12000"
        let tiles = try RoomLayout.parse(json(room: 5, rows: r), n: n).tiles(n: n)
        let board = Board(n: n, colors: 5, maxRocks: 3)
        XCTAssertTrue(board.restore(tiles))
        XCTAssertTrue(board.grid[0][5].bomb)
        XCTAssertEqual(board.grid[1][5].type, 1)
        XCTAssertNotNil(board.findPair())
    }
}

/// The example boards shipped in the repo's `rooms/` folder must stay loadable.
final class ExampleRoomsTests: XCTestCase {
    func testEveryExampleRoomParses() throws {
        // #filePath is DungeonDotsTests/RoomLayoutTests.swift, so the repo root is two levels up
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let folder = root.appendingPathComponent("rooms")
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "json" }
        XCTAssertFalse(files.isEmpty)
        for file in files {
            XCTAssertNoThrow(try RoomLayout.parse(Data(contentsOf: file), n: 6), file.lastPathComponent)
        }
    }

    /// Design rule 3 (never stuck): every example board must already have a move on it, and none may claim a
    /// light-puzzle boss room (those ignore boards), or the file would silently do nothing.
    func testEveryExampleBoardHasAMoveAndUsesARealRoom() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let loaded = RoomLayouts.entries(from: root.appendingPathComponent("rooms"), n: 6)
        XCTAssertTrue(loaded.skipped.isEmpty, "skipped: \(loaded.skipped)")
        XCTAssertGreaterThanOrEqual(loaded.entries.count, 7)
        var rooms = Set<Int>()
        for entry in loaded.entries {
            let layout = entry.layout
            XCTAssertTrue(rooms.insert(layout.room).inserted, "\(entry.file) reuses room \(layout.room)")
            XCTAssertFalse(FlowPuzzle.isLightBoss(room: layout.room, bossEvery: 4), "\(entry.file) is a light-boss room")
            let board = Board(n: 6, colors: RoomLayout.colours(forRoom: layout.room), maxRocks: 8)
            XCTAssertTrue(board.restore(try layout.tiles(n: 6)), entry.file)
            XCTAssertNotNil(board.findPair(), "\(entry.file) has no move on it")
        }
    }
}
