import SwiftUI

struct ScreenHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(ChiefFont.screenTitle)
                .tracking(-0.4)
                .foregroundStyle(ChiefColors.ink)
            Text(subtitle.uppercased())
                .font(ChiefFont.hSub)
                .tracking(0.5)
                .foregroundStyle(ChiefColors.inkFaint)
        }
        .padding(.bottom, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
