# test/fixtures — recorded-shape replay fixtures (Q4 + Q5)

These files pin parser behaviour without any live model, live server, or
live network in the loop. Tests load them with `File('test/fixtures/<name>')`
(the `test/intent_goldens_test.dart` pattern) and replay them through the
existing fake-client seams (`HttpOverrides`, `MockClient`,
`MeetingFinderService.clientForTesting`).

Provenance note: none of these is a byte capture from a live server or a
live model — the suite must never depend on live endpoints. Each file is
hand-built to the real on-the-wire shape (see the per-file note), with the
edge cases the audit found untested baked in. Names, addresses, URLs, and
phone-like IDs are fictional.

## Files

- `ollama_chat_stream.ndjson` — Ollama `/api/chat` NDJSON stream shape
  (one JSON object per line, `message.content` deltas, `done` flag).
  Baked-in edges: a multi-byte UTF-8 line (`café ☕`, split across chunks
  by the test), a blank keep-alive line, a non-JSON line, and an
  empty-content line. Expected replay output is the ordered list of the
  non-empty content deltas (one stream event per NDJSON line).
- `gguf_token_stream.json` — GGUF token-stream output shape: the ordered
  token list a native `generateText()` stream yields for one prompt
  (partial words, a lone space token, a trailing empty token). The test
  streams these through `GgufInferenceService.foldTokenStreamForTest` and
  asserts the folded string. The native `generateText()` call itself
  cannot run on the host (no model, no native llama context here), so the
  fixture pins the folding rules (join, 15-token cooperative yield,
  `maxTokens` cut-off, trim, empty → null), not the native sampler.
- `coach_vocab_malformed.txt` — TFLite vocab shape (`<TOKEN> <id>`, one
  per line, same as `assets/models/coach_intent_vocab.txt`) with malformed
  lines mixed in: blank line, a token with no id, a non-numeric id, a
  three-part line, a duplicate token (last wins), a trailing-space line.
  `CoachTfliteIntentService.parseVocabForTest` must keep the valid rows
  and drop the malformed ones without throwing.
- `coach_vocab_no_start.txt` — well-formed vocab rows that are missing
  `<START>` (8 rows). Parsing succeeds, but the map fails the load gate
  (`<START>` present and ≥ 8 entries) in `_loadModelOnce`, so the model
  stays unavailable instead of classifying with a broken vocab.
- `tsml_sample.json` — Meeting Guide / TSML feed shape (the JSON array
  `MeetingFinderService.refresh()` decodes). Entry 1 is AA sheet style
  (flat `latitude`/`longitude`, `slug`, `types`); entry 2 is BMLT style
  (`coordinates` as a `"lat,lng"` string, `conference_url`,
  `formatted_address`); entry 3 is the **renamed-key drift probe** — it
  carries `meeting_name` instead of `name` (a synthetic rename, not an
  observed feed change) and must still parse, so a future real rename is
  caught by a red test rather than a silently dropped meeting; entry 4
  is an online meeting (`coordinates: null`, `ONL` type).
