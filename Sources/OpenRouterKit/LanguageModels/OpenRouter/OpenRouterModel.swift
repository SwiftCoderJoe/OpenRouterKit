//
//  OpenRouterModel.swift
//  OpenRouterKit
//
//  Created by Joseph Cardenas on 12/16/25.
//

internal import Foundation
internal import AsyncHTTPClient
internal import NIOHTTP1
internal import NIOCore
internal import NIOFoundationCompat
 
struct OpenRouterModel: Sendable, LanguageModel {
    // TODO: Expand the information stored in this struct.
    // There would be more stuff going in here, probably including provider choice and stuff like that
    
    /// The provider slug.
    let slug: String
    
    /// API Key, provided by the user.
    let apikey: String
    
    func generateTextResponse(for transcript: Transcript, then prompt: Prompt) async throws -> Response {
        var messages: [RequestPayload.Message] = []
        
        for message in transcript {
            switch message {
            case .instructions(let instructions):
                let message = RequestPayload.Message(
                    role: .system, content: instructions.text
                )
                messages.append(message)
            case .prompt(let prompt):
                let message = RequestPayload.Message(
                    role: .user, content: prompt.text
                )
                messages.append(message)
            case .response(let response):
                let message = RequestPayload.Message(
                    role: .assistant, content: response.text
                )
                messages.append(message)
            }
        }
        
        messages.append(RequestPayload.Message(role: .user, content: prompt.text))
        
        let requestPayload = RequestPayload(
            messages: messages,
            model: slug,
            max_tokens: prompt.generationOptions.maxTokens,
            temperature: prompt.generationOptions.temperature
        )
        
        do {
            let encoder = JSONEncoder()
            let requestBody = try encoder.encode(requestPayload)
            
            var request = HTTPClientRequest(url: "https://openrouter.ai/api/v1/chat/completions")
            request.method = .POST
            request.headers.add(name: "Content-Type", value: "application/json")
            
            request.headers.add(name: "Authorization", value: "Bearer \(apikey)")
            
            request.body = .bytes(requestBody)
            
            let httpresponse = try await client.execute(request, timeout: .seconds(30))
            
            // Collect the response body into Data
            guard httpresponse.status == .ok else {
                throw GenerationError.notOk
            }
            
            let responseData = try await httpresponse.body.collect(upTo: 1024 * 1024)
            let decoder = JSONDecoder()
            let responsePayload = try decoder.decode(OpenRouterModel.ResponsePayload.self, from: responseData)
            
            guard case let .NonStreamingChoice(data) = responsePayload.choices.first else {
                throw GenerationError.incorrectChoiceError
            }
                        
            guard data.message.role == .assistant && data.message.toolCalls?.isEmpty ?? true else {
                throw GenerationError.incorrectChoiceError
            }
            
            guard let message = data.message.content, let finishReason = data.finishReason else {
                throw GenerationError.noDataError
            }
                        
            let response = Response(message, id: responsePayload.id, stopReason: finishReason)
            
            return response
        } catch {
            throw error
        }
    }
    
    enum GenerationError: Error {
        case notOk
        case incorrectChoiceError
        case noDataError
    }
}

