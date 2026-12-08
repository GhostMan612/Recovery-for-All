## PAD decision record (P-FP-1, docs-only)

New `blueprints/pad-decision-record.md` (193 lines) — the PAD decision record the v1.1 delta requires, with the v1.1 wording applied:

- **Per-model PAD verdicts vs the catalog** (`lib/services/gguf_model_service.dart:110–160`): Gemma 253 MiB fits one on-demand pack; Qwen 530 MiB is 18 MiB over the 512 MB ceiling; SmolLM2 1,100 MiB needs a 512+512+76 MiB 3-way split; Phi-4 2,700 MiB exceeds the 2 GB all-packs cap alone; catalog total 4,583 MiB ≈ 4.8 GB.
- **Ceilings:** the v1.1 printed ceilings (512 MB/pack, 2 GB all-packs) **plus** the restored 1 GB install-time combined cap (C14/D11), and the LexiForge tier table (LITE 491 MB → one on-demand pack; BALANCED 1,117 MB → 3× ≤512 MB split; PRO 2,105 MB → external downloader — flagged as LexiForge numbers, not re-verified here, per delta §(f)).
- **Downloader-preservation constraint:** `downloadModel()` (`:518`) stays as the sideload path and is NEVER deleted for PAD adoption; future PAD is Gemma-only behind a Play-vs-sideload branch whose design is a follow-up decision; no flavors exist (verified zero `productFlavors` hits). Range resume is a downloader-hardening task, not a PAD task (verified zero `Range`/`resume` hits in the service). The 29 MB GTFS feed stays in base.
- **Status:** DECISION RECORDED. Settles the PAD question; authorizes no PAD code and no billing code — D1 (monetize at all?) is still unanswered and still gates everything.

### Unreferenced asset dropped

`assets/screen-20260903-084152.mp4` (12,851,752 B) deleted + the one-line pubspec removal (`- assets/` at `:79` — the file was the sole top-level file under `assets/`, all subdirs listed individually at `:80–85`). Repo-wide grep for `mp4` / `084152` / `screen-2026` found zero references (only `.gitignore` comments about unrelated demo `.mp4`s under `media/`).

### Verification on this VM

- `flutter analyze`: **No issues found!**
- `python3 tools/verify_invariants.py`: **PASS — 14 invariants hold**. `verify_no_hardcoded_colors.py`: **PASS**.
- `flutter test` was **not run to completion locally — environmentally blocked, not a code failure** (four attempts: dispatch timeout, OOM-killed test compiler, `/tmp` full, OOM under sibling load; logs in `~/workspace/recovery-prs/flutter-test-pad*.log`). The change is docs-only plus an asset removal with zero references; **CI is the authoritative suite run**. Rebased cleanly onto main `d6cd6b2` (no conflicts); gates re-run post-rebase.
