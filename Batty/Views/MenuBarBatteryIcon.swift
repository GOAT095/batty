import AppKit
import SwiftUI

enum MenuBarBatteryIcon {
    static func render(percentage: Int, flowState: PowerFlowState, showPercentage: Bool) -> NSImage {
        let clamped = min(100, max(0, percentage))
        let size = NSSize(width: 34, height: 18)

        let image = NSImage(size: size, flipped: false) { _ in
            let bodyRect = NSRect(x: 1.5, y: 2.0, width: 27.0, height: 14.0)
            let cornerRadius: CGFloat = 3.8

            let tintColor: NSColor = {
                switch flowState {
                case .holdingOnAC:
                    return .systemCyan
                case .charging, .topUpToFull:
                    return .systemGreen
                case .coolingHold:
                    return .systemOrange
                case .unlimitedOnAC:
                    return .systemMint
                case .onBattery:
                    return clamped <= 20 ? .systemRed : .labelColor
                }
            }()

            // 1. Subtle inner level fill clipped to inner capsule
            let innerRect = bodyRect.insetBy(dx: 1.6, dy: 1.6)
            let innerClip = NSBezierPath(roundedRect: innerRect, xRadius: 2.4, yRadius: 2.4)
            NSGraphicsContext.saveGraphicsState()
            innerClip.addClip()

            let fillFraction = CGFloat(clamped) / 100.0
            let fillRect = NSRect(
                x: innerRect.minX,
                y: innerRect.minY,
                width: innerRect.width * fillFraction,
                height: innerRect.height
            )
            let fillAlpha: CGFloat = (flowState == .onBattery && clamped > 20) ? 0.22 : 0.34
            tintColor.withAlphaComponent(fillAlpha).setFill()
            fillRect.fill()
            NSGraphicsContext.restoreGraphicsState()

            // 2. Outer battery border
            let outlinePath = NSBezierPath(roundedRect: bodyRect, xRadius: cornerRadius, yRadius: cornerRadius)
            outlinePath.lineWidth = 1.35
            let borderColor: NSColor = (flowState == .onBattery && clamped > 20)
                ? NSColor.labelColor.withAlphaComponent(0.85)
                : tintColor.withAlphaComponent(0.95)
            borderColor.setStroke()
            outlinePath.stroke()

            // 3. Positive terminal nub
            let nubRect = NSRect(x: bodyRect.maxX + 1.1, y: bodyRect.midY - 2.6, width: 2.0, height: 5.2)
            let nubPath = NSBezierPath(roundedRect: nubRect, xRadius: 1.0, yRadius: 1.0)
            borderColor.setFill()
            nubPath.fill()

            // 4. Percentage text or status glyph centered inside battery
            if showPercentage {
                let text = "\(clamped)"
                let fontSize: CGFloat = clamped == 100 ? 8.5 : 9.5
                let baseFont = NSFont.monospacedDigitSystemFont(ofSize: fontSize, weight: .bold)
                let roundedFont: NSFont
                if let desc = baseFont.fontDescriptor.withDesign(.rounded) {
                    roundedFont = NSFont(descriptor: desc, size: fontSize) ?? baseFont
                } else {
                    roundedFont = baseFont
                }

                let attrs: [NSAttributedString.Key: Any] = [
                    .font: roundedFont,
                    .foregroundColor: NSColor.labelColor
                ]
                let attrStr = NSAttributedString(string: text, attributes: attrs)
                let textSize = attrStr.size()
                let textOrigin = NSPoint(
                    x: bodyRect.midX - textSize.width / 2.0,
                    y: bodyRect.midY - textSize.height / 2.0 + 0.3
                )
                attrStr.draw(at: textOrigin)
            } else {
                let symbolName: String
                switch flowState {
                case .holdingOnAC: symbolName = "powerplug.fill"
                case .charging, .topUpToFull, .unlimitedOnAC: symbolName = "bolt.fill"
                case .coolingHold: symbolName = "thermometer.high"
                case .onBattery: symbolName = "minus"
                }
                if let sym = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil) {
                    let config = NSImage.SymbolConfiguration(pointSize: 8.5, weight: .bold)
                    let configured = sym.withSymbolConfiguration(config) ?? sym
                    let symSize = configured.size
                    let dest = NSRect(
                        x: bodyRect.midX - symSize.width / 2.0,
                        y: bodyRect.midY - symSize.height / 2.0,
                        width: symSize.width,
                        height: symSize.height
                    )
                    configured.draw(in: dest, from: .zero, operation: .sourceOver, fraction: 0.9)
                }
            }

            return true
        }

        image.isTemplate = false
        return image
    }
}
