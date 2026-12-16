import Foundation
import FoundationModels
import OpenRouterKit
import Testing

@Test func publicInterface() {
    let plain = OpenRouterModel("example/model", apiKey: "fixture")
    #expect(!plain.capabilities.contains(.guidedGeneration))
    let advanced = OpenRouterModel("example/model", apiKey: { "fixture" },
                                   capabilities: [.guidedGeneration, .toolCalling])
    #expect(advanced.capabilities.contains(.guidedGeneration))
    #expect(advanced.capabilities.contains(.toolCalling))
    let session = LanguageModelSession(model: plain)
    #expect(session.transcript.isEmpty)
}

private let environment = ProcessInfo.processInfo.environment

@Test(.enabled(if: environment["OPENROUTER_LIVE"] == "1" && environment["CI"] == nil))
func liveText() async throws {
    let apiKey = try #require(environment["OPENROUTER_API_KEY"])
    let id = try #require(environment["OPENROUTER_MODEL"])
    let model = OpenRouterModel(id, apiKey: apiKey)
    let session = LanguageModelSession(model: model)
    let reply = try await session.respond(to: "Reply with the word Hello.",
                                          options: .init(maximumResponseTokens: 32))
    #expect(!reply.content.isEmpty)
}
