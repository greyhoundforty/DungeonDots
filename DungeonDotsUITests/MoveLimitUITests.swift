import XCTest

final class MoveLimitUITests: XCTestCase {
    private let app = XCUIApplication()

    /// Use a known pair at the bottom so the same swipe works on phone and tablet.
    private func launch(_ room: Int, lastMove: Bool = false, winning: Bool = false) {
        XCUIDevice.shared.orientation = .portrait
        app.launchArguments = ["-dd-level", String(room), "-dd-room", "NONE", "-dd-boards-off", "()",
                               "-dd-move-limit", "YES", "-dd-regen", "NO", "-dd-bossheal", "NO"]
        app.launchEnvironment = ["DD_PLAY": "1"]
        if lastMove {
            app.launchEnvironment["DD_LAST_MOVE"] = "1"
            app.launchEnvironment["DD_TEST_BOARD"] = #"{"room":13,"rows":["001122","001122","001122","001122","001122","001122"]}"#
        }
        if winning { app.launchEnvironment["DD_HP"] = "0.025" }
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["Dungeon Dots game board"].waitForExistence(timeout: 15))
        Thread.sleep(forTimeInterval: 2)
    }

    private var meter: XCUIElement { app.descendants(matching: .any)["Moves remaining"] }

    /// A lone tap is free. The first legal drag uses the final move.
    private func spendLastMove() {
        let frame = app.frame
        let cell = min(frame.width * 0.88, frame.height * 0.58, 680) / 6
        let start = app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: frame.width / 2 - 2.5 * cell, dy: frame.height - 36 - cell / 2))
        start.tap()
        XCTAssertEqual(meter.value as? String, "1")
        start.press(forDuration: 0.15, thenDragTo: start.withOffset(CGVector(dx: cell, dy: 0)))
    }

    /// Retrying is free and keeps the same room.
    func testRetry() {
        launch(13, lastMove: true)
        spendLastMove()
        let retry = app.buttons["Try again"]
        XCTAssertTrue(retry.waitForExistence(timeout: 8))
        capture("Retry")
        retry.tap()
        XCTAssertTrue(meter.waitForExistence(timeout: 5))
        XCTAssertEqual(meter.value as? String, "40")
    }

    /// Two hits are enough here, but only when the last flyer lands.
    func testLastMoveCanWin() {
        launch(13, lastMove: true, winning: true)
        spendLastMove()
        XCTAssertTrue(app.descendants(matching: .any)["Play room 14"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Try again"].exists)
    }

    /// Keep both light bosses visible in the test report, including their idle hints.
    func testLightBossBudgets() {
        launch(8)
        XCTAssertFalse(meter.exists)
        Thread.sleep(forTimeInterval: 4)
        capture("Room eight")
        launch(16)
        XCTAssertEqual(meter.value as? String, "10")
        Thread.sleep(forTimeInterval: 4)
        capture("Room sixteen")
    }

    /// Save the real layout, including the SwiftUI meter above SpriteKit.
    private func capture(_ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
