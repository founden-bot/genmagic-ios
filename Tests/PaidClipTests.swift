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

    /// Which way of paying Apple's test shop answers here, each given 40 seconds. Nothing reaches GenMagic's server.
    func testWaysToPay() async throws {
        let store = try shop()
        let found = try await Product.products(for: [Offer.clips[0].id])
        let product = try XCTUnwrap(found.first)
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let till = Till(), window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView: Counter(till: till))
        window.makeKeyAndVisible()
        try await Task.sleep(for: .seconds(2))
        print("PAY scene \(scene.activationState.rawValue), within \(Walk.within), can pay \(AppStore.canMakePayments)")
        let owner = UUID()
        await answer("session.buyProduct") { let r = try await store.buyProduct(identifier: product.id, options: [.appAccountToken(owner)]); return "\(r.id)" }
        await answer("product.purchase") { let r = try await product.purchase(options: [.appAccountToken(owner)]); return "\(r)" }
        if #available(iOS 18.2, *) { await answer("purchase(confirmIn: controller)") { let r = try await product.purchase(confirmIn: window.rootViewController!, options: [.appAccountToken(owner)]); return "\(r)" } }
        let action = try XCTUnwrap(till.purchase)
        await answer("PurchaseAction") { let r = try await action(product, options: [.appAccountToken(owner)]); return "\(r)" }
        print("PAY recorded \(store.allTransactions().count)")
    }
    private func answer(_ way: String, _ pay: @escaping @MainActor () async throws -> String) async {
        let from = Date(), done = expectation(description: way)
        let t = Task { @MainActor in
            do { let r = try await pay(); print("PAY \(way): \(r.prefix(300)) after \(Int(Date().timeIntervalSince(from))) s") } catch { print("PAY \(way): error \(error)") }
            done.fulfill()
        }
        if await XCTWaiter.fulfillment(of: [done], timeout: 40) != .completed { print("PAY \(way): no answer in 40 s"); t.cancel() }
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
        defer { window.isHidden = true }  // kept to the end: a payment's answer comes back to the screen that asked
        // As in the app: it starts by itself, and the screen goes on with what is there.
        let running = Task { await studio.start() }
        defer { running.cancel() }
        for _ in 0 ..< 180 where !studio.loaded || Offer.all.contains(where: { studio.shop.price($0) == nil }) { try await Task.sleep(for: .seconds(1)) }
        guard studio.loaded, studio.hasFree else { throw Stuck(what: "a new phone with a free picture (loaded \(studio.loaded))") }
        print("PAY prices \(Offer.all.map { studio.shop.price($0) ?? "none" })")
        for (offer, price) in zip(Offer.all, ["$0.99", "$1.99", "$3.99", "$0.99"]) { XCTAssertEqual(studio.shop.price(offer), price) }
        let purchase = try XCTUnwrap(till.purchase)
        let idea = try XCTUnwrap(Idea.all.first)

        await studio.make(MakeRequest(kind: .picture, prompt: idea.prompt, shape: idea.shape, offer: .pictures), purchase: purchase)
        try await wait(studio, 240, "the free picture")
        print("PAY free picture ready")
        XCTAssertTrue(store.allTransactions().isEmpty, "the first picture costs nothing")
        try await Task.sleep(for: .seconds(6))

        let picture = try XCTUnwrap(studio.open)
        let clip = Offer.clips[0]
        // "Make it move, $0.99" on the picture's own screen. The test shop's first payment takes over a minute; asked for
        // from a screen that lies under another one, it never answers.
        let button = try XCTUnwrap(Walk.buttons["make-it-move"], "the clip is offered on the picture")
        button()
        for _ in 0 ..< 300 where studio.open?.id == picture.id && studio.problem == nil { try await Task.sleep(for: .seconds(1)) }
        if let p = studio.problem { throw Stuck(what: "the payment: \(p)") }
        if studio.open?.id == picture.id { throw Stuck(what: "the payment has no answer (\(studio.busy ?? "nothing"), \(store.allTransactions().count) recorded)") }
        print("PAY the clip is being made")
        let paid = store.allTransactions()
        XCTAssertEqual(paid.map(\.productIdentifier), [clip.id], "one purchase of one clip, and only one")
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
        let studio = Studio(), running = Task { await studio.start() }
        defer { running.cancel() }
        for _ in 0 ..< 180 where studio.units(clip) == 0 { try await Task.sleep(for: .seconds(1)) }
        XCTAssertEqual(studio.units(clip), 1, "the clip that was paid for is there")
        // The clip shows as soon as the server has the purchase; the app closes it with Apple a moment later (24 Dec 2026).
        var open = 1
        for _ in 0 ..< 20 where open > 0 {
            open = 0
            for await _ in Transaction.unfinished { open += 1 }
            if open > 0 { try await Task.sleep(for: .seconds(1)) }
        }
        XCTAssertEqual(open, 0, "a purchase was left open")
        XCTAssertEqual(studio.units(clip), 1, "it is there once, not twice")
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

private struct Counter: View {
    let till: Till
    @Environment(\.purchase) private var purchase
    var body: some View {
        let _ = till.purchase = purchase
        Text("Paying").font(.largeTitle)
    }
}

private struct Stage: View {
    let till: Till
    @Environment(\.purchase) private var purchase
    var body: some View {
        let _ = till.purchase = purchase
        RootView().tint(.brand).preferredColorScheme(.light)
    }
}
