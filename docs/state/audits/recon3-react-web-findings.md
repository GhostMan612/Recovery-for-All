# Recon-3 Re-audit — React/Tailwind + HTML/CSS/JS lenses, GhostMan612/Recovery-for-All

- **Re-audit date:** 8 Dec 2026 ~10:00 CST
- **Checked against:** live main `0fa7641` ("docs(state): refresh REPO_STATE snapshot — Wave 2 complete (8 Dec 2026) (#158)"), via `gh api` contents API only (no fetch / checkout / clone). Files fetched at `ref=0fa7641` into `files/` beside this report.
- **Source audits:** `~/workspace/recovery-prs/react-tailwind-10pack-audit-2026-12-04.md` (11 findings, audited head `1226aec`) and `~/workspace/recovery-prs/html-css-js-10pack-audit-2026-12-04.md` (4 findings, same head).
- **Status source:** `~/workspace/recovery-prs/reconciliation-local-spec-2026-12-04.md` §6 + Wave 2 merge table.
- **Merge SHAs verified live via `gh api pulls/<n>` (all `state=closed, merged=true`):** #114 `d6cd6b2` (merged 2026-12-06T20:26:54Z) · #116 `8288edf` (2026-12-06T21:14:23Z) · #118 `da374cf` (2026-12-07T00:33:52Z) · #135 `f3162d3` (2026-12-08T12:01:36Z).

## Verdict counts (15 finding lines: 11 React + 4 HTML; RT-A1 and W7-residual are the same fix counted on both audits)

- **DONE: 12** — RT-B1, RT-B2, RT-B3, RT-B4, RT-C1, RT-C2, RT-C3, RT-D1, RT-D2, RT-A1, H1, W7-residual
- **DECISION-GATED: 1** — RT-C4 (P-RT-10)
- **DEVICE/LAPTOP-ONLY: 0** (no finding in these two lenses is device-only; device-only *proof* items are listed separately below)
- **OPEN-BUILDABLE: 2** — WEB-CI-1, WEB-CI-2

## Findings (one line per finding: id, verdict, evidence)

- RT-B1 (MAJOR, Pack 7, P-RT-1) — DONE — all 8 unlabeled `IconButton`s now carry `tooltip:` on main `0fa7641`: `lib/screens/settings_screen.dart:1920` `tooltip: 'Delete model'`, `:1979` `tooltip: 'Download model'`; `lib/screens/dashboard_screen.dart:315` `tooltip: label` (mood check-in button); `lib/screens/community_feed_screen.dart:1122` `tooltip: 'Close'`; `lib/screens/constellation_screen.dart:923` `tooltip: 'Close'`; `lib/widgets/companion_guide_overlay.dart:454` `tooltip: 'Close'`; `lib/screens/coping_tool_screen.dart:72` `tooltip: 'Back'`; `lib/screens/daily_reflection_screen.dart:347` `tooltip: 'Back'` — merged PR #114, squash `d6cd6b2`.
- RT-B2 (MAJOR, Pack 7, P-RT-2) — DONE — all 4 primary tap-only actions are now `InkWell` (focusable) on main: `lib/screens/coping_tool_screen.dart:99`, `lib/screens/gratitude_entry_screen.dart:166`, `lib/widgets/native_resources_grid.dart:100`, `lib/widgets/dashboard_sections.dart:443` — merged PR #114, squash `d6cd6b2`. (SkyCrown `dashboard_sections.dart:289` still a raw `GestureDetector`, as the audit explicitly cleared it — keyboard path exists via the Medicine Wheel `ToolCard`; not a regression.)
- RT-B3 (MAJOR narrow, Pack 7, P-RT-3) — DONE — fellowship handshake instruction is now a live region on main: `lib/screens/fellowship_sync_screen.dart:727` `liveRegion: true` (comment at `:720` cites the status role) — merged PR #114, squash `d6cd6b2`.
- RT-B4 (PROCESS, Pack 7, P-RT-4) — DONE — keyboard-traversal test exists on main: `test/keyboard_traversal_test.dart` drives `tester.sendKeyEvent(LogicalKeyboardKey.tab)` (`:102`) and `.enter` (`:171`, `:200`, `:238`, `:274`) — merged PR #114, squash `d6cd6b2`.
- RT-C1 (MINOR, Pack 4, P-RT-5) — DONE — quest persist now snapshots-then-rolls-back on failure on main: `lib/features/circle/application/cooperative_quest_coordinator.dart:125-126` snapshot comment, `:192-200` `_persistThenRollback` restores pre-tap state + increments `persistFailures` (`:42-46`), `:206` `_tryPersist` returns bool — merged PR #135, squash `f3162d3`.
- RT-C2 (MINOR, Pack 6, P-RT-6) — DONE — one shared SOS phone validator on main: `lib/services/sos_notification_service.dart:32` `minPhoneDigits = 7`, `:46` `validatePhoneNumber`, `:55` `isValidPhoneNumber`, `:62` shared `phoneInputFormatter`; used by Settings (`lib/screens/settings_screen.dart:1278` `validator: SosNotificationService.validatePhoneNumber`) and onboarding (`lib/screens/onboarding_screen.dart:158` `validatePhoneNumber(...)`) — merged PR #135, squash `f3162d3`.
- RT-C3 (MINOR, Pack 6, P-RT-7) — DONE — workbook import validates content + size before copy on main: new `lib/services/workbook_import_validation.dart` (`:26` `%PDF-` magic header, `:23` 50 MB cap, `hasPdfHeader`, `sanitizeWorkbookFileName`); `lib/screens/custom_workbook_screen.dart:114` calls `validateWorkbookImport` before the copy (`:130` comment "Validation-before-copy (QA-A6 / RT-C3)") — merged PR #118, squash `da374cf`.
- RT-C4 (MINOR gated, Pack 8, P-RT-10) — DECISION-GATED — zero Core Web Vitals measurement on main: grep for `web-vitals` / `PerformanceObserver` / `LargestContentfulPaint` / `cumulative-layout-shift` in `web/index.html` + `web/manifest.json` returns nothing; gated on X-M9 (`flutter build web` viability — SQLCipher + committed `jniLibs` `.so` may block web) and on a reporting-sink decision (no analytics dependency). Do not build before the gate clears.
- RT-D1 (MINOR, Pack 9, P-RT-4) — DONE — both halves on main: widget half — chatbot send FAB now labelled, `lib/screens/chatbot_screen.dart:774` `tooltip: 'Send message'`; test half — `test/journal_security_closure_test.dart:180` now `find.byTooltip('Send message')` (no `find.byIcon` left in that file) — merged PR #114, squash `d6cd6b2`.
- RT-D2 (MINOR, Pack 9, P-RT-8) — DONE — per-test timeout in the rules matrix on main: `test/rules/firestore_v2_security_matrix.mjs:80-82` comment "(P-RT-8 / RT-D2)", `:86` `TEST_TIMEOUT_MS` = 30 s (env-overridable via `RFA_RULES_TEST_TIMEOUT_MS`), `:87-97` `timeoutReject`, `:100` `Promise.race([fn(), timeoutReject(TEST_TIMEOUT_MS)])` in `runTest` — merged PR #135, squash `f3162d3`.
- RT-A1 (NIT, Pack 5, P-RT-9) — DONE — favicon is 32×32 on main: `web/favicon.png` fetched at `0fa7641` reports `PNG image data, 32 x 32, 8-bit/color RGBA` via `file` (2,319 bytes; PIL confirms `(32, 32) RGBA`) — merged PR #116, squash `8288edf`. Confirmed, do NOT re-open.
- H1 (MINOR, Pack 1) — DONE — all four PWA icons are the real app icon on main, not Flutter defaults: `web/icons/Icon-512.png` (512×512) visually read from the fetched bytes — neon compass-star in teal/gold/blue on dark slate, NOT the Flutter "F" chevron; `Icon-192.png` 192×192, `Icon-maskable-512.png` 512×512 with all four corners opaque slate `(52, 62, 72, 255)` (maskable-safe); `web/index.html:28` apple-touch-icon still points at `icons/Icon-192.png`, now the real art; `pubspec.yaml` now has a `web:` launcher-icons entry (`image_path: assets/images/app_icon_circle.png`) — merged PR #116, squash `8288edf`.
- WEB-CI-1 (MINOR, Pack 9) — OPEN-BUILDABLE — no static validation of the web shell in CI on main: `.github/workflows/cmake-multi-platform.yml` (3,915 bytes at `0fa7641`) contains zero hits for `html-validate` / `playwright` / `flutter build web`; shell files still hand-editable with no machine check. Fix: one new step in the `flutter-quality` job (`npx -y html-validate@<pinned major> web/index.html` + a JSON-validity check on `web/manifest.json`) plus a `.htmlvalidate.json` tuned for the `$FLUTTER_BASE_HREF` placeholder; do NOT add Playwright (B-M7 owns that). Constraint: workflow file — this VM's token cannot push `.github/workflows/*`, so the fix is buildable here only as a patch file for Glenn's browser/laptop to apply (precedent: `~/workspace/recovery-prs/recon2-workflow-patches/`).
- WEB-CI-2 (MINOR, Pack 9) — OPEN-BUILDABLE — CI Node toolchain still unpinned on main: `.github/workflows/cmake-multi-platform.yml:70-71` still `npx -y firebase-tools setup:emulators:firestore` / `npx -y firebase-tools emulators:exec …` (floating latest), no `setup-node` anywhere, "Show toolchain" step only prints `node --version` (`:46`). Fix: add `actions/setup-node@v4` pinned (20 vs 22 is Glenn's call) + pin `firebase-tools@<version from the last green CI log, not latest blind>` at both `:70` and `:71`. Same workflow-push constraint as WEB-CI-1: patch file only, Glenn applies.
- W7-residual (NIT, carried forward) — DONE — same fix as RT-A1: `web/favicon.png` is 32×32 on main (see RT-A1 evidence) — merged PR #116, squash `8288edf`.

## Regression spot-check (audit §(c) closed items, not findings — no regression found)

- W1–W6 still closed on main: `web/index.html:2` `<html lang="en">`, `:20` viewport, `:21` description, `:22` theme-color `#0B5CFF`, `:33` title "Recovery for All", `:37` noscript; `web/manifest.json:6-7` theme/background `#0B5CFF`, `:9` `orientation: portrait-primary`.
- `pubspec.yaml` web config: `background_color: "#0B5CFF"`, `theme_color: "#0B5CFF"` — but see the maskable-bg decision item below (the maskable PNGs themselves were composited onto slate, not BrandZoom).

## Decision-gated items (do NOT mark OPEN-BUILDABLE)

- P-RT-10 / RT-C4 — Web Vitals instrumentation, gated on X-M9 (`flutter build web` viability) + reporting-sink decision; no measurement exists on main (see RT-C4 above).
- #116 maskable background — builder chose the icon's own dark slate `#343E48` for the maskable PNGs (recorded in `pubspec.yaml` comment at main: "composited onto the icon's own dark slate (#343E48, sampled from the source art)"); Glenn's call whether it stays `#343E48` or flips to BrandZoom `#0B5CFF` — one-line flip, do NOT silently treat `#343E48` as settled. (The non-maskable icons / `background_color` in pubspec already use `#0B5CFF`.)
- D1 monetize — named in the brief as decision-gated; outside these two lenses, not re-verified here.
- D2 signing route — named in the brief as decision-gated; outside these two lenses, not re-verified here.
- D3 release.yml order — named in the brief as decision-gated; outside these two lenses, not re-verified here.
- Q23 coverage floor — named in the brief as decision-gated; outside these two lenses, not re-verified here.
- uuid / firebase-admin 14 — named in the brief as decision-gated (v14 needs Admin modular API + Node ≥ 22; uuid@9.0.1 advisory unaddressed until then); outside these two lenses, not re-verified here.
- GGUF spec values D13 (30-day lease) / D14 (2x gate) — Glenn's to change, never in a PR; outside these two lenses, not re-verified here.
- Dart P9 / P12 / P14 / P27 / P29b — named in the brief as decision-gated; outside these two lenses, not re-verified here.
- Git P12 / P13 / P14, Rules 9 / 10 / 12 — named in the brief as decision-gated; outside these two lenses, not re-verified here.
- QA Q6 / Q16 — named in the brief as decision-gated; outside these two lenses, not re-verified here.
- Play Billing P-PB-1 / P-PB-2 / P-PB-3 / P-PB-5 / P-PB-6 / P-PB-9 — named in the brief as decision-gated; outside these two lenses, not re-verified here.
- Flutter Play Billing P-FP-2 – P-FP-6 — named in the brief as decision-gated; outside these two lenses, not re-verified here.

## Device / laptop-only items (proof that cannot come from this VM; not findings)

- H1 device proof — installed-PWA home-screen icon / splash appearance on a real phone (`flutter build web` + install) was never verified from this VM; the PNG art itself is verified correct above, the on-device render is not.
- RT-B1 device proof — whether TalkBack actually announces the `SemanticsData.tooltip` property on focus in this Flutter version (SDK-verified it lands in `tooltip`, not `label`); the 8 sites now have tooltips, the announcement behaviour needs a device pass.
- RT-B2 device proof — real keyboard focus order / focus visibility on device (highlight colour vs dark/celestial backgrounds); the host traversal test (`test/keyboard_traversal_test.dart`) stands in for it.
- RT-C4 / X-M9 device proof — whether `flutter build web` even succeeds on this stack (SQLCipher + committed `jniLibs` `.so`); laptop/device gate, blocks P-RT-10.
- WEB-CI-1 / WEB-CI-2 application — the workflow patches are buildable from this VM but applying them needs Glenn's browser/laptop (token lacks `workflow` scope).

## Method note

- Every `file:line` above was read from bytes fetched via `gh api repos/GhostMan612/Recovery-for-All/contents/<path>?ref=0fa7641` and decoded locally (fetch script + fetched files kept in `files/` beside this report; tree listing via `git/trees/0fa7641?recursive=1`, 1,024 paths). PR merge SHAs were read live from `gh api pulls/<n>` (`merged`, `merge_commit_sha`, `merged_at`), not copied from the spec alone — all four agree with the spec's Wave 2 table.
- No builds, commits, pushes, PRs, or merges were performed. No git fetch / checkout / clone.
