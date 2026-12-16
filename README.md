# OpenRouterKit

Use OpenRouter through Apple's Foundation Models framework. Requires Swift 6.4 and iOS, macOS, tvOS, watchOS, or visionOS 27 or later.

Add the package's `OpenRouterKit` product and import both modules. Supply a model ID and an API key obtained at runtime. Requests send the conversation to OpenRouter and may incur charges.

```swift
import FoundationModels
import OpenRouterKit

func summarize(_ text: String, modelID: String, apiKey: String) async throws {
    let model = OpenRouterModel(modelID, apiKey: apiKey)
    let session = LanguageModelSession(model: model, instructions: "Be concise.")
    let reply = try await session.respond(to: text)
    print(reply.content)
    print(reply.usage.output.totalTokenCount)

    let options = GenerationOptions(temperature: 0.3, maximumResponseTokens: 100)
    for try await snapshot in session.streamResponse(to: "Make it shorter.", options: options) {
        print(snapshot.content)
    }
}
```

Snapshots contain the text so far. Replace the displayed text each time. Cancel the task consuming the stream to stop generation. Greedy sampling maps to zero temperature. The framework treats a zero token limit as unspecified.

## Credentials and capabilities

Keep keys out of source control. For rotating credentials, pass an async provider such as `apiKey: { try await credentials.apiKey() }`. The provider runs once per generation request.

The basic initializer enables text without a catalog lookup. To use Apple's `@Generable` structs or `Tool` implementations, discover model support or declare it explicitly.

```swift
let discovered = try await OpenRouterModel.discover(modelID, apiKey: key)

let configured = OpenRouterModel(
    modelID, apiKey: key,
    capabilities: [.guidedGeneration, .toolCalling],
    routing: .init(sort: .latency, allowsFallbacks: false)
)
```

Use either model with `LanguageModelSession`. Structured output requires an object at the root of the schema. Tools and structured requests require a compatible provider route. Attachments and explicit reasoning levels are unsupported.

Catch `LanguageModelError` for rate limits, refusals, timeouts, and unsupported capabilities. `OpenRouterError` covers provider and stream failures. Check transcript response metadata for `openrouter.id`, `openrouter.model`, and `openrouter.finishReason`. A text response ending in `length` is partial. Structured generation throws `OpenRouterError.incompleteResponse` for a token limit or an unfinished JSON object. Invalid field types can throw `GeneratedContent.ParsingError`.

## Migration and tests

Replace `OpenRouterModel(slug:apikey:)` with `OpenRouterModel(_:apiKey:)`. Use Apple's session, transcript, and generation options. The package uses URLSession and has no external dependencies.

Run `swift test` for the offline suite. These optional checks run outside CI.

| Command | What it checks |
| --- | --- |
| `OPENROUTER_CATALOG=1 swift test --filter liveCatalog` | Public catalog discovery for a model supporting structured output and tools. Defaults to `openai/gpt-4o-mini`. No key or generation request. |
| `OPENROUTER_LIVE=1 swift test --filter liveText` | One billable text request with a 32-token output limit. |
| `OPENROUTER_LIVE=advanced swift test --filter liveCapabilities` | A nested forecast and a local weather tool round trip. Up to three billable requests with a 128-token output limit each. |

Set `OPENROUTER_API_KEY` and `OPENROUTER_MODEL` securely in the environment for billable checks. Choose a model supporting both features for the advanced test.
