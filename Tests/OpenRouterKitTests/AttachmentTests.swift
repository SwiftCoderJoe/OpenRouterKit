import Foundation
import FoundationModels
import ImageIO
import Testing
@testable import OpenRouterKit

private func parts(_ fixture: Fixture) throws -> [[String: Any]] {
    let body = try json(#require(fixture.requests.first))
    let messages = try #require(body["messages"] as? [[String: Any]])
    return try #require(messages.last?["content"] as? [[String: Any]])
}

@available(iOS 27.2, macOS 27.2, visionOS 27.2, watchOS 27.2, tvOS 27.2, *)
@Test func visionSegmentsRemainInOrder() async throws {
    let fixture = Fixture()
    defer { fixture.close() }
    let model = fixture.model(capabilities: [.vision])
    let url = try #require(URL(string: "https://example.org/preview.png?token=fixture"))
    let remote = try OpenRouterAttachment(imageURL: url)
    #expect(throws: OpenRouterError.invalidAttachment) {
        try OpenRouterAttachment(imageURL: URL(filePath: "/private/example"))
    }
    let prompt = Prompt {
        "Before"
        Attachment(remote)
        "After"
    }
    try await LanguageModelSession(model: model).respond(to: prompt)
    let content = try parts(fixture)
    try #require(content.count == 3)
    #expect(content.compactMap { $0["type"] as? String } == ["text", "image_url", "text"])
    #expect(content.compactMap { $0["text"] as? String } == ["Before", "After"])
    #expect((content[1]["image_url"] as? [String: String])?["url"] == url.absoluteString)
}

@Test func localImageBecomesPNG() async throws {
    let fixture = Fixture()
    defer { fixture.close() }
    let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".png")
    defer { try? FileManager.default.removeItem(at: url) }
    let encoded = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII="
    try #require(Data(base64Encoded: encoded)).write(to: url)
    let model = fixture.model(capabilities: [.vision])
    try await LanguageModelSession(model: model).respond(to: Prompt { Attachment(imageURL: url) })
    let content = try parts(fixture)
    let image = try #require(content.first?["image_url"] as? [String: String])
    #expect(image["url"]?.hasPrefix("data:image/png;base64,iVBOR") == true)
    #expect(image["url"]?.contains(url.path) == false)
}

@Test func rejectImagesWithoutVisionBeforeCredentials() async throws {
    let model = OpenRouterModel("text", apiKey: {
        Issue.record("Unexpected credential lookup")
        throw OpenRouterError.invalidAPIKey
    })
    let encoded = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII="
    let bytes = try #require(Data(base64Encoded: encoded))
    let source = try #require(CGImageSourceCreateWithData(bytes as CFData, nil))
    let image = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
    let prompt = Prompt { Attachment(image) }
    do {
        try await LanguageModelSession(model: model).respond(to: prompt)
        Issue.record("Expected failure")
    } catch LanguageModelError.unsupportedCapability {}
}

@available(iOS 27.2, macOS 27.2, visionOS 27.2, watchOS 27.2, tvOS 27.2, *)
@Test func dataAttachments() async throws {
    let fixture = Fixture()
    defer { fixture.close() }
    let model = fixture.model(capabilities: [.vision, .pdf])
    #expect(try await model.supportsDataAttachmentType(.pdf))
    #expect(try await !model.supportsDataAttachmentType(.audio))
    #expect(throws: OpenRouterError.invalidAttachment) {
        try OpenRouterAttachment(data: Data(), type: .pdf)
    }
    let document = try OpenRouterAttachment(data: Data("%PDF-".utf8), type: .pdf)
    let image = try OpenRouterAttachment(data: Data("GIF89a".utf8), type: .gif)
    let prompt = Prompt {
        "Compare"
        Attachment(document)
        Attachment(image)
    }
    try await LanguageModelSession(model: model).respond(to: prompt)
    let content = try parts(fixture)
    try #require(content.count == 3)
    #expect((content[1]["file"] as? [String: String])?["file_data"] == "data:application/pdf;base64,JVBERi0=")
    #expect((content[2]["image_url"] as? [String: String])?["url"] == "data:image/gif;base64,R0lGODlh")
}

@Test func mediaDiscovery() async throws {
    let catalog = #"{"data":[{"id":"test/model","architecture":{"input_modalities":["image","file","text"]}}]}"#
    let fixture = Fixture([.init(body: catalog)])
    defer { fixture.close() }
    let features = try await fixture.client().capabilities(for: "test/model")
    #expect(features == [.vision, .pdf])
}
