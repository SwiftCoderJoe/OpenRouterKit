# OpenRouterKit implementation plan

Build an OpenRouter provider for Apple's Foundation Models framework. A developer should be able to change the model passed to an existing `LanguageModelSession` and keep the same code for conversation history, text generation, streaming, and usage.

## First release

Ship multi-turn text generation through OpenRouter Chat Completions. Target Swift 6.4 and version 27 of iOS, macOS, tvOS, watchOS, and visionOS. This deliberately raises the deployment minimums in `Package.swift`. Keep one library product and one production target. Retire the independent session API in this migration.

### Proposed call site

```swift
import FoundationModels
import OpenRouterKit

func summarize(
    _ text: String,
    modelID: String,
    apiKey: @escaping @Sendable () async throws -> String
) async throws {
    let model = OpenRouterModel(modelID, apiKey: apiKey)
    let session = LanguageModelSession(
        model: model,
        instructions: "Write for a general audience."
    )

    let reply = try await session.respond(to: "Summarize this text.\n\(text)")
    print(reply.content)

    for try await snapshot in session.streamResponse(to: "Make it shorter.") {
        print(snapshot.content)
    }
}
```

The application chooses the model and supplies credentials. Resolve the async key provider once per request so a caller can rotate credentials without rebuilding a session. No global key, default paid model, automatic retry, or model catalog fetch. Document that OpenRouter receives the conversation and requests may incur charges.

## Ownership

| Component | Responsibility |
| --- | --- |
| Apple `LanguageModelSession` | Manage the transcript, generation lifecycle, snapshots, collected responses, and session usage. |
| Public `OpenRouterModel` | Describe the requested model ID, hold the private key provider, and declare supported capabilities. Start with `LanguageModelCapabilities([])` for plain text. |
| Public `OpenRouterModel.Executor` | Implement `LanguageModelExecutor`. Translate the current request, consume the HTTP stream, and send channel events. Keep mutable state local to each call. |
| Internal request and chunk types | Encode only supported Chat Completions fields. Decode text, errors, finish reasons, actual model ID, generation ID, and usage. |
| Internal `OpenRouterClient` and SSE decoder | Authenticate, send requests via `URLSession`, validate HTTP responses, and frame server-sent events. Allow fixture transport injection in tests. |

Foundation Models caches executors by configuration. Use a small `Hashable & Sendable` configuration containing only shared transport settings. An empty configuration is sufficient for a fixed endpoint. Read credentials and model ID from the model passed to each call. Keep test transport selection isolated across tests. Use the default no-op prewarm behavior.

## Implementation sequence

### 1. Replace the framework scaffolding

- [ ] Review the working changes before replacing files. Remove the inline key from the local harness without copying it into fixtures, logs, or Git history. Retain useful payload examples as sanitized test data.
- [ ] Update the manifest and replace the custom `LanguageModel`, `LanguageModelSession`, `Transcript`, and related public types with Foundation Models imports. Remove AsyncHTTPClient and NIO imports and refresh dependency resolution when retiring the old transport.
- [ ] Add the public model, nested executor, configuration, and the smallest internal injection point for a scripted response. Keep test behavior in the test target. Start with an offline test that exercises Apple's session through the executor.

**Exit test.** A client using ordinary `import FoundationModels` and `import OpenRouterKit` constructs the model and session without ambiguous symbols. A scripted two-fragment response produces one completed answer.

### 2. Translate a request exactly once

- [ ] Replace the two large payload initializers and manual encoder in `Request.swift` with a chat-only `Encodable` request, Swift property names, and explicit `CodingKeys`.
- [ ] Map text instructions to `system`, prompts to `user`, and responses to `assistant`. Preserve segment order. The incoming transcript already includes the latest prompt. Never append it again or synthesize empty instructions.
- [ ] Map `temperature` and `maximumResponseTokens` to `temperature` and `max_tokens`. Omit unset options. Document greedy sampling as a temperature-zero approximation. Map random top-k, probability threshold, and representable seeds to `top_k`, `top_p`, and `seed`. Reject conflicting or unrepresentable options explicitly.
- [ ] Reject unsupported schemas, enabled tools, requested reasoning, attachments, and unknown transcript content before resolving credentials or starting HTTP. Use the appropriate Foundation Models errors.

**Exit test.** Capture and compare decoded JSON for an empty-history prompt and a follow-up. With instructions, the second request has exactly four messages in system, user, assistant, user order. Unsupported inputs cause zero HTTP calls.

### 3. Implement one streaming transport

- [ ] POST to `https://openrouter.ai/api/v1/chat/completions` with bearer authentication and `stream: true` for both session APIs. Use `URLSession.bytes(for:)` and consume the sequence inside the executor's task. Avoid nested producer tasks.
- [ ] Replace the buffer-to-string logic in `EventDecoder.swift`. Preserve split UTF-8 sequences, handle LF and CRLF, ignore comments, join multiple data lines per event, bound event size, and recognize `[DONE]` before decoding JSON.
- [ ] Replace the mixed response enum in `Response.swift` with a focused streaming chunk decoder. Allow missing usage, content-free deltas, and empty choices. Check top-level and choice errors before processing content. Never force-unwrap a choice.
- [ ] Validate HTTP status before reading SSE. Bound error bodies, redact sensitive data, and ensure cancellation stops the underlying request. Treat premature EOF as an incomplete generation.

**Exit test.** Replay fixtures split inside an emoji and across event boundaries. Cover comments, final usage, malformed JSON, an HTTP rejection, an error after HTTP 200, early disconnect, and cancellation while awaiting bytes.

### 4. Connect the stream to Apple's generation channel

- [ ] Send available generation ID and actual model ID as response metadata before the first text. Forward each nonempty text delta once using `.appendText`. Let Foundation Models accumulate snapshots.
- [ ] Use zero for unknown per-fragment token counts. Apply the final authoritative `.updateUsage` once with input, cached, output, and reasoning counts. Keep reading after a finish reason so final accounting is preserved.
- [ ] Preserve the finish reason in metadata. Return partial text with an explicit length finish reason for token-limited responses. Throw for provider failures, refusals, unexpected tool calls, and incomplete streams. Preserve cancellation.
- [ ] Prefer `LanguageModelError` where its required information is available. Use a small `OpenRouterError` for authentication, credit, protocol, and other provider-specific failures. Avoid guessing context sizes or exposing raw request bodies.

**Exit test.** Replay the same fixture through separate sessions using `respond` and `streamResponse`. The final content and usage agree. Check that snapshots are cumulative without assuming one snapshot per network event. Run concurrent sessions with different dummy keys and verify isolation.

### 5. Release the text provider

- [ ] Run `swift build` and `swift test` without credentials. Build for every declared Apple platform with the corresponding Xcode SDK. Keep fixture tests deterministic and network-free.
- [ ] Replace the print-only harness with an optional live smoke test requiring explicit opt-in, a runtime key, and a model ID. Cap output, exclude it from default CI, and avoid logging credentials or conversations.
- [ ] Add a README with the minimum OS versions, credential setup, plain text, follow-up streaming, generation options, cancellation, errors, usage, and migration from the old types. Compile the quick-start example as a client test.

**Release criterion.** All offline checks pass, the supported feature list matches the declared capabilities, and the live smoke test result or its unverified status is recorded.

## Subsequent releases

1. **Guided generation.** Translate Apple's schema into OpenRouter structured outputs. Require a compatible provider route, validate nested types and failures, and test `respond(to:generating:)` with a real `@Generable` type.
2. **Tool calling.** Translate tool definitions and prior tool entries, assemble fragmented arguments by call ID, and send tool events to Foundation Models. Exercise a complete tool round trip with Apple's session.
3. **Routing and discovery.** Add optional provider preferences and explicit model discovery. Advertise capabilities only when both the adapter and the selected route can deliver them. Keep a plain text call free of discovery requests.

## Reference contracts

- Apple's [provider walkthrough](https://developer.apple.com/videos/play/wwdc2026/339/) covers executor reuse, transcript translation, event ordering, and authentication. The [LanguageModel protocol](https://developer.apple.com/documentation/foundationmodels/languagemodel) defines the provider boundary.
- OpenRouter's [Chat Completions format](https://openrouter.ai/docs/api_reference/overview) and [streaming guide](https://openrouter.ai/docs/api_reference/streaming) define final usage, termination, and errors after headers arrive.
