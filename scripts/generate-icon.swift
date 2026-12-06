import AppKit
import Foundation

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: generate-icon.swift <output.iconset>\n", stderr)
    exit(1)
}

let iconsetPath = CommandLine.arguments[1]
let fm = FileManager.default
try? fm.removeItem(atPath: iconsetPath)
try fm.createDirectory(atPath: iconsetPath, withIntermediateDirectories: true)

func renderIcon(pixelSize: Int) -> Data? {
    let size = CGFloat(pixelSize)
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

    NSGraphicsContext.saveGraphicsState()
    guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
    NSGraphicsContext.current = ctx
    let cg = ctx.cgContext

    // Standard macOS Big Sur+ squircle inset (~9.8% margin around 1024 canvas -> 824x824 body)
    let inset = size * 0.098
    let rect = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
    let cornerRadius = rect.width * 0.225
    let path = NSBezierPath(roundedRect: rect, xRadius: cornerRadius, yRadius: cornerRadius)

    // Subtle drop shadow
    cg.saveGState()
    cg.setShadow(
        offset: CGSize(width: 0, height: -size * 0.018),
        blur: size * 0.035,
        color: NSColor.black.withAlphaComponent(0.35).cgColor
    )
    NSColor(calibratedRed: 0.07, green: 0.10, blue: 0.22, alpha: 1.0).setFill()
    path.fill()
    cg.restoreGState()

    // Deep PlayStation/DualShock cobalt-to-midnight gradient fill
    cg.saveGState()
    path.addClip()
    let colors = [
        NSColor(calibratedRed: 0.14, green: 0.38, blue: 0.96, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.07, green: 0.16, blue: 0.48, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.05, green: 0.08, blue: 0.20, alpha: 1.0).cgColor,
    ] as CFArray
    let locations: [CGFloat] = [0.0, 0.55, 1.0]
    if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: locations) {
        cg.drawLinearGradient(
            gradient,
            start: CGPoint(x: rect.midX, y: rect.maxY),
            end: CGPoint(x: rect.midX, y: rect.minY),
            options: []
        )
    }

    // Subtle DS4 lightbar glow along top inner edge
    let glowColors = [
        NSColor(calibratedRed: 0.35, green: 0.72, blue: 1.0, alpha: 0.50).cgColor,
        NSColor(calibratedRed: 0.35, green: 0.72, blue: 1.0, alpha: 0.0).cgColor,
    ] as CFArray
    if let glow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: glowColors, locations: [0.0, 1.0]) {
        cg.drawRadialGradient(
            glow,
            startCenter: CGPoint(x: rect.midX, y: rect.maxY - rect.height * 0.06),
            startRadius: 0,
            endCenter: CGPoint(x: rect.midX, y: rect.maxY - rect.height * 0.06),
            endRadius: rect.width * 0.55,
            options: []
        )
    }

    // Crisp inner glass rim border
    NSColor.white.withAlphaComponent(0.22).setStroke()
    path.lineWidth = max(size * 0.004, 1.0)
    path.stroke()
    cg.restoreGState()

    // Crisp white controller SF Symbol in center
    let symbolPointSize = rect.width * 0.52
    let config = NSImage.SymbolConfiguration(pointSize: symbolPointSize, weight: .semibold)
        .applying(.init(paletteColors: [.white]))
    if let symbol = NSImage(systemSymbolName: "gamecontroller.fill", accessibilityDescription: nil)?
        .withSymbolConfiguration(config) {
        let symSize = symbol.size
        let symRect = CGRect(
            x: rect.midX - symSize.width / 2,
            y: rect.midY - symSize.height / 2 - rect.height * 0.01,
            width: symSize.width,
            height: symSize.height
        )
        cg.saveGState()
        cg.setShadow(
            offset: CGSize(width: 0, height: -size * 0.012),
            blur: size * 0.025,
            color: NSColor.black.withAlphaComponent(0.35).cgColor
        )
        symbol.draw(in: symRect, from: .zero, operation: .sourceOver, fraction: 1.0)
        cg.restoreGState()
    }

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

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

for (filename, px) in specs {
    guard let data = renderIcon(pixelSize: px) else {
        fputs("Failed to render \(filename)\n", stderr)
        exit(1)
    }
    let outURL = URL(fileURLWithPath: iconsetPath).appendingPathComponent(filename)
    try data.write(to: outURL)
}
