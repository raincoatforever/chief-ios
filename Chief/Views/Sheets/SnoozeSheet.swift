import SwiftUI

struct SnoozeSheet: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    let obligation: Obligation

    private let options = [
        "When Lena replies",
        "When I’m at my desk",
        "Tomorrow morning",
        "In 3 days",
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Capsule().fill(ChiefColors.line).frame(width: 38, height: 5)
                .frame(maxWidth: .infinity).padding(.top, 6).padding(.bottom, 16)

            Text("Surface this again…")
                .font(ChiefFont.sheetTitle)
                .foregroundStyle(ChiefColors.ink)
                .padding(.bottom, 5)
            Text("Conditional, not just a timer.")
                .font(ChiefFont.sans(12.5))
                .foregroundStyle(ChiefColors.inkSoft)
                .padding(.bottom, 6)

            VStack(spacing: 0) {
                ForEach(Array(options.enumerated()), id: \.offset) { idx, opt in
                    Button {
                        state.showToast("Snoozed · \(opt.lowercased())")
                        dismiss()
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "clock")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(ChiefColors.accent)
                                .frame(width: 34, height: 34)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(ChiefColors.cardHi)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .strokeBorder(ChiefColors.line, lineWidth: 1)
                                )
                            Text(opt)
                                .font(ChiefFont.sans(13.5, weight: .semibold))
                                .foregroundStyle(ChiefColors.ink)
                            Spacer()
                        }
                        .padding(.vertical, 13)
                    }
                    .buttonStyle(.plain)
                    .overlay(alignment: .bottom) {
                        if idx != options.count - 1 {
                            Rectangle().fill(ChiefColors.lineSoft).frame(height: 1)
                        }
                    }
                }
            }
            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 26)
    }
}
