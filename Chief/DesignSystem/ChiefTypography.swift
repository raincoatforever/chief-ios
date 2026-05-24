import SwiftUI

enum ChiefFont {
    static func serif(_ size: CGFloat, weight: Font.Weight = .regular, italic: Bool = false) -> Font {
        var font = Font.system(size: size, weight: weight, design: .serif)
        if italic { font = font.italic() }
        return font
    }

    static func sans(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        Font.system(size: size, weight: weight, design: .default)
    }

    static var greeting: Font { serif(27, weight: .regular) }
    static var screenTitle: Font { serif(25, weight: .regular) }
    static var narrative: Font { serif(17.5, weight: .regular) }
    static var decisionTitle: Font { serif(20, weight: .medium) }
    static var sheetTitle: Font { serif(20, weight: .medium) }
    static var clearHero: Font { serif(30, weight: .regular) }
    static var rowTitle: Font { sans(15, weight: .semibold) }
    static var rowSub: Font { sans(12.5) }
    static var label: Font { sans(9.5, weight: .heavy) }
    static var hSub: Font { sans(12, weight: .semibold) }
    static var pill: Font { sans(10.5, weight: .heavy) }
}

struct LabelStyleText: View {
    let text: String
    let dot: Color?

    var body: some View {
        HStack(spacing: 7) {
            if let dot {
                Circle().fill(dot).frame(width: 6, height: 6)
            }
            Text(text.uppercased())
                .font(ChiefFont.label)
                .tracking(2.0)
                .foregroundStyle(ChiefColors.inkFaint)
        }
    }
}
