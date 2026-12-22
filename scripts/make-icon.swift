// Draws the App Store icon (1024 px, opaque, full bleed: iOS rounds the corners itself) from the brand mark in
// apps/app/public/brand/icon.svg: five petals around a small centre, white on the brand blue so it stands out in a
// store list. Usage: swift scripts/make-icon.swift <out.png>
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let size = 1024
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
ctx.setFillColor(CGColor(srgbRed: 0x1D / 255, green: 0x74 / 255, blue: 0xF5 / 255, alpha: 1))
ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))
// SVG coordinates: 128 units, origin top left, centred on the mark's own centre.
ctx.translateBy(x: CGFloat(size) / 2, y: CGFloat(size) / 2 - 26)
ctx.scaleBy(x: 6.7, y: -6.7)
let petal = CGMutablePath()
petal.move(to: CGPoint(x: 0, y: -7))
petal.addCurve(to: CGPoint(x: 10, y: -40), control1: CGPoint(x: 5, y: -16), control2: CGPoint(x: 10, y: -29))
petal.addArc(center: CGPoint(x: 0, y: -40), radius: 10, startAngle: 0, endAngle: .pi, clockwise: true)
petal.addCurve(to: CGPoint(x: 0, y: -7), control1: CGPoint(x: -10, y: -29), control2: CGPoint(x: -5, y: -16))
petal.closeSubpath()
ctx.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
for i in 0 ..< 5 {
    ctx.saveGState()
    ctx.rotate(by: CGFloat(i) * 2 * .pi / 5)
    ctx.addPath(petal)
    ctx.fillPath()
    ctx.restoreGState()
}
let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: CommandLine.arguments[1]) as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
precondition(CGImageDestinationFinalize(dest))
