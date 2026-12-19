import AppKit

let arguments = CommandLine.arguments
guard arguments.count == 3, let scale = Double(arguments[2]) else {
    print("Usage: swift make-dmg-background.swift <output.png> <scale>")
    exit(1)
}

let width = 600.0
let height = 400.0

guard let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: Int(width * scale), pixelsHigh: Int(height * scale),
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
) else { fatalError() }
rep.size = NSSize(width: width, height: height)

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

let canvas = NSRect(x: 0, y: 0, width: width, height: height)
NSColor.white.setFill()
canvas.fill()

struct SeededRandom {
    var state: UInt64
    mutating func next() -> Double {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Double(state >> 11) / Double(1 << 53)
    }
    mutating func range(_ low: Double, _ high: Double) -> Double {
        low + (high - low) * next()
    }
}

var random = SeededRandom(state: 20261219)
let graphite = NSColor(srgbRed: 0.22, green: 0.22, blue: 0.25, alpha: 1)

func quadratic(_ p0: NSPoint, _ c: NSPoint, _ p1: NSPoint, _ t: Double) -> NSPoint {
    let u = 1 - t
    return NSPoint(
        x: u * u * p0.x + 2 * u * t * c.x + t * t * p1.x,
        y: u * u * p0.y + 2 * u * t * c.y + t * t * p1.y
    )
}

func pencilStroke(_ points: [NSPoint], passes: Int = 3) {
    let count = Double(max(points.count - 1, 1))
    for pass in 0..<passes {
        let phase = random.range(0, .pi * 2)
        let cycles = random.range(0.4, 1.1)
        let amplitude = random.range(0.5, 1.2)
        let offsetX = random.range(-0.6, 0.6)
        let offsetY = random.range(-0.6, 0.6)
        let path = NSBezierPath()
        for (index, point) in points.enumerated() {
            let t = Double(index) / count
            let wobble = sin(t * .pi * 2 * cycles + phase) * amplitude
            let shifted = NSPoint(
                x: point.x + offsetX + random.range(-0.12, 0.12),
                y: point.y + offsetY + wobble + random.range(-0.12, 0.12)
            )
            index == 0 ? path.move(to: shifted) : path.line(to: shifted)
        }
        path.lineWidth = pass == 0 ? 2.4 : random.range(1.0, 1.7)
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        graphite.withAlphaComponent(pass == 0 ? 0.5 : random.range(0.2, 0.34)).setStroke()
        path.stroke()
    }

    for point in points where random.next() < 0.55 {
        let size = random.range(0.6, 1.4)
        graphite.withAlphaComponent(random.range(0.08, 0.25)).setFill()
        NSBezierPath(ovalIn: NSRect(
            x: point.x + random.range(-1.6, 1.6) - size / 2,
            y: point.y + random.range(-1.6, 1.6) - size / 2,
            width: size, height: size
        )).fill()
    }
}

let start = NSPoint(x: 232, y: 214)
let control = NSPoint(x: 300, y: 262)
let tip = NSPoint(x: 362, y: 216)

let curve = stride(from: 0.0, through: 1.0, by: 0.01).map { quadratic(start, control, tip, $0) }
pencilStroke(curve)

let before = quadratic(start, control, tip, 0.96)
let angle = atan2(tip.y - before.y, tip.x - before.x)
for side in [-1.0, 1.0] {
    let headAngle = angle + .pi + side * (.pi / 6.2)
    let length = random.range(20, 23)
    let end = NSPoint(x: tip.x + cos(headAngle) * length, y: tip.y + sin(headAngle) * length)
    let bend = NSPoint(
        x: (tip.x + end.x) / 2 + random.range(-1.5, 1.5),
        y: (tip.y + end.y) / 2 + random.range(-1.5, 1.5)
    )
    let head = stride(from: 0.0, through: 1.0, by: 0.1).map { quadratic(tip, bend, end, $0) }
    pencilStroke(head, passes: 3)
}

NSGraphicsContext.restoreGraphicsState()

guard let png = rep.representation(using: .png, properties: [:]) else { fatalError() }
try png.write(to: URL(fileURLWithPath: arguments[1]))
