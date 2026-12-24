import Foundation
import FoundationModels

struct OpenRouterClient: Sendable {
    var session: URLSession = .shared
    private static let baseURL = URL(string: "https://openrouter.ai/api/v1")!

    func capabilities(for id: String) async throws -> Set<OpenRouterModel.Capability> {
        struct Catalog: Decodable {
            struct Model: Decodable {
                let id: String
                struct Architecture: Decodable {
                    let input_modalities: [String]?
                }
                let architecture: Architecture?
                let supportedParameters: [String]?
                enum CodingKeys: String, CodingKey {
                    case id, architecture
                    case supportedParameters = "supported_parameters"
                }
            }
            let data: [Model]
        }
        let (data, response) = try await session.data(from: Self.baseURL.appending(path: "models"))
        try validate(response)
        let catalog = try JSONDecoder().decode(Catalog.self, from: data)
        guard let model = catalog.data.first(where: { $0.id == id }) else { throw OpenRouterError.modelNotFound }
        let parameters = model.supportedParameters ?? []
        var result: Set<OpenRouterModel.Capability> = []
        if parameters.contains("tools") { result.insert(.toolCalling) }
        if parameters.contains("structured_outputs") { result.insert(.guidedGeneration) }
        let inputs = model.architecture?.input_modalities ?? []
        if inputs.contains("image") { result.insert(.vision) }
        if inputs.contains("file") { result.insert(.pdf) }
        return result
    }

    func generate(
        body: Data, apiKey: String, channel: LanguageModelExecutorGenerationChannel, request: ChatRequest
    ) async throws {
        guard !apiKey.isEmpty, apiKey.utf8.allSatisfy({ (33...126).contains($0) }) else {
            throw OpenRouterError.invalidAPIKey
        }
        var http = URLRequest(url: Self.baseURL.appending(path: "chat/completions"))
        http.httpMethod = "POST"
        http.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        http.setValue("application/json", forHTTPHeaderField: "Content-Type")
        http.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        http.httpBody = body

        do {
            let (bytes, response) = try await session.bytes(for: http)
            // Do not buffer error bodies or leave the connection running after [DONE].
            defer { bytes.task.cancel() }
            try validate(response)
            try await withTaskCancellationHandler {
                var decoder = EventDecoder()
                var stream = GenerationStream(channel: channel, request: request)
                for try await byte in bytes {
                    guard let data = try decoder.consume(byte), !data.isEmpty else { continue }
                    try Task.checkCancellation()
                    if data.elementsEqual("[DONE]".utf8) {
                        try await stream.finish()
                        return
                    }
                    try await stream.receive(data)
                }
                throw OpenRouterError.incompleteResponse
            } onCancel: {
                bytes.task.cancel()
            }
        } catch {
            try Task.checkCancellation()
            if (error as? URLError)?.code == .timedOut {
                throw LanguageModelError.timeout(.init(debugDescription: "OpenRouter timeout"))
            }
            throw error
        }
    }

    private func validate(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else { throw OpenRouterError.invalidResponse }
        guard http.statusCode == 200 else { throw OpenRouterError.failure(http.statusCode) }
    }
}
