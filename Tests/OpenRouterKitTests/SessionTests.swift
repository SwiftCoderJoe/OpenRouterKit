import Foundation
import FoundationModels
import Testing
@testable import OpenRouterKit

func json(_ request: URLRequest) throws -> [String: Any] {
    let data = try #require(request.httpBody)
    return try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
}

@Test func conversation() async throws {
    let fixture = Fixture([.init(body: Fixture.answer), .init(body: Fixture.answer)])
    defer { fixture.close() }
    let session = LanguageModelSession(model: fixture.model(), instructions: "Be brief.")
    let answer = try await session.respond(to: "Hi")
    #expect(answer.content == "Hello 🌍")
    #expect(answer.usage.input.totalTokenCount == 12)
    #expect(answer.usage.input.cachedTokenCount == 2)
    #expect(answer.usage.output.totalTokenCount == 5)
    #expect(answer.usage.output.reasoningTokenCount == 1)
    guard case .response(let response) = session.transcript.last else {
        Issue.record("Missing assistant response")
        return
    }
    #expect(response.metadata["openrouter.finishReason"]?.jsonString == #""stop""#)
    #expect(response.metadata["openrouter.model"]?.jsonString == #""actual""#)
    #expect(response.metadata["openrouter.id"]?.jsonString == #""gen-1""#)

    let options = GenerationOptions(samplingMode: .random(top: 10, seed: 42),
                                    temperature: 0.3, maximumResponseTokens: 40)
    var snapshots = [String]()
    for try await snapshot in session.streamResponse(to: "Again", options: options) {
        snapshots.append(snapshot.content)
    }
    #expect(snapshots.last == answer.content)
    #expect(snapshots.allSatisfy { answer.content.hasPrefix($0) })
    #expect(session.usage.output.totalTokenCount == 10)
    #expect(session.transcript.count == 5)
    let requests = fixture.requests
    try #require(requests.count == 2)
    #expect(requests[0].url?.absoluteString == "https://openrouter.ai/api/v1/chat/completions")
    #expect(requests[0].httpMethod == "POST")
    let body = try json(requests[1])
    #expect(body["top_k"] as? Int == 10)
    #expect(body["seed"] as? Int == 42)
    #expect(body["temperature"] as? Double == 0.3)
    #expect(body["max_tokens"] as? Int == 40)
    #expect(body["messages"] as? [[String: String]] == [
        ["role": "system", "content": "Be brief."],
        ["role": "user", "content": "Hi"],
        ["role": "assistant", "content": "Hello 🌍"],
        ["role": "user", "content": "Again"]
    ])
}

@Test func plainText() async throws {
    let fixture = Fixture()
    defer { fixture.close() }
    let session = LanguageModelSession(model: fixture.model())
    let reply = try await session.streamResponse(to: "Hi").collect()
    #expect(reply.content == "Hello 🌍")
    #expect(reply.usage.input.totalTokenCount == 12)
    let body = try json(#require(fixture.requests.first))
    #expect(Set(body.keys) == ["model", "messages", "stream"])
    #expect(body["stream"] as? Bool == true)
    #expect(body["model"] as? String == "test/model")
    #expect(body["messages"] as? [[String: String]] == [["role": "user", "content": "Hi"]])
}

@Test func isolatedCredentials() async throws {
    let first = Fixture()
    let second = Fixture()
    defer { first.close(); second.close() }
    func run(_ model: OpenRouterModel) async throws -> String {
        try await LanguageModelSession(model: model).respond(to: "Hi").content
    }
    async let a = run(first.model(key: "one"))
    async let b = run(second.model(key: "two"))
    let (left, right) = try await (a, b)
    #expect(left == right)
    #expect(first.requests.first?.value(forHTTPHeaderField: "Authorization") == "Bearer one")
    #expect(second.requests.first?.value(forHTTPHeaderField: "Authorization") == "Bearer two")
}
