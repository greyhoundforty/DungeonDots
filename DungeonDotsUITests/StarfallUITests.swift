import XCTest

final class StarfallUITests: XCTestCase {
    /// Six ordinary hits leave one heart fragment. Only the helper can finish
    /// this room in three pairs. Separate columns keep gravity out of our way.
    func testThirdPairWins() {
        play(room: 1, fraction: "0.40")
    }

    /// Even if the boss rolls our colour as its weakness, the map must still open.
    func testClassicBoss() {
        play(room: 4, fraction: "0.14")
    }

    /// Use the portrait board's bottom row to exercise real swipes and flyer timing.
    private func play(room: Int, fraction: String) {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication()
        app.launchArguments = ["-dd-level", String(room), "-dd-room", "NONE", "-dd-boards-off", "()"]
        app.launchEnvironment = ["DD_PLAY": "1", "DD_HP": fraction,
            "DD_TEST_BOARD": #"{"name":"Star","room":\#(room),"rows":["001122","001122","001122","001122","001122","001122"]}"#]
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["Dungeon Dots game board"].waitForExistence(timeout: 15))
        if room == 4, UIDevice.current.userInterfaceIdiom == .pad {
            XCUIDevice.shared.orientation = .landscapeLeft
            Thread.sleep(forTimeInterval: 2)
            let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            shot.lifetime = .keepAlways
            add(shot)
            XCUIDevice.shared.orientation = .portrait
            Thread.sleep(forTimeInterval: 2)
        }
        let frame = app.frame
        let side = min(frame.width * 0.88, frame.height * 0.58, 680)
        let cell = side / 6
        let origin = app.coordinate(withNormalizedOffset: .zero)
        let next = app.descendants(matching: .any)["Play room \(room + 1)"]
        for pair in 0..<3 {
            Thread.sleep(forTimeInterval: pair == 0 ? 2 : 1.1)
            if pair == 2 {
                let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
                shot.lifetime = .keepAlways
                add(shot)
            }
            let x = (frame.width - side) / 2 + (CGFloat(pair * 2) + 0.5) * cell
            let start = origin.withOffset(CGVector(dx: x, dy: frame.height - 36 - cell / 2))
            start.press(forDuration: 0.15, thenDragTo: start.withOffset(CGVector(dx: cell, dy: 0)))
        }
        XCTAssertTrue(next.waitForExistence(timeout: 10))
    }
}
