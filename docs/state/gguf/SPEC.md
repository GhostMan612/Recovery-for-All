# Shared GGUF Model Store — cross-repo spec (v1)

Status: SPEC — direction approved by Glenn, 6 Dec 2026. Folder name decided by Glenn: `.Sovereign_GGUFs`. Hardened status quo (global shared path) ADOPTED by Glenn, 7 Dec 2026 ~16:06 CST — see D9–D12 and §16. Deletion guard (D13) DECIDED by Glenn, 7 Dec 2026 ~16:13 CST — lease/refcount record in `models.json`, 30-day stale lease. Missing-model scan (D14) + download free-space gate added 7 Dec 2026 ~16:50 CST — Glenn's call. Qwen2.5-3B DROPPED from the catalog by Glenn, 7 Dec 2026 ~22:00 CST (picker D-1) — catalog is Qwen3.5-0.8B + LFM3-1.7B only; no 3B entry, no 3B recommendation on any tier.
Scope: HuntingDog, Sovereign-LexiForge, IndiOSINT, Recovery-for-All, Sovereign-MemoirForge, SovereignStoryWeaver (StoryWeaver added 7 Dec 2026 via the adopted global shared-path design). New repos: any new Sovereign project that loads GGUFs on-device adopts this spec and the Documents/.Sovereign_GGUFs canonical path from the start (standing rule, Glenn 7 Dec 2026).
Tagger adopts it when it gains an on-device local model (verify live main first — its clone shows blueprints only, no GGUF code).

## 1. Problem

Five Android apps each download their own copy of the same models — Qwen3.5-0.8B (~0.6 GB), LFM3-1.7B (~1.1 GB) — on a 4 GB Moto G where storage is the pinch. One shared folder, downloaded once, every app reads from it. Every GGUF-using app also gets a phone scan that suggests which model to download and use, and shows which catalog models are missing from the shared folder (D14). (Qwen2.5-3B ~1.9 GB was listed here until 7 Dec 2026 ~22:00 CST, when Glenn dropped 3B from the catalog — picker D-1.)

## 2. Design decisions (decided — do not relitigate in a PR)

- **D1 — Folder name: `.Sovereign_GGUFs`** (exact, case-sensitive). Dot-prefixed, so it is hidden from file managers and from MediaStore indexing. Models are managed through the apps' model screens, not the file manager.
- **D2 — Location: `Documents/.Sovereign_GGUFs`, via the SAF tree picker.** Canonical folder: **`/storage/emulated/0/Documents/.Sovereign_GGUFs`** — the shared folder sits inside Documents. The user picks Documents (recommended) as the parent and the app creates or adopts `.Sovereign_GGUFs` inside it. (Decision: Glenn, 6 Dec 2026 22:13 CST, main chat, plain-words call — keep Documents as the canonical parent. This reverses the 21:14 CST root lock from the StoryWeaver chat, which is withdrawn; root is out.)
- **D3 — Access: Storage Access Framework only.** No `MANAGE_EXTERNAL_STORAGE` (Play rejects it for these apps). No `Android/data/<package>` sharing (scoped storage makes it per-app private; the literal `android/data/llama.cpp/models/` path is rejected).
- **D4 — Trust: the shared folder is untrusted input.** SHA-256 verification before first load, always. The index is advisory only.
- **D5 — Loader: llama.cpp loads via file descriptor.** Open the file with `ContentResolver.openFileDescriptor(uri, "r")`, pass `/proc/self/fd/<n>` to `llama_model_load_from_file`. Hold the fd open for the model's lifetime; close on unload.
- **D6 — Downloads: into the shared folder only, never app-private.** Stream to a cache `.tmp` file, verify the hash, then copy in and delete the cache copy. **Free-space gate (spec value):** before starting a download, free space must be ≥ 2× the model size — the transient holds both the cache temp and the copy into the shared folder. If below, block the download with a message naming the space needed and the space available. (Added 7 Dec 2026 — Glenn's call; he can change the 2× number.)
- **D7 — One index: `models.json` in the folder.** Atomic write (temp + rename). Last-writer-wins with merge-on-read keyed by sha256. Advisory only.
- **D8 — Migration: legacy private-dir models are moved, never re-downloaded.** Copy + verify + delete original, one-time prompt per model.
- **D9 — Convergence hint (SHOULD): `DocumentsContract.EXTRA_INITIAL_URI`.** Every app passes the canonical folder URI (`Documents/.Sovereign_GGUFs`) as `EXTRA_INITIAL_URI` when launching the `ACTION_OPEN_DOCUMENT_TREE` picker, so the user is nudged to the same folder in every app. Display hint only — grants nothing, does not force the pick. Device leg T1 confirms the exact URI and the not-yet-created-folder case. (Adopted 7 Dec 2026.)
- **D10 — Rename-resilient folder resolution.** At setup, store the `.Sovereign_GGUFs` folder's document ID (not just the parent tree URI); resolve the folder by document ID, falling back to name lookup + adopt. Closes the rename/move failure mode (a rename today silently orphans models into a second empty folder). (Adopted 7 Dec 2026.)
- **D11 — Grant-recovery on startup.** On launch, if the stored tree URI is gone but `getPersistedUriPermissions()` still lists the grant, recover it instead of re-prompting. Covers the data-clear case if the system grant survives (device leg T2 settles whether it does). Re-prompt only if no persisted grant exists. (Adopted 7 Dec 2026.)
- **D12 — `models.json` single-writer convention + rescan-rebuild.** Keep temp+rename atomic publish and merge-on-read (D7). The app that downloads a model writes the entry; other apps merge on read. A rescan-rebuild path rebuilds the index from the folder, so a lost entry is metadata, never a lost model. No cross-process lock exists in the SAF API — do not pretend otherwise. (Adopted 7 Dec 2026.)
- **D13 — Deletion guard: lease/refcount record in `models.json`.** (DECIDED — Glenn, 7 Dec 2026 ~16:13 CST, decision 3.) Each app writes a lightweight lease entry in `models.json` when it opens a model, and refreshes the lease on every open. Lease schema: `{"package": "<app package name>", "file": "<model file name>", "last_open": "<ISO-8601 UTC timestamp of last open>"}`. Leases live in a top-level `"leases"` array (additive field; old clients ignore it). Deletion rules: (a) a model with any LIVE lease cannot be deleted silently — the deleting app blocks the delete and prompts, naming the file and the leasing app's package; (b) STALE-LEASE RULE (spec value): a lease is stale after the model has not been opened in **30 days** — a stale lease does not block deletion, and the deleting app removes the stale lease entry when it deletes the file (rationale: 30 days covers apps a user opens monthly, while abandoned leases from a crashed or uninstalled app do not block deletion forever; Glenn can change the number); (c) ONLY-COPY RULE: if the file being deleted is the only copy of that catalog entry in the folder, deletion requires explicit user confirmation naming the file — even with no live lease. A lease is written/refreshed on model open only (not on scan or download). `models.json` remains advisory (D7): a missing or corrupt `leases` array means no guard (deletion falls back to the only-copy confirmation), never a load failure.
- **D14 — Missing-model scan.** The scanner diffs the app's catalog against the shared-folder inventory (folder listing + `models.json`) and lists the catalog models that are missing — absent from the folder, or present with a wrong size/hash (counts as missing: re-download/verify). The missing list is shown on the Models screen with fit info per model (expected RAM, size, whether it fits this device) and a download button per model; the suggester's recommendation is highlighted when the recommended model is missing. Downloads use the existing D6 flow and never auto-download without the user's tap. (Added 7 Dec 2026 — Glenn's call.)
- **D-2 — Qwen3.5-0.8B has no pinned publisher GGUF build.** (Recorded 8 Dec 2026 — picker D-2; the behaviour was already in code, this line records it.) The publisher (Qwen) ships SafeTensors only; every GGUF build is a community quant with its own bytes and hash, so no single publisher hash exists to pin. Its shared-folder download requires a user-supplied expected SHA-256 (plus publisher URL, expected size, and weight licence), verified before copy-in per §7/D4; a mismatch deletes the temp and no file lands in the folder. Until a build is pinned, Qwen files load only after the §11 unknown-hash confirmation.
- **D-3 — Device-wide stray-.gguf sweep is NOT built.** (Recorded 8 Dec 2026 — picker D-3; remains an open decision.) Access is SAF-only (D3): no device-wide scan for stray `.gguf` files exists. Whether to build one — and by what access mechanism — is Glenn's call.

## 3. Folder layout

```
<parent>/.Sovereign_GGUFs/
  models.json
  Qwen_Qwen3.5-0.8B-Q4_K_M.gguf
  lfm3-1.7b-q4_k_m.gguf
  ...
```

## 4. `models.json` schema

```json
{
  "version": 1,
  "updated_at": "2026-12-06T12:00:00Z",
  "updated_by": "com.huntingdog",
  "models": [
    {
      "file": "Qwen_Qwen3.5-0.8B-Q4_K_M.gguf",
      "name": "Qwen3.5-0.8B",
      "source_url": "https://huggingface.co/bartowski/Qwen_Qwen3.5-0.8B-GGUF/resolve/main/Qwen_Qwen3.5-0.8B-Q4_K_M.gguf",
      "sha256": "fb044e93939a70469c905781334f5de1e6c8b608ced6cbc8c9249bd4127d9526",
      "params_b": 0.8,
      "quant": "Q4_K_M",
      "bytes": 579615840,
      "added_by": "com.huntingdog",
      "added_at": "2026-12-06T12:00:00Z",
      "verified_at": "2026-12-06T12:00:00Z"
    }
  ],
  "leases": [
    {
      "package": "com.huntingdog",
      "file": "Qwen_Qwen3.5-0.8B-Q4_K_M.gguf",
      "last_open": "2026-12-07T14:00:00Z"
    }
  ]
}
```

Rules: `sha256` is required for every entry; entries without a hash are ignored by the loader. `file` is a bare filename, never a path. Unknown fields are ignored (forward-compatible). Single-writer convention (D12): the app that downloads a model writes the entry; other apps merge on read. Rescan-rebuild: the index can be rebuilt from the folder scan at any time, so a lost entry is metadata, never a lost model. Leases (D13): one lease per (package, file), written/refreshed on model open; a lease is stale after 30 days with no open and does not block deletion; a live lease blocks silent deletion (prompt naming the file and the leasing app); deleting the only copy of a catalog entry always needs explicit confirmation naming the file. A missing or corrupt `leases` array means no guard, never a load failure.

## 5. Scanner

- Enumerate `*.gguf` (case-insensitive extension) via `DocumentFile` under the stored tree URI.
- Parse the GGUF header: magic `GGUF`, version u32 (2 or 3), tensor_count u64, metadata_kv_count u64, then KV pairs (key: u64 length + UTF-8 bytes; value_type u32; value). Read `general.name`, `general.architecture`, `general.file_type` (u32 quant enum). Parameter count: sum of tensor element counts from the tensor infos, or the catalog value when the header walk is unavailable — record which source was used.
- Cross-check each file against `models.json` by filename, then by sha256 (stream-hash the file when the index has no entry for it; hashing a 1–2 GB file on first scan is acceptable, cache the result in the index with `verified_at`).
- Output: a list of ModelInfo {file, name, arch, quant, params_b, bytes, sha256, verified, source: index|header|both}. Unparseable files are listed as "unrecognized" and are never suggested or loaded.
- Missing-model diff (D14): compare the catalog against the inventory (folder listing + `models.json`); every catalog entry with no matching file, or a file with a wrong size/hash, is reported as missing with its fit info (see §6).

## 6. Suggester (device-fit)

- Device profile: total RAM, available RAM, CPU cores. HuntingDog's `HardwareTierAdvisor.kt` is the reference implementation — reuse its logic, do not reinvent it.
- Fit estimate: RAM ≈ (Params_B × Bits/8) × 1.15 + KV reserve (KV: n_ctx × layers × hidden × 2 bytes; use catalog values where present; Q4_K_M ≈ 0.58 GB per 1B params as the rule of thumb).
- Rules: prefer a verified model already present in the shared folder; otherwise recommend the smallest model that fits the app's task tier. On the Moto G 2025 (4 GB) recommend Qwen3.5-0.8B or LFM3-1.7B and **never** suggest a 3B+ model. Show size + expected RAM + the reason for the recommendation. If nothing fits, say so plainly — do not suggest a model that will OOM.
- The suggester runs on the Model screen and after every scan. It never auto-downloads without the user's tap.
- The missing-model list (D14) is shown alongside the suggestion; the recommended model is highlighted when it is missing from the shared folder.

## 7. Downloader

- Catalog-driven (per-app catalog of known-good models with source URL + expected SHA-256; LexiForge's `ModelCatalog` is the reference).
- Stream to a cache `.tmp` file with resume (HTTP Range) where the host supports it. On completion, SHA-256 the temp file. On mismatch, delete it and report — never move a mismatched file into the shared folder.
- Free-space gate (D6): before starting the download, free space must be ≥ 2× the model size; if below, block with a message naming the space needed and the space available.
- Move into the folder (copy via ContentResolver + delete temp), then append the index entry (atomic write) with `added_by` = this app's package and `verified_at` = now.
- Download progress + cancellation. A cancelled download leaves no partial file in the shared folder.

## 8. Loader

- Resolve the chosen ModelInfo → open the `DocumentFile` via `ContentResolver.openFileDescriptor(uri, "r")` → fd → path `/proc/self/fd/<fd>` → `llama_model_load_from_file(path)`.
- Verify SHA-256 before first load of any file the index does not already mark verified (stream-hash, then update the index). If the hash mismatches the catalog/index, refuse to load and surface "model failed verification" with the filename — never fall back to loading it anyway.
- Hold the `ParcelFileDescriptor` open for the model's lifetime; close on unload. Do not copy the model to app cache for loading (that would defeat the dedupe).
- Acceptance: a device test loads a model from the shared folder via the fd path and runs a short generation; no copy of the `.gguf` exists in app-private storage afterwards.

## 9. Migration (one-time, per app)

- Known legacy private locations (confirm live per repo): LexiForge models dir (`ModelDownloadManager`), HuntingDog `GgufModelStore` dir, MemoirForge `ModelStorageManager` dir, IndiOSINT native models dir, Recovery Flutter app-documents models dir.
- On first run after the shared folder is set up: scan the legacy dir; for each `.gguf`, hash it, copy it into the shared folder (skip if an identical sha256 is already there), verify the copy, delete the original, add the index entry. Prompt once per model ("Move Qwen3.5-0.8B (0.6 GB) to the shared folder?"), with "Move all" / per-model choice. Record a moved marker (SharedPreferences/DataStore key per legacy path) so it never re-prompts.
- If the user declines, the app keeps using the legacy file and asks again only on the next app update, not every launch.

## 10. Onboarding + settings UX

- First model need (or first launch of the Model screen): one screen explains it — "Your Sovereign apps share one model folder so you download each model once. It lives in your Documents folder: in the picker, pick Documents (recommended) and the app will create or adopt the hidden .Sovereign_GGUFs folder inside it." → system folder picker → persist the grant (`takePersistableUriPermission`, read + write) → adopt or create `.Sovereign_GGUFs` inside the picked parent → store the tree URI.
- If the grant is lost (user revoked it, app data cleared): FIRST attempt grant-recovery (D11) — check `getPersistedUriPermissions()` and recover the grant if it is still listed. Re-prompt with the same flow only if no persisted grant exists. Never silently fall back to an app-private download.
- Settings → Models shows: current shared folder (parent display name + `.Sovereign_GGUFs`), scanned models with size/quant/verified state, the suggestion, download buttons, "Change folder", "Rescan".
- If the user picks a different folder in each app, two folders result — the onboarding copy names the Documents `.Sovereign_GGUFs` folder as the canonical location to keep all five apps on the same one. (Known limitation, v1.)

## 11. Security notes

- The shared folder is untrusted: any app with the grant, the user, or a bad file can write into it. Mitigations: SHA-256 before load (D4); never execute anything from the folder; never follow symlinks out of the folder; the index is advisory (D7); a file whose hash is unknown to any catalog loads only after an explicit user confirmation that names the file and its hash.
- Do not store API keys, tokens, or credentials in the folder or the index.

## 12. Per-repo integration

- **HuntingDog:** extend `core/ai/GgufModelStore.kt` to the shared store; `HardwareTierAdvisor.kt` is the suggester reference; surface the picker in `ui/ai/HoundMindSoulSettings.kt` / `HoundOrbSheet.kt`. Verify file paths live — local clone is at main `3602a6e`.
- **LexiForge:** retarget `ModelCatalog` + `ModelDownloadManager` to the shared store; keep per-tier expectedSha256 enforcement (SE-M2); the catalog gains scan/suggest. Verify live — local verify-clone is stale (`20a91db`); live main is `1aaee61`.
- **IndiOSINT:** retarget the native loader (`llama_bridge.cpp`, vendored llama.cpp) to the fd path; add the Kotlin store + picker UI. Verify live — local clone main `2575092`.
- **Recovery-for-All:** Flutter/Dart — add the scanner/suggester in Dart with a platform channel for the SAF grant + fd path; the llama `.so` set already ships. Verify live — local clone state unknown, confirm paths before building.
- **MemoirForge:** retarget `ModelStorageManager.kt` + `LlamaCppMemoirEngine.kt`; surface the picker in `PersonaSettingsScreen.kt`. Verify live — local clone main `feea689`.
- **Tagger (not in this wave):** verify live main for GGUF code; when it gains an on-device local model it adopts this spec unchanged.

## 13. Acceptance criteria (per repo)

- [ ] First-run flow creates/adopts `.Sovereign_GGUFs` under the picked parent; the grant persists across restarts.
- [ ] Scanner lists every `.gguf` in the folder with name/quant/params/verified state; unparseable files are listed as unrecognized, never suggested.
- [ ] Suggester recommends a fitting model on the Moto G profile and refuses 3B+ there.
- [ ] Download lands in the shared folder with a verified hash and an index entry; a tampered download is rejected and leaves no file behind.
- [ ] A model loads from the shared folder via the fd path and generates; no copy exists in app-private storage after.
- [ ] Migration moves a legacy model once (copy + verify + delete original) and never re-prompts.
- [ ] Losing the SAF grant re-prompts instead of silently downloading privately.
- [ ] Deletion guard (D13): opening a model writes/refreshes a lease in `models.json`; deleting a model with a live lease is blocked with a prompt naming the file and the leasing app; a lease older than 30 days does not block; deleting the only copy of a model requires explicit confirmation naming the file.
- [ ] Missing-model scan (D14): the Models screen lists catalog models absent from the shared folder (or with a wrong size/hash) with fit info and a download button per model; the recommended missing model is highlighted.
- [ ] Downloader blocks a download when free space is below 2× the model size, naming the space needed and the space available.
- [ ] Unit tests: GGUF header parse, fit math, index merge. Device tests: fd load, migration, grant loss.
- [ ] Draft PR per repo; CI green + MERGEABLE/CLEAN; merge under the standing mandate (squash, prune after confirming). Device-only legs (Moto G fd load, migration) are specced for Glenn's laptop/phone where they cannot run in CI.

## 14. Rejected alternatives (recorded)

- `android/data/llama.cpp/models/`: impossible — scoped storage, per-app private.
- `MANAGE_EXTERNAL_STORAGE`: Play rejects it for these apps.
- Provider app + ContentProvider: workable but adds a hard dependency and cross-app signing friction; revisit only if SAF proves unworkable. (Fallback, see §16 — gated on Moto G proof of the mmap hop, a confirmed signing design, and a specified host-missing fallback.)
- Per-app private downloads (status quo): rejected — the duplication this spec exists to end.
- `sharedUserId`: OUT — deprecated since API 29, removal risk, irreversible once shipped, does not grant shared-folder access.
- MediaStore / Downloads: OUT — cross-app reads of another app's Downloads file are explicitly forbidden except through SAF, which brings you back to this spec with a worse folder.
- StorageManager / StorageVolume: OUT as a sharing mechanism — volume discovery only; grants still go through SAF.
- Symlinks / well-known paths into another app's `getExternalFilesDir`: OUT — Android 11+ forbids access to another app's app-specific directory.
- Cross-profile / DevicePolicy / CompanionDevice: OUT — no shared-file-storage mechanism exists in any of them; work profiles have separate storage.

## 15. Open points (Glenn's, not to be decided in a PR)

- **Decision 3 — deletion-guard policy (DECIDED 7 Dec 2026 ~16:13 CST):** lease/refcount record in `models.json` (D13) — lease on model open, 30-day stale lease, live lease blocks silent deletion with a prompt naming the file and the leasing app, only-copy confirmation. Warning-only guard rejected by Glenn's pick.
- **Decision 2 — mechanism 2 as phase 2 (OPEN, gated):** approve only after Moto G legs T3–T6 pass (see §16).
- **Decisions 4–6 (signing certs, File Manager as MES host, root finally closed):** only relevant if the provider fallback is ever pursued; root stays out unless Glenn explicitly revisits it.
- Folder name and SAF shape are Glenn's calls, made 6 Dec 2026; the hardened status quo was adopted 7 Dec 2026. If a repo finds SAF unworkable in practice, spec the failure with evidence and stop — do not silently switch mechanisms.

## 16. Roadmap — phase 2 and fallback (adopted design, 7 Dec 2026)

- **Phase 2 — URI-permission sharing (design mechanism 2):** a sibling app that holds a persisted SAF grant shares it via `grantUriPermission()` + the receiver's `takePersistableUriPermission()`, so later-installed apps receive the grant without a picker (picker remains the fallback). GATED on Moto G device legs T3–T6 proving caveats C1, C5, C6, C7 (see design §6). NOT to be built until those legs pass. If any leg fails, mechanism 2 stays off the table and the hardened status quo stands alone.
- **Fallback — host/provider app (design mechanism 3):** a ContentProvider host (e.g. Sovereign File Manager) serving model fds to siblings. Revisit ONLY with (a) Moto G proof of the mmap double-hop (device leg T8), (b) a confirmed signing design (one shared cert or `signature|knownSigner`), and (c) a specified host-missing fallback (per-app SAF re-pick).
- **Deletion guard (D13):** DECIDED 7 Dec 2026 ~16:13 CST — lease/refcount record in `models.json`, 30-day stale lease. Build dispatched to the six repos alongside the §3 items 1–4 + 6 work (see build-tracker.md).
