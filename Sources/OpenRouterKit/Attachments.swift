import Foundation
import FoundationModels
import ImageIO
import UniformTypeIdentifiers

/// Raw file bytes for a user prompt. Use a supported image type or PDF.
@available(iOS 27.2, macOS 27.2, visionOS 27.2, watchOS 27.2, tvOS 27.2, *)
public struct OpenRouterAttachment: DataAttachmentRepresentable {
    public let transcriptRepresentation: Transcript.DataAttachment

    public init(_ attachment: Transcript.DataAttachment) throws {
        guard !attachment.content.isEmpty, attachment.contentType == .pdf ||
            attachment.contentType == remoteImageType || imageTypes.contains(attachment.contentType) else { throw OpenRouterError.invalidAttachment }
        if attachment.contentType == remoteImageType {
            _ = try remoteImageURL(attachment.content)
        }
        transcriptRepresentation = attachment
    }

    /// Forward an HTTPS URL directly to the provider without a local image download.
    public init(imageURL: URL) throws {
        try self.init(data: Data(imageURL.absoluteString.utf8), type: remoteImageType)
    }

    public init(data: Data, type: UTType) throws {
        try self.init(.init(contentType: type, content: data))
    }
}

private let remoteImageType = UTType(exportedAs: "com.swiftcoderjoe.openrouterkit.image-url", conformingTo: .url)

private func remoteImageURL(_ data: Data) throws -> String {
    guard let text = String(data: data, encoding: .utf8),
          let url = URL(string: text, encodingInvalidCharacters: false),
          url.scheme?.lowercased() == "https", let host = url.host, !host.isEmpty,
          url.user == nil, url.password == nil else { throw OpenRouterError.invalidAttachment }
    return url.absoluteString
}

private let imageTypes: Set<UTType> = [.png, .jpeg, .gif, .webP]

extension OpenRouterModel {
    @available(iOS 27.2, macOS 27.2, visionOS 27.2, watchOS 27.2, tvOS 27.2, *)
    public nonisolated(nonsending) func supportsDataAttachmentType(_ type: UTType) async throws -> Bool {
        type == .pdf ? supportsPDF : capabilities.contains(.vision) && (type == remoteImageType || imageTypes.contains(type))
    }
}

extension ChatRequest.Message {
    struct Part: Encodable {
        struct Image: Encodable { let url: String }
        struct File: Encodable {
            let filename: String
            let file_data: String
        }

        let type: String
        var text: String?
        var image_url: Image?
        var file: File?

        static func attachment(_ segment: Transcript.AttachmentSegment, model: OpenRouterModel) throws -> Part {
            if #available(iOS 27.2, macOS 27.2, visionOS 27.2, watchOS 27.2, tvOS 27.2, *),
               case .data(let data) = segment.content {
                guard !data.content.isEmpty else { throw OpenRouterError.invalidAttachment }
                if data.contentType == .pdf {
                    guard model.supportsPDF else { throw OpenRouterError.invalidAttachment }
                    let url = "data:application/pdf;base64," + data.content.base64EncodedString()
                    return Part(type: "file", file: File(filename: "document.pdf", file_data: url))
                }
                try requireVision(model)
                if data.contentType == remoteImageType {
                    return try imageURL(remoteImageURL(data.content))
                }
                guard imageTypes.contains(data.contentType), let mime = data.contentType.preferredMIMEType
                else { throw OpenRouterError.invalidAttachment }
                return imageURL("data:\(mime);base64," + data.content.base64EncodedString())
            }
            guard case .image(let image) = segment.content else { throw OpenRouterError.invalidAttachment }
            try requireVision(model)
            // Never send a local path. Decode file-backed images explicitly so missing files throw.
            let pixels: CGImage
            if let url = image.url {
                guard url.isFileURL, let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                      let decoded = CGImageSourceCreateImageAtIndex(source, 0, nil)
                else { throw OpenRouterError.invalidAttachment }
                pixels = decoded
            } else {
                pixels = image.cgImage
            }
            let bytes = NSMutableData()
            guard let destination = CGImageDestinationCreateWithData(
                bytes, UTType.png.identifier as CFString, 1, nil
            ) else { throw OpenRouterError.invalidAttachment }
            CGImageDestinationAddImage(destination, pixels, [
                kCGImagePropertyOrientation: image.orientation.rawValue
            ] as CFDictionary)
            guard CGImageDestinationFinalize(destination) else { throw OpenRouterError.invalidAttachment }
            return imageURL("data:image/png;base64," + (bytes as Data).base64EncodedString())
        }

        private static func imageURL(_ url: String) -> Part {
            Part(type: "image_url", image_url: Image(url: url))
        }

        private static func requireVision(_ model: OpenRouterModel) throws {
            guard model.capabilities.contains(.vision) else {
                throw LanguageModelError.unsupportedCapability(.init(
                    capability: .vision, debugDescription: "Choose a model that accepts images."))
            }
        }
    }
}
