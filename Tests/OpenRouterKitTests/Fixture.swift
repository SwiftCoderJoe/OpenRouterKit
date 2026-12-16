import Foundation
import Synchronization
@testable import OpenRouterKit

/// Each test owns a URLSession. The protocol intercepts every URL in that session.
final class Fixture: Sendable {
    struct Reply: Sendable {
        var body: String
        var status = 200
        var holdOpen = false
    }

    static let answer = """
    : OPENROUTER PROCESSING

    data: {"id":"gen-1","model":"actual","choices":[{"delta":{"role":"assistant"}}]}

    data: {"id":"gen-1","model":"actual","choices":[{"delta":{"content":"Hello"}}]}

    data: {"choices":[{"delta":{"content":" 🌍"}}]}

    data: {"choices":[{"delta":{},"finish_reason":"stop"}]}

    data: {"choices":[],"usage":{"prompt_tokens":12,"completion_tokens":5,"prompt_tokens_details":{"cached_tokens":2},"completion_tokens_details":{"reasoning_tokens":1}}}

    data: [DONE]

    """ + "\n"

    private let id = UUID().uuidString
    private let replies: Mutex<[Reply]>
    private let captured = Mutex<[URLRequest]>([])
    let stopped = Mutex(false)

    var requests: [URLRequest] { captured.withLock { $0 } }

    init(_ replies: [Reply] = [Reply(body: Fixture.answer)]) {
        self.replies = Mutex(replies)
        Stub.registry.withLock { $0[id] = self }
    }

    func close() {
        Stub.registry.withLock { $0[id] = nil }
    }

    func client() -> OpenRouterClient {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [Stub.self]
        config.httpAdditionalHeaders = ["X-Fixture": id]
        config.timeoutIntervalForRequest = 5
        return OpenRouterClient(session: URLSession(configuration: config))
    }

    func model(
        key: String = "fixture", capabilities: Set<OpenRouterModel.Capability> = [],
        routing: OpenRouterModel.Routing = .init()
    ) -> OpenRouterModel {
        var model = OpenRouterModel("test/model", apiKey: key, capabilities: capabilities, routing: routing)
        model.client = client()
        return model
    }

    private final class Stub: URLProtocol, @unchecked Sendable {
        static let registry = Mutex<[String: Fixture]>([:])

        override class func canInit(with request: URLRequest) -> Bool { true }
        override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

        private var fixture: Fixture? {
            let id = request.value(forHTTPHeaderField: "X-Fixture") ?? ""
            return Self.registry.withLock { $0[id] }
        }

        override func startLoading() {
            guard let fixture else {
                client?.urlProtocol(self, didFailWithError: URLError(.badURL))
                return
            }
            var copy = request
            if let input = request.httpBodyStream {
                input.open()
                defer { input.close() }
                var buffer = [UInt8](repeating: 0, count: 4096)
                var body = Data()
                while input.hasBytesAvailable {
                    let n = input.read(&buffer, maxLength: buffer.count)
                    if n <= 0 { break }
                    body.append(contentsOf: buffer.prefix(n))
                }
                copy.httpBody = body
            }
            fixture.captured.withLock { $0.append(copy) }
            guard let reply = fixture.replies.withLock({ $0.isEmpty ? nil : $0.removeFirst() }) else {
                client?.urlProtocol(self, didFailWithError: URLError(.resourceUnavailable))
                return
            }
            let response = HTTPURLResponse(url: request.url!, statusCode: reply.status,
                                           httpVersion: nil, headerFields: ["Content-Type": "text/event-stream"])!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data(reply.body.utf8))
            if !reply.holdOpen { client?.urlProtocolDidFinishLoading(self) }
        }

        override func stopLoading() {
            fixture?.stopped.withLock { $0 = true }
        }
    }
}
