import SwiftUI

enum VoiceStage { case listening, polishing, result }

struct VoiceReplySheet: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    let context: VoiceReplyContext

    @State private var stage: VoiceStage = .listening
    @State private var rough: String = ""
    @State private var polished: String = ""
    @State private var simulating = false
    @State private var simTask: Task<Void, Never>?
    @State private var pulse = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Capsule().fill(ChiefColors.line).frame(width: 38, height: 5)
                .frame(maxWidth: .infinity).padding(.top, 6).padding(.bottom, 16)

            switch stage {
            case .listening: listeningView
            case .polishing: polishingView
            case .result: resultView
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 26)
        .task { await startListening() }
        .onDisappear {
            simTask?.cancel()
            state.speech.stop()
        }
    }

    private var listeningView: some View {
        VStack(spacing: 14) {
            Text(context.label.uppercased())
                .font(ChiefFont.sans(10.5, weight: .heavy))
                .tracking(1.6)
                .foregroundStyle(ChiefColors.inkFaint)
                .padding(.bottom, 2)

            orb(listening: true)
            Text("Just say it however it comes out.")
                .font(ChiefFont.sans(13))
                .foregroundStyle(ChiefColors.inkSoft)

            Text(displayedRough.isEmpty ? "Listening…" : "“\(displayedRough)”")
                .font(ChiefFont.serif(16, italic: true))
                .foregroundStyle(displayedRough.isEmpty ? ChiefColors.inkFaint : ChiefColors.bodySerif)
                .lineSpacing(3)
                .frame(minHeight: 52, alignment: .top)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 6)

            ChiefButton(title: "Done", kind: .primary) {
                Task { await finishListening() }
            }
            .frame(maxWidth: 160)
            .padding(.top, 8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
    }

    private var displayedRough: String {
        simulating ? rough : state.speech.transcript
    }

    private var polishingView: some View {
        VStack(spacing: 18) {
            orb(spinning: true)
                .padding(.top, 12)
            Text("Chief is shaping your reply…")
                .font(ChiefFont.sans(13))
                .foregroundStyle(ChiefColors.inkSoft)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
    }

    private var resultView: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Ready to save as draft")
                .font(ChiefFont.sheetTitle)
                .foregroundStyle(ChiefColors.ink)
                .padding(.bottom, 4)
            Text("Saves to your Gmail Drafts — Chief won’t send anything.")
                .font(ChiefFont.sans(11.5))
                .foregroundStyle(ChiefColors.inkFaint)
                .padding(.bottom, 14)

            VStack(alignment: .leading, spacing: 4) {
                Text("You said".uppercased())
                    .font(ChiefFont.sans(9, weight: .heavy))
                    .tracking(0.8)
                    .foregroundStyle(ChiefColors.inkFaint)
                Text("“\(rough)”")
                    .font(ChiefFont.serif(12.5, italic: true))
                    .foregroundStyle(ChiefColors.inkSoft)
                    .lineSpacing(3)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(ChiefColors.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(ChiefColors.line, lineWidth: 1)
            )
            .padding(.bottom, 14)

            VStack(alignment: .leading, spacing: 6) {
                Text("In your voice".uppercased())
                    .font(ChiefFont.sans(9, weight: .heavy))
                    .tracking(0.8)
                    .foregroundStyle(ChiefColors.accent)
                Text(polished)
                    .font(ChiefFont.serif(14.5))
                    .lineSpacing(4)
                    .foregroundStyle(ChiefColors.bodySerif)
            }
            .padding(.leading, 13)
            .overlay(alignment: .leading) {
                Rectangle().fill(ChiefColors.accent).frame(width: 2)
            }
            .padding(.bottom, 16)

            HStack(spacing: 8) {
                ChiefButton(title: "Save draft", kind: .primary) { send() }
                ChiefButton(title: "Say it again", kind: .secondary) { restart() }
            }
        }
    }

    private func orb(listening: Bool = false, spinning: Bool = false) -> some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(colors: [Color(hex: 0x3F7D72), ChiefColors.accentDeep],
                                   center: .init(x: 0.4, y: 0.35),
                                   startRadius: 6, endRadius: 60)
                )
                .frame(width: 92, height: 92)
                .scaleEffect(pulse && listening ? 1.06 : 1)
                .shadow(color: ChiefColors.accent.opacity(listening && pulse ? 0 : 0.45),
                        radius: listening && pulse ? 22 : 0)

            if listening {
                HStack(spacing: 4) {
                    ForEach(0..<5) { i in
                        WaveBar(delay: Double(i) * 0.12)
                    }
                }
            } else if spinning {
                Image(systemName: "sparkle")
                    .font(.system(size: 26, weight: .light))
                    .foregroundStyle(Color(hex: 0xEAF3EF))
                    .rotationEffect(.degrees(pulse ? 360 : 0))
            }
        }
        .onAppear {
            if listening {
                withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) {
                    pulse = true
                }
            } else if spinning {
                withAnimation(.linear(duration: 1.1).repeatForever(autoreverses: false)) {
                    pulse = true
                }
            }
        }
    }

    // MARK: - Behavior

    private func startListening() async {
        do {
            try await state.speech.start()
        } catch {
            // mic / SR unavailable (simulator etc.) — fall through to simulated dictation
            simulating = true
            rough = ""
            simTask?.cancel()
            simTask = Task {
                let s = context.sampleRough
                var i = 0
                while !Task.isCancelled, i < s.count {
                    i = min(s.count, i + Int.random(in: 1...2))
                    let snippet = String(s.prefix(i))
                    await MainActor.run { rough = snippet }
                    try? await Task.sleep(nanoseconds: 42_000_000)
                }
                if !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 500_000_000)
                    await finishListening()
                }
            }
        }
    }

    private func finishListening() async {
        simTask?.cancel()
        state.speech.stop()
        let captured: String
        if simulating { captured = rough }
        else if !state.speech.transcript.isEmpty { captured = state.speech.transcript }
        else { captured = context.sampleRough }

        rough = captured
        withAnimation(.easeInOut(duration: 0.25)) { stage = .polishing }

        let out = await state.llm.polish(
            rough: captured,
            context: context.promptContext,
            recipient: context.recipient,
            fallback: context.fallback
        )
        polished = out
        withAnimation(ChiefAnim.snap) { stage = .result }
    }

    private func send() {
        if let id = context.obligationID {
            state.sendDecisionReply(id, body: polished)
        } else {
            // Ad-hoc compose from FAB — no Gmail thread to attach to yet.
            state.celebrate("Draft saved (preview) · \(context.recipient)")
        }
        dismiss()
    }

    private func restart() {
        rough = ""
        polished = ""
        simulating = false
        withAnimation { stage = .listening }
        Task { await startListening() }
    }
}

private struct WaveBar: View {
    let delay: Double
    @State private var tall = false
    var body: some View {
        Capsule()
            .fill(Color(hex: 0xEAF3EF))
            .frame(width: 4, height: tall ? 26 : 8)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.5).repeatForever(autoreverses: true).delay(delay)) {
                    tall = true
                }
            }
    }
}
