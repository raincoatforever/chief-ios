import SwiftUI

struct WhyThisSheet: View {
    let obligation: Obligation

    private let sources: [Source] = [
        .init(icon: "bubble.left.and.bubble.right", title: "This thread",
              desc: "Lena’s reschedule, plus Marcus & Priya both asking what works for you."),
        .init(icon: "clock", title: "History with the board",
              desc: "Your last 3 scheduling threads — you’ve always protected the investor 1:1."),
        .init(icon: "calendar", title: "Your calendar",
              desc: "Thu 2:00 is busy (investor 1:1). Fri 10:00 is the only hour all five are free."),
        .init(icon: "person.crop.circle", title: "Contacts",
              desc: "All five are board members; Lena chairs, so she gets the direct yes/no."),
        .init(icon: "star", title: "What I know about you",
              desc: "You guard mornings and keep investor relationships warm."),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Capsule().fill(ChiefColors.line).frame(width: 38, height: 5)
                .frame(maxWidth: .infinity).padding(.top, 6).padding(.bottom, 16)
            Text("Why this reply")
                .font(ChiefFont.sheetTitle)
                .foregroundStyle(ChiefColors.ink)
                .padding(.bottom, 5)
            Text("Chief pulled five things together — tap anything to see the source.")
                .font(ChiefFont.sans(12.5))
                .foregroundStyle(ChiefColors.inkSoft)
                .padding(.bottom, 6)

            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(sources.enumerated()), id: \.element.id) { idx, src in
                        SourceRow(source: src, appearDelay: Double(idx) * 0.06)
                            .overlay(alignment: .bottom) {
                                if idx != sources.count - 1 {
                                    Rectangle().fill(ChiefColors.lineSoft).frame(height: 1)
                                }
                            }
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 26)
    }
}

private struct Source: Identifiable {
    let id = UUID()
    let icon: String
    let title: String
    let desc: String
}

private struct SourceRow: View {
    let source: Source
    let appearDelay: Double
    @State private var appeared = false

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: source.icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(ChiefColors.accent)
                .frame(width: 34, height: 34)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(ChiefColors.cardHi)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(ChiefColors.line, lineWidth: 1)
                )

            VStack(alignment: .leading, spacing: 2) {
                Text(source.title)
                    .font(ChiefFont.sans(13.5, weight: .semibold))
                    .foregroundStyle(ChiefColors.ink)
                Text(source.desc)
                    .font(ChiefFont.sans(12))
                    .foregroundStyle(ChiefColors.inkSoft)
                    .lineSpacing(2)
            }
            Spacer()
        }
        .padding(.vertical, 13)
        .opacity(appeared ? 1 : 0)
        .offset(x: appeared ? 0 : -8)
        .onAppear {
            withAnimation(.easeOut(duration: 0.35).delay(appearDelay)) { appeared = true }
        }
    }
}
