extension OpenRouterModel {
    internal struct ResponsePayload: Decodable, Equatable {
        let id: String
        
        let choices: [Choice]
        
        enum Choice: Decodable, Equatable {
            case NonStreamingChoice(NonStreamingChoiceData)
            case StreamingChoice(StreamingChoiceData)
            case NonChatChoice(NonChatChoiceData)
            
            struct NonStreamingChoiceData: Decodable, Equatable {
                let finishReason: String?
                let nativeFinishReason: String?
                
                let message: MessageContent
                
                let error: ErrorResponse?
                
                enum CodingKeys: String, CodingKey {
                    case finishReason = "finish_reason"
                    case nativeFinishReason = "native_finish_reason"
                    case message
                    case error
                }
            }
            
            struct StreamingChoiceData: Decodable, Equatable {
                let finishReason: String?
                let nativeFinishReason: String?
                
                let delta: MessageContent
                
                let error: ErrorResponse?
                
                enum CodingKeys: String, CodingKey {
                    case finishReason = "finish_reason"
                    case nativeFinishReason = "native_finish_reason"
                    case delta
                    case error
                }
            }
            
            struct NonChatChoiceData: Decodable, Equatable {
                let finishReason: String?
                let text: String
                let error: ErrorResponse?
                
                enum CodingKeys: String, CodingKey {
                    case finishReason = "finish_reason"
                    case text
                    case error
                }
            }
            
            struct MessageContent: Decodable, Equatable {
                let content: String?
                let role: OpenRouterModel.Role?
                let toolCalls: [OpenRouterModel.ToolCall]?
            }
            
            struct ErrorResponse: Decodable, Equatable {
                let code: Int
                let message: String
                
                // We cannot decode this for now.
                // let metadata: [String: Any]
            }
            
            enum CodingKeys: String, CodingKey {
                case message
                case delta
                case text
            }
            
            
            init(from decoder: any Decoder) throws {
                let container = try decoder.container(keyedBy: CodingKeys.self)
                guard !container.allKeys.isEmpty, let existingKey = container.allKeys.first else {
                    throw DecodingError.dataCorrupted(DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Unsupported message recieved."))
                }
                
                switch existingKey {
                case .message:
                    self = Choice.NonStreamingChoice(try NonStreamingChoiceData(from: decoder))
                case .delta:
                    self = Choice.StreamingChoice(try StreamingChoiceData(from: decoder))
                case .text:
                    self = Choice.NonChatChoice(try NonChatChoiceData(from: decoder))
                }
                
            }
        }
        
        let created: Int
        let model: String
        let object: Object
        
        enum Object: Decodable, Equatable {
            case completion, completionChunk
            
            init(from decoder: any Decoder) throws {
                let container = try decoder.singleValueContainer()
                let value = try container.decode(String.self)
                
                switch value {
                case "chat.completion":
                    self = ResponsePayload.Object.completion
                case "chat.completion.chunk":
                    self = ResponsePayload.Object.completionChunk
                default:
                    throw DecodingError.dataCorrupted(DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Unsupported value: \(value)"))
                }
            }
        }
        
        let systemFingerprint: String?
        
        let usage: Usage
        
        struct Usage: Decodable, Equatable {
            let promptTokens: Int
            let completionTokens: Int
            let totalTokens: Int
            
            enum CodingKeys: String, CodingKey {
                case promptTokens = "prompt_tokens"
                case completionTokens = "completion_tokens"
                case totalTokens = "total_tokens"
            }
        }
    }
}
