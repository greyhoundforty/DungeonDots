//  BonkStyleTests.swift
//  The floating "-N" number: what it says and how big and what colour it is.

import XCTest
@testable import DungeonDots

final class BonkStyleTests: XCTestCase {
    func testNormalHitIsASmallPlainOne() {
        let s = BonkStyle.make(damage: 1)
        XCTAssertEqual(s.text, "-1")
        XCTAssertEqual(s.tone, .plain)
    }

    func testBiggerHitsTurnGoldAndGrow() {
        let one = BonkStyle.make(damage: 1), three = BonkStyle.make(damage: 3)
        XCTAssertEqual(three.text, "-3")
        XCTAssertEqual(three.tone, .gold)
        XCTAssertGreaterThan(three.scale, one.scale)
    }

    func testHugeBeamHitsAreCappedInSize() {
        let big = BonkStyle.make(damage: 400)
        XCTAssertEqual(big.text, "-400")
        XCTAssertLessThanOrEqual(big.scale, 0.5)
    }

    func testNonsenseDamageStillShowsAtLeastOne() {
        XCTAssertEqual(BonkStyle.make(damage: 0).text, "-1")
        XCTAssertEqual(BonkStyle.make(damage: -5).text, "-1")
    }
}
