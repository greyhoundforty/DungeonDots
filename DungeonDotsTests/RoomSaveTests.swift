import XCTest
@testable import DungeonDots

final class RoomSaveTests: XCTestCase {
    private func makeBoard() -> Board { Board(n: 6, colors: 4, maxRocks: 3) }

    private func snapshot(of board: Board) -> RoomSnapshot {
        RoomSnapshot(level: 3, colors: 4, hp: 20, maxHp: 30, moves: 7, weak: 1, tiles: board.snapshotTiles())
    }

    func testBoardRoundTripKeepsColoursAndFlags() {
        let a = makeBoard()
        a.grid[0][0].rock = true
        a.grid[1][2].bomb = true
        a.grid[3][3].key = true
        a.grid[4][1].goo = true
        a.grid[5][5].ghosted = true
        let b = makeBoard()
        XCTAssertTrue(b.restore(a.snapshotTiles()))
        // ensureMove may re-roll plain colours, but only when no pair exists; a saved board that had one keeps it
        let ta = a.snapshotTiles(), tb = b.snapshotTiles()
        XCTAssertEqual(tb[0][0].flags, TileSnapshot.rock)
        XCTAssertEqual(tb[1][2].flags, TileSnapshot.bomb)
        XCTAssertEqual(tb[3][3].flags, TileSnapshot.key)
        XCTAssertEqual(tb[4][1].flags, TileSnapshot.goo)
        XCTAssertEqual(tb[5][5].flags, TileSnapshot.ghosted)
        if a.findPair() != nil { XCTAssertEqual(ta, tb) }
    }

    func testRestoredBoardAlwaysHasAMove() {
        // a grid with no two neighbours alike (a checkerboard of 2 colours has no pair only if neighbours differ)
        let a = makeBoard()
        var tiles = a.snapshotTiles()
        for c in 0..<6 { for r in 0..<6 { tiles[c][r] = TileSnapshot(type: (c + r) % 2, flags: 0) } }
        let b = makeBoard()
        XCTAssertTrue(b.restore(tiles))
        XCTAssertNotNil(b.findPair())
    }

    func testRestoreRejectsWrongShapeOrColours() {
        let b = makeBoard()
        XCTAssertFalse(b.restore([]))
        var tiles = makeBoard().snapshotTiles()
        tiles[2][2].type = 9
        XCTAssertFalse(b.restore(tiles))
    }

    func testValidation() {
        let s = snapshot(of: makeBoard())
        XCTAssertTrue(s.isValid(level: 3, n: 6, colors: 4, maxHp: 30))
        XCTAssertFalse(s.isValid(level: 4, n: 6, colors: 4, maxHp: 30))   // a different room
        XCTAssertFalse(s.isValid(level: 3, n: 5, colors: 4, maxHp: 30))   // a different grid size
        var bad = s; bad.hp = 0
        XCTAssertFalse(bad.isValid(level: 3, n: 6, colors: 4, maxHp: 30))
        bad = s; bad.tiles[0][0].flags = 64
        XCTAssertFalse(bad.isValid(level: 3, n: 6, colors: 4, maxHp: 30))
    }

    func testWriteReadClear() {
        let d = UserDefaults(suiteName: "RoomSaveTests")!
        d.removePersistentDomain(forName: "RoomSaveTests")
        XCTAssertNil(RoomSave.read(from: d))
        let s = snapshot(of: makeBoard())
        RoomSave.write(s, to: d)
        XCTAssertEqual(RoomSave.read(from: d), s)
        RoomSave.clear(from: d)
        XCTAssertNil(RoomSave.read(from: d))
        d.set(Data("junk".utf8), forKey: RoomSave.key)
        XCTAssertNil(RoomSave.read(from: d))                              // corrupt data is ignored
    }
}
