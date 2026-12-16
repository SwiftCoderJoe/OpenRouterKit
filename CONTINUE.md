# Continuing OpenRouterKit

Work on the local `next` branch. Read [README.md](README.md) for the current API. [The original plan](Docs/ImplementationPlan.md) is design history.

Apple's Foundation Models owns sessions and transcripts. Start in `OpenRouterModel.swift`. The executor translates a `ChatRequest`, streams bytes through `OpenRouterClient` and `EventDecoder`, then sends `GenerationStream` events to Apple.

Keep text generation simple. The agreed API accepts either a key string or an async provider. Advanced callers can discover capabilities or declare them explicitly.

## Where to resume

1. Run `swift build` and `OPENROUTER_LIVE=0 OPENROUTER_CATALOG=0 swift test`. Both passed on macOS, including malformed and truncated JSON and two interleaved calls to the same tool. The other four Apple platforms have compile checks only.
2. Public catalog discovery passed for `openai/gpt-4o-mini` without credentials. Billable generation is still unverified. With permission and runtime credentials, run the README's `liveText` and `liveCapabilities` checks. Never commit keys.
3. Compare the live model's structured output and tool behavior with the fixtures. Add sanitized regression tests for any differences. Keep final JSON completeness checks in `GenerationStream`. Apple's snapshot decoder can recover required fields from an unfinished JSON object.

To resume, ask Codex to read this file and continue on `next`.
