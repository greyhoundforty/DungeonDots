//  MonsterStyleTests.swift
//  The monster art style setting: default, saving, and the fall-back for junk values.

import XCTest
import SpriteKit
@testable import DungeonDots

final class MonsterStyleTests: XCTestCase {
    /// A throwaway UserDefaults so tests never touch the real saved game
    private func freshDefaults() -> UserDefaults {
        let d = UserDefaults(suiteName: "test-\(UUID().uuidString)")!
        return d
    }

    func testDefaultIsCel() {
        XCTAssertEqual(MonsterStyle.load(freshDefaults()), .cel)
    }

    func testRoundTrip() {
        for style in MonsterStyle.allCases {
            let d = freshDefaults()
            style.save(d)
            XCTAssertEqual(MonsterStyle.load(d), style)
        }
    }

    func testUnknownValueFallsBackToCel() {
        let d = freshDefaults()
        d.set("hologram", forKey: MonsterStyle.defaultsKey)
        XCTAssertEqual(MonsterStyle.load(d), .cel)
    }

    func testEveryStyleHasADistinctAccessibilityName() {
        let names = MonsterStyle.allCases.map(\.accessibilityName)
        XCTAssertTrue(names.allSatisfy { !$0.isEmpty })
        XCTAssertEqual(Set(names).count, MonsterStyle.allCases.count)
    }

    // MARK: applying a style to textures

    func testCelApplyIsIdentity() {
        let tex = MonsterArt.body(MonsterSpec.all[0])
        XCTAssertTrue(MonsterStyle.cel.apply(tex, spec: MonsterSpec.all[0], part: "body") === tex)
    }

    func testPixelApplyKeepsSizeForEverySpec() {
        for spec in MonsterSpec.all {
            let cel = MonsterArt.body(spec)
            let out = MonsterStyle.pixel.apply(cel, spec: spec, part: "body")
            XCTAssertEqual(out.size(), cel.size(), spec.name)
        }
    }

    func testApplyCachesPerSpecStyleAndPart() {
        let spec = MonsterSpec.all[1]
        let a = MonsterStyle.pixel.apply(MonsterArt.body(spec), spec: spec, part: "body")
        let b = MonsterStyle.pixel.apply(MonsterArt.body(spec), spec: spec, part: "body")
        XCTAssertTrue(a === b)
    }

    func testMonsterNodeBuildsInEveryStyle() {
        for spec in MonsterSpec.all {
            for style in MonsterStyle.allCases {
                let node = MonsterNode(spec: spec, style: style)
                XCTAssertGreaterThan(node.calculateAccumulatedFrame().width, 0, "\(spec.name) \(style)")
            }
        }
    }

    func testNonCelBodiesDropMaterialDetail() {
        // Gloop is jelly: its cel body has bubbles, a drip and a core. Pixel sprites are drawn flat.
        let spec = MonsterSpec.all[0]
        XCTAssertNotEqual(pixels(of: MonsterArt.body(spec)).data, pixels(of: MonsterArt.body(spec, style: .pixel)).data)
        XCTAssertEqual(pixels(of: MonsterArt.body(spec)).data, pixels(of: MonsterArt.body(spec, style: .cel)).data)
    }

    // MARK: picker thumbnails and the sticker book

    func testThumbnailExistsForEveryStyle() {
        for style in MonsterStyle.allCases {
            let img = StyleThumb.image(spec: MonsterSpec.all[0], style: style)
            XCTAssertNotNil(img, "\(style)")
            XCTAssertGreaterThan(img?.size.width ?? 0, 0, "\(style)")
        }
    }

    func testStickerCacheIsPerStyle() {
        let monsterSticker = StickerBook.firstPortrait     // the first monster's sticker
        let cel = StickerArt.image(for: monsterSticker, style: .cel)
        let pixel = StickerArt.image(for: monsterSticker, style: .pixel)
        XCTAssertNotNil(cel); XCTAssertNotNil(pixel)
        XCTAssertNotEqual(cel?.pngData(), pixel?.pngData())
        // asking again gives the cached picture for that style, not the other one
        XCTAssertEqual(StickerArt.image(for: monsterSticker, style: .cel)?.pngData(), cel?.pngData())
    }

    func testKingBossesBuildInEveryStyle() {
        // boss rooms: "King" name, crown, 7 hearts. Room 4 is a dot-board boss, room 8 a light-puzzle boss.
        for room in [4, 8] {
            let spec = MonsterSpec.forRoom(room, bossEvery: 4)
            XCTAssertTrue(spec.boss)
            for style in MonsterStyle.allCases {
                let node = MonsterNode(spec: spec, style: style)
                XCTAssertGreaterThan(node.calculateAccumulatedFrame().width, 0, "\(spec.name) \(style)")
            }
        }
    }

    /// Capture the first frame of a rapid double hit before SpriteKit advances
    /// the fade. Each row is one art style, each column one outfit.
    func testGearFlash() {
        let view = SKView()
        let sheet = UIGraphicsImageRenderer(size: CGSize(width: 600, height: 600)).image { _ in
            for (row, style) in MonsterStyle.allCases.enumerated() {
                for (column, room) in [9, 13, 17, 1].enumerated() {
                    let spec = MonsterSpec.forRoom(room, bossEvery: 4)
                    let node = MonsterNode(spec: spec, style: style)
                    node.hit()
                    node.hit()
                    let flash = node.childNode(withName: "//gearFlash") as? SKSpriteNode
                    if spec.gear.isEmpty { XCTAssertNil(flash); continue }
                    guard let flash else { XCTFail("Missing gear flash"); continue }
                    XCTAssertGreaterThan(flash.alpha, 0)
                    XCTAssertTrue(flash.hasActions())
                    let pieces = flash.parent!.children.filter { $0.name?.hasPrefix("gear.") == true }
                    XCTAssertEqual(pieces.count, spec.gear.count)
                    for piece in pieces { XCTAssertTrue(flash.frame.contains(piece.frame)) }
                    guard column < 3 else { continue }
                    guard let texture = view.texture(from: node) else { XCTFail("Missing hit frame"); continue }
                    let picture = UIImage(cgImage: texture.cgImage())
                    let scale = 192 / max(picture.size.width, picture.size.height)
                    picture.draw(in: CGRect(x: CGFloat(column * 200), y: CGFloat(row * 200),
                                            width: picture.size.width * scale, height: picture.size.height * scale))
                }
            }
        }
        let shot = XCTAttachment(image: sheet)
        shot.name = "Gear at impact"
        shot.lifetime = .keepAlways
        add(shot)
    }
}
