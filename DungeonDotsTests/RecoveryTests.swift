import XCTest
@testable import DungeonDots

/// The opt-in rule that lets a monster heal a little when the child has been idle a long time.
/// It is off unless a parent switches it on, and it is built so a win is always reachable.
final class RecoveryTests: XCTestCase {
    private let dt = 0.1

    /// Run `seconds` of ticks with the child idle for `idle` seconds, and add up what would be healed.
    private func run(_ r: inout Recovery, seconds: Double, idle: Double, hp: Int, active: Bool = true) -> Int {
        var total = 0
        var t = 0.0
        while t < seconds {
            total += r.tick(dt: dt, idle: idle, hp: hp + total, active: active)
            t += dt
        }
        return total
    }

    func testNothingHealsInsideTheGracePeriod() {
        var r = Recovery(maxHp: 40)
        // idle for less than the grace (which is well after the 5 s hint), for a long time
        XCTAssertEqual(run(&r, seconds: 60, idle: Recovery.grace - 0.5, hp: 10), 0)
        XCTAssertEqual(r.regained, 0)
    }

    func testTheGraceIsLongerThanTheHint() {
        XCTAssertGreaterThan(Recovery.grace, 5 + 5, "the child gets the hint first, and plenty of time after it")
    }

    func testFirstHealComesOneIntervalAfterTheGrace() {
        var r = Recovery(maxHp: 40)
        // just under one interval of being past the grace: still nothing
        XCTAssertEqual(run(&r, seconds: Recovery.interval - 0.3, idle: Recovery.grace + 1, hp: 10), 0)
        // a bit more: now exactly one step
        XCTAssertEqual(run(&r, seconds: 0.6, idle: Recovery.grace + 1, hp: 10), Recovery.step(maxHp: 40))
    }

    func testHealsAgainEveryInterval() {
        var r = Recovery(maxHp: 40)
        let step = Recovery.step(maxHp: 40)
        XCTAssertEqual(run(&r, seconds: Recovery.interval * 2 + 0.3, idle: Recovery.grace + 1, hp: 10), step * 2)
    }

    func testTotalRegainedIsCappedPerRoom() {
        var r = Recovery(maxHp: 40)
        let healed = run(&r, seconds: 600, idle: Recovery.grace + 1, hp: 5)     // ten minutes of doing nothing
        XCTAssertEqual(healed, Recovery.cap(maxHp: 40))
        XCTAssertEqual(r.regained, Recovery.cap(maxHp: 40))
        XCTAssertLessThan(Double(healed), 0.3 * 40, "never more than about a quarter of the room's health")
    }

    func testAWinIsAlwaysReachable() {
        // the most it can ever give back is less than the monster's total health, for every size of monster
        for maxHp in [18, 24, 36, 60, 120, 400] {
            XCTAssertLessThan(Recovery.cap(maxHp: maxHp), maxHp / 2, "maxHp \(maxHp)")
            XCTAssertGreaterThanOrEqual(Recovery.cap(maxHp: maxHp), 1)
        }
    }

    func testStepScalesWithTheMonstersHealthButIsAtLeastOne() {
        XCTAssertEqual(Recovery.step(maxHp: 18), 1)
        XCTAssertEqual(Recovery.step(maxHp: 5), 1)
        XCTAssertEqual(Recovery.step(maxHp: 100), 4)
        XCTAssertGreaterThan(Recovery.step(maxHp: 200), Recovery.step(maxHp: 100))
    }

    func testNeverHealsAboveFullOrBelowNothing() {
        var r = Recovery(maxHp: 40)
        XCTAssertEqual(run(&r, seconds: 30, idle: Recovery.grace + 1, hp: 40), 0, "already full")
        var r2 = Recovery(maxHp: 40)
        XCTAssertEqual(run(&r2, seconds: 30, idle: Recovery.grace + 1, hp: 0), 0, "a beaten monster stays beaten")
        var r3 = Recovery(maxHp: 40)
        // one hp short of full: heals that one hp, no more
        XCTAssertEqual(run(&r3, seconds: 60, idle: Recovery.grace + 1, hp: 39), 1)
    }

    func testTouchingTheScreenStartsTheWaitAgain() {
        var r = Recovery(maxHp: 40)
        _ = run(&r, seconds: Recovery.interval - 0.5, idle: Recovery.grace + 1, hp: 10)     // nearly healing
        _ = run(&r, seconds: 1, idle: 0, hp: 10)                                          // the child touches: idle back to 0
        // a fresh wait is needed: just under one interval is again nothing
        XCTAssertEqual(run(&r, seconds: Recovery.interval - 0.5, idle: Recovery.grace + 1, hp: 10), 0)
    }

    func testInactiveMeansNoHealingAndAFreshWait() {
        var r = Recovery(maxHp: 40)
        XCTAssertEqual(run(&r, seconds: 60, idle: Recovery.grace + 1, hp: 10, active: false), 0)
        XCTAssertEqual(run(&r, seconds: Recovery.interval - 0.5, idle: Recovery.grace + 1, hp: 10), 0)
    }

    func testOneHugeTimeStepNeverHealsInABurst() {
        // coming back from the background gives a giant dt: it must not turn into a heal (or many)
        var r = Recovery(maxHp: 40)
        XCTAssertEqual(r.tick(dt: 500, idle: 500, hp: 10, active: true), 0)
        XCTAssertEqual(r.tick(dt: -5, idle: 500, hp: 10, active: true), 0, "a negative step counts as nothing")
    }

    func testOnlyRunsWhenEverythingIsRight() {
        func allowed(enabled: Bool = true, lightBoss: Bool = false, won: Bool = false, playing: Bool = true, dragging: Bool = false) -> Bool {
            Recovery.allowed(enabled: enabled, lightBoss: lightBoss, won: won, playing: playing, dragging: dragging)
        }
        XCTAssertTrue(allowed())
        XCTAssertFalse(allowed(enabled: false), "off unless a parent switched it on")
        XCTAssertFalse(allowed(lightBoss: true), "light-puzzle beams are paid once per colour")
        XCTAssertFalse(allowed(won: true))
        XCTAssertFalse(allowed(playing: false), "not on the start card or the map")
        XCTAssertFalse(allowed(dragging: true), "a finger on the screen is not idle")
    }

    func testTheSettingIsOffByDefaultAndRemembered() {
        let suite = "recovery-\(UUID().uuidString)"
        let d = UserDefaults(suiteName: suite)!
        addTeardownBlock { d.removePersistentDomain(forName: suite) }
        XCTAssertFalse(RecoverySetting.load(d), "never saved means off")
        RecoverySetting.save(true, d)
        XCTAssertTrue(RecoverySetting.load(d))
        RecoverySetting.save(false, d)
        XCTAssertFalse(RecoverySetting.load(d))
        d.set("banana", forKey: RecoverySetting.key)           // a junk value is also just "off"
        XCTAssertFalse(RecoverySetting.load(d))
    }
}
