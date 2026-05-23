import SwiftUI

struct LedgerView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ScreenHeader(
                    title: "The Ledger",
                    subtitle: "open loops — both directions"
                )

                if !state.owedToYou.isEmpty {
                    section(title: "Owed to you", dot: ChiefColors.signal, entries: state.owedToYou)
                        .padding(.bottom, 22)
                }

                if !state.youOwe.isEmpty {
                    section(title: "You owe", dot: ChiefColors.accent, entries: state.youOwe)
                        .padding(.bottom, 22)
                }

                closedFooter
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
            .animation(.spring(response: 0.45, dampingFraction: 0.85), value: state.ledger.count)
        }
        .scrollIndicators(.hidden)
        .background(ChiefColors.paper)
    }

    private func section(title: String, dot: Color, entries: [LedgerEntry]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            LabelStyleText(text: title, dot: dot)
                .padding(.bottom, 4)
            ForEach(entries) { entry in
                LedgerRow(entry: entry)
                    .overlay(alignment: .bottom) {
                        if entry.id != entries.last?.id {
                            Rectangle().fill(ChiefColors.lineSoft).frame(height: 1)
                        }
                    }
            }
        }
    }

    private var closedFooter: some View {
        var s = AttributedString("Closed today: ")
        s.foregroundColor = ChiefColors.inkFaint
        var b = AttributedString("\(state.closedToday) loops")
        b.foregroundColor = ChiefColors.accent
        b.font = ChiefFont.sans(12, weight: .semibold)
        s += b
        s += AttributedString(" — Chief chased and got replies on 2.")

        return Text(s)
            .font(ChiefFont.sans(12))
            .foregroundStyle(ChiefColors.inkFaint)
            .frame(maxWidth: .infinity)
            .multilineTextAlignment(.center)
            .padding(.vertical, 10)
    }
}

struct LedgerRow: View {
    @Environment(AppState.self) private var state
    let entry: LedgerEntry
    @State private var slidingOut = false

    var body: some View {
        HStack(spacing: 12) {
            Avatar(initials: entry.person.initials, color: entry.person.color)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title)
                    .font(ChiefFont.sans(14, weight: .semibold))
                    .tracking(-0.15)
                    .strikethrough(entry.closed)
                    .foregroundStyle(entry.closed ? ChiefColors.inkFaint : ChiefColors.ink)
                detailText
                    .font(ChiefFont.sans(12))
                    .foregroundStyle(entry.isWarning ? ChiefColors.signal : ChiefColors.inkSoft)
                    .fontWeight(entry.isWarning ? .semibold : .regular)
            }
            Spacer()
            actionButton
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 2)
        .offset(x: slidingOut ? 60 : 0)
        .opacity(slidingOut ? 0 : 1)
        .onChange(of: entry.closed) { _, new in
            if new {
                withAnimation(.easeOut(duration: 0.45)) { slidingOut = true }
            }
        }
        .contextMenu {
            switch entry.direction {
            case .owedToYou:
                Button {
                    state.chaseLedger(entry.id)
                } label: { Label("Chase", systemImage: "paperplane") }
            case .youOwe:
                Button {
                    tapped()
                } label: { Label("Review draft", systemImage: "pencil.line") }
            }
            Button(role: .destructive) {
                state.dismissLedgerEntry(entry.id)
            } label: { Label("Dismiss", systemImage: "xmark.circle") }
        }
    }

    private var detailText: Text {
        if entry.hasDraft {
            var s = AttributedString(entry.detail)
            if let r = s.range(of: "draft ready") {
                s[r].foregroundColor = ChiefColors.accent
                s[r].font = ChiefFont.sans(12, weight: .semibold)
            }
            return Text(s)
        }
        return Text(entry.detail)
    }

    @ViewBuilder
    private var actionButton: some View {
        let isDone = entry.chased || entry.closed
        Button {
            tapped()
        } label: {
            Text(entry.actionLabel)
                .font(ChiefFont.sans(12, weight: .semibold))
                .foregroundStyle(isDone ? ChiefColors.inkFaint : ChiefColors.accent)
                .padding(.horizontal, 11).padding(.vertical, 7)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(isDone ? Color.clear : ChiefColors.accentSoft)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(isDone ? ChiefColors.line : ChiefColors.accentSoft, lineWidth: 1)
                )
        }
        .disabled(isDone)
        .pressable(0.93)
    }

    private func tapped() {
        switch entry.direction {
        case .owedToYou:
            state.chaseLedger(entry.id)
        case .youOwe:
            if entry.hasDraft, let ob = state.obligations.first(where: { $0.participants.contains(entry.person) }) {
                state.sendDraftedObligation(ob.id)
            } else if let ob = state.obligations.first(where: { $0.participants.contains(entry.person) }) {
                state.activeSheet = .reviewDraft(ob)
            } else {
                state.showToast("Drafted with Chief")
            }
        }
    }
}
