//
//  Transcript.swift
//  OpenRouterKit
//
//  Created by Joseph Cardenas on 12/16/25.
//

internal import Foundation

struct Transcript: Sendable, Equatable, RandomAccessCollection {
    internal init() { self.init(instructions: "") }
    
    internal init(instructions: String) {
        store = [ .instructions(Instructions(instructions)) ]
    }
    
    public typealias Index = Int
    
    public var startIndex: Int { store.startIndex }
    public var endIndex: Int { store.endIndex }
    public subscript(index: Int) -> Transcript.Entry { return store[index] }
    
    internal mutating func addConversation(prompt: Prompt, response: Response) {
        store.append(.prompt(prompt))
        store.append(.response(response))
    }
    
    public enum Entry: Sendable, Identifiable, Equatable {
        /// Instructions, often provided by the developer of the application.
        case instructions(Instructions)

        /// A prompt, typically followed by a response or tool call.
        case prompt(Prompt)

        /// A tool call containing a tool name and the arguments to invoke it with.
        // case toolCalls(Transcript.ToolCalls)

        /// A tool output provided back to the model.
        // case toolOutput(Transcript.ToolOutput)

        /// A response from the given model.
        case response(Response)
        
        public var id: String {
            switch self {
            case .instructions(let item):
                item.id
            case .prompt(let item):
                item.id
            case .response(let item):
                item.id
            }
        }
    }
    
    private var store: [Entry]
}

public struct Instructions: Sendable, Identifiable, Equatable {
    public init(_ instructions: String) {
        self.text = instructions
        self.id = UUID().uuidString
    }
    
    public init(_ instructions: String, id: String) {
        self.text = instructions
        self.id = id
    }
    
    public let id: String
    internal let text: String
}

public struct Response: Sendable, Identifiable, Equatable {
    public init(_ response: String) {
        self.text = response
        self.id = UUID().uuidString
        self.stopReason = ""
    }
    
    public init(_ response: String, id: String, stopReason: String) {
        self.text = response
        self.id = id
        self.stopReason = stopReason
    }
    
    public let id: String
    public let stopReason: String // TODO: Should have a better default value
    public let text: String
}

public struct Prompt: Sendable, Identifiable, Equatable {
    public init(_ prompt: String) {
        self.text = prompt
        self.id = UUID().uuidString
        self.generationOptions = GenerationOptions()
    }
    
    public init(_ prompt: String, id: String, generationOptions: GenerationOptions) {
        self.text = prompt
        self.id = id
        self.generationOptions = generationOptions
    }
    
    public let id: String
    internal let text: String
    internal let generationOptions: GenerationOptions
}

public struct GenerationOptions: Equatable, Sendable {
    var temperature: Double?
    var maxTokens: Int?
}
