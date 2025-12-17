internal import Foundation

extension OpenRouterModel {
    /// Represents the request payload sent to the OpenRouter API for chat completions.
    internal struct RequestPayload: Encodable {
        init(prompt: String,
             model: String? = nil,
             stop: [String]? = nil,
             stream: Bool? = nil,
             max_tokens: Int? = nil,
             temperature: Double? = nil,
             /*tools: [Tool]? = nil,
             tool_choice: ToolChoice? = nil, */
             seed: Int? = nil,
             top_p: Double? = nil,
             top_k: Int? = nil,
             frequency_penalty: Double? = nil,
             presence_penalty: Double? = nil,
             repetition_penalty: Double? = nil,
             logit_bias: [Int : Double]? = nil,
             top_logprobs: Int? = nil,
             min_p: Double? = nil,
             top_a: Double? = nil,
             prediction: String? = nil,
             transforms: PromptTransformation? = nil,
             models: [String]? = nil,
             provider: ProviderPreferences? = nil
        ) {
            self.content = .prompt(prompt)
            self.model = model
            self.stop = stop
            self.stream = stream
            self.max_tokens = max_tokens
            self.temperature = temperature
            /* self.tools = tools
            self.tool_choice = tool_choice */
            self.seed = seed
            self.top_p = top_p
            self.top_k = top_k
            self.frequency_penalty = frequency_penalty
            self.presence_penalty = presence_penalty
            self.repetition_penalty = repetition_penalty
            self.logit_bias = logit_bias
            self.top_logprobs = top_logprobs
            self.min_p = min_p
            self.top_a = top_a
            self.prediction = prediction
            self.transforms = transforms
            self.models = models
            self.provider = provider
        }
        
        init(messages: [Message],
             model: String? = nil,
             stop: [String]? = nil,
             stream: Bool? = nil,
             max_tokens: Int? = nil,
             temperature: Double? = nil,
             /* tools: [Tool]? = nil,
             tool_choice: ToolChoice? = nil, */
             seed: Int? = nil,
             top_p: Double? = nil,
             top_k: Int? = nil,
             frequency_penalty: Double? = nil,
             presence_penalty: Double? = nil,
             repetition_penalty: Double? = nil,
             logit_bias: [Int : Double]? = nil,
             top_logprobs: Int? = nil,
             min_p: Double? = nil,
             top_a: Double? = nil,
             prediction: String? = nil,
             transforms: PromptTransformation? = nil,
             models: [String]? = nil,
             provider: ProviderPreferences? = nil
        ) {
            self.content = .messages(messages)
            self.model = model
            self.stop = stop
            self.stream = stream
            self.max_tokens = max_tokens
            self.temperature = temperature
            /* self.tools = tools
            self.tool_choice = tool_choice */
            self.seed = seed
            self.top_p = top_p
            self.top_k = top_k
            self.frequency_penalty = frequency_penalty
            self.presence_penalty = presence_penalty
            self.repetition_penalty = repetition_penalty
            self.logit_bias = logit_bias
            self.top_logprobs = top_logprobs
            self.min_p = min_p
            self.top_a = top_a
            self.prediction = prediction
            self.transforms = transforms
            self.models = models
            self.provider = provider
        }
        
        // MARK: Core Parameters
        
        let content: RequestContent

        /// The identifier of the model to use for the request (e.g., "openai/gpt-4o").
        ///
        /// If unspecified, OpenRouter uses the user's default model configured in their account settings.
        let model: String?

        // MARK: Response Control

        /// Allows forcing the model to produce output in a specific format, typically a JSON object.
        ///
        /// The value should be a string representing the desired JSON structure (e.g., `"{ \"type\": \"json_object\" }"`).
        /// Check the OpenRouter models page (https://openrouter.ai/models) or the API documentation
        /// (https://openrouter.ai/docs/api-reference#request-body) to see which models support this feature.
        // let response_format: ResponseFormat?
        // We're opting out of this feature for now.

        /// A list of sequences at which the model should stop generating tokens.
        /// The generation will stop before including the stop sequence.
        let stop: [String]?

        /// If set to `true`, the API will stream responses back incrementally using Server-Sent Events (SSE).
        /// If `false` (default), the full response is returned after generation is complete.
        let stream: Bool?

        // MARK: Generation Parameters (LLM Parameters)
        // See: https://openrouter.ai/docs/api-reference/parameters
        // TODO: Test API behavior if an invalid value is passed.

        /// The maximum number of tokens the model should generate in the response.
        ///
        /// The total number of tokens (prompt + completion) cannot exceed the model's context length.
        /// The value must be at least 1 and less than the model's `context_length`.
        let max_tokens: Int?

        /// Controls the randomness of the output. Higher values (e.g., 0.8) make the output more random and creative,
        /// while lower values (e.g., 0.2) make it more deterministic and focused.
        ///
        /// A value of 0 makes the output deterministic (if `top_p` and `top_k` are also fixed).
        /// Recommended range: [0.0, 2.0). Note: Some models might have different effective ranges.
        let temperature: Double? // Changed to Double as temperature is usually a float

        // MARK: Tool Calling
        // Not available right now.
        
        /// A list of tools the model may call.
        ///
        /// OpenRouter passes this directly to providers supporting the OpenAI tool format.
        /// For others, it may transform the tools or represent them in the prompt (e.g., as YAML).
        // let tools: [Tool]?

        /// Controls how the model uses the provided tools.
        // let tool_choice: ToolChoice?

        // MARK: Advanced Generation Parameters

        /// An integer seed for reproducible outputs. If specified, repeated requests with the
        /// same parameters and seed should produce the same result (determinism not guaranteed across all models/providers).
        let seed: Int?

        /// Nucleus sampling parameter. The model considers only the tokens whose cumulative probability mass exceeds `top_p`.
        /// Lower values restrict the sampling pool more. A value of 1.0 considers all tokens.
        /// Recommended range: (0.0, 1.0].
        let top_p: Double? // Changed to Double

        /// Top-K sampling parameter. The model considers only the `top_k` most likely tokens at each step.
        /// Higher values widen the selection pool. Set to 0 to disable.
        /// Range: [0, infinity). Not available for standard OpenAI models via OpenRouter, but supported by others.
        let top_k: Int? // Changed to Int as per docs, usually an integer

        /// Penalizes new tokens based on their frequency in the text generated so far, discouraging repetition.
        /// Positive values decrease the likelihood of frequently occurring tokens.
        /// Range: [-2.0, 2.0].
        let frequency_penalty: Double? // Changed to Double

        /// Penalizes new tokens based on whether they appear in the text generated so far, encouraging topic diversity.
        /// Positive values decrease the likelihood of tokens already present.
        /// Range: [-2.0, 2.0].
        let presence_penalty: Double? // Changed to Double

        /// Penalizes tokens based on their repetition within a recent window, discouraging verbatim repetition.
        /// Higher values (> 1.0) penalize repetition more strongly.
        /// Range: (0.0, 2.0].
        let repetition_penalty: Double? // Changed to Double

        /// Modifies the probability of specific tokens appearing in the output.
        /// Provide a dictionary mapping token IDs (integers) to bias values (floats, typically -100 to 100).
        /// Positive values increase likelihood, negative values decrease it.
        let logit_bias: [Int: Double]? // Changed key to String (often token IDs are strings in APIs) and value to Double

        /// BETA: If specified, the response will include the log probabilities of the `top_logprobs` most likely tokens
        /// for each generated token. Currently only supported by select models (e.g., OpenAI).
        /// Range: [0, 20].
        let top_logprobs: Int? // Integer only

        /// Minimum probability threshold for token selection. Tokens below this probability are excluded.
        /// Range: [0.0, 1.0].
        let min_p: Double? // Changed to Double

        /// Top-A sampling parameter. Selects from the smallest set of tokens whose cumulative probability exceeds `top_a`.
        /// Range: [0.0, 1.0].
        let top_a: Double? // Changed to Double

        /// Reduce latency by providing the model with a predicted output.
        ///
        /// See the [OpenAI documentation](https://platform.openai.com/docs/guides/latency-optimization#use-predicted-outputs)
        /// Support varies by model and provider. Certain other features are disabled when prediction is enabled.
        let prediction: String?

        // MARK: OpenRouter-Specific Parameters

        /// Specifies minimizations to apply to the prompt when it exceeds the context length.
        ///
        /// By default, transformations are applied only for models with a context window less than 8k.
        /// See [Prompt Transforms](https://openrouter.ai/docs/transforms)
        let transforms: PromptTransformation?

        /// Specifies an ordered list of fallback models to try if the primary `model` fails (e.g., due to capacity issues).
        /// Models are tried in the order listed.
        ///
        /// See [Model Routing](https://openrouter.ai/docs/model-routing)
        let models: [String]? // Optional, default is empty []

        /// Specifies preferences for routing the request to specific model providers (e.g., OpenAI, Anthropic, Google).
        ///
        /// See (Provider Routing)[https://openrouter.ai/docs/provider-routing]
        let provider: ProviderPreferences?

        // MARK: - Nested Enums and Structs
        
        /// Codes either a single prompt or a series of messages.
        enum RequestContent: Encodable {
            /// A single prompt string. Use this for simpler, non-chat interactions.
            case prompt(String)
            
            /// An array of message objects describing the conversation history.
            case messages([Message])
            
            enum CodingKeys: String, CodingKey {
                case prompt
                case messages
            }
            
            func encode(to encoder: any Encoder) throws {
                var container: KeyedEncodingContainer<RequestPayload.RequestContent.CodingKeys> = encoder.container(keyedBy: CodingKeys.self)
                switch self {
                case .prompt(let value):
                    try container.encode(value, forKey: CodingKeys.prompt)
                case .messages(let value):
                    try container.encode(value, forKey: CodingKeys.messages)
                }
            }
        }

        /// Specifies the format for the model's response.
        struct ResponseFormat: Encodable {
            /// The type of response format. Must be set to `"json_object"`.
            let type: String = "json_object"
        }

        /// Represents a single message in the conversation history.
        struct Message: Codable {
            /// The role of the message author.
            let role: OpenRouterModel.Role
            /// The content of the message.
            let content: String
            /// Optional: The name of the tool call associated with this message (for `tool` role).
            let tool_call_id: String?
            /// Optional: Tool calls requested by the assistant (for `assistant` role).
            let tool_calls: [OpenRouterModel.ToolCall]?

            // Initializer for convenience
            init(role: OpenRouterModel.Role, content: String, tool_call_id: String? = nil, tool_calls: [OpenRouterModel.ToolCall]? = nil) {
                self.role = role
                self.content = content
                self.tool_call_id = tool_call_id
                self.tool_calls = tool_calls
            }
        }

        // TODO: Tool support
        /*
        /// Describes a function or tool that the model can call.
        struct Tool: Encodable {
            /// A description of what the function does.
            let description: String?
            /// The name of the function to be called.
            let name: String
            /// The parameters the function accepts, described as a [JSON Schema](https://json-schema.org/understanding-json-schema/) object.
            let parameters: String
            
            enum CodingKeys: CodingKey {
                case type
                case function
            }
            
            enum DescriptionKeys: CodingKey {
                case description
                case name
                case parameters
            }
            
            func encode(to encoder: any Encoder) throws {
                var container: KeyedEncodingContainer<Request.Tool.CodingKeys> = encoder.container(keyedBy: Request.Tool.CodingKeys.self)
                try container.encode("function", forKey: Request.Tool.CodingKeys.type)
                var descriptionContainer: KeyedEncodingContainer<Request.Tool.DescriptionKeys> = container.nestedContainer(keyedBy: DescriptionKeys.self, forKey: .function)
                try descriptionContainer.encodeIfPresent(self.description, forKey: Request.Tool.DescriptionKeys.description)
                try descriptionContainer.encode(self.name, forKey: DescriptionKeys.name)

                // TODO: Tools are not encoded correctly: they need to be passed through "raw"
                // I really don't think there's a simple solution to do this natively in Swift,
                // So we should probably delay tool support until we can reasonably construct the JSON spec ourselves
                try descriptionContainer.encode(self.name, forKey: DescriptionKeys.name)
            }
        }

        /// Controls how the model decides which tool to call, if any.
        enum ToolChoice: Encodable {
            /// The model will not call any tool and generate a standard message.
            case none
            /// The model automatically decides whether to call a tool or generate a message.
            case auto
            /// Forces the model to call a specific function.
            case function(name: String)

            func encode(to encoder: Encoder) throws {
                var container = encoder.singleValueContainer()
                switch self {
                case .none:
                    try container.encode("none")
                case .auto:
                    try container.encode("auto")
                case .function(let name):
                    try container.encode("[\"type\": \"function\", \"function\": [\"name\": \(name)]]")
                }
            }
        }
         */

        /// Specifies preferences for routing the request to specific model providers.
        struct ProviderPreferences: Codable {
            init(order: [String]?,
                 allow_fallbacks: Bool? = true,
                 require_parameters: Bool? = false,
                 data_collection: Bool? = true,
                 ignore: [String]? = [],
                 quantizations: [String]?,
                 sort: ModelSortMethod?
            ) {
                self.order = order
                self.allow_fallbacks = allow_fallbacks
                self.require_parameters = require_parameters
                self.data_collection = data_collection
                self.ignore = ignore
                self.quantizations = quantizations
                self.sort = sort
            }
            
            /// An ordered list of provider IDs (e.g., "openai", "anthropic", "google"). Requests will try these providers in order.
            let order: [String]?
            
            /// If `true`, allows falling back to other providers if the preferred ones in `order` are unavailable or fail. Default `true`.
            let allow_fallbacks: Bool?
            
            /// If `true`, only route to providers that natively support all specified request parameters. Default `false`.
            let require_parameters: Bool?
            
            /// If `true`, allows OpenRouter to collect data about the request for analytics and improvement. Default `true`
            let data_collection: Bool?
            
            /// A list of provider IDs to explicitly exclude from consideration.
            let ignore: [String]?
            
            /// Filters providers based on the quantization levels they offer (e.g., "4-bit", "8-bit").
            let quantizations: [String]?
            
            /// Specifies how to sort available models/providers if multiple options meet the criteria (e.g., sort by lowest price or highest throughput).
            let sort: ModelSortMethod?

            /// Method for sorting models/providers during routing.
            enum ModelSortMethod: String, Codable {
                /// Sort by lowest cost per token.
                case price
                /// Sort by highest processing speed.
                case throughput
                /// Sort by lowest latency.
                case latency
            }
            
            enum CodingKeys: String, CodingKey {
                case order
                case allow_fallbacks
                case require_parameters
                case data_collection
                case ignore
                case quantizations
                case sort
            }
        }
        
        enum PromptTransformation: Encodable {
            case none, middleOut
            
            func encode(to encoder: any Encoder) throws {
                var container = encoder.singleValueContainer()
                switch self {
                case .none:
                    try container.encode([""])
                case .middleOut:
                    try container.encode(["middle_out"])
                }
            }
        }
        
        enum CodingKeys: String, CodingKey {
            case messages
            case prompt
            case model
            // case response_format
            case stop
            case stream
            case max_tokens
            case temperature
            case tools
            case tool_choice
            case seed
            case top_p
            case top_k
            case frequency_penalty
            case presence_penalty
            case repetition_penalty
            case logit_bias
            case top_logprobs
            case min_p
            case top_a
            case prediction
            case transforms
            case models
            case provider
        }
        
        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            
            switch self.content {
            case .prompt(let string):
                try container.encode(string, forKey: .prompt)
            case .messages(let array):
                try container.encode(array, forKey: .messages)
            }
            
            try container.encodeIfPresent(self.model, forKey: .model)
            try container.encodeIfPresent(self.stop, forKey: .stop)
            try container.encodeIfPresent(self.stream, forKey: .stream)
            try container.encodeIfPresent(self.max_tokens, forKey: .max_tokens)
            try container.encodeIfPresent(self.temperature, forKey: .temperature)
            /* try container.encodeIfPresent(self.tools, forKey: .tools)
            try container.encodeIfPresent(self.tool_choice, forKey: .tool_choice) */
            try container.encodeIfPresent(self.seed, forKey: .seed)
            try container.encodeIfPresent(self.top_p, forKey: .top_p)
            try container.encodeIfPresent(self.top_k, forKey: .top_k)
            try container.encodeIfPresent(self.frequency_penalty, forKey: .frequency_penalty)
            try container.encodeIfPresent(self.presence_penalty, forKey: .presence_penalty)
            try container.encodeIfPresent(self.repetition_penalty, forKey: .repetition_penalty)
            try container.encodeIfPresent(self.logit_bias, forKey: .logit_bias)
            try container.encodeIfPresent(self.top_logprobs, forKey: .top_logprobs)
            try container.encodeIfPresent(self.min_p, forKey: .min_p)
            try container.encodeIfPresent(self.top_a, forKey: .top_a)
            try container.encodeIfPresent(self.prediction, forKey: .prediction)
            try container.encodeIfPresent(self.transforms, forKey: .transforms)
            try container.encodeIfPresent(self.models, forKey: .models)
            try container.encodeIfPresent(self.provider, forKey: .provider)
        }
    }

}
