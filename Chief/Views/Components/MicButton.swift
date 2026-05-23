import SwiftUI

struct MicButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: "mic.fill")
                    .font(.system(size: 16, weight: .semibold))
                Text(title)
                    .font(ChiefFont.sans(14.5, weight: .bold))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(ChiefColors.accent)
            )
        }
        .pressable(0.97)
    }
}

struct FAB: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "mic.fill")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 56, height: 56)
                .background(Circle().fill(ChiefColors.accent))
                .shadow(color: ChiefColors.accent.opacity(0.5), radius: 14, x: 0, y: 10)
        }
        .pressable(0.9)
    }
}

struct ChiefButton: View {
    enum Kind { case primary, secondary, ghost }
    let title: String
    var kind: Kind = .secondary
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(ChiefFont.sans(12.5, weight: .semibold))
                .foregroundStyle(foreground)
                .padding(.vertical, 11)
                .padding(.horizontal, 15)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(background)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(strokeColor, lineWidth: 1)
                )
        }
        .pressable()
    }

    private var foreground: Color {
        switch kind {
        case .primary: return .white
        case .secondary: return ChiefColors.ink
        case .ghost: return ChiefColors.inkSoft
        }
    }
    private var background: Color {
        switch kind {
        case .primary: return ChiefColors.accent
        case .secondary: return ChiefColors.paper
        case .ghost: return .clear
        }
    }
    private var strokeColor: Color {
        switch kind {
        case .primary: return ChiefColors.accent
        case .secondary: return ChiefColors.line
        case .ghost: return .clear
        }
    }
}
