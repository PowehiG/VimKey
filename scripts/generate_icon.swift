import AppKit
import Foundation

guard CommandLine.arguments.count > 1 else {
    fputs("Usage: generate_icon <output.iconset>\n", stderr)
    exit(1)
}

let outputDir = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)

func renderIcon(pixelSize: Int, scale: Int) -> Data? {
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
    rep.size = NSSize(width: CGFloat(pixelSize), height: CGFloat(pixelSize))

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    let rect = NSRect(x: 0, y: 0, width: size, height: size)
    let inset = size * 0.08
    let iconRect = rect.insetBy(dx: inset, dy: inset)
    let cornerRadius = iconRect.width * 0.225

    // Apple squircle background
    let bgPath = NSBezierPath(roundedRect: iconRect, xRadius: cornerRadius, yRadius: cornerRadius)
    let bgGradient = NSGradient(colors: [
        NSColor(calibratedRed: 0.14, green: 0.16, blue: 0.22, alpha: 1.0),
        NSColor(calibratedRed: 0.06, green: 0.07, blue: 0.10, alpha: 1.0)
    ])
    bgGradient?.draw(in: bgPath, angle: -65)

    // Subtle Apple blue top-right glow
    NSGraphicsContext.current?.saveGraphicsState()
    bgPath.addClip()
    let glowCenter = NSPoint(x: iconRect.maxX - iconRect.width * 0.22, y: iconRect.maxY - iconRect.height * 0.22)
    let glow = NSGradient(
        starting: NSColor(calibratedRed: 0.04, green: 0.52, blue: 1.0, alpha: 0.45),
        ending: NSColor(calibratedRed: 0.04, green: 0.52, blue: 1.0, alpha: 0.0)
    )
    glow?.draw(fromCenter: glowCenter, radius: 0, toCenter: glowCenter, radius: iconRect.width * 0.72, options: [])
    NSGraphicsContext.current?.restoreGraphicsState()

    // Crisp glass rim
    NSColor.white.withAlphaComponent(0.22).setStroke()
    bgPath.lineWidth = max(1, size * 0.012)
    bgPath.stroke()

    // Sculpted Keycap Card inside
    let keyRect = NSRect(
        x: iconRect.midX - iconRect.width * 0.32,
        y: iconRect.midY - iconRect.height * 0.28,
        width: iconRect.width * 0.64,
        height: iconRect.height * 0.58
    )
    let keyRadius = keyRect.width * 0.22
    let keyPath = NSBezierPath(roundedRect: keyRect, xRadius: keyRadius, yRadius: keyRadius)

    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(0.55)
    shadow.shadowOffset = NSSize(width: 0, height: -size * 0.025)
    shadow.shadowBlurRadius = size * 0.04
    shadow.set()

    let keyGrad = NSGradient(colors: [
        NSColor(calibratedRed: 0.27, green: 0.30, blue: 0.38, alpha: 0.96),
        NSColor(calibratedRed: 0.17, green: 0.19, blue: 0.25, alpha: 0.98)
    ])
    keyGrad?.draw(in: keyPath, angle: -90)

    NSShadow().set()
    NSColor.white.withAlphaComponent(0.28).setStroke()
    keyPath.lineWidth = max(1, size * 0.012)
    keyPath.stroke()

    // Accent pill at bottom of keycap
    let pillW = keyRect.width * 0.34
    let pillH = max(2, keyRect.height * 0.085)
    let pillRect = NSRect(
        x: keyRect.midX - pillW / 2,
        y: keyRect.minY + keyRect.height * 0.14,
        width: pillW,
        height: pillH
    )
    let pillPath = NSBezierPath(roundedRect: pillRect, xRadius: pillH / 2, yRadius: pillH / 2)
    NSColor(calibratedRed: 0.19, green: 0.82, blue: 0.45, alpha: 0.95).setFill()
    pillPath.fill()

    // Bold "V" monogram
    let fontSize = keyRect.height * 0.52
    let font = NSFont.systemFont(ofSize: fontSize, weight: .bold)
    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: NSColor.white.withAlphaComponent(0.95)
    ]
    let str = NSAttributedString(string: "V", attributes: attrs)
    let strSize = str.size()
    let strPoint = NSPoint(
        x: keyRect.midX - strSize.width / 2,
        y: keyRect.midY - strSize.height / 2 + keyRect.height * 0.08
    )
    str.draw(at: strPoint)

    NSGraphicsContext.restoreGraphicsState()
    rep.size = NSSize(width: CGFloat(pixelSize / scale), height: CGFloat(pixelSize / scale))
    return rep.representation(using: .png, properties: [:])
}

let specs: [(String, Int, Int)] = [
    ("icon_16x16.png", 16, 1),
    ("icon_16x16@2x.png", 32, 2),
    ("icon_32x32.png", 32, 1),
    ("icon_32x32@2x.png", 64, 2),
    ("icon_128x128.png", 128, 1),
    ("icon_128x128@2x.png", 256, 2),
    ("icon_256x256.png", 256, 1),
    ("icon_256x256@2x.png", 512, 2),
    ("icon_512x512.png", 512, 1),
    ("icon_512x512@2x.png", 1024, 2)
]

for (filename, px, scale) in specs {
    guard let png = renderIcon(pixelSize: px, scale: scale) else {
        fputs("Failed to render \(filename)\n", stderr)
        exit(1)
    }
    try png.write(to: outputDir.appendingPathComponent(filename))
}
