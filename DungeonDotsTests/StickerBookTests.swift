//  StickerBookTests.swift
//  Rules for the sticker collection (Stickers.swift).

import XCTest
@testable import DungeonDots

final class StickerBookTests: XCTestCase {
    func testCatalogueMatchesTheArt() {
        XCTAssertEqual(StickerBook.itemCount, Palette.items.count)
        XCTAssertEqual(StickerBook.monsterCount, MonsterSpec.all.count)
    }

    func testChestNeverDropsADuplicateUntilTheBookIsFull() {
        var book = StickerBook()
        var seen = Set<Int>()
        for _ in 0..<StickerBook.total {
            let id = book.award()
            XCTAssertTrue((0..<StickerBook.total).contains(id))
            XCTAssertTrue(seen.insert(id).inserted, "sticker \(id) dropped twice before the book was full")
        }
        XCTAssertTrue(book.isComplete)
    }

    func testFullBookStillDropsAValidSticker() {
        var book = StickerBook(collected: Set(0..<StickerBook.total))
        XCTAssertTrue((0..<StickerBook.total).contains(book.award()))
        XCTAssertTrue(book.isComplete)
    }

    func testSavedRoundTripIgnoresBadIds() {
        var book = StickerBook()
        book.award(); book.award(); book.award()
        XCTAssertEqual(StickerBook(collected: Set(book.saved)), book)
        XCTAssertEqual(StickerBook(collected: [2, 999, -1]).saved, [2], "unknown ids from an older save are dropped")
    }
}
