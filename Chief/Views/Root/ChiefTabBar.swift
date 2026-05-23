import SwiftUI

struct ChiefTabBar: View {
    @Binding var selected: ChiefTab
    let queueBadge: Bool

    var body: some View {
        HStack(spacing: 0) {
            tab(.brief, label: "Brief", system: "text.alignleft", badge: false)
            tab(.queue, label: "Queue", system: "rectangle.stack", badge: queueBadge)
            tab(.ledger, label: "Ledger", system: "scalemass", badge: false)
            tab(.brain, label: "Brain", system: "brain", badge: false)
        }
        .padding(.horizontal, 16)
        .padding(.top, 9)
        .padding(.bottom, 8)
        .background(
            ChiefColors.card.opacity(0.94)
                .background(.ultraThinMaterial)
                .ignoresSafeArea(edges: .bottom)
        )
        .overlay(alignment: .top) {
            Rectangle().fill(ChiefColors.line).frame(height: 1)
        }
    }

    @ViewBuilder
    private func tab(_ id: ChiefTab, label: String, system: String, badge: Bool) -> some View {
        let on = selected == id
        Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.78)) { selected = id }
        } label: {
            VStack(spacing: 4) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: system)
                        .font(.system(size: 19, weight: .medium))
                    if badge {
                        Circle()
                            .fill(ChiefColors.signal)
                            .frame(width: 7, height: 7)
                            .offset(x: 4, y: -2)
                    }
                }
                Text(label.uppercased())
                    .font(ChiefFont.sans(9.5, weight: .heavy))
                    .tracking(0.3)
            }
            .foregroundStyle(on ? ChiefColors.accent : ChiefColors.inkFaint)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .pressable(0.9)
    }
}
