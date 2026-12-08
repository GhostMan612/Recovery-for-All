## Decision

WIRE, per Glenn's explicit decision. This overrides the audit's delete recommendation (adversarial-audit-2026-12-04 §D4) and the reconciliation spec's Option A — nothing is deleted.

## What this does

Mounts the dead-till-now companion-guide overlay + service in the dashboard so a user can actually see it end-to-end:

- **Mount point: shell level, above the `IndexedStack`** (`dashboard_screen.dart`). The bubble floats across tabs, since the tutorials reference routes app-wide, not just Path. Decided from the shell's structure: the `body` is a `PopScope` > `IndexedStack`, so the overlay goes in as a second child of a new shell-level `Stack` (sibling of the `PopScope`, not inside it). The overlay renders `SizedBox.shrink` until a tutorial is eligible, and its root `Stack` is hit-test transparent outside the bubble, so it cannot swallow taps aimed at the tab bodies. The SOS FAB stays above it (Scaffold slot), and the expanded panel covers only the body, never the AppBar or navigation bar.
- **Coexistence rule with `TutorialChatbotDialog`:** the dialog is the first-run chatbot tutorial; the overlay is the persistent guide. The overlay mounts only once the dialog is out of the way: `_guideOverlayReady = !widget.isFirstLaunch || _chatbotTutorialDismissed`. Returning users (`isFirstLaunch: false`, the only way the dashboard is reached except right after onboarding) get the overlay immediately; on a first launch it mounts only after the dialog is dismissed. Dismissal is tracked via the `showDialog` future, which completes on **every** dismissal path (close button, barrier tap, system back) — not just `onClose`.
- **Settings toggle + reset** (Appearance section, same `ValueListenableBuilder` shape as Reduce motion): a `Companion guide` switch and a `Reset` for guide progress (`resetAllProgress`), with a SnackBar confirmation. The toggle is live — no restart or remount needed.
- **Service now emits on mutation:** `markCompleted` / `dismissTutorial` / `resetAllProgress` used to write prefs and stop there, so a mounted overlay kept showing the finished tutorial until the next app launch. They now push the recomputed eligible list to the existing `eligibleTutorials` stream (shared `_eligibleTutorials` helper, so "next" can't disagree between the two paths). Note: nothing ever calls `CompanionGuideService.initialize()`, so the stream is only fed by these emits — the overlay's initial load still goes through `getNextEligibleTutorial` directly.
- **Must-fix (a) — hardcoded `Colors.black`:** the notification-dot border is now `colorScheme.onPrimary` (the dot is a `primary` fill; a hardcoded black ring vanishes against it in dark mode). The scrim (`Colors.black` 0.3) and the panel shadow (`Colors.black` 0.4) are intentionally left as-is: a scrim and a shadow are mode-independent dark veils by design, not foregrounds.
- **Must-fix (b) — aura/bob tickers:** the `.repeat()` calls in `initState` are replaced by `_syncMotionRepeat()`, which starts/stops the repeats from the motion setting and re-syncs when the Settings toggle flips mid-session. Reduce-motion is read only via `AppMotion` (invariant 6 sanctions `platformReduceMotion` in `initState`; `splash_screen.dart:51` is the precedent); low-end joins it, matching `build()`'s own reduced-motion condition.
- **Dead params removed:** the overlay's `petService` and `onClose` constructor params were never read anywhere (verified by grep — zero uses). The dashboard has no pet-service instance to pass: `RecoveryPetService` is a statics-only class (every call site uses static methods; the pet state owner is `dashboardDataProvider` per invariant 8), and the overlay loads its pet via the static `ensureHatched()`. No second pet-service owner is created. The constructor is now just `guideService`.
- **New prefs key:** `companion_guide_enabled_v1`, pinned in invariant 3 (`REQUIRED_KEYS`, owner `services/companion_guide_service.dart`; 77 → 78 keys, AGENTS.md count updated). The three pre-existing guide keys were already pinned; no gate work was needed for them.
- **Tests:** new `test/companion_guide_overlay_test.dart` (4 widget tests, #75 dashboard-shell pattern — real `DashboardScreen`, static data notifier, in-memory DB, bounded pumps): bubble visible when a tutorial is eligible; nothing rendered when none is eligible; Settings toggle hides/shows the bubble live; first launch holds the overlay until the chatbot dialog is dismissed.

## Verification

- Python gates pass locally: `tools/verify_invariants.py` (14 invariants), `tools/verify_no_hardcoded_colors.py`, `tools/selftest_invariant3.py` (confirms `KEY_PAT` sees the new key).
- **Not run locally:** no Flutter/Dart SDK on this VM, so `flutter analyze` / `flutter test` did not run here — **CI is the gate**. The new widget tests are unproven until CI runs them.
- No schema change, no new dependency, no cloud write.

## Follow-ups found while building (not in this PR)

- **Invariant 9 gate bug (verified in code):** `SCHEME_PANEL` in `tools/verify_invariants.py` is `colorScheme\.\.(?:surface|...)` — it requires a *double dot* after `colorScheme`, which never occurs, so the window pass can only ever fire via `APP_ACCENT_FILL`. That is why the `Colors.black` border survived the gate on `main` even though the comment at :755 lists it as a pairing the statement-based scan was supposed to catch. Fixing the regex is a separate gate-fix PR (it changes gate behaviour repo-wide and needs a full-tree check first) — deliberately not folded in here.
- **Android back while the tutorial panel is expanded** exits (or goes to the back target) instead of collapsing the panel; the panel currently dismisses via tap-outside / close button only. Pre-existing overlay behaviour, unchanged by the mount.
- Device check still needed before merge: bubble drag/collapse, first-run handover, toggle live on a real device.

## Files

- `lib/screens/dashboard_screen.dart` — shell-level mount + dismissal tracking
- `lib/screens/settings_screen.dart` — Appearance toggle + reset
- `lib/services/companion_guide_service.dart` — enabled notifier + emit-on-mutation
- `lib/widgets/companion_guide_overlay.dart` — dead params removed, repeat gating, `onPrimary` border, enabled gating
- `tools/verify_invariants.py` — new key pinned; stale "(currently unmounted)" note fixed
- `AGENTS.md`, `SESSION_HANDOFF.md` — key count + handoff entries
- `test/companion_guide_overlay_test.dart` — new
