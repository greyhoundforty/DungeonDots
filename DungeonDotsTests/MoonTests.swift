import XCTest
import SpriteKit
@testable import DungeonDots

final class MoonTests: XCTestCase {
    /// The editor and the in-app preview must agree at the unlock boundary.
    func testMoonLayout() throws {
        let rows = Array(repeating: "012345", count: 6)
        XCTAssertThrowsError(try RoomLayout(name: nil, room: 12, rows: rows).tiles(n: 6))
        let room = RoomLayout(name: nil, room: 13, rows: rows)
        XCTAssertEqual(try room.tiles(n: 6)[5][0].type, 5)
        XCTAssertEqual(room.preview(n: 6)[0][5], .treasure(5))
    }

    /// The first 29 pictures keep their old numbers even in a completed book.
    func testUnlock() {
        var book = StickerBook(collected: Set(0...28))
        XCTAssertEqual(book.saved, Array(0...28))
        XCTAssertEqual(StickerArt.name(for: 5), MonsterSpec.all[0].name)
        XCTAssertEqual(StickerBook.outfitParts(of: 28)?.monster, 5)
        XCTAssertNil(StickerBook.outfitParts(of: 29))
        XCTAssertEqual(StickerBook.displayOrder.sorted(), Array(0...29))
        XCTAssertEqual(book.award(beating: .forRoom(12, bossEvery: 4), entering: 13), 29)
        XCTAssertTrue(book.isComplete)
    }

    /// Older players keep their first outfit reward and get the moon on a repeat.
    func testReturningPlayer() {
        var book = StickerBook()
        let spec = MonsterSpec.forRoom(13, bossEvery: 4)
        XCTAssertEqual(book.award(beating: spec, entering: 14), StickerBook.outfitSticker(for: spec))
        XCTAssertFalse(book.has(29))
        XCTAssertEqual(book.award(beating: spec, entering: 14), 29)
    }

    /// A five-colour room can resume, but a corrupt five-colour save can't smuggle in type 5.
    func testLegacyBoard() {
        let old = Board(n: 6, colors: 5, maxRocks: 8)
        var save = RoomSnapshot(level: 13, colors: 5, hp: 32, maxHp: 90, moves: 9, weak: 2, tiles: old.snapshotTiles())
        XCTAssertTrue(save.isValid(level: 13, n: 6, colors: 6, maxHp: 90))
        save.tiles[0][0] = TileSnapshot(type: 5, flags: 0)
        XCTAssertFalse(save.isValid(level: 13, n: 6, colors: 6, maxHp: 90))
    }

    /// Compare only alpha masks at play size. A recoloured copy would have zero difference.
    func testMoonSilhouette() {
        let masks = Art.itemTextures.map { texture -> [UInt8] in
            var bytes = [UInt8](repeating: 0, count: 48 * 48 * 2)
            bytes.withUnsafeMutableBytes { data in
                let g = CGContext(data: data.baseAddress, width: 48, height: 48, bitsPerComponent: 8,
                                  bytesPerRow: 96, space: CGColorSpaceCreateDeviceGray(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                g.draw(texture.cgImage(), in: CGRect(x: 0, y: 0, width: 48, height: 48))
            }
            return stride(from: 1, to: bytes.count, by: 2).map { bytes[$0] }
        }
        XCTAssertEqual(masks.count, 6)
        for mask in masks.prefix(5) {
            let different = zip(mask, masks[5]).filter { ($0 > 127) != ($1 > 127) }.count
            XCTAssertGreaterThan(different, 180)
        }
    }

}
