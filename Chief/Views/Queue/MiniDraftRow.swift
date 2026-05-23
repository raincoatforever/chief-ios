import SwiftUI

struct MiniDraftRow: View {
    @Environment(AppState.self) private var state
    let obligation: Obligation

    var body: some View {
        Button {
            state.activeSheet = .reviewDraft(obligation)
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(obligation.title)
                        .font(ChiefFont.sans(13.5, weight: .semibold))
                        .foregroundStyle(ChiefColors.ink)
                    Text(obligation.summary)
                        .font(ChiefFont.sans(11.5))
                        .foregroundStyle(ChiefColors.inkFaint)
                }
                Spacer()
                Text("Review ›")
                    .font(ChiefFont.pill)
                    .foregroundStyle(ChiefColors.accent)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(ChiefColors.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(ChiefColors.line, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .pressable(0.98)
        .contextMenu {
            Button {
                state.activeSheet = .reviewDraft(obligation)
            } label: { Label("Review draft", systemImage: "pencil.line") }
            Button {
                state.activeSheet = .snooze(obligation)
            } label: { Label("Snooze", systemImage: "clock") }
            Button(role: .destructive) {
                state.dismissObligation(obligation.id)
            } label: { Label("Dismiss", systemImage: "xmark.circle") }
        }
    }
}
