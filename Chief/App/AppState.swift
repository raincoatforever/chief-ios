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

enum DataSource: Equatable {
    case preview          // seeded mock data — onboarding not finished
    case gmail            // live ingest from the signed-in Gmail account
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
    var dataSource: DataSource = .preview
    var lastIngestAt: Date?
    var ingestInFlight = false
    var ingestError: String?

    // MARK: - Brain / settings
    var autonomy: AutonomyTier = .draft
    var provider: LLMProviderKind = .anthropic
    var hasAPIKey: Bool = false
    var maskedKey: String = ""

    // MARK: - Services
    let keychain = KeychainService()
    let speech = SpeechRecognizer()
    let auth = GoogleAuth()
    var llm: LLMProvider

    var isAuthenticated: Bool { auth.currentUser != nil }
    var googleConfigured: Bool { Config.isGoogleConfigured }
    /// First-run guard: show onboarding on launch unless the user has signed in
    /// or explicitly skipped to the preview. Surfaces a clear "OAuth not configured"
    /// banner when the developer hasn't filled in Config.swift yet.
    var showOnboarding: Bool { !isAuthenticated && !skippedOnboarding }
    var skippedOnboarding: Bool = false

    init() {
        let bo = SeedData.boardObligation
        let dv = SeedData.devonObligation
        let ll = SeedData.landlordObligation
        self.obligations = [bo, dv, ll]
        self.handled = SeedData.handledItems
        self.ledger = SeedData.ledger
        self.llm = MockLLMProvider()
        loadAPIKey()

        // Launch args for screenshots / deep links:
        //   -initialTab brief|queue|ledger|brain
        //   -openVoice 1
        //   -skipOnboarding 1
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
        if args.contains("-skipOnboarding") { skippedOnboarding = true }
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
        let firstName = auth.currentUser?.givenName ?? "Maya"
        return "\(part), \(firstName)."
    }

    var briefNarrative: AttributedString {
        let filed = handled.count
        let drafted = obligations.filter { $0.state == .drafted }.count
        let needs = obligations.filter { $0.state == .needsYou }.count
        let inboxTotal = filed + drafted + needs

        let opening: String
        switch dataSource {
        case .preview: opening = "Nine landed overnight."
        case .gmail:
            if inboxTotal == 0 { opening = "Inbox is quiet." }
            else { opening = "\(spelled(inboxTotal).capitalized) landed since last check." }
        }

        var s = AttributedString(opening + " I filed ")
        s.foregroundColor = ChiefColors.bodySerif
        s += highlighted("\(spelled(filed))")
        s += plain(", drafted ")
        s += highlighted("\(spelled(drafted)) repl\(drafted == 1 ? "y" : "ies")")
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
        if n <= 10 { return ["zero","one","two","three","four","five","six","seven","eight","nine","ten"][n] }
        return "\(n)"
    }

    var needsYouCount: Int { obligations.filter { $0.state == .needsYou }.count }
    var draftedCount: Int  { obligations.filter { $0.state == .drafted }.count }
    var primaryDecision: Obligation? { obligations.first { $0.state == .needsYou } }
    var draftedObligations: [Obligation] { obligations.filter { $0.state == .drafted } }
    var owedToYou: [LedgerEntry] { ledger.filter { $0.direction == .owedToYou && !$0.closed } }
    var youOwe: [LedgerEntry]    { ledger.filter { $0.direction == .youOwe && !$0.closed } }

    // MARK: - Toasts / celebration

    func showToast(_ text: String, check: Bool = false) {
        toast = ToastMessage(text: text, check: check)
    }

    func celebrate(_ text: String, count: Int = 16) {
        confetti.burst(count: count)
        showToast(text, check: true)
    }

    // MARK: - Draft paths
    //
    // v1 is drafts-only: every "Send" button actually saves a draft into the user's
    // Gmail Drafts folder. The user reviews and sends from Gmail. Nothing leaves
    // the account from the app itself. (Spec §8 — Tier-1 default autonomy.)

    /// Save the decision reply as a draft in Gmail.
    func sendDecisionReply(_ obligationID: UUID, body: String) {
        guard let idx = obligations.firstIndex(where: { $0.id == obligationID }) else { return }
        let ob = obligations[idx]

        Task { [weak self] in
            guard let self else { return }
            await self.performSaveDraft(obligation: ob, body: body)
        }
    }

    /// Save a drafted-row reply as a Gmail draft.
    func sendDraftedObligation(_ obligationID: UUID, body: String? = nil) {
        guard let idx = obligations.firstIndex(where: { $0.id == obligationID }) else { return }
        let ob = obligations[idx]
        let text = body ?? ob.draft?.body ?? ""

        Task { [weak self] in
            guard let self else { return }
            await self.performSaveDraft(obligation: ob, body: text)
        }
    }

    private func performSaveDraft(obligation: Obligation, body: String) async {
        // Live path: create a real Gmail draft
        if let threadID = obligation.gmailThreadID, isAuthenticated {
            do {
                let client = GmailClient(accessTokenProvider: { try await self.auth.freshAccessToken() })
                _ = try await client.createDraft(
                    to: obligation.recipientEmails.isEmpty
                        ? obligation.participants.compactMap { $0.email }
                        : obligation.recipientEmails,
                    from: auth.currentUser?.email ?? "",
                    subject: obligation.draft?.subject ?? "Re: " + obligation.title,
                    body: body,
                    inReplyTo: obligation.inReplyToHeader,
                    references: obligation.referencesHeader,
                    threadId: threadID
                )
                await markHandled(obligation.id, toast: "Draft saved to Gmail · review and send there")
                // Re-ingest soon so the thread reflects the new state
                Task { try? await self.refreshGmail() }
            } catch {
                showToast("Couldn’t save draft: \(error.localizedDescription)")
            }
            return
        }

        // Preview path: no Gmail connection, just update local state.
        await markHandled(obligation.id, toast: "Draft saved · open Gmail to send (preview mode)")
    }

    private func markHandled(_ id: UUID, toast: String) async {
        guard let idx = obligations.firstIndex(where: { $0.id == id }) else { return }
        withAnimation(ChiefAnim.decision) {
            obligations[idx].state = .handled
        }
        if let lidx = ledger.firstIndex(where: { $0.person == obligations[idx].participants.first }) {
            closeLedger(ledger[lidx].id)
        }
        celebrate(toast)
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
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 650_000_000)
            withAnimation(.easeOut(duration: 0.45)) {
                ledger.removeAll { $0.id == id }
                closedToday += 1
            }
        }
    }

    // MARK: - Auth + ingest

    func bootstrap() async {
        await auth.restorePreviousSignInIfAvailable()
        if isAuthenticated {
            try? await refreshGmail()
        }
    }

    func signIn() async {
        do {
            try await auth.signIn()
            try await refreshGmail()
        } catch {
            ingestError = error.localizedDescription
            showToast(error.localizedDescription)
        }
    }

    func signOut() {
        auth.signOut()
        // Drop back to seeded preview data so the UI never looks broken.
        dataSource = .preview
        obligations = [SeedData.boardObligation, SeedData.devonObligation, SeedData.landlordObligation]
        ledger = SeedData.ledger
        handled = SeedData.handledItems
        showToast("Signed out", check: true)
    }

    func refreshGmail() async throws {
        guard isAuthenticated else { return }
        ingestInFlight = true
        defer { ingestInFlight = false }

        let client = GmailClient(accessTokenProvider: { try await self.auth.freshAccessToken() })
        let ingest = Ingestion(gmail: client, myEmail: auth.currentUser?.email)
        let result = try await ingest.run(maxThreads: 25)

        withAnimation(.easeOut(duration: 0.4)) {
            obligations = result.obligations
            ledger = result.ledger
            handled = result.handled
            dataSource = .gmail
        }
        lastIngestAt = Date()
        ingestError = nil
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
