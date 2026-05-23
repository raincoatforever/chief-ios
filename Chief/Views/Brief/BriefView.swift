import SwiftUI

struct BriefView: View {
    @Environment(AppState.self) private var state
    @State private var handledOpen = false
    @State private var refreshing = false
    @State private var wordmarkTaps = 0
    @State private var narrativeOpacity: Double = 1

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                appTop
                Text(state.greeting)
                    .font(ChiefFont.greeting)
                    .tracking(-0.5)
                    .foregroundStyle(ChiefColors.ink)
                    .padding(.vertical, 4)

                Text(state.briefNarrative)
                    .font(ChiefFont.narrative)
                    .lineSpacing(4)
                    .opacity(narrativeOpacity)
                    .padding(.bottom, 24)

                needsRow
                if state.headsUpCount > 0 { headsUpRow }
                if state.draftedCount > 0 { draftedRow }
                filedRow
                ledgerNudge
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
        .scrollIndicators(.hidden)
        .background(ChiefColors.paper)
    }

    private var appTop: some View {
        HStack {
            Text("Chief")
                .font(ChiefFont.serif(19, weight: .semibold))
                .foregroundStyle(ChiefColors.ink)
                .onTapGesture {
                    wordmarkTaps += 1
                    if wordmarkTaps == 3 {
                        state.showToast("“At your service.” — Chief")
                        wordmarkTaps = 0
                    }
                }
                .overlay(alignment: .trailing) {
                    Text("o")
                        .font(ChiefFont.serif(19, weight: .semibold))
                        .foregroundStyle(ChiefColors.accent)
                        .opacity(0) // accent dot trick — kept invisible to match wordmark
                }

            Spacer()

            Button {
                Task { await refreshBrief() }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11, weight: .semibold))
                        .rotationEffect(.degrees(refreshing ? 360 : 0))
                        .animation(.easeInOut(duration: 0.6), value: refreshing)
                    Text("Fresh brief")
                        .font(ChiefFont.sans(11, weight: .semibold))
                }
                .foregroundStyle(ChiefColors.inkFaint)
                .padding(.horizontal, 11).padding(.vertical, 6)
                .background(
                    Capsule().fill(ChiefColors.card)
                )
                .overlay(Capsule().strokeBorder(ChiefColors.line, lineWidth: 1))
            }
            .pressable(0.95)
        }
        .padding(.bottom, 14)
        .padding(.top, 6)
    }

    private var needsRow: some View {
        let count = state.needsYouCount
        let primary = state.primaryDecision
        return Button {
            state.selectedTab = .queue
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    LabelStyleText(text: "Needs you", dot: ChiefColors.signal)
                    Spacer()
                    Text("\(count)")
                        .font(ChiefFont.sans(10, weight: .heavy))
                        .tracking(0.5)
                        .foregroundStyle(count > 0 ? ChiefColors.signal : ChiefColors.accent)
                }
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(count > 0 ? (primary?.title ?? "—") : "Nothing needs you")
                            .font(ChiefFont.rowTitle)
                            .tracking(-0.15)
                            .foregroundStyle(ChiefColors.ink)
                        Text(count > 0 ? (primary?.summary ?? "") : "You’re clear. I’ll surface anything that comes up.")
                            .font(ChiefFont.rowSub)
                            .foregroundStyle(ChiefColors.inkSoft)
                            .multilineTextAlignment(.leading)
                    }
                    Spacer()
                    Chevron()
                }
            }
            .chiefCard(highlighted: count > 0)
        }
        .buttonStyle(.plain)
        .padding(.bottom, 11)
    }

    private var draftedRow: some View {
        Button {
            state.selectedTab = .queue
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    LabelStyleText(text: "Drafted & waiting", dot: ChiefColors.accent)
                    Spacer()
                    Text("\(state.draftedCount)")
                        .font(ChiefFont.sans(10, weight: .heavy))
                        .tracking(0.5)
                        .foregroundStyle(ChiefColors.accent)
                }
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(draftedTitle)
                            .font(ChiefFont.rowTitle)
                            .tracking(-0.15)
                            .foregroundStyle(ChiefColors.ink)
                        Text(state.draftedCount == 0 ? "I’ll surface anything I draft." : "Tap to read, tweak, or send.")
                            .font(ChiefFont.rowSub)
                            .foregroundStyle(ChiefColors.inkSoft)
                    }
                    Spacer()
                    Chevron()
                }
            }
            .chiefCard()
        }
        .buttonStyle(.plain)
        .padding(.bottom, 11)
    }

    private var draftedTitle: String {
        let names = state.draftedObligations
            .compactMap { $0.participants.first?.name.split(separator: " ").first.map(String.init) }
            .prefix(2)
        switch names.count {
        case 0: return "No drafts waiting"
        case 1: return "Reply ready for \(names[0])"
        case 2: return "Replies ready for \(names[0]) & \(names[1])"
        default: return "\(state.draftedCount) replies ready"
        }
    }

    private var headsUpRow: some View {
        Button {
            // tap → open the first heads-up item's thread (or just expand later)
            if let first = state.headsUpObligations.first {
                state.activeSheet = .threadDetail(first)
            }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    LabelStyleText(text: "Heads up · automated", dot: ChiefColors.signal)
                    Spacer()
                    Text("\(state.headsUpCount)")
                        .font(ChiefFont.sans(10, weight: .heavy))
                        .tracking(0.5)
                        .foregroundStyle(ChiefColors.signal)
                }
                ForEach(state.headsUpObligations.prefix(3)) { ob in
                    HStack(spacing: 9) {
                        Image(systemName: iconFor(headsUp: ob))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(ChiefColors.signal)
                            .frame(width: 18)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(ob.title)
                                .font(ChiefFont.sans(13, weight: .semibold))
                                .foregroundStyle(ChiefColors.ink)
                                .lineLimit(1)
                            if let rec = ob.recommendation, !rec.isEmpty {
                                Text(rec)
                                    .font(ChiefFont.sans(11.5))
                                    .foregroundStyle(ChiefColors.inkSoft)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)
                            } else {
                                Text(ob.participants.first?.name ?? ob.summary)
                                    .font(ChiefFont.sans(11.5))
                                    .foregroundStyle(ChiefColors.inkFaint)
                                    .lineLimit(1)
                            }
                        }
                        Spacer()
                    }
                    .padding(.vertical, 4)
                }
                if state.headsUpCount > 3 {
                    Text("+ \(state.headsUpCount - 3) more")
                        .font(ChiefFont.sans(11.5, weight: .semibold))
                        .foregroundStyle(ChiefColors.signal)
                }
            }
            .chiefCard(highlighted: true)
        }
        .buttonStyle(.plain)
        .padding(.bottom, 11)
    }

    private var filedRow: some View {
        let liveCount = state.notificationCount
        let seedCount = state.handled.count
        let total = liveCount + seedCount
        let titleText: String = state.dataSource == .gmail ? "Filed for you · quiet" : "Handled while you slept"
        let isExpanded = handledOpen

        return Button {
            withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                handledOpen.toggle()
            }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    LabelStyleText(text: titleText, dot: ChiefColors.inkFaint)
                    Spacer()
                    Text("\(total)")
                        .font(ChiefFont.sans(10, weight: .heavy))
                        .tracking(0.5)
                        .foregroundStyle(ChiefColors.inkFaint)
                }
                if isExpanded {
                    VStack(spacing: 0) {
                        // Live notifications first
                        ForEach(state.notificationObligations.prefix(6)) { ob in
                            HStack(spacing: 9) {
                                Image(systemName: iconFor(notification: ob))
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(ChiefColors.inkFaint)
                                    .frame(width: 14)
                                Text(ob.title)
                                    .font(ChiefFont.sans(12.5))
                                    .foregroundStyle(ChiefColors.inkSoft)
                                    .lineLimit(1)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .padding(.vertical, 7)
                            .overlay(alignment: .top) {
                                Rectangle().fill(ChiefColors.lineSoft).frame(height: 1)
                            }
                        }
                        // Seed items (preview mode)
                        ForEach(state.handled) { item in
                            HStack(spacing: 9) {
                                Image(systemName: item.icon)
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(ChiefColors.accent)
                                    .frame(width: 14)
                                Text(item.text)
                                    .font(ChiefFont.sans(12.5))
                                    .foregroundStyle(ChiefColors.inkSoft)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .padding(.vertical, 7)
                            .overlay(alignment: .top) {
                                Rectangle().fill(ChiefColors.lineSoft).frame(height: 1)
                            }
                        }
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
                Text(filedHint(expanded: isExpanded, total: total))
                    .font(ChiefFont.rowSub)
                    .foregroundStyle(ChiefColors.inkFaint)
            }
            .chiefCard()
        }
        .buttonStyle(.plain)
        .padding(.bottom, 11)
    }

    private func filedHint(expanded: Bool, total: Int) -> String {
        if total == 0 { return "Nothing to file." }
        if expanded { return "That’s everything Chief filed." }
        return "Tap to see what I filed →"
    }

    /// Pick a roughly-fitting SF Symbol for a heads-up item based on title/sender keywords.
    private func iconFor(headsUp ob: Obligation) -> String {
        let s = (ob.title + " " + (ob.participants.first?.email ?? "")).lowercased()
        if s.contains("invoice") || s.contains("bill") || s.contains("payment") || s.contains("stripe") { return "creditcard" }
        if s.contains("security") || s.contains("verify") || s.contains("login") || s.contains("password") { return "lock.shield" }
        if s.contains("expir") || s.contains("renew") || s.contains("deadline") || s.contains("due") { return "clock.badge.exclamationmark" }
        if s.contains("flight") || s.contains("delay") || s.contains("travel") { return "airplane" }
        return "exclamationmark.circle"
    }

    private func iconFor(notification ob: Obligation) -> String {
        let s = (ob.title + " " + (ob.participants.first?.email ?? "")).lowercased()
        if s.contains("github") || s.contains("gitlab") || s.contains("bitbucket") { return "chevron.left.forwardslash.chevron.right" }
        if s.contains("jira") || s.contains("linear") || s.contains("asana") || s.contains("notion") { return "checklist" }
        if s.contains("newsletter") || s.contains("digest") || s.contains("weekly") { return "newspaper" }
        if s.contains("slack") || s.contains("discord") { return "bubble.left.and.bubble.right" }
        if s.contains("calendar") || s.contains("invite") || s.contains("meeting") { return "calendar" }
        if s.contains("receipt") || s.contains("order") { return "doc.text" }
        return "tray"
    }

    private var ledgerNudge: some View {
        Button {
            state.selectedTab = .ledger
        } label: {
            HStack(spacing: 8) {
                Circle().fill(ChiefColors.signal).frame(width: 6, height: 6)
                Text(buildNudgeText())
                    .font(ChiefFont.sans(12.5))
                    .foregroundStyle(ChiefColors.inkSoft)
                Spacer()
            }
            .padding(.top, 15)
            .padding(.horizontal, 4)
            .overlay(alignment: .top) {
                Rectangle().fill(ChiefColors.lineSoft).frame(height: 1)
            }
        }
        .buttonStyle(.plain)
    }

    private func buildNudgeText() -> AttributedString {
        let owe = state.owedToYou.count
        let owed = state.youOwe.count
        var s = AttributedString()
        var a = AttributedString("\(owed)")
        a.foregroundColor = ChiefColors.ink
        a.font = ChiefFont.sans(12.5, weight: .semibold)
        s += a
        s += AttributedString(" \(owed == 1 ? "person is" : "people are") waiting on you · you’re waiting on ")
        var b = AttributedString("\(owe)")
        b.foregroundColor = ChiefColors.ink
        b.font = ChiefFont.sans(12.5, weight: .semibold)
        s += b
        return s
    }

    private func refreshBrief() async {
        refreshing = true
        withAnimation(.easeOut(duration: 0.3)) { narrativeOpacity = 0 }
        try? await Task.sleep(nanoseconds: 650_000_000)
        withAnimation(.easeOut(duration: 0.3)) { narrativeOpacity = 1 }
        refreshing = false
        state.showToast("Brief refreshed · nothing new")
    }
}
