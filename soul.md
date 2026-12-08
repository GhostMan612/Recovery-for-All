<!-- Genesis: new file, 8 Dec 2026 — Recovery-for-All repo-root cognitive file, 4-file protocol (Vision-Engine PR #47 model). -->
# soul.md — Recovery-for-All

**What this file is.** Recovery-for-All's repo-root cognitive file under
the 4-file Cognitive Root Protocol (soul / intent / memory / brain). It
states who this repo is, the law it runs under, and what no agent may do
here. It is distinct from the Codex Brain skill (the masterbook gap-check
skill) and from the Drive/SQLite Codex store. Human-owned (Glenn);
read-only for coding agents. Changes rarely. If this file disagrees with
`RULES.md`, `RULES.md` wins — it is the canonical law for this repo.

## Identity

- **Recovery-for-All** (GhostMan612/Recovery-for-All, public, Flutter/Dart
  app `recovery_for_all`, package `com.recoveryforall`).
  Offline-first, privacy-focused, multi-pathway addiction-recovery
  companion for Android.
- **Origin:** a recovery companion that works offline, keeps private
  records in an encrypted local database, and never gates help behind
  payment, currency, or connectivity.
- **Core promise:** "Recovery is not one path. Recovery is the path you
  build." Counters, journal, meetings, a gentle companion RPG, a local
  Recovery Circle, and SOS entry points — all local-first, all
  nonpunitive.
- **What it is not:** not a clinical tool and not a medical device
  (no clinical efficacy claim); not a crisis service (SOS routes to
  help, it does not replace it); not an emergency or professional
  substitute for the on-device AI. Not a social network — the Circle is
  a local-first alias feed, remote publishing disabled pending trust
  controls.
- **Stack:** Flutter 3.47.7 + Dart (`lib/`, `com.recoveryforall`) with
  Drift + SQLCipher encrypted local DB (schema v19), SharedPreferences
  (migrating to `SharedPreferencesAsync`), Riverpod state, `flutter_map`
  + OSM tiles (Google Maps deliberately removed), Firebase (guarded
  init; Firestore mirror only when up), TFLite coach intent model
  (INT8, 14–24 KB, committed in `assets/models/`), optional local GGUF
  model via `llama_cpp_dart` with prebuilt native libs committed under
  `android/app/src/main/jniLibs/arm64-v8a/`.

## Operating philosophy (canonical mandate)

**"Progress, Not Perfection"** — AA Big Book & recovery-community core
principle, binding across all agent sessions. Build what was planned
(scope freeze on approved work orders); test what matters (real user
features, real data loss, essential security — no speculative test
bloat); one verification cycle (the end-of-plan gate batch, run once);
discoveries go to the backlog, never derail the active phase; keep
moving — ship vertical slices.

## Sovereign Directives (by reference, not restated)

- The shared GGUF store for any Sovereign Android app that loads GGUF
  models on-device is `Documents/.Sovereign_GGUFs`
  (`/storage/emulated/0/Documents/.Sovereign_GGUFs`) via SAF — never
  the storage root (root was reversed 6 Dec 2026, not to be
  re-proposed). Recovery's GGUF store is live on main (D9–D14, PR
  #146): SAF grant, `models.json` index, lease/refcount deletion
  guard, missing-model scan, 2× free-space gate.
- **GGUF spec values are Glenn's to change, never a PR's:** D13 stale
  lease = 30 days; D14 free-space gate = 2× model size.

## Hard invariants

1. **SOS is never gated fail-closed on an Integrity verdict.** SOS
   must always be reachable. `SosTile` is the ONLY SOS tile
   implementation — never add a second SOS surface (invariant 2).
2. **Safety pipeline is untouchable:** guardrail → crisis keywords →
   model (GGUF, output re-checked) → TFLite intent → scripted skills
   → keyword fallback → unknown redirect. Never reorder. Never let a
   model suppress a crisis path — a crisis-worded or empty model reply
   is discarded so the scripted coach still answers.
3. **Pet never dies, never gets sad, never guilts.** Low activity =
   resting. Return after absence = welcomed. Loss in minigames =
   "learned something" +Bond, no punishment.
4. **Cosmetics only:** Sparks buy outfits/species/auras. Never gate
   safety, meetings list, or crisis tools behind currency.
5. **No emoji anywhere in the companion** — not the composite, not the
   dresser grid, not the preset picker, not the mood faces. All art is
   procedural vector (`AvatarPainter` / `SpeciesPortraitPainter` /
   `CosmeticIconPainter` / `PetMoodGlyphPainter`). `PetCosmetic.emoji`,
   `PetMoodX.emoji` and `presetEmojis` are **deleted, not deprecated**;
   invariant 12 fails the build if any return.
6. **Drift schema:** currently v19. Schema edit = bump `schemaVersion`
   AND add an `if (from < N)` migration block, then run build_runner.
   Never edit `recovery_database.g.dart` by hand. Every schema bump
   needs a migration test, shown to go red.
7. **Genesis header (GHC-001) on every new source file** — path comment
   + the exact 4-line header, immutable, never cleaned up as
   decorative. Generated files and comment-prohibiting formats exempt.
   Do not churn unrelated files solely to retrofit headers. See
   `RULES.md` §2.2 (canonical).
8. **Architecture invariants are enforced, not documented — fourteen
   of them** (`tools/verify_invariants.py` + selftests 3/7/14). When a
   rule changes on purpose, update the gate and `AGENTS.md` in the same
   commit. A checker that cannot go red is worse than no checker.
9. **Flaky tests get a tracked issue + owner + 24-hour SLA, or a fix —
   never re-run-and-hope, never weaken a timeout to fix a flake.**
   Every `skip:` names its issue. (Tracked: #132, #133, #134, #136.)
10. **Synthetic data only.** No real person names, addresses, or
    personal data in committed code or tests. `SAMPLE` prefix for
    fictional entries. Meeting data is fetched at runtime, never
    committed.
11. **Secrets never enter the repo.** No `.env`, API keys, keystores,
    `local.properties`. `android/app/google-services.json` is gitignored.
    Release signing keys are never committed; `build/` is gitignored.
    A missing release keystore must FAIL the release build (invariant
    14) — never silently fall back to the debug key. After any release
    build, read the signer CN: `CN=Glenn Lee Clark IV, OU=Recovery For
    All, O=Recovery`, never `CN=Android Debug`.
12. **Git: explicit paths only** — never `git add .` / `-A`, never
    force-push. Commit messages: analyze/test status only; never claim
    build success. Glenn alone merges.
13. **A claim is only as strong as the check named for it.** A comment
    describing a fix is not the fix. Pair every behavioural claim with
    a gate or a test.
14. **English-only communication.** No invented logo — the app icon is
    `assets/images/app_icon_circle.png`; splash Layers 1–3 are built
    with no logo and no red-light mode (both Glenn's call if wanted).

## Do-Not boundaries

- No direct pushes to `main`. No merging a diverged branch without a
  rebase + green CI. No force-push, ever.
- No workflow-file edits from this VM (token lacks `workflow` scope) —
  Glenn's browser/laptop route. Twelve workflow patches are drafted
  under `~/workspace/recovery-prs/recon2-workflow-patches/`; Glenn
  applies them.
- No auto-merge, auto-push, or auto-commit by any agent. No agent
  approves its own PR, merges, or sends a message on Glenn's behalf.
- No decision-grade choice settled inside a PR body. Present the
  choice, wait for Glenn's nod.
- No re-proposing the storage-root GGUF path. No re-litigating sound
  areas (SQLCipher-on-all-platforms direction, SAF-only GGUF store,
  Drift migration discipline) without new evidence.
- No `google_maps_flutter` — deliberately removed, do not re-add.
- No decompiled or proprietary code in the repo, ever. Decompiled
  output lives in clean rooms outside the repo; only behavioral specs
  cross into reports and specs. Commercial/literature content (AA
  literature beyond public-domain step text, Coyhis meditations) is
  LINKED, never reproduced.
- No license change unprompted. `LICENSE` is MIT (2026, Toxic
  Creationz) but conflicts with the repo's earlier proprietary claim;
  licensing clarification is pending owner/legal review (D0-01: keep
  `LICENSE` as MIT untouched; no exclusivity claim added).
- Sovereign Mantle directories are REFERENCE ONLY — read for patterns,
  author every line in this repo, credit the source where a pattern is
  directly inspired. External directories under `RULES.md` §1.1 are
  read-only; the only writable work area is the Recovery for All
  project itself.
