import AVKit
import SwiftUI

extension Color {
    static let brand = Color(red: 0x1D / 255, green: 0x74 / 255, blue: 0xF5 / 255)
    static let page = Color.white
    static let card = Color(white: 0.955)
}

/// GenMagic's mark: five petals around a small centre (public/brand/icon.svg).
struct Mark: View {
    var spins = false
    @State private var turned = false
    var body: some View {
        ZStack {
            ForEach(0 ..< 5) { i in
                Petal().fill(Color.brand)
                    .opacity(spins ? (turned ? 1 : 0.25) : 1)
                    .animation(spins ? .easeInOut(duration: 0.75).repeatForever(autoreverses: true).delay(Double(i) * 0.15) : nil, value: turned)
                    .rotationEffect(.degrees(Double(i) * 72))
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .onAppear { turned = true }
        .accessibilityHidden(true)
    }
}

struct Petal: SwiftUI.Shape {
    func path(in r: CGRect) -> Path {
        let k = min(r.width, r.height) / 128
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.midX + (x - 64) * k, y: r.midY + (y - 64) * k) }
        var path = Path()
        path.move(to: p(64, 57))
        path.addCurve(to: p(74, 24), control1: p(69, 48), control2: p(74, 35))
        path.addArc(center: p(64, 24), radius: 10 * k, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: true)
        path.addCurve(to: p(64, 57), control1: p(54, 35), control2: p(59, 48))
        path.closeSubpath()
        return path
    }
}

struct BigButton: ButtonStyle {
    var quiet = false
    @Environment(\.isEnabled) private var on
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 54)
            .foregroundStyle(quiet ? Color.primary : Color.white)
            .background(quiet ? Color.card : Color.brand, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .opacity(on ? (configuration.isPressed ? 0.8 : 1) : 0.45)
    }
}

/// A clip that plays round and round: silent in the ideas, with its sound when it is the person's own.
struct LoopingClip: UIViewRepresentable {
    var url: URL
    var sound = false
    var playing = true
    var fill = true

    func makeUIView(context: Context) -> LoopView { LoopView() }
    func updateUIView(_ v: LoopView, context: Context) { v.show(url, sound: sound, playing: playing, fill: fill) }
    static func dismantleUIView(_ v: LoopView, coordinator: ()) { v.stop() }

    final class LoopView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        private var player: AVQueuePlayer?
        private var looper: AVPlayerLooper?
        private var url: URL?

        func show(_ new: URL, sound: Bool, playing: Bool, fill: Bool) {
            let layer = self.layer as! AVPlayerLayer
            layer.videoGravity = fill ? .resizeAspectFill : .resizeAspect
            if new != url {
                url = new
                let p = AVQueuePlayer()
                p.preventsDisplaySleepDuringVideoPlayback = sound
                looper = AVPlayerLooper(player: p, templateItem: AVPlayerItem(url: new))
                player = p
                layer.player = p
            }
            player?.isMuted = !sound
            if sound { try? AVAudioSession.sharedInstance().setCategory(.playback) } else { try? AVAudioSession.sharedInstance().setCategory(.ambient) }
            playing ? player?.play() : player?.pause()
        }
        func stop() { player?.pause(); looper = nil; player = nil }
    }
}

/// The picture of a clip or a picture, from the phone's own copy.
struct Thumb: View {
    var make: Make
    @State private var image: UIImage?
    var body: some View {
        Color.card
            .overlay { if let image { Image(uiImage: image).resizable().scaledToFill() } else if !make.ready { Mark(spins: make.state == .making || make.state == .done).frame(width: 44).opacity(make.state == .failed || make.state == .withheld ? 0.25 : 1) } }
            .clipped()
            .task(id: make.ready) {
                guard make.ready, image == nil, let file = try? await API.file(make) else { return }
                image = make.isPicture ? await UIImage(contentsOfFile: file.path)?.byPreparingThumbnail(ofSize: CGSize(width: 480, height: 480 / Self.ratio(file))) : await Studio.stills(file, count: 1, side: 640).first
            }
    }
    private static func ratio(_ file: URL) -> CGFloat {
        guard let size = UIImage(contentsOfFile: file.path)?.size, size.height > 0 else { return 1 }
        return size.width / size.height
    }
}

extension UIImage {
    /// A photo made small enough to send: a JPEG of at most `side` points, upright.
    func sendable(side: CGFloat = 1280) -> String? {
        let k = min(1, side / max(size.width, size.height))
        let to = CGSize(width: (size.width * k).rounded(), height: (size.height * k).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let small = UIGraphicsImageRenderer(size: to, format: format).image { _ in draw(in: CGRect(origin: .zero, size: to)) }
        return small.jpegData(compressionQuality: 0.85).map { "data:image/jpeg;base64,\($0.base64EncodedString())" }
    }
}
