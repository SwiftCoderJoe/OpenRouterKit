# Continuing OpenRouterKit

Work on the local `next` branch. Read [README.md](README.md) for the current API. [The original plan](Docs/ImplementationPlan.md) is design history.

Apple's Foundation Models owns sessions and transcripts. Start in `OpenRouterModel.swift`. The executor translates a `ChatRequest`, streams bytes through `OpenRouterClient` and `EventDecoder`, then sends `GenerationStream` events to Apple.

Keep text generation simple. The agreed API accepts either a key string or an async provider. Advanced callers can discover capabilities or declare them explicitly.

## Where to resume

1. Run `swift build` and `OPENROUTER_LIVE=0 swift test`. Both passed on macOS. The library also compiled for iOS, watchOS, tvOS, and visionOS. Those platforms have not had runtime tests.
2. Verify real OpenRouter behavior. Only fixtures have been used so far. With permission for a billable request, follow the optional smoke test in the README. Never commit credentials.
3. Check catalog discovery, nested structured output, and tool calling against a compatible live model. Add sanitized regression fixtures for any differences. Test malformed structured output and multiple interleaved tool calls before release.

To resume, ask Codex to read this file and continue on `next`.
