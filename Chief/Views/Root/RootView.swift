import SwiftUI

struct RootView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        @Bindable var bindable = state

        ZStack {
            if state.showOnboarding {
                ConnectGmailView()
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            } else {
                ZStack(alignment: .bottom) {
                    ChiefColors.paper.ignoresSafeArea()

                    ZStack {
                        switch state.selectedTab {
                        case .brief:  BriefView()
                        case .queue:  QueueView()
                        case .ledger: LedgerView()
                        case .brain:  BrainView()
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .safeAreaInset(edge: .bottom) {
                        ChiefTabBar(selected: $bindable.selectedTab,
                                    queueBadge: state.needsYouCount > 0)
                    }
                    .overlay(alignment: .bottomTrailing) {
                        FAB { showVoiceCompose() }
                            .padding(.trailing, 18)
                            .padding(.bottom, 96)
                    }
                    .overlay { ConfettiLayer(controller: state.confetti) }
                    .toastOverlay($bindable.toast)
                }
                .sheet(item: $bindable.activeSheet) { sheet in
                    sheetContent(for: sheet)
                        .presentationDetents([.medium, .large])
                        .presentationDragIndicator(.visible)
                        .presentationBackground(ChiefColors.paper)
                }
                .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.45), value: state.showOnboarding)
    }

    private func showVoiceCompose() {
        state.activeSheet = .voiceReply(.init(
            label: "New message",
            promptContext: "Composing a fresh note from scratch — no thread context.",
            sampleRough: "hey, just checking in — let's grab coffee next week, what works for you?",
            fallback: "Hi — quick check-in. Want to grab coffee sometime next week? Let me know what works on your end. — M",
            recipient: "—",
            obligationID: nil
        ))
    }

    @ViewBuilder
    private func sheetContent(for sheet: ActiveSheet) -> some View {
        switch sheet {
        case .voiceReply(let ctx):  VoiceReplySheet(context: ctx)
        case .reviewDraft(let ob):  ReviewDraftSheet(obligation: ob)
        case .whyThis(let ob):      WhyThisSheet(obligation: ob)
        case .snooze(let ob):       SnoozeSheet(obligation: ob)
        case .threadDetail(let ob): ThreadDetailSheet(obligation: ob)
        }
    }
}
