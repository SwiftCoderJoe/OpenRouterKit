import Foundation

/// Fields used by the adapter. Content and accounting often arrive in separate events.
struct ChatChunk: Decodable {
    let id: String?
    let model: String?
    let choices: [Choice]?
    let usage: Usage?
    let error: Failure?

    struct Failure: Decodable {
        let code: Int
    }

    struct Choice: Decodable {
        let delta: Delta?
        let finishReason: String?
        let error: Failure?
    }

    struct Delta: Decodable {
        let content: String?
        let refusal: String?
        let toolCalls: [ToolFragment]?
    }

    struct ToolFragment: Decodable {
        let index: Int
        let id: String?
        let function: Function?

        struct Function: Decodable {
            let name: String?
            let arguments: String?
        }
    }

    struct Usage: Decodable {
        let promptTokens: Int
        let completionTokens: Int
        let promptTokensDetails: Input?
        let completionTokensDetails: Output?

        struct Input: Decodable {
            let cachedTokens: Int?
        }

        struct Output: Decodable {
            let reasoningTokens: Int?
        }
    }
}
