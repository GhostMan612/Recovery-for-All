# Recovery-for-All — Adversarial Re-audit (recon3), main `0fa7641`

Re-check of the 4 Dec 2026 adversarial audit (main `41fc2a7`, 22 MAJORs + D1–D4 + 15 UI/UX items + grouped minors) against live main `0fa7641` (Wave 2 complete, REPO_STATE refresh #158), via `gh api` contents/code-search only. No fetch/clone/build.

**Counts:** DONE 54 · OPEN-BUILDABLE 32 · DECISION-GATED 33 · DEVICE/LAPTOP-ONLY 4 · total 123.
**Note:** live open-PR list at re-audit time is 6, not the task's 7: #144/#143 are gone (REA auto-copy merged since), new draft #159 (cognitive-root foundation) appeared. Open: #159, #140, #139, #56, #54, #4.

## MAJOR (22)

- M1 DONE — invitee leg reachable: `lib/screens/fellowship_sync_screen.dart:471` sets `_stage = ExchangeStage.answered`; `:398-415` verifies offer with `expectedNonce: null`. PR #47, merge `c5042e1`.
- M2 DONE — alias collision fixed (`:425-442` empty/own-key check, not alias equality) and cooldown returns bool, caller must check (`:484-518`, `:550-551`). PR #83, merge `820421d`.
- M3 DONE — `careAlertShare` exists (`lib/core/privacy/privacy_capability.dart:18,147,311`); `_writeCareAlert` gated pre- + post-lookup (`dashboard_screen.dart:723-750`), minimal payload (no sponsorCode/alias); nested rule `firestore/firestore_v2.rules:120`. PR #68, merge `b9647eb`. (Rules deployment itself still owner-authorized; device check open.)
- M4 DONE — single Drift ledger: `earnedToday()` sums `pet_events` (`lib/services/recovery_pet_service.dart:754-772`); legacy prefs key renamed `_keyEarnDayLegacy` (migration-only, `:289`). PR #74, merge `9a77e7a` (+ #93 `54609c0` FK-787 fix).
- M4-residual DONE — ordering gap CLOSED by #141, merge `1774f12`: `lib/features/progression/data/reward_ledger_repository.dart:35-46` calls `migrateLegacyEarnDayLedger()` BEFORE the grant transaction opens (comment names the residual explicitly). Coordinator-first-action-of-day can no longer over-grant against an un-migrated legacy balance.
- M5 DONE — `enableQuests: true` at journal (`journal_screen.dart:315-317`), dashboard pledge (`dashboard_screen.dart:484-486`), meeting map (`meeting_map_screen.dart:1285-1287`), steps viewer ×3 (`steps_viewer_screen.dart:168,212,374`), gratitude routed through coordinator (`gratitude_entry_screen.dart:95-110`). PR #67, merge `996c84f`.
- M6 OPEN-BUILDABLE (residual) — owner key + reconcile DONE via #70 (`81e10ed`): `localOwnerKeyHash()` is now the fellowship Ed25519 public key (`sync_outbox_coordinator.dart:32-46`), `reconcile()` called via `_reconcileAfterFlush` (`:114,139-158`), `RemoteOutboxWriter.flush` owner-scoped (`remote_outbox_writer.dart:65-66` + doc). RESIDUAL: still single-producer — code search: only `lib/screens/wellness_check_in_screen.dart:78` calls `EncryptedOutboxService.append` in `lib/` (other 4 hits are tests). Fix: enqueue journal / check-ins / quests / fellowship / tickets through the outbox.
- M7 DONE — all 4 pragmas in `NativeDatabase` setup: `lib/database/recovery_database.dart:1531-1534` (`journal_mode=WAL`, `synchronous=NORMAL`, `busy_timeout=5000`, `cache_size=-64000`). PR #45, merge `de8c988`.
- M8 DEVICE/LAPTOP-ONLY — still Android-gated (`recovery_database.dart:1536` `enforceSqlCipher || Platform.isAndroid`, default `false` `:427,1440`); now fail-closed on Android (throws `DatabaseEncryptionException` if cipher inactive, `:1537-1546`). iOS linkage unverified. Open draft PR #54 — never merge on CI alone.
- M9 DONE — pairing code in `flutter_secure_storage` (`lib/services/sponsor_link_service.dart:299-306`), prefs legacy migrated + removed (`:339-350`), writer/reader `publicKey` shape fixed (`:293,317-318`). PR #60, merge `7690233`.
- M10 DONE — populated seeders `seedPopulatedV14` (`test/schema_migration_test.dart:289`), `seedPopulatedV15` (`:375`), `seedPopulatedV16` (`:575`); v17 tables + `idx_sync_outbox_owner_seq` asserted in v12/v1/v16 groups (`:738-739,847-848,983-984,1427-1430,1717-1747`). PR #72, merge `1574d4f`.
- M11 DONE — invariant 3 widened: `REQUIRED_KEYS` covers `recovery_pet_v1`, `sponsor_registered_v1`, `sos_*` etc. (`tools/verify_invariants.py:188-290`), `KEY_PAT` extended (`:335-342`). PR #78, merge `0409928`.
- M12 DONE — zero emoji hits in `gratitude_entry_screen.dart`, `seventh_tradition_screen.dart`, `weather_service.dart`, `meeting_map_screen.dart`; gate file list extended (`verify_invariants.py:1332-1335`). PR #48, merge `f8cdea2`.
- M13 DONE — invariant 11 scans deployed file (`verify_invariants.py:1105` `firestore/firestore_v2.rules`); `circle_v2` rules at `firestore_v2.rules:24`. PR #49, merge `23a57bb`.
- M14 DONE — hit feedback via `ValueNotifier`s + scoped `AnimatedBuilder`s (`lib/screens/pet_trials_screen.dart:85-91,797-805,1170,1193-1196`). PR #63, merge `5a1d0a4`.
- M15 DONE — controllers cached in `_controllers` map keyed by entry id, disposed in `dispose()` (`lib/screens/worksheets_screen.dart:49-91`). PR #46, merge `f9f8181`.
- M16 DONE — cancel flag + Cancel button + cancel-on-dispose in both UIs (`chatbot_screen.dart:63-66,117-128,169-177,710-712`; `settings_screen.dart:78-82,133,516-526,549,609,657`). PR #50, merge `d14424f`.
- M17 DONE — 1 Hz tick drives only a `ValueNotifier<int> _tickMs` (`lib/screens/sobriety_counter_screen.dart:121-148,680`). PR #53, merge `73e38a1`.
- M18 OPEN-BUILDABLE — docs-a/b/c (#62 `de15f75`, #82 `0018d92`, #84 `7dad1ce`) fixed the 41fc2a7-era items, but handoff + ledger are stale again at `0fa7641`: `SESSION_HANDOFF.md:3` still "Last updated: 2026-12-04"; `SPEC_IMPLEMENTATION_LEDGER.md:3` still "Last reconciled: 2026-11-29 · main `41fc2a7` (Drift v17)" while code is schema v19 (`recovery_database.dart:492`); RP-05a/b rows (`:80-81`) still say "No UI filter control shipped; labels are data-layer only" — false, D2/D3 wired; RP-01/02/03 + REA still `VERIFIED` (`:76-77`) despite merged — the §2 run-ID gap was never closed; `README.md:15` still says the reward ledger is "planned, not yet delivered". Fix: one docs PR — refresh dates/schema to `0fa7641`/v19, correct RP-05a/b rows, close §2 (fetch run IDs for `13a15e3`/`5eaf209` or add a MERGED-AWAITING-EVIDENCE status), fix README:15.
- M19 DONE — BMLT coords rounded to 3 decimals (`lib/services/meeting_finder_service.dart:678-687`); `directoryRefresh` disclosure extended (`privacy_capability.dart:168`, gated at `settings_screen.dart:972-974`). PR #59, merge `b87863f`.
- M20 DONE — claim-gated `moderatePostStatus()` with Firestore `.update` (`lib/services/community_feed_service.dart:941,979`); moderation dialog wired (`community_feed_screen.dart:1184,1193`). PR #66, merge `7530c00`.
- M21 DONE — `pumpShell` pumps the real `DashboardScreen` (`test/dashboard_navigation_test.dart:218,257`); 4-destination, back-to-Path, gear→Profile, tab-refresh tests (`:304-448`). PR #75, merge `509f60e`.
- M22 DONE — real 320dp pumps: `DailyScenarioScreen` (`test/rea_phase2_daily_scenarios_test.dart:102-133,228-375`) and `RecoveryCodexScreen` (`test/rea_phase4_codex_and_surge_test.dart:112-141,243-423`) incl. 2.0x + TalkBack labels. PR #76, merge `84333ea`.

## Dead features D1–D4 (all DONE — Glenn's WIRE decision, 4 Dec 2026)

- D1 DONE — "Circle Quests" section, `CooperativeQuestCard` per quest (`lib/screens/wellbriety_circles_screen.dart:31-35,194-258`). PR #97, merge `c140277`.
- D2 DONE — label picker + chips + filter in journal (`lib/screens/journal_screen.dart:19-20,56-81,266-268`). PR #99, merge `1226aec`.
- D3 DONE — `SupportTicketsScreen` + Settings entry (`lib/screens/support_tickets_screen.dart:7,48`; `settings_screen.dart:2489-2499`). PR #96, merge `d3a8098`.
- D4 DONE — overlay mounted in dashboard shell (`dashboard_screen.dart:777-778,968`) + Settings toggle. PR #100, merge `c867cac`.
- D1–D4 residuals DONE — #141, merge `1774f12` (D1 500-cap, D3 `TicketCategory` enum, D4 back-collapse, #113 fingerprint, engines floor).

## UI/UX 15 (18 Nov audit → now)

- U1 DONE — PR #40 merged `b371280` (pre-audit).
- U2 DONE — light palette distinction, PR #64, merge `470eb2b`.
- U3 DONE — waiting guards, PR #44, merge `53174fc`.
- U4 DONE — delete confirm + Undo (weekly-goal confirm dialog + Undo `SnackBarAction`, `weekly_goals_screen.dart:89-111,174-200`), PR #58, merge `c6c01e7`.
- U5 OPEN-BUILDABLE (residual) — gear→Profile + single Settings fixed, but `refreshState()` still profile + transit only (`settings_screen.dart:123-127`) and no double-back-to-exit (only double-tap guard, `dashboard_screen.dart:685-694`).
- U6 DONE — semantics sweep, PR #80, merge `1dcd673` (`excludeSemantics` present, e.g. `pet_trials_screen.dart:898,1022,1291`).
- U7 OPEN-BUILDABLE — adoption still thin: code search `AppOfflineState` 2 hits, `AppCard(` 11 hits in `lib/`.
- U8 OPEN-BUILDABLE — zero `onTapOutside` / `textInputAction` / `unfocus` hits in `journal_screen.dart`, `dashboard_screen.dart`, `settings_screen.dart`.
- U9 OPEN-BUILDABLE — `themeDataFor` (`lib/core/theme/app_colors.dart:285-345`) still has no `textTheme` / `sliderTheme` / button themes (card/dialog/bottomSheet/snackBar/navBar/chip/switch only).
- U10 OPEN-BUILDABLE — raid card still static HP bar (`lib/widgets/raid_boss_card.dart:71` only `valueColor` animation); dresser still paints `CosmeticIconPainter` (`avatar_dresser_screen.dart:428`), atlas config unused.
- U11 OPEN-BUILDABLE — no Settings replay entry for onboarding; no `PopScope` exit guard in `onboarding_screen.dart`.
- U12 OPEN-BUILDABLE (partial) — #114 tooltips landed (PR #114, `d6cd6b2`); map-pin legend still none (zero `legend` hits in `meeting_map_screen.dart`).
- U13 DONE — text-scale matrix + pink contrast gate, PR #77, merge `34193cc`.
- U14 OPEN-BUILDABLE (partial) — splash fade + companion tickers fixed (#100); constellation `_focusController` still fixed 500 ms with zero `AppMotion` in `constellation_screen.dart:598`; `_doLunge` still unguarded (`pet_trials_screen.dart:301-305`, now `ValueNotifier`-based but no reduce-motion check).
- U15 OPEN-BUILDABLE (partial) — `AppMotion.pageRoute` exists and `_push` uses it (`dashboard_screen.dart:465,706`); raw `Navigator.push` still 19× across dashboard (5) / chatbot (10) / settings (4).

## Minors (grouped by track)

- T1-dead-code: `SponsorManagerWidget` DONE (0 hits in `lib/`, deleted); `QuestProgressCard` DONE (0 hits, deleted); `AppActionTile` OPEN-BUILDABLE (1 hit — definition only in `lib/widgets/app_primitives.dart`, still test-only); 9 dead Riverpod providers OPEN-BUILDABLE (not re-verified this pass); "Quick Action" button DONE (verbatim string absent from `constellation_screen.dart`); 8 "unused" imports DONE (audit correction — all USED on main, none removed, PR #65 body); empty subtitle OPEN-BUILDABLE (not re-verified this pass).
- T2-wiring: `SyncOutboxCoordinator` dispose OPEN-BUILDABLE (`lib/main.dart:132` attaches once, no `dispose` in production); SOS care-alert dashboard-only OPEN-BUILDABLE (`onActivateCareAlert` passed only by `dashboard_screen.dart`; other 4 `SosHubSheet.show` callers pass none); `screenFor` default DONE (PR #127 `5a543e0`; `dashboard_navigation_test.dart:448` "unknown tool name opens the unavailable screen, not Journal"); `deniedForever` OPEN-BUILDABLE (`meeting_map_screen.dart:243-248` still calls `openAppSettings()`); dresser atlas OPEN-BUILDABLE (see U10).
- T3-data: FK constraints DONE (PR #81 `20f6980`; `REFERENCES recovery_pets (id) ON DELETE CASCADE`, `recovery_database.dart:731`); backup/integrity DONE (`VACUUM INTO` `:1391`, `PRAGMA quick_check` `:1401`); `decryptLegacy` plaintext passthrough OPEN-BUILDABLE (`lib/services/journal_crypto_service.dart:283-284` still `return ciphertext` for unprefixed rows); SQLCipher key guard DONE (PR #71 `6d921dd`; `^[0-9a-f]{64}$` check, `recovery_database.dart:~1503`); `upgradeHistoricalEntries` single transaction DONE (`journal_crypto_service.dart:25`); `getPetEventsSparksSince` in SQL DONE (`recovery_database.dart:1317`); `addFeedPost` race DONE (`recovery_database.dart:980-994`, read+insert in one transaction); stale migration comments OPEN-BUILDABLE (`test/schema_migration_test.dart:29-30` still "v18 is the version that just shipped", schema now v19); SOS PII in prefs DONE (P20, PR #127 `5a543e0` — trio in secure storage, `sos_notification_service.dart:66-83`).
- T4-handbook: Future-in-build DONE (PR #73 `41138b5`); mounted guards DONE (PR #69 `0440810`); dispose gaps DONE (PR #52 `7168618`); Opacity/itemExtent DONE (PR #55 `2ca9845`); sealed classes DECISION-GATED (P14 — 4–5 `sealed class` declarations now exist in `lib/`, full BattlePhase/ExchangeStage/outbox migration still gated); `escaped` fall-through DONE (PR #57 `eee6a7d`; `pet_trials_screen.dart:431` 'Safe retreat' pop + reward `SnackBar` `:439-443`); GGUF inference cancel DONE (cooperative `isCancelled`, `gguf_inference_service.dart:296-332`); isolates DONE (PR #126 `fe86289`; `NativeDatabase.createInBackground`, `recovery_database.dart`).
- T5-security: sponsor relay nested gap OPEN-BUILDABLE (rules match only parent `firestore_v2.rules:140,153`; code writes nested `sponsor_bundles/{uid}/bundles/{docId}`; still fail-closed via `cloudRelayAvailable == false`, `sponsor_link_service.dart:107`); owner self-promote OPEN-BUILDABLE (`sponsor_bundles/{ownerUid}` update/delete has no field/diff guard, `firestore_v2.rules:140-150`); SOS PII DONE (see T3); `sos_lock_screen_public` OPEN-BUILDABLE (read at `sos_notification_service.dart:236`, never applied to notification visibility — no visibility setter in the file); bare `loadMasterKey()` callers DONE (PR #61 `905d127`; `hasExistingEntries` params at `journal_crypto_service.dart:114,152,210,227`); key rotation OPEN-BUILDABLE (zero hits in `lib/`); PIN wraps master key OPEN-BUILDABLE (PIN is hash-only, `journal_crypto_service.dart:44-45,157-180`; no wrap/unwrap anywhere); CAMERA/POST_NOTIFICATIONS DEVICE/LAPTOP-ONLY (open draft PR #56); journal id `hashCode` OPEN-BUILDABLE (`journal_screen.dart:284` still derives id from `text.hashCode`).
- T6-tests/gates: vacuous test DONE (PR #51 `66d25fd`; zero `expect(true, isTrue)` hits); battle text-scale DONE (PR #77 — real `PetTrialsScreen` pumps); invariant 8 leftovers OPEN-BUILDABLE (one-shot reads persist: `journal_screen.dart:466`, `gratitude_entry_screen.dart:91,109`, `chatbot_screen.dart:420`); invariant 9 leftovers OPEN-BUILDABLE (`Colors.grey[500]` still at `onboarding_screen.dart:768`; gate blind to `grey[…]`); invariant 10 DONE (gate now checks builder param `value: zoom,`, `verify_invariants.py:1031-1035`); CI-gate completeness (j) DEVICE/LAPTOP-ONLY (patch at `~/workspace/recovery-prs/ci-gate-completeness.patch`, needs Glenn's browser/laptop — workflow scope); 3D star labels OPEN-BUILDABLE (`constellation_canvas_3d.dart:397` `fontSize: 9.0 * depthAlpha * sizeScale`, no `textScaler` read).
- T7-docs: handoff/ledger evidence OPEN-BUILDABLE (see M18); `UI-UX-themes-plan.md` counts OPEN-BUILDABLE (not re-verified, fold into M18 docs PR); WIP branch/bundle DEVICE/LAPTOP-ONLY (Glenn's Windows machine only); reference-pattern fail-closed contradiction DONE (docs-b PR #82 `0018d92`); README ledger contradiction OPEN-BUILDABLE (`README.md:15` still "planned, not yet delivered").

## DECISION-GATED (spec only, do not build — 33 items)

- D1 monetize (gates all billing + C9); D2 signing route; D3 release.yml order.
- #116 maskable bg `#343E48` vs `#0B5CFF` (builder's choice on main, Glenn can flip in one line).
- Q23 coverage floor (line coverage 58.18% measured in #157; no floor/ratchet number decided).
- uuid / firebase-admin 14 (triaged in `~/workspace/recovery-prs/residuals-lane-report-2026-12-07.md` §S1: firebase-admin → ^14.5.1 + modular script + uuid ≥ 11.1.1; major bump of a privileged script).
- GGUF D13 30-day lease + D14 2× free-space gate (spec values on main via #146; Glenn's to change, never in a PR).
- Dart P9 go_router (no `go_router` in `pubspec.yaml`); P12 splash adoption; P14 sealed migration (see T4); P27 restore design; P29b SHA-pinning.
- Git P12 ruleset; P13 release.yml + CI-signing; P14 SHA-pinning; Rules 9/10/12 wording (texts must come from Glenn).
- QA Q6 Playwright; Q16 PBT library.
- React P-RT-10 Web Vitals (gated on X-M9).
- Play Billing P-PB-1 (also gated on P13/P19 + D2), P-PB-2, P-PB-3 (rides P-PB-1), P-PB-5, P-PB-6, P-PB-9.
- Flutter Play Billing P-FP-2, P-FP-3, P-FP-4, P-FP-5, P-FP-6 (all gated on D1).

## DEVICE/LAPTOP-ONLY (4)

- M8 SQLCipher all-platforms — open draft PR #54 (iOS linkage check owed).
- CAMERA + POST_NOTIFICATIONS manifest — open draft PR #56 (merged-manifest / device check owed).
- CI-gate completeness (follow-up (j)) — patch file only, workflow scope.
- WIP branch `wip/local-unshipped-20261113` + bundle — Glenn's Windows machine only.

## Device-verification halves still owed (not findings — code is on main, device leg open)

Fellowship two-phone handshake pass; SOS deployed-rules + outbox flush on device; GGUF download/cancel on device; jank profiling (M14/M17 fixes); worksheet rotation; TalkBack doubling; 320dp/2.0x device rendering; landscape/keyboard; merged-manifest behaviour (#56); SQLCipher on iOS (#54).
