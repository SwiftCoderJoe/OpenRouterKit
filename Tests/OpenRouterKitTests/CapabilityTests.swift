import Foundation
import FoundationModels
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
