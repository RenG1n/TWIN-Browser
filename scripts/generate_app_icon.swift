import AppKit
import CoreGraphics
import Foundation

let outputPath = CommandLine.arguments.dropFirst().first ?? ""
guard !outputPath.isEmpty else {
    fputs("Usage: generate_app_icon.swift <output-png-path>\n", stderr)
    exit(2)
}

let size = 1024
let colorSpace = CGColorSpaceCreateDeviceRGB()
guard let context = CGContext(
    data: nil,
    width: size,
    height: size,
    bitsPerComponent: 8,
    bytesPerRow: size * 4,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else {
    fputs("Unable to create AppIcon drawing context\n", stderr)
    exit(1)
}

context.setAllowsAntialiasing(true)
context.setShouldAntialias(true)
context.translateBy(x: 0, y: CGFloat(size))
context.scaleBy(x: 1, y: -1)

// White app-icon canvas. iOS applies the platform's icon mask at install time.
context.setFillColor(NSColor.white.cgColor)
context.fill(CGRect(x: 0, y: 0, width: size, height: size))

let center = CGPoint(x: 512, y: 512)
let radius: CGFloat = 446
let circleRect = CGRect(x: center.x - radius, y: center.y - radius,
                        width: radius * 2, height: radius * 2)
let circlePath = CGPath(ellipseIn: circleRect, transform: nil)
context.saveGState()
context.addPath(circlePath)
context.clip()
let colors = [
    NSColor(calibratedRed: 0.58, green: 0.05, blue: 1.0, alpha: 1).cgColor,
    NSColor(calibratedRed: 0.30, green: 0.00, blue: 0.91, alpha: 1).cgColor,
    NSColor(calibratedRed: 0.16, green: 0.00, blue: 0.77, alpha: 1).cgColor
] as CFArray
let locations: [CGFloat] = [0, 0.58, 1]
if let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: locations) {
    context.drawRadialGradient(gradient,
                               startCenter: CGPoint(x: 430, y: 350), startRadius: 10,
                               endCenter: center, endRadius: 610,
                               options: [.drawsAfterEndLocation])
}
context.restoreGState()

// Compass graduations.
context.saveGState()
context.addPath(circlePath)
context.clip()
context.setStrokeColor(NSColor(calibratedWhite: 1, alpha: 0.88).cgColor)
context.setLineCap(.round)
for index in 0..<36 {
    let angle = -CGFloat.pi / 2 + CGFloat(index) * 2 * CGFloat.pi / 36
    let major = index % 3 == 0
    let inner: CGFloat = major ? 350 : 365
    let outer: CGFloat = major ? 414 : 405
    let start = CGPoint(x: center.x + cos(angle) * inner,
                        y: center.y + sin(angle) * inner)
    let end = CGPoint(x: center.x + cos(angle) * outer,
                      y: center.y + sin(angle) * outer)
    context.setLineWidth(major ? 20 : 15)
    context.beginPath()
    context.move(to: start)
    context.addLine(to: end)
    context.strokePath()
}
context.restoreGState()

// Two-tone compass needle, matching the supplied TWIN artwork.
let needleJoin = CGPoint(x: 560, y: 550)
let northeastTip = CGPoint(x: 820, y: 250)
let southwestTip = CGPoint(x: 220, y: 780)

context.setFillColor(NSColor(calibratedRed: 0.94, green: 0.08, blue: 0.91, alpha: 1).cgColor)
context.beginPath()
context.move(to: center)
context.addLine(to: northeastTip)
context.addLine(to: needleJoin)
context.closePath()
context.fillPath()

context.setFillColor(NSColor.white.cgColor)
context.beginPath()
context.move(to: center)
context.addLine(to: needleJoin)
context.addLine(to: southwestTip)
context.closePath()
context.fillPath()

guard let image = context.makeImage() else {
    fputs("Unable to render AppIcon PNG\n", stderr)
    exit(1)
}
let bitmap = NSBitmapImageRep(cgImage: image)
guard let png = bitmap.representation(using: .png, properties: [:]) else {
    fputs("Unable to encode AppIcon PNG\n", stderr)
    exit(1)
}
let outputURL = URL(fileURLWithPath: outputPath)
try FileManager.default.createDirectory(at: outputURL.deletingLastPathComponent(),
                                        withIntermediateDirectories: true)
try png.write(to: outputURL, options: .atomic)
print("Generated TWIN AppIcon at \(outputPath)")
