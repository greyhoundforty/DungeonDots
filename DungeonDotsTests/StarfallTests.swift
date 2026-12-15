import XCTest
@testable import DungeonDots

final class StarfallTests: XCTestCase {
    /// A fresh room never fires. Loading move five should leave just one match to go.
    func testCycle() {
        XCTAssertEqual((0...6).map { Starfall(moves: $0).lights }, [0,1,2,0,1,2,0])
        XCTAssertEqual((0...6).map { Starfall(moves: $0).damage(chain: 2) }, [0,0,0,2,0,0,2])
    }

    /// A bomb still earns the minimum and a whole-board square can't exceed the cap.
    func testFinisher() {
        XCTAssertEqual([1,4,36].map { Starfall(moves: 3).damage(chain: $0) }, [2,4,6])
    }
}
