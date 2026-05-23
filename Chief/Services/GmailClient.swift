import Foundation

/// Minimal Gmail REST client. Covers what v1 needs:
///   - list threads in INBOX
///   - get a thread (its messages, headers, body)
///   - send a reply (RFC822 MIME, threaded via In-Reply-To + References)
/// Pagination, drafts, labels, attachments, watch-on-push: out of scope for v1.
struct GmailClient: Sendable {
    let accessTokenProvider: @Sendable () async throws -> String
    private let base = URL(string: "https://gmail.googleapis.com/gmail/v1/users/me")!
    private let session: URLSession = .shared

    // MARK: - List

    struct ThreadListItem: Decodable, Identifiable {
        let id: String
        let snippet: String?
        let historyId: String?
    }

    /// Latest threads in the INBOX. `q` lets the caller scope (`-category:promotions -category:social`).
    func listInboxThreads(maxResults: Int = 25,
                          q: String = "in:inbox -category:promotions -category:social -category:updates") async throws -> [ThreadListItem] {
        var comps = URLComponents(url: base.appendingPathComponent("threads"), resolvingAgainstBaseURL: false)!
        comps.queryItems = [
            URLQueryItem(name: "maxResults", value: String(maxResults)),
            URLQueryItem(name: "q", value: q),
        ]
        struct Resp: Decodable { let threads: [ThreadListItem]? }
        let r: Resp = try await get(url: comps.url!)
        return r.threads ?? []
    }

    // MARK: - Get thread

    struct ThreadDetail: Decodable {
        let id: String
        let messages: [RawMessage]
    }

    struct RawMessage: Decodable {
        let id: String
        let threadId: String
        let labelIds: [String]?
        let snippet: String?
        let internalDate: String?
        let payload: Payload?
    }

    struct Payload: Decodable {
        let mimeType: String?
        let headers: [Header]?
        let body: Body?
        let parts: [Payload]?
    }

    struct Header: Decodable {
        let name: String
        let value: String
    }

    struct Body: Decodable {
        let size: Int?
        let data: String?
        let attachmentId: String?
    }

    func getThread(id: String) async throws -> ThreadDetail {
        let url = base.appendingPathComponent("threads/\(id)")
        return try await get(url: url)
    }

    // MARK: - Draft (v1 is drafts-only — nothing leaves the account from the app)

    /// Saves `body` to the user's Gmail Drafts folder. If `inReplyTo` / `references` /
    /// `threadId` are supplied, the draft is threaded against the original conversation
    /// so it shows up in the right Gmail thread for the user to review and send.
    @discardableResult
    func createDraft(to: [String],
                     from: String,
                     subject: String,
                     body: String,
                     inReplyTo: String? = nil,
                     references: String? = nil,
                     threadId: String? = nil) async throws -> DraftResult {
        let mime = Self.buildMIME(to: to, from: from, subject: subject, body: body,
                                  inReplyTo: inReplyTo, references: references)
        let raw = Self.base64URLEncode(mime.data(using: .utf8) ?? Data())

        var message: [String: Any] = ["raw": raw]
        if let threadId { message["threadId"] = threadId }
        let payload: [String: Any] = ["message": message]

        let url = base.appendingPathComponent("drafts")
        return try await post(url: url, json: payload)
    }

    struct DraftResult: Decodable {
        let id: String                  // the draft's ID
        let message: DraftMessage?      // the underlying message + threadId

        struct DraftMessage: Decodable {
            let id: String?
            let threadId: String?
        }
    }

    // MARK: - HTTP

    private func get<T: Decodable>(url: URL) async throws -> T {
        let token = try await accessTokenProvider()
        var req = URLRequest(url: url)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, resp) = try await session.data(for: req)
        try Self.checkStatus(resp, data: data)
        return try JSONDecoder().decode(T.self, from: data)
    }

    private func post<T: Decodable>(url: URL, json: [String: Any]) async throws -> T {
        let token = try await accessTokenProvider()
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: json)
        let (data, resp) = try await session.data(for: req)
        try Self.checkStatus(resp, data: data)
        return try JSONDecoder().decode(T.self, from: data)
    }

    private static func checkStatus(_ resp: URLResponse, data: Data) throws {
        guard let http = resp as? HTTPURLResponse else { return }
        guard (200..<300).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw NSError(domain: "Gmail", code: http.statusCode,
                          userInfo: [NSLocalizedDescriptionKey: "Gmail API \(http.statusCode): \(body)"])
        }
    }

    // MARK: - MIME / encoding

    static func base64URLEncode(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    static func base64URLDecode(_ s: String) -> Data? {
        var padded = s.replacingOccurrences(of: "-", with: "+")
                      .replacingOccurrences(of: "_", with: "/")
        let pad = padded.count % 4
        if pad > 0 { padded.append(String(repeating: "=", count: 4 - pad)) }
        return Data(base64Encoded: padded)
    }

    static func buildMIME(to: [String], from: String, subject: String, body: String,
                          inReplyTo: String?, references: String?) -> String {
        var lines: [String] = []
        lines.append("From: \(from)")
        lines.append("To: \(to.joined(separator: ", "))")
        if let inReplyTo, !inReplyTo.isEmpty {
            lines.append("In-Reply-To: \(inReplyTo)")
        }
        if let references, !references.isEmpty {
            lines.append("References: \(references)")
        }
        lines.append("Subject: \(rfc2047Encode(subject))")
        lines.append("MIME-Version: 1.0")
        lines.append("Content-Type: text/plain; charset=UTF-8")
        lines.append("Content-Transfer-Encoding: 8bit")
        lines.append("")
        lines.append(body)
        return lines.joined(separator: "\r\n")
    }

    /// RFC 2047 encoded-word for non-ASCII subjects (UTF-8 base64).
    static func rfc2047Encode(_ s: String) -> String {
        guard s.unicodeScalars.contains(where: { !$0.isASCII }) else { return s }
        let b64 = (s.data(using: .utf8) ?? Data()).base64EncodedString()
        return "=?UTF-8?B?\(b64)?="
    }
}

// MARK: - Parsed / display-friendly message

struct ParsedMessage: Identifiable, Hashable {
    var id: String
    var threadId: String
    var from: String          // raw `From:` header (may be "Name <email>")
    var fromEmail: String     // just the email portion
    var fromName: String      // display portion if present, else email
    var to: [String]
    var subject: String
    var date: Date
    var snippet: String
    var bodyText: String
    var messageID: String?    // RFC822 Message-ID, used for threading replies
    var references: [String]  // RFC822 References chain
    var isFromMe: Bool

    // Headers used to identify automated/bulk mail (List-Unsubscribe, Auto-Submitted, Precedence).
    // Presence of any of these is a near-perfect signal we're looking at a notification, not a person.
    var hasListUnsubscribe: Bool
    var autoSubmitted: String?  // RFC 3834: "no" if absent; "auto-generated", "auto-replied", etc.
    var precedence: String?     // "bulk" / "list" / "junk" for mailing lists & marketing
}

enum MimeParser {
    static func parse(_ raw: GmailClient.RawMessage, myEmail: String?) -> ParsedMessage {
        let headers = raw.payload?.headers ?? []
        func h(_ name: String) -> String? {
            headers.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame })?.value
        }

        let from = h("From") ?? ""
        let (fromName, fromEmail) = splitNameEmail(from)
        let to = (h("To") ?? "").split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) }
        let subject = h("Subject") ?? "(no subject)"
        let messageID = h("Message-ID") ?? h("Message-Id")
        let references = (h("References") ?? "").split(separator: " ").map(String.init).filter { !$0.isEmpty }

        let date: Date
        if let ms = raw.internalDate, let n = TimeInterval(ms) {
            date = Date(timeIntervalSince1970: n / 1000.0)
        } else { date = Date() }

        let bodyText = extractText(from: raw.payload) ?? raw.snippet ?? ""
        let isFromMe = myEmail.map { fromEmail.caseInsensitiveCompare($0) == .orderedSame } ?? false

        let hasListUnsub = h("List-Unsubscribe") != nil || h("List-Id") != nil
        let autoSubmitted = h("Auto-Submitted")
        let precedence = h("Precedence")

        return ParsedMessage(
            id: raw.id,
            threadId: raw.threadId,
            from: from,
            fromEmail: fromEmail,
            fromName: fromName.isEmpty ? fromEmail : fromName,
            to: to,
            subject: subject,
            date: date,
            snippet: raw.snippet ?? "",
            bodyText: bodyText,
            messageID: messageID,
            references: references,
            isFromMe: isFromMe,
            hasListUnsubscribe: hasListUnsub,
            autoSubmitted: autoSubmitted,
            precedence: precedence
        )
    }

    /// Walk a MIME tree to pull out the best text/plain body; fall back to text/html stripped.
    static func extractText(from payload: GmailClient.Payload?) -> String? {
        guard let p = payload else { return nil }
        if let text = bodyText(p, mimeType: "text/plain") { return text }
        if let html = bodyText(p, mimeType: "text/html") { return stripHTML(html) }
        return nil
    }

    private static func bodyText(_ p: GmailClient.Payload, mimeType: String) -> String? {
        if (p.mimeType ?? "").lowercased().hasPrefix(mimeType),
           let data = p.body?.data, let decoded = GmailClient.base64URLDecode(data),
           let s = String(data: decoded, encoding: .utf8) {
            return s
        }
        if let parts = p.parts {
            for part in parts {
                if let t = bodyText(part, mimeType: mimeType) { return t }
            }
        }
        return nil
    }

    private static func splitNameEmail(_ raw: String) -> (String, String) {
        // "Name <email@x.com>" → ("Name", "email@x.com")
        if let lt = raw.firstIndex(of: "<"), let gt = raw.firstIndex(of: ">"), lt < gt {
            let name = raw[..<lt].trimmingCharacters(in: CharacterSet(charactersIn: " \""))
            let email = String(raw[raw.index(after: lt)..<gt])
            return (name, email)
        }
        return ("", raw.trimmingCharacters(in: .whitespaces))
    }

    private static func stripHTML(_ html: String) -> String {
        // Cheap & cheerful — good enough for snippets and AI context bundles.
        var s = html
        s = s.replacingOccurrences(of: "<br[^>]*>", with: "\n", options: .regularExpression)
        s = s.replacingOccurrences(of: "</p>", with: "\n\n")
        s = s.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: "&nbsp;", with: " ")
        s = s.replacingOccurrences(of: "&amp;", with: "&")
        s = s.replacingOccurrences(of: "&lt;", with: "<")
        s = s.replacingOccurrences(of: "&gt;", with: ">")
        s = s.replacingOccurrences(of: "&quot;", with: "\"")
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
