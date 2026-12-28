#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

// Renders Gui's canonical icon (silver ring + dark glass gradient + top-left "$G_" mark from
// installer/make-icon.py) on Apple's 1024x1024 macOS icon grid (824x824 tile + soft drop shadow)
// and packs all required sizes into AppIcon.icns using `iconutil`.

guard CommandLine.arguments.count >= 2 else {
    fputs("usage: make-icns.swift <output.icns> [preview.png]\n", stderr)
    exit(1)
}

let outputIcns = URL(fileURLWithPath: CommandLine.arguments[1])
let previewPng = CommandLine.arguments.count >= 3 ? URL(fileURLWithPath: CommandLine.arguments[2]) : nil

func makeColor(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
    CGColor(colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!, components: [r / 255.0, g / 255.0, b / 255.0, a])!
}

func renderIcon(size px: Int) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: px,
        pixelsHigh: px,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .calibratedRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = NSSize(width: px, height: px)

    NSGraphicsContext.saveGraphicsState()
    let nsCtx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = nsCtx
    let ctx = nsCtx.cgContext

    let s = CGFloat(px)
    // Flip to top-left origin to match installer/make-icon.py coordinates
    ctx.translateBy(x: 0, y: s)
    ctx.scaleBy(x: 1, y: -1)
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high

    // macOS HIG icon grid: ~824/1024 tile centered with subtle downward shadow
    let margin = s * (100.0 / 1024.0)
    let tileSide = s - margin * 2.0
    let tileRect = CGRect(x: margin, y: margin, width: tileSide, height: tileSide)
    let radius = tileSide * 0.225
    let outerPath = CGPath(roundedRect: tileRect, cornerWidth: radius, cornerHeight: radius, transform: nil)

    // Soft ambient shadow under the tile
    if px >= 32 {
        ctx.saveGState()
        ctx.setShadow(
            offset: CGSize(width: 0, height: -s * 0.018),
            blur: s * 0.032,
            color: makeColor(0, 0, 0, 0.36)
        )
        ctx.addPath(outerPath)
        ctx.setFillColor(makeColor(196, 202, 211))
        ctx.fillPath()
        ctx.restoreGState()
    }

    // Outer silver ring (drawn from 32px up, matching make-icon.py)
    let hasRing = px >= 32
    let frameThickness = hasRing ? max(1.0, round(tileSide * 0.050)) : 0.0
    if hasRing {
        ctx.saveGState()
        ctx.addPath(outerPath)
        ctx.clip()
        let ringColors = [makeColor(214, 220, 228), makeColor(178, 185, 196)] as CFArray
        let ringGrad = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colors: ringColors, locations: [0.0, 1.0])!
        ctx.drawLinearGradient(
            ringGrad,
            start: CGPoint(x: tileRect.midX, y: tileRect.minY),
            end: CGPoint(x: tileRect.midX, y: tileRect.maxY),
            options: []
        )
        ctx.restoreGState()
    }

    // Inner dark glass gradient tile
    let innerRect = tileRect.insetBy(dx: frameThickness, dy: frameThickness)
    let innerRadius = max(2.0, radius - frameThickness)
    let innerPath = CGPath(roundedRect: innerRect, cornerWidth: innerRadius, cornerHeight: innerRadius, transform: nil)

    ctx.saveGState()
    ctx.addPath(innerPath)
    ctx.clip()
    let bgColors = [makeColor(27, 32, 41), makeColor(16, 20, 26)] as CFArray
    let bgGrad = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colors: bgColors, locations: [0.0, 1.0])!
    ctx.drawLinearGradient(
        bgGrad,
        start: CGPoint(x: innerRect.midX, y: innerRect.minY),
        end: CGPoint(x: innerRect.midX, y: innerRect.maxY),
        options: []
    )
    ctx.restoreGState()

    // Dark shoulder where glass meets the silver ring
    if hasRing {
        ctx.saveGState()
        ctx.addPath(innerPath)
        ctx.setStrokeColor(makeColor(9, 11, 15))
        ctx.setLineWidth(max(1.0, tileSide * 0.008))
        ctx.strokePath()
        ctx.restoreGState()
    } else {
        ctx.saveGState()
        ctx.addPath(innerPath)
        ctx.setStrokeColor(makeColor(51, 62, 78))
        ctx.setLineWidth(max(0.75, tileSide * 0.014))
        ctx.strokePath()
        ctx.restoreGState()
    }

    // Top-left "$G_" mark matching make-icon.py (n-corner-bar)
    let insetRatio: CGFloat = px >= 64 ? 0.160 : (px >= 32 ? 0.150 : 0.140)
    let markFontSize = tileSide * (px >= 64 ? 0.31 : 0.34)
    let font = NSFont(name: "Menlo-Bold", size: markFontSize)
        ?? NSFont.monospacedSystemFont(ofSize: markFontSize, weight: .bold)

    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: NSColor.white,
    ]
    let text = NSAttributedString(string: "$G", attributes: attrs)
    let line = CTLineCreateWithAttributedString(text)
    var ascent: CGFloat = 0
    var descent: CGFloat = 0
    var leading: CGFloat = 0
    let textWidth = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))

    let markX = tileRect.minX + tileSide * insetRatio
    let baselineY = tileRect.minY + tileSide * insetRatio + ascent * 0.88

    ctx.saveGState()
    ctx.textMatrix = CGAffineTransform(scaleX: 1.0, y: -1.0)
    ctx.textPosition = CGPoint(x: markX, y: baselineY)
    CTLineDraw(line, ctx)
    ctx.restoreGState()

    // Cmd-style horizontal bar cursor sitting on the baseline
    let barX = markX + textWidth + tileSide * 0.022
    let barW = tileSide * 0.145
    let barH = max(1.5, tileSide * 0.040)
    let barY = baselineY - barH + tileSide * 0.008
    let barRect = CGRect(x: barX, y: barY, width: barW, height: barH)
    let barPath = CGPath(roundedRect: barRect, cornerWidth: barH * 0.5, cornerHeight: barH * 0.5, transform: nil)
    ctx.addPath(barPath)
    ctx.setFillColor(makeColor(255, 255, 255))
    ctx.fillPath()

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

let fm = FileManager.default
let tmpDir = fm.temporaryDirectory.appendingPathComponent("gui-icns-\(UUID().uuidString)", isDirectory: true)
let iconsetDir = tmpDir.appendingPathComponent("AppIcon.iconset", isDirectory: true)
try fm.createDirectory(at: iconsetDir, withIntermediateDirectories: true)
defer { try? fm.removeItem(at: tmpDir) }

let slots: [(name: String, px: Int)] = [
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

for slot in slots {
    let rep = renderIcon(size: slot.px)
    let data = rep.representation(using: .png, properties: [:])!
    try data.write(to: iconsetDir.appendingPathComponent(slot.name))
    if slot.px == 1024, let previewPng {
        try fm.createDirectory(at: previewPng.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: previewPng)
    }
}

try fm.createDirectory(at: outputIcns.deletingLastPathComponent(), withIntermediateDirectories: true)
let proc = Process()
proc.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
proc.arguments = ["-c", "icns", iconsetDir.path, "-o", outputIcns.path]
try proc.run()
proc.waitUntilExit()
guard proc.terminationStatus == 0 else {
    fputs("iconutil failed with status \(proc.terminationStatus)\n", stderr)
    exit(1)
}
print(">> generated \(outputIcns.path)")
