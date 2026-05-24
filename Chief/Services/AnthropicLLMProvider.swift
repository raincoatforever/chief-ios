import Foundation

struct AnthropicLLMProvider: LLMProvider {
    let apiKey: String
    var model: String = "claude-sonnet-4-5"
    var maxTokens: Int = 1000

    /// Not implemented yet — selecting Anthropic in the Brain provider menu falls back
    /// to Ingestion's heuristics for thread analysis. The OpenAI path is the live one in v1.
    func analyzeThread(_ input: ThreadAnalysisInput) async -> ThreadAnalysis? { nil }

    func polish(rough: String, context: String, recipient: String, fallback: String) async -> String {
        let prompt = """
        You are Chief, an executive assistant drafting an email on behalf of Maya, a busy startup founder. Her voice is warm but direct, concise, and free of corporate fluff; she signs off "— M" or "Maya".

        Context: \(context)

        Maya dictated this out loud — it is rough and may ramble: "\(rough)"

        Write the finished email body she can send right now. Keep it tight and natural. Preserve every specific (times, names, decisions). Invent nothing. Return ONLY the email body — no subject line, no preamble, no surrounding quotation marks.
        """

        guard let url = URL(string: "https://api.anthropic.com/v1/messages") else { return fallback }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        let payload: [String: Any] = [
            "model": model,
            "max_tokens": maxTokens,
            "messages": [["role": "user", "content": prompt]],
        ]
        guard let body = try? JSONSerialization.data(withJSONObject: payload) else { return fallback }
        req.httpBody = body

        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return fallback }
            guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let content = obj["content"] as? [[String: Any]] else { return fallback }
            let text = content
                .compactMap { $0["type"] as? String == "text" ? $0["text"] as? String : nil }
                .joined()
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .trimmingCharacters(in: CharacterSet(charactersIn: "\"“”"))
            return text.isEmpty ? fallback : text
        } catch {
            return fallback
        }
    }
}
