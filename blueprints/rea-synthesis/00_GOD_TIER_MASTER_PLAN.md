# Recovery for All — REA Synthesis God-Tier Master Plan (`rea-synthesis`)

> **Operating Mandate ("Progress, Not Perfection"):** Build strictly what is planned in each Phase blueprint (`PHASE_01` through `PHASE_06`). Ship clean vertical slices. No speculative scope creep, no cloud writes without authorization, no Drift schema bumps, and **zero** mid-plan shell invocations.

---

## 1. Executive Summary & Clean-Room IP Charter

Seven reverse-engineered game archives (`D:\rea\*`) were audited against **Recovery for All**'s existing `main` codebase (Drift **v16**, Flutter **3.47.7** / Dart **3.13**, Riverpod single-owner `dashboardDataProvider`, 14 architecture invariants, color gate, trauma-informed non-punitive recovery philosophy).

### Non-Negotiable Clean-Room & Safety Boundaries
1. **Zero IP Contamination:** Never copy copyrighted artwork, sprites, shaders, music, SFX, character names, story prose, or proprietary code from any audited archive. Extract **only** clean-room architecture: JSON data schemas, anti-repeat probability math, deterministic state machines, turn-step game-feel algorithms, UX modifier breakdowns, and mobile hardware lessons.
2. **Trauma-Informed, Non-Punitive Framing:** No "Game Over", no streak wipes, no shame language, no paywalls, no daily message caps, and no gambling RNG.
3. **Offline-First & Zero Schema Churn:** Stay strictly on **Drift v16**. Sensitive clinical text (e.g., high-risk situation playbooks) uses existing `EncryptedWorksheetService` (`EncryptedWorksheets` table with AES-256-GCM via `JournalCryptoService`). Non-sensitive game/scenario metadata uses `SharedPreferences` and bundled read-only `assets/game/*.json`.
4. **Canonical Contract Preservation:** `RecoveryActionType` stays frozen at its 10 wire values (`checkIn`, `journal`, `gratitude`, `grounding`, `meetingSelfReport`, `meetingPeerAttestation`, `walkVerified`, `questCompleted`, `battleCompleted`, `supportIntention`). New features differentiate via `RedactedActionMeta(intentId: ...)`.

---

## 2. Forensic Usefulness Scorecard Across All 7 `D:\rea\*` Archives

| Rank | Archive (`D:\rea\*`) | Verdict & Score | Key Observed Technical Evidence | Clean-Room Patterns Adopted in This Master Plan | Anti-Patterns Explicitly Rejected |
|---|---|---|---|---|---|
| **1** | `ai race [1.4.1]` | **9.8 / 10 (Tier S)** — Primary Flutter & JSON Schema Goldmine | Production Flutter 3.x/Impeller APK (`com.andreneubert.airace`, `libapp.so` 16.1 MB, `libflutter.so` 11.5 MB). Uses Skia/Impeller procedural vector UI with near-zero bitmap bloat and **210 data-driven JSON tables** (`tagesszenario.json`, `ereignisse.json`, `minispiele.json` `FangfragenSpielState`, `balance.json`, `gespraeche.json`). | **Phase 2:** Externalized `assets/game/recovery_scenarios.json` (`balance` + `dailyModifiers` + 2-choice `dilemmas` with delayed follow-up reflections + CBT **Trap / Cognitive Distortion** mini-game) + `pow(repeatWeight, count) * lastWeight` anti-repeat deck weighting. | Google Play Billing (`InAppPurchaseStore`), Firebase Analytics, external leaderboards (`games_services`). |
| **2** | `everweave [0.11.5]` | **9.4 / 10 (Tier S)** — Interactive Narrative, Roll-Plate UX & Audio Pool | Hermes bytecode (`51,704` functions): `processorState` typed cards (**RP-01** already seeded in RFA), `AudioService` 3-slot overlapping SFX pool (`_getPool` / `playSfxOverlapping`), `normalizeRollParams` + `Advantage` modifier plates, `Small/Great Runes` rest recharge. | **Phase 1 & Phase 5:** 3-slot round-robin `AudioPlayer` pool in `FeedbackService`; wiring unused `urgeSurfing`/`trialRoll` coach prompt kinds; deterministic **Resilience Checks** where real recovery habits grant visible **Modifiers & Advantage** + **Sanctuary Rest** rune recharge. | `maxMessages: 30` credit metering, paid dice skins, unencrypted cloud notes, `allowFontScaling: false`. |
| **3** | `space-grunts` (`1.7.2`) | **9.1 / 10 (Tier S)** — Turn-Step Grid & Low-End Game Feel | LibGDX Java (`47` clean `com.orangepixel.*` classes, `0` stub methods): xorshift seed table (**RP-02** in RFA), `setSplitSecond` hitstop + preallocated FX pool (**RP-03** in RFA), discrete `TileMap` turn loop (`1->3->4->5->1`), radial FOV lighting, tactical pickups. | **Phase 6:** **Lantern Walk** (`7x7` BFS-guaranteed solvable mindful grid expedition, radial lantern visibility, Grounding Anchors & Breath Wells, non-punitive mist retreat, accessible D-pad + `FxPool` popups). | `System.currentTimeMillis()` unseeded fallback, Play Games achievements, violent combat framing. |
| **4** | `tom clancy's rainbow six` (`1998`) | **8.7 / 10 (Tier A)** — Tactical Pre-Planning & Contingency GO-Codes | Red Storm ISO (`6,429` files): `51` `.brf` mission briefings, `53` `.pln` pre-committed waypoint & `GO_CODE` triggers, `Constants.txt` (`394` externalized constants across 13 categories). | **Phase 3:** **60-Second Tactical Event Playbook** (`Situation Briefing` -> `Pocket Kit` -> `GO-ALPHA` Early Signal -> `GO-BRAVO` Refusal Script -> `GO-CHARLIE` Immediate Extraction & 1-tap SOS/Sponsor), AES-256-GCM encrypted in SQLCipher. | Legacy Win95 PE/DirectPlay multiplayer, tactical lethality framing. |
| **5** | `metroid prime` (`2002`) | **8.5 / 10 (Tier A)** — Visor Scan Codex & Externalized Tweaks | 18 Retro `PAK` archives (`66,860` zlib resources): `1,442` `SCAN` visor targets + `2,034` `STRG` Logbook lore entries + `Tweaks.Pak` (`15` named `CTWK` tuning parameter banks). | **Phase 4:** **Mindful Scan (`0` Focus)** inside `Trials of the Path` + offline **Recovery Codex** (`12` neuroscience/CBT entries in `assets/game/recovery_codex.json`) + `15%` insight defense mitigation against scanned hurdles. | GameCube PPC binaries, 613 MB binary resource blobs. |
| **6** | `FinalFantasy7 [1.1.1]` | **6.8 / 10 (Tier B)** — Limit Break Comeback Mechanic (Wrapper Rejected) | Android native/Java APK wrapper (`libff7.so` + OBB asset downloader) with unencrypted Drive saves and hardcoded device-model hacks. | **Phase 4:** **Clarity Surge Gauge (`0..100`)** in `BattleState`/`BattleRules` (withstanding urge pressure charges a `0`-Focus **Clarity Breakthrough** heal+shield+strike) + **Linked Skill Pair Synergies** in `_activeLoadoutIds`. | Unencrypted cloud saves, device-model whitelists, OBB downloaders. |
| **7** | `doom` (`Freedoom` v19/v20) | **5.2 / 10 (Tier B)** — Layered Content Overrides & Fail-Closed Lesson | GZDoom SDL2/GLES port: `gzdoom.pk3` `filter/` content override directories and JNI `UnsatisfiedLinkError` swallowing anti-pattern (`v19 -> v20`). | **Phase 5:** **Pathway Phrasing Overlays** (`12_step`, `smart`, `harm_reduction`, `wellbriety`, `general`) in Story Vignettes + strict fail-closed native error handling reinforcement. | Swallowing `UnsatisfiedLinkError` or missing native libraries. |

---

## 3. Existing RFA Baseline (DO NOT Re-Implement or Break)

The following files are **already implemented on `main`** and verified prior to this plan:
- `lib/features/coach/domain/coach_prompt_state.dart` & `lib/widgets/coach_prompt_card.dart` (**RP-01** baseline — Phase 1 completes unused `urgeSurfing` / `trialRoll` kinds).
- `lib/features/game/domain/daily_seed.dart` (**RP-02** deterministic salt/seed — reused directly by Phases 2, 5, and 6).
- `lib/features/game/domain/hitstop_controller.dart` & `lib/features/game/domain/fx_pool.dart` (**RP-03** game-feel primitives — reused directly by Phase 6).
- `lib/features/game/domain/{battle_state,battle_action,battle_rules}.dart`, `lib/features/game/data/battle_catalog.dart`, `lib/features/game/application/battle_session_service.dart`, `lib/screens/pet_trials_screen.dart` — **Trials of the Path** engine (Phase 4 upgrades this carefully while keeping every existing enum index and test backward-compatible).
- `lib/services/encrypted_worksheet_service.dart` — **SQLCipher `EncryptedWorksheets`** AES-256-GCM layer (Phase 3 extends this with `tactical_playbooks_v1`).
- `lib/features/progression/application/recovery_action_coordinator.dart` & `lib/features/progression/application/metaprogression_service.dart` — Unified reward & XP/Sparks ledger.

---

## 4. Six-Phase Architecture & Dependency Graph

```mermaid
flowchart LR
  P1["Phase 1: 3-Slot SFX Pool & CoachPromptState Completion"] --> P2["Phase 2: AI Race Daily Scenarios & CBT Trap Reframe"]
  P1 --> P3["Phase 3: Rainbow Six 60s Tactical Event Playbook (Encrypted)"]
  P2 --> P4["Phase 4: Metroid Scan Codex & FF7 Clarity Surge + Linked Pairs"]
  P3 --> P5["Phase 5: Everweave Resilience Checks, Rest Runes & Pathway Overlays"]
  P4 --> P5
  P4 --> P6["Phase 6: Space Grunts 7x7 Lantern Walk Mindful Grid Expedition"]
  P5 --> P6
```

### Phase Index
1. [PHASE_01_AUDIO_POOL_AND_COACH_STATE_COMPLETION.md](file:///c:/Recovery%20for%20All/blueprints/rea-synthesis/PHASE_01_AUDIO_POOL_AND_COACH_STATE_COMPLETION.md)
2. [PHASE_02_AI_RACE_DAILY_SCENARIOS_AND_CBT_TRAPS.md](file:///c:/Recovery%20for%20All/blueprints/rea-synthesis/PHASE_02_AI_RACE_DAILY_SCENARIOS_AND_CBT_TRAPS.md)
3. [PHASE_03_R6_TACTICAL_EVENT_PLAYBOOK.md](file:///c:/Recovery%20for%20All/blueprints/rea-synthesis/PHASE_03_R6_TACTICAL_EVENT_PLAYBOOK.md)
4. [PHASE_04_METROID_SCAN_CODEX_AND_FF7_CLARITY_SURGE.md](file:///c:/Recovery%20for%20All/blueprints/rea-synthesis/PHASE_04_METROID_SCAN_CODEX_AND_FF7_CLARITY_SURGE.md)
5. [PHASE_05_EVERWEAVE_RESILIENCE_CHECKS_AND_SANCTUARY_REST.md](file:///c:/Recovery%20for%20All/blueprints/rea-synthesis/PHASE_05_EVERWEAVE_RESILIENCE_CHECKS_AND_SANCTUARY_REST.md)
6. [PHASE_06_SPACE_GRUNTS_LANTERN_WALK_EXPEDITION.md](file:///c:/Recovery%20for%20All/blueprints/rea-synthesis/PHASE_06_SPACE_GRUNTS_LANTERN_WALK_EXPEDITION.md)
7. [HY4_FLASH_STARTER_PROMPT.md](file:///c:/Recovery%20for%20All/blueprints/rea-synthesis/HY4_FLASH_STARTER_PROMPT.md)

---

## 5. Non-Negotiable Architecture Gates for `Hy4 Flash Free`

Every line of code generated from Phases 1–6 is automatically checked by `tools/verify_no_hardcoded_colors.py` and `tools/verify_invariants.py`. Violating ANY rule below will fail the end-of-plan gate batch:

| Rule / Invariant | Hard Requirement |
|---|---|
| **GHC-001 Genesis Header** | Every `.dart` file starts with the repo-relative path comment + exact 3-line Genesis header. |
| **No Raw Hex Colors** | Zero `Color(0x...)` outside allowlisted token/avatar files (`verify_no_hardcoded_colors.py`). Pass `ColorScheme` into every new `CustomPainter`. |
| **No Mode-Pinned Black/White (Inv 9)** | Never write `Colors.white` or `Colors.black` near `Theme.of(context).colorScheme` panels, buttons, or borders. Use `scheme.onPrimary`, `scheme.onSurface`, `scheme.surfaceContainer`, etc. |
| **Single Motion Policy (Inv 6)** | Never reference `disableAnimations` outside `lib/core/motion/app_motion.dart` (even in comments!). Always use `AppMotion.reduceMotionOf(context)` and `HardwareTierService.isLowEnd`. |
| **Braced String Interpolation (Inv 7)** | Always use `${obj.prop}` or `${obj.fn()}` — never bare `$obj.prop` followed by `.` or `(`. |
| **Single Pet Owner (Inv 8)** | All screens needing pet stats extend `ConsumerStatefulWidget` and expose `RecoveryPet? get _pet => ref.watch(dashboardDataProvider).pet;`. Never declare `RecoveryPet? _pet;` or call `ensureHatched()`. |
| **Vector Art Only (Inv 12)** | Zero emoji icons, `.emoji`, `displayEmoji`, or `presetEmojis`. Use `Icons.*` and `CustomPainter`. |
| **SharedPreferences Keys (Inv 3)** | Never rename existing `dashboard_*`, `theme_*`, `meeting_search_radius_*`, `last_known_location_*` keys. Use clear non-colliding keys (`scenario_history_v1`, `codex_scanned_v1`, `resilience_runes_v1`). |
| **Shell Discipline (`AGENTS.md`)** | Zero shell commands during file authoring. Read/write/edit all phases first, then run **one** end-of-plan gate batch at the very end. |
