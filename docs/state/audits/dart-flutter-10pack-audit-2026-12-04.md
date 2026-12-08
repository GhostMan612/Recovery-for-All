# Recovery-for-All — Dart/Flutter 10-Pack Lens Audit, main `34193cc`

Date: 2026-12-05 (tracks ran 2026-12-05 ~05:30–05:54 UTC). Coordinator + 5 parallel
read-only tracks (UI/layouts + frame telemetry; sealed/patterns/records + state;
go_router/adaptive + web; Drift/offline/files; testing/goldens/CI). Read-only; no
edits, no commits, no PRs. Local worktree `~/workspace/recovery-prs/audit-10pack-main`
(detached HEAD at `34193cc`, clean).

Handbook applied: `~/workspace/research_notes/dart-flutter-master-handbook-notes.md`
(1,134 lines, Dart/Flutter Complete 10-Pack). Packs 1–3 unchanged; Pack 4 frame
telemetry (§21), Pack 5 sealed/patterns/records (§22), Pack 6 go_router/adaptive (§23),
Pack 7 offline/Drift/files (§24), Pack 8 Pigeon/FFI/heavy-op guards (§25), Pack 9
testing/goldens/CI (§26), Pack 10 revised gallery/decoder (§27). §28 retains the
4-pack's 18-widget gallery + T1–T3 templates; §30 per-repo fit used (Recovery:
Pack 1, Pack 4, Pack 6, Pack 9; Pack 8's FFI row has no fit here — web, no native
bridges — the applicable Pack 8 content is the HeavyOpGuard pattern, X-M2).

## Baseline — main moved during this audit

- **Audited head: `34193cc`** ("Text-scale matrix extension + pink contrast gate
  (UI/UX 13) (#77)"). All findings were verified against that head.
- **Main moved while the tracks ran: now `bdb9fa3`.** PR #94 (W1 web branding,
  `967f6a2`) and PR #95 (W2 orientation record, `bdb9fa3`) merged after dispatch.
  The web-shell findings in this report were true at `34193cc` and are now closed
  on main; they are recorded as baseline facts, not open items.
- **D1–D4 wiring now exists as open draft PRs** (separate coordinator, after
  Glenn's "wire it up, fully" call): #96 (D3 tickets), #97 (D1 cooperative quests),
  #99 (D2 journal labels), #100 (D4 companion guide). None are merged. #98 is the
  Dart/Flutter 10-pack handbook-docs PR. #54 (SQLCipher) and #56 (manifest
  permissions) stay open, device-gated. #4 never merges. #85 handbooks docs.
- **Corrections to track reports (verified by the coordinator):** Track 1 stated
  D1–D4 wiring commits (`a9b1c2f`, `20322e9`, `aa1a7c1`) and #94/#95 merges
  (`967f6a2`, `bdb9fa3`) were "already in this baseline's history" — wrong.
  The D1–D4 commits exist only on unmerged draft branches (verified: none is an
  ancestor of `origin/main`); #94/#95 merged after this audit's dispatch.
  Count corrections: `SharedPreferences.getInstance()` 138 sites (track said 139);
  `pumpAndSettle` 55 sites (track said 57); `test(` 819 occurrences (track said 818).
  All other headline file:line claims were re-verified by the coordinator with
  independent greps/reads at `34193cc` (see "Phoenix spot-verification" below).

## (a) Verdict — NOT RECONCILED under this lens

**19 new MAJORs + 20 new minors + 3 carried-forward items (1 MAJOR + 2 minor).**
The Dec 4 reconciliation stands complete — this is a NEW lens on the reconciled
codebase, not a reopening of closed items. No Dec 4 finding is re-filed as new;
the only Dec 4 items surfacing here are the three explicitly marked CARRIED
FORWARD, verified still present at `34193cc`.

The sharpest items: **X-M1 — GGUF inference is dead in prod** (a whole feature
silently dead, the one finding in the Dec-4 class: `loadModel` has never been
called from `lib/` in any commit); **X-M2 — no single-slot heavy-op guard**
(two GGUF downloads can overlap on the same `.tmp` path; download/inference/PDF
all run at once on a 4 GB phone); **CF-1 — SOS safety plan still plaintext in
SharedPreferences** (carried forward; health-sensitive free text with an encrypted
alternative already built). The performance cluster (X-M3/X-M4/X-M5/X-M7/X-M13
plus the main-isolate work in x-m12) is real in code but **entirely unquantified**
— frame telemetry is zero (X-M6), so no perf claim in this report has a number
behind it. The decision-grade items (X-M9 go_router, X-M14 sealed migration,
X-M12 splash adoption) are migrations, not bugs, and need Glenn's call.

No Flutter/Dart SDK exists on this VM; everything below is code reading. Anything
needing a device, emulator, or CI run is in §(d), not in the findings.

## (b) Findings

### MAJOR — new (19)

**X-M1. GGUF inference is dead in prod: `loadModel` is never called outside tests.**
`lib/services/gguf_inference_service.dart:30-56` — `loadModel` is the only setter
of `_isLoaded = true` (`:47`); `generate()` returns `null` immediately when
`!_isLoaded` (`:67`). The only production caller of `generate()` is
`lib/screens/chatbot_screen.dart:192-200`, which calls it with no preceding
`loadModel`. Repo-wide grep at `34193cc` plus `git log -S
"GgufInferenceService.loadModel" -- lib/` (empty — no commit has ever called it
from `lib/`; the only caller is `test/gguf_services_test.dart:405`). The landing
commit (`7b5320e`) wired `generate()` with only the comment "if loaded". So the
whole "deeper chat" path silently falls through to TFLite/scripted coach on every
message, forever, with no log distinguishing "model not loaded" from "generation
failed". Handbook rule: Pack 5 §22 state machine — a state with no entering
transition is dead. → Plan P1.

**X-M2. No single-slot heavy-op guard: two GGUF downloads can overlap, and
download / inference / PDF can all run at once.** Two independent download call
sites with independent flags — `lib/screens/chatbot_screen.dart:89-110`
(`_isDownloading` / `_downloadCancelled`, `downloadModel` at `:98`) and
`lib/screens/settings_screen.dart:187-202` (`_ggufDownloading` /
`_ggufDownloadCancelled`, `:194`). `GgufModelService.downloadModel`
(`lib/services/gguf_model_service.dart:518-`) has no `_inFlight` / `_downloading`
guard, and both call sites write the same `${model.id}.gguf.tmp` path (`:543`) —
concurrent writes interleave and SHA-256 verification then fails (or worse,
passes on a mixed file). Shared mutable `static String? lastDownloadError`
(`:321`) is clobbered by whichever download finishes last. Separately,
`GgufInferenceService` has only a per-service `static bool _busy`
(`gguf_inference_service.dart:24`), `PdfAcquirer` only its own
`CancellationToken` (`lib/core/resources/pdf_acquirer.dart:16-27`), and nothing
sees the others — a 2.7 GB download + GGUF generation + a PDF fetch can overlap
on a 4 GB Moto G. Latent race on top: `loadModel` (`:31-40`) calls `unload()`
unconditionally and never checks `_busy`, so once X-M1 is fixed, loading during
generation disposes the native context mid-generation — the file's own comment
(`:72-76`) documents this as a native use-after-free. Handbook rule: Pack 8 §25a
HeavyOpGuard pattern (book pattern, not a Flutter API — single-slot
`runExclusive` + `cancelCurrent`). → Plan P2.

**X-M3. Full-screen `Opacity` saveLayer on every Ken Burns frame, on every
`ThemedBackground` screen.** `lib/widgets/themed_background.dart:179` —
`Opacity(opacity: artOpacity, child: Transform.scale(child: Image.asset(...)))`,
opacity 0.34–0.88, never 1.0 (`:160,244-247`), over a 768×1376 JPEG
(`bg_celestial_dawn.jpg` / `bg_celestial_night.jpg`). The artwork stack is then
wrapped in a second `AnimatedBuilder` driving a 28 s Ken Burns `Transform.scale`
(`:195-232`), and the aurora layer is a third `AnimatedBuilder` →
`CustomPaint(HorizonAuroraPainter)` on the same controller. While Ken Burns runs,
every frame re-composites a full-screen `saveLayer` under a transform.
`ThemedBackground` wraps the dashboard path tab, constellation, pet home and most
screens — app-wide, not one screen. Second live instance, same rule:
`lib/widgets/avatar_visual_layer.dart:367` — static `Opacity(opacity: 0.9, …)`
wrapping a looping mood `Lottie`; the Lottie animates underneath, so the
saveLayer re-composites every Lottie frame. Handbook rule: Pack 1 §13 — `Opacity`
forces a `saveLayer` per frame; paint alpha into the layer instead (the same
class #55 fixed for footprints). → Plan P3.

**X-M4. Constellation 3D drag is per-pointer-event `setState` rebuilding the
whole canvas, with per-node `TextPainter.layout()` per paint.**
`lib/screens/constellation_canvas_3d.dart:155-161` — `onPanUpdate` calls
`setState(() { _yaw += …; _pitch += …; })`, rebuilding the entire widget
including `CustomPaint` and re-running `Constellation3DPainter.paint`, which
allocates a fresh `TextPainter` + `layout()` per node per paint (`:339-354`). No
`RepaintBoundary` anywhere on this path, and no painter in `lib/` uses
`super(repaint: …)` (zero hits repo-wide). The 2D canvas has the same shape at
lower rate: `lib/screens/constellation_screen.dart:660-680` — `onScaleUpdate`
`setState`s `_zoom`/`_pan`, rebuilding the whole `Stack` (both `AnimatedBuilder`
canvases, slider row, focus badge). Handbook rule: Pack 1 §7 — painters driven
by a listenable (`super(repaint: notifier)` / `ValueNotifier`), wrapped in
`RepaintBoundary`, never `setState` per frame/gesture event. → Plan P4 (folds
x-m5, x-m6, and the zero-`RepaintBoundary` systemic).

**X-M5. Off-screen tabs keep ticking under `IndexedStack` (admitted in-code).**
`lib/screens/dashboard_screen.dart:850-853` — comment: "a live Lottie aura or
animated painter keeps ticking while off-screen. The tree is not built twice …
which is the cost we are paying instead." `IndexedStack` (`:868`) keeps all four
destinations alive: companion tab = `PetHomeScreen` (avatar Lottie auras +
`GameSpriteStage` tickers + celebration controller), path tab = `ThemedBackground`
Ken Burns 28 s loop, constellation twinkle 4 s loop. No `TickerMode`,
`VisibilityDetector`, or `AutomaticKeepAlive` gating anywhere in `lib/` (zero
hits). Handbook rule: Pack 1 — don't pay frame budget for off-screen animation;
gate tickers on visibility. → Plan P5.

**X-M6. Frame telemetry: zero (Pack 4 headline — measurement gap, not a defect).**
Grep across `lib/`, `test/`, `android/`, `ios/`, `.github/` for
`addTimingsCallback`, `FrameTiming`, `Timeline.timeSync`: zero hits. No
`PaintingBinding.instance.imageCache.maximumSizeBytes` cap anywhere (`main.dart`
sets no image-cache limit). No `--trace-skia` or `--enable-impeller` flags cited
anywhere in repo/docs/workflows — correctly absent (`--trace-skia` is legacy,
Perfetto is current; `--enable-impeller` is a no-op), so no stale-flag cleanup
needed. Handbook rule: Pack 4 §21 — frame telemetry is the precondition for every
other perf claim in this report (X-M3/X-M4/X-M5/X-M7/X-M13 are all unquantified
until measured). Use the notes' corrected snippet form (one-line `dev.log`, NOT
the book's broken two-line string literal). → Plan P6.

**X-M7. Drift database opens on the main isolate, not a background isolate.**
`lib/database/recovery_database.dart:1389-1392` — `LazyDatabase(() async { …
getApplicationDocumentsDirectory() … File(p.join(…)) … })`; `:1464` —
`NativeDatabase(file, setup: …)` directly. Zero hits for `createInBackground`,
`Isolate`, or `compute(` anywhere in `lib/`. `LazyDatabase` only defers the
*open*; every query still executes on the UI isolate. This is the one handbook
rule in the brief with no conforming code path at all. Verified present, not a
finding: `PRAGMA journal_mode = WAL` **is** set (`:1482`), with `synchronous =
NORMAL`, `busy_timeout = 5000`, `cache_size = -64000` (`:1483-1485`), pinned by
`test/database_pragmas_test.dart:33,65-67`. Handbook rule: Pack 7 §24 — Drift on
a background isolate: `NativeDatabase.createInBackground(file, setup: …)` with
WAL. → Plan P7.

**X-M8. Atomic writes: two persistent writers still write directly to the final
path.** `lib/screens/custom_workbook_screen.dart:90` — `await
srcFile.copy(destPath)` where `destPath = p.join(dir, p.basename(srcPath))`
(`:88-89`). Direct copy onto the final path: a kill/crash mid-copy leaves a
truncated PDF *overwriting* any same-named good import, with no checksum and no
backup. This is the only `File.copy` in `lib/`.
`lib/services/map_tile_cache.dart:118` — `await file.writeAsBytes(res.bodyBytes,
flush: true)` directly to `_tileFile(layerDir, z, x, y)` (`:83-84`). A crash
mid-write leaves a corrupt tile that the cache then serves as valid — no
checksum/size validation on the read path was found. Compliant patterns in the
same tree (for the fix to copy): GGUF download streams to `.gguf.tmp`, SHA-256
verifies, then `tmpFile.rename(file.path)`
(`lib/services/gguf_model_service.dart:543,617-618`); PDF import writes `.part`
then `partial.rename(complete.path)`
(`lib/core/resources/pdf_acquirer.dart:197-217`); meeting cache `_writeCacheBlob`
writes `meetings.json.tmp` with `flush: true`, deletes the target, then renames
(`lib/services/meeting_finder_service.dart:945-949`). Handbook rule: Pack 7 §24 /
Pack 3 §17 — atomic writes: `.tmp` + `flush: true` + `rename()`, never write
directly to the final path. → Plan P8 (folds x-m19 share PNGs).

**X-M9. No declarative routing; no deep links anywhere (go_router migration
decision, effort L).** `go_router`: absent — zero hits in `lib/`,
`pubspec.yaml`, `pubspec.lock`, `web/`, `AndroidManifest.xml`. No
`uni_links`/`app_links` either. `lib/main.dart:130-140`: plain
`MaterialApp(navigatorKey: appNavigatorKey, home: SplashScreen(...))` — no
`routes`, no `onGenerateRoute`, no router. `lib/core/app_navigator.dart:10`:
`appNavigatorKey` is a bare `GlobalKey<NavigatorState>`; its only consumer is
`main.dart:134`. Nothing routes through it — no deep-link handler, no
notification-tap navigation (zero `onDidReceiveNotificationResponse` hits).
**44 `Navigator.push` sites / 42 `MaterialPageRoute`** across 15 files — all
navigation is imperative. `android/app/src/main/AndroidManifest.xml`:
`MainActivity` has only the `MAIN`/`LAUNCHER` intent-filter; no `ACTION_VIEW` /
deep-link filter. The app already has shareable things with no address — a live
meeting in Meeting Finder, a literature/PDF resource, a fellowship/sponsor link,
a journal chronicle export. Today a sponsor cannot send "open this meeting" as a
link; on web there is no URL at all (single `home:` route). The `IndexedStack`
shell means the migration can keep the existing tab-state behavior by mapping
the 4 `DashboardDestination`s onto a `StatefulShellRoute.indexedStack` — the
shell is already shaped for it. **This is a MIGRATION DECISION, not a bug.**
Caveat (verified, not assumed): the web deep-link value is conditional on web
viability, which could not be established from code — no `flutter build web`
reference in `README.md`, `SESSION_HANDOFF.md`, or `blueprints/`, and the stack
is Android-first (SQLCipher via `sqlcipher_flutter_libs`, committed `jniLibs`
`.so` files). A web build attempt on an SDK machine is a precondition, not part
of this finding. Handbook rule: Pack 6 §23 + §30 Recovery fit — web deep links.
→ Plan P9.

**X-M10. No width-adaptive navigation: `NavigationBar` at every width, no
`NavigationRail`, no breakpoints.** `lib/screens/dashboard_screen.dart:876-902`
— `bottomNavigationBar: NavigationBar(...)` unconditional; zero
`NavigationRail`, zero `MediaQuery.sizeOf`, zero breakpoint constants in `lib/`.
Dashboard tabs are full-width `SingleChildScrollView` + `Column` with
`EdgeInsets.all(16.0)` and no `maxWidth` cap (`_buildPathTab` `:947`,
`_buildLibraryTab` `:1142`). On a web-desktop or tablet window the bottom bar
sits under a full-bleed single column — the exact gap the handbook rule exists
for. Handbook rule: Pack 1 §2 / Pack 6 §23b — `MediaQuery.sizeOf(context)`
breakpoints (<600dp `NavigationBar`, ≥600dp `NavigationRail`). → Plan P10.

**X-M11. Meeting Finder is map-OR-list, never side-by-side (wide-screen layout
gap).** `lib/screens/meeting_map_screen.dart:1936-1940` — `body: _showMapView ?
_buildMap(liveCount, visible) : _buildList(now, visible)`, toggled by the AppBar
button at `:1926-1935`. On a ≥600dp window the map and the meeting list could sit
side-by-side (list rail + map), the standard tablet/desktop meeting-finder
layout; today the user toggles and loses context either way. → Plan P11.

**X-M12. Splash hold is unmanaged: no `flutter_native_splash`, long pre-`runApp`
awaits, then a fixed 1.8 s in-app splash.** `pubspec.yaml` has no
`flutter_native_splash` dependency; `lib/main.dart:31` calls
`WidgetsFlutterBinding.ensureInitialized()` with no preserve/remove; `main()`
then awaits `HardwareTierService`, `AppMotion`, `PrivacyCapabilityService`,
Firebase init (8 s timeout, `main.dart:47`), SOS/gentle-reminder init (4 s
timeouts each) and the step counter before `runApp` (`main.dart:105`). Only then
does `SplashScreen` add a fixed `bootDelay = 1800 ms`
(`lib/screens/splash_screen.dart:28-31`) plus up to a 15 s onboarding-provider
timeout (`splash_screen.dart:118-122`). Mitigating fact, verified: native launch
drawables exist — `android/app/src/main/res/drawable/launch_background.xml`
(gradient + launcher-foreground bitmap) and
`ios/Runner/Base.lproj/LaunchScreen.storyboard` — so the risk is an extended
unmanaged gradient dwell / double-splash handoff, not a white flash. Handbook
rule: Pack 1 §1 — `flutter_native_splash` holds the launch logo until init.
→ Plan P12 (adoption — Glenn's call).

**X-M13. Future-in-build recurrence: journal list re-decrypts every row on every
rebuild.** `lib/screens/journal_screen.dart:637-639` creates
`_decryptContent(entry.contentEncrypted)` **inline in `build()`** and hands the
fresh future to `_EntryText` (`:780-810`), a `StatelessWidget` whose
`FutureBuilder` takes the future as a constructor arg. Every rebuild of the
journal list re-runs AES-GCM decryption per visible row on the main isolate, and
the `FutureBuilder`'s waiting branch shows a `CircularProgressIndicator` — i.e.
a spinner flash per row per rebuild. Same defect class as #73, new site (not one
of the 6 fixed sites). Handbook rule: Pack 3 §14–16 (cache futures in
`initState`); Pack 5 §22 (per-row crypto is heavy main-isolate work — see x-m12).
→ Plan P13.

**X-M14. Sealed-state migration: zero sealed classes across ~60 enums and a
dozen ad-hoc state machines (decision-grade, effort L).** `grep -rn "sealed
class" lib/` = zero. State is carried as bare enums + `if`/`switch` chains with
no exhaustiveness enforcement. Machines that should be sealed (verified
present): `BattlePhase` + `BattleState`
(`lib/features/game/domain/battle_state.dart:11-18, :145-149` — `isTerminal` is a
hand-maintained 4-way `||`, a 5th terminal phase would silently escape it);
`ExchangeStage` (`lib/screens/fellowship_sync_screen.dart:25`, switches at :202,
:230, :546 — exhaustive today only by discipline); `DownloadState`
(`lib/services/gguf_model_service.dart:68` — dead, see x-m9);
`CoachPromptKind`/`CoachPromptState`
(`lib/features/coach/domain/coach_prompt_state.dart:24, :45`); `QuestStatus`
(`lib/features/quests/domain/quest_instance.dart:10` — includes dead `paused`);
`CircleOutboxStatus` (`lib/features/circle/domain/circle_event.dart:16` —
includes dead `failed`); `JournalPinStatus` → `_JournalGate`
(`lib/screens/journal_screen.dart:34, :97` — the `switch (_gate)` at `:114` has
a `default: break` that defeats exhaustiveness checking); `TicketStatus` +
`TicketFsm` (`lib/features/tickets/domain/ticket_fsm.dart:12` — the one
well-built machine: explicit `_allowed` transition map; use it as the template);
`CircleConnectionStatus`/`RemoteDeliveryStatus`
(`lib/services/community_feed_service.dart:49-58`); `WeatherStatus`
(`lib/services/weather_service.dart:18`). Handbook rule: Pack 5 §22 `sealed
class` UI states + exhaustive `switch` (no forgotten branch). **D1–D4
interaction:** a sealed migration touches the same files any wiring work would
(battle, coach, fellowship sync, GGUF, sync/outbox) — coordinate with the D1–D4
coordinator (open drafts #96/#97/#99/#100) and do not land until the D1–D4 file
list is known. → Plan P14 (folds x-m10 extension types, x-m11 Records).

**X-M15. CI static gate runs `flutter analyze` without `--fatal-infos`; lints
are stock recommended only.** `.github/workflows/cmake-multi-platform.yml:52` —
`run: flutter analyze --no-pub`. `analysis_options.yaml` is `include:
package:flutter_lints/flutter.yaml` with `flutter_lints: ^6.0.0`
(`pubspec.yaml`), the entire `rules:` section commented-out defaults, and no
`analyzer.errors` fatal map. Handbook rule: Pack 9 §26, layer 1 — static gate is
`flutter analyze --fatal-infos`. → Plan P15. Cannot verify from this VM whether
`--fatal-infos` passes today (see §(d)).

**X-M16. `pumpAndSettle()` still used on screens whose loading state runs a
repeating animation; the bounded-pump pattern is applied inconsistently.**
`AppScreenLoader` (`lib/widgets/app_primitives.dart:534-574`) mounts
`AppLoadingState` (3 s pulse, `_pulse.repeat(reverse: true)` at `:304`) and
shimmer skeletons (`_shimmer.repeat()` at `:426`). Both repeat unless
reduce-motion or low-end tier, so `pumpAndSettle` on a loader-bearing screen
only settles because the async load happens to complete and unmount the loader
mid-settle. Live call sites on loader-bearing screens:
`test/rea_phase3_tactical_playbook_test.dart:79`,
`test/rea_phase5_resilience_vignettes_test.dart:108`,
`test/rea_phase6_lantern_walk_test.dart:89`,
`test/splash_and_ui_polish_test.dart:145,157,163`,
`test/gguf_download_cancel_test.dart:356,360`,
`test/navigator/meeting_map_screen_walking_correction_test.dart:265,275`. The
pattern exists and works elsewhere:
`test/avatar_dresser_text_scale_test.dart:91-96` documents the bounded-pump
workaround; same discipline in `test/rea_phase2_daily_scenarios_test.dart:108`,
`test/rea_phase4_codex_and_surge_test.dart:119`,
`test/dashboard_navigation_test.dart:210-213`, `test/theme_matrix_test.dart:296-298`,
`test/game/battle_accessibility_test.dart:97-98`; 17 test files use bounded
`pump(Duration)`. 55 `pumpAndSettle` call sites total (coordinator count; track
said 57) across 20 files. **CARRIED-FORWARD half:** the REA phase 3/5/6 sites
are the incomplete follow-through of the Dec 4 M22 fix — phase 2/4 were
converted to bounded pumps, phase 3/5/6 were not. Handbook rule: Pack 9 §26
layer 2 + §27b decoder row 13. → Plan P16.

**X-M17. Zero visual goldens; no golden infrastructure at all.** `grep -rn
matchesGoldenFile test lib` → 0 hits. No `test/goldens/` directory. The only
golden-like artifact is intent-classification goldens
(`test/intent_goldens.jsonl`, 20 rows, exercised by
`test/intent_goldens_test.dart`) — text→intent, not pixels. Top golden
candidates (real screens, verified in code): `SettingsScreen` (palette/theme
matrix; `test/theme_matrix_test.dart:342-371` already pumps
`DailyReflectionScreen`, `GratitudeEntryScreen`, `WellnessCheckInScreen`,
`SobrietyCounterScreen` at 1.0×/2.0× but asserts overflow only — the harness is
half-built); `AvatarDresserScreen` + `AvatarVisualLayer` (Lottie aura/mood loops
at `:46-57`) — the app's most visual surface; `DashboardScreen` / `SkyCrown` +
`dashboard_cards.dart`; `ConstellationScreen` (twinkle canvas,
`_twinkleController.repeat()` at `:583`) and `SplashScreen`. Handbook rule: Pack
9 §26 layer 3 — golden diff via `matchesGoldenFile`. → Plan P17.

**X-M18. No coverage gate, and the pyramid is unit-heavy with shipped crisis
screens untested.** Workflow `:58` is `flutter test --no-pub` — no `--coverage`,
and zero `coverage`/`lcov`/`codecov` hits anywhere in `.github/workflows/`.
Shape: 106 test files; 65 files contain zero `testWidgets` (verified by the
coordinator's own loop); 819 `test(` vs 201 `testWidgets(` occurrences
(coordinator counts). **Zero widget-test coverage for shipped, reachable
screens** (class name absent from `test/`; reachability verified):
`CravingUrgeScreen` — zero hits; reachable from
`lib/widgets/sos_hub_sheet.dart:243`; runs a 6 s repeating wave controller
(`lib/screens/craving_urge_screen.dart:89,120`) — a crisis screen with a
repeating animation and no widget test is the worst gap in this list.
`RelapsePlanScreen` — zero hits; reachable from `sos_hub_sheet.dart:256`.
`HarmReductionScreen` — only an enum assertion mentions it
(`test/progression_and_clinical_features_test.dart:237`,
`CoachActionType.openHarmReduction`); reachable from
`lib/screens/dashboard_screen.dart:510,1367`,
`lib/screens/chatbot_screen.dart:431`, `sos_hub_sheet.dart:283`.
`CustomWorkbookScreen` — zero hits; reachable from
`lib/screens/literature_library_screen.dart:139`. `SponsorModeScreen` — zero
hits; reachable from `lib/screens/settings_screen.dart:1205,1272`.
`SeventhTraditionScreen` — only a null-URL fixture assertion
(`test/meeting_finder_service_test.dart:45`); reachable from
`dashboard_screen.dart:1130`, `settings_screen.dart:1722`.
`FellowshipSyncScreen` — zero widget tests (4 test mentions are
handshake/attestation/schema service tests); reachable from
`dashboard_screen.dart:1106` ("Fellowship Handshake" tile); constructs
`MobileScannerController` directly in-screen (see x-m20). `SosHubSheet` itself
(`lib/widgets/sos_hub_sheet.dart`) — zero test mentions; reachable from
`dashboard_screen.dart:725`, `chatbot_screen.dart:180,256,347`,
`community_feed_screen.dart:582`, `craving_urge_screen.dart:254`. Only the
`SosTile` button is tested (`test/dashboard_cards_test.dart:125-170`, tap-count
only) — never the sheet it opens. Handbook rule: Pack 9 §26 layer 2 —
unit/widget pyramid with mock bridges; every shipped screen needs widget
coverage. → Plan P18 (two PRs: coverage gate ratchet + SOS-cluster widget
tests).

**X-M19. No release gate, no `integration_test/`, no device-perf harness.** The
only build in CI is `flutter build apk --debug --no-pub`
(`.github/workflows/cmake-multi-platform.yml:107`, plus `--config-only` at
`:102`). Zero hits for `--release`, `build appbundle`, `--obfuscate`, or
`--split-debug-info` anywhere in `.github/workflows/`. The workflow's own
trailing comment admits: "This CI does not build a signed release, deploy
Firestore rules, or prove on-device behavior." `fastlane/Fastfile:8-9` states
there is deliberately no `build` lane (upload/promote lanes only, expecting a
pre-built AAB). `integration_test/` does not exist; `traceAction` → 0 hits in
`lib/`, `test/`, `tools/`. (The Kotlin `lintVitalRelease` row does NOT apply to
Flutter — not filed.) Handbook rule: Pack 9 §26 layer 4 — device perf via
`traceAction()`, p95 frame JSON; Pack 3 §19–20 release gate. → Plan P19.

### Carried forward — Dec 4 items verified still present (3)

**CF-1 (MAJOR). SOS sponsor phone / safety plan / custom help phone still
plaintext in SharedPreferences.** `lib/services/sos_notification_service.dart:15,
16, 18` — `prefSponsor = 'sos_sponsor_phone'`, `prefCustom =
'sos_custom_help_phone'`, `prefSafetyPlan = 'sos_safety_plan'`;
`getStoredSettings()` (`:53–62`) reads all three from
`SharedPreferences.getInstance()`. Writers:
`lib/screens/onboarding_screen.dart:230–235` (`setString(prefSponsor,
sponsorPhone)`); `lib/screens/settings_screen.dart:1821–1823` (`setString` for
all three on "Save SOS Contacts"). Readers: `lib/widgets/sos_hub_sheet.dart:78–88`,
`lib/screens/settings_screen.dart:130–139`, `lib/main.dart:80–85` (boot restore
via `getStoredSettings()`). The safety plan is free-text health content
(triggers, warning signs, coping actions), not just a phone number. A second,
encrypted copy already exists: `RelapsePlanScreen._savePlan`
(`lib/screens/relapse_plan_screen.dart:73–84`) writes via
`EncryptedWorksheetService.saveRelapsePlan` (`relapse_safety_plan_v1`,
`lib/services/encrypted_worksheet_service.dart:127`), so the plaintext prefs
copy is both exposed and divergent from the encrypted source of truth. Sponsor
phone is likewise duplicated: Drift `profiles.sponsor_phone`
(`recovery_database.dart:31`, inside the SQLCipher DB) vs plaintext prefs, with
Settings preferring prefs (`settings_screen.dart:130–133`). Contrast: the
sponsor *pairing code* was moved by #60 —
`lib/services/sponsor_link_service.dart:114–121` documents the move to
`flutter_secure_storage`, `:282`/`:330` write to `_secure`, and
`registerSponsor` deletes the legacy prefs entry (`:284–286`). The SOS trio was
never given the same treatment. No `token`/`password`/`api_key`/`secret` values
were found in any prefs write (grep clean). Handbook rule: Pack 7 §24 / Pack 3
§17 — secrets and sensitive personal data in `flutter_secure_storage`, never
plaintext `SharedPreferences`. → Plan P20.

**CF-2 (minor). `screenFor` default → Journal misroute.**
`lib/screens/dashboard_screen.dart:489-520`, `default:` at `:513-514` returns
`JournalScreen`. Dec 4 minor, still verbatim at `34193cc`. Reachability: the
tool pool is 8 names (`lib/screens/onboarding_screen.dart:124-133`), all covered
or explicitly excluded from the loop (`dashboard_screen.dart:580`), and the 4
extra cases (`Urge Coping Tools`, `Relapse Safety Plan`, `Harm Reduction &
PAWS`, `Worksheets & CBT`) have no producer in the pool — so today the default
fires only for a stale/renamed value persisted in `profile.selectedValues`. But
when it fires, the user asked for X and silently gets the Journal — the exact
misroute class the Dec 4 audit flagged. → Plan P29a.

**CF-3 (minor). CI actions still tag-pinned.** `.github/workflows/cmake-multi-
platform.yml:27,79` `actions/checkout@v4`; `:29,81` `actions/setup-java@v4`;
`:34,86` `subosito/flutter-action@v2`;
`.github/workflows/prune-merged-pr-branches.yml:29`
`actions/github-script@v7`. Zero SHA pins anywhere in `.github/workflows/`. The
Dec 4 graphics/CI audit filed this as G3-3 and Q5 recorded it as needing Glenn's
SHA-vs-tag decision. That decision has not landed in this baseline, so it is
carried forward, not a new discovery. → Plan P29b (Glenn's call first).

### Minor — new (20)

**x-m1. Image decoding: no cache cap, full-res decodes, no `cacheWidth` /
`ResizeImage`.** No `maximumSizeBytes` setting in `lib/main.dart` (default
image-cache cap applies: 100 MB / 1000 images). The only two `Image.asset` call
sites decode full-res: `lib/widgets/themed_background.dart:183` (768×1376
background, `BoxFit.cover`, on every `ThemedBackground` screen) and
`lib/widgets/celestial_artwork.dart:109` (`app_icon_circle.png`, 1024×1024,
inside a `ClipOval` in a 6 s `AnimatedBuilder` — only when `useRasterCore:
true`, default `false`). `lib/services/map_tile_cache.dart:253-269` calls
`ui.instantiateImageCodec(bytes)` with no `targetWidth`/`targetHeight` (tiles
are ~256 px so low risk, but the decode is unbounded by contract).
`lib/widgets/game_sprite_stage.dart:232-247,253-269` decodes the 1024×1024
sprite atlases full-res via `instantiateImageCodec` with no target size, into
an unbounded static `_atlasCache` (3 atlases in practice, so bounded by
content, not by code). → Plan P21.

**x-m2. `MediaQuery.of(context)` size subscriptions that should be `sizeOf` (4
sites).** `lib/screens/chatbot_screen.dart:518` (`size.width * 0.78` bubble
cap), `lib/screens/community_feed_screen.dart:1039` (`size.height * 0.7` dialog
cap), `lib/screens/meeting_map_screen.dart:2648` (`size.width - 120` chip cap),
`lib/widgets/companion_guide_overlay.dart:178` (`size` read inside the per-drag-
event `setState` at `:174-186`). `sizeOf` subscribes only to window size; these
rebuild on any metric change (keyboard, insets, text scale). Verified clean, NOT
filed: the 4 `viewInsets` sites genuinely need the full subscription (`sizeOf`
doesn't cover insets): `community_feed_screen.dart:371`,
`journal_screen.dart:370`, `meeting_map_screen.dart:1315`,
`skill_tree_modal.dart:169`. → Plan P22.

**x-m3. `showModalBottomSheet(showDragHandle: true)` missing at all ~20 call
sites.** `grep -c showDragHandle lib/` = 0; call sites include
`lib/screens/community_feed_screen.dart:357,523`,
`lib/screens/dashboard_screen.dart:261,552,987,1385`,
`lib/screens/meeting_map_screen.dart:805,1054,1302,1417,1542,1614`,
`lib/widgets/sos_hub_sheet.dart:45` (all use `isScrollControlled: true` +
rounded-top shape, so the handle is the only missing affordance). → Plan P22.

**x-m4. Legacy `DropdownButton` (single site) while `SegmentedButton` is already
adopted.** `lib/screens/sober_housing_locator.dart:383` —
`DropdownButton<String>` with `DropdownMenuItem`s. `DropdownMenu<T>` is used
nowhere; `SegmentedButton` is already adopted at
`lib/screens/daily_scenario_screen.dart:194` and
`lib/screens/pet_trials_screen.dart:696`. → Plan P22.

**x-m5. Remaining drag/event-rate `setState` sites (not continuous per-frame,
but same fix shape as X-M4).** `lib/widgets/wellness_wheel_widget.dart:141` —
`onPanUpdate` → `_updateScoreFromOffset` (`:100-115`) calls `setState` **and**
`widget.onScoresChanged` (parent rebuild) per drag event;
`lib/widgets/companion_guide_overlay.dart:174-186` — `_handleDragUpdate`
`setState`s the bubble position per pan event;
`lib/screens/pet_trials_screen.dart:265-272` (`_spawnPop`: 3 `setState`s per pop
at 0/40/900 ms) + `:291-293` (`_doLunge` pair) + `:434,452` (bare `setState(()
{})` after turn resolution) — event-rate, each rebuilding the whole battle
screen. The 1-second timers are **not** per-frame and are fine as-is:
`craving_urge_screen.dart:122`, `grounding_screen.dart:114,141`,
`walk_tracking_dialog.dart:38`, and `sobriety_counter_screen.dart:140` already
uses the good pattern (`ValueNotifier` + `ValueListenableBuilder`, `:125,678`).
→ Fold into Plan P4.

**x-m6. Per-paint allocations in hot painters.**
`lib/screens/constellation_screen.dart:992-1012` (`_StarFieldPainter.paint`
allocates `math.Random(42)` + 160 `nextDouble()` calls per frame on a 4 s loop);
`lib/widgets/celestial_artwork.dart:371-440` (`HorizonAuroraPainter.paint`
allocates a `Path`, a `LinearGradient` shader and `Random(42)` per paint on the
28 s Ken Burns loop); `lib/screens/constellation_screen.dart:950-965` (2D
painter allocates a fresh `Path` per branch edge per paint, plus per-star
`Paint` + `MaskFilter.blur` glow `Paint`s); `lib/widgets/trial_monster_painter.dart`
allocates `Paint()`s per shape per paint (breathing painter,
`AnimatedBuilder`-driven so bounded — lowest priority). → Fold into Plan P4.

**x-m7. Same silent-default class, new instances: legacy quest + ORS maneuvers
+ fellowship directory.** (a) `lib/features/quests/data/quest_catalog.dart:138-153`
— `resolveLegacy` `default:` returns `dailyGrounding` for *any* unknown legacy
id (including `'walk'`, which falls through to the same arm). (b)
`lib/features/navigator/application/street_route_provider.dart:415-440` —
`_mapOrsManeuverType` handles ORS types 0–6, 10, 11; everything else
(roundabout enter/exit, U-turn, keep-left/right per the ORS step-type table)
hits `default: continueStraight`. The step's text instruction is preserved
(`stepInst`, `:368`), so the user-visible defect is the maneuver icon/type — a
roundabout or U-turn rendered as "continue straight" in
`StreetRoutePreviewSheet`. Same pattern in
`lib/features/navigator/domain/street_route.dart:47-78` (`fromValhallaType`
`default:` → `continueStraight`). (c)
`lib/data/meeting_directories.dart:238-251` — `forFellowship` `default:`
returns `[]` for an unknown fellowship string: silent empty directory, no
error. → Plan P23.

**x-m8. Silent `orElse` defaults that resurrect or misroute state.**
`lib/data/worksheets_registry.dart:153-154` `byId` → `all.first` (unknown
worksheet id shows the *first* worksheet's content);
`lib/services/recovery_pet_service.dart:268-269` `PetSpecies.byId` → `all.first`
(unknown species id renders the wrong pet form);
`lib/features/game/domain/battle_state.dart:224-230` corrupt `phase` →
`BattlePhase.playerTurn` (a terminal session with a corrupt phase string reloads
as in-progress); `lib/features/quests/domain/quest_instance.dart:95` →
`QuestStatus.active`; `lib/features/tickets/application/ticket_service.dart:120`
→ `TicketStatus.faq`; `lib/features/circle/data/circle_sync_coordinator.dart:198-203`
unknown event → `postCreate`, unknown status → `localDraft` (and `localDraft`
is never replayed, so a corrupted `queued` row silently becomes
unpublishable); `lib/services/meeting_finder_service.dart:111` →
`RecoveryFellowship.other`; `lib/services/gguf_model_service.dart:216, :291` →
`avail.first` / `models.first`. → Plan P23.

**x-m9. Dead states / dead API (state machines with unreachable values).**
`QuestStatus.paused` (`quest_instance.dart:15`) is never assigned or read
anywhere in `lib/`. `CircleOutboxStatus.failed` (`circle_event.dart:16`) is
never assigned — only `queued`, `localDraft`, `deleting` are set
(`circle_sync_coordinator.dart:82, :102, :115, :137`); worse, the replay failure
paths (`:270-295`) keep the item `queued`/`deleting` and only stamp
`lastAttemptUtcMs`/`errorMessage`, so a permanently failing item retries
unboundedly on every replay with no backoff or cap. `DownloadState` /
`DownloadProgress` (`gguf_model_service.dart:68-84`) have **zero consumers** —
`downloadModel` reports via its `onProgress` callback instead. → Plan P23
(`failed`: wire a retry cap + backoff + UI surfacing, or delete it).

**x-m10. Stringly-typed ids (extension-type candidates; `extension type` =
zero in repo).** `lib/services/constellation_service.dart:35-38`
`addMilestoneStar(RecoveryDatabase db, String counterLabel, String chipLabel)`
— two positional `String`s; swapping them silently builds a wrong star
id/title (caller `lib/screens/sobriety_counter_screen.dart:271` is correct
today). `lib/database/recovery_database.dart:1136`
`hasRaidDamageReceipt(String raidId, String eventId)` — adjacent same-typed ids
(single caller `lib/services/raid_service.dart:108` is correct today, and
`dealDamageForEvent` at `raid_service.dart:103-108` separates them with an
`int`, which is the safer shape). `lib/screens/journal_screen.dart:240-244`
builds ids by string interpolation (`'journal_${hash}_$bucket'`,
`'action_reward_$entryId'`) with no type distinction between entry/event/action
ids. → Fold into Plan P14 (phase 3).

**x-m11. Records: thin existing use; one real conversion candidate.** Records
*are* used, but only in 4 places: named record in
`lib/core/meeting_radius_logic.dart:104, :131-169` (`(meetings:…, tierLabel:…)`),
positional `(lat, lng)` tuples in `lib/data/meeting_directories.dart:115-129`
and `lib/data/minnesota_pathway_meetings.dart:64-70`, record destructuring in
`lib/screens/journal_screen.dart:423`, and `(String, int)?` in
`lib/screens/weekly_goals_screen.dart:29`. Throwaway-wrapper candidates:
`StreetRouteResult` (`lib/features/navigator/domain/street_route.dart:198-222`
— 4 fields + 3 named constructors, better expressed as a `sealed class` with
`Success`/`Failure`/`Unavailable` subtypes carrying records);
`DownloadProgress` (dead — see x-m9, delete rather than convert);
`RewardResult` (`lib/features/progression/domain/reward_policy.dart:44` — 7
fields with a computed `isSuccess`, keep as a class). → Fold into Plan P14.

**x-m12. Heavy main-isolate work, zero isolates (enumerate; no `Isolate.run` /
`compute` anywhere).** `lib/services/meeting_finder_service.dart:526-548` —
`refresh()` does `utf8.decode(response.bodyBytes)` + `jsonDecode` of the whole
feed + `parseTsmlFeed` loop (`:679+`) on the main isolate;
`lib/services/meeting_finder_service.dart:885-897` — `_cachedMeetings`
`jsonDecode`s a ~1.19 MB cache blob (size documented in the file's own comment
at `:898-904`) on the main isolate (one-shot in `initState` now, but still a
cold-start jank source); `lib/screens/dashboard_screen.dart:1001` +
`lib/core/meeting_radius_logic.dart:90-118` — `sortMeetings` (haversine +
`nextOccurrence` per meeting) runs inside the `FutureBuilder` builder, i.e. on
**every dashboard rebuild**, not just on data change;
`lib/services/data_export_service.dart:67-73` — sequential AES-GCM decrypt of
*all* journals on the main isolate; `lib/screens/daily_reflection_screen.dart:143-151`
— same sequential decrypt loop at load;
`lib/services/map_tile_cache.dart:263-299` — `ui.instantiateImageCodec` per
tile on the main isolate; `lib/widgets/avatar_visual_layer.dart:70-76` —
`LottieComposition.fromByteData` on the main isolate;
`lib/services/coach_tflite_intent_service.dart:118-133` — vocab `loadString` +
line-split parse + `Interpreter.fromAsset` on the main isolate. (GGUF token
generation is native-side via llama.cpp with a cooperative yield every 15
tokens, `gguf_inference_service.dart:93-99` — the least urgent of the set.)
→ Plan P24.

**x-m13. `SelectionArea` absent; decrypted/long-form text is not copy-selectable
on desktop.** Zero `SelectionArea`; only 2 `SelectableText` in the repo. The
actual text-heavy views, verified by reading the code: journal entries —
`lib/screens/journal_screen.dart:780-801` — `_EntryText` renders decrypted
content as plain `Text` (inside a `FutureBuilder`; highest-value surface: a user
on desktop/web cannot select-and-copy their own entry). Twelve Steps text —
`lib/screens/steps_viewer_screen.dart:465` — `Text(step.text)`; note a copy path
already exists for the sponsor bundle (`_copyForSponsor`, `:242-260`, button at
`:542`), so the gap is only the step prose itself. Recovery Codex entries —
`lib/screens/recovery_codex_screen.dart:167-207` — plain `Text` cards. Daily
Motivation quotes — `lib/screens/daily_motivation_screen.dart:196-207` — plain
`Text`, and no copy/share action exists at all on that screen. Literature
Library (`lib/screens/literature_library_screen.dart:166-271`) is titles/links
into PDF/web viewers — low need, excluded. No settings diagnostics/log viewer
exists to wrap (verified by grep; not invented). Privacy note: wrapping
decrypted journal text in `SelectionArea` is local-only selection — no
exfiltration path — but scope it to the already-unlocked journal screen, not a
shared widget used elsewhere. → Plan P25.

**x-m14. `CallbackShortcuts` absent; concrete keyboard opportunities exist but
are narrow.** Zero `CallbackShortcuts`/`Shortcuts(`/`RawKeyboardListener`.
Checked the actual controls first: chat input already handles Enter —
`lib/screens/chatbot_screen.dart:688` `onSubmitted: (_) => _sendMessage()` —
no gap there. Journal editor: `TextField`s at `journal_screen.dart:506,745`
with a separate save button — **Ctrl+S / Ctrl+Enter to save** is a real
opportunity. Meeting search:
`lib/features/navigator/ui/meeting_search_delegate.dart` — **Ctrl+K to open
search** from the map screen is a real opportunity. Steps worksheet save:
`steps_viewer_screen.dart:681` "Save worksheet" button — Ctrl+S candidate.
Ambient audio is **not** an opportunity: it is a Settings toggle only
(`lib/services/ambient_audio_service.dart:21-53`, `settings_screen.dart:1319`),
with no play/pause control anywhere — no media-key surface exists. → Plan P25.

**x-m15. `SharedPreferencesAsync`: zero adoption; 138 `getInstance()` calls
repo-wide.** Zero hits for `SharedPreferencesAsync` in `lib/`, `test/`,
`pubspec.yaml`, `pubspec.lock`. `grep -c 'SharedPreferences.getInstance()'`
over `lib/` = **138** (coordinator count), including hot/repeated paths:
`lib/core/dashboard_providers.dart` (12 calls),
`lib/features/game/application/battle_session_service.dart` (9),
`lib/services/gguf_model_service.dart` (9),
`lib/services/meeting_finder_service.dart` (5). `pubspec.yaml:31` pins
`shared_preferences: ^2.3.2` (the version line that ships
`SharedPreferencesAsync`). Every call site awaits a fresh `getInstance()`
instead of holding one async instance. → Plan P26. Note: `getInstance()` returns
a cached singleton after first warm, so the measured gain may be small — frame
the PR as API hygiene/consistency, not a perf fix.

**x-m16. Backup primitive exists but is test-only; and its replacement step is
not atomic.** `VACUUM INTO` + `PRAGMA quick_check` **are present**
(`lib/database/recovery_database.dart:1345–1362` — `exportDatabaseBackup`,
`checkDatabaseIntegrity`; schema v18, PR #81). But there are **zero production
callers in `lib/`** — the only caller is
`test/schema_migration_test.dart:1332–1350` ("backup export round-trips and
quick_check is ok"). No settings/export/restore UI, no scheduled backup, and no
restore path exists anywhere (nothing reads a backup file back into place). The
code comment itself states this (`recovery_database.dart:1321–1327`: "These two
methods are the primitive; no UI calls them yet"). Second defect in the
primitive: `exportDatabaseBackup` deletes an existing destination *before*
running `VACUUM INTO` (`:1348–1350`) — if the vacuum then fails, the previous
good backup is already gone. → Plan P27. Restore needs a Glenn-level design
decision before any PR, and should be sequenced after the D1–D4 coordinator
lands, since deletion/restore touches the same Drift tables.

**x-m17. `p.join()` used in only 3 places; the rest of the tree builds paths by
string interpolation.** `p.join` appears exactly 3 times in `lib/`:
`lib/database/recovery_database.dart:1392` (DB file),
`lib/screens/custom_workbook_screen.dart:69,89` (workbook dir/dest). Everything
else interpolates: `lib/services/gguf_model_service.dart:397`
(`'${base.path}/gguf_models'`), `:543`
(`'${dir.path}/${model.id}.gguf.tmp'`),
`lib/services/map_tile_cache.dart:76` (`'${base.path}/mapcache'`), `:66,71,78,84`
(layer/tile paths), `lib/services/meeting_finder_service.dart:908`
(`'${base.path}/meeting_cache'`), `:916` (`'${dir.path}/meetings.json'`),
`lib/services/data_export_service.dart:137`,
`lib/screens/pet_home_screen.dart:221`,
`lib/widgets/chronicle_share_card.dart:50`. All roots come from `path_provider`
(`getApplicationDocumentsDirectory` / `getTemporaryDirectory`), and **zero**
hardcoded paths were found — no `/sdcard`, `C:\`, `/storage/`, or `/data/data`
anywhere in `lib/`. `lib/core/resources/pdf_acquirer.dart:199–205` correctly
uses `Platform.pathSeparator`. Handbook rule: Pack 3 §17 — `path_provider`
dirs + `p.join()` (`package:path`), no string-concatenated paths. → Plan P26.

**x-m18. Large JSON blobs in prefs: the 1.19 MB meeting cache is fixed, but
smaller unbounded blobs remain with no size guard.** Fixed, do not re-file:
`lib/services/meeting_finder_service.dart:900–914` documents the old 1,188,794-
byte prefs blob ("99.7% of the entire prefs file") and its move to a file cache
with only a freshness stamp in prefs; `_readCacheBlob` (`:916–940`) still
migrates a surviving legacy `_keyCache` value out of prefs on first hit.
**Remaining blobs (all `setString(key, jsonEncode(…))`):**
`lib/screens/custom_workbook_screen.dart:62,100,122` (`_keyWorkbooks`, grows
with every import — pruned only for missing files on load),
`lib/services/tutorial_chatbot_service.dart:91` (`_keyChatHistory`, full chat
history, unbounded), `lib/services/recovery_pet_service.dart:1183` (`_keyPet`,
Drift dual-write fallback), `lib/screens/steps_viewer_screen.dart:121–126`,
`lib/screens/worksheets_screen.dart:159`,
`lib/services/companion_guide_service.dart:113,121`,
`lib/features/game/application/battle_session_service.dart:177`. No size cap,
truncation, or migration exists for any of them; the sponsor sign-off ledger
(`lib/services/sponsor_link_service.dart:653`) is also prefs JSON but holds only
hashes/signatures, not user content. → Plan P26 (cap-and-prune on write; do not
migrate the pet dual-write — it is a deliberate Drift fallback).

**x-m19. Transient share PNGs written directly, without `flush`.**
`lib/screens/pet_home_screen.dart:221` — `await
file.writeAsBytes(byteData.buffer.asUint8List())` (no `flush: true`) to a
timestamped temp PNG, then shared; `lib/widgets/chronicle_share_card.dart:50`
— same shape (`writeAsBytes(pngBytes)`, no flush).
`lib/services/data_export_service.dart:139` is the same direct-write shape but
*with* `flush: true` and a unique timestamped name in the temp dir, so a crash
only orphans a temp file the caller never receives — that one is acceptable
as-is. → Fold into Plan P8.

**x-m20. Plugin bridges are mostly unseamed: direct `Geolocator` static calls,
in-screen `MobileScanner`, static-singleton step counter.** `Geolocator` called
directly (static methods, no interface): `lib/screens/dashboard_screen.dart:163-171`
(`checkPermission`/`requestPermission`/`getCurrentPosition`, wrapped in
try/catch returning null — good defense, no seam),
`lib/screens/meeting_map_screen.dart:205-262,1176,1196` (try/catch with
last-known fallback), `lib/widgets/native_resources_grid.dart:85`
(`distanceBetween`, pure — fine). Zero `Geolocator` mocks anywhere in `test/`.
`MobileScanner` constructed directly in-screen:
`lib/screens/fellowship_sync_screen.dart:89,98,881` (`MobileScannerController()`
+ `MobileScanner(` widget, no seam). `StepCounterService`
(`lib/services/step_counter_service.dart`): static singleton, `static const
MethodChannel _foregroundChannel = MethodChannel('com.recoveryforall/step_counter')`
(`:28-29`), `invokeMethod('startForegroundService'/'stopForegroundService')` at
`:334`/`:354` wrapped in generic try/catch (a `MissingPluginException` is
swallowed, never named); `Pedometer` streams subscribed directly; **no
step-counter test file exists at all**. `MissingPluginException` appears exactly
once in `test/`, as a comment: `test/dashboard_navigation_test.dart:356` — where
`SystemChannels.platform` is mocked for `SystemNavigator.pop` (`:360-367`). That
is the only explicit platform-channel mock pattern in the suite; it is ad hoc,
not a shared helper. Healthy counterexamples (verified, not findings):
`AtlasBridge` takes an injectable `MethodChannel`
(`lib/features/navigator/data/atlas_bridge.dart:14-17`), maps
`PlatformException` → `AtlasException`, and has a contract test
(`test/navigator/atlas_bridge_contract_test.dart`). `ResourceWebScreen` takes
injectable `controllerBuilder`/`webViewBuilder`; tests inject a fake
(`test/resource_viewer/resource_web_screen_test.dart:82-83`). Severity minor,
not MAJOR, because every direct call site is try/catch-guarded today — the cost
is untestability, not crashes. → Plan P28.

## (c) Implementation-PR plans (DRAFTS — build decision is Glenn's)

Order is by value/risk, not by number. Every plan: read-only audit output only;
no PRs opened. Verification column means `flutter test` + `flutter analyze`
on this VM's terms (no SDK here — CI is the gate) plus the stated device check
where marked. Glenn's merge rule stands: merge only on PR-head green, squash,
verify merge before deleting the branch.

| # | Plan (finding) | Files / change | Verification |
|---|---|---|---|
| P1 | **Wire GGUF load** (X-M1) | `chatbot_screen.dart`: call `loadModel(selectedModelId)` once after a successful download / on first GGUF-enabled message, await it, surface load failure to the user; `gguf_inference_service.dart`: add a `debugPrint` distinguishing not-loaded vs failed. | New unit/widget test asserting `generate()` returns non-null after `loadModel` on a fake model path; `flutter test test/gguf_services_test.dart`; **device-gated end-to-end on Moto G**: real model load + one reply. |
| P2 | **Single-slot HeavyOpGuard** (X-M2) | New `lib/services/heavy_op_guard.dart`: `HeavyOpGuard` with `runExclusive(String owner, Future<T> Function(CancellationToken))`, a single-slot semaphore, `cancelCurrent()`; route `downloadModel`, `GgufInferenceService.generate`/`loadModel`, and `PdfAcquirer.acquire` through it (download + inference mutually exclusive; PDF acquisition shares the download slot). Add `_busy` check to `loadModel`/`unload`. Mirror the good pattern at `coach_tflite_intent_service.dart:89-94` (`_inFlightLoad ??= _loadModelOnce()`). | Unit test starting two `downloadModel` calls concurrently asserting the second is rejected/queued and only one `.tmp` writer exists; `flutter test`; device check for download-then-chat sequencing. |
| P3 | **Kill the app-wide saveLayer** (X-M3) | `themed_background.dart`: replace `Opacity` with `Image` painted at alpha (paint-level alpha / `ColorFiltered` or a `Stack` with a scrim at alpha) — no `saveLayer` on the Ken Burns frame; same for the aurora layer. `avatar_visual_layer.dart`: same for the 0.9 Lottie overlay. | Frame-time spot check on device before/after (see P6); `flutter test`; golden on the two screens (P17) to catch visual drift. |
| P4 | **Repaint isolation for gesture canvases** (X-M4, x-m5, x-m6) | `constellation_canvas_3d.dart` + `constellation_screen.dart`: drive painters from `ValueNotifier` (`super(repaint: notifier)`), wrap canvases in `RepaintBoundary`, cache `TextPainter`/`Path`/`Paint` outside `paint`; same for `wellness_wheel_widget.dart`, `companion_guide_overlay.dart`, `pet_trials_screen.dart` pop/lunge paths, and the per-paint allocations in `celestial_artwork.dart` / `trial_monster_painter.dart`. | Device frame-time before/after (P6); `flutter analyze`; existing constellation/pet-trials tests. |
| P5 | **Gate off-screen tickers** (X-M5) | `dashboard_screen.dart`: wrap each `IndexedStack` child in `TickerMode(enabled: index == i)` (or `VisibilityDetector`); verify Lottie auras, `GameSpriteStage` tickers, Ken Burns and twinkle loops stop off-screen. | Device: background the tab, confirm animation controllers pause (profile); `flutter test` dashboard navigation. |
| P6 | **Frame telemetry** (X-M6) | New `lib/core/frame_telemetry.dart`: `WidgetsBinding.instance.addTimingsCallback` collector (UI vs Raster per frame, dropped-frame count), a debug overlay + a dev-only export; `main.dart`: set `imageCache.maximumSizeBytes` to a bounded cap; add a `--profile` + DevTools/Perfetto runbook in `docs/`. Use the notes' corrected one-line `dev.log` snippet. | Run on device in `--profile`, confirm timings flow; this PR is the precondition for measuring P3/P4/P5/P7/P13/P24. |
| P7 | **Drift on a background isolate** (X-M7) | `recovery_database.dart`: switch `NativeDatabase(file, setup: …)` to `NativeDatabase.createInBackground(file, setup: …)`; keep WAL + pragmas on the opening isolate. Key must be resolved from secure storage *before* spawning (channel calls cannot run in background-isolate `setup`); ensure the `openCipherOnAndroid`/`openCipherOnLinux` overrides still apply on the opening isolate. | `flutter test` (all DB tests); device: app startup + a large query, confirm no UI-isolate jank (P6). |
| P8 | **Atomic writes everywhere** (X-M8, x-m19) | `custom_workbook_screen.dart`: write to `.tmp` + `flush: true` + `rename()`; `map_tile_cache.dart`: same + checksum/size validation on read; `pet_home_screen.dart` + `chronicle_share_card.dart`: add `flush: true` to share-PNG writes. Follow the in-tree GGUF/PDF/meeting-cache patterns. | Unit tests simulating crash mid-write (partial `.tmp` ignored, old file intact); `flutter test`. |
| P9 | **go_router migration** (X-M9) — **Glenn decision, effort L** | Add `go_router`; `main.dart`: `MaterialApp.router` + `GoRouter` with `StatefulShellRoute.indexedStack` for the 4 dashboard destinations; map deep-link routes (`/meeting/:id`, `/resource/:id`, `/sponsor/:code`, `/chronicle/:id`); `AndroidManifest.xml`: `ACTION_VIEW` intent-filter; convert the 44 `Navigator.push` sites incrementally. Precondition first: verify `flutter build web` succeeds on an SDK machine (SQLCipher + `jniLibs` `.so` may block web). | `flutter test` (router tests for each deep link); device: open a meeting link from cold start; web: deep-link URL resolves. |
| P10 | **Adaptive navigation** (X-M10) | `dashboard_screen.dart`: `MediaQuery.sizeOf(context)` breakpoints — `<600dp` keep `NavigationBar`, `≥600dp` `NavigationRail` + `maxWidth` cap on tab bodies; same cap for `_buildPathTab`/`_buildLibraryTab`. | Widget tests at 400dp / 800dp widths; golden on both (P17). |
| P11 | **Meeting Finder side-by-side** (X-M11) | `meeting_map_screen.dart`: at `≥600dp`, `Row` with list rail + map (keep the toggle below the breakpoint); preserve the live-count and walking-correction behavior on both layouts. | Widget tests at narrow/wide widths; device check on tablet. |
| P12 | **Managed splash hold** (X-M12) — **Glenn decision (adoption)** | Add `flutter_native_splash`, generate native drawables from the existing gradient/launcher assets, preserve-then-remove around the current `main()` awaits, delete the fixed 1.8 s `bootDelay` in favour of "remove when ready". | Device: cold-start timing before/after; confirm no double-splash and no white frame. |
| P13 | **Cache journal decrypt futures** (X-M13) | `journal_screen.dart`: cache decrypted plaintext per entry id in the state object (e.g. `Map<String, Future<String>> _decryptedByEntryId`, invalidated on save/delete/re-lock — mirror the `_lapsesByCounter` pattern in `sobriety_counter_screen.dart:131-156`), pass the cached future to `_EntryText`. | Widget test pumping the list twice asserting `decrypt` call count does not grow; `flutter test`. |
| P14 | **Sealed-state migration** (X-M14) — **Glenn decision, effort L, phased** | Phase 1 (no behaviour change): convert `BattleState.phase`, `ExchangeStage`, `CoachPromptState` to `sealed class` hierarchies with exhaustive `switch` expressions, deleting the `default:` arms; use `TicketFsm` as the template. Phase 2: `QuestStatus`, `CircleOutboxStatus`, `JournalGate`, `TicketStatus`. Phase 3: extension-type ids (x-m10) and `StreetRouteResult` → sealed subtypes carrying records (x-m11). **Coordinate with the D1–D4 coordinator first** — do not land until the D1–D4 file list is known. | `flutter analyze` (exhaustiveness is compiler-checked once `default` is gone) + existing test suite. |
| P15 | **CI static gate with `--fatal-infos`** (X-M15) | `.github/workflows/cmake-multi-platform.yml:52`: `flutter analyze --fatal-infos --no-pub`; `analysis_options.yaml`: re-enable the commented-out rules incrementally (fix infos as they surface, don't blanket-ignore). | CI green on the PR head; if `--fatal-infos` fails today, the PR is the fix list, not a gate flip. |
| P16 | **Bounded pumps on loader-bearing screens** (X-M16) | Convert the 6 live `pumpAndSettle` sites (REA 3/5/6, splash, GGUF cancel, meeting-map walking-correction) to `pump(Duration)` / explicit `pumpAndSettle` with a timeout, following `avatar_dresser_text_scale_test.dart:91-96`; sweep the remaining 49 sites for the same loader exposure. | `flutter test` (all touched files); CI green. |
| P17 | **Visual goldens** (X-M17) | Add `test/goldens/` + `matchesGoldenFile` harness; golden the theme matrix (SettingsScreen palette at 1.0×/2.0×), AvatarDresser + AvatarVisualLayer, Dashboard/SkyCrown, ConstellationScreen, SplashScreen. Baseline images committed; CI job runs them. | `flutter test`; device fonts noted as a baseline caveat (see §(d)). |
| P18 | **Coverage gate + SOS-cluster widget tests** (X-M18) | PR A: CI `--coverage` + a ratchet gate (start at current measured coverage, raise in steps; `--cov-fail-under=80` is aspirational, not a drop-in gate — see QA handbook Pack 3). PR B: widget tests for `CravingUrgeScreen`, `RelapsePlanScreen`, `SosHubSheet`, `FellowshipSyncScreen`, `CustomWorkbookScreen`, `SponsorModeScreen`, `HarmReductionScreen`, `SeventhTraditionScreen` — pump each screen, assert it renders and its primary action works. | `flutter test --coverage`; CI gate green; the 8 screens each have ≥1 widget test. |
| P19 | **Release gate + device perf harness** (X-M19) | CI: add a release build job (`flutter build apk --release --obfuscate --split-debug-info` and/or `build appbundle`), a `fastlane` build lane (currently upload/promote only), and an `integration_test/` harness with `traceAction` p95-frame export. | CI release job green; `integration_test` runs on a device/emulator and emits frame JSON. |
| P20 | **Move SOS trio to secure storage** (CF-1) | Migrate `sos_sponsor_phone`, `sos_custom_help_phone`, `sos_safety_plan` from `SharedPreferences` to `flutter_secure_storage` (same pattern as the #60 pairing-code move), with a one-time migration from prefs → secure storage and deletion of the prefs entries; remove the three keys from invariant 3's `REQUIRED_KEYS` (currently 77 keys) or update the invariant; reconcile the sponsor-phone duplication (prefer the Drift `profiles.sponsor_phone` copy). | `flutter test`; device: SOS hub still shows contacts after migration; verify no plaintext copy remains (grep prefs keys). |
| P21 | **Image decode budget** (x-m1) | `main.dart`: set `imageCache.maximumSizeBytes`; `themed_background.dart` / `celestial_artwork.dart`: `cacheWidth`/`cacheHeight` or `ResizeImage` to the display size; `map_tile_cache.dart` / `game_sprite_stage.dart`: `targetWidth`/`targetHeight` on `instantiateImageCodec` + a bounded atlas cache. | Device memory profile before/after (P6); `flutter test`. |
| P22 | **UI hygiene batch** (x-m2, x-m3, x-m4) | Replace the 4 `MediaQuery.of(context)` size sites with `MediaQuery.sizeOf(context)`; add `showDragHandle: true` to all `showModalBottomSheet` sites; replace the `DropdownButton` in `sober_housing_locator.dart` with `SegmentedButton` (already adopted elsewhere). | `flutter analyze`; widget tests for the sheet handle + locator. |
| P23 | **Fail-closed state defaults** (x-m7, x-m8, x-m9) | Replace `default:`/`orElse: () => all.first` silent fallbacks with `throw FormatException` at the persistence boundary or nullable returns (keep a single fail-closed default only where the UI genuinely needs one); add `roundaboutEnter`/`roundaboutExit`/`uturn`/`keepLeft`/`keepRight` to `StreetManeuverType` (cite ORS code numbers from ORS docs at PR time — the repo carries no ORS code table); delete `QuestStatus.paused` and `DownloadState`/`DownloadProgress`, or wire `CircleOutboxStatus.failed` with a retry cap + backoff + UI surfacing. | Unit tests feeding corrupt JSON/unknown ids for each mapping; on-device route check for the ORS icons. |
| P24 | **Isolate offload** (x-m12) | Wrap feed/cache JSON parse (`Isolate.run` on `jsonDecode` + `parseTsmlFeed` / `_cachedMeetings`), memoize the dashboard sort (compute once per `_meetingsFuture` refresh, not per build), move export/decrypt loops to `Isolate.run` (keys passed explicitly — never logged). | Device frame-time before/after (P6); `flutter test`. |
| P25 | **Desktop text + keyboard** (x-m13, x-m14) | Wrap journal entries, Steps text, Codex entries, Daily Motivation quotes in `SelectionArea` (scoped to the already-unlocked journal screen for decrypted text); add `CallbackShortcuts` for Ctrl+S/Ctrl+Enter (journal save), Ctrl+K (meeting search), Ctrl+S (worksheet save). | Widget tests asserting selection + shortcut actions; desktop/web check. |
| P26 | **Prefs hygiene batch** (x-m15, x-m17, x-m18) | Migrate the 138 `getInstance()` sites to `SharedPreferencesAsync` (mechanical); convert path interpolation to `p.join()`; cap-and-prune the remaining prefs JSON blobs on write (workbook list, chat history, steps, worksheets, companion guide, battle session). Do not migrate the pet dual-write (deliberate Drift fallback). | `flutter test`; `grep` for remaining `getInstance()`/interpolated paths. |
| P27 | **Backup primitive: atomicity + restore design** (x-m16) — **Glenn decision (restore design)** | Make `exportDatabaseBackup` atomic (vacuum to `.tmp`, then rename; never delete the destination first); add a production backup entry point (Settings export). Restore (close DB → replace → reopen) is a separate design decision — spec it, don't build it in this PR. Sequence after the D1–D4 coordinator lands. | Unit test: failed vacuum leaves the previous backup intact; device: backup file opens only with the app key (`hasPlaintextSqliteHeader` false). |
| P28 | **Plugin bridge seams** (x-m20) | Introduce injectable seams for `Geolocator` (interface + fake), `MobileScannerController` (builder injection, as `ResourceWebScreen` does), and `StepCounterService` (interface + fake + a first step-counter test); name `MissingPluginException` explicitly where caught. | `flutter test` with fakes (location denied/granted, scanner scan, step-counter absent); no behaviour change on device. |
| P29 | **Carried-forward closes** (CF-2, CF-3) | P29a: replace the `screenFor` `default:` with an explicit unknown-tool screen (or `throw` in debug + a "tool unavailable" card) and log the unknown string. P29b: SHA-pin the CI actions — **only after Glenn's SHA-vs-tag decision** (G3-3/Q5). | Unit test feeding an unknown tool name; CI green after pinning. |

## (d) What cannot be verified from code (needs device / emulator / CI)

- **Frame times / jank impact** of X-M3, X-M4, X-M5, X-M7, X-M13 and the x-m12
  isolate candidates — needs `--profile` + DevTools/Perfetto on a real Moto G
  (P6 is the precondition; no number in this report is measured).
- **GGUF on device** (X-M1/P1): real model load + generation on a Moto G (RAM,
  llama context alloc, 30 s timeout behaviour) and whether `loadModel` failure
  modes are user-visible.
- **Splash** (X-M12): cold-start dwell, double-splash handoff, and whether the
  native gradient drawable actually covers the pre-`runApp` wait.
- **Image memory** (x-m1): actual RSS impact of full-res decodes and the
  image-cache cap choice.
- **ORS / Valhalla** (x-m7): roundabout/U-turn rendering on device, and the
  maneuver-code mapping against live ORS/Valhalla responses (no ORS code table
  in the repo).
- **Backup encryption + restore** (x-m16/P27): whether the `VACUUM INTO`
  snapshot is actually SQLCipher-encrypted on device, and any restore flow.
- **Prefs sizes in production** (x-m18): whether any profile actually carries a
  stale tool string hitting the `screenFor` default (CF-2 reachability in the
  wild), or a large prefs blob.
- **Release build** (X-M19): whether a release build succeeds, signs, and
  behaves (obfuscation, split-debug-info, Play signing) — CI builds debug only.
- **CI gate outcomes** (X-M15/X-M18): whether `--fatal-infos` passes today, and
  the current measured coverage for the ratchet baseline — no SDK on this VM.
- **Golden baselines** (X-M17): font rendering on the golden machine vs device;
  baselines need committing from a known-good run.
- **Plugin behaviour on device** (x-m20): geolocation permission flows,
  scanner on a real camera, step counter foreground service.
- **Deep-link resolution** (X-M9): Android intent resolution, and whether
  `flutter build web` succeeds at all (SQLCipher + committed `jniLibs` `.so`).
- **Tablet/wide layouts** (X-M10/X-M11): real wide-window behaviour, and
  TalkBack/text-scale behaviour on the canvas screens.
- **D1–D4 file list** for P14 coordination — no D1–D4 identifiers exist in
  `lib/`; the coordinator's branch list (#96/#97/#99/#100) is the source.
- **`flutter analyze` / `flutter test` / CI green for any proposed PR** — no SDK
  on this VM; CI is the gate for every plan above.

## Verified sound / not re-filed

- **BattlePhase.escaped (#57):** handled in `pet_trials_screen.dart:414-421`
  (victory/quietComplete, learnedDefeat, escaped all branched) and
  `battle_session_service.dart:223-229` (no reward on escape); `isTerminal`
  (`battle_state.dart:145-149`) consistent.
- **FutureBuilder ×6 (#73, commit `41138b5`):** all fixed — dashboard
  `_meetingsFuture` (`dashboard_screen.dart:104`, used `:1001`); sobriety
  `_lapsesByCounter` + `_lapsesFor` (`sobriety_counter_screen.dart:131, :154-156`);
  pet_home 3 futures + `late final QuestProgressor`
  (`pet_home_screen.dart:66-68, :74, :102`); pet_trials `_battlesTodayFuture`
  (`pet_trials_screen.dart:105`, used `:513`); SOS hub converted to
  `StatefulWidget` with `_contactsFuture` in `initState`
  (`sos_hub_sheet.dart:26-76`).
- **Mounted guards (#69):** held — two heuristic scans over all 180 `lib/`
  files yielded ~97 candidates, every one manually verified; zero remaining
  unguarded post-await `setState`/`Navigator`/`ScaffoldMessenger` found. The
  rest were `await showDialog` itself, `if (mounted)` guards the regex missed,
  or `generation`-guarded PDF/web loaders.
- **Exhaustive switches verified clean** (no `default`, all arms present):
  `ExchangeStage` (fellowship `:202/:230/:546`), `_JournalGate` (`:423`, all 6
  incl. `open`), `CircleConnectionStatus` (community_feed `:230-341`, all 4),
  `RemoteDeliveryStatus` (community_feed_service `:767/:776/:1245/:1254`, all
  3), `FeedComposeResult` (community_feed `:464-508`, all 7), `CoachIntent`
  (`coach_prompt_state.dart:132`, all 10), `TicketStatus` via `TicketFsm`.
- **Footprint trail (#55), pet-trials M14/M17** fixed as reported; `itemExtent`
  correctly absent (all variable-height rows); sliders clean
  (`onChangeEnd` pattern in use); zero `BackdropFilter`/`ClipPath`/`ShaderMask`/
  `saveLayer` in `lib/`; zero slivers (not filed); `viewInsets` sites correctly
  broad (x-m2); `AtlasBridge` + `ResourceWebScreen` are healthy seam
  counterexamples; bounded-pump discipline exists in 17 test files.
- **WAL + pragmas, GGUF `.tmp`+SHA+rename, PDF `.part`+rename, meeting-cache
  write-then-rename, FTS5 absent, no hardcoded filesystem paths** — all
  verified present/absent as the Dec 4 audits recorded.
- **M1–M22, UI/UX #1/#2/#4/#6/#13, N1–N7, and the Dec 4 follow-ups** were not
  re-filed. PR #94/#95 untouched (and since merged). #54 (SQLCipher) / #56
  (manifest permissions) untouched — device-gated.

## Phoenix spot-verification (coordinator's own checks at `34193cc`)

Every headline finding above was re-verified by the coordinator with independent
greps/reads before synthesis; track reports were not taken on trust. Confirmed
zero-hit claims: `sealed class`, `Isolate.run`, `compute(`, `addTimingsCallback`,
`FrameTiming`, `Timeline.timeSync`, `go_router`, `matchesGoldenFile`,
`createInBackground`, `SharedPreferencesAsync`, `showDragHandle`,
`SelectionArea`, `CallbackShortcuts`, `NavigationRail`, `MediaQuery.sizeOf`,
`super(repaint`, `flutter_native_splash`, `traceAction`, `TickerMode`,
`VisibilityDetector` — all 0 in `lib/` + `test/`. Counts confirmed:
`getInstance()` 138, `pumpAndSettle` 55, `Navigator.push` 44, `test(` 819 vs
`testWidgets(` 201, 106 test files, 65 files with zero `testWidgets`,
`RepaintBoundary` 6, `Opacity(` 9. `git log -S "GgufInferenceService.loadModel"
-- lib/` empty (X-M1 history claim confirmed). Main re-checked live:
`bdb9fa3` (`#94` `967f6a2`, `#95` `bdb9fa3` merged). D1–D4 wiring commits
`a9b1c2f`/`20322e9`/`aa1a7c1` verified to exist only on unmerged draft branches
(#97/#99/#96), not in `34193cc` or `origin/main` — Track 1's interaction note
to the contrary is corrected above.

## Fit notes (per §30)

- Pack 1 (UI/layouts), Pack 4 (frame telemetry), Pack 6 (go_router — web deep
  links + SelectionArea/CallbackShortcuts), Pack 9 (Testing/Goldens/Flutter CI)
  all landed findings. Pack 5 (sealed/patterns/records) landed X-M1/X-M13/X-M14
  and x-m7–x-m11. Pack 7 (offline/Drift/files) landed X-M7/X-M8, CF-1, x-m15–x-m19.
  Pack 8's FFI row has no fit here (web — no native bridges); its HeavyOpGuard
  pattern landed as X-M2. Pack 10's gallery/decoder (§27) informed the
  `pumpAndSettle` (X-M16) and golden (X-M17) findings.
- Book corrections applied: the Pack 4 §2 snippet is broken as printed (a
  `dev.log('...')` string literal breaks across two lines — Dart syntax error);
  the notes carry the corrected version — use that. `--trace-skia` is legacy
  (Perfetto is current); `--enable-impeller` is a no-op (Impeller is default);
  `flutter drive` is the legacy route (modern: `flutter test integration_test`).
  Every identifier cited above was verified against this repo; no Tagger-shaped
  book identifiers appear in this report.
