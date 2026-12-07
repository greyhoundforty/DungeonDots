import XCTest
@testable import DungeonDots

/// The sentence VoiceOver reads for the game board ("Monster has 3 of 5 hearts left"). It has to follow the
/// monster's real health, so a blind player can tell how close the win is.
final class HealthSummaryTests: XCTestCase {
    func testFullHealthIsAllTheHearts() {
        XCTAssertEqual(HealthSummary.text(hp: 18, maxHp: 18, hearts: 5), "Monster has 5 of 5 hearts left")
    }

    func testAHeartCountsAsLeftWhileAnyRedRemains() {
        // 18 hp over 5 hearts is 3.6 hp a heart: 4 hp is a bit over one heart, so two hearts still have red
        XCTAssertEqual(HealthSummary.text(hp: 4, maxHp: 18, hearts: 5), "Monster has 2 of 5 hearts left")
        XCTAssertEqual(HealthSummary.text(hp: 1, maxHp: 18, hearts: 5), "Monster has 1 of 5 hearts left")
        XCTAssertEqual(HealthSummary.text(hp: 8, maxHp: 18, hearts: 5), "Monster has 3 of 5 hearts left")
    }

    func testBeatenIsZero() {
        XCTAssertEqual(HealthSummary.text(hp: 0, maxHp: 18, hearts: 5), "Monster has 0 of 5 hearts left")
    }

    func testNeverMoreThanTheHeartsOrLessThanZero() {
        XCTAssertEqual(HealthSummary.text(hp: 999, maxHp: 18, hearts: 5), "Monster has 5 of 5 hearts left")
        XCTAssertEqual(HealthSummary.text(hp: -3, maxHp: 18, hearts: 5), "Monster has 0 of 5 hearts left")
    }

    func testBossesHaveSevenHearts() {
        XCTAssertEqual(HealthSummary.text(hp: 27, maxHp: 27, hearts: 7), "Monster has 7 of 7 hearts left")
        XCTAssertEqual(HealthSummary.text(hp: 14, maxHp: 27, hearts: 7), "Monster has 4 of 7 hearts left")
    }

    func testNoHealthMeansNoSentence() {
        XCTAssertEqual(HealthSummary.text(hp: 5, maxHp: 0, hearts: 5), "", "before a room exists there is nothing to say")
        XCTAssertEqual(HealthSummary.text(hp: 5, maxHp: 18, hearts: 0), "Monster has 1 of 1 hearts left", "never divides by zero")
    }
}
