import Foundation

struct ChatMessage: Codable, Identifiable, Equatable {
    var id = UUID()
    var role: String   // "user" | "assistant"
    var content: String

    enum CodingKeys: String, CodingKey { case role, content }
}

/// Minimal client for the Hermes Agent OpenAI-compatible API server.
/// Docs: https://hermesagent.com/docs/user-guide/features/api-server
struct HermesClient {
    var baseURL: String
    var apiKey: String
    var model = "hermes-agent"

    /// Streams the assistant reply for the given conversation, yielding text deltas.
    func stream(messages: [ChatMessage]) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let request = try makeRequest(messages: messages, stream: true)
                    let (bytes, response) = try await URLSession.shared.bytes(for: request)
                    try check(response)
                    for try await line in bytes.lines {
                        guard line.hasPrefix("data:") else { continue } // skips keepalives & custom events
                        let payload = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
                        if payload == "[DONE]" { break }
                        guard let data = payload.data(using: .utf8),
                              let chunk = try? JSONDecoder().decode(StreamChunk.self, from: data) else { continue }
                        if let delta = chunk.choices.first?.delta.content, !delta.isEmpty {
                            continuation.yield(delta)
                        }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func health() async throws {
        guard let url = URL(string: baseURL.trimmingSlash + "/health") else { throw HermesError.badURL }
        let (_, response) = try await URLSession.shared.data(from: url)
        try check(response)
    }

    private func makeRequest(messages: [ChatMessage], stream: Bool) throws -> URLRequest {
        guard let url = URL(string: baseURL.trimmingSlash + "/v1/chat/completions") else {
            throw HermesError.badURL
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 300
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        let body = RequestBody(model: model, messages: messages.map { .init(role: $0.role, content: $0.content) }, stream: stream)
        req.httpBody = try JSONEncoder().encode(body)
        return req
    }

    private func check(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else { return }
        guard (200..<300).contains(http.statusCode) else { throw HermesError.http(http.statusCode) }
    }

    private struct RequestBody: Encodable {
        struct Msg: Encodable { let role: String; let content: String }
        let model: String
        let messages: [Msg]
        let stream: Bool
    }

    private struct StreamChunk: Decodable {
        struct Choice: Decodable {
            struct Delta: Decodable { let content: String? }
            let delta: Delta
        }
        let choices: [Choice]
    }
}

enum HermesError: LocalizedError {
    case badURL
    case http(Int)
    var errorDescription: String? {
        switch self {
        case .badURL: return "Invalid server URL."
        case .http(401): return "Unauthorized: check the API key."
        case .http(let code): return "Server returned HTTP \(code)."
        }
    }
}

private extension String {
    var trimmingSlash: String { hasSuffix("/") ? String(dropLast()) : self }
}
