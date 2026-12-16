import Foundation
import FoundationModels
import Synchronization
import Testing
@testable import OpenRouterKit

@Generable
private struct Forecast {
    var city: String
    var details: Details

    @Generable
    struct Details {
        var temperature: Int
        var unit: String?
    }
}

private struct Weather: Tool {
    let name = "weather"
    let description = "Weather in a city."

    @Generable
    struct Arguments {
        var city: String
    }

    func call(arguments: Arguments) async throws -> String {
        "Sunny in \(arguments.city)"
    }
}

@Test func guidedGeneration() async throws {
    let data = #"""
    data: {"choices":[{"delta":{"content":"{\"city\":\"Oslo\","}}]}

    data: {"choices":[{"delta":{"content":"\"details\":{\"temperature\":8,\"unit\":null}}"},"finish_reason":"stop"}]}

    data: [DONE]

    """# + "\n"
    let fixture = Fixture([.init(body: data)])
    defer { fixture.close() }
    let model = fixture.model(capabilities: [.guidedGeneration], routing: .init(sort: .latency, allowsFallbacks: false))
    let session = LanguageModelSession(model: model)
    let reply = try await session.respond(to: "Forecast for Oslo", generating: Forecast.self)
    #expect(reply.content.city == "Oslo")
    #expect(reply.content.details.temperature == 8)
    #expect(reply.content.details.unit == nil)
    let body = try json(#require(fixture.requests.first))
    let provider = try #require(body["provider"] as? [String: Any])
    #expect(provider["require_parameters"] as? Bool == true)
    #expect(provider["sort"] as? String == "latency")
    #expect(provider["allow_fallbacks"] as? Bool == false)
    let format = try #require(body["response_format"] as? [String: Any])
    #expect(format["type"] as? String == "json_schema")
    let definition = try #require(format["json_schema"] as? [String: Any])
    #expect(definition["strict"] as? Bool == true)
    let schema = try #require(definition["schema"] as? [String: Any])
    let definitions = try #require(schema["$defs"] as? [String: [String: Any]])
    let details = try #require(definitions.values.first)
    #expect(details["required"] as? [String] == ["temperature", "unit"])
    let fields = try #require(details["properties"] as? [String: [String: Any]])
    #expect(fields["unit"]?["anyOf"] != nil)
    #expect(details["x-order"] == nil)
}

private func forecastFixture(_ content: String, finishReason: String = "stop") throws -> Fixture {
    let encoded = String(decoding: try JSONEncoder().encode(content), as: UTF8.self)
    let data = """
    data: {"choices":[{"delta":{"content":\(encoded)},"finish_reason":"\(finishReason)"}]}

    data: [DONE]

    """ + "\n"
    return Fixture([.init(body: data)])
}

@Test(arguments: [
    #"{"city":"Oslo","details":{"temperature":8}} trailing"#,
    #"{"city":"Oslo","details":{"temperature":"cold"}}"#,
    #"{"city":"Oslo"}"#
])
func malformedForecast(_ content: String) async throws {
    let fixture = try forecastFixture(content)
    defer { fixture.close() }
    await #expect(throws: GeneratedContent.ParsingError.self) {
        let session = LanguageModelSession(model: fixture.model(capabilities: [.guidedGeneration]))
        try await session.respond(to: "Forecast", generating: Forecast.self)
    }
    #expect(fixture.requests.count == 1)
}

@Test(arguments: [
    (#"{"city":"Oslo","details":{"temperature":8"#, "stop"),
    (#"{"city":"Oslo","details":{"temperature":8}}"#, "length")
])
func incompleteForecast(content: String, reason: String) async throws {
    let fixture = try forecastFixture(content, finishReason: reason)
    defer { fixture.close() }
    await #expect(throws: OpenRouterError.incompleteResponse) {
        let session = LanguageModelSession(model: fixture.model(capabilities: [.guidedGeneration]))
        _ = try await session.streamResponse(to: "Forecast", generating: Forecast.self).collect()
    }
}

@Test func toolRoundTrip() async throws {
    let calls = #"""
    data: {"choices":[{"delta":{"tool_calls":[{"index":0,"id":"call_1","type":"function","function":{"name":"weather","arguments":"{\"ci"}}]}}]}

    data: {"choices":[{"delta":{"tool_calls":[{"index":0,"function":{"arguments":"ty\":\"Oslo\"}"}}]},"finish_reason":"tool_calls"}]}

    data: [DONE]

    """# + "\n"
    let fixture = Fixture([.init(body: calls), .init(body: Fixture.answer)])
    defer { fixture.close() }
    let session = LanguageModelSession(model: fixture.model(capabilities: [.toolCalling]), tools: [Weather()])
    let reply = try await session.respond(to: "Weather?")
    #expect(reply.content == "Hello 🌍")
    try #require(fixture.requests.count == 2)
    let initial = try json(fixture.requests[0])
    let tools = try #require(initial["tools"] as? [[String: Any]])
    let function = try #require(tools.first?["function"] as? [String: Any])
    #expect(function["name"] as? String == "weather")
    #expect(function["parameters"] is [String: Any])
    let second = try json(fixture.requests[1])
    let messages = try #require(second["messages"] as? [[String: Any]])
    let output = try #require(messages.last)
    #expect(output["role"] as? String == "tool")
    #expect(output["tool_call_id"] as? String == "call_1")
    #expect(output["content"] as? String == "Sunny in Oslo")
    let assistant = try #require(messages.dropLast().last)
    let sentCalls = try #require(assistant["tool_calls"] as? [[String: Any]])
    #expect(sentCalls.first?["id"] as? String == "call_1")
}

@Test func interleavedToolCalls() async throws {
    let calls = #"""
    data: {"choices":[{"delta":{"tool_calls":[{"index":0,"id":"call_1","type":"function","function":{"name":"weather","arguments":"{\"city\":\"Os"}},{"index":1,"id":"call_2","type":"function","function":{"name":"weather","arguments":"{\"city\":\"Ro"}}]}}]}

    data: {"choices":[{"delta":{"tool_calls":[{"index":1,"function":{"arguments":"me\"}"}}]}}]}

    data: {"choices":[{"delta":{"tool_calls":[{"index":0,"function":{"arguments":"lo\"}"}}]},"finish_reason":"tool_calls"}]}

    data: [DONE]

    """# + "\n"
    let fixture = Fixture([.init(body: calls), .init(body: Fixture.answer)])
    defer { fixture.close() }
    let session = LanguageModelSession(model: fixture.model(capabilities: [.toolCalling]), tools: [Weather()])
    let reply = try await session.respond(to: "Weather in Oslo and Rome?")
    #expect(reply.content == "Hello 🌍")
    try #require(fixture.requests.count == 2)
    let body = try json(fixture.requests[1])
    let messages = try #require(body["messages"] as? [[String: Any]])
    let assistant = try #require(messages.first { $0["role"] as? String == "assistant" })
    let sent = try #require(assistant["tool_calls"] as? [[String: Any]])
    #expect(sent.compactMap { $0["id"] as? String } == ["call_1", "call_2"])
    let outputs = messages.filter { $0["role"] as? String == "tool" }
    #expect(outputs.count == 2)
    for (id, city) in [("call_1", "Oslo"), ("call_2", "Rome")] {
        let output = try #require(outputs.first { $0["tool_call_id"] as? String == id })
        #expect(output["content"] as? String == "Sunny in \(city)")
    }
}

@Test func catalogCapabilities() async throws {
    let catalog = #"{"data":[{"id":"test/model","supported_parameters":["tools","structured_outputs"]}]}"#
    let fixture = Fixture([.init(body: catalog), .init(body: catalog)])
    defer { fixture.close() }
    let client = fixture.client()
    let features = try await client.capabilities(for: "test/model")
    #expect(features == [.toolCalling, .guidedGeneration])
    await #expect(throws: OpenRouterError.modelNotFound) {
        try await client.capabilities(for: "unknown")
    }
    #expect(fixture.requests.first?.value(forHTTPHeaderField: "Authorization") == nil)
    #expect(fixture.requests.first?.url?.path == "/api/v1/models")
}

private let environment = ProcessInfo.processInfo.environment

/// One structured response and one tool round trip. Stop even if the model
/// keeps requesting tools instead of returning a final answer.
@Test(.enabled(if: environment["OPENROUTER_LIVE"] == "advanced" && environment["CI"] == nil))
func liveCapabilities() async throws {
    let key = try #require(environment["OPENROUTER_API_KEY"])
    let id = try #require(environment["OPENROUTER_MODEL"])
    let remaining = Mutex(3)
    let model = try await OpenRouterModel.discover(id, apiKey: {
        try remaining.withLock { count in
            guard count > 0 else { throw LiveTestError.requestLimit }
            count -= 1
            return key
        }
    })
    try #require(model.capabilities.contains(.guidedGeneration))
    try #require(model.capabilities.contains(.toolCalling))

    let options = GenerationOptions(maximumResponseTokens: 128)
    let forecast = try await LanguageModelSession(model: model).respond(
        to: "Record this forecast exactly. City Oslo, temperature 8, unit Celsius.",
        generating: Forecast.self, options: options
    )
    #expect(forecast.content.city == "Oslo")
    #expect(forecast.content.details.temperature == 8)

    let session = LanguageModelSession(model: model, tools: [Weather()])
    let answer = try await session.respond(
        to: "Call weather once for Oslo. Return the tool result verbatim.", options: options
    )
    #expect(session.transcript.contains { entry in
        if case .toolOutput(let output) = entry { return output.toolName == "weather" }
        return false
    })
    #expect(answer.content.contains("Sunny in Oslo"))
}

private enum LiveTestError: Error { case requestLimit }
