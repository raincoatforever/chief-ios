import Foundation
import SwiftUI

enum Stakes: String, Codable { case low, medium, high }

enum ObligationState: String, Codable {
    case needsYou      // a decision is required
    case drafted       // Chief has a draft waiting
    case waiting       // waiting on someone else
    case watching      // Chief monitoring, no action
    case handled       // resolved
}

/// Where this thing belongs in the user's attention.
/// Set heuristically at ingest (List-Unsubscribe / noreply senders) and refined by the LLM.
enum ObligationCategory: String, Codable {
    /// Human-to-human; a reply is plausibly owed. Goes to the Queue.
    case personal
    /// Automated but worth knowing — bills, security alerts, deadlines, account issues.
    /// Surfaces in the Brief's "Heads up" section, never in the Queue.
    case headsUp = "heads_up"
    /// Automated and low-priority — newsletters, dev-tool digests (GitHub/Jira), social.
    /// Quietly filed in the Brief's "Filed for you" section.
    case notification
}

struct Person: Identifiable, Hashable, Codable {
    var id = UUID()
    var name: String
    var email: String?
    var initials: String
    /// hex stored as UInt32 so it remains Codable
    var avatarHex: UInt32
    var color: Color { Color(hex: avatarHex) }
}

struct Message: Identifiable, Hashable, Codable {
    var id = UUID()
    var from: Person
    var subject: String
    var preview: String
    var body: String
    var sentAt: Date
}

struct Draft: Identifiable, Hashable, Codable {
    var id = UUID()
    var to: [Person]
    var subject: String?
    var body: String
    var inUserVoice: Bool = true
}

struct Obligation: Identifiable, Hashable {
    let id: UUID
    var title: String
    var summary: String
    var context: String?
    var stakes: Stakes
    var state: ObligationState
    /// Which Brief bucket this belongs to. Defaults to .personal for legacy seed data.
    var category: ObligationCategory = .personal
    var recommendation: String?
    var draft: Draft?
    var participants: [Person]
    var messages: [Message]
    var createdAt: Date

    // --- Gmail-backed fields. Empty/nil for seeded preview data. ---
    var gmailThreadID: String? = nil
    var inReplyToHeader: String? = nil
    var referencesHeader: String? = nil
    var recipientEmails: [String] = []
}

struct LedgerEntry: Identifiable, Hashable {
    enum Direction { case owedToYou, youOwe }

    let id: UUID
    var direction: Direction
    var person: Person
    var title: String
    var detail: String
    var isWarning: Bool
    var hasDraft: Bool
    /// what action button shows
    var actionLabel: String
    var dueDate: Date?
    var openedAt: Date
    var closed: Bool = false
    var chased: Bool = false
}

struct HandledItem: Identifiable, Hashable {
    let id = UUID()
    var icon: String   // SF Symbol name
    var text: String
}

enum AutonomyTier: Int, CaseIterable, Identifiable {
    case watch = 0, draft, propose, act
    var id: Int { rawValue }
    var label: String {
        switch self {
        case .watch: return "Watch"
        case .draft: return "Draft"
        case .propose: return "Propose"
        case .act: return "Act"
        }
    }
    var caption: AttributedString {
        switch self {
        case .watch:
            return Self.bold("Watch only.", " Chief sorts, files and summarizes — but never writes anything.")
        case .draft:
            return Self.bold("Chief drafts everything and waits for you.", " It’ll ask to do more once you’ve trusted its drafts a while.")
        case .propose:
            return Self.bold("Chief proposes actions", " — send this, book that — as a single confirm tap.")
        case .act:
            return Self.bold("Chief acts on its own", " for categories you’ve approved. You’re still copied on everything.")
        }
    }
    var trustNote: String? {
        switch self {
        case .watch: return "You’re keeping the reins — that’s fine."
        case .draft: return nil
        case .propose: return "Nice. Chief just earned a little more rope."
        case .act: return "Big trust. Chief will tread carefully."
        }
    }
    var trustEmoji: String {
        self == .act ? "🌿" : "🌱"
    }

    private static func bold(_ leading: String, _ rest: String) -> AttributedString {
        var a = AttributedString(leading)
        a.font = ChiefFont.sans(12.5, weight: .semibold)
        a.foregroundColor = ChiefColors.ink
        var b = AttributedString(rest)
        b.foregroundColor = ChiefColors.inkSoft
        return a + b
    }
}

struct ModelAssignment: Identifiable {
    let id = UUID()
    let job: String
    let model: String
}

enum LLMProviderKind: String, CaseIterable, Identifiable {
    case openai = "OpenAI"
    case anthropic = "Anthropic"
    case mock = "Mock (offline)"
    var id: String { rawValue }
}
