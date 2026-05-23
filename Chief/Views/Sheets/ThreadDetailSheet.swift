import SwiftUI

struct ThreadDetailSheet: View {
    let obligation: Obligation

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Capsule().fill(ChiefColors.line).frame(width: 38, height: 5)
                .frame(maxWidth: .infinity).padding(.top, 6).padding(.bottom, 16)

            Text(obligation.title)
                .font(ChiefFont.sheetTitle)
                .foregroundStyle(ChiefColors.ink)
                .padding(.bottom, 12)

            if let ctx = obligation.context {
                VStack(alignment: .leading, spacing: 6) {
                    Text("AI summary".uppercased())
                        .font(ChiefFont.sans(9, weight: .heavy))
                        .tracking(0.8)
                        .foregroundStyle(ChiefColors.accent)
                    Text(ctx)
                        .font(ChiefFont.sans(13))
                        .foregroundStyle(ChiefColors.inkSoft)
                        .lineSpacing(3)
                }
                .padding(13)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(ChiefColors.accentSoft)
                )
                .padding(.bottom, 16)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(obligation.messages) { msg in
                        messageRow(msg)
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 26)
    }

    private func messageRow(_ msg: Message) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 9) {
                Avatar(initials: msg.from.initials, color: msg.from.color, size: 28)
                VStack(alignment: .leading, spacing: 0) {
                    Text(msg.from.name)
                        .font(ChiefFont.sans(13, weight: .semibold))
                        .foregroundStyle(ChiefColors.ink)
                    Text(msg.sentAt.formatted(.relative(presentation: .named)))
                        .font(ChiefFont.sans(11))
                        .foregroundStyle(ChiefColors.inkFaint)
                }
                Spacer()
            }
            Text(msg.body)
                .font(ChiefFont.serif(13.5))
                .foregroundStyle(ChiefColors.bodySerif)
                .lineSpacing(3)
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(ChiefColors.card)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(ChiefColors.line, lineWidth: 1)
        )
    }
}
