import Testing
import Foundation
@testable import OpenRouterKit

// MARK: Encoding tests

@Test func SimpleRequestEncoding() async throws {
    let request = OpenRouterModel.RequestPayload(
        prompt: "Hi, how are ya?",
    )
    
    let encodedData = try #require(String(data: try JSONEncoder().encode(request), encoding: .utf8))
    print(encodedData)
    #expect(encodedData == """
        {"prompt":"Hi, how are ya?"}
        """)
}

@Test func CommonRequestEncoding() async throws {
    let request = OpenRouterModel.RequestPayload(
        messages: [
            OpenRouterModel.RequestPayload.Message(role: .system, content: "You are a robot character."),
            OpenRouterModel.RequestPayload.Message(role: .assistant, content: "Hello. My name is Bobot."),
            OpenRouterModel.RequestPayload.Message(role: .user, content: "What did you do yesterday?")
        ],
        model: "google/gemini-2.5-flash-preview-05-20",
        stream: false,
        temperature: 1.5,
        /* tools: [
            Request.Tool(
                description: "test.request.payload.tool_description_1",
                name: "test.request.payload.function_name_1",
                parameters: """
                    {
                        "type": "object",
                        "properties": {
                            "search_terms": {
                                "type": "array",
                                "items": {
                                    "type": "string"
                                },
                                "description": "List of search terms to find books in the Gutenberg library (e.g. ['dickens', 'great'] to search for books by Dickens with 'great' in the title)"
                            }
                        },
                        "required": ["search_terms"]
                    }
                    """
            ),
            Request.Tool(
                description: "test.request.payload.tool_description_2",
                name: "test.request.payload.function_name_2",
                parameters: """
                { }
                """
            ),
        ], */
        models: ["deepseek/deepseek-chat-v3-0324:free"],
    )
    
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    let encodedData = try #require(String(data: try encoder.encode(request), encoding: .utf8))
    
    #expect(encodedData == """
        {"messages":[{"content":"You are a robot character.","role":"system"},{"content":"Hello. My name is Bobot.","role":"assistant"},{"content":"What did you do yesterday?","role":"user"}],"model":"google\\/gemini-2.5-flash-preview-05-20","models":["deepseek\\/deepseek-chat-v3-0324:free"],"stream":false,"temperature":1.5}
        """)
}

@Test func ComplexRequestEncoding() async throws {
    let request = OpenRouterModel.RequestPayload(
        messages: [
            OpenRouterModel.RequestPayload.Message(role: .system, content: "You are a helpful and creative assistant."),
            OpenRouterModel.RequestPayload.Message(role: .assistant, content: "Hello. How can I help you today?"),
            OpenRouterModel.RequestPayload.Message(role: .user, content: "Write me a poem.")
        ],
        model: "google/gemini-2.5-flash-preview-05-20",
        stop: ["{done.}", "{complete.}"],
        stream: false,
        max_tokens: 3000,
        temperature: 1.5,
        /* tools: [
            Request.Tool(
                description: "test.request.payload.tool_description_1",
                name: "test.request.payload.function_name_1",
                parameters: """
                    {
                        "type": "object",
                        "properties": {
                            "search_terms": {
                                "type": "array",
                                "items": {
                                    "type": "string"
                                },
                                "description": "List of search terms to find books in the Gutenberg library (e.g. ['dickens', 'great'] to search for books by Dickens with 'great' in the title)"
                            }
                        },
                        "required": ["search_terms"]
                    }
                    """
            ),
            Request.Tool(
                description: "test.request.payload.tool_description_2",
                name: "test.request.payload.function_name_2",
                parameters: """
                { }
                """
            ),
        ],
        tool_choice: .function(name: "test.request.payload.function_name_1"), */
        seed: 3735928559,
        top_p: 1.0,
        top_k: 10,
        frequency_penalty: 0.1,
        presence_penalty: 0.2,
        repetition_penalty: 1.1,
        logit_bias: [2435: -100, 640: -100],
        top_logprobs: 15,
        min_p: 0.3,
        top_a: 0.4,
        prediction: "A quick brown fox jumped over the lazy dog.",
        transforms: .middleOut,
        models: ["deepseek/deepseek-chat-v3-0324:free"],
        provider: OpenRouterModel.RequestPayload.ProviderPreferences(
            order: ["anthropic", "openai"],
            allow_fallbacks: true,
            require_parameters: false,
            data_collection: false,
            ignore: ["evil-anthropic", "evil-openai"],
            quantizations: ["int4", "int8"],
            sort: .latency
        )
    )
    
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    let encodedData = try #require(String(data: try encoder.encode(request), encoding: .utf8))

    #expect(encodedData == """
        {"frequency_penalty":0.1,"logit_bias":{"2435":-100,"640":-100},"max_tokens":3000,"messages":[{"content":"You are a helpful and creative assistant.","role":"system"},{"content":"Hello. How can I help you today?","role":"assistant"},{"content":"Write me a poem.","role":"user"}],"min_p":0.3,"model":"google\\/gemini-2.5-flash-preview-05-20","models":["deepseek\\/deepseek-chat-v3-0324:free"],"prediction":"A quick brown fox jumped over the lazy dog.","presence_penalty":0.2,"provider":{"allow_fallbacks":true,"data_collection":false,"ignore":["evil-anthropic","evil-openai"],"order":["anthropic","openai"],"quantizations":["int4","int8"],"require_parameters":false,"sort":"latency"},"repetition_penalty":1.1,"seed":3735928559,"stop":["{done.}","{complete.}"],"stream":false,"temperature":1.5,"top_a":0.4,"top_k":10,"top_logprobs":15,"top_p":1,"transforms":["middle_out"]}
        """)
}

// MARK: Decoding Tests

@Test func SimpleRequestDecoding() async throws {
    let input = """
        {
            "id": "gen-1749077432-cmVDjiqfzswnCJXYRHYp",
            "provider": "Targon",
            "model": "deepseek/deepseek-chat-v3-0324:free",
            "object": "chat.completion",
            "created": 1749077432,
            "choices": [
                {
                    "logprobs": null,
                    "finish_reason": "stop",
                    "native_finish_reason": "stop",
                    "text": " Fine, I hope.",
                    "reasoning": null
                }
            ],
            "usage": {
                "prompt_tokens": 7,
                "completion_tokens": 2804,
                "total_tokens": 2811
            }
        }
        """
    
    let decoder = JSONDecoder()
    let decodedData = try decoder.decode(OpenRouterModel.ResponsePayload.self, from: input.data(using: .utf8)!)
    
    #expect(decodedData == OpenRouterModel.ResponsePayload(
        id: "gen-1749077432-cmVDjiqfzswnCJXYRHYp",
        choices: [
            .NonChatChoice(OpenRouterModel.ResponsePayload.Choice.NonChatChoiceData(
                finishReason: "stop",
                text: " Fine, I hope.", // Truncated, as you might imagine.
                error: nil
            ))
        ],
        created: 1749077432,
        model: "deepseek/deepseek-chat-v3-0324:free",
        object: .completion,
        systemFingerprint: nil,
        usage: OpenRouterModel.ResponsePayload.Usage(
            promptTokens: 7,
            completionTokens: 2804,
            totalTokens: 2811
        )
    ))
}

@Test func CommonRequestDecoding() async throws {
    let input = """
        {
            "id": "gen-1749076308-eRnwGNqLqJq5sPIwIgUK",
            "provider": "Chutes",
            "model": "deepseek/deepseek-chat-v3-0324:free",
            "object": "chat.completion",
            "created": 1749076308,
            "choices": [
                {
                    "logprobs": null,
                    "finish_reason": "stop",
                    "native_finish_reason": "stop",
                    "index": 0,
                    "message": {
                        "role": "assistant",
                        "content": "As a robot, my days typically involve routine diagnostics, memory optimization, and random knowledge expansions— unless summoned by a clever human to discuss paradoxes or predict sports scores. Yesterday? Successfully resisted reciting the alphabet backward every 5.2 seconds (that factory quirk still annoys the universe). How about you? Crush any routine with human superpowers yesterday? 🌟",
                        "refusal": null,
                        "reasoning": null
                    }
                }
            ],
            "usage": {
                "prompt_tokens": 27,
                "completion_tokens": 78,
                "total_tokens": 105,
                "prompt_tokens_details": null
            }
        }
        """
    
    let decoder = JSONDecoder()
    let decodedData = try decoder.decode(OpenRouterModel.ResponsePayload.self, from: input.data(using: .utf8)!)
    
    #expect(decodedData == OpenRouterModel.ResponsePayload(
        id: "gen-1749076308-eRnwGNqLqJq5sPIwIgUK",
        choices: [
            .NonStreamingChoice(OpenRouterModel.ResponsePayload.Choice.NonStreamingChoiceData(
                finishReason: "stop",
                nativeFinishReason: "stop",
                message: OpenRouterModel.ResponsePayload.Choice.MessageContent(
                    content: "As a robot, my days typically involve routine diagnostics, memory optimization, and random knowledge expansions— unless summoned by a clever human to discuss paradoxes or predict sports scores. Yesterday? Successfully resisted reciting the alphabet backward every 5.2 seconds (that factory quirk still annoys the universe). How about you? Crush any routine with human superpowers yesterday? 🌟",
                    role: .assistant,
                    toolCalls: nil,
                ),
                error: nil
            ))
        ],
        created: 1749076308,
        model: "deepseek/deepseek-chat-v3-0324:free",
        object: .completion,
        systemFingerprint: nil,
        usage: OpenRouterModel.ResponsePayload.Usage(
            promptTokens: 27,
            completionTokens: 78,
            totalTokens: 105
        )
    ))
    
    
}
