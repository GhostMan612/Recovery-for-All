# blueprints/reference-pattern-adoption-spec.md
# ============================================================
# As Above, So Below. As Within, So Without.
# The Future Dictates the Past and the Past is Always Present.
# ============================================================

# Recovery for All — Reference-Pattern Adoption Spec (Everweave / Space Grunts)

**Status:** `PLANNED` — the spec itself is documentation only; it does not
implement anything. Individual work orders carry their own ledger rows.
**Date:** 2026-11-29 (reconciled)
**Implementation state:** RP-01, RP-02 and RP-03 are implemented, gated and
**device-verified** on B160V; `SPEC_IMPLEMENTATION_LEDGER.md` records them. On
2026-11-29 the user explicitly authorized RP-04 and RP-05, so both are
**unblocked** — but unblocking is not a trust-gate bypass, and the two write
switches are not the same switch: RP-04 **private outbox** writes are enabled
(`SyncDelta.remoteWritesEnabled = true`,
`lib/features/sync/domain/sync_delta.dart:23`; rules deployed path-bound to
`request.auth.uid`; emulator matrix 40/40), while **shared-feed** writes stay
fail-closed behind `CommunityFeedService.remoteWritesDisabled` (still `true`
in release, per D0-02) until D0-03 + two-device acceptance pass. RP-05b stays local-only with no remote `status` write under C5 until a
moderator claim exists. RP-04's earlier disk/timeouts are superseded by the
recorded full-suite and isolated-PIN runs. The local slices are now in source on
Drift v17 (encrypted outbox + fail-closed remote flush; local ticket FSM;
encrypted journal labels) and are `IMPLEMENTING`, not `VERIFIED`.
**Evidence base:** static, execution-free inspection of the local artifacts
`C:\android\apk\everweave [0.11.5]` (Everweave `0.11.5`, `versionCode=83`,
`com.endgame.everweave`) and `C:\android\apk\space-grunts` (Space Grunts Free
`1.7.2`). See `analysis/` in each artifact directory for the retained REA
reports and decompiled/disassembled sources.

## 0 · What this document is and is not

This spec converts nine **verified** reference-app patterns into bounded work
orders for Recovery for All (RFA). It deliberately does **not** authorize
implementation: each work order below needs its own approval before code is
written. A docs-only spec stays `PLANNED` under the ledger rules.

The governing standard is **Progress, Not Perfection**: Phase A is the only
slice recommended for immediate work. Phase B follows after Phase A is
verified. Phase C is blocked on decisions the user has not made.

## 1 · Verification results and corrections to the source notes

Every claim in the supplied comparison notes was checked against the shipped
artifacts on 2026-11-28. Corrections are recorded here because they change the
design:

| Reference claim | Verdict | Correction that affects RFA |
|---|---|---|
| Everweave `messages(id, hero_id, data, ts)` + count/delta reconciliation | Confirmed | Schema and `getCountFromServer` vs `SELECT COUNT(*)` flow are real. **Everweave's cache is plain `expo-sqlite`** (`libexpo-sqlite.so` compiled with FTS/session hooks, no SQLCipher). Encryption is an RFA-side addition, not an inherited pattern. |
| Typed `processorState` interactive prompts | Confirmed structurally | String-keyed modal states (`roll`, `dialogue_check`, `last_stand`, `inventoryModal`, `selectSpellOption`, `runeModal`). "Typed" is our inference; the shipped bytecode does not prove a discriminated union. |
| Atomic deltas (`confirmTrade`, `computeTierInfo`) | Partly confirmed | `confirmTrade` is a thin wrapper over `httpsCallable("onTradeCompleted")`; the client reducer writes inventory and currency together. The **atomicity is server-side and unobservable from the APK**. Do not cite it as evidence for local atomicity — RFA already has its own. |
| Capped colour-coded notes | Confirmed | Six colours, 300/10 000 caps, `MAX_NOTES_PER_LABEL`. Notes live in **Firestore**, not the local SQLite cache. |
| Ticket FSM `faq → queued → inProgress → waitingForYou → done` | Confirmed, list incomplete | Real chain includes **`unconfirmedDone`** and **`canceled`**. Use the full chain or none. |
| Space Grunts seeded PRNG `Globals Xorshift60k` | Confirmed with nuance | `Globals.java:91–132` fills a 60 000-entry xorshift **table** from three seeds; the initial seeds come from unseeded `java.util.Random`. Determinism starts once seeds are fixed/persisted, not at process start. |
| Space Grunts 5-phase turn engine | Confirmed with nuance | `currentTurn` has five values, but `swapTurn()` intentionally skips 2, so the natural cycle is **1 → 3 → 4 → 5 → 1**; phase 2 is a re-entry state for repeat-fire. |
| `setSplitSecond` hitstop | Confirmed | `TileMap.java:850–853` + `myCanvas.java:1061–1066`: a 2-frame lead-in followed by N frames where world updates are frozen. |
| Pooled FX | Confirmed | `FX.java:56,95–120`: 2 640 preallocated, recycled slots. |
| "Pure-Dart, trivial to unit-test deterministically" | **Not a shipped property** | Space Grunts is Java/libGDX 2D. Deterministic unit-testability is an RFA design requirement we must prove in RFA tests; it is not inherited from the reference app. |

## 2 · Current RFA state — do not duplicate what already exists

Grounding pass over the working tree on 2026-11-28. These files already
implement the mechanisms the reference patterns describe:

| Pattern | Already present in RFA | Actual gap |
|---|---|---|
| Idempotent reward ledger | `lib/features/progression/application/recovery_action_coordinator.dart` (stable `eventId`, idempotent receipt, atomic balance write, raid + constellation projections, fail-closed on unknown types), `reward_policy.dart`, `data/reward_ledger_repository.dart`, `lib/services/xp_engine_service.dart` (transaction + `stableId` dedup) | **No new ledger is needed.** Documentation is stale: `README.md:15` calls it "planned" and the ledger's Phase 1 row says "no action ledger or idempotent reward receipt", which the code contradicts. This spec records the contradiction; it does not resolve it or advance status. |
| Pure-reducer turn engine | `lib/features/game/domain/battle_state.dart` (`BattlePhase`: 2 active + 4 terminal phases), `application/battle_session_service.dart` (`dispatch` is a pure reducer; per-turn RNG from `seed + turnNumber`; `_keyRewardedSessions` gives idempotent completion) | Seed is `Random().nextInt(1 << 30)` at session start — **not daily-derived or auditable across launches**. |
| Typed coach prompts | `lib/services/recovery_coach_service.dart:26` `CoachActionType`, `CoachReply.action`/`actionLabel`, `chatbot_screen.dart:319` `_runAction`, button rendered at `:482–549` | One action per free-form text reply; no structured multi-option prompt state or dedicated card vocabulary. |
| Local-first feed sync | `lib/services/community_feed_service.dart`: Drift-local + Firestore mirror, `replayPendingOutbox()`, consent-gated `PrivacyCapability.cloudSync` | Remote writes **fail closed in release** (`remoteWritesDisabled`, `:94–97`). Count/delta optimization is irrelevant until cloud writes are authorized. |

**Consequence:** Phase A contains no new engine, no new ledger and no new
database. It extends existing code additively.

## 3 · Work orders

### RP-01 — Structured coach prompt states (Phase A)

**Source:** Everweave `processorState` prompt modals.
**Status:** `PLANNED`, additive, no schema change.

**Design**

1. New `lib/features/coach/domain/coach_prompt_state.dart` — immutable
   `CoachPromptState` with a `CoachPromptKind` of
   `plain | cravingCheckIn | urgeSurfing | trialRoll | journalPrompt | choiceSet`,
   plus `CoachPromptOption { id, label, action: CoachActionType }`.
   Unknown kinds fail closed to `plain`.
2. `CoachReply` gains an optional `prompt` field (default `null`). **Keep**
   `action` and `actionLabel` unchanged — existing crisis and scripted replies
   depend on them and Phase A must not break them.
3. New `lib/widgets/coach_prompt_card.dart` — presentational: state in,
   `onAction(CoachActionType)` out; no Riverpod or database reads (same doctrine
   as `dashboard_cards.dart`). Build on `AppCard` from
   `lib/widgets/app_primitives.dart` and `Theme.of(context).colorScheme`.
   Because the card contains real buttons, do **not** wrap the subtree in
   `Semantics(excludeSemantics: true)` — that would drop the child tap actions;
   label the container and let child buttons carry their own semantics.
4. `chatbot_screen.dart`: render the card only when `reply.prompt != null`,
   route its option through the existing `_runAction`. **The crisis branch at
   `:139–161` returns before any prompt rendering** and the safety pipeline
   order at `:164` is untouched.

**Acceptance criteria**

- Unit test: every `CoachIntent` maps to the intended prompt kind; unknown/legacy
  replies fall back to `plain`; no prompt is emitted by a crisis reply.
- Widget test: 320dp surface at text scales 1.0 / 1.5 / 2.0 with no overflow;
  each option invokes `_runAction` exactly once.
- Gates unchanged: invariants 6 (motion), 9 (colour), 12 (no emoji), 7
  (interpolation), and the safety pipeline order.

### RP-02 — Daily deterministic Trials seed (Phase A)

**Source:** Space Grunts seeded xorshift table, applied to RFA's existing
deterministic reducer.
**Status:** `PLANNED`, no service change required.

**Design**

1. New `lib/features/game/domain/daily_seed.dart` —
   `int dailyTrialSeed({required DateTime date, required String installSalt})`
   derives a stable 31-bit seed from `yyyy-MM-dd` + salt using a small deterministic
   hash/finalizer. No dependency on `dart:ui` or device locale beyond the
   caller-supplied date.
2. `installSalt` is a new `flutter_secure_storage` value created once from
   `Random.secure()`. **Never reuse `fellowship_id_*` keys** — an attendance
   signing identity must not become a gameplay seed. Do not put it in
   `SharedPreferences` (keeps the load-bearing key set unchanged).
3. `pet_trials_screen.dart:270` passes `customSeed:` to the **existing**
   `BattleSessionService.startSession` parameter. `BattleState.toJson()` already
   persists `'seed'` (`battle_state.dart:183`), so the audit value is already
   recorded. No Drift change.

**Acceptance criteria**

- Same `(date, salt)` → same seed; a different date → a different seed.
- Two sessions with the same seed and the same action sequence produce identical
  `BattleState` sequences through the pure reducer.
- Daily caps and `_keyRewardedSessions` still grant at most one reward per
  session; a replayed session cannot earn twice.
- Stated limit, not hidden: deterministic means reproducible, **not
  tamper-proof**. A caller can still supply an arbitrary `customSeed`; server
  verification is out of scope.

### RP-03 — Frame hitstop + fixed FX pool (Phase B)

**Source:** Space Grunts `setSplitSecond` and pooled `fxList`.
**Status:** `PLANNED`; blocked on RP-01/RP-02 being verified first.

**Design**

1. New `lib/features/game/domain/hitstop_controller.dart` — pure Dart, tick-driven
   controller with a 2-frame lead-in and N frozen frames, mirroring the observed
   reference behaviour. No `Timer`, no wall clock; tests inject ticks.
2. New `lib/features/game/domain/fx_pool.dart` — fixed-capacity pool (recommend
   **64**, not Space Grunts' 2 640 — this is a low-end-first app). Preallocate
   slots; `spawn` reuses a released slot and never allocates during a turn;
   `resetAll` releases everything. Pool the existing `_Pop` transient feedback
   objects rather than inventing a new effect type.
3. Wire into `pet_trials_screen.dart` behind `appReduceMotion(context)` and
   `HardwareTierService.isLowEnd`. Keep the current `_flash` / `_lunge` feedback
   for the full-motion path; the reduced-motion/low-end path stays static
   painter + glow with **no** hitstop and no glyph of any kind.

**Acceptance criteria**

- Pool never exceeds capacity; every released slot is reused; no allocation on
  the spawn path (test by identity of returned objects).
- Hitstop frame counts are deterministic with injected ticks; reduced-motion or
  low-end → zero freeze frames and zero FX.
- 320dp / 2.0x layout has no overflow; invariant 6 and 12 remain green.
- Device check on a low-end build before this work order closes.

### RP-04 — Encrypted count/delta cache sync (Phase C — UNBLOCKED; private outbox enabled, shared feed fail-closed)

**Source:** Everweave `MessageStorageService`.
**Status:** `VERIFIED` for the private outbox only; **unblocked by explicit user authorization 2026-11-29**.
The Firestore path-binding gate is closed: rules are deployed and the emulator
matrix passes 40/40. Circle Phase 0 as a whole is still not complete. The
private outbox is enabled: `SyncDelta.remoteWritesEnabled = true` and
`RemoteOutboxWriter.flush` writes ciphertext deltas only, under the runtime
three-way gate (active `cloudSync` consent + signed-in Firebase user +
uid-bound path). Shared-feed writes are a different switch and stay
**fail-closed**: `CommunityFeedService.remoteWritesDisabled` is still `true`
in release (D0-02). Flipping `remoteWritesDisabled` remains a product
decision, gated on D0-03 + two-device acceptance — not a consequence of the
outbox enablement.

**Design when unblocked**

- Use the **single existing SQLCipher `RecoveryDatabase`** (`main.dart` provider
  override). Invariant 1 forbids a second connection to the encrypted file.
- Add a delta/outbox table as a Drift schema bump (next version) with an
  `if (from < N)` migration and a migration test proven to go red; never hand-edit
  `.g.dart`.
- Reconcile with a remote count check, then page local rows; local stays the
  source of truth and an integrity failure clears only that owner's rows and
  reloads — never writes plaintext, never exports the journal.
- Preserve C1–C5 feed guardrails and the release fail-closed switch
  (`CommunityFeedService.remoteWritesDisabled`, still `true` in release);
  flipping it is a product decision, not a refactor side effect — and not a
  consequence of the RP-04 outbox enablement, which is the separate switch
  `SyncDelta.remoteWritesEnabled = true` covering private outbox deltas only.

**Acceptance criteria (when authorized):** encrypted-at-rest proof; count-match
and divergence paths both tested; no plaintext cache file; migration test on a
populated database; device verification of offline-first behaviour.

### RP-05 — Capped labelled notes and ticket FSM (Phase C — UNBLOCKED, local-only)

**Source:** Everweave `NotepadModal` and `TicketsListScreen`.
**Status:** `IMPLEMENTING`; **unblocked by explicit user authorization 2026-11-29**
and split into two separately tracked items. RP-05a keeps journal encryption and
formatter tolerance; RP-05b is local-only — remote `status` writes stay
forbidden by C5 until a moderator claim exists.

- **RP-05a — colour/label filters for journaling.** Would touch the encrypted
  journal schema (Drift bump + migration + migration test), keep
  `journal_crypto_service` encryption, and keep
  `journal_presentation_formatter` tolerant of unknown/malformed payloads.
  Not started: no confirmed user need, and no schema change is justified by a
  reference app alone.
- **RP-05b — support/moderator ticket FSM.** Use the **full** chain
  `faq → queued → inProgress → waitingForYou → unconfirmedDone → done / canceled`
  with reopen. Local-only first; remote `status` writes remain forbidden by C5
  until a moderator claim exists. Blocked on sponsor/fellowship trust design.

## 4 · Sequencing and definition of done

| Phase | Work orders | Why this order |
|---|---|---|
| **A (recommended now)** | RP-01 + RP-02 | Additive, no schema, no cloud, no new engine; each has a deterministic host test. |
| **B** | RP-03 | Needs Phase A verified and a low-end device check; motion/animation risk. |
| **C** | RP-04, RP-05 | Unblocked 2026-11-29 by explicit user authorization. RP-04 private outbox writes are enabled (`SyncDelta.remoteWritesEnabled = true`, rules deployed path-bound); shared-feed writes remain fail-closed behind `CommunityFeedService.remoteWritesDisabled` until D0-03 + two-device acceptance; RP-05b remains local-only under C5. |

Per the shell-discipline rule, each phase gets **one** end-of-plan verification
batch: `flutter pub get` → `flutter analyze` (zero issues) → `flutter test` →
the Python gates → commit by explicit path. No analyzer, test, git or device
command runs mid-plan. Docs-only changes do not advance any ledger row.

## 5 · Explicit non-goals

- No new reward ledger, no new battle engine — extend the existing ones.
- No second database connection, no plaintext cache, no cloud write in Phase A/B.
- No 3D engine and no new runtime dependency.
- No emoji artwork (invariant 12); no hardcoded foreground near a `colorScheme`
  panel (invariant 9); no reduction of the 14 invariants.
- No reordering of the safety pipeline:
  guardrail → crisis → GGUF → TFLite → skills → keywords → unknown redirect.
- No removal of `CoachReply.action` / `actionLabel`; Phase A is additive.
- No schema bump in Phase A or B.

## 6 · Open decisions to bring back before implementation

1. Daily salt scope: per-install (current proposal) vs a shared daily seed.
   Per-install is reproducible for one user and blocks cross-user foreknowledge.
2. Which coach replies should emit `cravingCheckIn`, `urgeSurfing`,
   `trialRoll` and `journalPrompt` — map from existing `CoachIntent` values only;
   do not add a new model call.
3. FX pool size (64 proposed) and which existing transient effects enter it.
4. Whether to correct the stale "planned ledger" wording in `README.md:15` and
   the Phase 1 ledger row in a **separate** docs PR. This spec does not do it.

## 7 · Reconciliation with status docs

- This document is recorded in `SPEC_IMPLEMENTATION_LEDGER.md` as `PLANNED`,
  docs-only. No existing row changes.
- `SESSION_HANDOFF.md` §3/§7 and the date line are updated in the same change.
- The code↔docs contradiction in §2 is deliberately left open here: resolving it
  requires a decision on whether the existing coordinator satisfies Phase 1,
  not a docs-only edit.

## 8 · Doom / Freedoom cross-reference (2026-11-28) — no work order

Source: `C:\android\apk\doom\DEEP_REA_REPORT.md`, a static REA comparison of two
Freedoom `0.4.3` APKs (versionCodes 19 and 20). No APK was executed for that
report; its findings are decompiled static source, not runtime behaviour.

- **No patterns adopted.** Neither APK has a local database, cloud sync, typed
  prompt states, an idempotent reward ledger, or a seeded daily PRNG. None of
  RP-01–RP-05 came from this artifact, and nothing here changes their scope.
- **Transferable idea considered and rejected:** v20 replaced a first-run
  "copy assets, then restart after 10 s" hack with idempotent `copyAndUpdate()`
  staging. RFA already stages offline content through its asset pipelines and
  `TilePrefetch.prefetchPack` with no restart, so a second staging layer would
  duplicate existing behaviour. Backlog note only — no implementation.
- **Anti-pattern recorded, not copied:** v20 catches `UnsatisfiedLinkError`
  during native library loading and continues into a live UI over a partially
  loaded engine. RFA has no `System.loadLibrary` calls in Dart; the analogous
  GGUF path (`lib/services/gguf_inference_service.dart:30–55`) catches load
  failure, sets `_isLoaded = false` and returns `false`, leaving the scripted
  coach as the floor. Keep that fail-closed degradation; never turn it into a
  silent "model ready". No code change from this note.
- The two APKs differ by signer identity and ABI, not app logic; static evidence
  does not establish an official upstream relationship. Do not treat the
  F-Droid build as authoritative for the author-signed one.

## 9 · Final Fantasy VII cross-reference (2026-11-28) — no work order

Source: `D:\rea\FinalFantasy7 [1.1.1]\DEEP_REA_REPORT.md`, static REA of
`com.square_enix.android_googleplay.FFVII` 1.1.1 (code 1112). No APK was executed.

- **No patterns adopted.** The report describes a license-gated Play Asset
  Delivery startup, a GLES2/JNI shell around a PC engine port, optional Google
  Drive saves, and hard-coded device workarounds. None of RP-01–RP-05 came from
  it and no scope changes here.
- **Cloud saves are not a model for RP-04.** The `jp.co.d4e.materialg.cloud.*`
  package wraps Drive with `drive.file` / `drive.appdata` OAuth scopes and no
  evidence of encryption. RFA's backup must stay inside the single SQLCipher
  database and remain local-only until authorization; do not mirror this design.
  It reinforces, rather than satisfies, the RP-04 gate.
- **Backlog candidate, not a work order:** `extractNativeLibs=false`. RFA ships
  ~135 MB of native `.so` files and its manifest does not declare this flag;
  FF7 declares it. This could reduce install/disk cost on low-end devices, but
  changing it requires 16 KB page-alignment verification, a SQLCipher/GGUF
  native-load device check, and measurement before adoption. File it for a
  future work order; do not flip the flag as a refactor side effect.
- **Anti-patterns recorded, not copied:** a deprecated SHA1withDSA-1024 signing
  key (RFA's invariant 14 already pins a strict release signing guard), and
  long hard-coded device-model workarounds in `initGame()` (RFA's
  `HardwareTierService` is capability-based). Keep those boundaries.
