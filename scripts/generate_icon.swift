#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

let outputIcnsPath = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "Batty/Resources/AppIcon.icns"

func renderIcon(pixelSize: Int) -> Data? {
    let s = CGFloat(pixelSize)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return nil }

    rep.size = NSSize(width: s, height: s)
    NSGraphicsContext.saveGraphicsState()
    guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
    NSGraphicsContext.current = ctx
    let cg = ctx.cgContext

    // macOS app icon squircle inset (~9.7% margin on 1024px canvas)
    let margin = s * 0.097
    let cardRect = CGRect(x: margin, y: margin, width: s - 2 * margin, height: s - 2 * margin)
    let corner = cardRect.width * 0.225
    let cardPath = CGPath(roundedRect: cardRect, cornerWidth: corner, cornerHeight: corner, transform: nil)

    // Drop shadow for icon card
    cg.saveGState()
    cg.setShadow(offset: CGSize(width: 0, height: -s * 0.015), blur: s * 0.035, color: NSColor.black.withAlphaComponent(0.35).cgColor)
    cg.addPath(cardPath)
    cg.setFillColor(NSColor(calibratedRed: 0.05, green: 0.09, blue: 0.16, alpha: 1.0).cgColor)
    cg.fillPath()
    cg.restoreGState()

    // Clip to squircle
    cg.saveGState()
    cg.addPath(cardPath)
    cg.clip()

    // Deep slate-navy background gradient
    let cs = CGColorSpaceCreateDeviceRGB()
    let bgColors = [
        NSColor(calibratedRed: 0.04, green: 0.08, blue: 0.15, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.08, green: 0.15, blue: 0.26, alpha: 1.0).cgColor
    ] as CFArray
    if let grad = CGGradient(colorsSpace: cs, colors: bgColors, locations: [0.0, 1.0]) {
        cg.drawLinearGradient(grad, start: CGPoint(x: 0, y: 0), end: CGPoint(x: s, y: s), options: [])
    }

    // Subtle radial cyan glow in center
    let glowColors = [
        NSColor(calibratedRed: 0.0, green: 0.78, blue: 0.95, alpha: 0.24).cgColor,
        NSColor(calibratedRed: 0.0, green: 0.78, blue: 0.95, alpha: 0.0).cgColor
    ] as CFArray
    if let glow = CGGradient(colorsSpace: cs, colors: glowColors, locations: [0.0, 1.0]) {
        cg.drawRadialGradient(
            glow,
            startCenter: CGPoint(x: s * 0.5, y: s * 0.5),
            startRadius: 0,
            endCenter: CGPoint(x: s * 0.5, y: s * 0.5),
            endRadius: cardRect.width * 0.55,
            options: []
        )
    }

    // Inner glass border
    cg.addPath(cardPath)
    cg.setStrokeColor(NSColor.white.withAlphaComponent(0.16).cgColor)
    cg.setLineWidth(max(1.0, s * 0.012))
    cg.strokePath()

    // Circular charge-limit ring track
    let center = CGPoint(x: s * 0.5, y: s * 0.5)
    let ringRadius = cardRect.width * 0.31
    let ringWidth = max(2.0, s * 0.068)

    cg.setLineWidth(ringWidth)
    cg.setLineCap(.round)
    cg.setStrokeColor(NSColor.white.withAlphaComponent(0.10).cgColor)
    cg.addArc(center: center, radius: ringRadius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
    cg.strokePath()

    // Active 80% cyan-to-mint arc (from top clockwise to ~80%)
    let startA = CGFloat.pi / 2.0
    let endA = startA - (CGFloat.pi * 2.0 * 0.80)
    let arcPath = CGMutablePath()
    arcPath.addArc(center: center, radius: ringRadius, startAngle: startA, endAngle: endA, clockwise: true)
    let strokedArc = arcPath.copy(strokingWithWidth: ringWidth, lineCap: .round, lineJoin: .round, miterLimit: 10)

    cg.saveGState()
    cg.addPath(strokedArc)
    cg.clip()
    let arcColors = [
        NSColor(calibratedRed: 0.08, green: 0.86, blue: 0.96, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.16, green: 0.92, blue: 0.65, alpha: 1.0).cgColor
    ] as CFArray
    if let arcGrad = CGGradient(colorsSpace: cs, colors: arcColors, locations: [0.0, 1.0]) {
        cg.drawLinearGradient(
            arcGrad,
            start: CGPoint(x: center.x - ringRadius, y: center.y + ringRadius),
            end: CGPoint(x: center.x + ringRadius, y: center.y - ringRadius),
            options: []
        )
    }
    cg.restoreGState()

    // White target dot on the ring at 80%
    let dotCenter = CGPoint(
        x: center.x + cos(endA) * ringRadius,
        y: center.y + sin(endA) * ringRadius
    )
    let dotR = ringWidth * 0.52
    cg.setFillColor(NSColor.white.cgColor)
    cg.fillEllipse(in: CGRect(x: dotCenter.x - dotR, y: dotCenter.y - dotR, width: dotR * 2, height: dotR * 2))

    // Center crisp lightning bolt
    let bolt = CGMutablePath()
    let bw = cardRect.width * 0.19
    let bh = cardRect.height * 0.30
    bolt.move(to: CGPoint(x: center.x + bw * 0.15, y: center.y + bh * 0.52))
    bolt.addLine(to: CGPoint(x: center.x - bw * 0.45, y: center.y - bh * 0.04))
    bolt.addLine(to: CGPoint(x: center.x + bw * 0.02, y: center.y - bh * 0.04))
    bolt.addLine(to: CGPoint(x: center.x - bw * 0.15, y: center.y - bh * 0.52))
    bolt.addLine(to: CGPoint(x: center.x + bw * 0.45, y: center.y + bh * 0.04))
    bolt.addLine(to: CGPoint(x: center.x - bw * 0.02, y: center.y + bh * 0.04))
    bolt.closeSubpath()

    cg.saveGState()
    cg.setShadow(offset: .zero, blur: s * 0.03, color: NSColor(calibratedRed: 0.1, green: 0.9, blue: 0.95, alpha: 0.65).cgColor)
    cg.addPath(bolt)
    cg.setFillColor(NSColor.white.cgColor)
    cg.fillPath()
    cg.restoreGState()

    cg.restoreGState()
    NSGraphicsContext.restoreGraphicsState()

    return rep.representation(using: .png, properties: [:])
}

func appendUInt32BE(_ data: inout Data, _ value: UInt32) {
    var be = value.bigEndian
    withUnsafeBytes(of: &be) { data.append(contentsOf: $0) }
}

let chunks: [(String, Int)] = [
    ("icp4", 16),
    ("icp5", 32),
    ("icp6", 64),
    ("ic07", 128),
    ("ic08", 256),
    ("ic09", 512),
    ("ic10", 1024),
    ("ic11", 32),
    ("ic12", 64),
    ("ic13", 256),
    ("ic14", 512)
]

var body = Data()
for (tag, px) in chunks {
    if let png = renderIcon(pixelSize: px) {
        body.append(contentsOf: tag.utf8)
        appendUInt32BE(&body, UInt32(8 + png.count))
        body.append(png)
    }
}

var icns = Data()
icns.append(contentsOf: "icns".utf8)
appendUInt32BE(&icns, UInt32(8 + body.count))
icns.append(body)

let outURL = URL(fileURLWithPath: outputIcnsPath)
try FileManager.default.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)
try icns.write(to: outURL)
print("Generated \(outputIcnsPath) (\(icns.count) bytes)")
