# React / Tailwind 10-Pack Audit — GhostMan612/Recovery-for-All

- **Repo:** GhostMan612/Recovery-for-All
- **Audited head:** `1226aec` (`1226aecfd2ae1e90a1fec768eff94aefdf613c13`), verified via `git fetch origin` at dispatch and re-verified at delivery — no movement during the audit
- **Worktree:** `~/workspace/recovery-prs/audit-react-tailwind-main` (detached HEAD, clean tree)
- **Date:** 5 Dec 2026
- **Lens:** `~/workspace/research_notes/react-tailwind-master-handbook-notes.md` (1,016 lines)
- **Mode:** READ-ONLY. No code changes, no PRs opened, no merges. Four read-only tracks, each report in `~/workspace/recovery-prs/audit-react-tailwind-tracks/`:
  - Track A — web shell + brand tokens: `track-a-web-shell-brand.md`
  - Track B — Semantics / accessibility: `track-b-semantics-a11y.md`
  - Track C — forms / tables / performance vocabulary: `track-c-forms-tables-perf.md`
  - Track D — testing / CI transfer: `track-d-testing-ci.md`
- **Method:** every headline finding below was spot-verified in code by the coordinator (file:line evidence re-checked, not taken on trust). Anything needing a device, emulator, or CI run is in §(d), not in the findings.

## Verdict: NOT RECONCILED

**11 findings: 3 MAJOR, 1 PROCESS, 6 MINOR, 1 NIT.**

There is no live React surface in this repo — zero Tailwind, zero React, one HTML file (`web/index.html`), zero `.css` files — so this lens finds nothing in "React code", exactly as the handbook's fit note predicts. What it does find is real, and it clusters in one place: **Pack 7's accessibility checklist mapped onto Flutter Semantics is the only pack with a live surface, and it lands three MAJORs.** The rest is small: optimistic quest state with no rollback, a phone rule enforced in one of its two writers, an extension-only import check, one icon-queried test, one unbounded test runner, and a 16×16 favicon left over from W7.

Ranked:

| # | Finding | Severity | Pack |
|---|---|---|---|
| RT-B1 | 8 icon-only `IconButton`s with no accessible name (incl. a destructive delete) | MAJOR | 7 |
| RT-B2 | Primary actions on raw `GestureDetector` unreachable by keyboard | MAJOR | 7 |
| RT-B3 | Fellowship handshake stage never announced to screen readers | MAJOR (narrow) | 7 |
| RT-B4 | No keyboard-only / Tab-traversal test exists | PROCESS | 7 |
| RT-C1 | Quest join/leave/contribute optimistic with no rollback | MINOR | 4 |
| RT-C2 | SOS phone rule enforced in Settings, absent in onboarding (same key) | MINOR | 6 |
| RT-C3 | Workbook import validates by extension only | MINOR | 6 |
| RT-C4 | Zero Core Web Vitals measurement for the Flutter web shell | MINOR (gated) | 8 |
| RT-D1 | One widget test locates the primary action by icon, not by role | MINOR | 9 |
| RT-D2 | No per-test timeout in the rules matrix (N5 remainder) | MINOR | 9 |
| RT-A1 | Favicon still 16×16 (W7 half-open) | NIT | 5 |

## (a) Findings

### RT-B1 — MAJOR — 8 icon-only `IconButton`s with no accessible name

Pack 7's rule is `aria-label` on icon-only buttons; the Flutter twin is `tooltip` / `Semantics(label:)`. Per-site balanced-paren parse of all 70 `IconButton(` sites in `lib/`: 62 carry a `tooltip`, 8 carry neither `tooltip:` nor `semanticLabel:`, and none has a wrapping `Tooltip(` / `Semantics(` ancestor. TalkBack announces each as an unlabeled "button".

SDK-verified nuance: a `Tooltip` message lands in `SemanticsData.tooltip`, not `label` (`~/workspace/flutter-sdk/flutter/packages/flutter/lib/src/material/tooltip.dart:534-542`) — so the 62 tooltipped buttons are announced via the tooltip property; the 8 below have **neither label nor tooltip**.

| Site | Control | Why it matters |
|---|---|---|
| `lib/screens/settings_screen.dart:1430` | Delete downloaded GGUF model (`Icons.delete_outline`) | **Destructive** — deletes a 350 MB–2.7 GB download; the confirm dialog exists, but the button itself is unnamed |
| `lib/screens/settings_screen.dart:1492` | Download GGUF model (`Icons.download`) | Starts a large metered-data download with no name |
| `lib/screens/dashboard_screen.dart:303` | Mood button in pet check-in sheet (`Icon(icon, size: 40)`) | Primary flow; the mood label is a sibling `Text` below the button, not the button's accessible name |
| `lib/screens/community_feed_screen.dart:1053` | Close moderation-queue sheet (`Icons.close`) | Sheet close, no name |
| `lib/screens/constellation_screen.dart:873` | Close focused-star info panel (`Icons.close`, size 20) | Panel close, no name |
| `lib/widgets/companion_guide_overlay.dart:418` | Close expanded guide panel (`Icons.close`) | Panel close, no name |
| `lib/screens/coping_tool_screen.dart:71` | AppBar back (`Icons.arrow_back`) | Explicit `leading:` replaces the default `BackButton`, which would have carried tooltip "Back" |
| `lib/screens/daily_reflection_screen.dart:346` | AppBar back (`Icons.arrow_back`) | Same shape as above |

Coordinator spot-check: the delete constructor at `:1430` shows `icon:` + `onPressed:` only (no `tooltip:` arg); the mood button at `dashboard_screen.dart:303`, both AppBar backs, and the three closes read the same way. Do not re-file the literature-library quick actions: those carry tooltips and their empty-label shape is pinned deliberately by `test/accessibility_contracts_test.dart` ("library links" group).

**Fix shape:** one `tooltip: '…'` per site — `'Delete model'`, `'Download model'`, `'Close'`, `'Back'`, and the mood label for the check-in button. See draft plan P-RT-1.

### RT-B2 — MAJOR — Primary actions on raw `GestureDetector` are unreachable by keyboard

Pack 7's keyboard-only test (Tab, Shift+Tab, Enter, Space, Esc) is the rule that does the most work. Flutter gives keyboard focus for free to `InkWell`/`Button`/`TextField` — verified in the SDK, `ink_well.dart:1390` builds a `Focus(` — but **not** to `GestureDetector`: `grep "Focus" gesture_detector.dart` returns zero hits, and a `Semantics(button: true, onTap: …)` wrapper does not add focus either (it fixes TalkBack, not Tab). A control whose only hit path is a raw `GestureDetector` is invisible to Tab/Enter, with no focus ring at all.

Sites where the tap-only control is a **primary action with no keyboard alternative** (each verified to have no other caller/entry point):

| Site | Control | Evidence it is the only path |
|---|---|---|
| `lib/screens/coping_tool_screen.dart:98` | Selecting a coping tool from the list | `_selectedToolIndex` is set only here (`:99`); the detail view's back button is a tooltipped `IconButton` (`:150`), so a keyboard user can go back but never select a tool. Crisis-adjacent screen (urge coping). |
| `lib/screens/gratitude_entry_screen.dart:166` | Picking a mood chip | Only `_selectedMood` writer (`:169`); default is 3, so saving still works by keyboard, but changing the mood — the screen's main control — does not |
| `lib/widgets/native_resources_grid.dart:100` | Opening a resource card | `NativeResourcesGrid` is the whole body of `native_resources_screen.dart:22`; every card is this `GestureDetector` |
| `lib/widgets/dashboard_sections.dart:443` | `CompanionSection` → skill tree | `SkillTreeModal` is shown only from `dashboard_screen.dart:1030`, which is this `onTap`. The nested check-in/walk buttons are real buttons; the skill-tree entry itself is not |

Coordinator spot-check: all four sites read as `GestureDetector(onTap: …)` wrapping a `Container`/`Column`, confirmed at the cited lines.

Secondary tap-only controls, same mechanism, lower severity (listed for completeness, not separate findings): constellation title rename (`constellation_screen.dart:435`, `_renameSky` has no other caller); guide bubble tap/drag (`companion_guide_overlay.dart:248`, only entry to the persistent guide); meeting-spotlight radius filter is `onLongPress`-only (`dashboard_screen.dart:1085`, long-press has no keyboard equivalent at all); wellness wheel pan/tap (`wellness_wheel_widget.dart:140` — TalkBack users *can* adjust via the pinned slider increase/decrease actions, but Tab never reaches the `GestureDetector`).

Explicitly cleared: `SkyCrown` (`dashboard_sections.dart:289`) is the same raw-`GestureDetector` shape, but its destination is reachable by keyboard another way — the 'Medicine Wheel' tool card (`dashboard_screen.dart:510`) is an `InkWell`-based `ToolCard`. Map markers (`meeting_map_screen.dart:1868`, 32/40 dp) are pointer-only but every meeting is also in the keyboard-reachable list views.

**Fix shape:** replace the `GestureDetector` with `InkWell` (brings `Focus` + focus highlight + Enter/Space activation), or wrap in `Focus` + `Actions`/`Shortcuts`. The `SkyCrown`/`CompanionSection` sites already show the `Semantics(button: true, …)` + repeated-`onTap` pattern — keep that pattern and add the focusable widget under it. See P-RT-2.

### RT-B3 — MAJOR (narrow) — Fellowship handshake stage is never announced to screen readers

`lib/screens/fellowship_sync_screen.dart:643-649` renders the handshake's "what to do next" line as a plain `Text(_instruction, …)`. `_instruction` (`:546-552`) is stage-driven: "Setting up a secure code…" → "Step 1 of 3…" → "Step 2 of 3…" → "Done — both sides verified. Nothing more to scan." On stage advance and on completion the code only calls `setState` (`:380-385`, `:404-409`) — no toast, no dialog, no live region — so a TalkBack user holding the phone up to scan gets **no announcement that the stage advanced or that the handshake completed**. (Errors do toast, `:417`, via the SnackBar path — only the success path is silent.)

This is the exact `role="status"` / `aria-live="polite"` row of Pack 7. The repo already has the fix shape twice: `Semantics(liveRegion: true, …)` at `lib/screens/grounding_screen.dart:262-263` (breath phase) and `lib/screens/onboarding_screen.dart:327-328` (step position). Wrap the `_instruction` `Text` the same way. See P-RT-3.

### RT-B4 — PROCESS — No keyboard-only / Tab-traversal test exists

`grep -rn "LogicalKeyboardKey\|sendKeyEvent\|FocusTraversalGroup" test/` returns **zero hits** (the only "traversal" hit in `test/` is path traversal in `gguf_services_test.dart:242`, unrelated). `test/` has no test that tabs through a screen, presses Enter/Space on a control, or asserts focus order — which is exactly why RT-B2 shipped undetected. `test/accessibility_contracts_test.dart` pins semantics labels, roles, and actions thoroughly (including the #80 doubling fix), but it asserts on the semantics tree, not on focus traversal; a control can pass every contract in that file and still be unreachable by Tab (RT-B2 proves it).

Process finding, not a code defect: add one keyboard-traversal test per primary flow (or one shared helper that Tabs through a pumped screen and asserts each expected control receives focus), following the `accessibility_contracts_test.dart` `_withSemantics` / `_allNodes` shape but driving `tester.sendKeyEvent(LogicalKeyboardKey.tab)` instead. See P-RT-4.

### RT-C1 — MINOR — Cooperative-quest join/leave/contribute is optimistic with no rollback

`lib/features/circle/application/cooperative_quest_coordinator.dart` — `joinQuest` (`:65-77`) mutates the in-memory `_memberships` map and calls `_notify()` synchronously, then `_schedulePersist()`; `leaveQuest` (`:79-87`) and `submitContribution` (`:89-122`) follow the same mutate-then-notify-then-persist shape. The UI rebuilds immediately off the notifier: `lib/screens/wellbriety_circles_screen.dart:230-249` wraps the cards in a `ValueListenableBuilder` on `questsNotifier`, passing `isMember: _coordinator.isMember(...)` and `onJoin: () => _coordinator.joinQuest(...)` — the card swaps Join→Leave on tap with no await. The persist is fire-and-forget best-effort: `_schedulePersist()` (`:124-126`) calls `unawaited(persist())`, and `persist()` (`:130-137`) catches **all** errors and swallows them ("Persistence is best-effort"). No screen awaits `persist()` anywhere — the doc comment at `:122` says "the screen awaits [persist] explicitly where it needs the write to have landed", but no screen does. `restore()` silently keeps fresh defaults on missing/corrupt state, so after a failed persist the next launch shows Join again for a quest the user joined last session, with no error surfaced anywhere.

**Ranking caveat (honest, checked against the D1 wiring):** the trigger is a `SharedPreferences.setString` failure, which is rare in practice, and the design is deliberate best-effort, not an accident — the comment at `:122-123` says so. Severity is minor for that reason. This is exactly the Pack 4 shape (`useOptimistic` auto-reverts on error; here nothing reverts). See P-RT-5.

### RT-C2 — MINOR — SOS phone rule enforced in Settings, absent in onboarding — same key, two writers, no shared validator

The ≥7-digit phone rule lives in exactly one place: `lib/screens/settings_screen.dart:791-797` — `_buildPhoneField`'s `validator` rejects values with fewer than 7 digits, paired with an input formatter allowing only `[0-9+() -]` (`:786-788`), and the save path enforces it via `_formKey.currentState?.validate()` (`:1892`) before writing `SosNotificationService.prefSponsor` / `prefCustom` / `prefSafetyPlan` (`:1896-1904`).

Onboarding writes the **same key** with no validation at all: `lib/screens/onboarding_screen.dart:230-235` writes `prefs.setString(SosNotificationService.prefSponsor, sponsorPhone)` for any non-empty string, from a plain `TextField` with no formatter and no validator (`:824-838`, `keyboardType: TextInputType.phone` only). It also writes the same unvalidated value into Drift `profiles.sponsor_phone` (`:195-197`), while Settings reads prefs first (`settings_screen.dart:130-134`, per CF-1). Repo-wide grep confirms no other phone validator exists.

**Consequence, bounded:** a 3-digit or alphabetic string typed at onboarding lands in the SOS quick-dial prefs and renders as a sponsor tile in `lib/widgets/sos_hub_sheet.dart:212-220`, whose tap dials it raw via `ExternalLaunchHelper.dialNumber`. The dial edge does fail soft — the shared `tel`/`sms` regex in `lib/core/resources/external_launch_helper.dart:46-49` requires `^\+?[0-9(). ,;*#-]{3,40}$` and returns `'Invalid phone number link.'` otherwise — so a garbage number cannot dial; the tile is just dead. Note the two validators also disagree with each other (Settings demands ≥7 digits; the tel regex accepts ≥3 characters). See P-RT-6.

### RT-C3 — MINOR — Workbook import validates by file extension only — no content or size check

`lib/screens/custom_workbook_screen.dart:76-81` — `_import()` picks with `FilePicker.pickFiles(type: FileType.custom, allowedExtensions: const ['pdf'])`, then copies whatever was picked onto the final path (`:88-90`, the non-atomic copy already filed as X-M8 — not re-filed here) and records the entry (`:92-100`). There is no magic-byte / `%PDF` header check, no size cap, and no service layer at all — the "must be a PDF" rule exists only as the picker's extension filter. A renamed non-PDF passes the filter, is copied in, and fails only later at open time in `ResourcePdfScreen`. Low severity (user's own file, local-only, failure is a visible open error, not silent corruption). See P-RT-7.

### RT-C4 — MINOR (gated) — Zero Core Web Vitals measurement for the Flutter web shell

No LCP / INP / CLS measurement exists anywhere: grep for `web-vitals`, `PerformanceObserver`, `LargestContentfulPaint`, `cumulative-layout-shift` across `web/`, `lib/`, `tools/`, `.github/` returns **zero hits** (coordinator re-ran). `web/index.html` is the stock Flutter bootstrap (`flutter_bootstrap.js`, `$FLUTTER_BASE_HREF`, `theme-color #0B5CFF`) with no instrumentation, and no `flutter build web` reference exists in `README.md`, `SESSION_HANDOFF.md`, or `blueprints/` — so the web shell is not even a measured build, let alone a measured runtime.

This is new relative to X-M6 (Flutter frame timings — `addTimingsCallback`/`FrameTiming` — not web vitals) and X-M9 (routing/deep links, with web viability explicitly unestablished). What would be measured, and where: LCP ≤ 2.5 s (splash → first Flutter frame paint), INP ≤ 200 ms (dashboard tap-to-paint), CLS ≤ 0.1 (splash → app handoff shift) — Pack 8's real thresholds — via a `web-vitals` / `PerformanceObserver` snippet in `web/index.html`, reporting to console or a local log. **Gating caveat:** only meaningful once X-M9's precondition is answered — whether `flutter build web` even succeeds on this stack (Android-first, SQLCipher via `sqlcipher_flutter_libs`, committed `jniLibs` `.so` files). The app has no analytics dependency, so measurement would be console/local-log only unless Glenn wants a reporting sink. **Do not build this before the web-viability question is settled.** See P-RT-10.

### RT-D1 — MINOR — One widget test locates the primary action by icon, not by role

Pack 9's component layer says to query by accessible role (`getByRole`) — the test should find what a user (and a screen reader) finds, not an implementation detail. Exactly one interactive test site in the suite breaks that shape:

- `test/journal_security_closure_test.dart:172` — `final sendButton = find.byIcon(Icons.send);` followed by `tester.tap(sendButton)` (`:173`). The send action is located by `IconData`, an implementation detail: swapping the icon (e.g. `Icons.send_rounded`, as `journal_screen.dart` already uses) silently breaks the test while the UI still works.

Enabling cause, same shape: the widget under test carries no accessible label to query by. `lib/screens/chatbot_screen.dart:703-709` is a `FloatingActionButton` whose only child is `const Icon(Icons.send)` — no `tooltip`, no `Semantics(label:)`. A role-based query is impossible until the widget is labelled. The labelled pattern already exists in the same app: `lib/screens/journal_screen.dart:960` gives its send button `tooltip: 'Save reflection'`.

**Overlap reconciliation (coordinator):** this is NOT double-filed with RT-B1. RT-B1's 70-site parse covered `IconButton(` only; the chatbot send control is a `FloatingActionButton`, a distinct widget shape, so it is a 9th unlabeled icon-only control. The widget half belongs with the RT-B1 fix (one `tooltip: 'Send message'`, matching `lib/widgets/tutorial_chatbot_dialog.dart:216`); this finding keeps the **test** half — change the test to `find.byTooltip('Send message')` / a semantics query. The other 8 `find.byIcon` sites in `test/` (9 total, coordinator re-counted) are presence assertions on decorative/empty-state icons, not interactions — not filed. See P-RT-4.

### RT-D2 — MINOR (N5 remainder) — No per-test timeout in the rules matrix

N5 filed "no emulator readiness probe; a dead emulator makes every deny-case pass vacuously" and specified the fix as a pre-flight probe. The probe **landed**: `test/rules/firestore_v2_security_matrix.mjs:48-60` probes with `AbortSignal.timeout(5000)` and exits non-zero before any test runs. But N5's observation also said "with no timeout anywhere in the file … a hung emulator connection hangs until CI's job timeout" — and that half is still true *after* boot:

- `test/rules/firestore_v2_security_matrix.mjs:80-89` — `async function runTest(name, fn)` awaits `fn()` unbounded; no timeout parameter, no wrapper.
- The only `AbortSignal`/`setTimeout` in the file is the boot probe (`:52`); grep for `setTimeout|AbortSignal|timeout` returns only the probe plus the comment at `:19`.
- If the emulator stalls or dies mid-suite, every subsequent `assertSucceeds`/`assertFails` awaits forever; the suite only dies on the CI job's `timeout-minutes: 45` (`.github/workflows/cmake-multi-platform.yml:27` for the flutter-quality job — the rules step runs inside that same job, `:68-72`).

This is **not** a re-file of N5: the probe (N5's specified fix) is verified landed. It is the residual half — the boot guard does not bound the test bodies. The Vitest analogue Pack 9 assumes has a default per-test timeout (5 s); this hand-rolled runner has none. See P-RT-8.

### RT-A1 — NIT (correction to W7, half-open) — Favicon still 16×16; the dead-tag half of W7 is closed

The supplementary audit's W7 bundled two items to "fold into the branding PR": (i) remove the dead `<meta content="IE=Edge" http-equiv="X-UA-Compatible">` tag, (ii) sharpen the 16×16 favicon to 32×32. PR #94 (`967f6a2`) did (i) but not (ii):

- **Closed half:** `web/index.html` at `1226aec` contains no `X-UA-Compatible` tag anywhere. PR #94's diff touched only `web/index.html` + `web/manifest.json`.
- **Still open half:** `web/favicon.png` is still `PNG image data, 16 x 16, 8-bit/color RGBA` (917 bytes), verified with `file` at `1226aec`. `git show --stat 967f6a2` lists exactly 2 files changed — `web/favicon.png` was never touched.

Fix shape (unchanged from W7): generate a 32×32 variant from the source icon asset and replace `web/favicon.png`. Needs the source icon; out of scope for a text-only change. **Do not open a PR for this alone — fold into the next web-shell touch**, as W7 originally said. See P-RT-9.

## (b) Draft implementation-PR plans (DRAFTS — plans in this report only, do NOT open PRs)

Glenn is sole merge authority; the build decision on every plan below is his. Plans are ordered by severity, not by build order; the a11y cluster (P-RT-1–P-RT-4) is one coherent batch if he wants it that way.

### P-RT-1 — Label the 9 unlabeled icon-only controls (RT-B1 + RT-D1 widget half)

- **Scope:** add `tooltip: '…'` to the 8 RT-B1 `IconButton`s plus the chatbot send `FloatingActionButton` (`chatbot_screen.dart:703-709`, `tooltip: 'Send message'`).
- **Labels:** `'Delete model'` (`settings_screen.dart:1430`), `'Download model'` (`:1492`), the mood label for the check-in button (`dashboard_screen.dart:303`), `'Close'` (`community_feed_screen.dart:1053`, `constellation_screen.dart:873`, `companion_guide_overlay.dart:418`), `'Back'` (`coping_tool_screen.dart:71`, `daily_reflection_screen.dart:346`).
- **Acceptance:** `test/accessibility_contracts_test.dart` extended (or a new group) asserting each of the 9 controls exposes a tooltip/label in the semantics tree; `flutter test test/accessibility_contracts_test.dart` green. No behaviour change beyond the label.
- **Risk:** trivial; one-line changes. Note the SDK nuance: a tooltip lands in `SemanticsData.tooltip`, not `label` — assert on the tooltip property, per the existing test file's own comment.

### P-RT-2 — Make the 4 primary tap-only actions keyboard-reachable (RT-B2)

- **Scope:** `coping_tool_screen.dart:98` (tool select), `gratitude_entry_screen.dart:166` (mood pick), `native_resources_grid.dart:100` (resource card open), `dashboard_sections.dart:443` (skill-tree entry). Secondary sites (rename-sky, guide bubble, long-press radius toggle, wellness wheel) as follow-ups in the same PR or a second one — Glenn's call on scope.
- **Shape:** replace each `GestureDetector` with `InkWell` (brings `Focus` + focus highlight + Enter/Space activation), or wrap in `Focus` + `Actions`/`Shortcuts`. Keep the existing `Semantics(button: true, …)` + repeated-`onTap` pattern where present (it fixes the #80 doubling shape) and add the focusable widget under it.
- **Acceptance:** P-RT-4's traversal test reaches each control by Tab and activates it with Enter/Space; TalkBack behaviour unchanged (verify against the `accessibility_contracts_test.dart` groups that pin the semantics tree).
- **Risk:** low-medium; `InkWell` adds a splash/highlight — check the dark/celestial backgrounds still read (contrast is already #77's territory, not this plan's).

### P-RT-3 — Announce the Fellowship handshake stage (RT-B3)

- **Scope:** wrap the `_instruction` `Text` at `fellowship_sync_screen.dart:643-649` in `Semantics(liveRegion: true, …)`, following the two existing in-repo shapes (`grounding_screen.dart:262-263`, `onboarding_screen.dart:327-328`).
- **Acceptance:** a widget test pumps the fellowship screen, advances the stage, and asserts the live-region node carries the new instruction text; existing handshake tests green.
- **Risk:** trivial; one wrapper. Errors already toast — only the success path changes.

### P-RT-4 — Keyboard-traversal test harness + fix the icon-queried test (RT-B4 + RT-D1 test half)

- **Scope:** (a) a shared helper that Tabs through a pumped screen and asserts each expected control receives focus, following `accessibility_contracts_test.dart`'s `_withSemantics` / `_allNodes` shape but driving `tester.sendKeyEvent(LogicalKeyboardKey.tab)`; one traversal test per primary flow (coping tools, gratitude, resources, skill tree — the RT-B2 sites). (b) After P-RT-1 lands the FAB tooltip, change `test/journal_security_closure_test.dart:172` from `find.byIcon(Icons.send)` to `find.byTooltip('Send message')` / a semantics query.
- **Acceptance:** the traversal tests fail on current `main` (RT-B2 controls unreachable) and pass after P-RT-2; the journal test passes with the new query and fails if the tooltip is removed.
- **Risk:** low; test-only plus the one-line test change in (b). The traversal helper is the lasting asset — it is what stops RT-B2 recurring.

### P-RT-5 — Surface quest persist failure (or await it) (RT-C1)

- **Scope:** `cooperative_quest_coordinator.dart` + `wellbriety_circles_screen.dart`. Either (a) on persist failure, surface a snackbar and revert the in-memory membership (Pack 4 rollback shape), or (b) have the screen `await _coordinator.persist()` after join/leave/contribute and confirm only on success. (a) matches the existing best-effort design better; (b) is simpler but adds latency to every tap.
- **Acceptance:** a unit test that injects a failing `SharedPreferences` (or a failing prefs override) and asserts the UI reverts / the error surfaces; existing quest tests green.
- **Risk:** low; but note the design is deliberate best-effort and the trigger is rare — this is a correctness polish, not a fire. Glenn may reasonably defer it.

### P-RT-6 — One shared SOS phone validator (RT-C2)

- **Scope:** extract the Settings ≥7-digit rule (`settings_screen.dart:791-797` + formatter `:786-788`) into one shared validator (e.g. on `SosNotificationService` or a shared form-validators file) and use it in both writers — Settings save (`:1892`) and onboarding (`onboarding_screen.dart:230-235`, `:824-838`). Also reconcile the disagreement with the dial-edge regex (`external_launch_helper.dart:46-49`, ≥3 chars) — decide one floor and document it.
- **Acceptance:** a unit test asserting both writers reject a 3-digit / alphabetic value and accept a 7+-digit one; onboarding with a bad number shows the same error as Settings.
- **Risk:** low. Behaviour change is intentional: onboarding can no longer store a number Settings would reject. Flag: anyone who already stored a bad number at onboarding keeps it until they re-save — consider a one-time migration note, or leave it (the tile is dead, not dangerous).

### P-RT-7 — Validate workbook content on import (RT-C3)

- **Scope:** `custom_workbook_screen.dart:76-81` — read the first bytes and require the `%PDF-` header before copying, and/or cap the import size. Keep the extension filter as the picker hint.
- **Acceptance:** a unit/widget test importing a renamed non-PDF asserts rejection before the copy; a real PDF still imports; existing workbook tests green.
- **Risk:** trivial. Do not touch the non-atomic copy (X-M8, already filed).

### P-RT-8 — Per-test timeout in the rules matrix (RT-D2)

- **Scope:** `test/rules/firestore_v2_security_matrix.mjs:80-89` — wrap each `runTest` body (or each `assertSucceeds`/`assertFails` await) in a per-test timeout, e.g. `Promise.race([fn(), timeoutReject(30_000)])`, failing the test instead of hanging the job. ~10 lines in the one file; no workflow change.
- **Acceptance:** one run against an emulator killed mid-suite (or a stubbed hang) fails fast with a per-test timeout instead of running to the 45-minute job timeout.
- **Risk:** trivial; pick the timeout generously (30 s) so a slow-but-alive emulator never trips it.

### P-RT-9 — Favicon 32×32 (RT-A1, fold-in only)

- **Scope:** generate a 32×32 variant from the source icon asset and replace `web/favicon.png`. **Do not open a PR for this alone** — fold into the next web-shell touch.
- **Acceptance:** `file web/favicon.png` reports 32×32; manifest icons untouched.
- **Risk:** needs the source icon asset; out of scope for a text-only change.

### P-RT-10 — Web Vitals instrumentation (RT-C4, GATED — do not build yet)

- **Scope:** a `web-vitals` / `PerformanceObserver` snippet in `web/index.html` reporting LCP ≤ 2.5 s, INP ≤ 200 ms, CLS ≤ 0.1 to console or a local log. **Gated on X-M9**: only meaningful once `flutter build web` is proven to succeed on this stack (SQLCipher + committed `jniLibs` `.so` may block web). No reporting sink exists (no analytics dependency) — console/local-log only unless Glenn wants one.
- **Acceptance:** a `flutter build web` + browser run shows LCP/INP/CLS values in the console.
- **Risk:** n/a until the gate clears.

## (c) Verified-closed / clean mappings (do NOT re-file)

- **W1–W6 (supplementary audit):** verified closed at `1226aec` — `web/index.html` lang/viewport/description/theme-color `#0B5CFF`/title/noscript; `web/manifest.json` name/short_name/colors/description + `orientation: portrait-primary` (W2, decision recorded in `SESSION_HANDOFF.md` by `bdb9fa3`); dead `X-UA-Compatible` tag gone (W7 half).
- **Brand colour:** single token `app_colors.dart:138` (`brandZoom = Color(0xFF0B5CFF)`); exactly one Dart call site via the token (`meeting_map_screen.dart:1470`); hex elsewhere only in a comment (`:1472`) and the three inherent web hardcodes (manifest + meta tag cannot reference a token — not a finding).
- **Pack 5 transfer — no landing place:** exactly one HTML file in the tree (`web/index.html`), zero `.css` files; `--color-brand: #0B5CFF` has nowhere to land today. Remains Glenn decision D3.
- **Focus trap:** framework-provided (`DialogRoute` `FocusScopeNode`, SDK `routes.dart`); 0 `showGeneralDialog`; all 3 `barrierDismissible: false` dialogs have explicit exits.
- **Reduced motion:** invariant 6 holds — `disableAnimations` read only in `app_motion.dart:71,128`; every animated surface (Ken Burns, twinkle, breath pacer, Lottie auras, guide bob/aura) consults it. No miss.
- **Touch targets (corrected 24×24 AA bar, SC 2.5.8 — not the book's mislabeled 44):** zero sub-24 targets among 70 `IconButton`s (all default 48 constraints) and all 38 `GestureDetector`/`InkWell` sites. Borderline-not-filed: constellation title rename row (`constellation_screen.dart:435-441`) is ~20–24 px tall; exact height cannot be measured from code.
- **Live regions:** 2 dedicated sites (grounding, onboarding) + framework `SnackBar` live region (SDK `snack_bar.dart:829-832`); both custom `_toast` helpers are `SnackBar`-backed. No dropped toast announcement — the one silent status is RT-B3.
- **Ticket FSM:** await-then-refresh, buttons disabled while working (`support_tickets_screen.dart:248-283`); 280-char cap is a single shared constant (`TicketService.maxNoteLength`); journal empty rule cannot drift (all 6 writers guard/non-empty).
- **Lists:** every unbounded list is lazy (11 `ListView.builder` + 14 `ListView.separated` sites); no list approaches 1,000 rows in practice (meeting list bounded by radius + 7-day window + 30 online; journal virtualized; constellation stars canvas-drawn, ~80). Deferred loading zero hits with nothing justifying a split; barrel files zero hits (`^export`: 0 in `lib/`).
- **Testing pyramid:** maps cleanly otherwise — static types → `flutter analyze`; unit → `flutter test` (81 files); component → semantics-role queries where they matter; network fakes all at the HTTP boundary (zero mockito, zero Fake/Stub service classes, no internal-function mocking). N1, N4, N5 (probe half), N6, N7, N8, N9 all verified landed at `1226aec`.
- **Pack 9 gate as printed cannot run here (correction, not a defect):** `tools/package.json` has no `scripts` key; `test/rules/package.json` has only `"test": "node firestore_v2_security_matrix.mjs"`; zero `.ts` files / zero ESLint config, so `tsc --noEmit` has nothing to check. The gate is a command line, not a workflow (no `paths:`, no `concurrency:`, no SHA pins) — workflow ownership stays with the Git/CI-CD audit (A-M1/P6/P7/P9/P14).
- **Pack 10 templates:** no application surface — zero `.html`/`.js` files outside `web/`; all three templates are specs for a future web UI (TCS Web Companion, D2).
- **Dedup honoured:** D4 back-behavior (guide overlay, `dashboard_screen.dart:909`, sibling of the shell `PopScope`, no own `PopScope`) verified still present in mechanism but already recorded in `SESSION_HANDOFF.md:679` — not re-filed. #80 doubling fix, #77 pink gate, X-M1–X-M19 (incl. X-M3–X-M6 perf, X-M9 web viability, X-M13), M1/M2, outbox single-attempt by-design, B-M7/Q6, D-F1/D-F2/D-F4/D-F5 — read, none re-filed. PR #103 verified read-only via `gh api`: open draft, PDF 1,585,956 bytes (byte-exact), README entry 4,308 bytes — untouched, merge is Glenn's call.

## (d) What cannot be verified from code

- **Contrast ratios:** no new gap filed — #77 already filed, not re-filed. A ratio needs rendered pixels (or a computed luminance pair with the actual scrim/opacity stack, e.g. text over `ThemedBackground` artwork at 0.34–0.88 opacity over a gradient).
- **Real keyboard focus order / focus visibility on device:** code says default document-order traversal with framework highlights, but whether focus is *visible* (highlight colour vs. dark/celestial backgrounds) and whether any screen's order feels wrong needs a keyboard/switch-access pass on the Moto G — also the device leg RT-B4's test would stand in for on host.
- **TalkBack announcement of `SemanticsData.tooltip`:** SDK-verified that a `Tooltip` message becomes the semantics `tooltip` property, not the `label`; whether TalkBack announces that property on focus in this Flutter version is a platform-behaviour question. RT-B1 is filed on the stronger ground (the 8 sites have neither label nor tooltip), so it does not depend on the answer.
- **Whether the RT-B2 controls are reachable by switch access:** switch access drives the same focus traversal as a keyboard, so the RT-B2 sites are almost certainly unreachable there too — inference from the missing `Focus`, not a device observation.
- **Touch-target heights that depend on text metrics:** the constellation title rename row and any `Row(mainAxisSize: min)` tappable whose height is just a text line cannot be measured to the pixel from source; a 320 dp / 2.0× pump would settle them.
- **Whether a `SharedPreferences.setString` failure (RT-C1's trigger) ever occurs in practice** — no device run, no CI run; the finding is a code-shape verification, not an observed failure.
- **Actual meeting-list row counts in the wild** — depends on live BMLT/TSML data and the user's radius; the code bounds it but no measured maximum exists.
- **Whether RT-D1's test actually fails if the icon changes** (needs the one-line widget fix + a `flutter test` run) and **whether a mid-suite emulator stall (RT-D2) reproduces** (needs a stopped-emulator run mid-suite; the boot-dead case is already covered by the landed probe).
- **Whether the rules matrix passes on a live emulator at this head** (needs an emulator run; already open in the first audit's §(d)).
- **PWA install/offline behaviour, icon artwork, viewport mis-scale on a real phone, `flutter build web` viability** (X-M9 open question: SQLCipher + committed `jniLibs` `.so` may block web) — carried from the supplementary audit; unchanged.
- **Frame-level behaviour of any list on a 4 GB Moto G** — device-side only; X-M6 already covers the measurement gap.

## (e) Book corrections applied while auditing

- **C1 — touch target:** Pack 7's "WCAG 2.2 AA" row says 44×44 px; WCAG 2.2 SC 2.5.8 Target Size (Minimum), Level AA, requires **24×24 CSS px**. 44×44 is SC 2.5.5 Target Size (Enhanced), Level AAA (and Apple HIG). All touch-target checks in this audit used the corrected 24 px AA floor.
- **C2 — `animate-in` is NOT core Tailwind:** v4 needs `tw-animate-css` (`@import "tw-animate-css";`); v3 needs the `tailwindcss-animate` plugin; shadcn deprecated `tailwindcss-animate` in favor of `tw-animate-css` on 19 Mar 2025. Without the import the class silently does nothing and the build still passes.
- **C4 — Bun translation:** every npm/npx command translates to `bunx`/`bun run` (Glenn's TS runtime is Bun — do not re-platform). Verified correct as a translation; it just has no runnable target in this repo (see §(c)).
- **C7 — Pack 9's CI gate is a command line, not a workflow:** no `paths:`, no `concurrency:`, no SHA pins. Workflow ownership stays with the Git/CI-CD audit.
- **C8 — "10,000 rows @ 60fps" is the book's unsourced claim:** not cited as measured anywhere in this audit.
- **C10 — Pack 5's v4 migration content is greenfield-only:** no `tailwind.config.js` exists anywhere; nothing to migrate.
- **C15 — the book's `/api/v1/notes` example endpoint exists nowhere:** the hub is `:8000` FastAPI with `/ask`, `/stream`, `/rules/search`.

## (f) Decisions for Glenn — OPEN QUESTIONS (recorded, NOT decided)

- **D1** Recovery web shell — keep Flutter web, or ever build a React dashboard?
- **D2** TCS Web Companion stack — Hono pick stands, or React 19 + Tailwind v4?
- **D3** Adopt `--color-brand: #0B5CFF` as the canonical web brand token? (No landing place exists today — adopt when a web UI / artifact page is first built, not before.)
- **D4** Pack 7 a11y checklist as the shape for Recovery's Flutter Semantics work? (This audit used it as the lens; the three MAJORs are the evidence for its value.)
- **D5** Pack 9 CI gate adoption for any future web UI (Bun-translated)?
- **D6** Tailwind v4 vs v3 for any greenfield web UI?
- **D7** TanStack Table + Virtual as the shape for any future 1,000+ row web list? (Note: no list in this repo approaches 1,000 rows today — see §(c).)
- **D8** `tw-animate-css` vs hand-rolled keyframes for shadcn-style animations?

## Fit note (restated)

Reference + vocabulary, NOT a description of shipped code. NO live React surface in any of Glenn's repos — Recovery's web shell is Flutter web (`web/index.html` = Flutter bootstrap, `flutter_bootstrap.js`; `web/manifest.json`; theme-color `#0B5CFF`), zero React, zero Tailwind. No finding in this report is filed against any repo's "React code". What transfers: the Tailwind layout vocabulary for plain HTML/JS artifact pages; Pack 5's `@theme` tokens as the shape for the brand colour (`#0B5CFF`, `app_colors.dart:138` brandZoom); Pack 7's a11y checklist as the shape for Recovery's Flutter Semantics work (this audit's MAJOR cluster); Packs 4/6/9 as the spec for the future TCS Web Companion.
