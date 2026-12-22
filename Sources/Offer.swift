import SwiftUI

/// What the app sells, one App Store purchase each. The server's own list is apps/app/src/lib/ios-app/offers.ts.
struct Offer: Identifiable, Hashable {
    var id: String
    var seconds: Int?
    var name: String
    static let clips = [
        Offer(id: "co.genmagic.app.clip8", seconds: 8, name: "8 seconds"),
        Offer(id: "co.genmagic.app.clip15", seconds: 15, name: "15 seconds"),
        Offer(id: "co.genmagic.app.clip30", seconds: 30, name: "30 seconds"),
    ]
    static let pictures = Offer(id: "co.genmagic.app.pictures20", seconds: nil, name: "20 pictures")
    static let all = clips + [pictures]
}

enum Kind: String, CaseIterable, Codable { case video, picture }

enum Shape: String, CaseIterable, Codable {
    case tall = "9:16", portrait = "3:4", square = "1:1", landscape = "4:3", wide = "16:9"
    /// The three to choose from; a clip that starts from a photo takes the nearest of all five.
    static let choices: [Shape] = [.tall, .square, .wide]
    var ratio: CGFloat { switch self { case .tall: 9 / 16; case .portrait: 3 / 4; case .square: 1; case .landscape: 4 / 3; case .wide: 16 / 9 } }
    var name: String { switch self { case .tall: "Tall"; case .portrait: "Portrait"; case .square: "Square"; case .landscape: "Landscape"; case .wide: "Wide" } }
    static func nearest(to size: CGSize) -> Shape {
        let r = log(max(size.width, 1) / max(size.height, 1))
        return allCases.min { abs(log($0.ratio) - r) < abs(log($1.ratio) - r) } ?? .tall
    }
}

/// Everything one clip or picture is made from. The content check answers for exactly these words and this photo.
struct MakeRequest {
    var id = UUID()
    var kind: Kind
    var prompt: String
    /// The opening picture of a clip, as a JPEG data address.
    var image: String?
    var shape: Shape
    var offer: Offer

    var body: [String: Any] {
        var b: [String: Any] = ["kind": kind.rawValue, "prompt": prompt]
        if let image { b["image"] = image }
        return b
    }
}

/// A clip made with this app's own model, with the exact words that made it (Resources/Ideas/ideas.json).
struct Idea: Codable, Identifiable, Hashable {
    var id: String
    var title: String
    var prompt: String
    var shape: Shape
    var clip: URL? { Bundle.main.url(forResource: id, withExtension: "mp4", subdirectory: "Ideas") }
    var poster: URL? { Bundle.main.url(forResource: id, withExtension: "jpg", subdirectory: "Ideas") }

    static let all: [Idea] = {
        guard let url = Bundle.main.url(forResource: "ideas", withExtension: "json", subdirectory: "Ideas"), let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([Idea].self, from: data)) ?? []
    }()
}
