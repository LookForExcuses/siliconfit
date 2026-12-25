import AppKit
import CoreGraphics
import Foundation

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: generate_icon.swift <output_icns_path>\n", stderr)
    exit(1)
}

let outputIcns = CommandLine.arguments[1]
let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("SiliconFitIcon.iconset")
try? FileManager.default.removeItem(at: tmpDir)
try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)

let specs: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024),
]

func renderIcon(size: Int) -> Data? {
    let s = CGFloat(size)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }

    let inset = s * 0.08
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let corner = rect.width * 0.225
    let squircle = CGPath(roundedRect: rect, cornerWidth: corner, cornerHeight: corner, transform: nil)

    ctx.saveGState()
    ctx.addPath(squircle)
    ctx.clip()

    let bgColors = [
        CGColor(red: 0.105, green: 0.115, blue: 0.145, alpha: 1.0),
        CGColor(red: 0.051, green: 0.055, blue: 0.071, alpha: 1.0)
    ] as CFArray
    if let grad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            grad,
            start: CGPoint(x: s * 0.5, y: rect.maxY),
            end: CGPoint(x: s * 0.5, y: rect.minY),
            options: []
        )
    }

    // Subtle 1px rim highlight.
    ctx.addPath(squircle)
    ctx.setStrokeColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.14))
    ctx.setLineWidth(max(1.0, s * 0.015))
    ctx.strokePath()

    // Inner silicon die frame.
    let dieSide = rect.width * 0.52
    let dieRect = CGRect(
        x: (s - dieSide) / 2.0,
        y: (s - dieSide) / 2.0,
        width: dieSide,
        height: dieSide
    )
    let diePath = CGPath(roundedRect: dieRect, cornerWidth: dieSide * 0.16, cornerHeight: dieSide * 0.16, transform: nil)
    ctx.setFillColor(CGColor(red: 0.13, green: 0.145, blue: 0.18, alpha: 1.0))
    ctx.addPath(diePath)
    ctx.fillPath()

    ctx.setStrokeColor(CGColor(red: 0.96, green: 0.65, blue: 0.14, alpha: 0.85))
    ctx.setLineWidth(max(1.5, s * 0.028))
    ctx.addPath(diePath)
    ctx.strokePath()

    // Pin notches on four sides of die.
    let pinColor = CGColor(red: 0.96, green: 0.65, blue: 0.14, alpha: 0.65)
    ctx.setFillColor(pinColor)
    let pinThick = max(1.0, s * 0.032)
    let pinLen = s * 0.075
    for offset in [-0.14, 0.0, 0.14] {
        let cx = s * (0.5 + offset)
        let cy = s * (0.5 + offset)
        ctx.fill(CGRect(x: cx - pinThick / 2, y: dieRect.maxY, width: pinThick, height: pinLen))
        ctx.fill(CGRect(x: cx - pinThick / 2, y: dieRect.minY - pinLen, width: pinThick, height: pinLen))
        ctx.fill(CGRect(x: dieRect.minX - pinLen, y: cy - pinThick / 2, width: pinLen, height: pinThick))
        ctx.fill(CGRect(x: dieRect.maxX, y: cy - pinThick / 2, width: pinLen, height: pinThick))
    }

    // Center unified-memory bar gauge (emerald safe bar + amber accent core).
    let barW = dieSide * 0.56
    let barH = max(2.0, dieSide * 0.16)
    let barX = (s - barW) / 2.0
    let barY = (s - barH) / 2.0
    let coreBar = CGPath(roundedRect: CGRect(x: barX, y: barY, width: barW, height: barH), cornerWidth: barH * 0.4, cornerHeight: barH * 0.4, transform: nil)
    ctx.setFillColor(CGColor(red: 0.96, green: 0.65, blue: 0.14, alpha: 1.0))
    ctx.addPath(coreBar)
    ctx.fillPath()

    ctx.restoreGState()

    guard let image = ctx.makeImage() else { return nil }
    let rep = NSBitmapImageRep(cgImage: image)
    return rep.representation(using: .png, properties: [:])
}

for (name, size) in specs {
    guard let png = renderIcon(size: size) else {
        fputs("Failed to render \(name)\n", stderr)
        exit(1)
    }
    try png.write(to: tmpDir.appendingPathComponent(name))
}

let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["-c", "icns", tmpDir.path, "-o", outputIcns]
try process.run()
process.waitUntilExit()
try? FileManager.default.removeItem(at: tmpDir)
exit(process.terminationStatus)
