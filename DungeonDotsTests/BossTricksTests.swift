//  BossTricksTests.swift
//  The boss's per-turn roll, the board scramble and the capped boss heal (dd-kwj).

import XCTest
@testable import DungeonDots

final class BossTricksTests: XCTestCase {
    // MARK: the roll

    func testRollCoversEveryTrickAcrossTheDial() {
        var seen = Set<String>()
        for i in 0..<100 {
            seen.insert("\(BossTricks.roll(Double(i) / 100, healAllowed: true, last: nil))")
        }
        XCTAssertEqual(seen, ["signature", "scramble", "heal"])
    }

    func testHealIsNeverRolledUnlessAllowed() {
        for i in 0..<1000 {
            XCTAssertNotEqual(BossTricks.roll(Double(i) / 1000, healAllowed: false, last: nil), .heal)
        }
    }

    func testScrambleAndHealNeverRepeatBackToBack() {
        for i in 0..<1000 {
            let x = Double(i) / 1000
            XCTAssertNotEqual(BossTricks.roll(x, healAllowed: true, last: .scramble), .scramble)
            XCTAssertNotEqual(BossTricks.roll(x, healAllowed: true, last: .heal), .heal)
        }
        // the boss's own trick may repeat
        XCTAssertEqual(BossTricks.roll(0, healAllowed: true, last: .signature), .signature)
    }

    func testRollOddsRoughlyMatchTheWeights() {
        var counts = [BossTrick.signature: 0, .scramble: 0, .heal: 0]
        for i in 0..<10_000 { counts[BossTricks.roll(Double(i) / 10_000, healAllowed: true, last: nil), default: 0] += 1 }
        XCTAssertEqual(Double(counts[.signature]!) / 10_000, 0.5, accuracy: 0.01)
        XCTAssertEqual(Double(counts[.scramble]!) / 10_000, 0.3, accuracy: 0.01)
        XCTAssertEqual(Double(counts[.heal]!) / 10_000, 0.2, accuracy: 0.01)
    }

    func testRollSurvivesOutOfRangeNumbers() {
        XCTAssertEqual(BossTricks.roll(-3, healAllowed: true, last: nil), .signature)
        XCTAssertNotNil(BossTricks.roll(7, healAllowed: false, last: nil))
    }

    // MARK: the scramble

    private func board() -> Board { Board(n: 6, colors: 5, maxRocks: 8) }

    func testScrambleKeepsTheColoursButMovesThem() {
        var movedSomething = 0
        for _ in 0..<50 {
            let b = board()
            let before = b.grid.joined().map { $0.type }.sorted()
            let moved = b.scramble()
            if !moved.isEmpty { movedSomething += 1 }
            // same colours (ensureMove may re-roll in the rare no-pair case, so only check when it didn't)
            if !moved.isEmpty, b.findPair() != nil, b.grid.joined().map({ $0.type }).sorted() == before { continue }
            XCTAssertNotNil(b.findPair(), "he is never stuck after a scramble")
        }
        XCTAssertGreaterThan(movedSomething, 45, "a scramble nearly always changes the board")
    }

    func testScrambleLeavesSpecialTilesAndTheDraggedChainAlone() {
        let b = board()
        b.grid[0][0].rock = true
        b.grid[1][0].bomb = true
        b.grid[2][0].goo = true
        let chain = [Cell(c: 3, r: 0), Cell(c: 3, r: 1)]
        let typesInChain = chain.map { b[$0].type }
        let before = (0..<6).flatMap { c in (0..<6).map { r in (Cell(c: c, r: r), b.grid[c][r].type) } }
        b.scramble(avoiding: chain)
        XCTAssertTrue(b.grid[0][0].rock); XCTAssertTrue(b.grid[1][0].bomb); XCTAssertTrue(b.grid[2][0].goo)
        for (cell, type) in before where !b[cell].plain { XCTAssertEqual(b[cell].type, type, "special tile at \(cell) didn't move") }
        // the chain keeps its colours unless the no-pair safety net had to re-roll
        if b.findPair() != nil { XCTAssertEqual(chain.map { b[$0].type }, typesInChain) }
    }

    func testScrambleOfASingleColourBoardDoesNothing() {
        let b = board()
        for c in 0..<6 { for r in 0..<6 { b.grid[c][r].type = 2 } }
        XCTAssertTrue(b.scramble().isEmpty)
    }

    // MARK: the heal

    func testBossHealGivesAboutEightPercentAndStopsAtTheSharedCap() {
        var r = Recovery(maxHp: 100)
        XCTAssertTrue(r.canHeal(hp: 50))
        XCTAssertEqual(r.bossHeal(hp: 50), 8)
        var hp = 58, total = 8
        while true {
            let n = r.bossHeal(hp: hp)
            if n == 0 { break }
            hp += n; total += n
        }
        XCTAssertEqual(total, Recovery.cap(maxHp: 100), "never more than a quarter of the room, however often it is asked")
        XCTAssertFalse(r.canHeal(hp: hp))
    }

    func testBossHealAndIdleRecoveryShareOneCap() {
        var r = Recovery(maxHp: 100, regained: 20)           // idle recovery has already given back 20 of the 25
        XCTAssertEqual(r.bossHeal(hp: 40), 5, "only what is left under the cap")
        XCTAssertEqual(r.bossHeal(hp: 45), 0)
    }

    func testBossHealNeverRaisesAFullOrBeatenMonster() {
        var r = Recovery(maxHp: 40)
        XCTAssertEqual(r.bossHeal(hp: 40), 0, "already full")
        XCTAssertEqual(r.bossHeal(hp: 0), 0, "a beaten monster stays beaten")
        XCTAssertFalse(r.canHeal(hp: 0))
    }

    func testBossHealSettingIsOffByDefaultAndSaves() {
        let defaults = UserDefaults(suiteName: "dd-test-bossheal")!
        defaults.removePersistentDomain(forName: "dd-test-bossheal")
        XCTAssertFalse(BossHealSetting.load(defaults), "off unless a parent turns it on")
        BossHealSetting.save(true, defaults)
        XCTAssertTrue(BossHealSetting.load(defaults))
    }
}

// MARK: - The warning cue (dd-06p)

final class BossTellTests: XCTestCase {
    func testTheCueShowsOneMoveBeforeAScrambleOrHeal() {
        // stompEvery 3: the boss acts after move 3, so the cue goes up after move 2
        for trick in [BossTrick.scramble, .heal] {
            XCTAssertFalse(BossTricks.tellShows(moves: 0, stompEvery: 3, next: trick))
            XCTAssertFalse(BossTricks.tellShows(moves: 1, stompEvery: 3, next: trick))
            XCTAssertTrue(BossTricks.tellShows(moves: 2, stompEvery: 3, next: trick), "one whole move of warning")
            XCTAssertFalse(BossTricks.tellShows(moves: 3, stompEvery: 3, next: trick), "the scene keeps it up until the boss acts")
            XCTAssertTrue(BossTricks.tellShows(moves: 5, stompEvery: 3, next: trick), "and again before the next turn")
        }
    }

    func testTheBossesOwnTrickHasNoCue() {
        for moves in 0..<12 { XCTAssertFalse(BossTricks.tellShows(moves: moves, stompEvery: 3, next: .signature)) }
    }

    func testAHealThatIsNoLongerAllowedBecomesTheBossesOwnTrick() {
        XCTAssertEqual(BossTricks.usable(.heal, healAllowed: false), .signature)
        XCTAssertEqual(BossTricks.usable(.heal, healAllowed: true), .heal)
        XCTAssertEqual(BossTricks.usable(.scramble, healAllowed: false), .scramble)
        XCTAssertEqual(BossTricks.usable(.signature, healAllowed: false), .signature)
    }

    func testTheCueArtDrawsAtEveryUsedSize() {
        for w: CGFloat in [20, 25, 60] {
            XCTAssertGreaterThan(Art.swapArrows(w).size().width, w)
            XCTAssertGreaterThan(Art.plusSign(w).size().width, w)
        }
    }
}

// MARK: - Boss personalities (dd-z0j)

final class BossPersonalityTests: XCTestCase {
    private func odds(_ name: String) -> BossOdds { MonsterSpec.all.first { $0.name == name }!.odds }

    /// How often a boss with these odds scrambles, over a sweep of the whole dial (healing on, nothing done last turn).
    private func share(_ trick: BossTrick, _ odds: BossOdds) -> Double {
        let n = 10_000
        let hits = (0..<n).filter { BossTricks.roll(Double($0) / Double(n), odds: odds, healAllowed: true, last: nil) == trick }.count
        return Double(hits) / Double(n)
    }

    func testTheFourClassicBossesHaveDifferentPersonalities() {
        let four = ["Gloop", "Batty", "Rocky", "Boo"].map { odds($0) }
        XCTAssertEqual(Set(four.map { "\($0)" }).count, 4, "no two bosses share odds")
        XCTAssertTrue(four.allSatisfy { $0 != .standard })
    }

    func testEveryBossCanStillDoEveryTrickAndMostlyDoesItsOwn() {
        for name in ["Gloop", "Batty", "Rocky", "Boo"] {
            let o = odds(name)
            XCTAssertGreaterThan(o.signature, 0, name); XCTAssertGreaterThan(o.scramble, 0, name); XCTAssertGreaterThan(o.heal, 0, name)
            XCTAssertGreaterThan(share(.signature, o), 0.3, "\(name) still does its own trick a good share of the time")
        }
        // all except the fluttery bat do their own trick more than any other
        for name in ["Gloop", "Rocky", "Boo"] {
            XCTAssertGreaterThan(share(.signature, odds(name)), share(.scramble, odds(name)), name)
        }
    }

    func testTheOddsMatchTheDescribedPersonalities() {
        let s = { (name: String) in self.share(.scramble, self.odds(name)) }
        XCTAssertGreaterThan(s("Batty"), s("Boo"), "the bat shuffles the most")
        XCTAssertGreaterThan(s("Boo"), s("Gloop"))
        XCTAssertGreaterThan(s("Gloop"), s("Rocky"), "the rock almost never scrambles")
        XCTAssertGreaterThan(share(.signature, odds("Rocky")), 0.6, "the rock is mostly rubble")
    }

    func testAKingKeepsItsPersonalityAndLightBossesUseTheDefault() {
        XCTAssertEqual(MonsterSpec.forRoom(4, bossEvery: 4).odds, odds("Gloop"))      // King Gloop
        XCTAssertEqual(MonsterSpec.forRoom(12, bossEvery: 4).odds, odds("Batty"))     // King Batty
        XCTAssertEqual(odds("Cyclops"), .standard)
        XCTAssertEqual(odds("Dragon Pup"), .standard)
    }

    func testStandardOddsKeepTheOriginalFiveThreeTwo() {
        XCTAssertEqual(BossOdds.standard, BossOdds(signature: 5, scramble: 3, heal: 2))
        XCTAssertEqual(BossTricks.roll(0.5, healAllowed: true, last: nil), BossTricks.roll(0.5, odds: .standard, healAllowed: true, last: nil))
    }

    func testTheNoRepeatRuleHoldsForEveryPersonality() {
        for name in ["Gloop", "Batty", "Rocky", "Boo"] {
            for i in 0..<1000 {
                let x = Double(i) / 1000
                XCTAssertNotEqual(BossTricks.roll(x, odds: odds(name), healAllowed: true, last: .scramble), .scramble, name)
                XCTAssertNotEqual(BossTricks.roll(x, odds: odds(name), healAllowed: true, last: .heal), .heal, name)
                XCTAssertNotEqual(BossTricks.roll(x, odds: odds(name), healAllowed: false, last: nil), .heal, name)
            }
        }
    }
}
