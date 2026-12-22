import Foundation

/// One clip or picture this phone made or is making.
struct Make: Codable, Identifiable, Equatable {
    enum State: String, Codable { case making, done, failed, withheld }
    var id: String
    var state: State
    var product: String?
    var prompt: String?
    var url: String?
    var error: String?
    var checked: Bool?
    var created: String?

    var isPicture: Bool { product == Offer.pictures.id }
    /// Ready to be shown: finished, and looked at once more.
    var ready: Bool { state == .done && checked == true && url != nil }
}

struct Holdings: Codable, Equatable {
    var blocked = false
    /// The phone's one free picture is still there.
    var free = false
    var units: [String: Int] = [:]
    var makes: [Make] = []
}

/// Words in the phone's language (Resources/<language>.lproj, written by scripts/strings.py).
func said(_ words: String.LocalizationValue) -> String { String(localized: words) }
/// The server answers in English; on a phone in another language its codes are said in that language.
let inEnglish = Bundle.main.preferredLocalizations.first?.hasPrefix("en") != false

struct APIError: LocalizedError {
    var code: String
    /// The server's own words.
    var answer: String?
    var errorDescription: String? { message }
    static let offline = APIError(code: "offline")
    static let odd = APIError(code: "unavailable")

    var message: String {
        if inEnglish, let answer { return answer }
        switch code {
        case "offline": return said("No connection. Check your internet and try again.")
        case "policy": return said("This breaks our rules, so it was not made. You were not charged. Change the words or the photo.")
        case "blocked": return said("GenMagic is closed on this phone because of requests that break our rules. If you think this is a mistake, write to hello@genmagic.co.")
        case "bad_photo": return said("That photo could not be opened. Pick another one.")
        case "slow_down": return said("That is a lot of tries in an hour. Take a short break and try again.")
        case "no_free": return said("Your free picture is used.")
        case "long_prompt": return said("Use fewer words.")
        case "unavailable": return said("GenMagic could not be reached just now. Try again in a moment.")
        default: return answer ?? said("GenMagic could not be reached just now. Try again in a moment.")
        }
    }
}

/// GenMagic's server (apps/app/src/app/api/ios): checks a request, records an App Store purchase, makes the clip.
enum API {
    static let site = URL(string: "https://genmagic.co")!
    private static let session: URLSession = {
        let c = URLSessionConfiguration.default
        c.timeoutIntervalForRequest = 60
        c.timeoutIntervalForResource = 600
        c.waitsForConnectivity = false
        c.httpAdditionalHeaders = ["User-Agent": "GenMagic-iOS/\(Bundle.main.infoDictionary?["CFBundleShortVersionString"] ?? "1.0") (co.genmagic.app)"]
        return URLSession(configuration: c)
    }()

    static func send<T: Decodable>(_ path: String, _ body: [String: Any]? = nil, timeout: TimeInterval = 60) async throws -> T {
        var r = URLRequest(url: site.appendingPathComponent("api/ios/\(path)"), timeoutInterval: timeout)
        r.setValue(Identity.header, forHTTPHeaderField: "Authorization")
        r.setValue("application/json", forHTTPHeaderField: "Accept")
        // The automated walk through the app names itself, so the simulator's test purchases count for it alone.
        if let secret = Walk.secret { r.setValue(secret, forHTTPHeaderField: "x-genmagic-test") }
        if let body {
            r.httpMethod = "POST"
            r.setValue("application/json", forHTTPHeaderField: "Content-Type")
            r.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        let data: Data, response: URLResponse
        do { (data, response) = try await session.data(for: r) } catch let e as URLError {
            if e.code == .cancelled { throw CancellationError() }
            throw e.code == .timedOut ? APIError.odd : APIError.offline
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200 ..< 300).contains(status) else {
            let refused = try? JSONDecoder().decode(Refusal.self, from: data)
            guard let error = refused?.error else { throw APIError.odd }
            throw APIError(code: refused?.code ?? "unavailable", answer: error)
        }
        guard let value = try? JSONDecoder().decode(T.self, from: data) else { throw APIError.odd }
        return value
    }

    private struct Refusal: Decodable { var code: String?; var error: String? }
    struct Ticket: Decodable { var ticket: String }
    struct One: Decodable { var make: Make }
    struct Done: Decodable { var ok: Bool }

    static func me() async throws -> Holdings { try await send("me") }
    static func check(_ r: MakeRequest) async throws -> String { try await (send("check", r.body) as Ticket).ticket }
    static func purchase(_ signed: String) async throws { let _: Done = try await send("purchase", ["transaction": signed]) }
    static func make(_ r: MakeRequest, ticket: String, free: Bool) async throws -> Make {
        var b = r.body
        b["id"] = r.id.uuidString.lowercased()
        b["product"] = r.offer.id
        b["aspect"] = r.shape.rawValue
        b["ticket"] = ticket
        b["free"] = free
        return try await (send("make", b, timeout: 300) as One).make
    }
    static func poll(_ id: String) async throws -> Make { try await (send("make/\(id)", timeout: 90) as One).make }
    static func frames(_ id: String, _ stills: [String]) async throws -> Make { try await (send("frames", ["id": id, "frames": stills]) as One).make }
    static func report(_ id: String, _ why: String) async throws { let _: Done = try await send("report", ["id": id, "why": why]) }
    static func erase() async throws { let _: Done = try await send("erase", [:]) }

    /// A finished file, kept on the phone so it plays without a connection.
    static func file(_ make: Make) async throws -> URL {
        guard let address = make.url, let url = URL(string: address) else { throw APIError.odd }
        let kept = Files.folder.appendingPathComponent("\(make.id).\(url.pathExtension.isEmpty ? (make.isPicture ? "png" : "mp4") : url.pathExtension)")
        if FileManager.default.fileExists(atPath: kept.path) { return kept }
        let (temporary, response) = try await session.download(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw APIError.odd }
        try? FileManager.default.removeItem(at: kept)
        try FileManager.default.moveItem(at: temporary, to: kept)
        return kept
    }
}

enum Files {
    static let folder: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Made", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        // They can be fetched again, so they stay out of the phone's backup.
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var folder = base
        try? folder.setResourceValues(values)
        return folder
    }()
    static func clear() {
        for f in (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] { try? FileManager.default.removeItem(at: f) }
    }
}
