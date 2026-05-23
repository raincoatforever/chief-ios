import SwiftUI

struct QueueView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ScreenHeader(
                    title: "Needs you",
                    subtitle: state.needsYouCount > 0
                        ? "\(state.needsYouCount) decision · everything else is handled"
                        : "all clear"
                )

                if let decision = state.primaryDecision {
                    DecisionCard(obligation: decision)
                        .padding(.bottom, 14)
                } else if state.draftedCount == 0 {
                    ClearStateView()
                        .frame(maxWidth: .infinity, minHeight: 380)
                        .padding(.vertical, 30)
                }

                if !state.draftedObligations.isEmpty {
                    Text("Drafted & waiting · \(state.draftedObligations.count)".uppercased())
                        .font(ChiefFont.sans(9.5, weight: .heavy))
                        .tracking(0.5)
                        .foregroundStyle(ChiefColors.inkFaint)
                        .padding(.vertical, 10)
                    ForEach(state.draftedObligations) { ob in
                        MiniDraftRow(obligation: ob)
                            .padding(.bottom, 9)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
        .scrollIndicators(.hidden)
        .background(ChiefColors.paper)
    }
}
