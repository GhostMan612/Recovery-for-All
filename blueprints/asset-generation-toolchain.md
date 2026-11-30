# blueprints/asset-generation-toolchain.md
# ============================================================
# As Above, So Below. As Within, So Without.
# The Future Dictates the Past and the Past is Always Present.
# ============================================================

# Recovery for All — Local Asset-Generation Toolchain (Discovery Record, 2026-11-27)

This document records **what is actually installed and callable on this machine** for
generating Recovery for All (RFA) assets, and the exact pipelines for the recovery pet,
the pet dresser, SFX and BGM. It is a discovery/integration guide, **not** a spec status
change: nothing in `SPEC_IMPLEMENTATION_LEDGER.md` moves because of it.

## 1 · Tool inventory (verified this session)

### 1.1 Tools available to the coding agent
| Surface | Tools | Relevance to assets |
| --- | --- | --- |
| Built-in file tools | `read`, `write`, `edit`, `grep`, `glob` | Author manifests, frame maps, source generators |
| `shell` (PowerShell 5.1) | local processes | Run the generators below. **Never round-trip source through PowerShell** (ANSI decode mangles UTF-8) |
| Code Mode `blender-mcp` | 17 tools: `prim`, geometry/materials, `render`, `preview`, `gentex`, `bake`, `export` (FBX/GLB/GLTF/OBJ), `blueprint` | Build/pose the 3D pet and cosmetics; render sprite frames; export models |
| Code Mode `generate_image` / `generate_video` | prompt-driven image/video generation | Concept art and texture sources; not pixel-exact atlas output |
| Code Mode `browse` / `browser` | pages, tabs, network, screenshots | Inspect generator UIs and local file previews |
| Code Mode `opencode` | worktrees, MCP resources/events, model list | Session/worktree management only |
| Code Mode `automation` | cron/timer/event triggers | Optional scheduled regeneration — not needed for a one-off asset drop |

**No Godot or Toxic Creationz MCP server is registered** in the agent tool catalog. Both are
local executables reached through the filesystem/TCP, documented below.

### 1.2 Local generators (on this machine)
| Tool | Location | Interface |
| --- | --- | --- |
| Godot 4.0 stable | `C:\Godot\Godot_v4.0-stable_win64_console.exe` | `--headless --path <vault> --editor --quit` import/render |
| Godot 4 Asset Vault | `C:\godot4-asset-vault` | deterministic Python generators + stdio JSON-RPC MCP server; `manifest.json`, `ASSET_MANIFEST.json`, `PROVENANCE.md` |
| Vault audio studio MCP | `tools\audio_studio_mcp_server.py` | newline-delimited JSON-RPC 2.0 on stdio (`initialize`, `tools/list`, `tools/call`, `ping`) |
| Vault tool CLI | `tools\audio_studio_tools.py --list` / `--call NAME --args JSON` | direct calls without a client |
| Vault image backend | `tools\local_image_backend.py` | ComfyUI (`COMFYUI_URL`, `COMFYUI_CHECKPOINT`) or Diffusers (`LOCAL_DIFFUSERS_MODEL`) via `IMAGE_BACKEND` |
| Toxic Creationz Studio (TCS) | `C:\Toxic Creationz Studio` (`dev/v1.2-game-forge`) | native JSON-RPC 2.0 TCP at `127.0.0.1:9450`; FastMCP bridge `mcp\daw_mcp_server.py` |
| TCS release binary | `dist\ToxicCreationzStudio-win64\Toxic Creationz Studio.exe` | launch it; IPC server listens on `9450` automatically |
| Ollama binary | `C:\Users\612co\AppData\Local\Programs\Ollama\ollama.EXE` | HTTP default `http://127.0.0.1:11450`; RFA LAN bridge `http://192.168.4.144:8000` (off by default, explicit consent) |
| Python | 3.14 | `numpy 2.5.2`, `pillow 12.3.0` installed |

### 1.3 Verified backend state (2026-11-27)
- Vault audio MCP `--self-test`: **PASS**; 7 tools listed; `synthesize_sfx` produced a real WAV.
- TCS Python suite: **52/52 OK** (69 s).
- Vault image backend `--self-test`: **PASS**, but `generate_sheet_image` returns
  `backend_unavailable` until `IMAGE_BACKEND=comfyui` or `diffusers` is set.
- `ffmpeg`, `sox`, `piper`: **not on PATH**. Ollama binary present but its HTTP server was
  **not listening** during the check. TCS IPC `9450` was **not listening** (DAW not launched).
- Consequence: **deterministic procedural audio works right now**; LLM cue sheets, TTS,
  generative image sheets and DAW-backed BGM/SFX require starting the relevant backend first.

## 2 · RFA asset conventions and hard constraints

- `pubspec.yaml` declares `assets/`, `assets/images/`, `assets/models/`, `assets/lottie/`,
  `assets/sounds/`, `assets/game/sprites/`. Anything new must land under one of these or the
  `pubspec.yaml` asset list must be extended (and gates re-run).
- SFX are consumed by `lib/services/feedback_service.dart` via `audioplayers` `AssetSource`
  (`sounds/<name>.wav`), behind the `feedback_sound_v1` toggle. Current seven WAVs are 6–24 KB.
- Pet/trial atlases live in `assets/game/sprites/` as 1024×1024, 4×4, 256 px cells, transparent
  RGBA, ≤1.5 MB each, with a frame-map README. Frame 0 is the reduced-motion static pose.
  Source generators are Blender scripts in `media/game-art/`.
- **Invariant 12:** no system emoji glyph as artwork (`displayEmoji`, `presetEmojis`, `.emoji`).
  Raster/vector art is fine; emoji is a per-device font dependency and tofu on low-end builds.
- Avatar and cosmetics are **code-painted vectors** (`AvatarPainter`, `CosmeticIconPainter`).
  New sprites must supplement, not replace, that silhouette-first identity; keep the reduced-motion
  / low-end static path working and never make a glyph the only representation.
- **P0-03 licensing is unresolved:** `LICENSE` is MIT © Toxic Creationz while old README language
  claimed proprietary. Do not assert exclusivity over imported art. Vault art is `CC0_CURATED`,
  `ORIGINAL_PROCEDURAL` or CC0/MIT per `PROVENANCE.md` + `manifest.json`; record provenance in a
  sibling README for every imported pack.

## 3 · Pipeline A — SFX and BGM (Toxic Creationz Studio + vault)

### A1. Deterministic SFX (no backend required) — usable now
From `C:\godot4-asset-vault`:
```powershell
python tools/audio_studio_tools.py --call synthesize_sfx --args '{"spec":{"kind":"sweep","duration":0.35,"sample_rate":44100,"seed":7,"f0":440,"f1":1200},"out_path":"C:/Recovery for All/assets/sounds/pet_spark_alt.wav"}'
python tools/audio_studio_tools.py --call master_audio --args '{"source_path":"...","out_path":"...","target_peak_db":-1.0,"target_lufs_db":-16.0,"soft_clip":true,"fade_ms":8}'
```
Kinds: `noise_burst`, `sweep`, `impact`, `hum`. Seeds make output reproducible.

### A2. DAW-backed SFX and adaptive BGM (launch TCS first)
1. Launch `C:\Toxic Creationz Studio\dist\ToxicCreationzStudio-win64\Toxic Creationz Studio.exe`.
   It opens `127.0.0.1:9450` and speaks **newline-delimited JSON-RPC 2.0**:
   `{"jsonrpc":"2.0","id":1,"method":"<method>","params":{...}}\n` → one JSON response line.
2. Either call TCP directly, or run `python mcp/daw_mcp_server.py` (needs the `mcp` package)
   and use these FastMCP tools:
   - `forge_game_sfx_batch(category, count, seed, output_path, peak_db)` — 8 procedural SFX
     categories, up to 16 seeded variations.
   - `export_seamless_game_loop(start_beat, end_beat, output_path, target_lufs)` — click-free
     phase-locked loop, BS.1770 normalized.
   - `export_adaptive_bgm_stems(start_beat, end_beat, output_path, layers, target_lufs)` —
     intensity layers (calm/tension/combat) with identical sample lengths for Godot crossfade.
   - `generate_song_arrangement(genre, key, scale, bars, bpm, seed, complexity)` with
     `get_music_theory_catalog()` (12 keys, 16 scales, 14 genres).
   - `process_vox_barks`, `export_godot_audio_pack` (writes `audio_manifest.json`).
   - `generate_ai_audio_stem` — offline 44.1 kHz synth fallback when Arioso is absent, so it
     does not require a network model.
3. For RFA, render to a **staging directory first** (e.g. under
   `C:\Users\612co\AppData\Local\Temp\opencode\`), master/normalize, then copy only the final WAVs
   into `assets/sounds/`. Keep the file-size budget of the existing set.
4. Wire new cues in `feedback_service.dart`: extend `FeedbackSound`, add the `AssetSource` path,
   reuse the existing consent toggle, and add a host test. Never auto-play on app start.

### A3. Cue sheets / voice (needs backends)
- `generate_cue_sheet` uses Ollama `qwen2.5:3b` at `OLLAMA_HOST`; set
  `OLLAMA_HOST=http://127.0.0.1:11450` and start Ollama. Deterministic fallback exists offline.
- `tts_synthesize` needs `piper` on PATH or `TTS_COMMAND`; neither is configured yet.

## 4 · Pipeline B — Pet and dresser sprites (Blender MCP + vault packer)

1. **Model / pose** with `blender-mcp`: `blueprint` for the structural breakdown, `prim` +
   materials for the creature/cosmetic, `preview` to inspect, then render transparent frames.
   Existing precedent: `media/game-art/ember_kit_generator.py` and
   `craving_wraith_generator.py` build meshes, animate 16 frames, render 256×256 RGBA and stitch.
2. **Pack** with the vault's `tools/pack_8dir_sprite3d_atlas.py` (chroma-key, despill, 8-direction
   mapping, fixed cell size) or the RFA Blender+Pillow stitch pattern. Target the documented
   1024×1024 / 4×4 / 256 px atlas.
3. **Dresser cosmetics** must keep silhouette-first, colour-second identity (matching
   `CosmeticGlyph.signature` and the species/cosmetic palettes). Do not use colour alone to
   distinguish two otherwise identical outlines; `test/cosmetic_vector_art_test.dart` and
   `test/species_vector_art_test.dart` fail on a same-outline pair.
4. Ship an atlas README with frame map, provenance, dimensions, byte size and the reduced-motion
   frame. Frame 0 is always the static pose.
5. Optional generative source frames: with `IMAGE_BACKEND=comfyui` (or `diffusers`) set,
   `generate_sheet_image` produces chroma-keyed sheets on a flat magenta background. Use
   `IMAGE_BACKEND=diffusers` + `LOCAL_DIFFUSERS_MODEL=stabilityai/sdxl-turbo` if no ComfyUI server
   is running. Never route this to a paid API.

## 5 · Pipeline C — 3D models

- `blender-mcp.export(format: GLB | GLTF | FBX | OBJ)` produces portable models. Godot 4 can
  import GLB directly into the vault; RFA currently has **no 3D viewer**, so a model is a source
  artifact, not a shippable asset — bake it to the 2D atlas from §4 for the app.
- Prebuilt GGUF native libs under `android/app/src/main/jniLibs/` are unrelated and must not be
  rebuilt or deleted.

## 6 · Provenance and verification discipline

- For every imported/generated pack: record source, generator command, seed, licence and a
  SHA-256 in a sibling README; mirror the vault's `PROVENANCE.md` style.
- Only commit deliverables and lightweight manifests; keep raw stems and generated intermediates
  out of Git.
- After any asset/code change, run the normal end-of-plan gate batch once
  (`flutter analyze`, `flutter test`, colour gate, 14 invariants, both selftests,
  `generate_code_package.py`). Do not add a gate that cannot go red.

## 7 · First generated slice (2026-11-27)

All three candidate slices were built from the toolchain above:

- **SFX:** `assets/sounds/pet_hatch.wav` and `dresser_equip.wav` — vault seeded synthesis
  (seeds 11 / 23) + LUFS mastering, wired through `FeedbackService.petHatch()` /
  `.dresserEquip()` at the species-adoption and dresser-equip call sites.
- **Dresser atlas:** `assets/game/sprites/dresser_cosmetics_v1.png` — 16 silhouette cells from
  `media/game-art/dresser_cosmetic_atlas_generator.py`; `DresserCosmeticAtlasConfig` pins the
  1024² / 4×4 / 256 px / frame-0 contract. It is an **optional raster art source**; the live
  dresser keeps its code-painted vector icons.
- **BGM:** `assets/sounds/ambient_calm.wav` — TCS offline stem worker (10 s, Am/72 BPM),
  vault-mastered to −20 LUFS, click-free matched fades. `AmbientAudioService` starts it only on
  an explicit Settings toggle; no autoplay, no persistence-on-launch, no network path.

`tools/generate_rfa_assets.py` rebuilds the audio; the sprite generator is standalone. Tests pin
the cue→asset map, the WAV/PNG contracts and the 16 real catalog ids.

## 8 · What was deliberately NOT changed

- No gate, invariant, rule or signing configuration was weakened or "upgraded". Those are
  load-bearing user decisions; a checker that cannot fail is worse than none.
- No `pubspec.yaml` change was needed — all outputs land in already-declared asset folders.
- The dresser's vector icons and the "no emoji" invariant remain canonical; the new atlas does
  not replace them.
