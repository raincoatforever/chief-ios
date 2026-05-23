import Foundation
import SwiftUI

/// Converts Gmail data into our domain models (Obligation + LedgerEntry).
///
/// The spec (§6) calls for a nano-model classifier deciding category/stakes/intent per message,
/// then clustering into obligations. That's a big follow-up. For v1-real we do a *heuristic*
/// derivation that's good enough to feel real:
///
///   - one Obligation per Gmail thread that needs you (last message is from someone else)
///   - state = .needsYou when the most recent message is incoming and unread
///   - "You owe" ledger entry when the last message is incoming and >0 hours old
///   - "Owed to you" ledger entry when the last message is from you and >48h old
///   - "Handled" log = recent threads that aren't actionable (Promotions, Updates, etc.)
///
/// Replace `Ingestion.run(...)` with a real classifier (LLMProvider.classify) when ready.
struct Ingestion {

    struct Result {
        var obligations: [Obligation]
        var ledger: [LedgerEntry]
        var handled: [HandledItem]
        var totalNew: Int
    }

    let gmail: GmailClient
    let myEmail: String?
    let myName: String?
    let llm: LLMProvider
    /// Gmail thread IDs the user has explicitly dismissed in-app.
    /// We skip them entirely on the next ingest — they never re-enter the queue or ledger.
    let dismissedThreadIDs: Set<String>

    func run(maxThreads: Int = 25) async throws -> Result {
        let allSummaries = try await gmail.listInboxThreads(maxResults: maxThreads)
        // Drop anything the user has explicitly dismissed — they don't want to see it again.
        let summaries = allSummaries.filter { !dismissedThreadIDs.contains($0.id) }

        // Fetch threads in fixed-size parallel batches (Swift 6 strict-concurrency-safe).
        let batchSize = 4
        var details: [GmailClient.ThreadDetail] = []
        details.reserveCapacity(summaries.count)
        var i = 0
        while i < summaries.count {
            let slice = Array(summaries[i..<min(i + batchSize, summaries.count)])
            try await withThrowingTaskGroup(of: GmailClient.ThreadDetail.self) { group in
                for item in slice {
                    let id = item.id
                    let client = gmail
                    group.addTask { try await client.getThread(id: id) }
                }
                for try await detail in group {
                    details.append(detail)
                }
            }
            i += batchSize
        }

        var obligations: [Obligation] = []
        var ledger: [LedgerEntry] = []
        var handled: [HandledItem] = []

        let now = Date()

        for thread in details {
            let messages = thread.messages
                .map { MimeParser.parse($0, myEmail: myEmail) }
                .sorted { $0.date < $1.date }
            guard let last = messages.last, let first = messages.first else { continue }

            // Identify the "other party" (anyone not me).
            let participants = uniqueParticipants(in: messages, myEmail: myEmail)

            if last.isFromMe {
                // I spoke last — am I waiting for them?
                let hours = now.timeIntervalSince(last.date) / 3600
                if hours > 48 {
                    ledger.append(LedgerEntry(
                        id: UUID(),
                        direction: .owedToYou,
                        person: participants.first ?? Self.personFromEmail(last.to.first ?? "—"),
                        title: "\(participants.first?.name.shortFirst() ?? "Them") — \(first.subject.trimSubject())",
                        detail: "You replied \(relativeHumanDays(hours: hours)) · no reply",
                        isWarning: hours > 96,
                        hasDraft: false,
                        actionLabel: "Chase",
                        dueDate: nil,
                        openedAt: last.date
                    ))
                }
                // Not actionable for the user; quietly handled.
                handled.append(HandledItem(icon: "tray.and.arrow.up",
                                           text: "Sent reply on \"\(first.subject.trimSubject().truncated(40))\""))
            } else {
                // Last message is incoming → an open thread.
                // Step 1: heuristic — is this automated/bulk mail?
                let automated = isAutomated(messages: messages)

                let stakes = inferStakes(messages: messages, subject: first.subject)
                let summary = "Last message from \(last.fromName.shortFirst()) · \(relativeHumanDays(hours: now.timeIntervalSince(last.date) / 3600))"
                let context = buildContext(messages: messages, myEmail: myEmail)

                let toEmails = participants.compactMap { p in p.email }
                let recipient = participants.first?.email ?? last.fromEmail

                let draft = Draft(
                    to: participants,
                    subject: replySubject(for: first.subject),
                    body: ""
                )

                // Default: personal / needsYou. Automated mail gets pre-classified out of the Queue.
                let initialCategory: ObligationCategory = automated ? .notification : .personal
                let initialState: ObligationState = automated ? .watching : .needsYou

                let ob = Obligation(
                    id: UUID(),
                    title: first.subject.trimSubject(),
                    summary: summary,
                    context: context,
                    stakes: stakes,
                    state: initialState,
                    category: initialCategory,
                    recommendation: nil,
                    draft: draft,
                    participants: participants,
                    messages: messages.map { Self.toDomainMessage($0) },
                    createdAt: last.date,
                    gmailThreadID: thread.id,
                    inReplyToHeader: last.messageID,
                    referencesHeader: buildReferencesChain(last: last),
                    recipientEmails: toEmails.isEmpty ? [recipient] : toEmails
                )
                obligations.append(ob)

                // Ledger is rebuilt *after* enrichment from category=.personal items only,
                // so we don't add anything here. See buildLedger(...) below.
            }
        }

        // Stable, intuitive ordering: most recent decisions first.
        obligations.sort { ($0.createdAt) > ($1.createdAt) }

        // --- LLM enrichment ---------------------------------------------------------
        // Ask the configured LLM to read each thread and propose:
        //   - category (personal / heads_up / notification) — overrides the heuristic
        //   - stakes
        //   - one-line recommendation
        //   - a draft reply in the user's voice (lands on the decision card)
        // MockLLMProvider returns nil here → heuristics stand. OpenAI populates everything.
        obligations = await enrich(obligations)

        // Build the ledger from the *final* obligations, not from the heuristic guess.
        // - Only LLM-personal threads count as "you owe a reply"
        // - Deduped by sender so a chatty thread / multiple invites don't carpet the ledger
        ledger.append(contentsOf: buildLedger(from: obligations, now: now))
        ledger.sort { $0.openedAt > $1.openedAt }

        return Result(
            obligations: obligations,
            ledger: ledger,
            handled: Array(handled.prefix(8)),
            totalNew: details.count
        )
    }

    // MARK: - Ledger derivation (post-enrichment)

    private func buildLedger(from obligations: [Obligation], now: Date) -> [LedgerEntry] {
        // Group inbound personal obligations by sender email. Keep the most recent per person,
        // and tack a "+N more" hint onto detail when a sender has multiple open threads.
        let inbound = obligations.filter {
            $0.category == .personal &&
            $0.state == .needsYou &&
            $0.gmailThreadID != nil
        }

        var bySender: [String: [Obligation]] = [:]
        for ob in inbound {
            let key = ob.participants.first?.email?.lowercased() ?? ob.title.lowercased()
            bySender[key, default: []].append(ob)
        }

        var entries: [LedgerEntry] = []
        for (_, group) in bySender {
            // Most recent first within a sender.
            let sorted = group.sorted { $0.createdAt > $1.createdAt }
            guard let primary = sorted.first else { continue }
            let person = primary.participants.first ?? Self.personFromEmail(primary.recipientEmails.first ?? "—")
            let hoursOld = now.timeIntervalSince(primary.createdAt) / 3600

            let displayTitle: String
            if sorted.count > 1 {
                displayTitle = "\(person.name.shortFirst()) — \(sorted.count) open threads"
            } else {
                displayTitle = "\(person.name.shortFirst()) — \(primary.title.truncated(42))"
            }

            entries.append(LedgerEntry(
                id: UUID(),
                direction: .youOwe,
                person: person,
                title: displayTitle,
                detail: "Asked \(relativeHumanDays(hours: hoursOld))",
                isWarning: hoursOld > 72,
                hasDraft: !(primary.draft?.body.isEmpty ?? true),
                actionLabel: "Review",
                dueDate: nil,
                openedAt: primary.createdAt
            ))
        }
        // Cap to keep the ledger scannable.
        return Array(entries.sorted { $0.openedAt > $1.openedAt }.prefix(8))
    }

    // MARK: - LLM enrichment

    private func enrich(_ obligations: [Obligation]) async -> [Obligation] {
        let batchSize = 4
        var enriched = obligations
        var i = 0

        // Pre-build the automated hint per obligation from the raw thread.
        // We use the heuristic result we already computed during construction:
        // anything that ingested as .notification was flagged by isAutomated.
        let automatedSet: Set<UUID> = Set(obligations
            .filter { $0.category == .notification }
            .map { $0.id })

        while i < enriched.count {
            let end = min(i + batchSize, enriched.count)
            let slice = Array(enriched[i..<end])

            let results: [(UUID, ThreadAnalysis?)] = await withTaskGroup(of: (UUID, ThreadAnalysis?).self) { group in
                for ob in slice {
                    // Skip already-handled (outbound) threads.
                    guard ob.state != .handled else {
                        group.addTask { (ob.id, nil) }
                        continue
                    }
                    let input = ThreadAnalysisInput(
                        subject: ob.title,
                        messages: ob.messages.map {
                            ThreadAnalysisInput.Msg(
                                from: $0.from.name,
                                body: $0.body,
                                isFromMe: $0.from.email.map { $0.caseInsensitiveCompare(myEmail ?? "") == .orderedSame } ?? false
                            )
                        },
                        myName: myName,
                        myEmail: myEmail,
                        likelyAutomated: automatedSet.contains(ob.id)
                    )
                    let provider = llm
                    group.addTask {
                        let result = await provider.analyzeThread(input)
                        return (ob.id, result)
                    }
                }
                var out: [(UUID, ThreadAnalysis?)] = []
                for await pair in group { out.append(pair) }
                return out
            }

            for (id, analysis) in results {
                guard let analysis,
                      let idx = enriched.firstIndex(where: { $0.id == id }) else { continue }
                enriched[idx].stakes = analysis.stakesDomain
                // LLM verdict on category overrides the heuristic (promotes Stripe payment-failed
                // from .notification → .headsUp; demotes a chatty list owner from .personal → .notification).
                enriched[idx].category = analysis.categoryDomain
                // State follows category: personal stays as-is (needsYou); automated -> watching.
                if analysis.categoryDomain != .personal {
                    enriched[idx].state = .watching
                }
                if !analysis.recommendation.isEmpty {
                    enriched[idx].recommendation = analysis.recommendation
                }
                if !analysis.draft.isEmpty {
                    var d = enriched[idx].draft ?? Draft(to: enriched[idx].participants,
                                                         subject: enriched[idx].draft?.subject,
                                                         body: "")
                    d.body = analysis.draft
                    enriched[idx].draft = d
                }
                if let t = analysis.title, !t.isEmpty {
                    enriched[idx].title = t
                }
            }

            i += batchSize
        }
        return enriched
    }

    // MARK: - Helpers

    private func uniqueParticipants(in messages: [ParsedMessage], myEmail: String?) -> [Person] {
        var seen = Set<String>()
        var people: [Person] = []
        for m in messages where !m.isFromMe {
            let key = m.fromEmail.lowercased()
            if key.isEmpty || seen.contains(key) { continue }
            seen.insert(key)
            people.append(Self.personFrom(name: m.fromName, email: m.fromEmail))
        }
        return people
    }

    /// Header-driven automation detection. Anything matching skips the Queue.
    /// - `List-Unsubscribe` / `List-Id` headers — RFC 8058, present on essentially all bulk mail
    /// - `Auto-Submitted: auto-generated|auto-replied` — RFC 3834
    /// - `Precedence: bulk|list|junk` — historical mailing-list / marketing convention
    /// - sender pattern noreply / no-reply / notifications / mailer-daemon / donotreply
    private func isAutomated(messages: [ParsedMessage]) -> Bool {
        for m in messages where !m.isFromMe {
            if m.hasListUnsubscribe { return true }
            if let auto = m.autoSubmitted?.lowercased(), auto.contains("auto-") { return true }
            if let p = m.precedence?.lowercased(),
               ["bulk", "list", "junk"].contains(p) { return true }
            let local = m.fromEmail.split(separator: "@").first.map(String.init)?.lowercased() ?? ""
            if local.contains("noreply") || local.contains("no-reply")
                || local.contains("donotreply") || local.contains("do-not-reply")
                || local.contains("notifications") || local == "mailer-daemon"
                || local.hasPrefix("notify") || local.hasPrefix("alerts")
                || local.hasPrefix("billing") || local.hasPrefix("invoices") {
                return true
            }
        }
        return false
    }

    private func inferStakes(messages: [ParsedMessage], subject: String) -> Stakes {
        let s = subject.lowercased()
        if s.contains("urgent") || s.contains("asap") || s.contains("contract") || s.contains("board") {
            return .high
        }
        return messages.count > 2 ? .medium : .low
    }

    private func buildContext(messages: [ParsedMessage], myEmail: String?) -> String {
        let last = messages.last!
        let inboundCount = messages.filter { !$0.isFromMe }.count
        let participants = Set(messages.filter { !$0.isFromMe }.map { $0.fromName })
        let who = participants.sorted().joined(separator: ", ")
        let snippet = last.snippet.isEmpty
            ? String(last.bodyText.prefix(180))
            : last.snippet
        return "\(inboundCount) message\(inboundCount == 1 ? "" : "s") in this thread from \(who). Latest: \"\(snippet)\""
    }

    private func buildReferencesChain(last: ParsedMessage) -> String {
        var chain = last.references
        if let m = last.messageID { chain.append(m) }
        return chain.joined(separator: " ")
    }

    private func replySubject(for subject: String) -> String {
        let trimmed = subject.trimmingCharacters(in: .whitespaces)
        if trimmed.lowercased().hasPrefix("re:") { return trimmed }
        return "Re: " + trimmed
    }

    private func relativeHumanDays(hours: Double) -> String {
        if hours < 1 { return "just now" }
        if hours < 24 { return "\(Int(hours))h ago" }
        let days = Int(hours / 24)
        return "\(days) day\(days == 1 ? "" : "s") ago"
    }

    // MARK: - Person mapping

    static func personFrom(name: String, email: String) -> Person {
        Person(
            name: name.isEmpty ? email : name,
            email: email,
            initials: initials(name: name, email: email),
            avatarHex: avatarHex(for: email)
        )
    }

    static func personFromEmail(_ email: String) -> Person {
        personFrom(name: "", email: email)
    }

    static func initials(name: String, email: String) -> String {
        let basis = name.isEmpty ? email : name
        let parts = basis.split(whereSeparator: { " ._-@".contains($0) })
        let letters = parts.prefix(2).compactMap { $0.first.map(String.init) }.joined()
        return letters.isEmpty ? "?" : letters.uppercased()
    }

    static func avatarHex(for email: String) -> UInt32 {
        // Stable hash → one of a curated palette.
        let palette: [UInt32] = [0x436B62, 0x7A5B3A, 0x3A4A7A, 0x8A4A3A, 0x5A6E3A, 0x6B3A7A, 0x3A6E7A]
        var h: UInt32 = 5381
        for u in email.unicodeScalars { h = (h &* 33) &+ u.value }
        return palette[Int(h % UInt32(palette.count))]
    }

    static func toDomainMessage(_ p: ParsedMessage) -> Message {
        Message(
            from: personFrom(name: p.fromName, email: p.fromEmail),
            subject: p.subject,
            preview: p.snippet,
            body: p.bodyText,
            sentAt: p.date
        )
    }
}

private extension String {
    func trimSubject() -> String {
        var s = self.trimmingCharacters(in: .whitespaces)
        while s.lowercased().hasPrefix("re:") || s.lowercased().hasPrefix("fwd:") {
            s = String(s.dropFirst(s.lowercased().hasPrefix("fwd:") ? 4 : 3)).trimmingCharacters(in: .whitespaces)
        }
        return s.isEmpty ? "(no subject)" : s
    }
    func truncated(_ n: Int) -> String {
        count > n ? String(prefix(n - 1)) + "…" : self
    }
    func shortFirst() -> String {
        split(separator: " ").first.map(String.init) ?? self
    }
}
