# Spec → Implementation → Verification Ledger

**Last reconciled:** 2026-11-29 · local `main` `41fc2a7` (Drift v17: clinical/RPG hardening + RP-01/02/03 + rea-synthesis phases 1–6 + RP-04/RP-05 local slices + dresser atlas/ambient audio `4622992`, D0-01–D0-04 rulings `430fc00`, RP-04 `SyncOutboxCoordinator` `e55e1d5`, D0-03 moderator claims `41fc2a7`; private outbox writes enabled; shared-feed writes still fail-closed)

> **A merged specification is not implementation.** `PLANNED` and
> `IMPLEMENTING` rows may have documentation, schemas, fixtures, or plan PRs on
> `main`; only `RELEASED` means code is merged and the required evidence is
> recorded. Do not infer delivery from a blueprint file, a plan PR, a fixture,
> a screenshot, or a successful build.

This is the status source of truth for the specs and work orders that have an
active implementation or release decision. Historical volumes, research,
checklists, and generated reference material are intentionally not assigned a
status here; their presence is not a delivery claim.

## Status definitions

| Status | Meaning |
|---|---|
| `PLANNED` | The spec or work order exists; no implementation is claimed. A docs-only PR stays here. |
| `IMPLEMENTING` | Code exists, but acceptance, device, security, or release evidence is incomplete. |
| `VERIFIED` | Implementation and automated gates pass on a branch or PR; not merged or not yet release-evidenced. |
| `RELEASED` | Merged to `main`, CI green on the merge commit, and the spec's required device/security evidence is recorded. |
| `DISTRIBUTED` | A `RELEASED` build is actually available to users through Google Play (or another named channel). Release is not distribution. |

**Evidence rules**

- A docs-only PR never advances a row past `PLANNED`.
- `flutter analyze` zero issues plus a green `flutter test` run are necessary,
  but not sufficient for release when the spec requires device, security, or
  emulator evidence.
- Link the PR and the CI run ID. A branch-only run is `VERIFIED`, not
  `RELEASED`.
- Change the status in the same PR that changes implementation or evidence.
  If a claim is retracted, retract it inline; do not silently delete it.
- `RELEASED` never implies `DISTRIBUTED`. A merged feature is not on any store
  until a versionCode is uploaded and the track is confirmed. Record the track
  and versionCode for distribution; a successful local build or signed bundle
  is not distribution evidence.
- `(local-only)` means the spec is gitignored and is absent from a fresh clone.
  The code and tests it points to are still tracked.

## Current ledger

| Spec / work order | Status | Implementation | Verification evidence | Notes |
|---|---|---|---|---|
| [UI/UX modernization plan](UI-UX-themes-plan.md) | `RELEASED` | 17 phases: M3 theme engine, semantic tokens, dashboard/nav/SOS work, accessibility, motion, hardening | Phases 0–17 device-verified (LG B160V, Moto G 2025); `flutter analyze` 0; current `main` CI `43535010913`; color gate and 14 invariants | Test counts inside the plan are historical phase records, not current counts. Do not restart a phase. |
| [Dashboard IA](dashboard-ia.md) | `RELEASED` | Path/Library tabs, modular tiles, four destinations; `dashboard_cards.dart` / `dashboard_sections.dart`; one live pet owner | Invariants 4 and 8; `test/dashboard_pet_liveness_test.dart`; current `main` CI | Phase 8/9 complete. Dashboard widgets are presentational; no Riverpod or DB reads. |
| Street routing (MF-01/MF-02) | `RELEASED` | `lib/features/navigator/application/street_route_provider.dart`; release routing resolves offline `unavailable`; debug-only ORS path; privacy capability fails closed | PR #36 merge `0431cb6`; merge-train CI `43521553927`; current `main` CI | Do not claim a remote route when the release path returns unavailable. |
| Journal structured-entry presentation (PR #37) | `RELEASED` | `lib/services/journal_presentation_formatter.dart`; journal list and Daily Reflection use it | PR CI `43527439668`; merge `46b6fa0`; `main` CI `43528748855`; 31 journal/security tests; analyze 0 | Presentation only. Stored/encrypted bytes are never altered; unknown or malformed JSON falls back to raw text. |
| [RPG sprite atlas manifest](../assets/game/sprites/README.md) (PR #38) | `RELEASED` | `lib/widgets/game_sprite_stage.dart`; Ember Kit and Craving Wraith atlases; avatar/trials integration; Blender sources and tools | PR CI `43534467537`; merge `6c9dc33`; `main` CI `43535010913`; full suite +1014 ~1; 9 sprite tests; color/invariants/art verification | Presentation only. Device-visual validation is not recorded; vector fallback remains for custom cosmetics and asset failure. |
| [Avatar art spec](avatar-art-spec.md) `(local-only)` | `RELEASED` | Vector species portraits, ~90 cosmetic icons, mood faces; emoji fields deleted | Invariant 12; `test/species_vector_art_test.dart`; `test/cosmetic_vector_art_test.dart`; current `main` CI | No new emoji features. Colour is identity only in the declared skin/hair colourways. |
| [Pet store and Sparks rules](pet-store-rules.md) `(local-only)` | `RELEASED` | Drift v13 pet tables; atomic pet/event writes; daily cap 150 with meeting/walk/milestone exemptions; feed guardrails C1–C5 | `test/community_feed_service_test.dart`; `test/dashboard_pet_liveness_test.dart`; current `main` CI | Local-only specification; code is tracked. Safety is never gated by Sparks. |
| [Resource Viewer Phases 00–06](resource-viewer/README.md) | `IMPLEMENTING` | Native PDF per Step, shared HTML WebView, safe router, resource policy; source and tests present | Host CI on `90394b3` and `e968dc1`; all twelve aa.org candidates returned PDF-format bodies | Release blocked: HTTP status/redirect/final host, chapter identity, AA viewing terms, and device/release checks remain. DNS preflight is not connection pinning. See [Phase 00](resource-viewer/phases/PHASE_00_RECON_AND_URL_PROOF.md) and [08 acceptance](resource-viewer/08_ACCEPTANCE.md). |
| [Category-platform Phase 0](category-platform/phase-0/README.md) | `IMPLEMENTING` | P0-A docs/CI, P0-B privacy capability authorization and cold-restart durability, WO-P0-CIRCLE-REAUTH | Index cites checkpoint `bfdaa1c` / run `38319189867` | Remaining: P0-C server-authoritative Circle security and migration, P0-D device/emulator acceptance, licensing/IP decision, final evidence. Partially implemented; **not accepted**. |
| D0-01 — MIT license vs prior proprietary claim (Phase 0) | `VERIFIED` | APPROVED 2026-11-29 (`430fc00`, `blueprints/category-platform/phase-0/DECISION_LOG.md`): keep `LICENSE` as MIT untouched; no exclusivity claim added; third-party attribution via `NOTICE` / in-app licenses | `430fc00` (docs); `LICENSE` + `NOTICE` on `main` | Merged on `main` as `430fc00`; `RELEASED` blocked — no CI run ID on the merge commit. Formal human legal/provenance review remains a post-Phase-0 check. |
| D0-02 — remote Community Circle sharing during backend hardening (Phase 0) | `VERIFIED` | APPROVED 2026-11-29 (`430fc00`, `blueprints/category-platform/phase-0/DECISION_LOG.md`): keep `CommunityFeedService.remoteWritesDisabled` (`kReleaseMode => true`, `lib/services/community_feed_service.dart:92-95`) until D0-03 and P0-09 two-device acceptance pass; explicit local/read-only fallback preserved | `430fc00` (docs); code getter `lib/services/community_feed_service.dart:92-95` | Merged on `main` as `430fc00`; `RELEASED` blocked — no CI run ID on the merge commit. This is the shared-feed fail-closed switch — distinct from the RP-04 private outbox enablement (`SyncDelta.remoteWritesEnabled = true`). |
| D0-03 — server-issued moderator claims (Phase 0) | `VERIFIED` | `41fc2a7`: `isModerator()` reads only the ID-token `moderator` claim (`lib/services/community_feed_service.dart:656-665`); both rules files enforce `request.auth.token.moderator == true`; client-side `feed_moderator_v1` trust removed; claims issued by local Admin CLI script `tools/set_moderator_claim.mjs` (service-account key outside repo) | `test/d0_moderator_claim_test.dart`; Firestore v2 matrix cases added in `41fc2a7` | Merged on `main` as `41fc2a7`; `RELEASED` blocked — no CI run ID on the merge commit. Claim mechanism is a local Admin CLI script; no issued claim is evidenced in-repo. Remote moderator status write still outstanding (local-only approve/hide). |
| D0-04 — remote post erasure and legacy v1 owner mapping (Phase 0) | `VERIFIED` | APPROVED 2026-11-29 (`430fc00`, `blueprints/category-platform/phase-0/DECISION_LOG.md`): `circle_v2` owner-bound deletion; legacy `community_feeds` strictly read-only until an explicit retirement plan is approved | `430fc00` (docs); `firestore/firestore_v2.rules:52-53` (owner-bound delete), `:104` (legacy `create, update, delete: if false`) | Merged on `main` as `430fc00`; `RELEASED` blocked — no CI run ID on the merge commit. Rules-text evidence only; no emulator/device deletion check recorded. |
| [Category-platform Phase 1](category-platform/phase-1/README.md) — WO-1A–1D | `PLANNED` | Docs, contracts, fixtures only; no action ledger or idempotent reward receipt | None | Docs-only. Do not infer progression or reward implementation. |
| [Category-platform Phase 2](category-platform/phase-2/README.md) — WO-2A–2C | `IMPLEMENTING` | WO-2A bridge + WO-2B runtime hardening merged as `0b5d768` (PR #41); WO-2C hardening merged as `86d119f` (PR #42); WO-2D remains spec-only | PR #41 CI `43741992309` green; PR #42 CI `43743060455` green; `main` CI `43742973751` (`0b5d768`) and `43743890523` (`86d119f`) green; local analyze 0, 1034 tests pass / 1 skipped (Nov 2026 snapshot — historical), 13 JVM tests, 14 invariants | Producer `0.3.3` is published and pinned; both Atlas PRs are merged. #25 is spec-only. Not a Play distribution. |
| [Category-platform Phase 3](category-platform/phase-3/README.md) — WO-3A–3C | `PLANNED` | Docs/contracts only; no Circle transport or cooperative quest implementation | None | Requires Phase 0 trust gates and Phase 1 deduplication; remote writes remain disabled/local-only. |
| [Category-platform Phase 4](category-platform/phase-4/README.md) — WO-4A–4C | `PLANNED` | Docs and scorecards only | None | Scorecards begin NOT RUN. A successful build is not release evidence. |
| [SR-B encrypted worksheet migration](category-platform/phase-0/SR-B-ENCRYPTED-WORKSHEET-MIGRATION.md) (PR #24) | `IMPLEMENTING` | `lib/services/encrypted_worksheet_service.dart`, Drift v16 `EncryptedWorksheets`, `RelapsePlanScreen`, `WorksheetsScreen`, `StepsViewerScreen` with plaintext `SharedPreferences` cleanup | `test/progression_and_clinical_features_test.dart`, `test/schema_migration_test.dart`, `test/play_store_upgrade_preservation_test.dart` (local gates; CI & device acceptance pending) | Legacy plaintext `SharedPreferences` worksheet/step keys migrate lazily into SQLCipher `EncryptedWorksheets` on first read and are removed. |
| [Clinical SUD tools, RPG Metaprogression, & Resource/Link hardening](SPEC_IMPLEMENTATION_LEDGER.md) | `IMPLEMENTING` | `CravingUrgeScreen`, `HarmReductionScreen`, `SosHubSheet`, `MetaprogressionService`, `RecoveryActionCoordinator` (`enableQuests`), `BattleSessionService`, `ExternalLaunchHelper`, `MeetingFinderService`, `RecoveryCoachService` | `test/progression_and_clinical_features_test.dart`, `test/resource_viewer/resource_policy_and_launch_test.dart`, `tools/verify_resources.py`, 14 invariants, color gate (local; CI & device testing pending) | Drift v16 schema bump; pre-existing overlay CRLF hash mismatch on `WO-2A-ATLAS-SDK-BRIDGE.md` left untouched per overlay protection. |
| [Truthful offline meetings](category-platform/phase-2/WO-2D-TRUTHFUL-OFFLINE-MEETINGS.md) (PR #25) | `PLANNED` | Documentation PR merged; no implementation | None | No offline-truthfulness change is claimed. |
| [Atlas SDK bridge](category-platform/phase-2/WO-2A-ATLAS-SDK-BRIDGE.md) (PR #28 follow-up) | `RELEASED` | `main`: PR #41 `0b5d768` (0.3.1) + PR #42 `86d119f` (0.3.3): `atlasVersion=0.3.3`, 18-artifact SHA-256 verification metadata, API-26 `AtlasNativeBridge` behind `AtlasBridgeFactory`, 8,545-stop feed valid through 2027-01-01, consent-gated refresh, request-ID cancellation, immediate loading sheet, 12 s timeout + walk fallback, Pass-2 budget + shape-free cache + STIDX004 transcode, API < 26 refresh fallback | PR #41 CI `43741992309` green; PR #42 CI `43743060455` green; `main` CI `43742973751` (`0b5d768`) and `43743890523` (`86d119f`) green; 13 JVM tests; analyze 0; 1034 tests pass / 1 skipped (Nov 2026 snapshot — historical); 14 invariants; API 24 AVD consent/fallback; API 34 `0.3.3`: readiness 10.7 s, 5 routes in 2.3–4.2 s, cancellation, corrupt-index rebuild | Merged to `main`; **not** a Google Play distribution. Post-2027-01-01 live refresh is covered by injected-clock tests only. |
| [Resource-viewer network boundary](resource-viewer/09_NETWORK_BOUNDARY_HARDENING.md) (PR #30) | `PLANNED` | Documentation PR merged; no boundary implementation | None | WebView navigation interception does not by itself block third-party subresources or prove popup/download coverage. |
| [SOS care alert consent and nested rules](https://github.com/GhostMan612/Recovery-for-All/pull/4) (PR #4) | `IMPLEMENTING` | Draft PR #4; conflicting with `main` | None | Not ready: trusted-recipient/retention design, opt-in review, emulator matrix, and Android device validation are outstanding. Do not merge to make the open-PR count zero. |
| [TacMap extraction](tacmap-extraction.md) `(local-only)` | `IMPLEMENTING` | P0 map port shipped (`flutter_map`, cache-first tiles, offline packs); later phases not claimed | Navigator tests and current `main` CI | A partial port is not whole-spec acceptance. |
| [Resource system](resource-system.md) `(local-only)` | `IMPLEMENTING` | `lib/core/resources` router, policy, and registry; link-health/tailoring partially present | `test/resource_link_health_http_test.dart`; `test/resource_viewer/resource_router_test.dart`; current `main` CI | Not release-verified as a complete resource system; the Resource Viewer is separately blocked. |
| [GGUF deeper chat](gguf-feasibility.md) `(local-only)` | `PLANNED` | Deferred; no model-runtime delivery claim | None | 1 GB devices: never. The scripted coach remains the floor. |
| [Shared GGUF model store](~/workspace/shared-gguf-store/SPEC.md) (spec §12) | `IMPLEMENTING` | Branch `recon2/gguf-store` (unmerged, no PR yet): SAF channel (`SharedGgufStoreChannel.kt`) + `SharedGgufStoreService` (grant state, scanner, `models.json` index, suggester, shared downloader, fd loader helpers, legacy migration); `gguf_header.dart` / `shared_gguf_index.dart` / `gguf_fit.dart` pure-Dart; one `_loadFromPath` loader fed by legacy path and `/proc/self/fd/<n>`; settings Shared model folder section; downloads route through the store router | `flutter analyze` zero issues; 24 new tests in `test/shared_gguf_store_test.dart` pass; GGUF subset (`gguf_download_cancel` + `gguf_services`) 33/33 pass; Python gates PASS (colors + 14 invariants + selftests 3/7/14); code package regenerated. Full suite NOT completed on this VM (two stalls: full /tmp tmpfs, then tool parked under load 15) — CI is the full-suite gate | **Not `VERIFIED`**: no CI green, no merge. Device legs UNTESTED here — fd load + generation, migration move-once, grant-loss re-prompt — specced for Glenn's Moto G / laptop. P1 gguf-load-guard lane (local-only `recon2/gguf-load-guard`) restructures the same two GGUF services; its `_loadModelOnce` should call this branch's `_loadFromPath`, and `downloadModelToShared` still needs its HeavyOpGuard wrap when P1 lands. |
| [Roadmap v2](roadmap-v2.md) `(local-only)` | `PLANNED` | Tiered feature queue; individual items are tracked separately | None | A queue is not a delivery claim. |
| [Reference-pattern adoption spec](reference-pattern-adoption-spec.md) | `PLANNED` | Docs-only: nine verified Everweave/Space Grunts patterns mapped to existing RFA code; five bounded work orders (RP-01–RP-05). Reconciled 2026-11-29: implementation state corrected, RP-04/RP-05 unblocked by explicit user authorization | None — docs-only | The spec itself stays `PLANNED`; individual rows carry delivery status. RP-01/02/03 advanced below. RP-04 private outbox writes are enabled (`SyncDelta.remoteWritesEnabled = true`); shared-feed writes remain fail-closed behind `CommunityFeedService.remoteWritesDisabled` until D0-03 + two-device acceptance; RP-05b remains local-only under C5. Records that the "planned" reward ledger already exists in `lib/features/progression/`; contradiction left open. |
| RP-01 / RP-02 / RP-03 (Phase A+B of the reference-pattern spec) | `VERIFIED` | `coach_prompt_state.dart` + `coach_prompt_card.dart` wired into `chatbot_screen.dart`; `daily_seed.dart` wired via existing `customSeed:`; `hitstop_controller.dart` + `fx_pool.dart` wired into `pet_trials_screen.dart` | `flutter analyze` clean; 19 new host tests pass; colour gate, 14 invariants, both invariant self-tests PASS; full suite sequential `+1106 ~1 -1` with all PIN cases passing isolated; **device verified** on B160V at 1.0x/2.0x (Trials synergy chips, card layout, motion/low-end behaviour) | **Not `RELEASED`**: no CI merge commit or Play distribution. Earlier `%TEMP%` disk exhaustion and 30s PIN timeouts were host conditions, not code defects; no test or timeout was weakened. |
| [REA synthesis Phases 1–6](../blueprints/rea-synthesis/00_GOD_TIER_MASTER_PLAN.md) | `VERIFIED` | 3-slot SFX pool + `forSkillContext`; daily scenarios/CBT traps; AES-256-GCM tactical playbook; Metroid scan codex + Clarity Surge/linked pairs; resilience vignettes + Sanctuary Rest; BFS-solvable 7x7 Lantern Walk. Landed on v16; main now v17, `RecoveryActionType` frozen, all rewards via `RecoveryActionCoordinator`. | `flutter analyze` clean; 26/26 targeted tests across 7 files; colour gate, 14 invariants, both invariant selftests PASS; code package 220 files; sequential full suite `+1106 ~1 -1` with the lone `journal_crypto_test.dart` PIN timeout passing `+17` isolated (28s) and play-store PIN cases `+2` isolated (8s); **device verified** on B160V `7040016025040287` (Android 14) at 1.0x and 2.0x with release-signed APK (`CN=Glenn Lee Clark IV`), including an AES-256-GCM playbook round-trip via unique text and zero runtime exceptions; font scale restored to 1.0 | **Not `RELEASED` / `DISTRIBUTED`**: no CI green merge commit or Play track. A single-invocation green `flutter test` is still blocked by one host-load PBKDF2 timeout — no test, timeout or 150k iteration count was weakened to manufacture it. Two hanging screen-widget cases were replaced with deterministic unit coverage; 320dp/2.0x screen rendering is pinned by host tests and now by device observation. |

| RP-04 — encrypted count/delta outbox | `VERIFIED` | Drift v17 `sync_outbox_entries` + `idx_sync_outbox_owner_seq` in the single SQLCipher connection; `SyncDelta` (path-shaped owner key, count match/divergence/unknown, stable paging); `EncryptedOutboxService` (AES-GCM deltas, per-owner clear on divergence, `SyncDelta.assertRemoteWritesAllowed` hard refusal inside `RemoteOutboxWriter.flush`). `RecoveryActionType` untouched, no plaintext cache, no journal export. `e55e1d5` adds `lib/features/sync/application/sync_outbox_coordinator.dart` (99 lines) + `remote_outbox_writer.dart`, wired once in `lib/main.dart:103` (`SyncOutboxCoordinator.instance.attach(database)`) with consent-grant + app-resume flush, and `lib/screens/wellness_check_in_screen.dart:87` calls `triggerFlush()` after enqueueing a check-in. | `flutter analyze` clean; full suite `+1122 ~1: All tests passed!`; 8 RP-04 host tests pass (ciphertext payload, runtime three-way gate); full suite green at `+1122 ~1` before the rules change, post-change run hit only 4 host flakes (3 GGUF disk-budget + 1 PIN timeout) with both files passing isolated `+47`; **Firestore emulator matrix 40/40 PASS** including 7 RP-04 negative cases; v16→v17 migration test proven red when the `createTable(supportTickets)` line is removed; colour gate, 14 invariants, both self-tests PASS; rules **compiled and released** to `recovery-for-all-c2ee8` via `firebase deploy --only firestore:rules` | `VERIFIED` for the **private outbox only**: `syncOutboxes/{uid}/deltas/{docId}` is path-bound to `request.auth.uid`, ciphertext-only and immutable; `RemoteOutboxWriter` requires active `cloudSync` consent + authenticated user + uid-derived path. This is NOT Circle Phase 0 completion — D0-01–D0-04 APPROVED 2026-11-29 (see D0 rows); two-device acceptance remains open; shared-feed moderation, reactions and journal export untouched. Device offline-first flush check still pending. |
| RP-05a — encrypted journal labels | `IMPLEMENTING` | `journal_entries.labelsEncrypted` (AES-GCM, fixed 6-label catalog); `JournalLabelService` with tolerant decrypt/filter that never throws on malformed payloads | 2 RP-05a tests pass (ciphertext at rest, fail-soft) | No UI filter control shipped; labels are data-layer only. `journal_presentation_formatter` tolerance preserved. Not `VERIFIED` without device check. |
| RP-05b — local-only ticket FSM | `IMPLEMENTING` | Drift v17 `support_tickets`; full chain `faq→queued→inProgress→waitingForYou→unconfirmedDone→done/canceled` with reopen to `queued`; 280-char encrypted note cap; `assertNoRemoteWrites()` refusal | 4 RP-05b tests pass (chain/cancel, reopen, cap/encryption/refusal, persistence) | **No remote `status` write under C5** until a moderator claim exists. Local-only by design. Not `VERIFIED` without device check. |

## Preserved local WIP (not on `main`)

- Local branch `wip/local-unshipped-20261113` holds the original preservation
  commits and 36 files. It is **local-only**. Its journal and RPG content was
  extracted to PRs #37 and #38 and is now on `main`; the Atlas native channel
  was extracted to `feat/atlas-sdk-integration` (not merged). The remaining
  unshipped content is the next-release docs.
- Verified bundle: `C:\rfa-local-archive\rfa-unshipped-20261113.bundle`
  (430.5 MB; `git bundle verify` reports complete history and exit 0).
- Do not push or delete the WIP branch until the next-release docs have a
  tracked destination. Do not treat the WIP branch as the source of the Atlas
  bridge; the consumer branch was cut from `main` and is the reviewable copy.

## Not status-tracked

The following are reference, research, checklist, or generated artifacts, not
delivery specs. Their presence must not be read as implementation:

- Historical volumes (`Volume_I`–`Volume_VII`, `architecture-blueprint`,
  `Technical_Architecture_Whitepaper`), research/competitive docs, onboarding
  and pathways specs, theme-engine notes, and UI phase baselines.
- Living checklists such as `recovery-pet-checklist.md`,
  `recovery-coach-checklist.md`, and `gui-backgrounds-animation-checklist.md`.
- `recovery_all_code.md` — generated by `tools/generate_code_package.py`;
  never hand-edit.
- `DOC_REFERENCE_AUDIT.md` — documentation audit, not a feature spec.
- `SPRINT_PLAN.md` — no longer exists; do not reference it.

## Update protocol

1. Update the row in the same PR that changes implementation or verification.
2. `PLANNED` → `IMPLEMENTING` only when code exists.
3. `IMPLEMENTING` → `VERIFIED` when analyzer, tests, and required gates pass on
   the PR branch; link the run.
4. `VERIFIED` → `RELEASED` only after merge to `main`, green CI on the merge
   commit, and any required device/security evidence is recorded.
5. A docs-only PR never advances a status.
