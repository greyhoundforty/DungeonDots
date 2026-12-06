import XCTest
import SpriteKit
@testable import DungeonDots

/// How battered a monster looks for a given health, going both ways: damage adds marks at once, healing
/// takes them off a little later (so a heal followed by a bonk at the line doesn't flicker).
final class HurtStageTests: XCTestCase {
    func testDamageStagesStartAtEachQuarter() {
        XCTAssertEqual(HurtStage.raw(forHealth: 1), 0)
        XCTAssertEqual(HurtStage.raw(forHealth: 0.76), 0)
        XCTAssertEqual(HurtStage.raw(forHealth: 0.75), 1)     // plaster at 3/4
        XCTAssertEqual(HurtStage.raw(forHealth: 0.5), 2)      // second plaster and worried face at 1/2
        XCTAssertEqual(HurtStage.raw(forHealth: 0.25), 3)     // dizzy stars and tears at 1/4
        XCTAssertEqual(HurtStage.raw(forHealth: 0), 3)
    }

    func testTakingDamageIsImmediateAndCanSkipStages() {
        XCTAssertEqual(HurtStage.next(forHealth: 0.7, from: 0), 1)
        XCTAssertEqual(HurtStage.next(forHealth: 0.1, from: 0), 3, "a big hit shows every mark")
        XCTAssertEqual(HurtStage.next(forHealth: 0.4, from: 2), 2, "no change inside a stage")
    }

    func testHealingNeedsALittleMarginAboveTheLine() {
        // at stage 3 the line is 0.25; healing to 0.26 is not enough to take the marks off
        XCTAssertEqual(HurtStage.next(forHealth: 0.26, from: 3), 3)
        XCTAssertEqual(HurtStage.next(forHealth: 0.25 + HurtStage.healMargin, from: 3), 3, "exactly on the margin still holds")
        XCTAssertEqual(HurtStage.next(forHealth: 0.25 + HurtStage.healMargin + 0.01, from: 3), 2)
    }

    func testHealingCanClearSeveralStagesAtOnce() {
        XCTAssertEqual(HurtStage.next(forHealth: 1, from: 3), 0)
        XCTAssertEqual(HurtStage.next(forHealth: 0.9, from: 2), 0)
    }

    func testNoFlickerWhenAHealIsFollowedByABonkAtTheLine() {
        var stage = HurtStage.next(forHealth: 0.2, from: 0)        // beaten up: stage 3
        XCTAssertEqual(stage, 3)
        stage = HurtStage.next(forHealth: 0.26, from: stage)       // healed just over the 1/4 line: still stage 3
        stage = HurtStage.next(forHealth: 0.24, from: stage)       // bonked back under: still stage 3, nothing changed
        XCTAssertEqual(stage, 3)
    }

    func testStageNeverGoesDownWhileDamaged() {
        // for every health from 1 down to 0 in small steps the stage only ever goes up
        var stage = 0, last = 0
        for i in stride(from: 100, through: 0, by: -1) {
            stage = HurtStage.next(forHealth: CGFloat(i) / 100, from: stage)
            XCTAssertGreaterThanOrEqual(stage, last)
            last = stage
        }
        XCTAssertEqual(stage, 3)
    }
}

/// The monster puppet itself: the marks really come off again when it heals.
final class MonsterHealTests: XCTestCase {
    private func node() -> MonsterNode { MonsterNode(spec: MonsterSpec.all[0]) }

    func testHurtingThenHealingFullyRestoresTheMonster() {
        let m = node()
        XCTAssertEqual(m.hurtStage, 0)
        m.setHealth(0.2)
        XCTAssertEqual(m.hurtStage, 3)
        XCTAssertTrue(m.showsWorriedFace)
        m.setHealth(1)
        XCTAssertEqual(m.hurtStage, 0)
        XCTAssertFalse(m.showsWorriedFace, "the normal face comes back")
    }

    func testHealingOneStageAtATime() {
        let m = node()
        m.setHealth(0.2)                       // stage 3
        m.setHealth(0.4)                       // stars and tears go, still worried (stage 2)
        XCTAssertEqual(m.hurtStage, 2)
        XCTAssertTrue(m.showsWorriedFace)
        m.setHealth(0.6)                       // second plaster and worried face go (stage 1)
        XCTAssertEqual(m.hurtStage, 1)
        XCTAssertFalse(m.showsWorriedFace)
    }

    func testSettingTheSameHealthTwiceChangesNothing() {
        let m = node()
        m.setHealth(0.2); m.setHealth(0.2)
        XCTAssertEqual(m.hurtStage, 3)
        m.setHealth(1); m.setHealth(1)
        XCTAssertEqual(m.hurtStage, 0)
        XCTAssertFalse(m.showsWorriedFace)
    }

    func testHurtAgainAfterHealingShowsTheMarksAgain() {
        let m = node()
        m.setHealth(0.2); m.setHealth(1); m.setHealth(0.2)
        XCTAssertEqual(m.hurtStage, 3)
        XCTAssertTrue(m.showsWorriedFace)
    }
}
