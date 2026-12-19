import SwiftUI

enum ServiceColor: String, Codable, CaseIterable, Identifiable, Sendable {
    case rust, red, orange, amber, green, teal, blue, indigo, purple, pink, gray

    var id: String { rawValue }

    var tint: Color {
        switch self {
        case .rust:   Color(hex: 0x9C4221)
        case .red:    Color(hex: 0xA83232)
        case .orange: Color(hex: 0xC2570C)
        case .amber:  Color(hex: 0x8A5A14)
        case .green:  Color(hex: 0x2F6B4F)
        case .teal:   Color(hex: 0x1D6F7A)
        case .blue:   Color(hex: 0x2B5FA8)
        case .indigo: Color(hex: 0x4B45B5)
        case .purple: Color(hex: 0x7A3FA8)
        case .pink:   Color(hex: 0xB0306A)
        case .gray:   Color(hex: 0x3A3A3A)
        }
    }

    var background: Color {
        switch self {
        case .rust:   Color(hex: 0xFBEEE8)
        case .red:    Color(hex: 0xFBEAEA)
        case .orange: Color(hex: 0xFDEEDF)
        case .amber:  Color(hex: 0xFAF0DC)
        case .green:  Color(hex: 0xE3F5EE)
        case .teal:   Color(hex: 0xE0F3F5)
        case .blue:   Color(hex: 0xE8F0FB)
        case .indigo: Color(hex: 0xECEBFB)
        case .purple: Color(hex: 0xF3E9FB)
        case .pink:   Color(hex: 0xFBE8F1)
        case .gray:   Color(hex: 0xEFEFEF)
        }
    }

    var label: String {
        switch self {
        case .rust:   "Rdzawy"
        case .red:    "Czerwony"
        case .orange: "Pomarańczowy"
        case .amber:  "Bursztynowy"
        case .green:  "Zielony"
        case .teal:   "Morski"
        case .blue:   "Niebieski"
        case .indigo: "Indygo"
        case .purple: "Fioletowy"
        case .pink:   "Różowy"
        case .gray:   "Szary"
        }
    }
}
