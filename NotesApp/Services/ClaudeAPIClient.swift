import Foundation

// CLAUDE API REQUEST FLOW:
//
//   Prompt + API Key
//       │
//       ▼
//   Build HTTP request (POST /v1/messages)
//       │
//       ▼
//   URLSession.data(for: request)
//       │
//       ├── 200 OK → Parse JSON → Extract text content → Return
//       ├── 401    → Throw .invalidAPIKey
//       ├── 429    → Throw .rateLimited (caller handles retry)
//       ├── 5xx    → Throw .serverError
//       └── Other  → Throw .networkError
//
//   Caller (CategorizationEngine) handles retries.

struct ClaudeAPIClient {
    private let baseURL = URL(string: "https://api.anthropic.com/v1/messages")!
    private let model = "claude-sonnet-4-20250514"
    private let apiVersion = "2023-06-01"

    func sendMessage(prompt: String, systemPrompt: String? = nil, apiKey: String, maxTokens: Int = 4096) async throws -> String {
        var request = URLRequest(url: baseURL)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue(apiVersion, forHTTPHeaderField: "anthropic-version")
        request.timeoutInterval = 60

        var body: [String: Any] = [
            "model": model,
            "max_tokens": maxTokens,
            "messages": [
                ["role": "user", "content": prompt]
            ]
        ]

        if let systemPrompt {
            body["system"] = systemPrompt
        }

        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw ClaudeAPIError.networkError("Invalid response")
        }

        switch httpResponse.statusCode {
        case 200:
            return try parseResponse(data)
        case 401:
            throw ClaudeAPIError.invalidAPIKey
        case 429:
            throw ClaudeAPIError.rateLimited
        case 500...599:
            throw ClaudeAPIError.serverError(httpResponse.statusCode)
        default:
            let body = String(data: data, encoding: .utf8) ?? "Unknown"
            throw ClaudeAPIError.networkError("HTTP \(httpResponse.statusCode): \(body)")
        }
    }

    private func parseResponse(_ data: Data) throws -> String {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let content = json["content"] as? [[String: Any]],
              let firstBlock = content.first,
              let text = firstBlock["text"] as? String else {
            throw ClaudeAPIError.malformedResponse
        }
        return text
    }
}

enum ClaudeAPIError: Error, LocalizedError {
    case invalidAPIKey
    case rateLimited
    case serverError(Int)
    case networkError(String)
    case malformedResponse

    var errorDescription: String? {
        switch self {
        case .invalidAPIKey:
            return "Invalid API key. Check your Claude API key in Settings."
        case .rateLimited:
            return "Rate limited. Processing will resume shortly."
        case .serverError(let code):
            return "Server error (\(code)). Please try again."
        case .networkError(let detail):
            return "Network error: \(detail)"
        case .malformedResponse:
            return "Unexpected response from Claude API."
        }
    }
}
