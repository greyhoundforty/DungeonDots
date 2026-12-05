//  EntrancePlanTests.swift
//  The timing of a monster's entrance.

import XCTest
@testable import DungeonDots

final class EntrancePlanTests: XCTestCase {
    func testNormalMonstersDropInFromAbove() {
        let p = EntrancePlan.make(boss: false)
        XCTAssertGreaterThan(p.dropFrom, 0)
        XCTAssertEqual(p.walkFrom, 0)
        XCTAssertTrue(p.stepTimes.isEmpty, "no footsteps when you fall")
        XCTAssertLessThan(p.total, 2.0, "a normal monster doesn't make him wait")
    }

    func testBossesWalkInSlowlyWithFootsteps() {
        let boss = EntrancePlan.make(boss: true), normal = EntrancePlan.make(boss: false)
        XCTAssertGreaterThan(boss.walkFrom, 0)
        XCTAssertEqual(boss.dropFrom, 0)
        XCTAssertGreaterThan(boss.travel, normal.travel * 3, "a boss is much slower than a drop-in")
        XCTAssertGreaterThanOrEqual(boss.stepTimes.count, 3)
        XCTAssertLessThan(boss.total, 3.5, "slow, but still not a long wait")
    }

    func testFootstepsAreInOrderAndInsideTheWalk() {
        let p = EntrancePlan.make(boss: true)
        XCTAssertEqual(p.stepTimes, p.stepTimes.sorted())
        XCTAssertTrue(p.stepTimes.allSatisfy { $0 > 0 && $0 <= p.travel })
    }
}
