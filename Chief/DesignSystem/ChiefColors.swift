import SwiftUI

enum ChiefColors {
    static let paper       = Color(hex: 0xF4EFE6)
    static let card        = Color(hex: 0xFBF8F2)
    static let cardHi      = Color(hex: 0xFFFFFF)

    static let ink         = Color(hex: 0x1D1813)
    static let inkSoft     = Color(hex: 0x6F6657)
    static let inkFaint    = Color(hex: 0xA29883)

    static let line        = Color(hex: 0xE8E1D2)
    static let lineSoft    = Color(hex: 0xF0EBDF)

    static let accent      = Color(hex: 0x2E5D54)
    static let accentDeep  = Color(hex: 0x244B44)
    static let accentSoft  = Color(hex: 0xDCE7E2)

    static let signal      = Color(hex: 0xB25A2C)
    static let signalSoft  = Color(hex: 0xF3E2D4)

    static let backdrop    = Color(hex: 0x211D17)

    static let bodySerif   = Color(hex: 0x3A342B)
}

extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}
