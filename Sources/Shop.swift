import Observation
import StoreKit
import SwiftUI

private typealias Transaction = StoreKit.Transaction

/// The App Store side: what the four products cost here, buying one, and handing Apple's signed receipt to GenMagic.
/// A purchase is finished only once the server has recorded it, so one that was cut off comes back by itself.
@MainActor
@Observable
final class Shop {
    private(set) var products: [String: Product] = [:]
    private(set) var loadFailed = false
    @ObservationIgnored private var updates: Task<Void, Never>?
    @ObservationIgnored var onCredited: () async -> Void = {}

    func price(_ offer: Offer) -> String? { Walk.storePictures ? nil : products[offer.id]?.displayPrice }

    func start() async {
        if updates == nil {
            updates = Task { [weak self] in
                for await result in Transaction.updates { if await self?.credit(result) == true { await self?.onCredited() } }
            }
        }
        await load()
        await claimWaiting()
    }

    func load() async {
        let found = (try? await Product.products(for: Offer.all.map(\.id))) ?? []
        for p in found { products[p.id] = p }
        loadFailed = products.isEmpty
    }

    /// Purchases the server has not heard of yet. True when at least one was added.
    @discardableResult
    func claimWaiting() async -> Bool {
        var any = false
        for await result in Transaction.unfinished { if await credit(result) { any = true } }
        if any { await onCredited() }
        return any
    }

    private func credit(_ result: VerificationResult<Transaction>) async -> Bool {
        // The phone's own look at Apple's signature can be wrong (a clock that is off), and the person has paid: GenMagic's
        // server checks the signature itself and has the last word.
        let t = result.unsafePayloadValue
        if t.revocationDate != nil { await t.finish(); return false }
        // Bought on another phone of the same Apple account: that phone hands it over itself.
        if let owner = t.appAccountToken, owner != Identity.current.id { return false }
        do {
            try await API.purchase(result.jwsRepresentation)
            await t.finish()
            return true
        } catch {
            return false
        }
    }

    enum Outcome { case paid, paidNotAdded, waiting, cancelled, failed }

    func buy(_ offer: Offer, with purchase: PurchaseAction) async -> Outcome {
        if products[offer.id] == nil { await load() }
        guard let product = products[offer.id] else { return .failed }
        do {
            switch try await purchase(product, options: [.appAccountToken(Identity.current.id)]) {
            case .success(let result):
                // The server may be out of reach for a moment right after a payment.
                for pause in [0, 2, 5] {
                    if pause > 0 { try? await Task.sleep(for: .seconds(pause)) }
                    if await credit(result) { return .paid }
                }
                return .paidNotAdded
            case .pending: return .waiting
            case .userCancelled: return .cancelled
            @unknown default: return .failed
            }
        } catch {
            return .failed
        }
    }
}
