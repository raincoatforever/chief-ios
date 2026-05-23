import Foundation

/// Thin abstraction over any LLM backend — keeps product logic provider-agnostic
/// (spec §6: "no product logic hard-codes a vendor or model name").
protocol LLMProvider: Sendable {
    func polish(rough: String, context: String, recipient: String, fallback: String) async -> String
}

struct MockLLMProvider: LLMProvider {
    func polish(rough: String, context: String, recipient: String, fallback: String) async -> String {
        // simulate latency
        try? await Task.sleep(nanoseconds: 900_000_000)
        return fallback
    }
}
