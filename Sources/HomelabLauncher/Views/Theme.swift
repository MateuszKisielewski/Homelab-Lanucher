import AppKit
import SwiftUI

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }

    static func adaptive(light: NSColor, dark: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
        })
    }
}

extension NSColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }
}

enum Theme {
    static let windowBackground = Color.adaptive(light: NSColor(hex: 0xF4F4F6), dark: NSColor(hex: 0x1C1C1C))
    static let tile = Color.adaptive(light: NSColor(hex: 0xFFFFFF), dark: NSColor(hex: 0x1F1F1F))
    static let tileHover = Color.adaptive(light: NSColor(hex: 0xFAFAFB), dark: NSColor(hex: 0x262626))
    static let tileBorder = Color.adaptive(light: NSColor(white: 0, alpha: 0.09), dark: NSColor(white: 1, alpha: 0.10))
    static let tileBorderHover = Color.adaptive(light: NSColor(white: 0, alpha: 0.16), dark: NSColor(white: 1, alpha: 0.18))
    static let tabSelected = Color.adaptive(light: NSColor(hex: 0xFFFFFF), dark: NSColor(hex: 0x333333))
    static let field = Color.adaptive(light: NSColor(hex: 0xE8E8EB), dark: NSColor(hex: 0x2A2A2A))
    static let filterSelectedBackground = Color.adaptive(light: NSColor(hex: 0xE1ECFC), dark: NSColor(hex: 0x1E2A3D))
    static let filterSelectedText = Color.adaptive(light: NSColor(hex: 0x2466C8), dark: NSColor(hex: 0x6FA3EF))

    static let online = Color(hex: 0x6AA136)
    static let offline = Color(hex: 0xD9534F)
    static let unknown = Color.secondary.opacity(0.5)

    static func color(for status: ServiceStatus) -> Color {
        switch status {
        case .online: online
        case .offline: offline
        case .unknown: unknown
        }
    }
}
