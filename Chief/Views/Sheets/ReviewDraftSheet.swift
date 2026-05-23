import SwiftUI

struct ReviewDraftSheet: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    let obligation: Obligation
    @State private var draftBody: String

    init(obligation: Obligation) {
        self.obligation = obligation
        _draftBody = State(initialValue: obligation.draft?.body ?? "")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Capsule().fill(ChiefColors.line).frame(width: 38, height: 5)
                .frame(maxWidth: .infinity).padding(.top, 6).padding(.bottom, 16)

            Text("\(obligation.title) — review draft")
                .font(ChiefFont.sheetTitle)
                .foregroundStyle(ChiefColors.ink)
                .padding(.bottom, 5)
            Text("In your voice. Edit anything, then save to your Gmail Drafts.")
                .font(ChiefFont.sans(12.5))
                .foregroundStyle(ChiefColors.inkSoft)
                .padding(.bottom, 14)

            TextEditor(text: $draftBody)
                .font(ChiefFont.serif(14))
                .scrollContentBackground(.hidden)
                .padding(10)
                .frame(minHeight: 160)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(ChiefColors.cardHi)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(ChiefColors.line, lineWidth: 1)
                )
                .padding(.bottom, 14)

            HStack(spacing: 8) {
                ChiefButton(title: "Save draft", kind: .primary) {
                    state.sendDraftedObligation(obligation.id, body: draftBody)
                    dismiss()
                }
                ChiefButton(title: "Not yet", kind: .ghost) { dismiss() }
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 26)
    }
}
