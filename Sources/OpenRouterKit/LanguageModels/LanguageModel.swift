//
//  LanguageModel.swift
//  OpenRouterKit
//
//  Created by Joseph Cardenas on 12/16/25.
//

internal import AsyncHTTPClient
internal let client_shared = HTTPClient()

protocol LanguageModel {
    /// Generate a single text response for a given transcript and prompt.
    ///
    /// This function does not permit the use of tools or streaming.
    func generateTextResponse(for transcript: Transcript, then prompt: Prompt) async throws -> Response
    
    var client: HTTPClient { get }
}

extension LanguageModel {
    var client: HTTPClient { client_shared }
}
