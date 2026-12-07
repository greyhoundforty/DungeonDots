import XCTest
@testable import DungeonDots

/// The parent's on/off switches for Dad's boards, and the picture each board gets in settings.
final class BoardSwitchesTests: XCTestCase {
    private let n = 6
    private func rows(_ fill: String = "0") -> [String] { Array(repeating: String(repeating: Character(fill), count: n), count: n) }
    private func json(room: Int, name: String = "t", rows: [String]) -> Data {
        let list = rows.map { "\"\($0)\"" }.joined(separator: ",")
        return Data("{\"name\":\"\(name)\",\"room\":\(room),\"rows\":[\(list)]}".utf8)
    }
    private func makeFolder() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("boards-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
    /// A throwaway UserDefaults, so tests never touch the real saved settings
    private func scratchDefaults() -> UserDefaults {
        let suite = "board-switches-\(UUID().uuidString)"
        let d = UserDefaults(suiteName: suite)!
        addTeardownBlock { d.removePersistentDomain(forName: suite) }
        return d
    }

    func testEveryBoardStartsOn() {
        let s = BoardSwitches()
        XCTAssertTrue(s.isOn("heart.json"))
    }

    func testToggleSwitchesOneBoardOffAndBackOn() {
        var s = BoardSwitches()
        s.toggle("heart.json")
        XCTAssertFalse(s.isOn("heart.json"))
        XCTAssertTrue(s.isOn("other.json"))      // others are untouched
        s.toggle("heart.json")
        XCTAssertTrue(s.isOn("heart.json"))
    }

    func testSavesAndLoads() {
        let d = scratchDefaults()
        var s = BoardSwitches()
        s.toggle("b.json"); s.toggle("a.json")
        s.save(d)
        let back = BoardSwitches.load(d)
        XCTAssertEqual(back, s)
        XCTAssertFalse(back.isOn("a.json"))
        XCTAssertTrue(BoardSwitches.load(scratchDefaults()).disabled.isEmpty, "nothing saved means everything is on")
    }

    func testWrongSavedValueMeansEverythingIsOn() {
        let d = scratchDefaults()
        d.set("not a list", forKey: BoardSwitches.defaultsKey)      // e.g. a corrupted or older value
        XCTAssertTrue(BoardSwitches.load(d).disabled.isEmpty)
    }

    func testEntriesKeepFileNamesInOrderAndSkipBadFiles() throws {
        let dir = try makeFolder()
        defer { try? FileManager.default.removeItem(at: dir) }
        try json(room: 4, name: "Second", rows: rows()).write(to: dir.appendingPathComponent("b.json"))
        try json(room: 2, name: "First", rows: rows()).write(to: dir.appendingPathComponent("a.json"))
        try Data("{ broken".utf8).write(to: dir.appendingPathComponent("c.json"))
        let result = RoomLayouts.entries(from: dir, n: n)
        XCTAssertEqual(result.entries.map(\.file), ["a.json", "b.json"])
        XCTAssertEqual(result.entries.map(\.layout.room), [2, 4])
        XCTAssertEqual(result.skipped, ["c.json"])
    }

    func testSwitchedOffBoardIsNotLoaded() throws {
        let dir = try makeFolder()
        defer { try? FileManager.default.removeItem(at: dir) }
        try json(room: 2, rows: rows()).write(to: dir.appendingPathComponent("a.json"))
        try json(room: 3, rows: rows("1")).write(to: dir.appendingPathComponent("b.json"))
        let loaded = RoomLayouts.load(from: dir, n: n, disabled: ["a.json"])
        XCTAssertEqual(loaded.layouts.keys.sorted(), [3])
    }

    func testTurningOffTheLaterBoardLetsTheEarlierOneHaveTheRoom() throws {
        let dir = try makeFolder()
        defer { try? FileManager.default.removeItem(at: dir) }
        try json(room: 2, rows: rows("0")).write(to: dir.appendingPathComponent("a.json"))
        try json(room: 2, rows: rows("1")).write(to: dir.appendingPathComponent("b.json"))
        XCTAssertEqual(RoomLayouts.load(from: dir, n: n).layouts[2]?.rows.first, "111111")                         // later wins
        XCTAssertEqual(RoomLayouts.load(from: dir, n: n, disabled: ["b.json"]).layouts[2]?.rows.first, "000000")   // earlier takes over
    }

    func testPreviewMapsEveryCharacterToAPicture() throws {
        var r = rows()
        r[0] = "12RBK0"
        let layout = try RoomLayout.parse(json(room: 5, rows: r), n: n)
        let top = layout.preview(n: n)[0]            // preview is row-major, top row first
        XCTAssertEqual(top, [.treasure(1), .treasure(2), .rubble, .bomb, .key, .treasure(0)])
        XCTAssertEqual(layout.preview(n: n).count, n)
        XCTAssertTrue(layout.preview(n: n).allSatisfy { $0.count == n })
    }

    func testPreviewOfABrokenLayoutIsEmptyNotACrash() {
        let bad = RoomLayout(name: nil, room: 1, rows: ["0"])
        XCTAssertTrue(bad.preview(n: n).isEmpty)
    }
}

/// Debug-only helper the UI tests use: they pass a board as JSON in the launch environment and the app writes it
/// into Documents/Rooms, and a normal launch removes it again so it never lingers on a simulator.
final class TestBoardSeedTests: XCTestCase {
    private func folder() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("seed-\(UUID().uuidString)")
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        return dir
    }
    private let json = #"{"name":"UI Test Board","room":2,"rows":["003300","032230","322223","322223","032230","003300"]}"#

    func testWritesTheBoardWhenGivenJSONAndItLoads() throws {
        let dir = try folder()
        RoomLayouts.applyTestBoard(json: json, in: dir)
        let loaded = RoomLayouts.entries(from: dir, n: 6)
        XCTAssertEqual(loaded.entries.map(\.file), [RoomLayouts.testBoardFile])
        XCTAssertEqual(loaded.entries.first?.layout.name, "UI Test Board")
        XCTAssertEqual(loaded.entries.first?.layout.room, 2)
    }

    func testRemovesItAgainWhenThereIsNoJSON() throws {
        let dir = try folder()
        RoomLayouts.applyTestBoard(json: json, in: dir)
        RoomLayouts.applyTestBoard(json: nil, in: dir)
        XCTAssertTrue(RoomLayouts.entries(from: dir, n: 6).entries.isEmpty)
    }

    func testNothingToRemoveIsFine() throws {
        RoomLayouts.applyTestBoard(json: nil, in: try folder())      // the folder doesn't even exist: no crash
    }

    func testOtherBoardsAreLeftAlone() throws {
        let dir = try folder()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try Data(json.utf8).write(to: dir.appendingPathComponent("heart.json"))
        RoomLayouts.applyTestBoard(json: nil, in: dir)
        XCTAssertEqual(RoomLayouts.entries(from: dir, n: 6).entries.map(\.file), ["heart.json"])
    }
}
