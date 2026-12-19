import AppKit

let outputPath = CommandLine.arguments.dropFirst().first ?? "AppIcon-1024.png"
let size = 1024

guard let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
) else { fatalError("Nie udało się utworzyć bitmapy") }
rep.size = NSSize(width: size, height: size)

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
NSGraphicsContext.current?.imageInterpolation = .high

let ink = NSColor(white: 0.07, alpha: 1)

let body = NSRect(x: 100, y: 100, width: 824, height: 824)
let squircle = NSBezierPath(roundedRect: body, xRadius: 185, yRadius: 185)

NSGraphicsContext.saveGraphicsState()
let shadow = NSShadow()
shadow.shadowColor = NSColor(white: 0, alpha: 0.28)
shadow.shadowBlurRadius = 28
shadow.shadowOffset = NSSize(width: 0, height: -12)
shadow.set()
NSColor.white.setFill()
squircle.fill()
NSGraphicsContext.restoreGraphicsState()

NSGradient(starting: NSColor(white: 1.0, alpha: 1), ending: NSColor(white: 0.90, alpha: 1))?
    .draw(in: squircle, angle: -90)

NSColor(white: 0, alpha: 0.10).setStroke()
let rim = NSBezierPath(roundedRect: body.insetBy(dx: 1.5, dy: 1.5), xRadius: 184, yRadius: 184)
rim.lineWidth = 3
rim.stroke()

let line: CGFloat = 42
ink.setStroke()
ink.setFill()

let caseRect = NSRect(x: 262, y: 270, width: 500, height: 196)
let routerCase = NSBezierPath(roundedRect: caseRect, xRadius: 64, yRadius: 64)
routerCase.lineWidth = line
routerCase.stroke()

for x in [432.0, 512.0, 592.0] {
    let d: CGFloat = 40
    NSBezierPath(ovalIn: NSRect(x: x - d / 2, y: caseRect.midY - d / 2, width: d, height: d)).fill()
}

let center = NSPoint(x: 512, y: 560)
let dot: CGFloat = 50
NSBezierPath(ovalIn: NSRect(x: center.x - dot / 2, y: center.y - dot / 2, width: dot, height: dot)).fill()

for radius in [110.0, 205.0] {
    let arc = NSBezierPath()
    arc.appendArc(withCenter: center, radius: radius, startAngle: 45, endAngle: 135)
    arc.lineWidth = line
    arc.lineCapStyle = .round
    arc.stroke()
}

NSGraphicsContext.restoreGraphicsState()

guard let png = rep.representation(using: .png, properties: [:]) else { fatalError("Brak PNG") }
try png.write(to: URL(fileURLWithPath: outputPath))
print("Zapisano \(outputPath)")
