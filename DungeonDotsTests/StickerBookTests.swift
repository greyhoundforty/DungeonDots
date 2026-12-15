//  StickerBookTests.swift
//  Rules for the sticker collection (Stickers.swift), including the outfit stickers (dd-l6b).

import XCTest
@testable import DungeonDots

final class StickerBookTests: XCTestCase {
    func testCatalogueMatchesTheArt() {
        XCTAssertEqual(StickerBook.itemCount, Palette.items.count)
        XCTAssertEqual(StickerBook.monsterCount, MonsterSpec.all.count)
        XCTAssertEqual(StickerBook.baseTotal, 11, "the original book never changes size, so old saves still line up")
        XCTAssertEqual(StickerBook.total, 11 + 6 * 3 + 1)
    }

    func testChestNeverDropsADuplicateUntilTheBaseBookIsFull() {
        var book = StickerBook()
        var seen = Set<Int>()
        for _ in 0..<StickerBook.baseTotal {
            let id = book.award()
            XCTAssertTrue((0..<StickerBook.baseTotal).contains(id), "a random drop is a treasure or a portrait, never an outfit")
            XCTAssertTrue(seen.insert(id).inserted, "sticker \(id) dropped twice before the base book was full")
        }
    }

    func testFullBookStillDropsAValidSticker() {
        var book = StickerBook(collected: Set(0..<StickerBook.total))
        XCTAssertTrue((0..<StickerBook.baseTotal).contains(book.award()))
        XCTAssertTrue(book.isComplete)
    }

    func testSavedRoundTripIgnoresBadIds() {
        var book = StickerBook()
        book.award(); book.award(); book.award()
        XCTAssertEqual(StickerBook(collected: Set(book.saved)), book)
        XCTAssertEqual(StickerBook(collected: [2, 999, -1]).saved, [2], "unknown ids from an older save are dropped")
    }

    func testAnOldSaveLoadsExactlyAsItWas() {
        // a book saved before outfits existed only holds ids 0...10
        let book = StickerBook(collected: [0, 3, 5, 10])
        XCTAssertEqual(book.saved, [0, 3, 5, 10])
        XCTAssertFalse(book.isComplete)
    }

    // MARK: outfit stickers

    func testOutfitIdsAreUniqueAndRoundTrip() {
        var ids = Set<Int>()
        for m in 0..<StickerBook.monsterCount {
            for o in 0..<StickerBook.outfitCount {
                let id = StickerBook.outfitID(monster: m, outfit: o)
                XCTAssertTrue(ids.insert(id).inserted)
                XCTAssertTrue((StickerBook.baseTotal..<StickerBook.moonID).contains(id))
                let parts = StickerBook.outfitParts(of: id)
                XCTAssertEqual(parts?.monster, m)
                XCTAssertEqual(parts?.outfit, o)
            }
        }
        XCTAssertEqual(ids.count, 18)
        XCTAssertNil(StickerBook.outfitParts(of: 4)); XCTAssertNil(StickerBook.outfitParts(of: 10))
    }

    func testBeatingAGearedMonsterAwardsItsOutfitStickerOnce() {
        let gloop = MonsterSpec.forRoom(9, bossEvery: GameRules.bossEvery)      // Gloop in outfit 0
        XCTAssertEqual(gloop.name, "Gloop")
        let expected = StickerBook.outfitID(monster: 0, outfit: 0)
        XCTAssertEqual(StickerBook.outfitSticker(for: gloop), expected)
        var book = StickerBook()
        XCTAssertEqual(book.award(beating: gloop), expected)
        XCTAssertTrue(book.has(expected))
        // the second time he has it, so the chest is an ordinary random drop instead
        let second = book.award(beating: gloop)
        XCTAssertNotEqual(second, expected)
        XCTAssertTrue((0..<StickerBook.baseTotal).contains(second))
    }

    func testPlainMonstersAndBossesGiveNoOutfitSticker() {
        for room in 1...8 { XCTAssertNil(StickerBook.outfitSticker(for: MonsterSpec.forRoom(room, bossEvery: GameRules.bossEvery)), "room \(room)") }
        for room in stride(from: 12, through: 40, by: 4) {
            XCTAssertNil(StickerBook.outfitSticker(for: MonsterSpec.forRoom(room, bossEvery: GameRules.bossEvery)), "boss room \(room)")
        }
        var book = StickerBook()
        for room in 1...8 {
            let id = book.award(beating: MonsterSpec.forRoom(room, bossEvery: GameRules.bossEvery))
            XCTAssertTrue((0..<StickerBook.baseTotal).contains(id))
        }
    }

    func testEveryOutfitStickerCanBeEarnedByPlayingOn() {
        // beating every normal room from 9 to 32 collects all 18 outfit stickers: none is out of reach
        var book = StickerBook()
        for room in 9...32 where room % GameRules.bossEvery != 0 {
            book.award(beating: MonsterSpec.forRoom(room, bossEvery: GameRules.bossEvery))
        }
        for id in StickerBook.baseTotal..<StickerBook.moonID { XCTAssertTrue(book.has(id), "outfit sticker \(id) is reachable") }
    }

    func testTheGearStickerPicturesAllDraw() {
        for id in 0..<StickerBook.total {
            XCTAssertNotNil(StickerArt.image(for: id), "sticker \(id) has a picture")
            XCTAssertFalse(StickerArt.name(for: id).isEmpty)
        }
    }
}
