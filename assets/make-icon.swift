// Renders assets/icon.png: layered ridges that fade with distance, under a dawn sky.
// Run: swift assets/make-icon.swift assets/icon.png
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let size = 512.0
let inset = 40.0
let box = CGRect(x: inset, y: inset, width: size - 2 * inset, height: size - 2 * inset)

func rgb(_ hex: UInt32, _ alpha: Double = 1) -> CGColor {
    CGColor(srgbRed: Double((hex >> 16) & 0xff) / 255, green: Double((hex >> 8) & 0xff) / 255,
            blue: Double(hex & 0xff) / 255, alpha: alpha)
}

let ctx = CGContext(data: nil, width: Int(size), height: Int(size), bitsPerComponent: 8, bytesPerRow: 0,
                    space: CGColorSpace(name: CGColorSpace.sRGB)!,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!

let tile = CGPath(roundedRect: box, cornerWidth: box.width * 0.225, cornerHeight: box.width * 0.225, transform: nil)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -8), blur: 18, color: rgb(0x000000, 0.28))
ctx.addPath(tile)
ctx.setFillColor(rgb(0xffffff))
ctx.fillPath()
ctx.restoreGState()

ctx.addPath(tile)
ctx.clip()

let sky = CGGradient(colorsSpace: nil, colors: [rgb(0xfde6c8), rgb(0xfde6c8), rgb(0xcfe3f2), rgb(0x8fb9df)] as CFArray,
                     locations: [0, 0.40, 0.65, 1])!
ctx.drawLinearGradient(sky, start: CGPoint(x: 0, y: box.minY), end: CGPoint(x: 0, y: box.maxY), options: [])

let sun = CGPoint(x: box.minX + box.width * 0.70, y: box.minY + box.height * 0.68)
ctx.setFillColor(rgb(0xfff4e0, 0.95))
ctx.fillEllipse(in: CGRect(x: sun.x - 44, y: sun.y - 44, width: 88, height: 88))

// Each ridge, farthest first: (fill color, alternating peaks and valleys as shares of the tile).
let ridges: [(UInt32, [(Double, Double)])] = [
    (0xb4cbe0, [(0.0, 0.50), (0.14, 0.60), (0.26, 0.53), (0.42, 0.70), (0.60, 0.55), (0.80, 0.64), (1.0, 0.54)]),
    (0x7a9cc2, [(0.0, 0.40), (0.20, 0.52), (0.36, 0.42), (0.56, 0.55), (0.74, 0.43), (0.90, 0.50), (1.0, 0.45)]),
    (0x35587f, [(0.0, 0.30), (0.24, 0.40), (0.50, 0.26), (0.72, 0.38), (1.0, 0.27)]),
]
for (color, peaks) in ridges {
    let pts = peaks.map { CGPoint(x: box.minX + box.width * $0.0, y: box.minY + box.height * $0.1) }
    let path = CGMutablePath()
    path.move(to: CGPoint(x: box.minX, y: box.minY))
    path.addLine(to: pts[0])
    pts.dropFirst().forEach { path.addLine(to: $0) }
    path.addLine(to: CGPoint(x: box.maxX, y: box.minY))
    path.closeSubpath()
    ctx.addPath(path)
    ctx.setFillColor(rgb(color))
    ctx.fillPath()
}

let out = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon.png")
let dest = CGImageDestinationCreateWithURL(out as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
precondition(CGImageDestinationFinalize(dest), "failed to write \(out.path)")
