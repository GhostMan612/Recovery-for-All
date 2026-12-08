## Shared GGUF model store — SAF folder, scanner, suggester, fd loader, migration (spec §12)

Implements the Glenn-approved cross-repo shared GGUF store spec (`~/workspace/shared-gguf-store/SPEC.md`, v1) for Recovery-for-All: one hidden `.Sovereign_GGUFs` folder the user picks once via SAF, every GGUF app scanning it, hash-verifying before load, suggesting the best-fitting model for the phone, migrating existing private models over instead of re-downloading them.

### What was built (spec §5–§10)

- **SAF grant + folder (§5):** `android/app/src/main/kotlin/com/recoveryforall/SharedGgufStoreChannel.kt` (new, 392 lines) — MethodChannel `com.recoveryforall/shared_gguf_store` following the existing `STEP_COUNTER_CHANNEL` pattern; tree picker, persistable read+write grant, find-or-create `.Sovereign_GGUFs` (refuses if a file has that name), list/hash/read-header, `openModelFd` → `/proc/self/fd/<n>` (fd held for model lifetime), copy-in, atomic index write. Wired in `MainActivity.onCreate` / `configureFlutterEngine`. No SAF plugin dependency added — hand-written channel, documented choice.
- **Scanner (§5):** `lib/services/gguf_header.dart` (new, pure-Dart GGUF v2/v3 parser: magic, version, tensor count, KV — `general.name` / `general.architecture` / `general.file_type` → quant via the llama.cpp `llama_ftype` enum; params from tensor element sums; truncated tensor walk → `paramsB` null; bad magic/version/truncated KV → unrecognized) + `lib/services/shared_gguf_store_service.dart` (new, 848 lines; scans via the channel, cross-checks header vs index, stream-hashes when the index lacks an entry; unparseable files are listed as unrecognized, never suggested or loaded).
- **Index (§4):** `lib/services/shared_gguf_index.dart` (new) — `models.json` parse/merge/serialize; sha256 required (entries without one ignored), bare-filename rule, unknown fields ignored, malformed JSON → empty index, merge-on-read keyed by sha256, last-writer-wins on `verified_at`.
- **Suggester (§6):** `lib/services/gguf_fit.dart` (new) — RAM ≈ (Params_B × Bits/8) × 1.15 + KV reserve; Q4_K_M ≈ 0.58 GB per 1B params; hard cap ≤ 4.5 GB total RAM → max 2.0B params, so the Moto G 2025 never gets 3B+; prefers a verified present model, else smallest fitting catalog model, else plain "No model fits" with reason; never auto-downloads.
- **Downloader retarget (§7):** `downloadModel` routes through the store service — shared when set up + grant OK; legacy app-private only when never set up; grant lost → refuses with `lastDownloadError`, never silently downloads privately. Shared path streams to cache `.tmp`, verifies SHA-256, copies in via ContentResolver, deletes the cache copy, appends the index entry (`added_by` = package, `verified_at` = now). `GgufModelService` gains `paramsB` on the catalog and an extracted `downloadAndVerifyToTemp` shared by both destinations.
- **Loader (§8):** one `_loadFromPath` seam in `gguf_inference_service.dart` fed by the legacy file path and the shared fd path; `loadModel` tries shared fd first (SHA-256 verified before first load via `resolveSharedFd`), falls back to legacy; new `loadSharedModel` (unknown-hash files need explicit `userConfirmedUnknownHash`); fd closed on `unload()` and on load failure.
- **Migration (§9):** legacy dir scan, per-file one-time prompt (copy + verify + delete original, moved marker per legacy path), decline re-asks only on next app update (via `package_info_plus: ^10.2.1` — `^9.0.0` conflicted with `device_info_plus` on win32; lock change is only the `transitive` → `direct main` marker flip).
- **Settings UI (§10):** "Shared model folder" section on the model screen — setup/change/rescan, grant-lost reconnect state, suggestion line with estimated RAM, scanned models with verified/unrecognized state, "Load for chat" with unknown-hash confirmation dialog, migration prompt. Chatbot screen routes downloads/availability through the store.
- **Invariant gate:** 4 new `REQUIRED_KEYS` entries in `tools/verify_invariants.py` for the new SharedPreferences keys (`gguf_shared_tree_uri_v1`, `gguf_shared_setup_v1`, `gguf_shared_migrated_v1`, `gguf_shared_migrate_declined_v1`).

### Verification on this VM

- `flutter analyze`: **zero issues**.
- `flutter test test/shared_gguf_store_test.dart`: **24/24 pass** (header, fit, index, mocked-channel scan).
- `flutter test test/gguf_download_cancel_test.dart test/gguf_services_test.dart`: **33/33 pass**.
- `python3 tools/verify_no_hardcoded_colors.py`: **PASS**. `tools/verify_invariants.py`: **PASS (14 hold)**. Selftests 3/7/14: **PASS**.
- **Full suite NOT completed here — do not treat as green.** `flutter test` stalls on this VM (`/tmp` is a 512 MB tmpfs at 91% full; the test compiler needs TMPDIR). Retries with a big-disk TMPDIR + `--concurrency=1` passed the single-file runs but the full suite stalled again after compiling file 2 and was killed after ~10 min with no progress. **CI is the full-suite gate.**
- **Kotlin not compiled anywhere here** — no Android SDK on this VM; CI is the compile check for `SharedGgufStoreChannel.kt` / MainActivity wiring.

### Device tests — UNTESTED on this VM, for Glenn's phone (Moto G 2025)

**Fd load:** Set up the shared folder (Settings → Deeper Chat → Shared model folder → Set up shared folder, pick Documents), download Qwen3.5-0.8B into it (or migrate an existing copy), tap "Load for chat" on the scanned model, then send a chat message and confirm a model-generated reply appears. Afterwards confirm NO `.gguf` copy exists in app-private storage (`/data/data/com.recoveryforall/app_flutter/gguf_models/` must be empty/absent) and the model loads from `/proc/self/fd/<n>`.

**Migration:** With a legacy model in the app-private dir, set up the shared folder; accept the "Move models to the shared folder?" prompt; confirm the file appears in `.Sovereign_GGUFs`, the original is deleted, and the prompt never appears again on later launches. Decline path: tap "Not now" and confirm no re-prompt until the next app update.

**Grant loss:** After setup, revoke the folder grant (system Settings → Apps → Recovery for All → Permissions, or remove the persisted URI grant), reopen Settings → Deeper Chat; confirm a "Folder disconnected — reconnect" state appears, downloads refuse with a reconnect message (no silent private download), and "Reconnect folder" restores the folder.

### Coordination notes

- **P1 overlap:** the parallel `recon2/gguf-load-guard` lane restructures `loadModel` with HeavyOpGuard + in-flight dedup. This branch built the `_loadFromPath` seam its `_loadModelOnce` should call for the `Llama(...)` construction; `downloadModelToShared` still needs the HeavyOpGuard wrap when P1 lands. Rebase order is the coordinator's call.
- **Base:** built on main `ba1f2fe`; main has since moved (`48dbf79` #109, `700935d` #110) — zero file overlap with those merges, no conflicts expected; rebase at merge time if GitHub disagrees.
- Spec file + `SESSION_HANDOFF.md` §3/§7 and `blueprints/SPEC_IMPLEMENTATION_LEDGER.md` updated in the commit (ledger row stays `IMPLEMENTING`, not `VERIFIED` — no CI green, no merge yet).
