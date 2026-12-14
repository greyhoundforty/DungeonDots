//  MonsterGearTests.swift
//  The "recycled monsters wear new flair" rule (dd-d80): which room gets which outfit.

import XCTest
@testable import DungeonDots

final class MonsterGearTests: XCTestCase {
    private func gear(_ room: Int, boss: Bool? = nil) -> [GearPiece] {
        let spec = MonsterSpec.forRoom(room, bossEvery: GameScene.bossEvery)
        return MonsterGear.pieces(forRoom: room, bossEvery: GameScene.bossEvery, monsterCount: MonsterSpec.all.count, boss: boss ?? spec.boss)
    }

    func testFirstLapIsPlain() {
        // 6 monsters, 3 normal rooms per section: rooms 1-8 are two sections of all-new faces
        for room in 1...8 { XCTAssertTrue(gear(room).isEmpty, "room \(room) wears nothing") }
        XCTAssertEqual(MonsterGear.firstGearSection(monsterCount: 6, bossEvery: 4), 2)
    }

    func testGearStartsWhenMonstersRepeat() {
        // room 9 is the first repeat (Gloop again) and the first to wear gear
        XCTAssertEqual(MonsterSpec.forRoom(9, bossEvery: 4).name, MonsterSpec.forRoom(1, bossEvery: 4).name)
        XCTAssertEqual(gear(9), MonsterGear.outfits[0])
    }

    func testWholeSectionSharesAnOutfitAndTheNextSectionChanges() {
        XCTAssertEqual(gear(9), gear(10)); XCTAssertEqual(gear(10), gear(11))
        XCTAssertEqual(gear(13), MonsterGear.outfits[1])
        XCTAssertEqual(gear(17), MonsterGear.outfits[2])
        XCTAssertNotEqual(gear(9), gear(13)); XCTAssertNotEqual(gear(13), gear(17))
    }

    func testOutfitsCycle() {
        XCTAssertEqual(gear(21), MonsterGear.outfits[0], "after the last outfit it starts again")
        XCTAssertEqual(gear(25), MonsterGear.outfits[1])
    }

    func testBossesNeverWearAHelmetOverTheirCrownButStillWearSomething() {
        for room in stride(from: 12, through: 80, by: 4) {
            let g = gear(room)
            XCTAssertFalse(g.contains(.helmet), "room \(room): the crown sits where a helmet would")
            XCTAssertFalse(g.isEmpty, "room \(room): a boss still shows the section's new kit")
        }
        XCTAssertEqual(gear(12), [.shield])      // the boss of the first gear section: outfit 0 minus the helmet
    }

    func testEveryOutfitHasAPieceABossCanWear() {
        for outfit in MonsterGear.outfits { XCTAssertTrue(outfit.contains { $0 != .helmet }) }
    }

    func testTheRuleAdaptsToOtherSectionLengths() {
        // if a boss came every 3rd room there would be 2 normal rooms a section, so a 6-monster lap takes 3 sections
        XCTAssertEqual(MonsterGear.firstGearSection(monsterCount: 6, bossEvery: 3), 3)
        XCTAssertEqual(MonsterGear.pieces(forRoom: 9, bossEvery: 3, monsterCount: 6, boss: true), [])
        XCTAssertFalse(MonsterGear.pieces(forRoom: 10, bossEvery: 3, monsterCount: 6, boss: false).isEmpty)
    }

    func testForRoomHandsTheGearToTheSpec() {
        XCTAssertTrue(MonsterSpec.forRoom(5, bossEvery: 4).gear.isEmpty)
        XCTAssertEqual(MonsterSpec.forRoom(9, bossEvery: 4).gear, MonsterGear.outfits[0])
        XCTAssertTrue(MonsterSpec.all.allSatisfy { $0.gear.isEmpty }, "the roster itself (sticker book, picker) stays plain")
    }

    func testEveryPieceBuildsOnEveryMonsterInEveryStyle() {
        var partSizes: [String: CGSize] = [:]
        for var spec in MonsterSpec.all {
            spec.gear = GearPiece.allCases
            for piece in GearPiece.allCases {
                let g = GearArt.draw(piece, for: spec)
                XCTAssertGreaterThan(g.texture.size().width, 0)
                // a part name stands for one picture: the style cache would mix them up if two pictures shared one
                if let seen = partSizes[g.part] { XCTAssertEqual(seen, g.texture.size(), "part \(g.part) is one picture") }
                partSizes[g.part] = g.texture.size()
            }
            for style in MonsterStyle.allCases {
                let node = MonsterNode(spec: spec, style: style)
                XCTAssertGreaterThan(node.calculateAccumulatedFrame().width, 0, "\(spec.name) in \(style) builds with all its gear")
            }
        }
    }
}

// MARK: - Colour variants per lap (dd-gee)

final class GearVariantTests: XCTestCase {
    private func variant(_ room: Int) -> Int {
        MonsterGear.variant(forRoom: room, bossEvery: GameRules.bossEvery, monsterCount: MonsterSpec.all.count)
    }

    func testTheVariantCountMatchesThePalette() {
        XCTAssertEqual(MonsterGear.variantCount, Palette.gearTones.count)
    }

    func testEachLapThroughTheOutfitsWearsTheNextColours() {
        // sections 2, 3, 4 (rooms 9-20) are the first lap, 5-7 (21-32) the second, 8-10 (33-44) the third
        for room in 9...20 { XCTAssertEqual(variant(room), 0, "room \(room): steel") }
        for room in 21...32 { XCTAssertEqual(variant(room), 1, "room \(room): bronze") }
        for room in 33...44 { XCTAssertEqual(variant(room), 2, "room \(room): gold") }
        for room in 45...56 { XCTAssertEqual(variant(room), 0, "room \(room): round again") }
    }

    func testRoomsWithoutGearAreVariantZeroAndTheWholeSectionAgrees() {
        for room in 1...8 { XCTAssertEqual(variant(room), 0) }
        XCTAssertEqual(variant(21), variant(24), "the boss at the end of a section wears its section's colours")
        XCTAssertNotEqual(variant(20), variant(21), "the colours change when a new lap starts")
    }

    func testForRoomHandsTheVariantToTheSpecAndTheRosterStaysSteel() {
        XCTAssertEqual(MonsterSpec.forRoom(9, bossEvery: 4).gearVariant, 0)
        XCTAssertEqual(MonsterSpec.forRoom(21, bossEvery: 4).gearVariant, 1)
        XCTAssertEqual(MonsterSpec.forRoom(36, bossEvery: 4).gearVariant, 2)       // a boss room in the gold lap
        XCTAssertTrue(MonsterSpec.all.allSatisfy { $0.gearVariant == 0 })
    }

    func testTheSameMonsterInTheSameOutfitEarnsTheSameStickerInEveryLap() {
        // Gloop in outfit 0 comes round at room 9 (steel) and again at room 33 (gold): only the colours differ, so the sticker is the same
        let steel = MonsterSpec.forRoom(9, bossEvery: 4), gold = MonsterSpec.forRoom(33, bossEvery: 4)
        XCTAssertEqual(steel.name, "Gloop"); XCTAssertEqual(gold.name, "Gloop")
        XCTAssertEqual(steel.gear, gold.gear)
        XCTAssertNotEqual(steel.gearVariant, gold.gearVariant)
        XCTAssertNotNil(StickerBook.outfitSticker(for: steel))
        XCTAssertEqual(StickerBook.outfitSticker(for: steel), StickerBook.outfitSticker(for: gold))
    }

    func testEveryVariantDrawsEveryPieceOnEveryMonsterWithDistinctPartNames() {
        var partVariants: [String: Int] = [:]
        for variant in 0..<MonsterGear.variantCount {
            for var spec in MonsterSpec.all {
                spec.gear = GearPiece.allCases
                spec.gearVariant = variant
                for piece in GearPiece.allCases {
                    let g = GearArt.draw(piece, for: spec)
                    XCTAssertGreaterThan(g.texture.size().width, 0)
                    XCTAssertTrue(g.part.hasSuffix(".v\(variant)"), "the part name carries the variant: \(g.part)")
                    if let seen = partVariants[g.part] { XCTAssertEqual(seen, variant) }
                    partVariants[g.part] = variant
                }
                for style in MonsterStyle.allCases {
                    XCTAssertGreaterThan(MonsterNode(spec: spec, style: style).calculateAccumulatedFrame().width, 0)
                }
            }
        }
    }

    func testPixelPaletteHasEveryVariantsColours() {
        // 2 base colours + 5 tones x 3 shades x variants
        XCTAssertEqual(PixelArt.gearPalette.count, 2 + 15 * MonsterGear.variantCount)
    }
}
