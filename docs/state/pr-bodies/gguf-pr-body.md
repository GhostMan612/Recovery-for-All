## Shared GGUF model store (`.Sovereign_GGUFs`) — spec §§4–10

Implements the cross-repo shared GGUF store spec (`~/workspace/shared-gguf-store/SPEC.md`, v1) for IndiOSINT: one hidden folder every Sovereign app shares, downloaded once, hash-verified before load, with a device-fit suggester and one-time migration of the legacy private-dir models.

### Decided basis (D1–D8, Glenn 6 Dec 2026 — not relitigated here)

- **D1** folder `.Sovereign_GGUFs` (exact, case-sensitive); **D2** inside a user-picked parent via the SAF tree picker (canonical parent Documents), adopt-if-exists, never a second one; **D3** SAF only — no `MANAGE_EXTERNAL_STORAGE`, no `Android/data`; **D4** shared folder is untrusted input, SHA-256 before first load always, index advisory only; **D5** llama.cpp loads via fd (`ContentResolver.openFileDescriptor(uri, "r")` → `/proc/self/fd/<n>` → `llama_model_load_from_file`, fd held for the model's lifetime); **D6** downloads into the shared folder only (cache `.tmp` → verify → copy in → delete cache); **D7** one `models.json`, atomic temp+rename, last-writer-wins merge-on-read keyed by sha256; **D8** migration is copy + verify + delete original, never re-download.

### What is implemented, by spec section

- **§4 `models.json`** — `agent/SharedGgufIndex.kt`: `SharedGgufIndexEntry`/`SharedGgufIndex` (kotlinx.serialization, `ignoreUnknownKeys`), merge-on-read keyed by lowercase sha256 with last-writer-wins, entries without a hash dropped, `file` must be a bare filename (any `/` or `\` dropped), corrupt text yields an empty index, never an exception. Atomic write is temp + delete-old + rename — see the SAF caveat below.
- **§5 Scanner** — `agent/SharedGgufStore.kt#scan` + `agent/GgufHeader.kt`: enumerates `*.gguf` (case-insensitive) via `DocumentFile` under the stored tree URI; parses the GGUF header (magic `GGUF`, version 2/3, tensor_count/metadata_kv_count, KV walk incl. array skipping, `general.name` / `general.architecture` / `general.file_type` → quant name; params from tensor-infos element counts, source recorded as `TENSOR_INFOS`). Cross-checks vs `models.json` by filename then sha256 (stream-hash when the index has no entry; result cached in the index with `verified_at` on a catalog match). Output `ModelInfo {file, name, arch, quant, params_b, bytes, sha256, verified, source}`; unparseable files are listed as unrecognized, never suggested or loaded. Header parsing is defensive (32 MB cap, length/count caps, checked arithmetic, array-nesting depth cap) — any failure returns null.
- **§6 Suggester** — `agent/GgufSuggester.kt`: device profile from `SlmDeviceProbe` RAM signals + `detectPerformanceCoreCount()` (LA-1/BG-6) — no HuntingDog `HardwareTierAdvisor` dependency (that file is not in this repo). Fit: RAM ≈ (Params_B × Bits/8) × 1.15 + KV reserve (n_ctx × layers × hidden × 2 × 2), reusing `SlmAdmissionPolicy.MIN_FREE_RAM_SLACK_BYTES` (256 MB). Prefers a verified model already present (smallest fitting); otherwise smallest fitting catalog model; **Moto G 2025 (4 GB) hard cap: never suggests 3B+** (device-class rule, not arithmetic); if nothing fits, says so plainly. Never auto-downloads.
- **§7 Downloader** — `agent/SharedGgufStore.kt#download` + `agent/SharedGgufCatalog.kt`: catalog-driven. **Both catalog entries are hash-pending** (`expectedSha256 = null`) — no SHA-256 for either file could be verified from a source readable from this VM (the Hub model pages list filenames/sizes, not digests), so the downloader REFUSES to download either until a hash is recorded; see "hash-pending" below. When a hash exists: streams to a cache `.part` file with HTTP Range resume (see LA-M2 below), SHA-256s the temp, mismatch = delete + report, never moved in; copies into the shared folder via `ContentResolver`, verifies the copy, deletes the temp, appends the index entry atomically (`added_by` = this app's package, `verified_at` = now). Progress + cancellation; a cancelled download leaves no partial file in the shared folder (the cache `.part` stays for resume).
- **§8 Loader** — `agent/SlmModelSource.kt`, `agent/LocalLlmRuntime.kt`, `agent/LlamaCppRuntime.kt`, `agent/SpokeSlmInference.kt`, `service/SovereignNodeService.kt`: resolve `ModelInfo` → `openFileDescriptor(uri, "r")` → `/proc/self/fd/<n>` → existing `nativeLoad(path, …)`. **No JNI/C++ change was needed**: `nativeLoad` already takes a generic path string, and `llama_bridge.cpp` is untouched. SHA-256 verified before first load of any file the index does not already mark verified (stream-hash, index updated); mismatch = refuse + "model failed verification" with the filename, never a fallback. The `ParcelFileDescriptor` is held for the model's lifetime via the `SlmModelSource.SharedFd` lease (`LlamaCppRuntime.loadSharedFd` owns it, `unload()` releases it after `nativeFree`); the model is never copied to app cache for loading. Legacy files keep loading by file path until migrated. Verification results are cached in-process (both directions, keyed by file+size) so a resolve never re-hashes a 0.5–1 GB file per question. A file whose hash is unknown to any catalog loads only after an explicit user confirmation naming the file and its hash (spec §11), recorded from the Models screen.
- **§9 Migration** — `SharedGgufStore#pendingMigrations` / `#migrateOne`: scans legacy `filesDir/slm/`; per `.gguf` hashes it, copies into the shared folder (skips the copy if an identical sha256 is already there), verifies the copy, deletes the original, adds the index entry, records a moved marker (SharedPreferences key per legacy path) so it never re-prompts. Prompt is per-model ("Move <name> (<size>) to the shared folder?") with "Move all" / per-model; declining records a dismissal against the current `VERSION_CODE`, so it asks again only on the next app update.
- **§10 Onboarding + settings UX** — `SharedGgufModelsUi.kt` (`SharedGgufModelsCard`), wired into `ResearchSettingsScreen`: first-model-need screen uses the spec's onboarding copy, system folder picker (`OpenDocumentTree`), `takePersistableUriPermission` read + write, create/adopt `.Sovereign_GGUFs`, store the tree URI. Grant lost = re-prompt, never a silent app-private fallback. Settings → Models shows the current shared folder (parent display name + `.Sovereign_GGUFs`), scanned models with size/quant/verified state, the suggestion (size + expected RAM + reason), download buttons, "Change folder", "Rescan". The screen opens on a light scan (no re-hashing); "Rescan" runs the full scan; verification always re-runs before a load.

### Picker host + KA-1

The picker/settings live in `ResearchSettingsScreen` (`ResearchSettingsActivity.kt`), hosted by the already-declared `ResearchActivity` (settings overlay) and the already-declared `ResearchSettingsActivity` (manifest, both `exported=false`). **No KA-1 dependency**: KA-1's nine cut activities are unrelated to this screen, and no new manifest entry was needed.

### LA-M2 reconciliation

**Outcome: Range resume IS implemented in this PR, per spec §7.** LA-M2 ("no Range resume by design") is scoped to **LexiForge's** downloader — it is that audit's Local AI D5 finding, not IndiOSINT's (`recovery-prs/scope/work/plans-extract.md:6172` states it explicitly: "Local AI D5 / LA-M2 — that audit's, not this audit's"). IndiOSINT's own Local AI audit marks Range resume N/A ("no HTTP download exists — local file copy", D-21). Neither binds this new IndiOSINT downloader, so per the build brief's second branch the downloader implements HTTP Range resume where the host supports it: it sends `Range: bytes=<part>-` when a cache `.part` exists, appends on 206, restarts cleanly on 200 (host ignored Range) or 416 (stale part). If a future IndiOSINT audit decides against resume for this path, the change is confined to `SharedGgufStore.download`.

### SH-2 follow-up (not fixed here)

`nativeFree`/`nativeGenerate` use-after-free race (SH-2) touches the same loader files but is **not** fixed in this PR — this PR owns the loader retarget only. The new `loadSharedFd` lease is released after `nativeFree` in `unload()`, which is the correct order for SH-2's eventual fix to build on; SH-2 remains open as follow-up work.

### Hash-pending catalog — what this means in practice

- Qwen3.5-0.8B Q4_K_M: source `axteam/Qwen3.5-0.8B-GGUF`, file `Qwen3.5-0.8B-Q4_K_M.gguf` (0.5 GB), Hub page verified live 6 Dec 2026. **Vendored llama.cpp 0.3.0-dev knows the `qwen35` arch** (verified by source grep) — this model can load once its hash is recorded.
- LFM3-1.7B Q4_K_M: source `LiquidAI/LFM3-1.7B-GGUF`, file `LFM3-1.7B-Q4_K_M.gguf` (~1.1 GB). **Blocked twice over**: hash-pending AND `supportedByVendoredLlamaCpp = false` — the vendored llama.cpp has **no `lfm3` architecture** anywhere in its sources (verified by source grep, 6 Dec 2026; only `lfm2` exists). A downloaded LFM3 file would fail `llama_model_load_from_file` until the vendored copy is updated. The suggester never recommends it; the Models screen shows the reason instead of a download button. Updating the vendored llama.cpp is a separate work item, NOT folded into this PR.
- To enable downloads: record each file's LFS SHA-256 from the Hub file page (or `hf download` + local `sha256sum`) into `SharedGgufCatalog`, then the download button activates. Do not fill hashes in from memory.

### What was deliberately NOT changed

- `llama_bridge.cpp` and the vendored llama.cpp: no JNI signature change (the fd path is just a path string); no vendor update (see LFM3 note above).
- `n_threads`: LA-1 already merged (#81); untouched.
- `SlmModelStore` install flow (`/tcode slm install`): still works — legacy models load by file path until migrated. The old manual-drop inbox is untouched.
- `SlmAdmissionPolicy`, `SlmDeviceProbe`, `PerformanceCoreDetector`: reused, not modified.
- `.github/workflows/*`: untouched. Files from open PRs #84 (`DatabaseBackupExporter`, `SovereignDatabase`) and #85 (`SovereignGraphEngine`): untouched.
- SH-2, LA-M5, LA-T1-1/LA-T1-2, SE-P1: no overlap with this diff's lines; left alone.

### Honest limitations (read before merging)

- **SAF index write is not atomic**: `models.json` is written create-temp → delete-old → rename-temp, because SAF has no atomic replace. A crash in that window can lose the index; the blast radius is a rescan (the index is advisory and rebuildable), never data loss. Documented in `SharedGgufStore`'s class doc.
- **Downloads are inert until hashes are recorded** (hash-pending, above). The download path itself is implemented and will be exercised by CI only in its refusal branches; a real end-to-end download needs the hash + a device run (see verification steps).
- **No local build/test was possible**: no Android SDK / Java / Gradle on this VM. Verification is CI-only (`testDebugUnitTest` + `assembleDebug` on this PR). The new unit tests are written to the repo's existing host-JVM patterns (temp dirs, synthetic fixtures, no Android types in the pure files).

### Tests (JVM, run in CI)

- `GgufHeaderParserTest`: valid v2/v3 headers (name/arch/Q4_K_M/params from tensor infos), bad magic, unsupported versions (1, 4), truncated files (half, 10 bytes, empty, mid-KV) → unrecognized; missing `general.name` still parses; `file_type` mapping incl. unknown → `FTYPE_<n>`.
- `GgufSuggesterTest`: fit math (0.8B ≈ 0.66 GB, 1.7B ≈ 1.3 GB); Moto G 4 GB profile — 0.8B present-verified suggested, 1.7B suggested, 3B refused by the hard cap, smallest fitting present preferred, unverified present not suggested, hash-pending catalog not suggested as download, catalog entry with a hash suggested as download, fitting-but-unsupported entry names the llama.cpp gap, starved RAM → plain None, low-RAM device → None.
- `SharedGgufIndexTest`: serialize→parse round-trip, unknown fields ignored, entry without sha256 ignored, path-in-`file` ignored, corrupt text → empty index, merge same-sha256 → one/last-writer-wins, different hashes both kept, incoming without hash dropped, upsert stamps header, find by file/sha256 (case-insensitive).
- `SpokeSlmInferenceTest` (+4): `warm()` with a shared-fd source calls `loadSharedFd` with the fd path and hands the lease to the runtime (released on `unload()`); failed fd load releases the lease; `attempt()` with an already-loaded runtime releases the fresh lease and still generates; `modelSource = null` falls back to the legacy file path.
- Leak scan on this diff: clean (0 hits); `git diff --check`: clean; no added blob is the empty blob (the 4 empty blobs in the tree are pre-existing vendored llama.cpp files, present at base `c149d4e`).

### Glenn-side device verification (Moto G 2025 — exact steps)

Run on the Moto G with this PR's debug build. No Blu lease needed (Moto G is the daily driver; the Blu View 5 shared-handset lease does not cover it).

**Setup first**: install the debug APK, open IndiOSINT → Settings → Models. Expected: onboarding copy + "Pick folder". Pick **Documents**. Expected: folder line reads `Documents /.Sovereign_GGUFs`; no models listed; suggestion says no model is present and (until hashes are recorded) that download is blocked on SHA-256.

**1. FD load (spec §8 acceptance).**
 1. On a laptop, `hf download axteam/Qwen3.5-0.8B-GGUF Qwen3.5-0.8B-Q4_K_M.gguf` (or copy a known-good Qwen3.5-0.8B Q4_K_M file), then `adb push Qwen3.5-0.8B-Q4_K_M.gguf /sdcard/Documents/.Sovereign_GGUFs/` (create the folder first if the picker has not: `adb shell mkdir -p /sdcard/Documents/.Sovereign_GGUFs`).
 2. In the app: Settings → Models → Rescan. Expected: the model appears with name `Qwen3.5-0.8B`, quant `Q4_K_M`, ~0.5 GB, params ~0.8B. Verified state: "not verified" (its hash is unknown to any catalog — expected).
 3. Tap the model → "Use" → confirm the file + SHA-256 shown. Expected: it becomes ACTIVE.
 4. Run `/tcode slm enable`, then ask a guide question. Expected: the model loads (watch logcat for `MantleLlamaBridge: nativeLoad: model + context ready`) and answers from Tier 2.
 5. After the session, check app-private storage: `adb shell "ls /data/data/com.indiosint.app/files/slm/"` should show NO `.gguf` copy of the shared model, and `find /data/data/com.indiosint.app -name '*.gguf'` should list only a legacy model if one was ever installed there. Pass = generation works AND no app-private copy exists.
 6. Also drop a garbage file (`echo junk > /sdcard/Documents/.Sovereign_GGUFs/broken.gguf`), Rescan. Expected: listed as "Unrecognized", never suggested, and tapping it offers no "Use".

**2. Migration (§9).**
 1. Precondition: a legacy model in `filesDir/slm/` — install one first via the old flow (`/tcode slm install <name>` from the model inbox, then `confirm`), or `adb push` a `.gguf` into the app-private dir via `run-as com.indiosint.app` (debug build).
 2. Open Settings → Models. Expected: a "Move <name> (<size>) to the shared folder?" prompt with Move / Move all / Not now.
 3. Tap "Move". Expected: the file appears in `.Sovereign_GGUFs/` (check via `adb shell ls /sdcard/Documents/.Sovereign_GGUFs/`), the original disappears from `filesDir/slm/`, the prompt never reappears (reopen Settings → Models to confirm), and the moved model loads on the next `/tcode slm enable` warm.
 4. Tap "Not now" on a second legacy model, kill and relaunch the app, reopen Models. Expected: no prompt (dismissed for this version). (Re-prompt on the next app update is by design.)

**3. Grant loss (§10).**
 1. With the folder set up, go to Android Settings → Apps → IndiOSINT → Permissions → Files and media (or "All files access" entry for the SAF grant) and revoke the Documents access — or `adb shell cmd appops set --uid com.indiosint.app MANAGE_EXTERNAL_STORAGE ignore` is NOT the path; use the system UI to remove the persisted URI grant (Settings → Apps → IndiOSINT → Storage → Clear access, or revoke via the Files app's "Remove access" for the app).
 2. Reopen IndiOSINT → Settings → Models. Expected: a "folder permission was lost" re-prompt with "Pick folder again" — and NO silent fallback: Tier 2 must not download anything privately (confirm no new files appear under `filesDir/`), and `/tcode slm probe` still reports the device only.
 3. Pick Documents again. Expected: the existing `.Sovereign_GGUFs` is adopted (not duplicated — `adb shell ls /sdcard/Documents/` shows exactly one), models reappear on Rescan.

**4. Hash recording (unblocks downloads).** On the laptop: `sha256sum Qwen3.5-0.8B-Q4_K_M.gguf` (from the Hub download), then set `expectedSha256` for the Qwen entry in `SharedGgufCatalog.kt` in a follow-up commit. Then, on the phone with an empty shared folder: Settings → Models → Download on Qwen3.5-0.8B. Expected: progress shows, file lands in `.Sovereign_GGUFs/` with a `models.json` entry (`added_by: com.indiosint.app`, `verified_at` set), and it loads per test 1. (Do the same for LFM3 only after the vendored llama.cpp gains `lfm3` support.)
