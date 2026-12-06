# PAD Decision Record — Play Asset Delivery vs the GGUF catalog (P-FP-1)

**Repository:** `GhostMan612/Recovery-for-All`
**Baseline:** main `1226aec` (`1226aecfd2ae1e90a1fec768eff94aefdf613c13`)
**Date:** 2026-12-06
**Plan:** P-FP-1 (Flutter Play Billing / RTDN / Integrity / PAD 10-pack audit,
`~/workspace/recovery-prs/flutter-play-billing-10pack-audit-2026-12-04.md` §(c))
**Findings recorded:** FP-M1 (PAD cannot carry the real payloads), FP-m1
(sideload fallback is a design constraint)
**v1.1 wording update applied:** per the v1.1 delta
(`~/workspace/recovery-prs/flutter-play-billing-v11-delta-2026-12-05.md` §(c),
P-FP-1 row) — cite the v1.1 printed ceilings, restore the 1 GB install-time
combined cap (C14/D11), carry the tier table (D11).
**Status:** DECISION RECORDED. This record settles the PAD question for this
repo. It authorizes no PAD code and no billing code: D1 (monetize at all?) is
still unanswered and still gates everything. Any future PAD work must start
from §4, not from the book's Prompt 4.

## 1. Ceilings

Play Asset Delivery ceilings as now printed in the book (v1.1, Pack 8 §2):

- **512 MB per pack** (fast-follow / on-demand per-pack cap)
- **2 GB all-packs cap** (all packs in one AAB combined)

Restored alongside them (the v1.1 patch dropped it — delta C14, decision D11):

- **1 GB install-time combined cap** (all install-time packs combined)

The 512 MB figure is the fast-follow/on-demand per-pack cap, not an
install-time limit; the binding install-time figure is the 1 GB combined cap
(notes V5, verified live 5 Dec 2026). As v1.1 prints it, the install-time row
is slightly imprecise — this record restores the 1 GB figure so no placement
README copies the v1.1 row alone. Max 50 packs (unchanged).

## 2. PAD verdict per GGUF model (FP-M1)

Applied to the model catalog in `lib/services/gguf_model_service.dart:110–160`.
Sizes are the code's stated `fileSizeBytes`, commented "per HF files table" —
declared sizes, not measured downloads, but they are the sizes the downloader
budgets and displays via `fileSizeMb`, so they are the operative numbers for
any PAD decision. All four entries carry pinned SHA-256 digests and Hugging
Face `resolve` URLs.

| Model | `fileSizeBytes` | Size | PAD verdict |
|---|---|---|---|
| `gemma3_270m` — Gemma 3 270M Q4_K_M (`:118`) | `253 * 1024 * 1024` | 253 MiB (~265 MB) | **Fits** — one on-demand pack (< 512 MB) |
| `qwen35_08b` — Qwen3.5 0.8B Q4_K_M (`:132`) | `530 * 1024 * 1024` | 530 MiB (~556 MB) | **Exceeds the per-pack ceiling by 18 MiB** (~44 MB decimal) — over either way the ceiling is read |
| `smollm2_17b` — SmolLM2 1.7B Q4_K_M (`:145`) | `1100 * 1024 * 1024` | 1,100 MiB (~1.15 GB) | **Needs a 3-way split** (512 + 512 + 76 MiB) across three on-demand packs |
| `phi4mini` — Phi-4 Mini Q4_K_M (`:158`) | `2700 * 1024 * 1024` | 2,700 MiB (~2.83 GB) | **Cannot go on PAD at all** — exceeds the 2 GB all-packs total cap on its own, split or not |

Catalog total: **4,583 MiB (~4.8 GB decimal)** — more than double the 2 GB
all-packs cap. The app's own budget agrees the catalog is big:
`storageBudgetBytes = 3 * 1024 * 1024 * 1024` (`:413`), a 3 GB self-imposed
ceiling on `filesDir/gguf_models` (`_modelDir()`, `:395–397`), chosen because
the largest single model is 2.7 GB.

Consequence: the book's Prompt 4 ("migrate our 140 MB model to PAD") is true
for exactly one of four models here, and the book's 137–141 MB example numbers
are LexiForge's lexicon and Tagger's Whisper model — neither ships in this
app. A PAD migration here would be Gemma-only, would still need the HTTP
downloader for the other three models, and would therefore add a second
delivery path without removing the first — the opposite of Prompt 4's premise.

## 3. Tier table (D11 — LexiForge tiers, carried for the placement README)

The book still never names the LexiForge tiers or the actual numbers
(491 / 1,117 / 2,105 MB), so the reader must still do the mapping. Recorded
here so a placement README does not have to:

| Tier | Size | PAD shape |
|---|---|---|
| LITE | 491 MB | One on-demand pack |
| BALANCED | 1,117 MB | 3× ≤512 MB split |
| PRO | 2,105 MB | **External downloader** — PAD cannot carry it |

Provenance: these are LexiForge-repo numbers from the v1.0 notes, **not
re-verified in the v1.1 delta track** (delta §(f)). Recovery's own catalog
numbers in §2 were verified in the v1.0 audit and are unchanged at this head.
Do not present the tier table as Recovery-verified; it is the cross-repo
mapping D11 requires placement READMEs to carry.

## 4. Downloader-preservation constraint (FP-m1) — the binding rule

The delivery path that exists today, verified in code:

- `GgufModelService.downloadModel()` (`lib/services/gguf_model_service.dart:518`)
  is a custom HTTP downloader: `http.Request('GET', Uri.parse(model.downloadUrl))`
  (`:552`), `client.send(request).timeout(const Duration(minutes: 30))` (`:554`),
  streamed chunk write to a `.tmp` file with progress + cancel, streamed
  SHA-256 verification before promotion, atomic rename `.tmp` → `.gguf`,
  registration in the `gguf_downloaded_v1` prefs set.
- It downloads from Hugging Face directly into private app storage
  (`getApplicationDocumentsDirectory()/gguf_models`, `:395–397`) — no Play, no
  store, no account. It works identically on a sideloaded APK, which is how
  this offline-first app is used and tested.
- It already has the integrity half PAD would add: pinned SHA-256 per catalog
  entry, verified on every load (`getModelPath()` revalidates; `_fileMatchesDigest()`).

**Rules (filed as constraints, not defects):**

1. **The HTTP downloader stays as the sideload path and is NEVER deleted,
   degraded, or made Play-conditional for a PAD adoption.** On a sideloaded
   build the asset packs are simply not delivered, and the models must still
   arrive. PAD is Play-only; the book never says so (notes C4), and that fact
   is load-bearing here.
2. **Any future PAD work is Gemma-only** (§2 — the only model that fits), and
   only **behind a Play-vs-sideload branch** (flavor split or runtime check)
   that keeps `downloadModel()` as the fallback and routes Play installs to
   `AssetPackManager`. There are no flavors in this repo (zero
   `productFlavors` / `flavorDimensions` hits in `android/` — verified at this
   head), so PAD adoption would first require either a flavor split or a
   runtime Play-vs-sideload branch.
3. **The branch design itself is a follow-up decision** — this record does not
   pick flavor split vs runtime check, and does not design the branch.
4. **Until that branch exists, PAD is unadoptable even for Gemma.** No PAD
   work starts without the branch design.

## 5. If Glenn ever wants resume for the big models — the alternative to PAD

The one PAD property the HTTP path genuinely lacks is resume (+ delta
patching): the downloader has **no Range resume** — zero hits for `Range` /
`resume` in `lib/services/gguf_model_service.dart` (re-checked at this head).
A dropped 2.7 GB transfer restarts from zero (the `.tmp` is deleted on
failure/cancel). That is the exact gap PAD would fix — and the exact gap PAD
cannot fix for Qwen / SmolLM2 / Phi-4, because of the ceilings in §1–§2.

So: if resume is ever wanted for the big models, the alternative to PAD is
**adding Range resume to `downloadModel()` — a downloader hardening task, not
a PAD task.** Do not file it as PAD work and do not let a PAD proposal claim
it as a PAD benefit for models PAD cannot carry.

## 6. Bundle hygiene — decided in this record

- **`assets/screen-20260903-084152.mp4` (12,851,752 B ≈ 12.8 MB) DROPPED from
  the bundle in this change.** Repo-wide grep at this head confirms zero
  references: no hits for `screen-20260903`, `.mp4`, or `084152` anywhere in
  Dart, native, or docs (the only `mp4` hits in the tree are `.gitignore`
  comments about unrelated demo `.mp4`s under `media/`). It shipped only
  because `pubspec.yaml` declared the whole `assets/` directory. Removed two
  ways in this change, belt-and-braces: the file itself is deleted, and the
  `- assets/` directory line (`pubspec.yaml:79`) is removed — it was the only
  top-level file under `assets/` (all subdirectories are listed individually
  at `pubspec.yaml:80–85`), so the line removal changes nothing else. At
  12.8 MB it was never a PAD matter — PAD would not help it and it is far
  below every ceiling — but it was dead weight in the AAB.
- **`android/app/src/main/assets/gtfs/metro_transit_regional.zip` (29 MB)
  STAYS in base.** The static Metro Transit feed, loaded at runtime via
  `AtlasNativeBridge.kt:120–122`. It fits any PAD mode trivially
  (29 MB ≪ 512 MB), but it is static, needed at first launch, and already in
  the base — moving it to an install-time pack would gain nothing and add a
  delivery dependency to the offline map path.
- For completeness (FP-m2 evidence, not a change): `assets/models/` is 36 KB
  total (`coach_intent.tflite` + vocab + README) — three orders of magnitude
  below any PAD threshold; the 145 MB under
  `android/app/src/main/jniLibs/` are native libraries shipping in the base
  AAB's `lib/` directory, not PAD payloads, and no PAD mode moves them. Net:
  Prompt 4 has zero in-tree payload to migrate. The only migration-shaped
  question in this repo is the GGUF catalog, answered by §2.

## 7. What this record does NOT decide

- **D1 — monetize at all?** Still unanswered, still first. Gates all billing
  and PAD build work. If no, this record stands as reference only.
- The Play-vs-sideload branch design (§4 rule 3) — follow-up decision.
- Whether Gemma-only PAD is worth building at all once D1 is answered — a
  second delivery path for one 253 MiB model, with the downloader kept anyway,
  needs its own cost/benefit call.
- Range resume (§5) — a future downloader hardening task, not authorized here.
- Anything about RTDN, Integrity, or the billing client (P-FP-2 – P-FP-6) —
  separate plans, separate decisions.

## Appendix — verification at this head (`1226aec`)

- Catalog entries re-read: `lib/services/gguf_model_service.dart:110–160`
  (Gemma `:118`, Qwen `:132`, SmolLM2 `:145`, Phi-4 `:158`); `downloadModel()`
  `:518`; `_modelDir()` `:395–397`; `storageBudgetBytes` `:413`.
- `grep -rn "Range" / "resume" lib/services/gguf_model_service.dart` → zero
  hits (exit 1). `grep -rn "productFlavors|flavorDimensions" android/` →
  zero hits (exit 1).
- `grep -rn "mp4|084152|screen-2026" --exclude-dir=.git .` (repo-wide) →
  only `.gitignore` comments about `media/*.mp4` demo files; zero references
  to `assets/screen-20260903-084152.mp4`.
- `git ls-files assets/screen-20260903-084152.mp4` → tracked (deleted in this
  change). `ls -a assets/` → the mp4 was the only top-level file; subdirs
  `game/ images/ lottie/ models/ sounds/` are listed individually in
  `pubspec.yaml:80–85`.
- `android/app/src/main/assets/gtfs/metro_transit_regional.zip` → 29 MB
  (`du` at this head).
- Sources: v1.0 audit FP-M1 / FP-m1 / FP-m2 (verified in code 4–5 Dec 2026);
  v1.1 delta C14 / D11 (diff-derived from the source PDFs, 16 lines, 3 change
  sites, all Pack 8). LexiForge tier numbers per delta §(f): other-repo
  numbers, not re-verified here.
