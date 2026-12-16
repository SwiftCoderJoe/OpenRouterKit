import Foundation
import FoundationModels
import Testing
@testable import OpenRouterKit

@Test func eventFraming() throws {
    let bytes = ": ping\r\n\r\nevent: message\r\ndata: {\"x\":\r\ndata:\"🌍\"}\r\n\r\ndata: [DONE]\n\n".utf8
    var decoder = EventDecoder()
    let events = try bytes.compactMap { try decoder.consume($0) }
    #expect(events.map { String(decoding: $0, as: UTF8.self) } == ["{\"x\":\n\"🌍\"}", "[DONE]"])
    var small = EventDecoder(limit: 8)
    #expect(throws: OpenRouterError.eventTooLarge) {
        for byte in "data: too long".utf8 { _ = try small.consume(byte) }
    }
}

@Test(arguments: [
    (401, OpenRouterError.invalidAPIKey),
    (402, .insufficientCredits),
    (500, .requestFailed(statusCode: 500))
])
func httpFailure(code: Int, expected: OpenRouterError) async {
    let fixture = Fixture([.init(body: "sensitive service message", status: code)])
    defer { fixture.close() }
    await #expect(throws: expected) {
        try await LanguageModelSession(model: fixture.model()).respond(to: "Hello")
    }
    #expect(fixture.requests.count == 1)
}

@Test(arguments: [
    ("data: malformed\n\n", OpenRouterError.invalidResponse),
    ("data: [DONE]\n\n", .incompleteResponse),
    (Fixture.answer.replacingOccurrences(of: "data: [DONE]", with: ""), .incompleteResponse),
    ("data: {\"choices\":[{\"delta\":{\"content\":\"partial\"}}]}\n\ndata: {\"error\":{\"code\":502}}\n\n",
     .requestFailed(statusCode: 502)),
    ("data: {\"choices\":[{\"error\":{\"code\":503}}]}\n\n", .requestFailed(statusCode: 503)),
    ("data: {\"choices\":[{\"delta\":{\"tool_calls\":[{\"index\":0}]}}]}\n\n", .invalidResponse)
])
func streamFailure(body: String, expected: OpenRouterError) async {
    let fixture = Fixture([.init(body: body)])
    defer { fixture.close() }
    await #expect(throws: expected) {
        try await LanguageModelSession(model: fixture.model()).respond(to: "Hello")
    }
}

@Test func tokenLimit() async throws {
    let fixture = Fixture([.init(body: Fixture.answer.replacingOccurrences(of: "stop", with: "length"))])
    defer { fixture.close() }
    let session = LanguageModelSession(model: fixture.model())
    let answer = try await session.respond(to: "Hello")
    #expect(answer.content == "Hello 🌍")
    guard case .response(let entry) = session.transcript.last else {
        Issue.record("Missing response")
        return
    }
    #expect(entry.metadata["openrouter.finishReason"]?.jsonString == #""length""#)
}

@Test func cancellationWhileWaitingForBytes() async throws {
    let fixture = Fixture([.init(body: ": waiting\n\n", holdOpen: true)])
    defer { fixture.close() }
    let task = Task {
        let session = LanguageModelSession(model: fixture.model())
        return try await session.respond(to: "Hello").content
    }
    defer { task.cancel() }
    for _ in 0..<200 where fixture.requests.isEmpty { try await Task.sleep(for: .milliseconds(5)) }
    try #require(!fixture.requests.isEmpty)
    task.cancel()
    await #expect(throws: CancellationError.self) { try await task.value }
    for _ in 0..<200 where !fixture.stopped.withLock({ $0 }) { try await Task.sleep(for: .milliseconds(5)) }
    #expect(fixture.stopped.withLock { $0 })
}

@Test func rateLimit() async {
    let fixture = Fixture([.init(body: "", status: 429)])
    defer { fixture.close() }
    do {
        try await LanguageModelSession(model: fixture.model()).respond(to: "Hi")
        Issue.record("Expected a rate limit")
    } catch LanguageModelError.rateLimited {
    } catch {
        Issue.record(error)
    }
}
