import SwiftUI

struct RootView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        @Bindable var bindable = state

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
    }

    private func showVoiceCompose() {
        state.activeSheet = .voiceReply(.init(
            label: "New message · to Devon",
            promptContext: "Composing a fresh note to Devon, the product designer, who just sent over UI mockups for review.",
            sampleRough: "hey let devon know the mockups look great, the queue screen especially, let's ship it, and ask if we can do the onboarding flow next week sometime",
            fallback: "Hi Devon — the mockups look fantastic; the Queue screen especially nailed it. Let’s ship it. Could we line up the onboarding flow sometime next week? Happy to grab time whenever works for you. — Maya",
            recipient: "Devon",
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
