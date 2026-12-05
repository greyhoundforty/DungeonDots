import XCTest
@testable import DungeonDots

final class TurnOrderTests: XCTestCase {
    func testOnePlayerNeverChanges() {
        var t = TurnOrder(players: 1)
        for _ in 0..<5 { t.next(); XCTAssertEqual(t.current, 0) }
    }

    func testTwoPlayersAlternate() {
        var t = TurnOrder(players: 2)
        XCTAssertEqual(t.current, 0)
        t.next(); XCTAssertEqual(t.current, 1)
        t.next(); XCTAssertEqual(t.current, 0)
    }

    func testResetGoesBackToPlayerOne() {
        var t = TurnOrder(players: 2)
        t.next()
        t.reset()
        XCTAssertEqual(t.current, 0)
    }

    func testSettingPlayersStartsAgainAndClamps() {
        var t = TurnOrder(players: 2)
        t.next()
        t.setPlayers(1)
        XCTAssertEqual(t.current, 0)
        t.setPlayers(7)
        XCTAssertEqual(t.players, 2)
        XCTAssertEqual(TurnOrder(players: 0).players, 1)
    }
}
