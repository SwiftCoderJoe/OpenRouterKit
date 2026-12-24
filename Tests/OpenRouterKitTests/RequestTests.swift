import Foundation
import FoundationModels
import Synchronization
import Testing
@testable import OpenRouterKit

private func request(
    _ options: GenerationOptions = .init(),
    context: ContextOptions = .init(),
    schema: GenerationSchema? = nil,
    tools: [Transcript.ToolDefinition] = []
) -> LanguageModelExecutorGenerationRequest {
    let prompt = Transcript.Prompt(segments: [.text(.init(content: "A")), .text(.init(content: "B"))])
    return .init(id: UUID(), transcript: Transcript(entries: [.prompt(prompt)]), enabledTools: tools,
                 schema: schema, generationOptions: options, contextOptions: context, metadata: [:])
}

@Test func sampling() throws {
    let model = OpenRouterModel("test", apiKey: "fixture")
    let greedy = try ChatRequest(request(.init(samplingMode: .greedy)), model: model)
    #expect(greedy.temperature == 0)
    let body = try #require(JSONSerialization.jsonObject(with: greedy.encoded()) as? [String: Any])
    #expect((body["messages"] as? [[String: String]])?.first?["content"] == "AB")
    let random = try ChatRequest(request(.init(samplingMode: .random(probabilityThreshold: 0.7))), model: model)
    #expect(random.topP == 0.7)
    #expect(random.seed == nil)
    // Foundation Models normalizes zero to an unspecified limit.
    let unlimited = try ChatRequest(request(.init(maximumResponseTokens: 0)), model: model)
    #expect(unlimited.maxTokens == nil)
    for options in [
        GenerationOptions(samplingMode: .random(top: 5, seed: .max)),
        .init(samplingMode: .greedy, temperature: 0.3),
        .init(temperature: .infinity)
    ] {
        #expect(throws: OpenRouterError.invalidOptions) {
            try ChatRequest(request(options), model: model)
        }
    }
}

@Test func rejectUnsupportedBeforeAuthentication() async throws {
    let fixture = Fixture()
    defer { fixture.close() }
    let model = OpenRouterModel("text", apiKey: {
        Issue.record("Unexpected credential lookup")
        return "fixture"
    })
    var isolated = model
    isolated.client = fixture.client()
    let executor = try OpenRouterModel.Executor(configuration: model.executorConfiguration)
    let tool = Transcript.ToolDefinition(name: "test", description: "test", parameters: String.generationSchema)
    for invalid in [
        request(schema: String.generationSchema),
        request(tools: [tool]),
        request(context: .init(reasoningLevel: .deep))
    ] {
        do {
            try await executor.respond(to: invalid, model: isolated, streamingInto: .init())
            Issue.record("Expected an unsupported capability")
        } catch LanguageModelError.unsupportedCapability {}
    }
    #expect(fixture.requests.isEmpty)
}

@Test func rotatingKey() async throws {
    let fixture = Fixture([.init(body: Fixture.answer), .init(body: Fixture.answer)])
    defer { fixture.close() }
    let sequence = Mutex(0)
    var model = OpenRouterModel("test", apiKey: {
        sequence.withLock { count in
            count += 1
            return "key-\(count)"
        }
    })
    model.client = fixture.client()
    let session = LanguageModelSession(model: model)
    try await session.respond(to: "A")
    try await session.respond(to: "B")
    #expect(fixture.requests.map { $0.value(forHTTPHeaderField: "Authorization") } == [
        "Bearer key-1", "Bearer key-2"
    ])
}
