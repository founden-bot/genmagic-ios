// film.swift <in> <out|-> <start s> <end s> [x w]: the phone's own width out of a square film, at half its size, cut to the part wanted. Without
// x and w it finds them: the columns that are not black in ten frames.
import AVFoundation
import CoreImage
let a = CommandLine.arguments
let asset = AVURLAsset(url: URL(fileURLWithPath: a[1]))
let sem = DispatchSemaphore(value: 0)
Task {
    let track = try await asset.loadTracks(withMediaType: .video)[0]
    let size = try await track.load(.naturalSize), length = try await asset.load(.duration).seconds
    print("film", size, length)
    var x = 0.0, w = Double(size.width)
    if a.count > 6 { x = Double(a[5])!; w = Double(a[6])! } else {
        let g = AVAssetImageGenerator(asset: asset); var lo = Int(size.width), hi = 0
        for i in 1 ... 10 {
            let (im, _) = try await g.image(at: CMTime(seconds: length * Double(i) / 11, preferredTimescale: 600))
            var px = [UInt8](repeating: 0, count: im.width * 64 * 4)
            let c = CGContext(data: &px, width: im.width, height: 64, bitsPerComponent: 8, bytesPerRow: im.width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
            c.draw(im, in: CGRect(x: 0, y: 0, width: im.width, height: 64))
            for col in 0 ..< im.width { var top = 0; for r in 0 ..< 64 { top = max(top, Int(px[(r * im.width + col) * 4]), Int(px[(r * im.width + col) * 4 + 1]), Int(px[(r * im.width + col) * 4 + 2])) }; if top > 40 { lo = min(lo, col); hi = max(hi, col) } }
        }
        x = Double(lo); w = Double(hi - lo + 1)
    }
    x = (x / 4).rounded(.up) * 4; w = (w / 4).rounded(.down) * 4
    print("phone at", x, "width", w)
    if a[2] == "-" { sem.signal(); return }
    let comp = AVMutableVideoComposition(); comp.renderSize = CGSize(width: w / 2, height: size.height / 2); comp.frameDuration = CMTime(value: 1, timescale: 30)
    let one = AVMutableVideoCompositionInstruction(); one.timeRange = CMTimeRange(start: .zero, duration: try await asset.load(.duration))
    let layer = AVMutableVideoCompositionLayerInstruction(assetTrack: track); layer.setTransform(CGAffineTransform(translationX: -x, y: 0).concatenating(CGAffineTransform(scaleX: 0.5, y: 0.5)), at: .zero)
    one.layerInstructions = [layer]; comp.instructions = [one]
    let e = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetHighestQuality)!
    e.videoComposition = comp; e.timeRange = CMTimeRange(start: CMTime(seconds: Double(a[3])!, preferredTimescale: 600), end: CMTime(seconds: Double(a[4])!, preferredTimescale: 600))
    try? FileManager.default.removeItem(atPath: a[2])
    e.fileLengthLimit = 15_000_000
    e.outputURL = URL(fileURLWithPath: a[2]); e.outputFileType = .mp4
    await e.export(); print("export", e.status.rawValue, e.error.map { "\($0)" } ?? ""); sem.signal()
}
sem.wait()
