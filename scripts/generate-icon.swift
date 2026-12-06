import AppKit
import Foundation

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: generate-icon.swift <output.iconset> [preview-icon.png]\n", stderr)
    exit(1)
}

let iconsetPath = CommandLine.arguments[1]
let previewPNGPath: String? = CommandLine.arguments.count >= 3 ? CommandLine.arguments[2] : nil

let scriptDir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
let rootDir = scriptDir.deletingLastPathComponent()
let foregroundURL = rootDir.appendingPathComponent("assets/logo-foreground.png")

guard
    let fgImage = NSImage(contentsOf: foregroundURL),
    let fgCGImage = fgImage.cgImage(forProposedRect: nil, context: nil, hints: nil)
else {
    fputs("Failed to load foreground layer at \(foregroundURL.path)\n", stderr)
    exit(1)
}

let fm = FileManager.default
try? fm.removeItem(atPath: iconsetPath)
try fm.createDirectory(atPath: iconsetPath, withIntermediateDirectories: true)

struct SplitMix64 {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    mutating func unit() -> Double {
        Double(next() >> 11) * (1.0 / 9007199254740992.0)
    }
}

func applyDarkFilmGrain(rep: NSBitmapImageRep, seed: UInt64, strength: Double) {
    guard let data = rep.bitmapData else { return }
    let w = rep.pixelsWide
    let h = rep.pixelsHigh
    let bpr = rep.bytesPerRow

    let gw = 320
    var coarse = [Double](repeating: 0, count: gw * gw)
    var rng = SplitMix64(state: seed)
    for i in 0..<(gw * gw) {
        coarse[i] = (rng.unit() + rng.unit() - 1.0)
    }

    for y in 0..<h {
        let row = data.advanced(by: y * bpr)
        let gy = Double(y) * Double(gw) / Double(h)
        let gy0 = Int(gy) % gw
        let gy1 = (gy0 + 1) % gw
        let fy = gy - floor(gy)

        for x in 0..<w {
            let px = row.advanced(by: x * 4)
            let a = px[3]
            if a == 0 { continue }

            let gx = Double(x) * Double(gw) / Double(w)
            let gx0 = Int(gx) % gw
            let gx1 = (gx0 + 1) % gw
            let fx = gx - floor(gx)

            let c00 = coarse[gy0 * gw + gx0]
            let c10 = coarse[gy0 * gw + gx1]
            let c01 = coarse[gy1 * gw + gx0]
            let c11 = coarse[gy1 * gw + gx1]
            let cInterp = (c00 * (1 - fx) + c10 * fx) * (1 - fy) + (c01 * (1 - fx) + c11 * fx) * fy

            let fine = (rng.unit() + rng.unit() - 1.0)
            let n = 0.68 * fine + 0.32 * cInterp

            let r0 = Double(px[0])
            let g0 = Double(px[1])
            let b0 = Double(px[2])
            let lum = (r0 + g0 + b0) / (3.0 * 255.0)
            let amp = strength * (0.28 + 1.15 * sqrt(max(0.005, lum)))
            let delta = n * amp

            let af = Double(a) / 255.0
            let maxVal = 255.0 * af
            px[0] = UInt8(max(0.0, min(maxVal, r0 + delta * af)))
            px[1] = UInt8(max(0.0, min(maxVal, g0 + delta * af)))
            px[2] = UInt8(max(0.0, min(maxVal, b0 + delta * af)))
        }
    }
}

func srgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
    NSColor(srgbRed: r / 255.0, green: g / 255.0, blue: b / 255.0, alpha: a).cgColor
}

let srgbSpace = CGColorSpace(name: CGColorSpace.sRGB)!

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
        colorSpaceName: .calibratedRGB,
        bitmapFormat: [],
        bytesPerRow: pixelSize * 4,
        bitsPerPixel: 32
    ) else { return nil }

    NSGraphicsContext.saveGraphicsState()
    guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
    NSGraphicsContext.current = ctx
    let cg = ctx.cgContext
    cg.interpolationQuality = .high

    // Standard macOS squircle inset (~9.8% margin around 1024 canvas -> 824x824 body)
    let inset = size * 0.09765625
    let rect = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
    let cornerRadius = rect.width * 0.225
    let path = NSBezierPath(roundedRect: rect, xRadius: cornerRadius, yRadius: cornerRadius)

    // Subtle macOS icon drop shadow
    cg.saveGState()
    cg.setShadow(
        offset: CGSize(width: 0, height: -size * 0.018),
        blur: size * 0.034,
        color: srgb(0, 0, 0, 0.52)
    )
    cg.setFillColor(srgb(2, 3, 5, 1.0))
    path.fill()
    cg.restoreGState()

    // Abyssal black (#020305) with DualShock top midnight-cobalt lightbar glow
    cg.saveGState()
    path.addClip()

    cg.setFillColor(srgb(2, 3, 5))
    cg.fill(rect)

    if let lightbarGlow = CGGradient(
        colorsSpace: srgbSpace,
        colors: [srgb(38, 86, 178, 0.62), srgb(14, 30, 68, 0.28), srgb(2, 3, 5, 0.0)] as CFArray,
        locations: [0.0, 0.38, 1.0]
    ) {
        cg.drawRadialGradient(
            lightbarGlow,
            startCenter: CGPoint(x: rect.midX, y: rect.maxY + rect.height * 0.02),
            startRadius: 0,
            endCenter: CGPoint(x: rect.midX, y: rect.maxY - rect.height * 0.04),
            endRadius: rect.width * 0.68,
            options: []
        )
    }

    cg.restoreGState()

    // Luminance-scaled dark film grain on background (skipped for 16px tiny icon)
    if pixelSize >= 32 {
        applyDarkFilmGrain(rep: rep, seed: 0xD54_2026_99, strength: pixelSize >= 128 ? 11.5 : 7.0)
    }

    // Foreground holographic controller sticker (no squircle border)
    cg.saveGState()
    path.addClip()

    let aspect = CGFloat(fgCGImage.height) / CGFloat(fgCGImage.width)
    let fgWidth = rect.width * 0.78
    let fgHeight = fgWidth * aspect
    let fgRect = CGRect(
        x: rect.midX - fgWidth * 0.5,
        y: rect.midY - fgHeight * 0.5 - rect.height * 0.008,
        width: fgWidth,
        height: fgHeight
    )

    cg.saveGState()
    cg.setShadow(
        offset: CGSize(width: 0, height: -size * 0.016),
        blur: size * 0.032,
        color: srgb(0, 0, 0, 0.85)
    )
    cg.draw(fgCGImage, in: fgRect)
    cg.restoreGState()

    cg.restoreGState()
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

if let previewPNGPath {
    guard let previewData = renderIcon(pixelSize: 512) else {
        fputs("Failed to render preview PNG\n", stderr)
        exit(1)
    }
    try previewData.write(to: URL(fileURLWithPath: previewPNGPath))
}
