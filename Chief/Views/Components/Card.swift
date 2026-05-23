import SwiftUI

struct CardModifier: ViewModifier {
    var highlighted: Bool = false
    var radius: CGFloat = 17
    var padding: CGFloat = 14

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, padding + 1)
            .padding(.vertical, padding)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(highlighted ? ChiefColors.cardHi : ChiefColors.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(ChiefColors.line, lineWidth: 1)
            )
            .shadow(color: highlighted ? Color.black.opacity(0.12) : .clear,
                    radius: 14, x: 0, y: 8)
    }
}

extension View {
    func chiefCard(highlighted: Bool = false, radius: CGFloat = 17, padding: CGFloat = 14) -> some View {
        modifier(CardModifier(highlighted: highlighted, radius: radius, padding: padding))
    }
}
