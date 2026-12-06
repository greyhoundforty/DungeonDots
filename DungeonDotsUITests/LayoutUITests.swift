import XCTest

/// Layout checks that need a real screen: they launch the app, turn the device if it can turn, and check that
/// the controls a parent needs are on screen and can be tapped. They run on a simulator through their own
/// scheme (`mise run uitest`), not with the unit tests, because UI tests are slower.
final class LayoutUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    /// Leave the simulator the way we found it, so a test never starts sideways because the last one ended that way
    override func tearDown() {
        XCUIDevice.shared.orientation = .portrait
    }

    /// iPhones in this app are portrait-only; only iPads turn sideways
    private var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    /// Launch with the parent settings card already open (debug switch `-dd-settings YES`), then turn the device to
    /// `orientation` and wait for the screen to finish turning. (Turning after launch is the reliable order: a
    /// screenshot taken while the app is still rotating is a smeared mix of both.)
    private func launchSettings(in orientation: UIDeviceOrientation) {
        XCUIDevice.shared.orientation = .portrait
        app.launchArguments = ["-dd-settings", "YES"]
        app.launch()
        XCTAssertTrue(app.staticTexts["For grown-ups"].waitForExistence(timeout: 10), "settings card didn't open")
        if orientation != .portrait {
            XCUIDevice.shared.orientation = orientation
            // wait until the window has the shape of the new orientation (wider than tall for landscape)
            let landscape = orientation.isLandscape
            let deadline = Date().addingTimeInterval(8)
            while Date() < deadline {
                let f = app.windows.firstMatch.frame
                if (f.width > f.height) == landscape { break }
                usleep(200_000)
            }
        }
        XCTAssertTrue(app.otherElements["settings-card"].waitForExistence(timeout: 5), "settings card missing after turning")
        usleep(800_000)                             // a short settle for the animation
    }

    /// Save a screenshot where the person running the tests can look at it (and attach it to the test report)
    private func snap(_ name: String) {
        let shot = app.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        let dir = ProcessInfo.processInfo.environment["UITEST_SHOT_DIR"] ?? "/tmp/dd-uitests"
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        try? shot.pngRepresentation.write(to: URL(fileURLWithPath: "\(dir)/\(name).png"))
    }

    /// Everything a parent must be able to reach has to be fully on screen (and tappable), at any size
    private func assertSettingsReachable(_ label: String) {
        snap(label)
        let screen = app.windows.firstMatch.frame
        var report = "window \(screen)\n"
        defer {
            let note = XCTAttachment(string: "[\(label)]\n" + report)
            note.name = "\(label)-frames"
            note.lifetime = .keepAlways
            add(note)
            print("[\(label)] " + report)
        }
        for name in ["Close", "Reset progress to room 1"] {
            let button = app.buttons[name]
            XCTAssertTrue(button.exists, "\(name) missing (\(label))")
            report += "\(name) \(button.frame)\n"
            XCTAssertTrue(screen.contains(button.frame), "\(name) is cut off by the screen edge (\(label)): \(button.frame) vs \(screen)")
        }
        // The card is meant to keep a 24 pt margin from the screen edge. If it is taller than the screen allows it
        // spills into that margin (and one more row would start to clip), so that counts as a failure too.
        let card = app.otherElements["settings-card"]
        XCTAssertTrue(card.exists, "settings card not found (\(label))")
        report += "card \(card.frame)\n"
        // (the card's 5 pt border is drawn half outside its layout frame, so allow 3 pt for it)
        let allowed = screen.insetBy(dx: 24 - 3, dy: 24 - 3)
        XCTAssertTrue(allowed.contains(card.frame),
                      "the card is squeezed into the screen margin (\(label)): \(card.frame) vs \(allowed)")
        let title = app.staticTexts["For grown-ups"]
        report += "title \(title.frame)\n"
        XCTAssertTrue(screen.contains(title.frame), "the title is cut off (\(label)): \(title.frame) vs \(screen)")
    }

    func testSettingsCardFitsInPortrait() {
        launchSettings(in: .portrait)
        assertSettingsReachable("settings-portrait")
    }

    func testSettingsCardFitsInLandscapeOnIPad() throws {
        try XCTSkipUnless(isPad, "iPhones are portrait-only in this app")
        launchSettings(in: .landscapeLeft)
        assertSettingsReachable("settings-landscape")
    }
}
