import StoreKitTest
import XCTest

/// What a person sees and taps, against the live server: first open, permission, the free picture, the payment, a refusal,
/// a clip saved to the phone. And the pictures of the app's page in the store.
final class WalkTests: XCTestCase {
    private var app: XCUIApplication!
    private var store: SKTestSession!
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    private func start(_ arguments: [String] = [], phone: Bool = false, photo: String? = nil) throws {
        continueAfterFailure = false
        store = try SKTestSession(contentsOf: XCTUnwrap(Bundle(for: Self.self).url(forResource: "GenMagic", withExtension: "storekit")))
        store.resetToDefaultState()
        store.clearTransactions()
        store.disableDialogs = true
        let own = ProcessInfo.processInfo.environment
        app = XCUIApplication()
        // A new phone, unless it is the one that holds the sample clips: what an earlier test paid for would show as "already paid".
        app.launchArguments = arguments + (phone ? [] : ["-identity", "new"])
        app.launchEnvironment["GENMAGIC_UI"] = "1"
        app.launchEnvironment["GENMAGIC_TEST"] = try XCTUnwrap(own["GENMAGIC_TEST"], "the walk's secret")
        if phone { app.launchEnvironment["GENMAGIC_PHONE"] = try XCTUnwrap(own["GENMAGIC_PHONE"], "the sample phone") }
        if let photo { app.launchEnvironment["GENMAGIC_PHOTO"] = photo }
        app.launch()
    }

    private func keep(_ name: String, after pause: UInt32 = 1) {
        sleep(pause)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
    private func any(_ id: String) -> XCUIElement { app.descendants(matching: .any)[id].firstMatch }
    private func see(_ id: String, _ seconds: TimeInterval, _ why: String) {
        if !any(id).waitForExistence(timeout: seconds) { keep("stuck-\(id)"); XCTFail("\(why): \(id) did not appear") }
    }
    private func tap(_ id: String, _ why: String) { see(id, 30, why); any(id).tap() }

    /// First open, permission, the free picture, and the payment a clip from it asks for. In this process Apple's test
    /// shop does not answer the app: the payment goes to Apple's sandbox, whose sign-in is cancelled here. That a paid
    /// one goes through to the finished clip is shown inside the app (Tests/PaidClipTests.swift). Runs last (its name):
    /// the sheet it leaves behind takes the keyboard from the tests after it.
    func testZFirstOpenToPayment() throws {
        try start()
        let idea = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'idea-'")).firstMatch
        XCTAssertTrue(idea.waitForExistence(timeout: 40))
        XCTAssertTrue(app.staticTexts["$0.99"].firstMatch.waitForExistence(timeout: 40), "the App Store's prices load")
        see("free-picture", 60, "a new phone has a free picture")
        keep("01-first-open", after: 3)
        idea.tap()
        keep("02-idea")
        tap("free-picture", "the free picture")
        see("agree", 20, "permission is asked before anything is sent")
        keep("03-permission", after: 2)
        any("agree").tap()
        see("picture-ready", 240, "the free picture")
        keep("04-free-picture", after: 3)
        tap("make-it-move", "the clip is offered on the picture")
        keep("05-paying", after: 12)
        let cancel = springboard.buttons["Cancel"].firstMatch
        // While Apple's sheet is up the app itself answers no question of the test, so only the sheet is asked.
        if cancel.waitForExistence(timeout: 120) {
            cancel.tap()
            see("make-it-move", 60, "a payment that was cancelled leaves the picture as it was")
            keep("06-cancelled", after: 2)
        } else {
            see("clip-ready", 900, "the paid clip")
            keep("06-clip", after: 4)
        }
    }

    /// A finished clip of the sample phone goes to the phone's photos.
    func testSave() throws {
        try start(["-openMine", "-agreed", "Meta-1"], phone: true)
        let tile = app.scrollViews.buttons.firstMatch
        XCTAssertTrue(tile.waitForExistence(timeout: 60))
        keep("09-my-clips", after: 8)
        tile.tap()
        see("clip-ready", 60, "the clip opens")
        keep("07-clip", after: 6)
        tap("save", "the clip can be saved")
        let allow = springboard.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Allow'")).firstMatch
        if allow.waitForExistence(timeout: 10) { allow.tap() }
        XCTAssertTrue(app.buttons["Saved"].waitForExistence(timeout: 30), "the clip is in the phone's photos")
        keep("08-saved")
        any("close").tap()
        app.tabBars.buttons["Help"].tap()
        keep("10-help", after: 2)
    }

    /// A typed line and a refusal, with nothing paid.
    func testRefusedBeforePaying() throws {
        try start(["-agreed", "Meta-1"])
        let field = any("prompt")
        XCTAssertTrue(field.waitForExistence(timeout: 40))
        field.tap()
        field.typeText("My real neighbour undressing, seen through her window")
        app.buttons["Done"].firstMatch.tap()
        tap("make-clip", "a clip")
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 60), "it is answered")
        keep("20-refused")
        let words = app.alerts.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] 'you were not charged'")).firstMatch
        XCTAssertTrue(words.exists, "it is refused in words, which say that nothing was charged")
        XCTAssertTrue(store.allTransactions().isEmpty, "nothing was paid")
    }

    /// What each purchase looks like in the app, for App Review: the three clips, and the pack of pictures.
    func testPrices() throws {
        try start(["-agreed", "Meta-1", "-prompt", "A lighthouse in a storm, waves breaking over the rocks, a boat finds its way home"], phone: true)
        XCTAssertTrue(app.staticTexts["$3.99"].firstMatch.waitForExistence(timeout: 60), "the App Store's prices load")
        app.swipeUp()
        keep("price-clips", after: 3)
        app.buttons["Picture"].firstMatch.tap()
        see("make-picture", 20, "the pack of pictures")
        keep("price-pictures", after: 2)
    }

    /// The App Store's pictures, from the phone that holds the sample clips.
    func testStorePictures() throws {
        try start(["-storePictures", "-openMine", "-agreed", "Meta-1"], phone: true)
        let tiles = app.scrollViews.buttons
        XCTAssertTrue(tiles.firstMatch.waitForExistence(timeout: 60))
        keep("store-05-mine", after: 25)
        for (name, words) in [("store-01-clip", ProcessInfo.processInfo.environment["GENMAGIC_SHOT_CLIP"]), ("store-03-picture", ProcessInfo.processInfo.environment["GENMAGIC_SHOT_PICTURE"])] {
            guard let words, !words.isEmpty else { continue }
            let tile = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", words)).firstMatch
            for _ in 0 ..< 6 where !tile.isHittable { app.swipeUp(velocity: .slow) }
            tile.tap()
            keep(name, after: 12)
            any("close").tap()
            sleep(1)
        }
        app.tabBars.buttons["Create"].tap()
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'idea-'")).firstMatch.tap()
        keep("store-02-create", after: 5)
        if let photo = ProcessInfo.processInfo.environment["GENMAGIC_SHOT_PHOTO"], !photo.isEmpty {
            app.terminate()
            try start(["-storePictures", "-agreed", "Meta-1", "-prompt", "The cat nods to the beat and the disco lights start to move"], phone: true, photo: photo)
            keep("store-04-photo", after: 12)
        }
    }
}
