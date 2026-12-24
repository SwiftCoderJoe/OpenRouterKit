import Foundation
import FoundationModels

/// Failures specific to OpenRouter. Standard model failures use LanguageModelError.
public enum OpenRouterError: Error, Equatable, LocalizedError {
    case invalidAPIKey
    case insufficientCredits
    case modelNotFound
    case invalidAttachment
    case invalidOptions
    case requestFailed(statusCode: Int)
    case invalidResponse
    case incompleteResponse
    case eventTooLarge

    public var errorDescription: String? {
        switch self {
        case .invalidAPIKey: "Check the OpenRouter API key."
        case .insufficientCredits: "The OpenRouter account has insufficient credits."
        case .modelNotFound: "The model is missing from the OpenRouter catalog."
        case .invalidAttachment: "Unsupported, empty or unreadable attachment."
        case .invalidOptions: "The generation options conflict or exceed the supported range."
        case .requestFailed(let status): "OpenRouter rejected the request (code \(status))."
        case .invalidResponse: "OpenRouter returned an invalid response."
        case .incompleteResponse: "OpenRouter ended the stream before completing the response."
        case .eventTooLarge: "An OpenRouter event exceeded the size limit."
        }
    }

    static func failure(_ code: Int) -> any Error {
        switch code {
        case 401: OpenRouterError.invalidAPIKey
        case 402: OpenRouterError.insufficientCredits
        case 429: LanguageModelError.rateLimited(.init(resetDate: nil, debugDescription: "OpenRouter rate limit"))
        case 408, 504: LanguageModelError.timeout(.init(debugDescription: "OpenRouter timeout"))
        default: OpenRouterError.requestFailed(statusCode: code)
        }
    }
}
