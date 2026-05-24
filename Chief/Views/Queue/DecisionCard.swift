import SwiftUI

struct DecisionCard: View {
    @Environment(AppState.self) private var state
    let obligation: Obligation

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Decision".uppercased())
                .font(ChiefFont.sans(9, weight: .heavy))
                .tracking(1.2)
                .foregroundStyle(ChiefColors.signal)

            Text(obligation.title)
                .font(ChiefFont.decisionTitle)
                .tracking(-0.4)
                .foregroundStyle(ChiefColors.ink)
                .padding(.top, 9)
                .padding(.bottom, 10)
                .fixedSize(horizontal: false, vertical: true)

            if let ctx = obligation.context {
                contextText(ctx)
                    .padding(.bottom, 13)
            }

            if let rec = obligation.recommendation {
                recommendationView(rec)
                    .padding(.bottom, 13)
            }

            if let draft = obligation.draft, !draft.body.isEmpty {
                draftView(draft)
                    .padding(.bottom, 16)
            } else {
                openThreadButton
                    .padding(.bottom, 16)
            }

            replyActions
        }
        .padding(17)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(ChiefColors.cardHi)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(ChiefColors.line, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.13), radius: 22, x: 0, y: 12)
    }

    private func contextText(_ raw: String) -> some View {
        var s = AttributedString(raw)
        s.foregroundColor = ChiefColors.inkSoft
        if let r = s.range(of: "Thu 2:00") {
            s[r].foregroundColor = ChiefColors.ink
            s[r].font = ChiefFont.sans(13, weight: .semibold)
        }
        return Text(s)
            .font(ChiefFont.sans(13))
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func recommendationView(_ rec: String) -> some View {
        var s = AttributedString(rec)
        s.foregroundColor = ChiefColors.accentDeep
        if let r = s.range(of: "Fri 10:00") {
            s[r].font = ChiefFont.sans(13, weight: .semibold)
        }
        return VStack(alignment: .leading, spacing: 4) {
            Text("Chief recommends".uppercased())
                .font(ChiefFont.sans(9, weight: .heavy))
                .tracking(0.9)
                .foregroundStyle(ChiefColors.accent)
            Text(s)
                .font(ChiefFont.sans(13))
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(ChiefColors.accentSoft)
        )
    }

    private func draftView(_ draft: Draft) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Chief’s draft".uppercased())
                    .font(ChiefFont.sans(9, weight: .heavy))
                    .tracking(0.8)
                    .foregroundStyle(ChiefColors.inkFaint)
                Spacer()
                Button {
                    state.activeSheet = .whyThis(obligation)
                } label: {
                    Text("Why this? →")
                        .font(ChiefFont.sans(9.5, weight: .heavy))
                        .tracking(0.3)
                        .foregroundStyle(ChiefColors.accent)
                }
                .buttonStyle(.plain)
            }
            Text("“\(draft.body)”")
                .font(ChiefFont.serif(13.5, italic: true))
                .lineSpacing(3)
                .foregroundStyle(ChiefColors.bodySerif)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.leading, 13)
        .overlay(alignment: .leading) {
            Rectangle().fill(ChiefColors.line).frame(width: 2)
        }
    }

    private func voiceContextForReply() -> VoiceReplyContext {
        // Preview obligation (no Gmail thread) keeps the demo board scenario verbatim.
        if obligation.gmailThreadID == nil {
            return VoiceReplyContext(
                label: "Replying to · the board slot",
                promptContext: "Replying to the board about a scheduling conflict. Thursday 2pm clashes with her investor 1:1; Friday 10am is the only time all five board members are free.",
                sampleRough: "okay tell them thursday at two doesn’t work for me, friday ten is good for everyone so let’s just do that, go ahead and send the invite, thanks all",
                fallback: obligation.draft?.body ?? "Friday at 10 works for everyone — I’ll send the invite. — M",
                recipient: "the board",
                obligationID: obligation.id
            )
        }

        // Live Gmail obligation: build context from the actual thread.
        let recipientName = obligation.participants.first?.name.split(separator: " ").first.map(String.init)
            ?? obligation.participants.first?.email
            ?? "them"
        let lastInbound = obligation.messages.last?.body ?? obligation.context ?? ""
        let trimmedLast = String(lastInbound.prefix(420))

        let promptCtx = """
        Replying to \(recipientName) on the email subject "\(obligation.title)".
        The thread so far:
        \(trimmedLast)
        """

        return VoiceReplyContext(
            label: "Replying to · \(obligation.title)",
            promptContext: promptCtx,
            sampleRough: "say it however it comes out — Chief will polish",
            fallback: "Got your note — let me think on it and circle back. — M",
            recipient: recipientName,
            obligationID: obligation.id
        )
    }

    private var openThreadButton: some View {
        Button {
            state.activeSheet = .threadDetail(obligation)
        } label: {
            HStack {
                Image(systemName: "tray.full")
                    .font(.system(size: 13))
                Text("Open thread")
                    .font(ChiefFont.sans(13, weight: .semibold))
                Spacer()
                Chevron()
            }
            .foregroundStyle(ChiefColors.inkSoft)
            .padding(.horizontal, 13)
            .padding(.vertical, 11)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(ChiefColors.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(ChiefColors.line, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var replyActions: some View {
        VStack(spacing: 11) {
            MicButton(title: "Reply by voice") {
                state.activeSheet = .voiceReply(voiceContextForReply())
            }
            HStack(spacing: 16) {
                Button {
                    if let body = obligation.draft?.body, !body.isEmpty {
                        state.sendDecisionReply(obligation.id, body: body)
                    }
                } label: {
                    Text("Save Chief’s draft")
                        .font(ChiefFont.sans(12, weight: .semibold))
                        .foregroundStyle(ChiefColors.accent)
                }
                .buttonStyle(.plain)

                Text("·")
                    .foregroundStyle(ChiefColors.inkFaint)

                Button {
                    state.activeSheet = .snooze(obligation)
                } label: {
                    Text("Snooze")
                        .font(ChiefFont.sans(12, weight: .semibold))
                        .foregroundStyle(ChiefColors.accent)
                }
                .buttonStyle(.plain)

                Text("·")
                    .foregroundStyle(ChiefColors.inkFaint)

                Button {
                    state.dismissObligation(obligation.id)
                } label: {
                    Text("Dismiss")
                        .font(ChiefFont.sans(12, weight: .semibold))
                        .foregroundStyle(ChiefColors.inkFaint)
                }
                .buttonStyle(.plain)
            }
            .frame(maxWidth: .infinity)
        }
    }
}
