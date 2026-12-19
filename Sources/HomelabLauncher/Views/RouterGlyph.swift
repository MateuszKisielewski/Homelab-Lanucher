import AppKit

enum RouterGlyph {
    static let menuBarImage: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.setStroke()
            NSColor.black.setFill()
            let line: CGFloat = 1.5

            let caseRect = NSRect(x: 1.75, y: 1.5, width: 14.5, height: 5.7)
            let routerCase = NSBezierPath(roundedRect: caseRect, xRadius: 1.9, yRadius: 1.9)
            routerCase.lineWidth = line
            routerCase.stroke()

            for x in [6.6, 9.0, 11.4] {
                let d: CGFloat = 1.5
                NSBezierPath(ovalIn: NSRect(x: x - d / 2, y: caseRect.midY - d / 2, width: d, height: d)).fill()
            }

            let center = NSPoint(x: 9, y: 9.3)
            let dot: CGFloat = 1.9
            NSBezierPath(ovalIn: NSRect(x: center.x - dot / 2, y: center.y - dot / 2, width: dot, height: dot)).fill()

            for radius in [3.2, 6.0] {
                let arc = NSBezierPath()
                arc.appendArc(withCenter: center, radius: radius, startAngle: 45, endAngle: 135)
                arc.lineWidth = line
                arc.lineCapStyle = .round
                arc.stroke()
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Homelab"
        return image
    }()
}
