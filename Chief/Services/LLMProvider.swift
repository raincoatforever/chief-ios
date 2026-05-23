import Foundation

// MARK: - Inputs

struct ThreadAnalysisInput: Sendable {
    struct Msg: Sendable, Codable {
        let from: String
        let body: String
        let isFromMe: Bool
    }
    let subject: String
    let messages: [Msg]
    let myName: String?
    let myEmail: String?
    /// Heuristic hint from the headers (List-Unsubscribe / Auto-Submitted / Precedence / noreply sender).
    /// The model gets this as a *prior* but can still upgrade — e.g. a noreply Stripe payment-failed mail
    /// is automated but absolutely a heads-up, not a notification.
    var likelyAutomated: Bool = false
}

// MARK: - Outputs

enum AnalysisStakes: String, Codable, Sendable { case low, medium, high }

enum AnalysisCategory: String, Codable, Sendable {
    case personal
    case headsUp = "heads_up"
    case notification
}

/// What a thread analysis call returns. Populates the decision card on a live obligation
/// and decides which Brief bucket it falls into.
struct ThreadAnalysis: Codable, Sendable {
    /// Where this thread belongs in the user's attention.
    let category: AnalysisCategory
    let stakes: AnalysisStakes
    /// One sentence — what Chief thinks you should do (or know).
    let recommendation: String
    /// A reply Chief would send in the user's voice. Empty for non-personal threads
    /// since you generally don't reply to bills or GitHub digests.
    let draft: String
    /// Short, action-oriented title (overrides the subject if non-empty).
    let title: String?

    var stakesDomain: Stakes {
        switch stakes {
        case .low: return .low
        case .medium: return .medium
        case .high: return .high
        }
    }

    var categoryDomain: ObligationCategory {
        switch category {
        case .personal: return .personal
        case .headsUp: return .headsUp
        case .notification: return .notification
        }
    }
}

// MARK: - Validation

struct KeyValidation: Sendable {
    let ok: Bool
    /// Human-readable message — surfaced verbatim in the API key sheet.
    let message: String
}

// MARK: - Protocol

/// Thin abstraction over any LLM backend — keeps product logic provider-agnostic
/// (spec §6: "no product logic hard-codes a vendor or model name").
protocol LLMProvider: Sendable {
    /// Turn a rough dictation into a polished reply in the user's voice.
    func polish(rough: String, context: String, recipient: String, fallback: String) async -> String

    /// Read a Gmail thread and propose stakes / a one-line recommendation / a draft reply.
    /// Returns nil when the provider can't or shouldn't analyze (no key, network failure, etc.).
    func analyzeThread(_ input: ThreadAnalysisInput) async -> ThreadAnalysis?
}

// MARK: - Mock (offline)

struct MockLLMProvider: LLMProvider {
    func polish(rough: String, context: String, recipient: String, fallback: String) async -> String {
        try? await Task.sleep(nanoseconds: 900_000_000)
        return fallback
    }

    func analyzeThread(_ input: ThreadAnalysisInput) async -> ThreadAnalysis? {
        // No LLM available — let Ingestion's heuristics stand.
        nil
    }
}
