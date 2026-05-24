import Foundation

/// OpenAI Chat Completions adapter.
///
/// One model handles both jobs in v1 — `gpt-4o-mini` is the sweet spot of cost/quality
/// for short structured outputs and tone-matching drafts. The spec's tiered nano/mini/full
/// routing (§6) is the natural follow-up; everything here goes through one model.
struct OpenAILLMProvider: LLMProvider {
    let apiKey: String
    var draftModel: String = "gpt-4o-mini"
    var analyzeModel: String = "gpt-4o-mini"
    var organizationID: String? = nil

    private static let base = URL(string: "https://api.openai.com/v1")!

    // MARK: - Polish

    func polish(rough: String, context: String, recipient: String, fallback: String) async -> String {
        let system = """
        You are Chief, an executive assistant drafting an email on behalf of Maya, a busy startup founder. Her voice is warm but direct, concise, and free of corporate fluff; she signs off "— M" or "Maya".
        Return ONLY the email body — no subject line, no preamble, no surrounding quotation marks.
        """
        let user = """
        Context: \(context)

        Maya dictated this out loud — it is rough and may ramble: "\(rough)"

        Write the finished email body she can send right now. Keep it tight and natural. Preserve every specific (times, names, decisions). Invent nothing.
        """
        let messages: [[String: Any]] = [
            ["role": "system", "content": system],
            ["role": "user", "content": user],
        ]
        let body: [String: Any] = [
            "model": draftModel,
            "messages": messages,
            "temperature": 0.5,
            "max_tokens": 600,
        ]
        do {
            let data = try await post(path: "chat/completions", json: body)
            return Self.extractContent(from: data)?.trim() ?? fallback
        } catch {
            return fallback
        }
    }

    // MARK: - Analyze thread

    func analyzeThread(_ input: ThreadAnalysisInput) async -> ThreadAnalysis? {
        let me = input.myName ?? input.myEmail ?? "Me"
        let convo = input.messages.suffix(8).map {
            "\($0.isFromMe ? "Me (\(me))" : $0.from): \($0.body.prefix(900))"
        }.joined(separator: "\n\n---\n\n")

        let automatedHint = input.likelyAutomated
            ? "Headers strongly suggest this is automated (List-Unsubscribe / Auto-Submitted / noreply sender)."
            : "Headers suggest this is human-written, but verify from the content."

        let system = """
        You are Chief, an executive assistant reading \(me)'s email and deciding where each thread belongs.

        Triage first, then enrich. Return strict JSON with this shape:
          {
            "category": "personal" | "heads_up" | "notification",
            "stakes":   "low" | "medium" | "high",
            "recommendation": "one sentence — what should they do (or know)?",
            "draft":    "a reply in their voice, ready to send. EMPTY STRING for heads_up and notification — they don't reply to those.",
            "title":    "short action-oriented title, ≤8 words, or empty string"
          }

        Category rules — this is the most important decision:
          • "personal"     — a human is writing to \(me) personally; a reply is plausibly owed.
                             Examples: a coworker asking a question, a client following up, an intro request.
          • "heads_up"     — automated BUT \(me) should know. Surfaces prominently in the brief, never in the queue.
                             Examples: a pending bill, a payment failure, a security alert, a contract about to expire,
                             a flight delay, a deadline reminder, an account-suspension warning.
          • "notification" — automated and low-priority. Quietly filed; \(me) won't reply.
                             Examples: GitHub PR / Jira / Linear / Slack digest emails, newsletters, marketing,
                             receipts for routine purchases, calendar event reminders, "your weekly summary" mail,
                             social-media notifications, automated CI failures from a side project.

        Stakes rule (within whichever category): high = money, legal, time-sensitive, key relationships;
        medium = work-relevant but not urgent; low = informational only.

        Voice rules for "draft" (personal only): warm, direct, concise, no corporate fluff.
        Sign off "— M" unless context demands more formal. Preserve specifics (times, names, decisions).
        Invent nothing — if a detail isn't in the thread, leave a placeholder or ask.

        \(automatedHint)

        Return ONLY valid JSON. No prose, no markdown, no code fences.
        """
        let user = """
        Subject: \(input.subject)

        Thread (most recent last):
        \(convo)
        """
        let body: [String: Any] = [
            "model": analyzeModel,
            "messages": [
                ["role": "system", "content": system],
                ["role": "user", "content": user],
            ],
            "temperature": 0.4,
            "max_tokens": 700,
            "response_format": ["type": "json_object"],
        ]
        do {
            let data = try await post(path: "chat/completions", json: body)
            guard let text = Self.extractContent(from: data) else { return nil }
            guard let json = text.data(using: .utf8) else { return nil }
            return try JSONDecoder().decode(ThreadAnalysis.self, from: json)
        } catch {
            return nil
        }
    }

    // MARK: - Key validation

    /// Verifies the key by listing models. Returns ok=true on 200, with a human-readable
    /// reason from the provider on failure. Used by the API key sheet to give the user
    /// real feedback instead of "we'll find out the next time you ingest."
    static func validate(key: String) async -> KeyValidation {
        let url = base.appendingPathComponent("models")
        var req = URLRequest(url: url)
        req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        req.timeoutInterval = 12

        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            guard let http = response as? HTTPURLResponse else {
                return KeyValidation(ok: false, message: "Unexpected response from OpenAI")
            }
            if http.statusCode == 200 {
                return KeyValidation(ok: true, message: "Verified — key is live")
            }
            // OpenAI returns { "error": { "message": "...", "type": "...", "code": "..." } }
            if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let err = obj["error"] as? [String: Any],
               let msg = err["message"] as? String {
                return KeyValidation(ok: false, message: msg)
            }
            return KeyValidation(ok: false, message: "OpenAI returned HTTP \(http.statusCode)")
        } catch {
            return KeyValidation(ok: false, message: error.localizedDescription)
        }
    }

    // MARK: - HTTP

    private func post(path: String, json: [String: Any]) async throws -> Data {
        let url = Self.base.appendingPathComponent(path)
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        if let organizationID { req.setValue(organizationID, forHTTPHeaderField: "OpenAI-Organization") }
        req.httpBody = try JSONSerialization.data(withJSONObject: json)
        req.timeoutInterval = 45

        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            let snippet = String(data: data, encoding: .utf8) ?? ""
            throw NSError(domain: "OpenAI", code: http.statusCode,
                          userInfo: [NSLocalizedDescriptionKey: "OpenAI \(http.statusCode): \(snippet.prefix(200))"])
        }
        return data
    }

    /// Pulls the first message text out of a chat-completions response.
    private static func extractContent(from data: Data) -> String? {
        guard
            let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let choices = obj["choices"] as? [[String: Any]],
            let first = choices.first,
            let msg = first["message"] as? [String: Any],
            let content = msg["content"] as? String
        else { return nil }
        return content
    }
}

private extension String {
    func trim() -> String {
        trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "\"“”"))
    }
}
