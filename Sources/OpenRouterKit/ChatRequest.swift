import Foundation
import FoundationModels

struct ChatRequest: Encodable {
    let model: String
    let messages: [Message]
    let stream = true
    var temperature: Double?
    let maxTokens: Int?
    var topK: Int?
    var topP: Double?
    var seed: Int?
    var responseFormat: ResponseFormat?
    var tools: [Tool]?
    var toolChoice: String?
    var provider: Provider?

    enum CodingKeys: String, CodingKey {
        case model, messages, stream, temperature, seed, tools, provider
        case maxTokens = "max_tokens"
        case topK = "top_k"
        case topP = "top_p"
        case responseFormat = "response_format"
        case toolChoice = "tool_choice"
    }

    struct Provider: Encodable {
        let sort: String?
        let allowFallbacks: Bool
        let requireParameters: Bool

        enum CodingKeys: String, CodingKey {
            case sort
            case allowFallbacks = "allow_fallbacks"
            case requireParameters = "require_parameters"
        }
    }

    struct ResponseFormat: Encodable {
        let type = "json_schema"
        let jsonSchema: Definition

        struct Definition: Encodable {
            let name = "response"
            let strict = true
            let schema: GenerationSchema
        }

        enum CodingKeys: String, CodingKey {
            case type
            case jsonSchema = "json_schema"
        }
    }

    struct Tool: Encodable {
        let type = "function"
        let function: Function

        struct Function: Encodable {
            let name: String
            let description: String
            let parameters: GenerationSchema
        }

        init(_ tool: Transcript.ToolDefinition) {
            function = .init(name: tool.name, description: tool.description, parameters: tool.parameters)
        }
    }

    init(_ request: LanguageModelExecutorGenerationRequest, model: OpenRouterModel) throws {
        self.model = model.id
        let options = request.generationOptions
        guard request.contextOptions.reasoningLevel == nil else { throw Self.unsupported(.reasoning) }
        if let schema = request.schema {
            guard model.capabilities.contains(.guidedGeneration) else { throw Self.unsupported(.guidedGeneration) }
            responseFormat = .init(jsonSchema: .init(schema: schema))
        }
        if options.toolCallingMode?.kind != .disallowed && !request.enabledToolDefinitions.isEmpty {
            guard model.capabilities.contains(.toolCalling) else { throw Self.unsupported(.toolCalling) }
            tools = request.enabledToolDefinitions.map(Tool.init)
            if options.toolCallingMode?.kind == .required { toolChoice = "required" }
        } else if options.toolCallingMode?.kind == .required {
            throw OpenRouterError.invalidOptions
        }

        messages = try request.transcript.map { try Message($0, model: model) }
        temperature = options.temperature
        maxTokens = options.maximumResponseTokens
        if let maxTokens, maxTokens <= 0 { throw OpenRouterError.invalidOptions }
        if let temperature, !(0...2).contains(temperature) { throw OpenRouterError.invalidOptions }
        if let sampling = options.samplingMode {
            switch sampling.kind {
            case .greedy:
                guard temperature == nil || temperature == 0 else { throw OpenRouterError.invalidOptions }
                temperature = 0
            case .randomTopK(let k, let value):
                guard k > 0 else { throw OpenRouterError.invalidOptions }
                topK = k
                seed = try Self.seed(value)
            case .randomProbabilityThreshold(let p, let value):
                guard p > 0 && p <= 1 else { throw OpenRouterError.invalidOptions }
                topP = p
                seed = try Self.seed(value)
            @unknown default:
                throw OpenRouterError.invalidOptions
            }
        }

        let requireParameters = tools != nil || responseFormat != nil
        if requireParameters || model.routing != .init() {
            provider = Provider(sort: model.routing.sort?.rawValue,
                                allowFallbacks: model.routing.allowsFallbacks,
                                requireParameters: requireParameters)
        }
    }

    private static func seed(_ value: UInt64?) throws -> Int? {
        guard let value else { return nil }
        guard let seed = Int(exactly: value) else { throw OpenRouterError.invalidOptions }
        return seed
    }

    private static func unsupported(_ capability: LanguageModelCapabilities.Capability) -> LanguageModelError {
        .unsupportedCapability(.init(capability: capability, debugDescription: "Feature unavailable for this model."))
    }
}

extension ChatRequest {
    struct Message: Encodable {
        let role: String
        enum Content: Encodable {
            case text(String)
            case parts([Part])

            func encode(to encoder: Encoder) throws {
                var value = encoder.singleValueContainer()
                switch self {
                case .text(let text): try value.encode(text)
                case .parts(let parts): try value.encode(parts)
                }
            }
        }

        var content: Content?
        var toolCalls: [Call]?
        var toolCallID: String?

        enum CodingKeys: String, CodingKey {
            case role, content
            case toolCalls = "tool_calls"
            case toolCallID = "tool_call_id"
        }

        struct Call: Encodable {
            let id: String
            let type = "function"
            let function: Function

            struct Function: Encodable {
                let name: String
                let arguments: String
            }
        }

        init(_ entry: Transcript.Entry, model: OpenRouterModel) throws {
            func unsupported() -> LanguageModelError {
                .unsupportedTranscriptContent(.init(unsupportedContent: [entry],
                                                    debugDescription: "Unsupported transcript entry or segment."))
            }
            let segments: [Transcript.Segment]
            switch entry {
            case .instructions(let instructions):
                role = "system"
                segments = instructions.segments
            case .prompt(let prompt):
                role = "user"
                segments = prompt.segments
            case .response(let response):
                role = "assistant"
                segments = response.segments
            case .toolCalls(let calls):
                role = "assistant"
                toolCalls = calls.map {
                    Call(id: $0.id, function: .init(name: $0.toolName, arguments: $0.arguments.jsonString))
                }
                return
            case .toolOutput(let output):
                role = "tool"
                toolCallID = output.id
                segments = output.segments
            default:
                throw unsupported()
            }
            var parts = [Part]()
            var buffer = ""
            for segment in segments {
                switch segment {
                case .text(let text): buffer += text.content
                case .structure(let value): buffer += value.content.jsonString
                case .attachment(let attachment):
                    guard role == "user" else { throw unsupported() }
                    if !buffer.isEmpty {
                        parts.append(Part(type: "text", text: buffer))
                        buffer = ""
                    }
                    parts.append(try Part.attachment(attachment, model: model))
                default: throw unsupported()
                }
            }
            if parts.isEmpty {
                content = .text(buffer)
            } else {
                if !buffer.isEmpty { parts.append(Part(type: "text", text: buffer)) }
                content = .parts(parts)
            }
        }
    }
}
