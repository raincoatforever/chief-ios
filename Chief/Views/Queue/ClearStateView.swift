import SwiftUI

struct ClearStateView: View {
    @State private var lineIndex = 0
    @State private var pulse = false
    @State private var rotateOpacity: Double = 1

    private let lines = [
        "Go do the real work.",
        "I’ll surface anything urgent.",
        "Nothing’s on fire.",
        "Inbox handled — breathe.",
        "Your morning is yours.",
    ]

    var body: some View {
        VStack(spacing: 0) {
            sun
                .padding(.bottom, 24)
            Text("You’re clear.")
                .font(ChiefFont.clearHero)
                .tracking(-0.5)
                .foregroundStyle(ChiefColors.ink)
                .padding(.bottom, 10)
            Text(lines[lineIndex])
                .font(ChiefFont.serif(16, italic: true))
                .foregroundStyle(ChiefColors.inkSoft)
                .opacity(rotateOpacity)
                .frame(height: 24)

            HStack(spacing: 7) {
                Circle().fill(ChiefColors.accent).frame(width: 6, height: 6)
                Text("Chief is watching the inbox")
                    .font(ChiefFont.sans(11.5))
                    .tracking(0.4)
                    .foregroundStyle(ChiefColors.inkFaint)
            }
            .padding(.top, 26)
        }
        .padding(.horizontal, 30)
        .task {
            // breathing
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) {
                pulse = true
            }
            // rotating copy
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 3_600_000_000)
                await MainActor.run {
                    withAnimation(.easeOut(duration: 0.45)) { rotateOpacity = 0 }
                }
                try? await Task.sleep(nanoseconds: 450_000_000)
                await MainActor.run {
                    lineIndex = (lineIndex + 1) % lines.count
                    withAnimation(.easeIn(duration: 0.45)) { rotateOpacity = 1 }
                }
            }
        }
    }

    private var sun: some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [Color(hex: 0xF0C98A), Color(hex: 0xC8741E)],
                    center: UnitPoint(x: 0.38, y: 0.35),
                    startRadius: 4,
                    endRadius: 40
                )
            )
            .frame(width: 62, height: 62)
            .scaleEffect(pulse ? 1.05 : 1)
            .shadow(color: Color(hex: 0xC8741E).opacity(pulse ? 0 : 0.4),
                    radius: pulse ? 22 : 0)
    }
}
