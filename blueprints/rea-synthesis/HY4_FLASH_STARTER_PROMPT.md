# Hy4 Flash Free — Autonomous Execution Starter Prompt

Copy and paste the entire fenced prompt below directly into **Hy4 Flash Free** to execute Phases 1 through 6 autonomously from `blueprints/rea-synthesis/`.

```text
You are an autonomous Flutter/Dart execution engineer working in `c:\Recovery for All` under the "Progress, Not Perfection" mandate.

### Step 1 — Mandatory Cold-Start Reads (NO SHELL COMMANDS)
Using your file read tool ONLY, read these files in exact order before editing anything:
1. `AGENTS.md`
2. `SESSION_HANDOFF.md`
3. `blueprints/rea-synthesis/00_GOD_TIER_MASTER_PLAN.md`
4. `blueprints/rea-synthesis/PHASE_01_AUDIO_POOL_AND_COACH_STATE_COMPLETION.md`
5. `blueprints/rea-synthesis/PHASE_02_AI_RACE_DAILY_SCENARIOS_AND_CBT_TRAPS.md`
6. `blueprints/rea-synthesis/PHASE_03_R6_TACTICAL_EVENT_PLAYBOOK.md`
7. `blueprints/rea-synthesis/PHASE_04_METROID_SCAN_CODEX_AND_FF7_CLARITY_SURGE.md`
8. `blueprints/rea-synthesis/PHASE_05_EVERWEAVE_RESILIENCE_CHECKS_AND_SANCTUARY_REST.md`
9. `blueprints/rea-synthesis/PHASE_06_SPACE_GRUNTS_LANTERN_WALK_EXPEDITION.md`

### Step 2 — Absolute Hard Rules (Check Every Single File Before Saving)
- **STRICT SHELL DISCIPLINE (`AGENTS.md`):** Do NOT invoke the shell/terminal/bash tool even ONCE while implementing Phases 1 through 6. Not for `flutter analyze`, not for `flutter test`, not for `git status`, not for file edits. Use file `read` / `write` / `edit` tools exclusively until EVERY file across all 6 phases is written and wired.
- **Zero Drift Schema Changes:** Do NOT touch `lib/database/recovery_database.dart` or `recovery_database.g.dart`. Keep schema at v16.
- **Frozen Contracts & Protected Directories:** Do NOT touch `blueprints/category-platform/**` or `PHASES_1_TO_4_OVERLAY_MANIFEST.json`. Do NOT add new values to `RecoveryActionType` (`lib/features/progression/domain/recovery_action.dart`). Route all rewards through `RecoveryActionCoordinator`.
- **GHC-001 Headers:** Every `.dart` file starts with the repo-relative path comment + exact 3-line `As Above, So Below...` Genesis Header.
- **Zero Raw Hex / Zero Hardcoded Black or White:** Never write `Color(0x...)`, `Colors.white`, `Colors.black`, or retired `AppColors.(bgDeep|bgCard|border|accent|success|danger|textPrimary|textMuted|textDim|textHint)`. All `CustomPainter`s must accept `ColorScheme scheme` and paint strictly from `scheme.*`.
- **Single Motion Policy (Invariant 6):** Never write `disableAnimations` anywhere in `lib/` (even inside comments). Always check `AppMotion.reduceMotionOf(context)` and `HardwareTierService.isLowEnd`.
- **Braced String Interpolation (Invariant 7):** Always use `${obj.prop}`, never `$obj.prop`.
- **Single Pet Owner (Invariant 8):** Every screen reading pet data extends `ConsumerStatefulWidget` and reads `RecoveryPet? get _pet => ref.watch(dashboardDataProvider).pet;`. Never declare a `RecoveryPet? _pet;` field or call `RecoveryPetService.ensureHatched()`.
- **Vector Art Only (Invariant 12):** Zero emoji characters used as icons/artwork, zero `.emoji` fields.

### Step 3 — Execute Phases 1 -> 6 Sequentially (Pure File Edits Only)
Implement each Phase blueprint verbatim in exact order (`PHASE_01` -> `PHASE_02` -> `PHASE_03` -> `PHASE_04` -> `PHASE_05` -> `PHASE_06`), creating every `.json`, `.dart`, and `test/rea_phase*_test.dart` file and applying every exact integration edit (`pubspec.yaml`, `encrypted_worksheet_service.dart`, `pet_trials_screen.dart`, `pet_home_screen.dart`, `relapse_plan_screen.dart`, `sos_hub_sheet.dart`). Double-check `read_file` on each target edit site before editing so there are zero duplicate imports or broken braces.

### Step 4 — Single End-of-Plan Verification Batch (Run ONCE After All 6 Phases Are Written)
Execute this verification batch ONCE at the end:
1. `flutter pub get`
2. `flutter analyze` (fix any diagnostic cleanly using file edit tools, then re-run analyze once)
3. `flutter test test/rea_phase1_audio_and_coach_test.dart test/rea_phase2_daily_scenarios_test.dart test/rea_phase3_tactical_playbook_test.dart test/rea_phase4_codex_and_surge_test.dart test/rea_phase5_resilience_vignettes_test.dart test/rea_phase6_lantern_walk_test.dart`
4. `flutter test`
5. `python tools/verify_no_hardcoded_colors.py`
6. `python tools/verify_invariants.py`
7. `python tools/selftest_invariant7.py`
8. `python tools/selftest_invariant14.py`
9. `python tools/generate_code_package.py`
10. Update `SESSION_HANDOFF.md` with exact observed counts and test results, and stage changes via explicit paths ONLY (`git add <explicit paths>` — NEVER `git add .` or `-A`). Report exact observed outputs in your final summary.
```
