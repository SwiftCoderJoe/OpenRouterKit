import Foundation
import FoundationModels

/// An OpenRouter provider for a Foundation Models session.
/// The initializer performs no I/O and enables text generation by default.
public struct OpenRouterModel: LanguageModel {
    public enum Capability: Sendable, Hashable {
        case guidedGeneration
        case toolCalling
        case vision
        case pdf
    }

    /// Preferences for routing between providers of the same model.
    public struct Routing: Sendable, Equatable {
        public enum Sort: String, Sendable {
            case price, latency, throughput
        }

        public var sort: Sort?
        public var allowsFallbacks: Bool

        public init(sort: Sort? = nil, allowsFallbacks: Bool = true) {
            self.sort = sort
            self.allowsFallbacks = allowsFallbacks
        }
    }

    public let id: String
    public let routing: Routing
    public let capabilities: LanguageModelCapabilities
    public let supportsPDF: Bool
    private let apiKey: @Sendable () async throws -> String
    var client = OpenRouterClient()

    /// Use a key already available in memory. Avoid embedding secrets in an app.
    public init(
        _ id: String,
        apiKey: String,
        capabilities: Set<Capability> = [],
        routing: Routing = .init()
    ) {
        self.init(id, apiKey: { apiKey }, capabilities: capabilities, routing: routing)
    }

    /// Resolves the credential once for each request, after validating the transcript.
    public init(
        _ id: String,
        apiKey: @escaping @Sendable () async throws -> String,
        capabilities: Set<Capability> = [],
        routing: Routing = .init()
    ) {
        self.id = id
        self.apiKey = apiKey
        self.routing = routing
        self.supportsPDF = capabilities.contains(.pdf)
        self.capabilities = .init(capabilities.compactMap { capability in
            switch capability {
            case .guidedGeneration: .guidedGeneration
            case .toolCalling: .toolCalling
            case .vision: .vision
            case .pdf: nil
            }
        })
    }

    /// Look up supported features in OpenRouter's public model catalog.
    public static func discover(
        _ id: String, apiKey: String, routing: Routing = .init()
    ) async throws -> Self {
        try await discover(id, apiKey: { apiKey }, routing: routing)
    }

    /// Catalog discovery doesn't require access to the credential.
    public static func discover(
        _ id: String,
        apiKey: @escaping @Sendable () async throws -> String,
        routing: Routing = .init()
    ) async throws -> Self {
        let capabilities = try await OpenRouterClient().capabilities(for: id)
        return Self(id, apiKey: apiKey, capabilities: capabilities, routing: routing)
    }

    /// Executors have no per-model state. Sessions may safely reuse the same executor.
    public struct Configuration: Sendable, Hashable {}
    public var executorConfiguration: Configuration { Configuration() }

    public struct Executor: LanguageModelExecutor {
        public init(configuration: OpenRouterModel.Configuration) throws {}

        public func respond(
            to request: LanguageModelExecutorGenerationRequest,
            model: OpenRouterModel,
            streamingInto channel: LanguageModelExecutorGenerationChannel
        ) async throws {
            try Task.checkCancellation()
            let payload = try ChatRequest(request, model: model)
            let body = try payload.encoded()
            let key = try await model.apiKey()
            try Task.checkCancellation()
            try await model.client.generate(body: body, apiKey: key, channel: channel, request: payload)
        }
    }
}
