import AVFoundation
import Observation
import StoreKit
import SwiftUI

/// What this phone holds and makes, and the one path every clip takes: checked, paid, made, looked at, shown.
@MainActor
@Observable
final class Studio {
    let shop = Shop()
    private(set) var holdings = Holdings()
    private(set) var loaded = false
    /// What the screen waits on, in words. Nil when it waits on nothing.
    private(set) var busy: String?
    var problem: String?
    /// The clip or picture on screen.
    var open: Make?
    /// The request behind each clip made since the app opened, for "make it move" and "again".
    private(set) var requests: [String: MakeRequest] = [:]

    @ObservationIgnored private var following: Set<String> = []

    func start() async {
        shop.onCredited = { [weak self] in await self?.refresh() }
        async let store: Void = shop.start()
        await refresh()
        await store
    }

    func refresh() async {
        guard let h = try? await API.me() else { return }
        holdings = h
        loaded = true
        for m in h.makes where m.state == .making || (m.state == .done && m.checked != true) { follow(m) }
    }

    /// The free picture is still there. The server's word at the moment of making is the last one.
    var hasFree: Bool { holdings.free && !freeOver }
    private var freeOver = false

    func units(_ offer: Offer) -> Int { holdings.units[offer.id] ?? 0 }

    /// Makes one. A unit already held is used first; otherwise Apple's payment sheet opens, after the check has passed.
    func make(_ request: MakeRequest, purchase: PurchaseAction) async {
        guard busy == nil else { return }
        problem = nil
        defer { busy = nil }
        do {
            busy = said("Checking your idea")
            var ticket = try await API.check(request)
            let free = request.kind == .picture && hasFree
            if !free && units(request.offer) == 0 {
                busy = said("Waiting for the App Store")
                switch await shop.buy(request.offer, with: purchase) {
                case .paid: break
                case .cancelled: return
                case .waiting:
                    problem = said("Your purchase waits for approval. Once it is approved, it is here for you to use.")
                    return
                case .paidNotAdded:
                    problem = said("Your payment went through and is safe. GenMagic adds it as soon as the connection is back.")
                    return
                case .failed:
                    problem = said("The App Store could not take the payment. You were not charged.")
                    return
                }
            }
            busy = said("Starting")
            requests[request.id.uuidString.lowercased()] = request
            let waiting = Make(id: request.id.uuidString.lowercased(), state: .making, product: request.offer.id, prompt: request.prompt)
            open = waiting
            keep(waiting)
            var made: Make
            do { made = try await API.make(request, ticket: ticket, free: free) } catch let e as APIError where e.code == "check_again" {
                ticket = try await API.check(request)
                made = try await API.make(request, ticket: ticket, free: free)
            } catch let e as APIError where e.code == "offline" || e.code == "unavailable" {
                // It may have started all the same: the record says.
                follow(waiting)
                return
            }
            made.product = request.offer.id
            made.prompt = request.prompt
            keep(made)
            follow(made)
            await refresh()
        } catch let e as APIError {
            drop(request.id.uuidString.lowercased())
            if e.code == "no_free" { freeOver = true }
            problem = e.message
            await refresh()
        } catch {}
    }

    /// Follows a clip until it can be shown: the maker finishes it, then stills of it get the last check.
    func follow(_ make: Make) {
        guard !make.ready, make.state == .making || make.state == .done, following.insert(make.id).inserted else { return }
        Task {
            defer { following.remove(make.id) }
            var m = make
            var misses = 0
            while !Task.isCancelled {
                do {
                    if m.state == .making { m = merge(try await API.poll(m.id), into: m) }
                    if m.state == .done && m.checked != true { m = merge(try await look(m), into: m) }
                    misses = 0
                } catch let e as APIError where e.code == "not_found" {
                    misses += 1
                    if misses > 3 { drop(m.id); problem = said("It did not start. What you paid for is still yours."); return }
                } catch { misses += 1 }
                keep(m)
                if m.ready || m.state == .failed || m.state == .withheld { break }
                try? await Task.sleep(for: .seconds(misses > 3 ? 15 : 4))
            }
            if m.state != .making { await refresh() }
        }
    }

    private func merge(_ new: Make, into old: Make) -> Make {
        var m = new
        m.product = new.product ?? old.product
        m.prompt = new.prompt ?? old.prompt
        m.created = new.created ?? old.created
        return m
    }

    /// Stills of a finished clip, looked at by the content check before anybody sees it.
    private func look(_ m: Make) async throws -> Make {
        let file = try await API.file(m)
        let stills = await Self.stills(file, count: 6, side: 560).compactMap { $0.jpegData(compressionQuality: 0.6) }.map { "data:image/jpeg;base64,\($0.base64EncodedString())" }
        let seen = try await API.frames(m.id, stills)
        if seen.state == .withheld { try? FileManager.default.removeItem(at: file) }
        return seen
    }

    nonisolated static func stills(_ file: URL, count: Int, side: CGFloat) async -> [UIImage] {
        let asset = AVURLAsset(url: file)
        guard let length = try? await asset.load(.duration).seconds, length > 0 else { return [] }
        let g = AVAssetImageGenerator(asset: asset)
        g.appliesPreferredTrackTransform = true
        g.maximumSize = CGSize(width: side, height: side)
        // The moment itself: left alone it hands back the nearest key frame, which for a short clip is often the first one.
        g.requestedTimeToleranceBefore = CMTime(seconds: 0.2, preferredTimescale: 600)
        g.requestedTimeToleranceAfter = CMTime(seconds: 0.2, preferredTimescale: 600)
        var out: [UIImage] = []
        for i in 0 ..< count {
            let at = CMTime(seconds: length * (Double(i) + 0.5) / Double(count), preferredTimescale: 600)
            if let image = try? await g.image(at: at).image { out.append(UIImage(cgImage: image)) }
        }
        return out
    }

    private func keep(_ m: Make) {
        if open?.id == m.id { open = m }
        if let i = holdings.makes.firstIndex(where: { $0.id == m.id }) { holdings.makes[i] = m } else { holdings.makes.insert(m, at: 0) }
    }
    private func drop(_ id: String) {
        if open?.id == id { open = nil }
        holdings.makes.removeAll { $0.id == id }
    }

    func erase() async -> Bool {
        do { try await API.erase() } catch { problem = (error as? APIError)?.message ?? APIError.odd.message; return false }
        Files.clear()
        requests = [:]
        open = nil
        await refresh()
        return true
    }
}
