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

    /// Gmail thread IDs the user has explicitly dismissed. Persisted across launches so
    /// noisy senders don't keep coming back to the queue / ledger on every ingest.
    private(set) var dismissedThreadIDs: Set<String> = []
    private let dismissedKey = "chief.dismissedThreadIDs.v1"

    // MARK: - Brain / settings
    var autonomy: AutonomyTier = .draft
    var provider: LLMProviderKind = .openai
    var hasAPIKey: Bool = false
    var maskedKey: String = ""
    var keyValidationMessage: String? = nil
    var keyValidationOK: Bool = false
    var validatingKey: Bool = false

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
        loadDismissed()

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
        let notif = notificationCount + handled.count   // both buckets contribute to "filed quietly"
        let heads = headsUpCount
        let drafted = draftedCount
        let needs = needsYouCount
        let inboxTotal = notif + drafted + needs + heads

        let opening: String
        switch dataSource {
        case .preview:
            opening = "Nine landed overnight."
        case .gmail:
            if inboxTotal == 0 { opening = "Inbox is quiet." }
            else { opening = "\(spelled(inboxTotal).capitalized) landed since last check." }
        }

        var s = AttributedString(opening + " I filed ")
        s.foregroundColor = ChiefColors.bodySerif
        s += highlighted("\(spelled(notif)) notification\(notif == 1 ? "" : "s")")
        s += plain(" quietly")
        if drafted > 0 {
            s += plain(", drafted ")
            s += highlighted("\(spelled(drafted)) repl\(drafted == 1 ? "y" : "ies")")
            s += plain(" in your voice")
        }
        if heads > 0 {
            s += plain(", flagged ")
            s += highlighted("\(spelled(heads)) thing\(heads == 1 ? "" : "s")")
            s += plain(heads == 1 ? " for your attention" : " for your attention")
        }
        s += plain(", and ")
        if needs == 0 {
            s += highlighted("nothing")
            s += plain(" needs you right now.")
        } else {
            s += plain("there’s ")
            s += highlighted("\(spelled(needs)) thing\(needs == 1 ? "" : "s")")
            s += plain(" only you can decide.")
        }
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

    // Queue is for human decisions only — automated mail never appears here.
    var needsYouCount: Int    { obligations.filter { $0.state == .needsYou && $0.category == .personal }.count }
    var draftedCount: Int     { obligations.filter { $0.state == .drafted }.count }
    var primaryDecision: Obligation? {
        obligations.first { $0.state == .needsYou && $0.category == .personal }
    }
    var draftedObligations: [Obligation] { obligations.filter { $0.state == .drafted } }

    // New Brief buckets:
    var headsUpObligations: [Obligation]    { obligations.filter { $0.category == .headsUp } }
    var notificationObligations: [Obligation] { obligations.filter { $0.category == .notification } }
    var headsUpCount: Int       { headsUpObligations.count }
    var notificationCount: Int  { notificationObligations.count }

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

    // MARK: - Dismiss
    //
    // "I don't care about this thread; never bring it back." Persists the Gmail thread ID
    // so it's filtered at the next ingest too.

    func dismissObligation(_ id: UUID) {
        guard let idx = obligations.firstIndex(where: { $0.id == id }) else { return }
        let target = obligations[idx]
        if let tid = target.gmailThreadID {
            dismissedThreadIDs.insert(tid)
            saveDismissed()
        }
        let targetPerson = target.participants.first
        withAnimation(ChiefAnim.decision) {
            obligations.removeAll { $0.id == id }
            // Also pull any ledger entries that were derived from the same sender.
            if let p = targetPerson {
                ledger.removeAll { $0.person == p }
            }
        }
        showToast("Dismissed · won’t bring it back", check: true)
    }

    func dismissLedgerEntry(_ id: UUID) {
        guard let idx = ledger.firstIndex(where: { $0.id == id }) else { return }
        let entry = ledger[idx]
        // If the entry maps to an obligation with a Gmail thread, persist the dismissal so
        // it doesn't reappear on the next ingest.
        if let ob = obligations.first(where: { $0.participants.first == entry.person }),
           let tid = ob.gmailThreadID {
            dismissedThreadIDs.insert(tid)
            saveDismissed()
        }
        withAnimation(.easeOut(duration: 0.4)) {
            ledger.removeAll { $0.id == id }
        }
        showToast("Dismissed", check: true)
    }

    private func loadDismissed() {
        if let arr = UserDefaults.standard.array(forKey: dismissedKey) as? [String] {
            dismissedThreadIDs = Set(arr)
        }
    }

    private func saveDismissed() {
        UserDefaults.standard.set(Array(dismissedThreadIDs), forKey: dismissedKey)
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
        let ingest = Ingestion(
            gmail: client,
            myEmail: auth.currentUser?.email,
            myName: auth.currentUser?.givenName ?? auth.currentUser?.displayName,
            llm: llm,
            dismissedThreadIDs: dismissedThreadIDs
        )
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
    //
    // Save → store in Keychain → validate against the provider so the user gets real
    // feedback ("Verified", or the provider's actual error). Without this you'd only
    // discover a bad key on the next ingest.

    func saveAPIKey(_ raw: String) async {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        try? keychain.set(trimmed, for: KeychainService.apiKeyKey)
        hasAPIKey = true
        maskedKey = mask(trimmed)
        rebuildLLM(with: trimmed)
        await validateKey(trimmed)
    }

    func validateCurrentKey() async {
        guard let k = try? keychain.get(KeychainService.apiKeyKey), !k.isEmpty else { return }
        await validateKey(k)
    }

    private func validateKey(_ key: String) async {
        validatingKey = true
        keyValidationMessage = nil
        let result: KeyValidation
        switch provider {
        case .openai:    result = await OpenAILLMProvider.validate(key: key)
        case .anthropic: result = KeyValidation(ok: true, message: "Saved (Anthropic key not auto-verified in v1).")
        case .mock:      result = KeyValidation(ok: true, message: "Mock provider — no key needed.")
        }
        validatingKey = false
        keyValidationOK = result.ok
        keyValidationMessage = result.message
        showToast(result.ok ? "Key verified ✓" : "Key rejected", check: result.ok)
    }

    func clearAPIKey() {
        try? keychain.remove(KeychainService.apiKeyKey)
        hasAPIKey = false
        maskedKey = ""
        keyValidationMessage = nil
        keyValidationOK = false
        llm = MockLLMProvider()
        showToast("Key removed · running on mock", check: true)
    }

    private func loadAPIKey() {
        if let k = try? keychain.get(KeychainService.apiKeyKey), !k.isEmpty {
            hasAPIKey = true
            maskedKey = mask(k)
            rebuildLLM(with: k)
            // Quietly re-validate in the background so the UI shows live status.
            Task { await validateKey(k) }
        }
    }

    private func mask(_ key: String) -> String {
        // "sk-···· abcd" — first 3 + last 4 with a redaction in between.
        if key.count <= 8 { return String(repeating: "•", count: key.count) }
        let head = String(key.prefix(3))
        let tail = String(key.suffix(4))
        return "\(head)···· \(tail)"
    }

    private func rebuildLLM(with key: String) {
        switch provider {
        case .openai:    llm = OpenAILLMProvider(apiKey: key)
        case .anthropic: llm = AnthropicLLMProvider(apiKey: key)
        case .mock:      llm = MockLLMProvider()
        }
    }

    func setProvider(_ kind: LLMProviderKind) {
        provider = kind
        if let k = try? keychain.get(KeychainService.apiKeyKey), !k.isEmpty {
            rebuildLLM(with: k)
            Task { await validateKey(k) }
        } else {
            llm = MockLLMProvider()
            keyValidationMessage = nil
            keyValidationOK = false
        }
    }
}
