
internal import AsyncHTTPClient
internal import Foundation


final class LanguageModelSession<Model: LanguageModel> {
    
    // MARK: Initializers
    
    public convenience init(
        model: Model,
        /* tools: [any Tool] = [], */
        instructions: String? = nil
    ) {
        self.init(
            model: model,
            transcript: instructions == nil
                ? Transcript()
                : Transcript(instructions: instructions!)
        )
    }
    
    public init(
        model: Model,
        /* tools: [any Tool] = [], */
        transcript: Transcript
    ) {
        self.model = model
        self.transcript = transcript
    }
    
    // MARK: Stored properties
    
    let model: Model
    var transcript: Transcript
    
    // MARK: Methods
    
    @discardableResult
    final func respond(to prompt: String, options: GenerationOptions = GenerationOptions()) async throws -> Response {
        try await respond(to: Prompt(prompt, id: UUID().uuidString, generationOptions: options))
    }
    
    @discardableResult
    final func respond(to prompt: Prompt) async throws -> Response {
        let returned_response = try await model.generateTextResponse(for: transcript, then: prompt)
        transcript.addConversation(prompt: prompt, response: returned_response)
        
        return returned_response
    }
}
