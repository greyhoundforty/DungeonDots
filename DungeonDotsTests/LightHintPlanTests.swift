import XCTest
@testable import DungeonDots

/// The little "how to play" picture shown on the start card before a light-puzzle boss: a finger drags a
/// glowing line from one light to its twin. These are the pure parts (route and timing).
final class LightHintPlanTests: XCTestCase {
    private let plan = LightHintPlan()

    func testRouteStaysInsideTheUnitSquare() {
        for p in plan.route {
            XCTAssertTrue((0...1).contains(p.x) && (0...1).contains(p.y), "\(p) is outside 0...1")
        }
    }

    func testRouteMovesLikeThePuzzleDoesOneStraightStepAtATime() {
        // paths on the real board go up, down, left or right, never diagonally
        for (a, b) in zip(plan.route, plan.route.dropFirst()) {
            XCTAssertTrue(a.x == b.x || a.y == b.y, "diagonal step \(a) -> \(b)")
            XCTAssertNotEqual(a, b)
        }
    }

    func testPointAlongTheRouteStartsAtOneLightAndEndsAtTheOther() {
        XCTAssertEqual(plan.point(at: 0), plan.route.first)
        XCTAssertEqual(plan.point(at: 1), plan.route.last)
        // out-of-range fractions are clamped, never extrapolated off the board
        XCTAssertEqual(plan.point(at: -3), plan.route.first)
        XCTAssertEqual(plan.point(at: 9), plan.route.last)
    }

    func testPointAtHalfwayIsHalfWayAlongTheLength() {
        // a straight 2-step route makes the sum easy to check
        let straight = LightHintPlan(route: [CGPoint(x: 0, y: 0), CGPoint(x: 0.5, y: 0), CGPoint(x: 0.5, y: 0.5)])
        XCTAssertEqual(straight.point(at: 0.5)!.x, 0.5, accuracy: 1e-9)
        XCTAssertEqual(straight.point(at: 0.5)!.y, 0, accuracy: 1e-9)
        XCTAssertEqual(straight.point(at: 0.75)!.y, 0.25, accuracy: 1e-9)
    }

    func testDrawingProgressDrawsHoldsThenLoops() {
        XCTAssertEqual(plan.progress(at: 0), 0, accuracy: 1e-9)
        XCTAssertEqual(plan.progress(at: plan.drawTime / 2), 0.5, accuracy: 1e-9)
        XCTAssertEqual(plan.progress(at: plan.drawTime), 1, accuracy: 1e-9)
        XCTAssertEqual(plan.progress(at: plan.drawTime + plan.holdTime / 2), 1, accuracy: 1e-9, "holds at the far light")
        XCTAssertEqual(plan.progress(at: plan.cycle), 0, accuracy: 1e-9, "then starts again")
        XCTAssertEqual(plan.progress(at: plan.cycle * 7 + plan.drawTime / 4), 0.25, accuracy: 1e-6, "loops forever")
    }

    func testNegativeTimeIsHarmless() {
        XCTAssertEqual(plan.progress(at: -5), 0, accuracy: 1e-9)
    }

    func testHintShowsOnlyOnLightBossRooms() {
        // rooms 8, 16, 24... are light bosses; 4, 12 are classic bosses; the rest are ordinary rooms
        XCTAssertTrue(LightHintPlan.applies(toRoom: 8, bossEvery: 4))
        XCTAssertTrue(LightHintPlan.applies(toRoom: 16, bossEvery: 4))
        XCTAssertFalse(LightHintPlan.applies(toRoom: 4, bossEvery: 4))
        XCTAssertFalse(LightHintPlan.applies(toRoom: 12, bossEvery: 4))
        XCTAssertFalse(LightHintPlan.applies(toRoom: 1, bossEvery: 4))
        XCTAssertFalse(LightHintPlan.applies(toRoom: 9, bossEvery: 4))
    }
}
