import Foundation
import SwiftUI

enum ChiefTab: Hashable { case brief, queue, ledger, brain }

enum ActiveSheet: Identifiable {
    case voiceReply(VoiceReplyContext)
    case reviewDraft(Obligation)
    case whyThis(Obligation)
    case snooze(Obligation)
    case threadDetail(Obligation)

    var id: String {
        switch self {
        case .voiceReply: return "voice"
        case .reviewDraft(let o): return "review-\(o.id)"
        case .whyThis(let o): return "why-\(o.id)"
        case .snooze(let o): return "snooze-\(o.id)"
        case .threadDetail(let o): return "thread-\(o.id)"
        }
    }
}

struct VoiceReplyContext: Equatable {
    let label: String
    let promptContext: String
    let sampleRough: String
    let fallback: String
    let recipient: String
    /// nil = ad-hoc compose (FAB)
    let obligationID: UUID?
}

@MainActor
@Observable
final class AppState {
    // MARK: - Navigation
    var selectedTab: ChiefTab = .brief
    var activeSheet: ActiveSheet?
    var toast: ToastMessage?
    let confetti = ConfettiController()

    // MARK: - Data
    var obligations: [Obligation]
    var handled: [HandledItem]
    var ledger: [LedgerEntry]
    var closedToday: Int = 3

    // MARK: - Brain / settings
    var autonomy: AutonomyTier = .draft
    var provider: LLMProviderKind = .anthropic
    var hasAPIKey: Bool = false
    var maskedKey: String = ""

    // MARK: - Services
    let keychain = KeychainService()
    let speech = SpeechRecognizer()
    var llm: LLMProvider

    init() {
        let bo = SeedData.boardObligation
        let dv = SeedData.devonObligation
        let ll = SeedData.landlordObligation
        self.obligations = [bo, dv, ll]
        self.handled = SeedData.handledItems
        self.ledger = SeedData.ledger
        self.llm = MockLLMProvider()
        loadAPIKey()

        // Optional launch arg for screenshots / deep-link previews:
        //   -initialTab brief|queue|ledger|brain
        //   -openVoice 1
        let args = CommandLine.arguments
        if let idx = args.firstIndex(of: "-initialTab"), idx + 1 < args.count {
            switch args[idx + 1] {
            case "brief":  selectedTab = .brief
            case "queue":  selectedTab = .queue
            case "ledger": selectedTab = .ledger
            case "brain":  selectedTab = .brain
            default: break
            }
        }
        if args.contains("-openVoice") {
            selectedTab = .queue
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                guard let self, let ob = self.primaryDecision else { return }
                self.activeSheet = .voiceReply(.init(
                    label: "Replying to · the board slot",
                    promptContext: "Board scheduling — Thu 2 clashes with investor 1:1; Fri 10 is the only slot all five are free.",
                    sampleRough: "okay tell them thursday at two doesn’t work for me, friday ten is good for everyone, send the invite",
                    fallback: ob.draft?.body ?? "",
                    recipient: "the board",
                    obligationID: ob.id
                ))
            }
        }
    }

    // MARK: - Derived

    var greeting: String {
        let h = Calendar.current.component(.hour, from: Date())
        let part: String
        if h < 12 { part = "Good morning" }
        else if h < 18 { part = "Good afternoon" }
        else { part = "Good evening" }
        return "\(part), Maya."
    }

    var briefNarrative: AttributedString {
        let filed = handled.count
        let drafted = obligations.filter { $0.state == .drafted }.count
        let needs = obligations.filter { $0.state == .needsYou }.count

        var s = AttributedString("Nine landed overnight. I filed ")
        s.foregroundColor = ChiefColors.bodySerif

        s += highlighted("\(spelled(filed))")
        s += plain(", drafted ")
        s += highlighted("\(spelled(drafted)) replies")
        s += plain(" in your voice, and there’s ")
        s += highlighted("\(spelled(needs)) thing\(needs == 1 ? "" : "s")")
        s += plain(needs == 0 ? " left for you." : " only you can decide.")
        return s
    }

    private func plain(_ str: String) -> AttributedString {
        var a = AttributedString(str)
        a.foregroundColor = ChiefColors.bodySerif
        return a
    }
    private func highlighted(_ str: String) -> AttributedString {
        var a = AttributedString(str)
        a.foregroundColor = ChiefColors.ink
        a.backgroundColor = ChiefColors.accentSoft
        a.font = ChiefFont.serif(17.5, weight: .semibold)
        return a
    }
    private func spelled(_ n: Int) -> String {
        ["zero","one","two","three","four","five","six","seven","eight","nine","ten"][min(n, 10)]
    }

    var needsYouCount: Int { obligations.filter { $0.state == .needsYou }.count }
    var draftedCount: Int  { obligations.filter { $0.state == .drafted }.count }
    var primaryDecision: Obligation? { obligations.first { $0.state == .needsYou } }
    var draftedObligations: [Obligation] { obligations.filter { $0.state == .drafted } }
    var owedToYou: [LedgerEntry] { ledger.filter { $0.direction == .owedToYou } }
    var youOwe: [LedgerEntry] { ledger.filter { $0.direction == .youOwe } }

    // MARK: - Actions

    func showToast(_ text: String, check: Bool = false) {
        toast = ToastMessage(text: text, check: check)
    }

    func celebrate(_ text: String, count: Int = 16) {
        confetti.burst(count: count)
        showToast(text, check: true)
    }

    func sendDecisionReply(_ obligationID: UUID, body: String) {
        guard let idx = obligations.firstIndex(where: { $0.id == obligationID }) else { return }
        withAnimation(ChiefAnim.decision) {
            obligations[idx].state = .handled
        }
        // also close on the ledger if a matching entry exists
        if let lidx = ledger.firstIndex(where: { $0.person == obligations[idx].participants.first }) {
            closeLedger(ledger[lidx].id)
        }
        celebrate("Booked Friday 10:00 — invite sent")
    }

    func sendDraftedObligation(_ obligationID: UUID, body: String? = nil) {
        guard let idx = obligations.firstIndex(where: { $0.id == obligationID }) else { return }
        let recipient = obligations[idx].participants.first?.name.split(separator: " ").first.map(String.init) ?? "them"
        if let body, var d = obligations[idx].draft { d.body = body; obligations[idx].draft = d }
        withAnimation(ChiefAnim.decision) {
            obligations[idx].state = .handled
        }
        if let lidx = ledger.firstIndex(where: { $0.direction == .youOwe && $0.person == obligations[idx].participants.first }) {
            closeLedger(ledger[lidx].id)
        }
        celebrate("Sent to \(recipient)", count: 10)
    }

    func chaseLedger(_ id: UUID) {
        guard let idx = ledger.firstIndex(where: { $0.id == id }) else { return }
        ledger[idx].chased = true
        ledger[idx].detail = "Chief sent a nudge · waiting"
        ledger[idx].isWarning = false
        ledger[idx].actionLabel = "Chased"
        celebrate("Follow-up sent to \(ledger[idx].person.name.split(separator: " ").first.map(String.init) ?? "them")", count: 8)
    }

    func closeLedger(_ id: UUID) {
        guard let idx = ledger.firstIndex(where: { $0.id == id }), !ledger[idx].closed else { return }
        withAnimation(ChiefAnim.decision) {
            ledger[idx].closed = true
            ledger[idx].actionLabel = "Done"
        }
        // animate strikethrough + remove after delay
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 650_000_000)
            withAnimation(.easeOut(duration: 0.45)) {
                ledger.removeAll { $0.id == id }
                closedToday += 1
            }
        }
    }

    // MARK: - API key

    func saveAPIKey(_ raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        try? keychain.set(trimmed, for: KeychainService.apiKeyKey)
        hasAPIKey = true
        maskedKey = "sk-···· " + String(trimmed.suffix(4))
        rebuildLLM(with: trimmed)
        showToast("Key saved · stored in Keychain", check: true)
    }

    func clearAPIKey() {
        try? keychain.remove(KeychainService.apiKeyKey)
        hasAPIKey = false
        maskedKey = ""
        llm = MockLLMProvider()
        showToast("Key removed · running on mock", check: true)
    }

    private func loadAPIKey() {
        if let k = try? keychain.get(KeychainService.apiKeyKey), !k.isEmpty {
            hasAPIKey = true
            maskedKey = "sk-···· " + String(k.suffix(4))
            rebuildLLM(with: k)
        }
    }

    private func rebuildLLM(with key: String) {
        switch provider {
        case .anthropic: llm = AnthropicLLMProvider(apiKey: key)
        case .openai: llm = MockLLMProvider() // OpenAI adapter omitted in v0 — falls back to mock
        case .mock: llm = MockLLMProvider()
        }
    }

    func setProvider(_ kind: LLMProviderKind) {
        provider = kind
        if let k = try? keychain.get(KeychainService.apiKeyKey), !k.isEmpty {
            rebuildLLM(with: k)
        } else {
            llm = MockLLMProvider()
        }
    }
}
