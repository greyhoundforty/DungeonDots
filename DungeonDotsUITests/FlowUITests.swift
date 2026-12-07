import XCTest

/// Taps and long presses through the real app: the touch paths a unit test can't reach. They use the app's debug
/// launch switches (`-dd-level`, `-dd-regen`, `DD_PLAY`, `DD_HP`, `DD_TEST_BOARD`) to start from a known place.
final class FlowUITests: XCTestCase {
    private var app: XCUIApplication!

    /// A board the app writes into its Documents/Rooms for us (room 2, valid, has a move)
    private let testBoard = #"{"name":"UI Test Board","room":2,"rows":["003300","032230","322223","322223","032230","003300"]}"#
    private let tileName = "UI Test Board, room 2"

    override func setUp() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        app = XCUIApplication()
        // a known starting point: room 1, sound on, no saved half-played room, every board on, recovery off
        app.launchArguments = ["-dd-level", "1", "-dd-muted", "NO", "-dd-room", "NONE", "-dd-boards-off", "()", "-dd-regen", "NO"]
    }

    override func tearDown() {
        XCUIDevice.shared.orientation = .portrait
    }

    // MARK: helpers

    private var playButton: XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Play'")).firstMatch
    }
    private var settingsTitle: XCUIElement { app.staticTexts["For grown-ups"] }
    private var gameBoard: XCUIElement { app.descendants(matching: .any)["Dungeon Dots game board"] }

    /// Tap Play on the start card and wait for the card to go
    private func startPlaying() {
        XCTAssertTrue(playButton.waitForExistence(timeout: 10), "no Play button on the start card")
        playButton.tap()
        XCTAssertTrue(waitForGone(playButton, timeout: 5), "the start card didn't go after tapping Play")
    }

    private func waitForGone(_ element: XCUIElement, timeout: TimeInterval) -> Bool {
        let gone = NSPredicate(format: "exists == false")
        return XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: gone, object: element)], timeout: timeout) == .completed
    }

    /// Hold the sound button for 2 seconds (that is how a parent opens settings)
    private func openSettingsByLongPress() {
        let sound = app.buttons["Turn sound off"]
        XCTAssertTrue(sound.waitForExistence(timeout: 5), "no sound button")
        sound.press(forDuration: 2.6)
        XCTAssertTrue(settingsTitle.waitForExistence(timeout: 5), "holding the sound button didn't open settings")
    }

    // MARK: tests

    func testPlayDismissesTheStartCard() {
        app.launch()
        XCTAssertTrue(app.staticTexts["Dungeon Dots"].waitForExistence(timeout: 10), "no start card")
        startPlaying()
        XCTAssertFalse(app.staticTexts["Dungeon Dots"].exists, "the start card is still showing")
        XCTAssertTrue(gameBoard.exists, "no game board after Play")
    }

    func testHoldingTheSoundButtonOpensSettingsAndCloseClosesThem() {
        app.launch()
        startPlaying()
        XCTAssertFalse(settingsTitle.exists)
        openSettingsByLongPress()
        app.buttons["Close"].tap()
        XCTAssertTrue(waitForGone(settingsTitle, timeout: 5), "Close didn't close the settings card")
        // and the game is still there to carry on with
        XCTAssertTrue(gameBoard.exists)
    }

    func testATapOnTheSoundButtonJustMutesAndDoesNotOpenSettings() {
        app.launch()
        startPlaying()
        app.buttons["Turn sound off"].tap()
        XCTAssertTrue(app.buttons["Turn sound on"].waitForExistence(timeout: 3), "a tap should mute")
        XCTAssertFalse(settingsTitle.exists, "a quick tap must not open the parent settings")
        app.buttons["Turn sound on"].tap()
    }

    func testTogglingABoardDimsItAndItStaysOffAfterARelaunch() {
        app.launchEnvironment["DD_TEST_BOARD"] = testBoard
        app.launchArguments += ["-dd-settings", "YES"]
        app.launch()
        let tile = app.buttons[tileName]
        XCTAssertTrue(tile.waitForExistence(timeout: 10), "the test board has no tile in settings")
        XCTAssertEqual(tile.value as? String, "On")
        tile.tap()
        XCTAssertEqual(tile.value as? String, "Off", "tapping a tile should switch that board off")
        XCTAssertTrue(app.staticTexts["Off"].exists, "an off board is captioned Off")

        // relaunch WITHOUT forcing the boards on: the choice was saved
        app.terminate()
        app.launchArguments = ["-dd-level", "1", "-dd-room", "NONE", "-dd-settings", "YES"]
        app.launch()
        let again = app.buttons[tileName]
        XCTAssertTrue(again.waitForExistence(timeout: 10))
        XCTAssertEqual(again.value as? String, "Off", "the switch should survive closing the app")

        again.tap()                                   // leave the simulator as we found it
        XCTAssertEqual(again.value as? String, "On")
    }

    /// The idle-heal clock restarts when the child touches the board. This one is slow (about 1.5 minutes) because
    /// the rule waits 15 s of doing nothing, then heals a little every 4 s. The monster starts at 4 of 18 hp, which is
    /// "2 of 5 hearts"; the first heart only comes back at the room's cap (8 hp), 31 s after the last touch.
    func testTouchingTheBoardRestartsTheIdleHealClock() throws {
        app.launchEnvironment["DD_PLAY"] = "1"
        app.launchEnvironment["DD_HP"] = "0.2"
        app.launchArguments = ["-dd-level", "1", "-dd-room", "NONE", "-dd-regen", "YES"]
        app.launch()
        XCTAssertTrue(gameBoard.waitForExistence(timeout: 10))
        let start = "Monster has 2 of 5 hearts left"
        XCTAssertEqual(gameBoard.value as? String, start,
                       "VoiceOver should hear the monster's real health from the start, not 'full'")

        // Touch at 14 s, which restarts the wait. Without that touch the heart would be back by about 31 s.
        sleep(14)
        gameBoard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8)).tap()
        sleep(25)                                     // about 39 s after launch, but only 25 s since the touch
        XCTAssertEqual(gameBoard.value as? String, start,
                       "the monster healed even though the child touched the board a moment ago")

        // Positive control: left alone it does heal (a third heart comes back), so the check above really means something
        let deadline = Date().addingTimeInterval(40)
        var healed = false
        while Date() < deadline {
            if (gameBoard.value as? String) == "Monster has 3 of 5 hearts left" { healed = true; break }
            sleep(2)
        }
        XCTAssertTrue(healed, "left alone the monster should heal after a while (the control for this test)")
    }
}
