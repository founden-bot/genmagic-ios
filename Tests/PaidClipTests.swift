import AVFoundation
import StoreKit
import StoreKitTest
import SwiftUI
import XCTest
@testable import GenMagic

/// The whole path inside the app's own process: a new phone, its free picture, Apple's test payment, the clip.
/// Apple's test shop answers only the process that opened it (22 Dec 2026: opened by the UI walk's process, the app's
/// payment went to Apple's sandbox, which asks for a sign-in), so this is where a payment can be shown to go through.
/// It uses the app's own screens and the live server. scripts/walk.sh takes a picture of the phone all along.
@MainActor
final class PaidClipTests: XCTestCase {
    private func shop() throws -> SKTestSession {
        let s = try SKTestSession(contentsOf: XCTUnwrap(Bundle(for: Self.self).url(forResource: "GenMagic", withExtension: "storekit")))
        s.resetToDefaultState()
        s.clearTransactions()
        s.disableDialogs = true
        return s
    }

    /// The first process after an install may still ask Apple's sandbox; this one takes that turn and buys nothing.
    func testWarmUp() async throws {
        let store = try shop()
        let found = try await Product.products(for: Offer.all.map(\.id))
        XCTAssertEqual(found.count, 4)
        XCTAssertTrue(store.allTransactions().isEmpty)
    }

    func testFreePictureThenPaidClip() async throws {
        continueAfterFailure = false
        let store = try shop()
        XCTAssertNotNil(Walk.secret, "the walk's secret")
        UserDefaults.standard.removeObject(forKey: "identity")
        let studio = Studio(), till = Till()
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: Stage(till: till).environment(studio))
        window.makeKeyAndVisible()
        await studio.start()
        guard studio.loaded, studio.hasFree else { throw Stuck(what: "a new phone with a free picture (loaded \(studio.loaded))") }
        for (offer, price) in zip(Offer.all, ["$0.99", "$1.99", "$3.99", "$0.99"]) { XCTAssertEqual(studio.shop.price(offer), price) }
        let purchase = try XCTUnwrap(till.purchase)
        let idea = try XCTUnwrap(Idea.all.first)

        await studio.make(MakeRequest(kind: .picture, prompt: idea.prompt, shape: idea.shape, offer: .pictures), purchase: purchase)
        try await wait(studio, 240, "the free picture")
        XCTAssertTrue(store.allTransactions().isEmpty, "the first picture costs nothing")
        try await Task.sleep(for: .seconds(6))

        let picture = try XCTUnwrap(studio.open)
        let file = try await API.file(picture)
        let image = try XCTUnwrap(UIImage(contentsOfFile: file.path))
        let clip = Offer.clips[0]
        await studio.make(MakeRequest(kind: .video, prompt: idea.prompt, image: image.sendable(), shape: .nearest(to: image.size), offer: clip), purchase: purchase)
        if let p = studio.problem { throw Stuck(what: "the payment: \(p)") }
        let paid = store.allTransactions()
        XCTAssertEqual(paid.map(\.productIdentifier), [clip.id], "one purchase of one clip, and only one")
        XCTAssertNotEqual(studio.open?.id, picture.id, "the clip is being made")
        try await wait(studio, 900, "the paid clip")
        let made = try await API.file(XCTUnwrap(studio.open))
        let asset = AVURLAsset(url: made)
        let seconds = try await asset.load(.duration).seconds
        XCTAssertEqual(seconds, 8, accuracy: 1)
        let sound = try await asset.loadTracks(withMediaType: .audio)
        XCTAssertFalse(sound.isEmpty, "the clip has sound")
        XCTAssertEqual(studio.units(clip), 0, "what was paid for is used")
        for await t in Transaction.unfinished { XCTFail("a purchase was left open: \(t)") }
        print("PAID CLIP: \(paid.count) purchase of \(clip.id), clip of \(seconds) s with sound, \(paid[0].identifier)")
        try await Task.sleep(for: .seconds(14))
    }

    /// Paid, but the app never heard of it (the phone died, the connection was gone): it is there at the next start.
    func testCutOffPurchaseComesBack() async throws {
        let store = try shop()
        UserDefaults.standard.removeObject(forKey: "identity")
        let clip = Offer.clips[0]
        _ = try await store.buyProduct(identifier: clip.id)
        let studio = Studio()
        await studio.start()
        for _ in 0 ..< 60 where studio.units(clip) == 0 { try await Task.sleep(for: .seconds(1)) }
        XCTAssertEqual(studio.units(clip), 1, "the clip that was paid for is there")
        for await t in Transaction.unfinished { XCTFail("a purchase was left open: \(t)") }
    }

    private func wait(_ studio: Studio, _ seconds: Int, _ what: String) async throws {
        for _ in 0 ..< seconds {
            if studio.open?.ready == true { return }
            if let p = studio.problem { throw Stuck(what: "\(what): \(p)") }
            if let s = studio.open?.state, s == .failed || s == .withheld { throw Stuck(what: "\(what): \(s)") }
            try await Task.sleep(for: .seconds(1))
        }
        throw Stuck(what: "\(what) did not come in \(seconds) s")
    }
    private struct Stuck: Error { var what: String }
}

/// Holds the payment a button on the screen would use.
@MainActor private final class Till { var purchase: PurchaseAction? }

private struct Stage: View {
    let till: Till
    @Environment(\.purchase) private var purchase
    var body: some View {
        let _ = till.purchase = purchase
        RootView().tint(.brand).preferredColorScheme(.light)
    }
}
