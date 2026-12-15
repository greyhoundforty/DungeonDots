import XCTest
@testable import DungeonDots

final class MoveLimitTests: XCTestCase {
    /// Fresh installs and the first three worlds are always unlimited.
    func testOptIn() {
        let prefs = UserDefaults(suiteName: UUID().uuidString)!
        XCTAssertFalse(MoveLimit.enabled(in: prefs))
        prefs.set(true, forKey: MoveLimit.key)
        XCTAssertTrue(MoveLimit.enabled(in: prefs))
        prefs.removeObject(forKey: MoveLimit.key)
        for room in 1...40 {
            XCTAssertNil(MoveLimit(enabled: false, room: room, moves: 100))
            XCTAssertEqual(MoveLimit(enabled: true, room: room, moves: 0) == nil, room < 13)
        }
    }

    /// A saved board resumes at the same count, even if the parent turns
    /// the limit on after the player has already used up the whole budget.
    func testSharedBudget() {
        for (room, total) in [(13, 40), (16, 10), (20, 88), (24, 8)] {
            XCTAssertEqual(MoveLimit(enabled: true, room: room, moves: 0)?.left, total)
            XCTAssertEqual(MoveLimit(enabled: true, room: room, moves: total - 1)?.left, 1)
            XCTAssertEqual(MoveLimit(enabled: true, room: room, moves: total + 1)?.left, 0)
        }
    }

    /// Dragging over several squares is still one stroke. Empty starts and
    /// taps cost nothing, and the step flag resets between fingers.
    func testLightStroke() {
        let layer = LightLayer()
        let line = (0..<4).map { Cell(c: $0, r: 0) }
        layer.configure(FlowPuzzle(n: 4, pairs: [FlowPair(color: 0, a: line[0], b: line[3])], solution: [line]))
        layer.layout(bx: 0, by: 0, cs: 60)
        let start = CGPoint(x: 30, y: 210)
        layer.touchDown(start)
        XCTAssertFalse(layer.touchUp())
        layer.touchDown(CGPoint(x: 30, y: 30))
        layer.touchMoved(start)
        XCTAssertFalse(layer.touchUp())
        layer.touchDown(start)
        layer.touchMoved(CGPoint(x: 150, y: 210))
        XCTAssertTrue(layer.touchUp())
        XCTAssertFalse(layer.touchUp())
        layer.touchDown(CGPoint(x: 150, y: 210))
        layer.touchMoved(CGPoint(x: 210, y: 210))
        XCTAssertTrue(layer.touchUp())
        XCTAssertTrue(layer.puzzle.isSolved)
    }
}
