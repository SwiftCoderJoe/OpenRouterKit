import Foundation
import FoundationModels

/// A single generation. No state escapes into the cached executor.
struct GenerationStream {
    private let channel: LanguageModelExecutorGenerationChannel
    private let decoder: JSONDecoder
    private let toolNames: Set<String>
    private let requiresTool: Bool
    private var structuredJSON: String?
    private var metadata = [String: String]()
    private var sentMetadata = false
    private var sentText = false
    private var usage: ChatChunk.Usage?
    private var finishReason: String?
    private var calls = [Int: PendingCall]()

    init(channel: LanguageModelExecutorGenerationChannel, request: ChatRequest) {
        self.channel = channel
        decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        toolNames = Set(request.tools?.map(\.function.name) ?? [])
        requiresTool = request.toolChoice == "required"
        structuredJSON = request.responseFormat == nil ? nil : ""
    }

    mutating func receive(_ data: Data) async throws {
        guard let chunk = try? decoder.decode(ChatChunk.self, from: data) else {
            throw OpenRouterError.invalidResponse
        }
        if let error = chunk.error { throw OpenRouterError.failure(error.code) }
        if let id = chunk.id { metadata["openrouter.id"] = id }
        if let model = chunk.model { metadata["openrouter.model"] = model }
        if let counts = chunk.usage { usage = counts }

        guard let choice = chunk.choices?.first else {
            guard chunk.choices != nil || chunk.usage != nil else { throw OpenRouterError.invalidResponse }
            return
        }
        if let error = choice.error { throw OpenRouterError.failure(error.code) }
        if choice.finishReason == "content_filter" || choice.delta?.refusal?.isEmpty == false {
            throw LanguageModelError.refusal(.init(explanation: "The provider declined to respond.",
                                                   debugDescription: "OpenRouter refusal"))
        }
        if let reason = choice.finishReason {
            guard ["stop", "length", "tool_calls"].contains(reason) else { throw OpenRouterError.invalidResponse }
            finishReason = reason
        }
        if let text = choice.delta?.content, !text.isEmpty {
            if !sentMetadata && !metadata.isEmpty {
                await channel.send(.response(action: .updateMetadata(metadata)))
                sentMetadata = true
            }
            structuredJSON?.append(text)
            await channel.send(.response(action: .appendText(text, tokenCount: 0)))
            sentText = true
        }
        for fragment in choice.delta?.toolCalls ?? [] {
            guard !toolNames.isEmpty, fragment.index >= 0 else { throw OpenRouterError.invalidResponse }
            try calls[fragment.index, default: PendingCall()].append(fragment)
        }
    }

    func finish() async throws {
        guard let finishReason else { throw OpenRouterError.incompleteResponse }
        var finalMetadata = metadata
        finalMetadata["openrouter.finishReason"] = finishReason
        if finishReason == "tool_calls" {
            guard !calls.isEmpty else { throw OpenRouterError.invalidResponse }
            let ordered = calls.sorted { $0.key < $1.key }.map(\.value)
            guard Set(ordered.map(\.id)).count == ordered.count else { throw OpenRouterError.invalidResponse }
            for call in ordered {
                guard !call.id.isEmpty, toolNames.contains(call.name),
                      (try? JSONSerialization.jsonObject(with: Data(call.arguments.utf8))) is [String: Any] else {
                    throw OpenRouterError.invalidResponse
                }
            }
            await channel.send(.toolCalls(action: .updateMetadata(finalMetadata)))
            for call in ordered {
                try Task.checkCancellation()
                await channel.send(.toolCalls(action: .toolCall(
                    id: call.id, name: call.name, action: .appendArguments(call.arguments, tokenCount: 0)
                )))
            }
        } else {
            guard sentText, calls.isEmpty, !requiresTool else { throw OpenRouterError.invalidResponse }
            if let structuredJSON {
                // Foundation Models can decode partial JSON for snapshots, even if
                // every required property arrived before the closing braces.
                guard finishReason != "length" else { throw OpenRouterError.incompleteResponse }
                let content = try GeneratedContent(json: structuredJSON)
                guard content.isComplete else { throw OpenRouterError.incompleteResponse }
                guard case .structure = content.kind else { throw OpenRouterError.invalidResponse }
            }
            await channel.send(.response(action: .updateMetadata(finalMetadata)))
        }
        if let usage {
            let input = LanguageModelExecutorGenerationChannel.Usage.Input(
                totalTokenCount: usage.promptTokens, cachedTokenCount: usage.promptTokensDetails?.cachedTokens ?? 0
            )
            let output = LanguageModelExecutorGenerationChannel.Usage.Output(
                totalTokenCount: usage.completionTokens,
                reasoningTokenCount: usage.completionTokensDetails?.reasoningTokens ?? 0
            )
            if finishReason == "tool_calls" {
                await channel.send(.toolCalls(action: .updateUsage(input: input, output: output)))
            } else {
                await channel.send(.response(action: .updateUsage(input: input, output: output)))
            }
        }
    }

    private struct PendingCall {
        var id = ""
        var name = ""
        var arguments = ""

        mutating func append(_ fragment: ChatChunk.ToolFragment) throws {
            if let value = fragment.id {
                guard id.isEmpty || id == value else { throw OpenRouterError.invalidResponse }
                id = value
            }
            name += fragment.function?.name ?? ""
            arguments += fragment.function?.arguments ?? ""
            guard arguments.utf8.count <= 1 << 20 else { throw OpenRouterError.eventTooLarge }
        }
    }
}
