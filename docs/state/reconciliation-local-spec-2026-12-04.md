# Recovery-for-All — Local-Model Reconciliation Spec

**Date:** 2026-12-04 / 2026-12-05
**Repo:** GhostMan612/Recovery-for-All
**Status: DRAFT** — written while the reconciliation is still in flight. Sections 1–4 are
complete as specified. The PR/merge table (§6) is filled in only for work already merged;
the remaining rows are completed when the last workers report and the merge waves land.
**Do not treat this draft as the final report** — the coordinator's final report to Glenn
is the authoritative record of what merged.

**Ground truth at writing:**
- Audit: `~/workspace/recovery-prs/adversarial-audit-2026-12-04.md` (main `41fc2a7`,
  verdict NOT reconciled, 22 MAJORs + 4 dead features D1–D4).
- Critical path fixed and merged: PR #79 (`fix/preexisting-main-failures`) merged
  2026-12-05T00:21:46Z as merge commit `d27672a` (parents `41fc2a7` + `6ad34f4`),
  CI run 47447463387 green (1129 passed, 0 failed, 1 skipped). Main is now `d27672a`.
- Main CI on the merge commit: run 47453805146 — check before trusting main-green.
- All reconciliation PRs built off old main `41fc2a7` were rebased onto `d27672a` on
  2026-12-05 ~00:25 UTC (27 branches, all clean, force-pushed). CI re-runs were
  triggered by those pushes; merge each PR only when `gh pr checks` is ALL green
  on its current head (both jobs, no failing, no pending).
- No Flutter/Dart SDK on this VM. CI is the only analyze/test gate. Moto G smoke
  testing is Glenn's step.

---

## 1. D1–D4 decisions — WIRE (decided 4 Dec 2026, 23:38 CST)

**Glenn's decision: WIRE all four, fully, end-to-end.** This OVERRIDES the delete
recommendation this section originally carried (kept in this file's git history for the
record). All four dead features are now user-reachable; all four wiring PRs are merged.
No tables or columns were dropped; schema stayed v18; no new schema version was needed
for any of the four. The v18 deletion-migration shape in old §1.4 is VOID (see §1.4).

| Feature | PR | Merge commit | CI run (both jobs green) |
|---|---|---|---|
| D1 cooperative quests | #97 | `c140277` | 47485520592 |
| D2 journal labels | #99 | `1226aec` | 47494673079 |
| D3 support tickets | #96 | `d3a8098` | 47486591153 |
| D4 companion guide | #100 | `c867cac` | 47489561924 |

Main after the four merges: `1226aec`. Device verification for the four (on-device pass
of each flow) is Glenn-side — see §3.

### D1 — Cooperative-quest slice: WIRED (merged #97, `c140277`)

**Pre-wire evidence (audit §D1, verified from code):** `lib/features/circle/application/cooperative_quest_coordinator.dart:12`,
`lib/features/circle/ui/cooperative_quest_card.dart:10`,
`lib/features/circle/domain/circle_member.dart:15`, `quest_contribution.dart:10`,
`cooperative_quest.dart:10`, `quest_membership.dart:10`. Only references outside their
own files were in `test/circle/cooperative_quest_test.dart` and
`test/category_platform_e2e_journey_test.dart`. No screen instantiated the coordinator
or the card; `WellbrietyCirclesScreen` was a static external-link list. Distinct from the
*live* solo-quest system (`QuestProgressor`, rendered inline in
`pet_home_screen.dart:993-1081`).

**What landed:** "Circle Quests" section at the top of `WellbrietyCirclesScreen`
(reached from the dashboard's Wellbriety Circles card), one `CooperativeQuestCard`
per quest from a `CooperativeQuestCoordinator`, driven by `questsNotifier`. Join swaps
the card to Leave + Contribute; Contribute records one contribution per tap; progress
updates live. The screen is now a `StatefulWidget`; the dashboard call site is unchanged.
- **Persistence:** new key `coop_quest_state_v1` — one versioned JSON blob (memberships
  + per-quest counts + processed contribution ids), restored in `initState`,
  auto-persisted best-effort on every mutation. Pinned in invariant 3. Counts are
  local-only collective counts (this device only); no sync exists yet. The processed-ids
  list is unbounded by design — flagged in the PR body as needing a cap if quests ever
  gain a server round-trip.
- **actorRef:** fellowship Ed25519 public key (`FellowshipAttestationService.publicKeyB64()`),
  the established per-install peer identity for circle features. Resolving it lazily
  mints the keypair on first opening the screen; if secure storage is unreadable the
  section shows an honest "unavailable" note. Tests inject coordinator + actorRef, so
  the widget test never touches secure storage.
- **Fix folded in:** `joinQuest`/`leaveQuest` now call `_notify()` (they didn't, so the
  card would never have swapped Join for Leave).
- **Tests:** new `test/circle/cooperative_quest_screen_test.dart` (join → Contribute
  0/5 → 1/5 → 2/5 → Leave hides Contribute; fresh-coordinator `restore()` restart
  survival). Solo-quest system untouched; schema untouched (v18).

### D2 — RP-05a journal labels: WIRED (merged #99, `1226aec`)

**Pre-wire evidence (audit §D2):** `lib/features/journal/application/journal_label_service.dart:26`
(`JournalLabelService`, enum `JournalLabel` at `:17`). Only caller was
`test/rp05_journal_labels_test.dart`. No screen set or displayed labels; the
`journal_entries.labelsEncrypted` column (schema v17) had no production reader or
writer.

**What landed:** label picker (chip multi-select over the 6-label enum) in the journal
editor, saving via `JournalLabelService.setLabels` and seeding from `labelsFor` when
editing an existing entry; labels displayed as chips on entries in the journal list;
label filter (All + 6 labels) above the list. Encryption path unchanged — labels stay
AES-GCM ciphertext in the existing v17 `labelsEncrypted` column; no schema change.
- **Tests:** `test/journal_labels_wiring_test.dart` (set labels → editor shows them
  selected → list shows chips → filter narrows). Harness fixes needed in CI: bounded
  `pumpUntil` instead of `pumpAndSettle` (a blinking TextField cursor reschedules frames
  forever); filter waits on the positive condition (labelled text/chip present, not just
  the unlabelled entry vanishing); tests unmount the tree in `try/finally` before
  `tearDown` closes the DB (the Drift watch stream otherwise hangs the close).
- **Environment note:** the D2 builder installed Flutter 3.47.7 at
  `~/workspace/flutter-sdk/flutter` on this VM and symlinked `libsqlite3.so` — local
  `flutter test` now works here, including Drift in-memory-DB tests. (Previously: no
  Flutter/Dart SDK on this VM.)

### D3 — RP-05b support tickets: WIRED (merged #96, `d3a8098`)

**Pre-wire evidence (audit §D3):** `lib/features/tickets/application/ticket_service.dart:17`
(`TicketService`), `lib/features/tickets/domain/ticket_fsm.dart:22` (`TicketFsm`),
`:12` (`TicketStatus`). Only callers were `test/rp05_ticket_fsm_test.dart` and
`test/schema_migration_test.dart` (one row, to prove the table migrates). No screen
created, listed, or transitioned a ticket; `support_tickets` had no production
writer/reader.

**What landed:** `lib/screens/support_tickets_screen.dart` — inbox listing via
`TicketService.list` (updatedAt desc) with status chips, dates, reopen counts; tap →
detail sheet with decrypted note, status, created date, reopen count, and ONLY the
FSM-legal next transitions (buttons derived from `TicketFsm.canTransition`, the chain
never hardcoded in UI); Reopen when done/canceled via `TicketService.reopen`. Create
flow: category picker + note (280-char cap with live counter) → `TicketService.create`.
Entry: "Support tickets" row in Settings' "7th Tradition & Support" section. UI copy
states tickets are stored only on this device.
- **Categories (screen's choice, flagged in PR body):** `safety`, `meeting`, `app`,
  `fellowship`, `other` — fixed list in the screen, not a domain enum (the service takes
  a free String; existing tests use only `safety`/`meeting`).
- **IDs:** `ticket_<millisecondsSinceEpoch>` (repo convention, cf. `coach_…`, `meeting_…`).
- **Unchanged by design:** local-only under C5 — no remote write, status sync, or
  network call; `assertNoRemoteWrites` untouched; no schema change (v18).
- **Tests:** `test/support_tickets_screen_test.dart` (2 widget tests: create-through-UI
  → appears in list, counter `N / 280`, note stored encrypted; detail sheet advances
  faq → queued → inProgress → waitingForYou → unconfirmedDone → done via offered
  buttons only, reopens from done → queued with reopenCount 1). Took 3 CI rounds
  (analyze infos, bottom-sheet animation timing, ambiguous `'Safety'` matcher).

### D4 — Companion-guide overlay + service: WIRED (merged #100, `c867cac`)

**Pre-wire evidence (audit §D4):** `lib/widgets/companion_guide_overlay.dart:27`,
`lib/services/companion_guide_service.dart:20-23`. No file imported the overlay; the
service's only consumer was the dead overlay itself. The live tutorial surface was
`TutorialChatbotDialog` (`lib/screens/dashboard_screen.dart:740`). Known since the
18 Nov UI/UX audit; still unmounted.

**What landed:** overlay mounted in the dashboard shell as a sibling of the `PopScope`,
above the `IndexedStack`, so the bubble floats across tabs (tutorials reference routes
app-wide). Renders `SizedBox.shrink` until a tutorial is eligible; hit-test transparent
outside the bubble; SOS FAB stays above it.
- **Coexistence rule:** `_guideOverlayReady = !widget.isFirstLaunch ||
  _chatbotTutorialDismissed` — returning users get the overlay immediately; first-launch
  users only after the chatbot dialog is dismissed (tracked via the `showDialog`
  future, which completes on every dismissal path).
- **Settings control:** Appearance section gains a `Companion guide` switch (live via a
  `ValueNotifier` on the service) + Reset progress button (`resetAllProgress` +
  SnackBar). New key `companion_guide_enabled_v1` pinned in invariant 3. Prefs key
  count corrected to **79** (main's prose said "seventy-seven" but the true count was
  already 78 after D1's key; D4's "seventy-eight" was also one short).
- **Must-fixes folded in:** notification-dot border `Colors.black` →
  `colorScheme.onPrimary`; aura/bob `.repeat()` replaced by `_syncMotionRepeat()` (starts/
  stops from the motion setting, re-syncs on mid-session toggle flips; reduce-motion
  read only via `AppMotion`); service now emits the recomputed eligible list on every
  mutation (completing/dismissing/resetting previously never updated the mounted
  overlay until relaunch); overlay's dead `petService`/`onClose` params removed (the
  dashboard has no pet-service instance to pass — statics-only; pet loads via
  `ensureHatched()`; no second pet-service owner created).
- **Mount bug found in CI:** the overlay auto-expanded on mount (fresh prefs →
  `_isExpanded = true`, full-screen panel covered the tab bodies and broke 2
  pre-existing shell tests + duplicated the avatar in tests). Fresh mounts now start
  collapsed (`?? true`); a stored `collapsed=false` still restores expanded.
- **Tests:** `test/companion_guide_overlay_test.dart` (4 widget tests on the #75 shell
  pattern). One test-only fix: the first-launch test dismisses the dialog via its Close
  button, not `handlePopRoute()` — verified against Flutter 3.47.7 framework source
  that system back pops the topmost (dialog) route before the shell's `PopScope` is
  consulted, so the harness quirk is a test artifact, not a production bug. Took 3 CI
  rounds (analyze info `use_build_context_synchronously` → `context.mounted`; the
  auto-expand mount bug; the dialog-dismissal harness quirk).
- **Not built:** Android back while the tutorial panel is expanded exits instead of
  collapsing the panel (pre-existing overlay behaviour, unchanged by the mount).

### 1.4 The v18 deletion-migration shape — VOID (no deletion happened)

The deletion-migration shape this section used to carry is retained in this file's git
history for the record only: Glenn decided WIRE (4 Dec 2026, 23:38 CST), so no
`support_tickets` table and no `journal_entries.labelsEncrypted` column was dropped.
Schema stayed v18 (FK rebuild from merged PR #81); none of the four wirings needed a
schema change.

**Open follow-up found during D4 (not built): invariant 9 gate bug, verified in code.**
`SCHEME_PANEL` in `tools/verify_invariants.py` is `colorScheme\.\.(?:surface|…)` — it
requires a *double dot* after `colorScheme`, which never occurs, so the window pass
can only ever fire via `APP_ACCENT_FILL`. That is why the `Colors.black` border in
`companion_guide_overlay.dart` survived the gate on main despite the comment at :755
listing it as a pairing the scan was supposed to catch. Fixing the regex is a separate
gate-fix PR (repo-wide blast radius); deliberately not folded into #100.

---

## 2. Ledger VERIFIED-vs-merged status gap

**The problem (audit §M18):** RP-01/02/03 and REA are marked `VERIFIED` in
`blueprints/SPEC_IMPLEMENTATION_LEDGER.md`, but they are already merged —
RP-01/02/03 as merge commit `13a15e3`, REA as merge commit `5eaf209`. That fits no
status in the ledger's own definitions: `VERIFIED` = "not merged",
`RELEASED` = "merged + CI green on the merge commit + evidence recorded". Neither row
cites a CI run ID on its merge commit, so neither can honestly be advanced to
`RELEASED` yet — and leaving them `VERIFIED` misstates that they are unmerged. This is
the class of drift that could cause a wrong merge/release call.

**Do not guess run IDs.** Fetch them with the exact commands below (repo
`GhostMan612/Recovery-for-All`). The GitHub Actions list-runs API accepts a
`head_sha` filter, which pins the run to the merge commit:

```bash
# RP-01/02/03 merge commit
gh api "repos/GhostMan612/Recovery-for-All/actions/runs?head_sha=13a15e3&per_page=10" \
  --jq '.workflow_runs[] | "\(.id) | \(.name) | \(.conclusion) | \(.created_at)"'

# REA merge commit
gh api "repos/GhostMan612/Recovery-for-All/actions/runs?head_sha=5eaf209&per_page=10" \
  --jq '.workflow_runs[] | "\(.id) | \(.name) | \(.conclusion) | \(.created_at)"'
```

Then, for each run ID returned, confirm the jobs and (if green) record it:

```bash
gh run view <RUN_ID> --json jobs,conclusion,headSha
```

**Interpretation rules:**
- If a run exists on the merge commit and its conclusion is `success` for both jobs
  (gates + Android), advance the row to `RELEASED` and cite the run ID in the ledger.
- If a run exists and failed, record the run ID + failure in the ledger and do NOT
  advance the row — the row stays honestly marked, and the failure is a new finding.
- If NO run exists for the merge commit (e.g. CI never ran on it, or logs expired —
  GitHub retains run logs ~90 days), do NOT invent a run ID. Instead add a ledger
  status the definitions currently lack, e.g. `MERGED, AWAITING CI EVIDENCE`, and use
  it for both rows. That status must be added to the ledger's own status definitions
  at the top of the file, not just used silently.
- The same evidence rule applies to the other rows the audit flagged: Dashboard IA,
  Avatar art, and Pet store `RELEASED` rows cite only "current `main` CI" with no run
  ID; Atlas rows cite a stale suite size (1034); the UI/UX row cites an Oct-era CI run
  (`43535010913`). Docs-c (`docs/schema-version-evidence`) corrects the numbers; the
  run-ID evidence itself still needs fetching the same way for each of those merge
  commits — find each merge commit with `git log --merges --oneline --grep="<name>"`
  first, then run the `head_sha` query above.

**Related ledger corrections already in flight (docs PRs):** docs-a (#62, merged
pending) brings the handoff + ledger current to `41fc2a7`; docs-b fixes the
fail-closed contradiction and records D0-01–D0-04 APPROVED-2026-11-29 with the
precise D0-03 caveat (claim mechanism is a local Admin CLI script,
`set_moderator_claim.mjs`; no issuance evidenced); docs-c corrects schema/version/
evidence numbers. This §2 gap is NOT covered by docs-a/b/c — it needs the run-ID
fetch above, then a small ledger-only PR.

---

## 3. Device-verification list (audit §(d), updated with reconciliation status)

Everything below needs a device run, CI, or console access. Nothing here was verifiable
from this VM. Items marked **[covered in code]** still need the device/console half.

- **Fellowship two-phone pass** — whether the handshake completes end-to-end after
  the M1 fix (batch-1 #47) + M2 alias/cooldown fix (wave-2, in flight). The deadlock
  was never exercised on device; no device log or in-tree test exercises a two-device
  scan. Two phones, one scans the other's code, confirm the handshake reaches
  `complete` on both. **[code: #47 + M2; device: open]**
- **SOS deployed-rules check** — whether the nested write is actually denied by the
  *deployed* rules (repo `firestore_v2.rules` vs deployed copy could have diverged;
  `firebase.json` deploys v2, but deployment state needs the console/emulator), and
  whether `RemoteOutboxWriter.flush` ever succeeds on a real device (anonymous
  sign-in + Firestore write path). **[code: #68; deployed-rules + device: open]**
  Note: rules deployment itself is a separate owner-authorized step — #68 is code +
  rules files + tests only.
- **GGUF download on device** — whether it continues after leaving the screen, how
  much data a user can burn, and whether cancel works after the fix; also whether the
  GGUF toggle's download flow works at all. **[code: #50 cancel, #58 delete-confirm;
  device: open]**
- **Jank/perf profiling** — whether M14's per-frame rebuilds, M17's 1 Hz rebuild,
  trials hit-feedback, and 3D drag rebuilds produce perceptible dropped frames on the
  Moto G 2025 / BLU B160V (frame timings, not code reading); whether the Sparks
  celebration reads as jarring under reduce-motion. **[code: #63, #53; profiling: open]**
- **Worksheet text loss on rotation** — code says yes (M15); a real-device rotation
  confirms it. **[code: #46; device: open]**
- **TalkBack/VoiceOver** — whether each of the 9 Semantics sites actually doubles,
  icon-only button announcements, focus/screen-reader entry order on journal/settings
  forms, and whether every `CustomPainter` sits under a `Semantics`/`ExcludeSemantics`
  ancestor. **[code: #20 semantics sweep, in flight; device: open]**
- **Text-scale / overflow on device** — 320dp/2.0x rendering of `DailyScenarioScreen`
  and `RecoveryCodexScreen` (no host widget test exists) and of dashboard/meeting-map/
  journal/settings/onboarding at 1.5x/2.0x (matrix covers the dresser + a 4-card
  dashboard subset only); whether `Constellation3DPainter`'s 9px labels are the only
  3D text-scale miss; pink-text actual contrast ratios on dark surfaces.
  **[code: #25 REA widget tests + follow-up (i) text-scale matrix, in flight; device: open]**
- **Landscape / keyboard** — dashboard, Pet Home, Meeting Map sheet heights, FAB
  clearance, fixed 150dp `SkyCrown`; whether the keyboard covers the send button on
  short landscape screens; the StreamBuilder "empty while loading" flash on slow first
  loads (timing-dependent). **[code: #44 streambuilder fix; device: open]**
- **Merged Android manifest** — camera / POST_NOTIFICATIONS effective permissions and
  on-device scanner/notification behaviour (plugin-manifest merging assumed, not
  verified). **[code: #56; device: open — #56 is DEVICE-GATED, stays open even if CI
  is green]**
- **SQLCipher on iOS** — whether `sqlcipher_flutter_libs` actually links SQLCipher vs
  stock SQLite on iOS (determines whether M8 bites anywhere but Android); Keystore
  behaviour on uninstall/reinstall; whether any moderator claim has ever been issued
  via `set_moderator_claim.mjs`. **[code: #54; device: open — #54 is DEVICE-GATED,
  stays open even if CI is green]**
- **CI / suite truth** — whether the suite actually reproduces the claimed totals on
  current main; whether main CI is green on `d27672a` (run 47453805146 — verify);
  whether the v17 migration red-proof was observed (handoff prose only — PR #72 adds
  populated v14/v15/v16 coverage); whether `verify_resources.py` /
  `verify_g01_artifacts.py` would currently pass (follow-up (j) wires them into CI,
  but the workflow push is blocked — see §4); whether the `circle_v2` field-based
  delete is exploitable in practice (needs an emulator-matrix case with a weakened
  create rule); `flutter analyze` / `flutter test` status generally (no SDK on this VM).
- **Drift's own defaults** — whether Drift 2.31's `NativeDatabase` sets any of the four
  missing pragmas itself (a one-line host check on an opened test DB settles M7's fix
  scope). Needs a Flutter host run — local model with the SDK can do this in minutes.
- **Firebase/Firestore console state** — emulator 40/40 matrix and rules deployment
  to `recovery-for-all-c2ee8` (no emulator output or deploy receipt in the repo); Play
  upload state (whether +11/+12/+13 were ever uploaded, which track — the handoff's
  own rule says the console is the only authority).
- **WIP branch and bundle** (`wip/local-unshipped-20261113`,
  `C:\rfa-local-archive\rfa-unshipped-20261113.bundle`) — local-only to Glenn's
  Windows machine; absent from this clone and unreachable from this VM.
- **Intent questions code cannot answer** — whether the dead features (D1–D4) are
  intentionally deferred or abandoned — DECIDED 4 Dec 2026, 23:38 CST: WIRE, all four
  merged (see §1);
  the RP-04 owner-key identity decision (made on Glenn's blanket authorization in the
  M6 PR — derive from the existing fellowship Ed25519 public key; flagged in the PR
  body for Glenn to override); whether the REA Phase 2/4 screen-test hang is an
  unbounded `pumpAndSettle` against a repeating animation (see #25 worker's report).
- **Moto G smoke test for the merged Meeting Finder fix** (PR #40, merged 19 Nov as
  `b371280`) — still outstanding, Glenn's side, post-merge. Unrelated to this
  reconciliation but still open.

---

## 4. What could not be built from here, with reasons

- **CI-gate completeness (follow-up (j)) — built, but the push is blocked.** Branch
  `fix/ci-gate-completeness`, commit `465e2eb`, worktree
  `~/workspace/recovery-prs/recon-ci-gates`. Adds `verify_resources.py`, a G-01 check,
  and a `build_runner` freshness check for `recovery_database.g.dart` to the CI
  workflow, and makes `verify_g01_artifacts.py` actually exit non-zero on failure.
  Push rejected: this VM's token lacks `workflow` scope ("refusing to allow an OAuth
  App to create or update workflow `.github/workflows/cmake-multi-platform.yml`
  without `workflow` scope"). Same limitation as the Tagger M7 patch. **Patch saved
  at `~/workspace/recovery-prs/ci-gate-completeness.patch` (86 lines)** — apply it
  from Glenn's browser or laptop (or a token with workflow scope), then open the
  draft PR. Local verification done: `verify_resources --quiet` exit 0,
  `verify_g01` exit 0 in-repo / exit 1 from an empty dir, workflow YAML parses.
- **D1–D4 wire** — DECIDED 4 Dec 2026: WIRE; all four merged (#97, #99, #96, #100 — see §1).
- **Ledger VERIFIED-vs-merged gap** — needs the CI run-ID fetch in §2, then a
  ledger-only PR. No code built.
- **Device-verification list** — §3 above. No device, no console access from this VM.
- **SOS rules deployment** — owner-authorized Firebase deploy step, separate from
  PR #68 (code + rules files + tests only).
- **iOS SQLCipher linkage (#54) and merged-manifest behaviour (#56)** — device-gated;
  both PRs stay open even if CI goes green.
- **`recovery_all_code.md` regeneration** — the repo's AGENTS.md per-change doc step
  (regenerate `blueprints/recovery_all_code.md` via `generate_code_package.py`, update
  SESSION_HANDOFF/ledger) was overridden by the minimal-PR briefs for this
  reconciliation, so the code package is stale relative to the merged PRs. A local
  model with the repo can run the generator and open a docs PR. Note: the (j) CI
  patch adds a `build_runner` freshness check but NOT a code-package freshness check —
  consider adding one.
- **WIP branch / bundle** — Glenn's Windows machine only (see §3).
- **Live Firebase / Play console state** — console access only (see §3).

### Audit corrections recorded during reconciliation (do not re-audit these as open)

- The audit's "8 verified unused imports" are all USED on main `41fc2a7` — none were
  removed by PR #65; deleting any would break the build. Evidence in PR #65's body.
- The audit cited `lib/services/battle_session_service.dart` — the file actually lives
  at `lib/features/game/application/battle_session_service.dart` (PR #57).
- "Main run 46333127643 had 2 failures" is wrong: it had exactly 1 failure (the
  firestore rules test); the quest-sync test passed on 30 Nov (day 29, double-digit)
  and fails only on single-digit days/months. PR #79's report has the evidence.
- Suite counts are date- and flake-sensitive: the quest test is calendar-dependent,
  one PR #52 CI attempt showed a phantom 3rd counted failure that did not reproduce
  on re-run, and transient infra failures happen (e.g. remote-Maven
  `kotlin-stdlib:2.4.0` resolution). "Exactly 2 failures" was the Dec 4 aggregate,
  not a single-run fact. Green requires a clean run; re-runs may be needed for flakes.

---

## 5. Merge-order notes — which PRs touch the same files and must land in sequence

General rule: merge in the order listed within each group; after each merge, rebase
the next branch in the group onto the new main and force-push before its CI run counts.
All branches below were rebased onto `d27672a` on 2026-12-05 ~00:25 UTC; any branch
that has not yet been rebased after a LATER merge must be rebased again before merging.

- **Gate file `tools/verify_invariants.py`:** batch-1 #48 (emoji bypass) and #49
  (invariant 11) edit it in different regions; follow-up #12 (invariant-3 prefs keys,
  in flight) also edits it. Merge #48 and #49 first (either order — regions differ),
  then rebase #12 onto the new main before merging it.
- **Fellowship screen `fellowship_sync_screen.dart`:** batch-1 #47 (invitee leg) →
  #56 (manifest/camera permission) and #69 (mounted guards, `_handleScanned`) →
  M2 alias/cooldown (wave-2, built off `d27672a`, reads #47's diff). Merge #47 first;
  M2 rebases after #47 lands. #56 is device-gated and stays open regardless.
- **`lib/database/recovery_database.dart`:** #45 (pragmas) → #54 (SQLCipher, device-gated,
  stays open) → follow-up (l) SQL guards → follow-up (m) v18 FK migration. #45 and
  #54 touch different regions (~1194 vs ~1134) and rebase cleanly, but merge #45
  first. (m) v18 FK migration merged as #81; the D2/D3 deletion never happened
  (Glenn decided WIRE — see §1.4).
- **Sobriety screen `sobriety_counter_screen.dart`:** #44 (streambuilder waiting state)
  → #53 (tick rebuild) → #73 (FutureBuilder initState). Merge in that order.
- **Pet trials screen `pet_trials_screen.dart`:** #63 (hit-feedback scope) → #57
  (reward message) → #69 (mounted guards). Merge in that order.
- **Settings screen `settings_screen.dart`:** #50 (GGUF cancel) → #59 (meeting-location
  consent) → #58 (delete-confirm/undo) → #69 (mounted guards). Merge in that order.
  #50's GGUF hunk overlaps #58's; #58's body notes this explicitly.
- **Docs:** #62 (docs-a, handoff + ledger current) → docs-b (fail-closed contradiction)
  → docs-c (schema/version/evidence). Strictly in that order; docs-b and docs-c were
  built reading #62's diff.
- **Quest seam:** #79 (merged `d27672a`, the sync fix) → #67 (quest wiring, rebased
  clean) → M4 spark-cap single ledger (in flight; rebases onto #67 if #67 lands
  first). M4's gratitude path must be re-checked against #67's coordinator routing.
- **SOS:** #79 (merged) → #68 (SOS consent, rebased clean onto `d27672a` despite #79's
  `firestore_v2.rules` change — different regions). PR #4 (the SOS draft) stays open
  always; its content is ported by #68, the draft itself is never merged.
- **v18 migration vs D2/D3 deletion:** MOOT — no deletion happened; v18 is the FK
  migration only (§1.4).
- **Never merge:** PR #4 (SOS draft); device-gated #54 (SQLCipher) and #56 (manifest)
  on green CI alone; anything outside the reconciliation set (batch-1 #44–#50 and the
  recon PRs only).
- **Merge method (repo convention, verified from `git log --merges`):** real merge
  commits, NOT squash — `gh pr ready <n>` for drafts, then
  `gh pr merge <n> --merge --delete-branch`. Record the merge commit SHA + green CI
  run for every merge.

---

## 6. PR / merge table (filled in as work lands)

> Status key: **MERGED** (SHA + green run) · **GREEN — awaiting merge** · **CI pending** ·
> **OPEN — device-gated** (never merge on CI alone) · **BLOCKED** (reason) · **DECLINED** (reason).

### Merged

| PR | Title | Merge commit | Green CI run |
|----|-------|--------------|--------------|
| #79 | Pre-existing main failures (firestore rules test + quest-sync date-key seam) | `d27672a` (2026-12-05T00:21:46Z) | 47447463387 (1129 passed, 0 failed, 1 skipped) |
| #50 | GGUF download cancel (merged by the parent) | `d14424f` (2026-12-05T01:06:06Z, merge commit) | 47454350579 (1132 passed, 0 failed) |

**Merge wave 1 (2026-12-05 ~01:30–01:49 UTC, merge commits, all verified green on
their heads by the coordinator's CI sweep before merging; main ended at `1574d4f`):**
#44 streambuilder-waiting-state `53174fc` · #45 db-pragmas `de8c988` · #46
worksheet-controllers `f9f8181` · #47 fellowship-invitee-leg `c5042e1` · #63
trials-hit-feedback-scope `5a1d0a4` · #57 trials-reward-message `eee6a7d` · #53
sobriety-tick-rebuild `73e38a1` · #60 sponsor-code-secure-storage `7690233` · #61
master-key-guard-callers `905d127` · #66 moderator-remote-write `7530c00` · #68
SOS care-alert consent `b9647eb` · #69 mounted-guards `0440810` · #72
migration-coverage-v14-v16 `1574d4f`.

**Merge wave 2 (2026-12-05 ~02:0x UTC, SQUASH — Glenn's call 2026-12-04 19:56 CST:
squash from #50 on; main CI is informational only, never a gate; main ended at
`1947c93`):**

| PR | Title | Squash commit | Green CI run |
|----|-------|---------------|--------------|
| #48 | Emoji-surface bypass (M12) | `f8cdea2` | both jobs pass on head `4aea805` (verified via `gh pr checks`; run ID outside the 60-run list window) |
| #49 | Invariant-11 deployed rules (M13) | `23a57bb` | 47463922019 (success) — first real CI exercise of the gate change |
| #51 | Vacuous test (k) | `66d25fd` | 47463925069 (success) |
| #52 | Dispose controllers (d) | `7168618` | 47463930203 (success) |
| #55 | Opacity / itemExtent (e) | `2ca9845` | 47463933925 (success) |
| #62 | Docs-a handoff + ledger current (M18 19a) | `de15f75` | 47463954874 (success) |
| #75 | Dashboard-shell widget test (M21) | `509f60e` | run 47459836617 (1136 passed, 1 skipped, 0 failed; worker fixed a run-2 stall — live Drift watch subscription wedged `flutter test` under fake async — by overriding `dashboardDataProvider` with a static notifier in `pumpShell` and dropping the `.timeout()` on `db.close()`) |
| #87 | Node N1 symlink-proof key guard | `608ffb8` | both jobs pass on head `3444975` (verified via `gh pr checks`) |
| #89 | Node N2 CLI validation | `8f60afe` | both jobs pass on head `8c3053c` (verified via `gh pr checks`) |
| #92 | Node N3 firebase-admin package | `210009a` | both jobs pass on head `56e5b35` (verified via `gh pr checks`) |
| #88 | Node N5 test-rules package metadata | `e9f800b` | both jobs pass on head `5af58d7` (verified via `gh pr checks`) |
| #90 | Node N6 dep major bump (firebase ^13) | `1947c93` | both jobs pass on head `b14ec63` (verified via `gh pr checks`; emulator matrix green) |

**Merge wave 3 (2026-12-05 ~02:35–02:45 UTC, SQUASH; main ended at `84333ea`).
All 13 verified green on their current heads via `gh pr checks` (both jobs pass)
+ MERGEABLE before merging; merge procedure `gh pr ready` → poll mergeable →
`gh pr merge --squash` → verify MERGED + SHA as its own step (branches
auto-deleted; no separate delete needed). #74 went CONFLICTING mid-wave (after
#71 merged) and was held for rebase instead of merging.**

| PR | Title | Squash commit | Green CI evidence |
|----|-------|---------------|-------------------|
| #58 | Delete-confirm / undo (UI/UX 4) | `c6c01e7` | both jobs pass on head `1c358e5` |
| #59 | Meeting-location consent (M19) | `b87863f` | both jobs pass on head `e914b32` — the phantom 1-failure from its `1574d4f` head did NOT reproduce |
| #64 | Light palette distinction (UI/UX 2) | `470eb2b` | both jobs pass on head `4b92df1` (Android rerun after the transient Maven failure went green) |
| #65 | Dead-code sweep (a) | `20f3273` | both jobs pass on head `4b9c28d` |
| #67 | Quest-advancement wiring (M5) | `996c84f` | both jobs pass on head `4bc53fe` — the phantom 1-failure from its `1574d4f` head did NOT reproduce |
| #70 | Outbox owner key (M6) | `81e10ed` | both jobs pass on head `2ea8874` |
| #71 | SQL guards (l) | `6d921dd` | both jobs pass on head `d5f7549` |
| #73 | FutureBuilder initState (c) | `41138b5` | both jobs pass on head `f95f274` |
| #78 | Invariant-3 prefs keys (M11) | `0409928` | both jobs pass on head `3047dfa` — gate file now carries #48/#49 + #78 |
| #80 | Semantics doubling (UI/UX 6) | `1dcd673` | run 47466020007 (success, both jobs; gates 4m33s, Android 9m11s after one rerun of a flaky `AtlasNativeBridgeTest.midFlightCancelStopsNativeCoroutineAndIsIdempotent` failure — unrelated to the PR, zero Kotlin/Android in its diff). Worker fixed 4 failing new tests across 5 commits (trials 800×1600 surface; feed paused-reaction label counting; sobriety sheet needs bounded 100ms pumps — 300ms pumps hung the test 10 min in CI; literature Tooltip is not a semantics label). The 2 "pre-existing" failures passed in all later runs — they are flaky, not stable-red. |
| #83 | Fellowship alias / cooldown (M2) | `820421d` | both jobs pass on head `9acd4a3` |
| #86 | Node N7 import prefixes | `5cbf2e9` | both jobs pass on head `a757c0c` |
| #76 | REA Phase 2/4 widget tests (M22) | `84333ea` | run 47467978403 (success, both jobs) on worker-pushed head `f1f0824`, which fixed the named `RecoveryCodexScreen` failure from run 47465332592. Worker report received 2026-12-05T02:57Z: 13 widget tests (7 DailyScenarioScreen, 6 RecoveryCodexScreen), bounded pumps only, never `pumpAndSettle`. Root causes proven by CI (the first "loader animation" theory was disproved): Phase 2 hang was Drift's zero-duration stream-close timer deadlocking `await db.close()` in tearDown — fixed by leaving `RecoveryPetService` unbound (documented `Stream.value(null)` fallback); `ListView` lazy building (below-fold cards don't exist until scrolled) — `scrollUntilVisible`; semantics labels merge per card — substring matching via a `hasLabel` helper; counting buttons across a ListView is viewport/cache-dependent (two runs gave 2, then 0) — scoped the already-scanned check to each card's own `AppCard` subtree. Explicitly NOT the fix for the 2 pre-existing main failures (test-only change, no mechanism; they passed on later runs via other merged work or flakiness). The draft→ready state change the worker noticed was the coordinator marking it ready to merge. |
| #82 | Docs-b fail-closed contradiction (M18 19b) | `0018d92` | both jobs pass on head `8bb8ccc` (Android rerun after the transient Maven failure went green) |
| #91 | Node N4 harness robustness | `5598d9c` | run 47469570058 (success, both jobs) on head `46fbfe0`; emulator matrix 57/57 |
| #74 | Spark cap single ledger (M4) | `9a77e7a` | run 47470989292 (success, both jobs) on head `3a5e0ba`; 1249 tests passed, 1 skipped, 14 invariants hold |
| #81 | v18 FK backup (m) | `20f6980` | run 47470982906 (success, both jobs) on head `b1d66f2`; 1257 passed, 0 failed, 1 skipped |
| #93 | FK-787 main fix (follow-up: #74 × #81) | `54609c0` | run 47473958626 (success, both jobs) on head `c7c7632`; 1262 passed, 1 skipped — exactly the 4 fixed tests now passing |
| #77 | Text-scale matrix + pink contrast gate (UI/UX 13) | **MERGED `34193cc`** (run 47478956070, both jobs success on head `46063b6`) | — |
| #84 | Docs-c schema-version evidence (M18 19c) | `7dad1ce` | both jobs pass on head `70c8b86` (verified via `gh pr checks`); docs chain #62 → #82 → #84 complete |

**#91 root cause (fix worker, 2026-12-05T02:58Z) — the coordinator's own
conflict resolution, not a rules regression.** The rebase commit `2e37951`
dropped the `withSecurityRulesDisabled` seed block #49 had added (creating
`circle_v2/post_m13_foreign_owner` with `ownerUid: 'alice_123'`) plus the "M13
delete by foreign ownerUid is denied" test, leaving only the owner-delete
control test — so the delete rule at `firestore_v2.rules:52` read `ownerUid`
off a null `resource.data`. Evidence: `git log -S 'post_m13_foreign_owner'`
shows only #49's commit and `2e37951`; `git diff 23a57bb 2e37951 --
firestore/firestore_v2.rules` is empty (rules byte-identical to #49's green
run). Fix: +23 lines in `test/rules/firestore_v2_security_matrix.mjs`,
restored verbatim from #49; no rules change. **Lesson: a conflict resolution
that drops a test's setup block is invisible to a marker check — verify the
resolution against the dropped side's test additions, not just the conflict
markers.** (Same class as the #84 duplicate-rows miss.)

**Merge wave 4 (2026-12-05 ~03:10 UTC, SQUASH; main ended at `7dad1ce`):**
#74 spark-cap-single-ledger `9a77e7a` · #84 docs-c `7dad1ce` · #91 node-N4
`5598d9c` (merged just before wave 4; see table above). Docs chain #62 → #82
→ #84 complete. #84's rebase (comment issuecomment-7430714831) also fixed a
latent duplicate from the first #84 resolution: commit `1f42fca` already
carried BOTH the old 4-test/6-test RP-05 pair and the corrected 2-test/4-test
pair; the rebase dropped the wrong pair, leaving exactly one RP-05a row
(2 tests) and one RP-05b row (4 tests). Lesson: check row counts, not just
markers, on ledger resolutions.

### Open — after wave 3 (main `84333ea`, 2026-12-05 ~02:45 UTC)

- #74 spark-cap-single-ledger — **MERGED as `9a77e7a`** (see wave-3 table).
  Fix detail (worker, 2026-12-05T03:10Z): the gate failure was confirmed real
  — #74 had deleted `static const String _keyEarnDay =
  'recovery_pet_earn_day_v1'` plus its two writers, and #78's widened
  invariant 3 pins that key at `tools/verify_invariants.py:265`. The fix
  restores the key as a documented legacy constant (`_keyEarnDayLegacy`,
  migration-only) and adds `migrateLegacyEarnDayLedger()`: same-day legacy
  balance is carried into Drift as one capped-stream
  `legacy_earn_day_migration` event (shortfall vs the Drift sum, so no
  double-count); stale values dropped; key removed after; idempotent and
  best-effort (failure leaves the key for retry). The dual-write claim was
  verified against pre-#74 code (`84333ea`): every grant that raised the prefs
  total also wrote a Drift `pet_events` row — except grants made while no DB
  was bound, which the migration carries over. **Known residual (flagged, not
  fixed — out of scope):** the migration runs on the pet-service cap read
  (`earnedToday()`), not at startup, so if a user's first post-upgrade action
  of the day is coordinator-only, the coordinator sums Drift directly and
  could over-grant against an un-migrated legacy balance that day. That
  ordering gap predates M4 (the coordinator never read prefs even before #74);
  closing it would mean touching the coordinator/startup path.
- #84 docs-c schema-version-evidence — **MERGED as `7dad1ce`** (see wave-3
  table). Docs chain #62 → #82 → #84 is complete.
- #82 docs-b fail-closed `8bb8ccc` — gates PASS, **Android FAIL 1m16s on run
  47466139847 (the known transient Maven `kotlin-stdlib` pattern); failed-job
  re-run queued as attempt 2, in_progress at writing.**
- #81 v18-FK-backup — **MERGED as `20f6980`** (see wave-3 table). Fix detail
  (worker, 2026-12-05T03:13Z): **root cause #1 — the 11 v14/v15 failures were
  at SEED time, not in the v18 migration.** `onCreate` builds the tables WITH
  the v18 FKs (`_applyV18ForeignKeys` runs from both `onCreate` and
  `onUpgrade`) and `beforeOpen` sets FK ON; #72's v14/v15 seeders insert
  orphan raid receipts (`raid_id 'raid-1'`, no parent — legitimate legacy
  data, v14/v15 declared no FKs), so the insert threw SqliteException 787.
  The v12/v1/v16/v17 seeders already called `_stripV18ForeignKeys`; the
  v14/v15 seeders never did — **the coordinator's conflict resolution kept
  #72's seeders without adding the call.** Fix: `await
  _stripV18ForeignKeys(seed)` in `seedPopulatedV14`/`seedPopulatedV15`
  (test-only, +16 lines). The v18 migration itself was never at fault
  (`onUpgrade` sets FK OFF, orphans survive the rebuild as designed).
  **Root cause #2 — one more failure surfaced after the fix:** the
  `getPetEventsSparksSince` test inserts `pet_events` for pets with no parent
  `recovery_pets` rows (same 787). Correction to the brief: it did NOT come
  from the `1947c93` rebase — #71 is not an ancestor of `1947c93`; it merged
  to main afterwards, and PR runs test the merge commit of head + *current*
  main. Fix: upsert both parent pets in the test (the `'other'` pet's 99
  sparks are still excluded by the pet filter, so intent is intact). Also:
  run 47470781233 failed the clean-clone job with Maven Central HTTP 429
  resolving `kotlin-gradle-plugins-bom:2.2.20` — environmental rate-limiting,
  passed on re-run with no code change. Logs at
  `~/workspace/recovery-prs/ci-81-rebased-gates.log`, `ci-81-fix1-gates.log`,
  `ci-81-fix2-gates.log`, `ci-81-fix2-clone.log`, `ci-81-fix3-gates.log`.
- #91 node-N4 harness — **MERGED as `5598d9c`** (see wave-3 table + root-cause
  note above: the coordinator's conflict resolution had dropped #49's seed
  block). Its fix log is at `~/workspace/recovery-prs/ci-91-fixed.log`.
- #77 text-scale matrix — **worker completed 2026-12-05T04:26Z; rebased onto
  `54609c0`, new head `46063b6`, CI run 47478956070 in_progress.** Worker
  report: 19 new tests (theme-matrix real screens at 320×568 @ 1.5x/2.0x and
  411×731 @ 2.0x; pink-as-text WCAG gate; battle accessibility pumps the real
  `PetTrialsScreen` at 1.0x/1.5x/2.0x; gratitude Save button grows instead of
  fixed 56dp). Round 3–5 fixes, all verified: battle overflows (Focus row →
  `Wrap(spaceBetween)` with two min Rows; `_AbilityButton` name Row → Wrap);
  SobrietyCounter pending-timer + 10-min timeouts (root cause Drift's
  `StreamQueryStore.markAsClosed` zero-duration timer deadlocking
  `db.close()` in tearDown — fixed by unmounting in the test body +
  non-zero 100ms pump); SobrietyCounter 17px bottom overflow (first guess —
  extended FAB label wrapping — was wrong; `debugDumpRenderTree()` proved the
  empty-state `Center > Column` grows past the 512dp body at 320dp/2.0x —
  fixed with `SingleChildScrollView`; the FAB was also replaced with a
  growing hand-rolled extended button, kept since the old one genuinely
  overflowed in the test font; diagnostic scaffolding removed). Final
  pre-rebase CI (dispatch run 47476259486 on `22ea99e`): 1146 passed, 2
  failed, 1 skipped — only the 2 "pre-existing" failures (flaky: passed round
  3, failed rounds 2/4/5 with no code change). **CI mechanics:** no
  `pull_request` run was created for pushes `102a8c5`/`bd96b1e` (60+ min, zero
  check-runs) while the same workflow ran fine for other branches — a
  GitHub-side event gap for this PR; the worker used `gh workflow run`
  dispatch as the workaround (runs 47471751418, 47473967770, 47476259486).
  The rebase force-push DID trigger a proper `pull_request` run
  (47478956070), so the gap looks transient. **Rebase resolution (comment
  issuecomment-7431879913):** two conflicts in `pet_trials_screen.dart`,
  both combined, not picked: (1) `_buildBattle` keeps merged #63's M14
  AnimatedBuilder (no return to `_shakeX`) with this PR's
  `SingleChildScrollView` as its child; (2) Focus row keeps merged #80's
  semantics exclusions (`ExcludeSemantics` on 'Focus' and '+1 / turn',
  `excludeSemantics: true` on the shield chip) inside this PR's
  `Wrap(spaceBetween)` layout. No `_shakeX` references remain. **MERGED
  2026-12-05T05:05Z as squash commit `34193cc`** (run 47478956070 on head
  `46063b6`: both jobs success; `gh pr checks` both pass, MERGEABLE/CLEAN
  verified before merge; branch auto-deleted, verified gone via
  ls-remote). The 2 flaky "pre-existing" failures did NOT reproduce on the
  rebased head — the #79 fix on main held. Main is now `34193cc`; main run
  47479708317 on it in_progress at merge time (informational only). Logs at
  `~/workspace/recovery-prs/ci-job-47459741138.log`,
  `ci-job-47471751418.log`, `ci-job-47473967770.log`,
  `ci-job-47476259486.log`.
- **Main status (2026-12-05 ~03:45 UTC): main `20f6980` went RED — run
  47472024391 failed (gates, 1258/4/1), all 4 FK 787, #74 × #81 interaction —
  FIXED by #93, merged as `54609c0`.** Fix detail (worker, 2026-12-05T03:41Z):
  test-only, +79 lines in 2 files: upserted the parent `RecoveryPetRow` for
  `active_pet` before each of the 4 seed inserts, mirroring #81's fix shape
  (all 14 required fields). Judgment call: the parent is seeded with **0
  Sparks**, not #81's 10 — `ensureHatched()` returns the existing row as-is,
  so a non-zero parent value would have broken the `expect(pet.sparks, 4)` /
  `expect(pet.sparks, 0)` assertions. Seed amounts and assertions unchanged.
  Sweep: all other `pet_events` seeds in `test/` already safe
  (`narrative_export_service_test.dart` upserts in `setUp`;
  `spark_cap_single_ledger_test.dart` calls `ensureHatched()` first;
  `schema_migration_test.dart` seeds the parent; play-store seeder only
  touches `pet_events` on a no-FK table). CI run 47473958626 green (1262
  passed, 1 skipped; zero 787s in the full log). Main is now `34193cc`
  (#77 merged after this note); its
  main run is informational only.
- #54 SQLCipher `8afc533` **[device-gated]** and #56 manifest permissions
  `70d20c5` **[device-gated]** — both fully green on their `1947c93` heads
  (both jobs pass), left open on purpose: iOS SQLCipher linkage and the
  merged-manifest/device check still need Glenn/a device. Never merge on CI
  alone.

### Known notes carried forward

- **Phantom 1-failure pattern — RESOLVED as flake, 2026-12-05:** #59 and #67
  failed their `1574d4f`-head runs with 1 counted failure and no named failing
  test anywhere in the log; both went fully green on their `1947c93` heads
  with no code change (only the rebase). Same shape as #48/#74 earlier (both
  went green on re-run). Treat a nameless counted failure as a re-run/rebase
  candidate first, not a code defect. The suite also has named flakes: #80's
  Android job failed once on
  `AtlasNativeBridgeTest.midFlightCancelStopsNativeCoroutineAndIsIdempotent`
  (unrelated to the PR — zero Kotlin/Android in its diff) and went green on
  one `gh run rerun --failed`; the 2 "pre-existing" main failures passed in
  every later run, so they are flaky, not stable-red.
- **Sobriety test lesson (from #80's worker):** `tester.pump(Duration)` with
  300ms increments after opening a modal bottom sheet hung the test for the
  full 10-minute CI timeout; bounded 100ms pumps (max 10) waiting for the
  milestone node itself worked. Sheet-content semantics do not attach until
  the entrance animation advances in fake time — plain pumps alone never
  attach them.
- **#70 anomaly:** on its old `41fc2a7` head both pre-existing failures PASSED
  (worker attributes to flakiness/order-dependence; conflicts with the #79
  date-key analysis — watch the rebased run).
- **#81 device check:** `VACUUM INTO` backup export needs a device check;
  recorded in the PR body.
- **Merge order still to respect:** gate file `tools/verify_invariants.py`:
  #48/#49/#78 all merged (no open gate-file PRs left); docs #62 (merged) →
  #82 (Android rerun pending) → #84 (green, held); `lib/database/
  recovery_database.dart`: #71 (merged) → #74 (rebased onto `84333ea`,
  CI re-running) → #81 (gates failing, fix worker assigned); #71 before #74
  (both edit `getPetEventsSparksSince`) — already resolved in #74's rebase.
- **Node follow-ups from the N3/N6 workers (recorded in PR bodies, not built):**
  N3 (#92) pinned `firebase-admin` 13.10.0, not 14.5.1 — v14 removed the legacy
  namespace (`admin.credential.cert()` / `admin.auth()`) and needs Node >= 22;
  migrating the script to the Admin 14 modular API + Node >= 22 is a separate
  triage item, and staying on v13 leaves the transitive `uuid@9.0.1` advisory
  (GHSA-w5hq-g745-h8pq) unaddressed until then. N3 also carried a one-line fix
  beyond its message line, flagged in the PR body: `admin = (await
  import('firebase-admin')).default` — without it `admin.credential` was
  `undefined` and the script crashed with `TypeError` before any Admin call.
  N6 (#90) notes `@firebase/rules-unit-testing@6.0.0` declares
  `engines: { node: ">=24.12.0" }` (v5 declared `>=20.0.0`); N5's merged
  `engines >= 20` pin may need raising to match — if a future matrix step ever
  fails on a Node-version error, that floor is the suspect, not the rules.
  N4 (#91) corrected the audit's N5 claim: a fully dead emulator throws at
  `initializeTestEnvironment` with zero vacuous passes; the hazard is real only
  if the emulator dies mid-run.
  (`gh pr merge --squash`, draft marked ready first, verify MERGED + SHA as
  its own step, delete the branch in a SEPARATE command only after
  confirmation — the repo auto-deletes, so check first); merge gate is CI
  green on the PR head (both jobs) AND MERGEABLE/CLEAN; main CI is
  informational only. Never merge #4 or #85; never merge device-gated #54/#56
  on CI alone.

### Gate discipline — QA handbook Pack 3 (loaded 2026-12-05; applies to the loop, not a new audit)

- **Framing correction — the main-CI cancel cascade is NOT a backlog or a
  malfunction.** The workflow's `concurrency: cancel-in-progress: true` works
  exactly as prescribed: each merge cancels the previous main run within ~30s.
  Evidence from this loop: main runs on `0018d92`, `9a77e7a`, `7dad1ce` all
  completed/cancelled (each superseded by the next merge); run 47470845000 on
  `5598d9c` completed **success** — main WAS verified green at that head.
  Stop describing main runs as "queued in the Actions backlog" or "stuck".
  Glenn's call stands (merge on PR-head green; main informational only) — the
  cost of that call is simply that main is usually never verified green, and
  that cost stays visible, not silent. **Main `20f6980` FAILED (run
  47472024391, gates job, 1258 passed / 4 failed / 1 skipped; Android
  passed)** — a real failure, not a cancellation: all 4 are FK 787 on
  `pet_events` seeds for pet `'active_pet'` with no parent row, a #74 × #81
  interaction (see the #74/#81 fix notes above; neither PR's head run could
  see it). Fixed by #93, merged as `54609c0` (see main-status note below).
- **Honest gates:** never mask failures with `continue-on-error` or
  `|| true`; every required check strictly fails. Recovery CI already follows
  this — keep judging each PR as "fails ONLY on pre-existing failures" vs
  "new failures", and after a rebase onto current main any failure is a new
  signal, not pre-existing.
- **Flaky-test quarantine (watchlist — root-cause or quarantine with an issue
  link + SLA; re-running is not the fix):** `AtlasNativeBridgeTest.
  midFlightCancelStopsNativeCoroutineAndIsIdempotent` — flaked once on #80's
  head, passed on one rerun, unrelated to the PR (zero Kotlin/Android in its
  diff); the phantom counted failures (nameless, #59/#67/#48/#74 shape) —
  resolved as flake on rebase/re-run; Maven Central HTTP 429
  (`kotlin-gradle-plugins-bom:2.2.20` on #81's run 47470781233) —
  environmental rate-limiting, not a test flake; the 2 "pre-existing" main
  failures — flaky, passed in every later run. Re-runs were used during the
  loop only for the transient-Maven / infra class, and are recorded here
  rather than silently relied on.
- **Widget tests:** stable `Key`s, never copy text (Flutter mapping of the
  handbook's `testTag`/`waitUntil`). Merged #75 (M21) and #76 (M22) conform:
  semantics-tree walks + bounded pumps, never `pumpAndSettle` on a repeating
  animation. Applies to any new widget-test PR (#77's theme-matrix tests
  included).
- **Do NOT adopt a coverage floor:** `--cov-fail-under=80` is aspirational,
  no repo enforces it; adopting it would fail suites on day one. No coverage
  gate changes.
- **No workflow-file changes:** Template C / the Pack 3 YAML starter writes
  `.github/workflows/*`, which this VM's token cannot touch. The gate workflow
  already exists; nothing to draft.

### Not built (spec-only)

- (j) CI-gate completeness — patch at `~/workspace/recovery-prs/ci-gate-completeness.patch`,
  needs Glenn's browser/laptop (workflow scope). See §4.
- D1–D4 wiring — all four merged (#97, #99, #96, #100); see §1.
- Ledger run-ID gap — see §2.

# Wave 2 reconciliation loop — 6 Dec 2026 (Glenn-authorized, FULL CODE WORK)

Glenn, 6 Dec 2026 ~08:57 CST, same words as the 4 Dec authorization, confirmed twice that this is NOT a docs-only mission: "do anything and everything that you can do to fully reconcile this remote repo, do it recursively and Fix as much as you can from here. Merge and prune all green PRs. spec the rest for a local model to finish." + "Sync repo. Pull/push/clone. Whatever, just sync this local clone with the remote." The audit phase's "draft plans in the report only, no PRs opened" constraint is SUPERSEDED. Baseline: main `1226aec` (verified live at dispatch; local clone on main, clean). Local Flutter SDK works: `~/workspace/flutter-sdk/flutter` 3.47.7; full suite 1,292 passed, 1 skipped on `1226aec`. NOTE: the system `libsqlite3.so` symlink had vanished by 6 Dec (VM replacement) — re-created 6 Dec (`ln -sf /lib/x86_64-linux-gnu/libsqlite3.so.0 /usr/lib/x86_64-linux-gnu/libsqlite3.so`); durable copy at `~/workspace/flutter-sdk/lib/libsqlite3.so` (use with `LD_LIBRARY_PATH=~/workspace/flutter-sdk/lib` if the system one vanishes again). Builders MUST run `flutter test` + `flutter analyze` locally before pushing, in addition to CI.

## Merge gate (same as 4 Dec loop, Glenn's standing call)

Merge ONLY fully-green PRs from THIS loop: BOTH CI jobs passing on the PR's CURRENT head, MERGEABLE/CLEAN. Mark drafts ready first. Merge method: SQUASH. After merging, verify the merge succeeded (PR state MERGED + merge SHA on main) BEFORE deleting the branch, in a SEPARATE command — never chain a branch delete after a merge. Repo auto-deletes head branches on merge — check whether the branch still exists before deleting. Keep merging on PR-head green; do NOT pause for main CI (informational only; cancelled main runs are `concurrency: cancel-in-progress` working as prescribed). NEVER merge PR #4 or the handbook/closeout docs PRs #85, #98, #101, #102, #103, #104, #105, #106 (Glenn's merge). Device-gated #54 (SQLCipher iOS) and #56 (manifest) stay OPEN even if CI-green.

## Wave 1 — dispatched 6 Dec 2026 (10 builders, parallel worktrees `~/workspace/recovery-prs/recon2-<slug>`, branches `recon2/<slug>`)

| Builder | Plans | Branch | Status |
|---|---|---|---|
| git-docs | Git/CI-CD P1+P2+P3+P4 (docs-only) | `recon2/git-docs` | **DELIVERED 6 Dec ~12:50 CST (re-dispatch agent):** branch `b355e76` pushed (1 commit, 6 files, +109/−4; .gitattributes + CODEOWNERS new; no workflows touched; CODEOWNERS push did NOT 404). Diff verified by coordinator. `flutter analyze` 0 issues; full suite green in batched `--concurrency=1` chunks (81 files, ~1,002 tests, each chunk exit 0; single-invocation runs OOM-killed under VM load); invariants 14/14 PASS, colors PASS, selftests 3/7/14 PASS. **Coordinator rebased onto main `48dbf79` before opening the PR** (branch was on 1226aec; CONTRIBUTING.md conflicted with #109's leak-gate section — resolved keeping BOTH sections, leak-gate first then Merge Loop; no other conflicts). New head `06ae8bb`; gates re-run post-rebase (invariants PASS, test_leak_scan 13 passed). **PR #110 opened (draft) 6 Dec ~12:52 CST; CI run 47687769886: Atlas PASS 7m36s, gates job FAIL 3m56s — "1291 tests passed, 1 failed, 1 skipped" (analyze clean, "No issues found!").** The failing test could not be identified from the log (no ❌/failure marker; all test lines read ✅; the 1 failed test leaves no named trace in the downloaded log). Evidence it is a flake, not this PR: zero Dart files changed; main at the same base (48dbf79, run 47686476163) is SUCCESS; the builder's local suite was green. **Coordinator re-ran the failed job 6 Dec ~13:03 CST (`gh run rerun --failed`): the re-run proved the test failure was a flake — all 1,292 tests passed, 1 skipped — and exposed the REAL failure in the next step: `tools/verify_category_overlay.py` FAILed with "Hash mismatch: blueprints/category-platform/phase-4/WO-4C-PILOT-RELEASE-EVIDENCE.md".** Root cause: this PR's deliberate one-line edit to that file changed its bytes (2634 → 2610) without updating the stored sha256 in `PHASES_1_TO_4_OVERLAY_MANIFEST.json` (in sync on main before the edit). **Coordinator fix pushed 6 Dec ~13:15 CST as `e5e4427` (manifest entry re-hashed to fdf299a9…, 2610 bytes); all invariant-step gates verified PASS locally (overlay, colors, invariants, selftest 7/14, phase-0). **CI run 47689534655 on head `e5e4427`: BOTH JOBS GREEN (Flutter pass 4m31s, Atlas pass 7m11s); MERGEABLE/CLEAN. Marked ready, SQUASH-MERGED as #110 / `700935d` 6 Dec 19:17:47 UTC; branch auto-deleted (404 on check), local main fast-forwarded to `700935d`.** |
| git-workflows | Git/CI-CD P6/P7/P8/P9/P10/P11 + P5 CI half — PATCH FILES ONLY, no PR (token-blocked) → `~/workspace/recovery-prs/recon2-workflow-patches/` | — | DELIVERED 6 Dec ~09:26 CST: all 7 patches + 20 KB README, each `git apply --check` clean on `1226aec`, full-sequence apply verified end-to-end. Versions resolved live: firebase-tools 15.38.1, actionlint 1.7.12 (no @v1 action exists — uses pinned download script), zizmor-action v0.9.2 @1b4550e9…, zizmor CLI v1.33.1. Canonical order P10 → P11 → P7 (`--reject`, 2 checkout hunks reject, subsumed by P11) → P6 by hand → P8 → P9 → P5. Caveats: zizmor/actionlint not installed on this VM (first real run in CI); P9 goes green day one only if P7/P11 landed first; P5 depends on `tools/leak_scan.py` (leak-gate builder's PR — do not apply P5 before the tool lands). |
| gguf | Dart P1+P2 (GGUF load + single-slot guard) | `recon2/gguf-load-guard` | INTERRUPTED 6 Dec ~10:03 CST by a runtime restart drain ("restart drain in progress; rejecting new submission") — worktree left with uncommitted work (modified pdf_acquirer.dart, chatbot_screen.dart, gguf_inference_service.dart, gguf_model_service.dart; new heavy_op_guard.dart + test/heavy_op_guard_test.dart; nothing committed/pushed). RE-DISPATCHED same day with instruction to review the diff and continue. **DELIVERED 6 Dec ~13:49 CST:** branch `recon2/gguf-load-guard`, head `25b60d5` (7 files, +811/−61; new `heavy_op_guard.dart` + `test/heavy_op_guard_test.dart`; P1 load wiring + P2 guard; builder gates: analyze 0 issues, full suite 1302 passed/1 skipped in 36 chunks, invariants/colors PASS; one real regression found+fixed by the builder — P2 guard broke `gguf_download_cancel_test.dart`, fixed with `@visibleForTesting resetForTesting()`). **Coordinator rebased onto main `82a03e8` (post-#111) 6 Dec ~13:56 CST:** only `gguf_inference_service.dart` conflicted (3 hunks); resolved per the planned merged design — one `_loadFromPath` loader (shared fd first, then legacy), guard-wrapped `loadSharedModel`, `unload()` keeps P1's `Future<bool>` + #111's fd-closing, `downloadModelToShared` guard-wrapped as a second change in the same commit (router acquires the slot exactly once per download); known gap documented in code + PR body — the chatbot load-failure fingerprint stats only the legacy file, so a shared-only model's `<modelId>@null` fingerprint never resets in-session (fix needs `lastModified` on `SharedModelInfo`, follow-up). Post-rebase gates: analyze 0 issues, GGUF tests 67/67, invariants/colors/selftests PASS. New head `a0d420d` (8 files, +881/−70), force-pushed. **PR #113 opened (draft) 6 Dec ~14:01 CST; CI run 47694951833 BOTH JOBS GREEN on first run (Flutter pass 3m55s, Atlas pass 6m25s); MERGEABLE/CLEAN. Marked ready, SQUASH-MERGED as #113 / `f58b753` 6 Dec 20:13:22 UTC; branch auto-deleted, local main fast-forwarded to `f58b753`.** P1's literal generate-after-load test remains device-gated (Moto G end-to-end, specced in PR body). |
| leak-gate | Git/CI-CD P5 tool+hook (committable half) | `recon2/leak-gate` | INTERRUPTED 6 Dec ~10:03 CST by the same restart drain — worktree left with uncommitted work (modified .gitignore, AGENTS.md, CONTRIBUTING.md; new .githooks/ + tools/leak_scan.py + tools/test_leak_scan.py; nothing committed/pushed). RE-DISPATCHED same day with instruction to review the diff (esp. whether the AGENTS.md/CONTRIBUTING.md edits belong) and continue. **Second re-dispatch agent ERRORED 6 Dec ~12:07 CST on submission — "restart drain in progress; rejecting new submission" (same drain that killed the originals); it did nothing.** Worktree verified intact by coordinator after the error (HEAD 1226aec; staged: .githooks/pre-commit, .gitignore, AGENTS.md, CONTRIBUTING.md, tools/leak_scan.py, tools/test_leak_scan.py; nothing committed/pushed). **RE-DISPATCHED a third time 6 Dec ~12:08 CST — DELIVERED 6 Dec ~12:27 CST:** commit `404e970` `feat(ci): add leak_scan tool + pre-commit hook (P5)`, rebased clean onto ba1f2fe, pushed to `recon2/leak-gate` (6 files, +741). Diff verified by coordinator; gates re-run by coordinator in the worktree: test_leak_scan 13 passed, leak_scan --worktree clean, invariants PASS, no-hardcoded-colors PASS, flutter analyze 0 issues. Full `flutter test` NOT completed locally (stalled +161/0 failures under VM load, then OOM-killed; zero Dart files changed; baseline 1,292 passed at 1226aec; CI is the arbiter). **PR #109 opened (draft) 6 Dec ~12:30 CST; CI run 47685591156 both jobs pass; MERGED as #109 / `48dbf79` 6 Dec 18:38:05 UTC; branch auto-deleted, local main at `48dbf79`.** CI half of P5 remains Glenn-applied (token-blocked workflow patch). |
| a11y | React P-RT-1–P-RT-4 (a11y cluster) | `recon2/a11y-cluster` | **DELIVERED 6 Dec ~14:14 CST:** branch `recon2/a11y-cluster`, head `1f68514` (15 files, +833/−12; 9 tooltip insertions, 4 GestureDetector→InkWell swaps, fellowship live region, `test/accessibility_contracts_test.dart` +519, `test/keyboard_traversal_test.dart` +282; fail-first verified for P-RT-4: +0 −4 pre-fix, +4 post-fix; builder gates: analyze 0 issues, full suite 1305 passed in ~27 min, invariants/colors/selftests 3/7/14 PASS; secondaries deferred to a second PR; `tools/generate_code_package.py` NOT run — coordinator's call). **Coordinator rebased onto main `f58b753` 6 Dec ~14:17 CST — CLEAN, no conflicts** (the feared `chatbot_screen.dart` overlap never materialised: P1/#111 never touched the FAB tooltip region); new head `eb93470`, force-pushed. Post-rebase gates: analyze 0 issues, a11y tests 38/38, invariants/colors/selftests PASS. **PR #114 opened (draft) 6 Dec ~14:17 CST; CI run 47696631642 BOTH JOBS GREEN on first run (Flutter pass 4m50s, Atlas pass 8m45s); MERGEABLE/CLEAN. Marked ready, SQUASH-MERGED as #114 / `d6cd6b2` 6 Dec 20:26:54 UTC; branch auto-deleted, local main fast-forwarded to `d6cd6b2`.** (Note: the CI watcher exec was interrupted by a runtime restart mid-poll at 20:25:31 UTC with Atlas still pending; re-checked live — both jobs had passed by 20:26+ UTC. Watcher was read-only polling, no side effects.) |
| pwa-icons | HTML PR-H1 + PR-W7 folded (PWA icons + favicon) | `recon2/pwa-icons` | **DELIVERED 6 Dec ~14:48 CST:** branch `recon2/pwa-icons`, head `e3640be` (6 files; pubspec +13 web launcher-icons config; 4 icons + favicon regenerated from `assets/images/app_icon_circle.png` via flutter_launcher_icons 0.14.4 + PIL post-process — maskables composited onto slate, favicon at 32×32 since the tool emits 16×16; art verified: sizes exact, maskable corners opaque, star radius 0.554–0.556 < 0.80 safe-zone limit, visually confirmed compass-star not Flutter logo; tool side effects on android/ios/manifest.json reverted). Builder gates: analyze 0 issues, full suite 1292 passed/1 skipped in 4 chunks, invariants/colors PASS. **Deviation flagged:** maskable background `#343E48` (icon's own slate) chosen by the builder although the audit plan lists it as Glenn's open question — documented in pubspec comment + PR body; one-line flip to `#0B5CFF` if Glenn wants it. **Coordinator rebased onto main `a5a0040` 6 Dec ~14:50 CST — CLEAN, no conflicts**; new head `d0dcd76`, force-pushed. Post-rebase gates: analyze 0 issues, invariants/colors PASS; PNGs re-verified (exact sizes, valid). **PR #116 opened (draft) 6 Dec ~14:50 CST; CI run 47700056712 BOTH JOBS GREEN on first run (Flutter pass 4m43s, Atlas pass 6m39s); MERGEABLE/CLEAN. Merge delayed ~15 min by a GitHub API rate limit (remaining 0, reset 21:13:53 UTC) — waited, then marked ready, SQUASH-MERGED as #116 / `8288edf` 6 Dec 21:14:23 UTC; branch auto-deleted, local main fast-forwarded to `8288edf`.** On-device PWA install/home-screen/splash appearance NOT verified from this VM (needs `flutter build web` + phone) — per the audit plan. |
| versioncode | Play Billing P-PB-7 docs half (CHANGELOG + versionCode rule) | `recon2/versioncode-changelog` | **MERGED as PR #107** (squash, merge SHA `56b902a`, 6 Dec 2026 16:13:45 UTC; main now `56b902a`). CI run 47670918011: Flutter job pass 4m21s, Atlas job pass 6m53s. Branch pruned (remote auto-deleted on merge; local branch + worktree removed; local main fast-forwarded to `56b902a`). Builder's full-suite `flutter test` was OOM-killed at +169 passing, 0 failures (6 GB VM limit) — CI is the authoritative gate; future full-suite runs need `--concurrency=1` or a bigger-memory host. |
| build-hardening | Play Billing P-PB-4 + P-PB-8 (signing fallback + compileSdk force) | `recon2/build-hardening` | **MERGED as PR #108** (squash, merge SHA `b074351`, 6 Dec 2026 16:37:04 UTC; main now `b074351`). CI run 47673109783: Flutter job pass 4m40s, Atlas job pass 8m39s. Branch auto-deleted on merge; local branch + worktree removed; local main fast-forwarded to `b074351`. |
| handbook-rebase | Handbook PRs #101 (Git/CI-CD), #102 (Testing/QA), #103 (React/Tailwind), #105 (Flutter Play Billing) — all mergeable=false/dirty after #85 merged, all conflict on `docs/handbooks/README.md` | `recon2-rebase-<pr>` worktrees | REBASE DISPATCHED 6 Dec ~10:40 CST (4 parallel agents, one per PR). **BLOCKED 6 Dec ~10:40–10:41 CST for #101, #105, AND #102: all three rebase agents stopped by a runtime execution-risk check on the `git worktree add` step** — the notice prohibits running git commands inside the flagged worktree (even read-only) and requires Glenn's own confirmation after being told of the risk; the parent task's pre-written go-ahead was judged insufficient by the agents. Worktrees left in place: `recon2-rebase-101` (branch at e7f6337, main b074351, no rebase started), `recon2-rebase-105` (branch at 7a6f8cc, pre-rebase diff only README.md +35 + v1.1 PDF), `recon2-rebase-102` (branch at 67672bf, 3 commits; pre-rebase analysis complete — net diff vs merge base exactly README.md +32 + testing_qa v1.2 PDF 1,601,566 bytes; planned resolution: keep main's README verbatim, append this PR's content verbatim). Remote branches untouched; PRs still at old heads. #103 agent SUCCEEDED (only one of the four not stopped by the flag): rebased onto b074351, README conflict resolved (main verbatim + PR's 13 lines appended, heading demoted # → ##), pushed head 6de54fc, CI green, **MERGED as #103 / ba1f2fe 6 Dec 16:55:45 UTC**; branch auto-deleted, local main at ba1f2fe. **NEEDS GLENN: confirm in plain words whether to proceed with processing these worktrees (rebase/push) despite the check, or leave the lane un-done and remove the worktrees.** Do NOT work around the check by doing the same rebase from the coordinator — that would bypass a safeguard. Merge order after CI green (if unblocked): #101 → #102 → #103 → #105; re-check MERGEABLE/CLEAN before each merge (a merge can re-dirty the next README). |
| red-handbooks | #98 (Dart/Flutter handbook, run 47485551705, Android job fail ~1m20s) + #104 (Play Billing handbook, run 47509780915, Android job fail ~1m13s); gates job passes on both | — | **DIAGNOSED 6 Dec ~10:41 CST: both RED for the same transient cause — Maven Central HTTP 429.** Failing step "Run Android Atlas bridge JVM unit tests (remote Maven only)" (`./gradlew :app:testDebugUnitTest --refresh-dependencies`): `Could not GET kotlin-gradle-plugins-bom:2.2.20.pom — Received status code 429 from server: Too Many Requests`, build died in Gradle plugin resolution before any compilation/test; byte-identical on both runs. Ruled out: not the PRs (both docs-only — README + one PDF each) and not the base (no workflow or Gradle changes between bases and current main). Same Android job passes on main/other PRs after both failures (main run 47671732398 OK 6 Dec 16:13 UTC); the 429 window was narrow and closed. **Coordinator re-ran both failed jobs 6 Dec ~10:44 CST (`gh run rerun --failed`); new Android jobs pending, gates already pass.** No code change, no rebase. **UPDATE 6 Dec ~10:54 CST: BOTH RE-RUNS GREEN** (#98 Android pass 6m53s, gates pass 4m7s; #104 Android pass 8m23s, gates pass 4m55s). **BUT both are now CONFLICTING/DIRTY** (mergeable=false) — same `docs/handbooks/README.md` conflict as #101/#102/#103/#105. They need the same rebase, which is BLOCKED on the same Glenn confirmation as the handbook-rebase row. Do NOT merge while dirty. Optional hardening (later, Glenn's browser/workflow token): the step's `--refresh-dependencies` turns a brief 429 into a hard red — dropping it or adding retry/backoff would reduce recurrence. |
| invariant9 | Invariant 9 gate fix (`SCHEME_PANEL` regex) | `recon2/invariant9` | **DELIVERED 6 Dec ~13:44 CST:** commit `c396d0e` (4 files, +419/−37). Three blind spots fixed, not one: `SCHEME_PANEL` double dot after `colorScheme` (the tasked bug — D4 `Colors.black` dot border shipped past it); `HARD_FG` missing `\s*:` after `foregroundColor`, so the statement pass could never fire on the canonical shape; `SCHEME_SIDE` `Border.(all|side)` never matches the real `BorderSide(` constructor. Scan refactored into `check_paired_foreground(text)` (imported by the new selftest, no duplicated regex) with a 12-line radius on the statement pass — fixing HARD_FG otherwise false-positives on `meeting_map_screen.dart:1417` (sheet background + nested Zoom button 59 lines apart). New `tools/selftest_invariant9.py` (310 lines): PASS, 12 cases. One pre-existing violation surfaced and fixed in-PR: `companion_guide_overlay.dart:377` `Colors.black` shadow → `colorScheme.shadow`. AGENTS.md invariant-9 description updated in sync. Builder gates: analyze 0 issues; full suite 1292 passed, 0 failed (16 chunks — single-process run not runnable on this VM: /tmp pressure + restarts; per-file coverage audited); invariants/colors/selftests 3/7/9/14 PASS. **Coordinator rebased cleanly onto main `90a50cd` (no conflicts) → `997780b`; gates re-run post-rebase (invariants, selftest 9, colors, selftests 3/7/14 all PASS). PR #112 opened (draft) 6 Dec ~13:47 CST; CI run 47693438053 BOTH JOBS GREEN on first run (Flutter pass 4m26s, Atlas pass 8m29s); MERGEABLE/CLEAN. Marked ready, SQUASH-MERGED as #112 / `82a03e8` 6 Dec 19:55:22 UTC; branch auto-deleted (404 on check), local main fast-forwarded to `82a03e8`.** |
| pad-record | Flutter P-FP-1 PAD decision record (docs-only, `blueprints/` note) | `recon2/pad-record` | **DELIVERED 6 Dec ~14:26 CST:** branch `recon2/pad-record`, head `47970a5` (3 files, 1 commit; new `blueprints/pad-decision-record.md` 193 lines with v1.1 wording + restored 1 GB install-time cap + LexiForge tier table; pubspec −1 line; deleted unreferenced `assets/screen-20260903-084152.mp4` 12,851,752 B — repo-wide grep zero references, verified by coordinator too). Builder gates: analyze 0 issues, invariants/colors PASS; flutter test NOT run to completion (environmentally blocked: dispatch timeout, OOM test compiler, /tmp full, OOM under sibling load — CI is the gate). **Coordinator rebased onto main `d6cd6b2` 6 Dec ~14:29 CST — CLEAN, no conflicts**; new head `7f0b9bb`, force-pushed. Post-rebase gates: analyze 0 issues, invariants/colors PASS. **PR #115 opened (draft) 6 Dec ~14:31 CST; CI run 47698058066 BOTH JOBS GREEN on first run (Flutter pass 4m58s, Atlas pass 6m27s); MERGEABLE/CLEAN. Marked ready, SQUASH-MERGED as #115 / `a5a0040` 6 Dec 20:37:39 UTC; branch auto-deleted, local main fast-forwarded to `a5a0040`.** |
| gguf-store | Shared GGUF model store (§12, cross-repo spec `~/workspace/shared-gguf-store/SPEC.md` v1, Glenn-approved 6 Dec) — scanner/suggester in Dart + SAF platform channel, fd-path load feeding `loadModel` | `recon2/gguf-store` | DISPATCHED 6 Dec ~12:10 CST (1 builder, worktree `recon2-gguf-store`). All parent-supplied paths re-verified by coordinator at main ba1f2fe before dispatch (GgufModelInfo :38, sha256Hex :49, downloadModel :518 + stream-hash :607–617, _fileMatchesDigest :378, legacy dir getApplicationDocumentsDirectory :396, loadModel :30, MainActivity MethodChannel pattern :16/:35, zero SAF hits, full llama .so set, ffi ^2.2.0 / crypto ^3.0.5 in pubspec). Coordination: P1 (gguf-load-guard) still in-flight locally, branch not yet on remote — builder instructed to feed `loadModel`, not duplicate it, and to note the overlap. Device legs (Moto G fd load, migration, grant loss) go in the PR body as UNTESTED specs for Glenn's phone. If SAF proves unworkable, spec the failure with evidence and stop (spec §15). **DELIVERED 6 Dec ~13:12 CST:** commit `2019dd3` (17 files, +3,534/−78; SAF channel, GGUF header parser, index, fit/suggester, fd loader, migration, settings UI, 24 tests; `package_info_plus ^10.2.1`; 4 new REQUIRED_KEYS in verify_invariants.py). Diff verified by coordinator (all 7 new files real blobs, 3.4–30 KB; MainActivity wiring follows the STEP_COUNTER_CHANNEL pattern; one `_loadFromPath` loader seam). Builder gates: analyze 0 issues, store tests 24/24, gguf service tests 33/33, invariants/colors/selftests PASS; full suite NOT completed locally (VM /tmp + OOM stalls — CI is the gate); Kotlin never compiled locally. **PR #111 opened (draft) 6 Dec ~13:19 CST; CI run 47690697601: gates PASS 4m51s, Atlas FAIL 6m53s — `:app:compileDebugKotlin` 'Unresolved reference documentfile' (SharedGgufStoreChannel.kt:14): the import was right, the library was missing from the classpath (no plugin brings it transitively). Coordinator fix `dd98798` added `androidx.documentfile:documentfile:1.1.0` to android/app/build.gradle.kts (verified live: 1.1.0 is current stable, May 2025). CI run 47691798634 on head `dd98798`: BOTH JOBS GREEN (Flutter pass 3m29s, Atlas pass 6m53s); MERGEABLE/CLEAN. Marked ready, SQUASH-MERGED as #111 / `90a50cd` 6 Dec 19:37:30 UTC; branch auto-deleted (404 on check), local main fast-forwarded to `90a50cd`. Device legs left for Glenn's phone: fd load (no app-private copy), migration (move-once, never re-prompt), grant loss (re-prompt, never silent private download) — all specced in the PR body.** |

Known Wave 1 overlaps: `chatbot_screen.dart` is edited by both gguf (load path) and a11y (send-FAB tooltip only) — second merge needs a rebase. `AGENTS.md` is edited by versioncode only (pad-record uses a `blueprints/` note deliberately). `.github/CODEOWNERS` (git-docs P3) may 404 on push — if so it becomes a drafted patch instead.

## Wave 2 — queued (dispatch after Wave 1 merges, in priority order)

1. Dart: P3–P8 perf cluster (P6 telemetry first, then P3/P4/P5, P7 isolate, P8 atomic writes), P10+P11 adaptive/meeting, P13 journal decrypt cache, P20 SOS-to-secure-storage, P21+P22+P23+P25 hygiene batch, P26+P28 prefs/seams, P16 bounded pumps, P17 goldens, P18 PR B (SOS-cluster widget tests), P29a screenFor default. P15/P18-A/P19-CI are workflow — drafted patches, not PRs.
2. QA: Q1+Q3+Q2 (intent/coach accuracy), Q4+Q5 (replay fixtures + meeting seam), Q11+Q12+Q13+Q15 (guards), Q7+Q8+Q9 (race/soak — Q7 sequences with P2), Q17+Q22+Q23, Q18+Q19+Q20+Q21 (Q21 with the D15-decided format: `docs/qa/runs/<date>_<sha>.json`, v1.2 M15 field list verbatim; `docs/` is gitignored — force-add). Q6/Q16 decision-gated (spec-only).
3. React P-RT-5–P-RT-9 (P-RT-10 gated on X-M9).
4. D1–D4 residuals from PR bodies + supplementary-audit residuals (engines-floor question, uuid@9.0.1 advisory, Admin 14 modular migration + Node ≥ 22 triage — spec the triage if it needs Glenn).

## Decision-gated — SPEC ONLY (write the specs here as the loop runs; do not build)

- Dart: P9 go_router (L), P12 splash adoption, P14 sealed migration (L), P27 restore design, P29b SHA-pinning (needs Glenn's SHA-vs-tag decision).
- Git/CI-CD: P12 ruleset scope/sequencing/squash-only lock, P13 release.yml + CI-signing decision, P14 SHA-pinning (D1). Rules 9/10/12 wording + canonical bisect test file — texts must come from Glenn, not invented; Rule 11 is verifiable from the 4 Dec PR #23 lesson.
- QA: Q6 Playwright (needs `flutter build web` viability, X-M9's open question), Q16 PBT library adoption (Glenn's call on the dependency).
- React: P-RT-10 Web Vitals (gated on X-M9).
- Play Billing: P-PB-1 (also gated on P13/P19 + D2), P-PB-2 (decision), P-PB-3 rides P-PB-1, P-PB-5 (only if backup ever flips), P-PB-6 (until D11), P-PB-9 (gated on D11).
- Flutter Play Billing: P-FP-2–P-FP-6 (all gated on D1; P-FP-2 also D2+D3; P-FP-4 also D8; P-FP-5 also P-PB-6 + P-PB-1; P-FP-6 also D6).
- Closeout (PR #106): Flutter D1 still OPEN and first (gates everything billing; if yes, D2 is a one-time lifetime unlock, not subscriptions); Flutter C9 PARKED until D1; QA D15 ADOPTED (see Q21 above); D2 signing route still OPEN; D3 release.yml adoption order still OPEN.
- Workflow files (`.github/workflows/*`): token CANNOT push them — draft patches as files for Glenn's browser/laptop (precedent: `~/workspace/recovery-prs/ci-gate-completeness.patch`). Never attempt a workflow push.

## Wave 2 merge table (fill in as PRs merge)

**MANDATE UPDATE 6 Dec ~10:29 CST (Glenn, main chat):** the "NEVER merge handbook/closeout docs PRs" line is REVOKED. Docs PRs merge under the exact same gate as code PRs (CI green on head + MERGEABLE/CLEAN, ready first, squash, verify merge + SHA, prune after confirming). Parent merged #106 (closeout, `024892b`, CI run 47654959013) and #85 (TS/Node + HTML handbooks, `2ffde55`, CI run 47499922551) under the new mandate before handing the lane to this loop. #54/#56 stay OPEN (device-gated); #4 never merges. REPO_STATE.md is on main (landed with #106) and goes stale as merges land — refresh via follow-up PR and re-refresh at the stable stopping point.

| PR | Plan(s) | Merge SHA | CI run | Notes |
|---|---|---|---|---|
| #117 | REPO_STATE refresh after Wave 1 (main 8288edf, 13 merges, 8 open PRs) | `874c884` | 47703084487 (Flutter pass 4m58s, Atlas pass 7m11s) on head `13d73ee` | Main `8288edf` → `874c884`. Branch auto-deleted. First Wave 2 merge; re-refresh owed at the stable stopping point (after handbook merges land). |
| #101 | Git/CI-CD 10-Pack Masterbook (rebase of dirty PR) | `c5edde0` | 47706663210 (Flutter pass 3m48s, Atlas pass 7m28s) on head `58eeb1b` | Main `874c884` → `c5edde0`. Branch auto-deleted. Green on the rebased head; ready → squash → verified MERGED + SHA. First handbook rebase merged; each subsequent handbook PR needs a re-rebase onto the new main. |
| #108 | P-PB-4 + P-PB-8 (signing guard + compileSdk force) | `b074351` | 47673109783 (Flutter pass 4m40s, Atlas pass 8m39s) | Main `56b902a` → `b074351`. Branch auto-deleted. |
| #103 | React/Tailwind handbook (rebase of dirty PR) | `ba1f2fe` | 47674666569 (Flutter pass 4m44s, Atlas pass 7m27s) | Main `b074351` → `ba1f2fe`. Branch auto-deleted. Rebase agent was the only one of the four NOT stopped by the execution-risk flag. |
| #109 | Git/CI-CD P5 leak_scan tool + pre-commit hook | `48dbf79` | 47685591156 (Flutter pass 4m37s, Atlas pass 7m22s) | Main `ba1f2fe` → `48dbf79`. Branch auto-deleted. Third attempt (two restart-drain failures before it). CI half of P5 remains Glenn-applied (workflow patch). |
| #110 | Git/CI-CD P1+P2+P3+P4 (.gitattributes + CODEOWNERS + merge-loop runbook) | `700935d` | 47689534655 (Flutter pass 4m31s, Atlas pass 7m11s) on head `e5e4427` | Main `48dbf79` → `700935d`. Branch auto-deleted. First run red on a 1-test flake (unidentified, no marker in log) + a REAL overlay-manifest hash mismatch (WO-4C edit without re-hash); fixed by coordinator commit `e5e4427`. |
| #111 | Shared GGUF model store (§12) — SAF folder, scanner, suggester, fd loader, migration | `90a50cd` | 47691798634 (Flutter pass 3m29s, Atlas pass 6m53s) on head `dd98798` | Main `700935d` → `90a50cd`. Branch auto-deleted. First run red: Atlas `:app:compileDebugKotlin` failed — `androidx.documentfile` missing from the compile classpath; fixed by coordinator commit `dd98798` (`androidx.documentfile:documentfile:1.1.0`, current stable May 2025). Device legs (fd load, migration, grant loss) UNTESTED — specced in the PR body for Glenn's Moto G. |
| #112 | Invariant 9 gate fix (3 blind spots: SCHEME_PANEL double dot, HARD_FG missing colon, SCHEME_SIDE BorderSide) + selftest + 1 surfaced violation fixed | `82a03e8` | 47693438053 (Flutter pass 4m26s, Atlas pass 8m29s) on head `997780b` | Main `90a50cd` → `82a03e8`. Branch auto-deleted. Green on first CI run; rebased cleanly onto `90a50cd` before the PR (no conflicts). |
| #113 | Dart P1+P2 (X-M1 GGUF load wired + X-M2 single-slot heavy-op guard) merged with the #111 shared-store loader: one `_loadFromPath` loader, guard-wrapped `loadSharedModel` + `downloadModelToShared`, known shared-only fingerprint gap documented | `f58b753` | 47694951833 (Flutter pass 3m55s, Atlas pass 6m25s) on head `a0d420d` | Main `82a03e8` → `f58b753`. Branch auto-deleted. Green on first CI run. Rebase onto `82a03e8` conflicted only in `gguf_inference_service.dart` (3 hunks); resolved per the planned merged design. Local gates post-rebase: analyze 0 issues, GGUF tests 67/67, invariants/colors/selftests PASS. P1's literal generate-after-load test remains device-gated (Moto G end-to-end, specced in PR body). |
| #114 | React P-RT-1–P-RT-4 (a11y cluster: icon-button tooltips, InkWell keyboard reachability, fellowship live region, traversal + contract tests) | `d6cd6b2` | 47696631642 (Flutter pass 4m50s, Atlas pass 8m45s) on head `eb93470` | Main `f58b753` → `d6cd6b2`. Branch auto-deleted. Green on first CI run. Rebase onto `f58b753` was clean (no conflicts — P1/#111 never touched the FAB tooltip region). Local gates post-rebase: analyze 0 issues, a11y tests 38/38, invariants/colors/selftests PASS. |
| #115 | Flutter P-FP-1 PAD decision record (docs-only) + drop unreferenced 12.8 MB mp4 | `a5a0040` | 47698058066 (Flutter pass 4m58s, Atlas pass 6m27s) on head `7f0b9bb` | Main `d6cd6b2` → `a5a0040`. Branch auto-deleted. Green on first CI run. Rebase onto `d6cd6b2` clean. Local gates post-rebase: analyze 0 issues, invariants/colors PASS; flutter test never completed locally (environmental OOM/tmpfs) — CI is the authoritative suite run. |
| #116 | HTML PR-H1 + PR-W7 folded (PWA icons + 32×32 favicon regenerated from app icon) | `8288edf` | 47700056712 (Flutter pass 4m43s, Atlas pass 6m39s) on head `d0dcd76` | Main `a5a0040` → `8288edf`. Branch auto-deleted. Green on first CI run. Rebase onto `a5a0040` clean. Merge delayed ~15 min by a GitHub API rate limit (remaining 0, reset 21:13:53 UTC) — waited for reset, then ready+merge verified. Local gates post-rebase: analyze 0 issues, invariants/colors PASS. Maskable background `#343E48` (builder's choice, flagged in PR body — Glenn can flip to `#0B5CFF` in one line). |
| #102 | Testing/QA 10-Pack Masterbook v1.2 (rebase of dirty PR; re-rebased after #101's merge) | `e94811a` | 47717382257 (Flutter pass 4m31s, Atlas pass 7m53s) on head `74825fa` | Main `c5edde0` → `e94811a`. Branch auto-deleted. Merged 7 Dec 00:33:26 UTC. |
| #118 | QA Q11+Q12+Q13+Q15 + React P-RT-7 (sponsor checksum verify, GGUF SHA tests, cooldown boundary, workbook import validation) | `da374cf` | 47717225025 (Flutter pass 4m36s, Atlas pass 7m18s) on head `4e5ca45` | Main `e94811a` → `da374cf`. Branch auto-deleted. Merged 7 Dec 00:33:52 UTC. Q11 is a BREAKING change (codes from older builds no longer validate; sponsors must regenerate). Q13 widget half spec-only (blocked on Q14). |
| #122 | Offline Backup / Restore 10-Pack Masterbook (sibling masterbook-placement lane, NOT Wave 2) | `411a616` | 47742875929 (both jobs success) on head `7f91cf5` | Main `da374cf` → `411a616`. Branch auto-deleted. Merged by the sibling coordinator 7 Dec ~03:3x UTC. First of its four placements landed. |
| #123 | Dart P21+P22+P23+P25 hygiene batch (image budget 32 MiB, UI hygiene, fail-closed defaults, desktop text/keyboard) | `dcfaa88` | 47743780454 (Flutter pass ~4m39s, Atlas pass ~7m23s) on head `4a545c0` | Main `411a616` → `dcfaa88`. Branch auto-deleted. Merged 7 Dec 03:46:30 UTC. Schema v19 now on main (`circle_outbox_entries.attempt_count`). Real defect fixed: `backoffMsForAttempts` 64-bit overflow → capped at 60 min. P6 owns the same imageCache cap — reconciles at its rebase. PIN-test 30 s load flake recorded in PR body. |
| #121 | SQL & SQLite 10-Pack Masterbook (sibling masterbook-placement lane, NOT Wave 2) | `e747e0d` | 47744324697 (both jobs success) on rebased head `a208cc0` | Main `dcfaa88` → `e747e0d`. Branch auto-deleted. Merged by the sibling coordinator 7 Dec ~03:52 UTC. Earlier nameless 1-failure on the original head confirmed a flake (identical content green on re-run). |
| #120 | On-Device AI & Local LLMs 10-Pack Masterbook (sibling masterbook-placement lane, NOT Wave 2) | `3266aac` | 47745578098 attempt 2 (failed-job re-run, both jobs success) on head `64b1f90` | Main `e747e0d` → `3266aac`. Branch auto-deleted. Merged by the sibling coordinator 7 Dec 04:10:17 UTC. Same nameless 1-failure flake on attempt 1, cleared on re-run. Verified: the book contains zero GGUF-path mentions, so Glenn's 22:13 CST Documents reversal needs no follow-up here. |
| #125 | Dart P5+P10+P11 adaptive (off-screen tickers, 600dp nav breakpoint, meeting side-by-side) | `d6e589a` | 47746559288 (both jobs success) on rebased head `5943463` | Main `3266aac` → `d6e589a`. Branch auto-deleted. Merged 7 Dec 04:17:34 UTC. Rebase kept both sides in `meeting_map_screen.dart` (P25 Ctrl+K wrapper + P11 wide Row). |
| #124 | Dart P6+P3+P4 perf-core (frame telemetry, saveLayer removal, repaint isolation) | `add22c9` | 47745991833 (both jobs success) on rebased head `31751b2` | Main `d6e589a` → `add22c9`. Branch auto-deleted. Merged 7 Dec 04:18:13 UTC. Rebase kept 50 MiB imageCache cap (P6 owns the value, supersedes hygiene's 32 MiB) + both sides in `themed_background.dart`/`celestial_artwork.dart`. |
| #129 | QA Q4+Q5 replay fixtures + meeting seam + TSML golden | `87c5ed9` | 47745314698 (both jobs success) on head `6eb2d1b` | Main `add22c9` → `87c5ed9`. Branch auto-deleted. Merged 7 Dec 04:19:13 UTC. Q5's `clientForTesting` seam unblocks Q9 (batch 2). |
| #128 | QA Q1+Q3+Q2 intent/action/model goldens | `0ce7210` | 47745308641 (both jobs success) on head `ed5cc3c` | Main `87c5ed9` → `0ce7210`. Branch auto-deleted. Merged 7 Dec 04:20:04 UTC. Q2's model-accuracy test SKIPS everywhere (no `libtensorflowlite_c-linux.so` on Linux hosts incl. CI) — CI provisioning step is a batch-2 workflow-patch item. Model measured 51/58 = 0.879 under LiteRT (floor stays 0.50 until the test executes in CI). |
| #127 | Dart P13+P20+P29a journal decrypt cache + SOS-to-secure-storage + screenFor default | `5a543e0` | 47749096684 (both jobs success) on re-rebased head `8deb460` | Main `e2539c8` → `5a543e0`. Branch auto-deleted. Merged 7 Dec 04:35:22 UTC. P20 moved the SOS trio to `flutter_secure_storage` (prefs→secure migration, 5 s bound); the 5 s bound's rea5 + P22 casualties were fixed by a test-side secure-storage mock (not a pump — three sequential 5 s reads need 15 s of fake time). Re-rebase kept both sides in `dashboard_navigation_test.dart` (P10 pin + `{Profile? profile}` param) and `verify_invariants.py` (P20 REQUIRED_KEYS removal + perf-core needle). |
| #126 | Dart P7+P8 data-layer (Drift background isolate + atomic writes) | `fe86289` | 47751287594 (both jobs success) on re-rebased head `e9f40f9` | Main `5a543e0` → `fe86289`. Branch auto-deleted. Merged 7 Dec 04:51:33 UTC. Clean re-rebase onto `e2539c8` (no conflicts); `createInBackground` + v19 both present, `.g.dart` zero diff vs main; P8 atomic copy reconciled with #118's workbook validation. |
| #130 | Dart P16+P17+P18 PR B test-hygiene (bounded pumps, goldens, SOS-cluster widget tests) — 4 baselines regenerated from the current correct render per Glenn's call (option 1, 7 Dec ~08:32 CST) | `bcd4319` | 47844390516 (Flutter pass 5m20s, Atlas pass 9m36s) on head `d9f442e` | Main `fe86289` → `bcd4319`. Branch auto-deleted. Merged 7 Dec 14:49:32 UTC. Regeneration verified: local pre-regen run reproduced CI run 3's 4 failures bit-identically (Settings 2.0x 1.66%/5480px, Dresser 2.94%/9693px, AvatarVisual 0.05%/151px, Splash 15.01%/49404px); new baselines are decode noise only — max delta 1 LSB except 14 px (dresser) + 58 px (avatar-visual) at delta 2 in single antialiased-edge clusters (dresser x[189..199] y[94..95], avatar-visual 3 clusters x[177..211] y[344..347]); pixel counts match CI exactly; post-regen goldens 8/8 green locally; diff touched ONLY the 4 PNGs; no tolerance change. Commit `d9f442e` (4 files, binary only). |
| #137 | QA Q18+Q19+Q20+Q21 process (quarantine policy, ADB smoke script, rotation coverage, D15 device-result records) | `9328a69` | 47933559131 (both jobs success) on head `7aa945e` | Main `bcd4319` → `9328a69`. Branch auto-deleted. Merged 7 Dec 22:36:05 UTC. First batch-2 merge. Q18 policy in CONTRIBUTING.md + AGENTS.md (flake → tracked issue + owner + 24 h SLA); skips name #132. Q19 `tools/adb_smoke.sh` (executable; device run Glenn-side). Q20 rotation tests 7/7. Q21 `docs/qa/README.md` + two backfilled run JSONs (Nov 29 file uses corrected git_sha `5eaf209…`). New issue #136 opened by coordinator for the one-off `schema_migration_test` backup-export 30 s timeout under host load (same class as #133, own issue per Q18). |

**Update 7 Dec 2026 ~08:5x CST (Wave 2 continuation coordinator) — #130 MERGED; batch 2 dispatched.**
- **#130 MERGED as `bcd4319`** (squash, 7 Dec 14:49:32 UTC; CI run 47844390516 both jobs green on head `d9f442e` — Flutter 5m20s, Atlas 9m36s; MERGEABLE/CLEAN; ready → squash → verified MERGED + SHA; branch auto-deleted, local main fast-forwarded to `bcd4319`). Main is now `bcd4319`. Step 1 of the continuation brief complete: Glenn's option-1 call executed exactly as specified.
- **Batch 2 dispatched 7 Dec ~08:5x CST** (7 builders, worktrees `~/workspace/recovery-prs/recon2-<slug>`, branches `recon2/<slug>`, all off main `bcd4319`): prefs-seams continuation (P26+P28 — worktree already holds 106 modified files + 7 new files uncommitted, review-first), qa-race-soak (Q7+Q8+Q9), qa-misc (Q17+Q22+Q23), qa-process (Q18+Q19+Q20+Q21, Q21 D15 format), react-minors (P-RT-5+P-RT-6+P-RT-8; P-RT-9 verify-only, done by #116), residuals (D1–D4 PR-body residuals + supplementary-audit residuals + #113 fingerprint follow-up), workflow-patches (P15/P18-A/P19-CI + Q23 CI half + Q2 `.so` provisioning step — patch files only). Known overlaps flagged in briefs: P-RT-5 vs P26 (quest persist), Q22 vs residuals (both touch `gguf_inference_service.dart`); coordinator reconciles at rebase in merge order.
- **Restart-drain re-dispatch (7 Dec ~09:4x CST):** three batch-2 submissions errored on "restart drain in progress" — workflow-patches, qa-process, qa-misc. All three re-dispatched with identical briefs (same Wave 1 / batch-1 precedent). Four builders never stopped: prefs-seams, qa-race-soak, react-minors, residuals.
- **Workflow-patches DELIVERED 7 Dec ~10:00 CST** (re-dispatch agent `3b758705`): the drain-killed first submission had already written the 5 new patches + updated README (7 Dec 15:18–15:31 UTC) — the re-dispatch verified rather than re-drafted, and the verification caught a real defect round 2 missed. `~/workspace/recovery-prs/recon2-workflow-patches/` now holds 12 patches + README, canonical order P10 → P11 → P7 (`--reject`) → P6 (by hand) → P8 → P9 → P5 → P15 → P18-A → P19 → P19b → Q2 → Q23. Full canonical sequence applied end-to-end with real `git apply` on clean `bcd4319` (scratch `recon2-wf-verify2/`); all YAML valid; final state asserted (6 jobs incl. `golden-tests` + `leak-gate`; `--fatal-infos` ×1, `--coverage` ×1, `firebase-tools@15.38.1` ×2, no unpinned `npx firebase-tools`, no `|| true`, `set -euo pipefail` ×12, `persist-credentials: false` ×4, bare `pull_request:` + `paths:`, `push: branches: [main]` intact). **Q23 defect fixed:** the shipped `q23-coverage.patch` had a hunk with zero trailing context lines (`@@ -57,2 +57,2 @@`) — fails `git apply --check` AND GNU `patch` on clean `bcd4319` despite byte-identical content; rewritten as `@@ -57,3 +57,3 @@` with P7's step as trailing context. Consequence, recorded in the README: Q23 now applies ONLY after P7. **Q2 NOT yet a deliverable patch:** LiteRT main build resumed detached (`~/workspace/recovery-prs/q2-so-probe/tflite_build_main/`, PGID 7201, 21% at report time, ~1–1.5 h left at ~1%/min; survives session end, a VM restart kills it). Mechanism re-verified live (pinned SHA `ad4742406be13399039f58bb42c7d22afbaf997f` fetchable by SHA; `tflite_flutter` 0.12.1 `bindings.dart:37-38` confirms the blobs path; Q2 test is `test/intent_goldens_test.dart:198`; prebuilt `libLiteRt.so` exports zero `TfLite*` symbols — building from source is the only route). Draft patch at `~/workspace/recovery-prs/q2-so-probe/q2-tflite-lib.DRAFT.patch` (`git apply --check` passes in canonical pre-Q23 position, Q23 still applies after it). Promotion requires (a) the build producing `libtensorflowlite_c.so` exporting `TfLiteInterpreterCreate`, and (b) the Q2 test executing (not skipping) and passing locally with the `.so` in the SDK blobs dir — follow-up job when the build finishes. No PR, no push, no repo workflow files touched; `recon2/workflow-patches` left unpushed, no commits made anywhere.
- **Second restart drain (7 Dec ~13:39 CST):** killed qa-race-soak (`43293f90`) and residuals (`e3bee549`) mid-flight, and the qa-misc re-dispatch (`b5341a58`) is also errored. All three re-dispatched as continuations 7 Dec ~13:41 CST with review-first briefs. (Update 14:04 CST: the late-delivered `b5341a58` handoff confirms it died in the same 13:39 drain — no action needed, its successor `386d1f3c` was already running and the verified tree state already included its work. The qa-race-soak continuation `516adc32` was also killed by the same drain before touching anything — worktree re-verified byte-identical, 13 uncommitted items, +344/−115 — and re-dispatched a second time as `fac1c6c9`.)
- **react-minors DELIVERED + PR #135 opened (draft) 7 Dec ~15:52 CST.** Builder `7fc0b2e4` delivered commit `e7ea4c9` (12 files, +596/−19; P-RT-5 rollback + P-RT-6 shared validator + P-RT-8 30 s rules-matrix timeout; P-RT-9 verified done — 32×32 favicon from #116). Coordinator-verified live: diff matches the claim exactly; pubspec change is the P-RT-5 test's direct dev dep (`shared_preferences_platform_interface ^2.4.0`, lock classification-only, same 2.4.1); no workflow/handbook/GGUF-path touches. Gates: analyze 0, invariants/colors/selftests PASS, targeted tests green (quest 10, validator 7/7, regression 17/17); full suite 127/130 files green, 3 files environmentally incomplete on the VM (zero assertion failures — CI arbitrates). PR #135 opened as draft, head `e7ea4c9`, body from `~/workspace/recovery-prs/pr-react-minors-body.md` (3,481 chars, verified intact), CI run 47927794458 pending. **Merge HELD until prefs-seams (P26) merges** — then rebase (failing-prefs test store moves to the `SharedPreferencesAsync` platform interface) before merging. (The coordinator's `gh pr create` exec was interrupted by a service restart mid-call — the PR was verified created anyway, no duplicate opened.)
- **Third restart drain (7 Dec ~15:52 CST):** killed prefs-seams (`8fbfcea8`, ~7 h in), qa-misc continuation (`386d1f3c`), and qa-race-soak continuation (`fac1c6c9`). All three re-dispatched as continuations 7 Dec ~15:53 CST with review-first briefs against freshly verified states: prefs-seams — HEAD `8288edf`, now 108 modified files (+801/−515) + 7 new files, nothing committed/pushed (builder added 2 modified files during its run, incl. `AGENTS.md` + `tools/verify_invariants.py` hunks the continuation must judge/revert — the AGENTS.md quarantine-policy entry belongs to qa-process Q18, not P26/P28); qa-misc — unchanged, 11 items, +102/−507; qa-race-soak — unchanged, 13 items, +344/−115. Still running: qa-process re-dispatch (`fe87426a`), residuals recovery (`6fe58593`). States verified by the coordinator before re-dispatch: qa-race-soak — HEAD `bcd4319`, 13 uncommitted items (7 modified + 6 new race/soak test files, +344/−115), nothing pushed; residuals — local commit `479168a` (16 files, +396/−43: #113 fingerprint via `SharedModelInfo.lastModified`, D1 500-cap, D3 `TicketCategory` enum, D4 back-collapse, engines `>=24.12.0`, M4 ordering migration) on `bcd4319`, tree clean, NOT pushed (remote has no `recon2/residuals` branch) — recovery brief is verify-the-commit + finish gates + push, and report the uuid@9.0.1 / Admin 14 triage status (not mentioned in the commit message); qa-misc — HEAD `bcd4319`, 11 uncommitted items (5 modified incl. deleted `test/journal_crypto_test.dart` + 6 new files, +102/−507), nothing pushed — review-first brief flags the −147-line `schema_migration_test.dart` change (seeder extraction must move code, not delete coverage) and the deleted crypto test (split files must cover the same cases). Still running: prefs-seams, react-minors, qa-process re-dispatch (`fe87426a`). (Spawn note: the qa-misc continuation spawn failed twice with "database error: database write admission timeout after 5000ms" before succeeding on the third attempt after a 60 s wait — runtime load, not a brief problem.)
- **#137 MERGED as `9328a69` (7 Dec 22:36:05 UTC)** — first batch-2 merge; main `bcd4319` → `9328a69`. CI run 47933559131 both jobs SUCCESS on head `7aa945e`; MERGEABLE/CLEAN; ready → squash → verified MERGED + SHA; branch auto-deleted (no prune needed). Coordinator opened issue #136 (schema_migration 30 s timeout flake, one occurrence under host load) before merging. **Note for later lanes:** main has moved — prefs-seams, qa-race-soak, qa-misc, residuals, react-minors (#135, held for prefs-seams) and the GGUF lane all based on `bcd4319` now need rebase onto `9328a69` before their PRs merge; the qa-process AGENTS.md quarantine entry is now on main, so the prefs-seams continuation's AGENTS.md hunk must be reverted (it belongs to Q18, already landed).
- **GGUF lane dispatched 7 Dec ~16:06 CST + D13 follow-up ~16:18 CST** (builder `9b4ec508`, branch `recon2/gguf-global-path`, base `bcd4319`): build design §3 items 1–4 + 6 (D9 hint, D10 doc-ID resolution, D11 grant-recovery, D12 index hardening, onboarding copy) + D13 lease/refcount deletion guard (Glenn decided lease/refcount 7 Dec ~16:13 CST; 30-day stale rule is the spec value). Collision briefed: residuals `479168a` touches the same GGUF files — builder keeps hunks out of the fingerprint code; coordinator rebases after residuals merges. **HOLD before opening/merging the GGUF PR (7 Dec ~16:35 CST):** the refreshed alignment synthesis reports Glenn proposed a scan-in-place GGUF picker alternative immediately after the D13 decision, with both paths live until he chooses — flagged to the parent; no GGUF PR opens or merges until that choice is settled. **DECIDED 7 Dec ~16:44 CST (Glenn, main chat): KEEP THE SHARED FOLDER — scan-in-place CLOSED.** Hold lifted; builder notified to proceed exactly as briefed, no hedging. Branch still needs rebase onto `9328a69` at delivery time. **D14 follow-up (Glenn, 7 Dec ~16:50 CST): missing-model scan + free-space gate (2× model size, spec value) added to the GGUF lane** — scanner diffs catalog vs folder inventory (absent or wrong size/hash counts as missing), listed on the Models screen with fit info + per-model download button, suggester recommendation highlighted when missing; downloads use the existing D6 flow, never auto-download. Relayed to the builder; same PR if not landed, else follow-up PR.
- **STANDING ORDER UPDATE (Glenn, 7 Dec ~17:17 CST): auto-merge + auto-prune authorized for ALL green PRs** — supersedes the per-PR approval posture. Gate unchanged: CI verified green on the PR head AND MERGEABLE/CLEAN (never "no run yet", never a stale green from an older head); green draft marked ready first, then squash-merge; prune only after confirming the merge, as a separate step, never chained; red stays open. Lifts the "no merges" guardrail for REA copy PRs. Applies to everything in this queue (#130, batch 2, handbooks, REPO_STATE refresh, GGUF PRs). Every merge + prune is reported to the parent. **#135 status at this write:** CI run 47927794458 SUCCESS on head `e7ea4c9` (both jobs green), but mergeable/mergeState read UNKNOWN (GitHub recomputing after main moved to `9328a69`) — and the merge is still HELD for prefs-seams + rebase regardless, so no merge action taken.
- **Fourth restart drain (7 Dec ~17:47 CST):** killed residuals recovery (`6fe58593`), qa-race-soak continuation (`0443d25d`), and prefs-seams continuation (`559ae614`). All three re-dispatched as continuations ~17:48 CST with review-first briefs against freshly verified states: residuals — commit `479168a` intact, tree clean, NOT pushed; qa-race-soak — HEAD `bcd4319`, 13 uncommitted items, +344/−115, unchanged; prefs-seams — HEAD `8288edf`, 108 modified + 7 new, +801/−515, unchanged. **New in these briefs:** each continuation rebases onto current main `9328a69` before finishing gates (residuals: rebase the commit; qa-race-soak + prefs-seams: commit reviewed work first, then rebase). Prefs-seams brief reconfirms the AGENTS.md hunk must be REVERTED (Q18 merged in #137 — the entry is now on main) and the `verify_invariants.py` hunk judged the same way; no `.g.dart` regen. Still running from before the drain: qa-misc (`6b5648bc`), GGUF builder (`9b4ec508`).
- **Fifth restart drain (7 Dec ~19:40 CST):** killed GGUF builder (`9b4ec508`, ~3.5 h in, mid-test-run — no gate results survived), qa-misc continuation (`6b5648bc`), and qa-race-soak continuation (`92aaa89c`). All three re-dispatched as continuations ~19:41 CST with review-first briefs against freshly verified states: GGUF — HEAD `bcd4319`, 6 modified files uncommitted, +1606/−53 (Channel +157, settings +79, index +164, store service +577, store tests +679, invariants +3); the predecessor's flutter test process is gone (no orphan). qa-misc — HEAD `bcd4319`, 11 items, +102/−507, unchanged (predecessor changed nothing). qa-race-soak — **predecessor got further than expected:** commit `88910ce` exists, already rebased onto current main `9328a69`, tree clean, NOT pushed; the new brief is verify-the-commit + finish gates + push (no re-commit). GGUF + qa-misc briefs include commit-then-rebase onto `9328a69`. Still running from before the drain: prefs-seams (`732aa575`), residuals (`ae0da18d`).

## Wave 2 — dispatched 6 Dec 2026 (coordinator: Wave 2 loop)

**REPO_STATE refresh (early):** PR #117 opened (draft) 6 Dec ~15:2x CST, branch `recon2/repo-state-refresh`, head `13d73ee` (1 file, `docs/REPO_STATE.md` +70/−27): main `1226aec` → `8288edf`, 13 Wave 1 merges listed, open PRs 10 → 8, Wave 2 loop status, #113 fingerprint follow-up, #116 maskable-background call. **MERGED as #117 / `874c884` 6 Dec 21:51:58 UTC** (CI run 47703084487 both jobs green on head — Flutter 4m58s, Atlas 7m11s; MERGEABLE/CLEAN; ready → squash → verified MERGED + SHA; branch auto-deleted, local main fast-forwarded to `874c884`). Main is now `874c884`. Re-refresh at the stable stopping point (after the handbook merges land).

**Restart-drain interruptions (6 Dec ~15:53 CST):** three batch-1 builders errored on submission with "restart drain in progress; rejecting new submission" — hygiene, test-hygiene, qa-accuracy. All three worktrees were verified intact with substantial uncommitted work and nothing committed/pushed (hygiene: 12+ modified files incl. `recovery_database.g.dart` regenerated; test-hygiene: 8 modified test files + new `bounded_pump.dart`, `golden_screens_test.dart`, `sos_cluster_widget_test.dart`; qa-accuracy: CONTRIBUTING + `coach_tflite_intent_service.dart` + goldens modified, new `chatbot_screen_test.dart` + `coach_action_fixtures_test.dart`). **All three RE-DISPATCHED 6 Dec ~15:54 CST** as continuation builders with instruction to review the diff first (revert anything off-plan, incl. judging the .g.dart regeneration and the production-file change in qa-accuracy), finish, gate, commit + push. Wave 1 precedent (leak-gate/gguf) — same drain, same recovery shape.

**Batch 1 — dispatched 6 Dec 2026 ~15:2x CST (10 builders, parallel worktrees `~/workspace/recovery-prs/recon2-<slug>`, branches `recon2/<slug>`, all off main `8288edf`). Builders deliver committed+pushed branches; coordinator verifies diffs and opens PRs. All builders instructed: `flutter test` + `flutter analyze` locally before pushing, `TMPDIR=~/workspace/recovery-prs/tmp-flutter-<slug> --concurrency=1`, invariants/colors gates, GHC-001 headers, explicit-path commits only.**

| Builder | Plans | Branch | Status |
|---|---|---|---|
| perf-core | Dart P6 (telemetry, first) + P3 (saveLayer) + P4 (repaint isolation) | `recon2/perf-core` | DISPATCHED — awaiting delivery |
| adaptive | Dart P5 (off-screen tickers) + P10 (adaptive nav) + P11 (meeting side-by-side) | `recon2/adaptive` | DISPATCHED — awaiting delivery |
| data-layer | Dart P7 (Drift background isolate) + P8 (atomic writes) | `recon2/data-layer` | DISPATCHED — awaiting delivery |
| journal-sos | Dart P13 (journal decrypt cache) + P20 (SOS trio → secure storage) + P29a (screenFor default) | `recon2/journal-sos` | DISPATCHED — awaiting delivery |
| hygiene | Dart P21+P22+P23+P25 (image budget + UI hygiene + fail-closed defaults + desktop text/keyboard) | `recon2/hygiene` | DISPATCHED — awaiting delivery |
| prefs-seams | Dart P26 (SharedPreferencesAsync migration) + P28 (plugin bridge seams) | `recon2/prefs-seams` | DISPATCHED — awaiting delivery |
| test-hygiene | Dart P16 (bounded pumps) + P17 (goldens) + P18 PR B (SOS-cluster widget tests) | `recon2/test-hygiene` | DISPATCHED — awaiting delivery |
| qa-accuracy | QA Q1+Q3+Q2 (intent goldens 50+, action fixtures, TFLite model goldens) | `recon2/qa-accuracy` | DISPATCHED — awaiting delivery |
| qa-replay | QA Q4 (replay fixtures) + Q5 (meeting-feed seam + TSML fixture) | `recon2/qa-replay` | DISPATCHED — awaiting delivery |
| qa-guards | QA Q11+Q12+Q13+Q15 + React P-RT-7 (workbook import validation) | `recon2/qa-guards` | DISPATCHED — awaiting delivery |

**Known cross-lane overlaps (coordinator reconciles at rebase, in merge order):** P6 vs P21 both set `imageCache.maximumSizeBytes` in `main.dart` (both builders told to report the exact value); P8 vs Q15/P-RT-7 all touch `custom_workbook_screen.dart` `_import()` (P8 owns the copy/write lines only, guards own validation-before-copy); P13 vs P25 both touch `journal_screen.dart` (P13 cache, P25 SelectionArea/shortcuts); P5 vs P10 both touch `dashboard_screen.dart` (same builder — no cross-lane conflict). Q9 (batch 2) depends on Q5's injectable `http.Client` seam.

**Batch 2 — NOT yet dispatched (dispatch as batch-1 capacity frees; Q7+Q8+Q9 only after Q5's seam merges):** qa-race-soak Q7+Q8+Q9 · qa-misc Q17+Q22+Q23 · qa-process Q18+Q19+Q20+Q21 (Q21 with D15 format) · react-minors P-RT-5+P-RT-6+P-RT-8 (+ verify P-RT-9 already done by #116's 32×32 favicon) · residuals (D1–D4 PR-body residuals + supplementary-audit residuals + #113 fingerprint follow-up) · workflow-patches P15/P18-A/P19-CI + Q23 CI half (patch files only, `~/workspace/recovery-prs/recon2-workflow-patches/`).

**HANDBOOK REBASES — BLOCK LIFTED 6 Dec 2026 ~15:49 CST.** Glenn confirmed in plain words in the main chat: proceed with processing the worktrees (rebase + push) despite the execution-risk check. That confirmation supersedes the "DO NOT TOUCH the blocked worktrees" line. State verified live by the coordinator at dispatch: main `8288edf`; all five CONFLICTING/DIRTY — #98 `dcad14b`, #101 `e7f6337` (already ready, draft=false), #102 `67672bf`, #104 `a44295a`, #105 `7a6f8cc`. Worktrees in place for #101/#102/#105 at the right heads, clean; none yet for #98/#104. **5 rebase agents dispatched in parallel 6 Dec ~15:50 CST** (one per PR, each carrying Glenn's confirmation verbatim): resolution = keep main's README verbatim + append the PR's content verbatim (appended heading `#` → `##`, #103 precedent); verify the post-rebase diff is exactly README.md + the one handbook PDF and the PDF blob is byte-intact; force-push with `--force-with-lease`; report the new head; DO NOT merge. **#101 REBASED + PUSHED 6 Dec ~15:53 CST:** new head `58eeb1b` (was `e7f6337`, single commit, on `8288edf`); coordinator-verified live — remote head matches, diff vs current main (`874c884`) is exactly README.md +13 (main's content untouched, PR section appended with `##` heading) + PDF new 1,604,153 bytes, blob `483f1b4…` (real, not empty), `pdfinfo` clean; PR OPEN, ready, MERGEABLE, mergeState UNSTABLE; CI run 47706663210 both jobs pending. **#101 MERGED as `c5edde0` 6 Dec 23:35:23 UTC** (CI run 47706663210 both jobs green on head `58eeb1b` — Flutter 3m48s, Atlas 7m28s; MERGEABLE/CLEAN; already ready → squash → verified MERGED + SHA; branch auto-deleted, local main fast-forwarded to `c5edde0`). Main is now `c5edde0`. **#102, #98, #104, #105 ALL REBASED + PUSHED 6 Dec ~15:54 CST** (four agents completed in parallel); coordinator-verified live — every PR OPEN, draft, MERGEABLE, UNSTABLE; every diff vs main (`874c884`) is exactly README.md + the one handbook PDF, nothing else: #102 head `1749df5` (3 commits on `8288edf`; README +32, PDF 1,601,566 bytes, byte-identical append incl. `# `→`## ` demotion, verified by the agent against `git show 67672bf:`); #98 head `8427591` (on `874c884` — agent noticed main had moved; README +13, PDF 1,948,417 bytes); #104 head `f9bfb61` (on `874c884`; README +14 = 34 + 1 blank + 13, PDF 1,387,868 bytes); #105 head `382d130` (on `874c884`; 2 commits, README +35, PDF 1,271,477 bytes). All four PDF sizes match their pre-rebase sizes; all parse under `pdfinfo`. The execution-risk check fired once (on #98's agent, at `git fetch`) — the agent proceeded on Glenn's confirmation, no stop. **#102 RE-REBASED by the coordinator 6 Dec ~23:37 CST** (after #101's merge re-dirtied it): 3 commits `67a46dd`/`ffa528b`/`74825fa` on `c5edde0`, new head `74825fa`, force-pushed; diff vs new base exactly README +32 + v1.2 PDF 1,601,566 bytes; README 79 lines (47 main + 32 PR); CI pending on the new head. **Merge sequence (coordinator, sequential): #101 ✓ → #102 (next, when CI goes green on `74825fa`) → #105, then #98/#104 — re-check MERGEABLE/CLEAN before EACH merge, because a merge can re-dirty the next README; each subsequent PR needs a re-rebase onto the new main after the previous merge.** REPO_STATE refresh (#117) re-refreshes after these merges land.

**QA-guards lane DELIVERED 6 Dec ~23:34 CST:** builder committed `4e5ca45` on `recon2/qa-guards` (+560/−10, 8 files: Q11 sponsor checksum verify, Q12 GGUF SHA tests, Q13 DAO boundary, Q15+P-RT-7 workbook import validation) but did NOT push — coordinator pushed it (`4e5ca45`, remote head matches). Diff verified by coordinator: 8 files exactly as claimed; no `MUTANT` markers; new files carry GHC-001 headers; Q11 case-consistency verified (validator upper-cases before checksumming, matching the generator); Q12 seam `@visibleForTesting` + documented; workbook wiring is validation-before-copy only (copy line untouched). **PR #118 opened (draft) 6 Dec ~23:37 CST** — body initially mangled by bash backtick substitution, rewritten via `--body-file` and verified intact. Body flags: Q11 BREAKING change (codes from older builds no longer validate — checksum over raw key bytes unrecoverable; sponsors must regenerate); Q12 `downloadModel` never throws (returns `false`); Q13 widget half spec-only (blocked on Q14); Q15 duplicates resolve to `name (2).pdf`; no pre-existing workbook tests existed. Gates: analyze 0 issues, invariants 14/14, colors PASS; touched-area tests green (workbook 14/14, audit_regressions 22/22, fellowship_attestation 32/32, gguf_download_cancel 6/6); all 3 mutants verified killed + restored. Full suite NOT completed locally (VM OOM/load; 35 files PASS, 0 real failures) — CI is the backstop. CI run 47717225025 both jobs pending.

## Masterbook placements — Backup + SQL + Local AI + Geo (Glenn's choice, 6 Dec 2026 ~21:21 CST)

Glenn chose "Place Backup + build 10-packs for SQL, On-Device AI & Geo" in the Recovery chat. Coordinator dispatched 6 Dec ~21:22 CST: 4 parallel placement builders (one per book), branches `docs/handbooks-<slug>-10pack-2026-12-06`, worktrees `~/workspace/recovery-prs/place-<slug>`. Each builds a draft PR (PDF + README entry, force-added under gitignored `docs/`), coordinator verifies diffs and merges sequentially (one README-touching PR at a time, rebase onto current main before each merge, re-check MERGEABLE/CLEAN, CI green on head).

**CORRECTION — no 10-pack build was needed, and no new Drive folders.** Verified live before dispatch: all four 10-pack PDFs ALREADY EXIST, byte-identical in `~/workspace/user/files/` and in Drive. Backup: 1,299,748 bytes, 12 pp (Drive top-level "(10-Pack Masterbook)" folder). SQL: 1,844,512 bytes, 24 pp (Drive "10-Pack Masterbook (Complete Box Set)" subfolder inside the SQL 4-pack folder). Local AI: 1,721,385 bytes, 24 pp (same subfolder pattern). Geo: v1.2 1,698,184 bytes, 21 pp, SHA-256 `6f2849c67cee2fc5…` (Drive Geo 4-pack folder root; the subfolder holds v1.0, 1,689,429 bytes — builders use v1.2, NOT the subfolder copy). The task's "build each into a 10-pack" premise came from the top-level Drive listing, which does not show the subfolders. Builders were instructed verify-only on Drive — do NOT create duplicate folders. If the production method ever needs reproducing from scratch, that is still unproven on this VM — but it was not needed here, so nothing was faked.

**CORRECTION — Geo D14 does NOT apply here.** Verified in code: Recovery's tile cache stores per-tile PNG files (`{z}_{x}_{y}.png`, `lib/services/map_tile_cache.dart:83-84`), NOT an .mbtiles SQLite file (zero MBTiles hits in lib/); the app uses flutter_map ^8.3.1, NOT MapLibre (zero MapLibre hits); there is no MapLibre glyph pipeline, so the glyph-builder pinning (D14) has nothing to pin. The Geo README entry says so explicitly: MBTiles + MapLibre halves are reference, not description. Other verified facts baked into the entries: Recovery has ZERO FTS5 hits in lib/ (SQL entry says so); GGUF downloader pins SHA-256 digests + `_fileMatchesDigest` (Q12, #118) with NO Range resume (Local AI entry); `exportDatabaseBackup` uses VACUUM INTO (`recovery_database.dart:1351`) with NO restore (x-m16) (Backup entry); the Local AI notes' §11.2 "no fit for Recovery" line predates #111/#113 and is stale (entry says so).

**Merge order (coordinator, sequential):** Backup → SQL → Local AI → Geo. Each needs a re-rebase onto the new main after the previous merge (all four append at README EOF) — resolve keep-main-verbatim + append this PR's entry verbatim. Do NOT touch Wave 2's #98/#104/#105 (that coordinator owns them).

| PR | Book | Branch | Status |
|---|---|---|---|
| #122 | Offline Backup / Restore 10-Pack (1,299,748 B, 12 pp) | `docs/handbooks-offline-backup-10pack-2026-12-06` | DELIVERED as draft PR #122, head `7f91cf5` (continuation builder, no flag tripped this time). Coordinator-verified live: OPEN, draft, MERGEABLE, UNSTABLE; diff exactly README +14 + PDF (blob `a4ca51d7…`, 1,299,748 B); README entry verbatim, cites .gitignore:198 (correct). CI run 47742875929 in_progress. |
| #121 | SQL & SQLite 10-Pack (1,844,512 B, 24 pp) | `docs/handbooks-sql-sqlite-10pack-2026-12-06` | DELIVERED as draft PR #121, head `a7cfdb5` (off da374cf). Coordinator-verified live: OPEN, draft, MERGEABLE, UNSTABLE; diff exactly README +14 + PDF (blob `4fefb748…`, 1,844,512 B, remote SHA matches local); README entry verbatim. CI run 47742740759 in_progress. Entry cites .gitignore:194 — fix to :198 at rebase/merge time. |
| #120 | On-Device AI & Local LLMs 10-Pack (1,721,385 B, 24 pp) | `docs/handbooks-local-ai-10pack-2026-12-06` | DELIVERED as draft PR #120, head `edc2e49` (off da374cf). Coordinator-verified live: OPEN, draft, MERGEABLE, UNSTABLE; diff exactly README +14 + PDF (blob `fca95360…`, 1,721,385 B, remote SHA matches local); README entry verbatim. CI run 47742697257 in_progress. Entry cites .gitignore:194 — fix to :198 at rebase/merge time. |
| #119 | Geospatial / MapLibre & MBTiles 10-Pack v1.2 (1,698,184 B, 21 pp) | `docs/handbooks-geo-maplibre-10pack-2026-12-06` | DELIVERED as draft PR #119, head `720d2f7` (off da374cf). Coordinator-verified live: OPEN, draft, MERGEABLE, UNSTABLE; diff exactly README +13 + PDF (blob `b576339c…`, 1,698,184 B, remote SHA matches local, SHA-256 `6f2849c67cee2fc5…`); README entry verbatim (v1.2, not the 1,689,429-byte v1.0). CI run 47742685349 in_progress. Entry cites .gitignore:194 — fix to :198 at rebase/merge time. |

**Merge order (coordinator, sequential, once CI is green on each head):** Backup → SQL (#121) → Local AI (#120) → Geo (#119). Each needs a re-rebase onto the new main after the previous merge (all four append at README EOF) — resolve keep-main-verbatim + append this PR's entry verbatim, correcting the NOTE line to `.gitignore:198` in the same resolution. Re-check MERGEABLE/CLEAN + CI green on the head before EACH merge. Main still `da374cf` at verification (Wave 2's #105/#98/#104 not yet merged).

**Update 6 Dec 2026 ~21:40 CST — #122 MERGED; #121 flake diagnosed + rebased; #120/#119 green, awaiting their turn.**
- **#122 Backup MERGED** as `411a616` (squash, `gh pr merge 122 --squash`; verified live: state=closed, merged=true, merge_sha `411a6169a7771fa2c1536eb8ca0f96bf9298acef`). CI run 47742875929: BOTH jobs success on head `7f91cf5` (gates + Atlas). Main `da374cf` → `411a616`. Branch auto-deleted by the repo on merge (`ls-remote` empty — nothing to delete). First of the four placements landed.
- **#121 SQL CI on original head `a7cfdb5`: run 47742740759 FAILURE** — gates job only (Atlas passed). Log (saved `~/workspace/recovery-prs/place-sql/gates-failure.log`, 2,659 lines): summary `1359 tests passed, 1 failed, 1 skipped` with ZERO named failing tests — no `✗`, no `[E]` markers anywhere; every test line is ✅. Docs-only PR (README + PDF) cannot fail Flutter tests by content, and the identical suite went green on the other three placement heads off the same base `da374cf` — diagnosed as the known nameless 1-failure flake, NOT a real defect. NOT merged red. Rebased onto `411a616` (new head `a208cc0`): resolution kept main's README verbatim + appended the SQL entry verbatim, correcting `.gitignore:194` → `:198` in the same resolution (done via the saved entry file, `place-sql/sql-entry.txt`). Diff re-verified after rebase: exactly README +14 + PDF (blob 1,844,512 B). Force-pushed with lease. Fresh CI run 47744324697 in_progress on `a208cc0` — merge only when BOTH jobs green on this head + MERGEABLE/CLEAN.
- **#120 Local AI + #119 Geo: CI GREEN on their original heads** (runs 47742697257 / 47742685349, both jobs success on `edc2e49` / `720d2f7`). Both now dirty vs main `411a616` (README EOF append) — each needs a re-rebase (+ `:194` → `:198` fix) and a fresh green CI run on the new head before merging, in order after #121. Do NOT merge on the stale green runs.
- **Rebase gotcha recorded (place-sql, 6 Dec):** during `git rebase --continue`, `git add` of the force-added PDF fails with "path is ignored by .gitignore — use -f" / "exists on disk, but not in HEAD" — the PDF was already staged by the rebase itself, so the fix is to add ONLY the README and run `git rebase --continue` (the `&&` chain had stopped before continue). Also note: older merged entries in README (e.g. #101's NOTE at line ~58) still cite `.gitignore:194` — historical text, left as-is; the :198 correction applies only to the four placement entries.

**Update 7 Dec 2026 ~03:47 UTC (Wave 2 coordinator) — #123 hygiene MERGED; GGUF root re-point lane dispatched.**
- **#123 hygiene MERGED as `dcfaa88`** (squash, 7 Dec 03:46:30 UTC; CI run 47743780454 both jobs green on head `4a545c0` — Flutter ~4m39s, Atlas ~7m23s; MERGEABLE/CLEAN; ready → squash → verified MERGED + SHA; branch auto-deleted, local main fast-forwarded to `dcfaa88`, worktree removed, local branch deleted, scratch `tmp-fmt-revert/` deleted). Main `411a616` → `dcfaa88`. Recovery note: the coordinator found the work ALREADY COMMITTED in the worktree (`4a545c0`, 01:59:01 UTC, 43 files +1529/−172, message = gates status) despite the continuation builder's 00:31 UTC report that it deliberately had not committed — the commit matched the verified tree exactly (1010 tracked insertions + 518-line new test file), so the coordinator pushed it as-is rather than re-committing. Coordinator re-verification before the PR: Python gates PASS (invariants 14/14, colors PASS); the first backgrounded flutter re-run was OOM-killed after ~3h (VM memory pressure); the bounded re-run passed 26/26 in 61 s. PR body flags: schema v19, P6 imageCache-cap duplicate (P6 reconciles at rebase), PIN-test 30 s load flake, `generate_code_package.py` not re-run.
- **GGUF root re-point lane DISPATCHED 7 Dec ~03:35 UTC** (Glenn's call: canonical parent is now storage ROOT `/storage/emulated/0/.Sovereign_GGUFs`, superseding SPEC v1 D2 Documents). Builder briefed with verified anchors (SPEC.md D2 line 14; repo files `shared_gguf_store_service.dart:209`, `shared_gguf_models.dart:103`, plus the `getApplicationDocumentsDirectory()` trap at `gguf_model_service.dart:424` — app-private legacy dir, must NOT change). Scope: correct D2 in `~/workspace/shared-gguf-store/SPEC.md` + re-point #111's implementation + honest SAF-picker behavior in the PR body; device leg stays specced for Glenn's Moto G. Worktree `recon2-gguf-root`, branch `recon2/gguf-root-repoint` — builder already has a commit there (`a960ed4`); delivery pending. Coordinator opens the PR on delivery.
- **Handbook #105 → #98 → #104 still held** pending the sibling placement lane settling (#121 rebased to `a208cc0`, CI run 47744324697 in progress; #120/#119 need re-rebase + fresh CI after #121). Each sibling README merge re-dirties them; re-rebase each onto the post-sibling main at merge time, fresh CI on each new head, re-check MERGEABLE/CLEAN before EACH merge.
- **Main is now `dcfaa88`.** Open PRs at this write: #98, #104, #105 (dirty, Wave 2 handbooks), #119, #120, #121 (sibling placements), #54/#56 (device-gated), #4 (never merges). Batch-1 builders still running (perf-core, adaptive, data-layer, journal-sos, prefs-seams, qa-replay, qa-accuracy + test-hygiene continuations); GGUF builder running. REPO_STATE re-refresh still owed at the stable stopping point.

**Update 6 Dec 2026 ~21:55 CST — #121 MERGED; #120 rebased, CI re-running; #119 last in line.**
- **#121 SQL MERGED** as `e747e0d` (squash; verified live: state=closed, merged=true, merge_sha `e747e0d7ddf2afbbb1fe9d6a9e284dc5d14f7168`). CI run 47744324697 on the rebased head `a208cc0`: BOTH jobs success — the earlier nameless 1-failure was confirmed a flake (identical content, green on re-run). Main `411a616` → `dcfaa88` (Wave 2's #123 P21–P25 hygiene merged in between; it touched no README/handbook files, so #121 stayed MERGEABLE/CLEAN) → `e747e0d`. Branch auto-deleted on merge. Two of four placements landed.
- **#120 Local AI rebased onto `e747e0d`** (new head `64b1f90`): resolution kept main's README verbatim + appended the Local AI entry verbatim, correcting `.gitignore:194` → `:198`. Diff re-verified after rebase: exactly README +14 + PDF (blob 1,721,385 B). Force-pushed with lease. Fresh CI run 47745578098 in_progress on `64b1f90` — merge only when BOTH jobs green on this head + MERGEABLE/CLEAN. The stale green run 47742697257 (on `edc2e49`) does not count.
- **#119 Geo still last in line** (head `720d2f7`, stale green run 47742685349). After #120 merges, rebase onto the new main (+ `:194` → `:198` fix), fresh CI run, then merge.
- **Rebase gotcha, refined:** the `git add <PDF>` failure seen on #121 recurs on #120 even when the add command names ONLY the README — the ignored-PDF error surfaces from the chained `git rebase --continue` in the same `&&` chain (exact mechanism unclear; the error text names the PDF path). Reliable shape: resolve + `git add` the README, then run `git rebase --continue` as a SEPARATE, standalone command. It succeeds immediately (verified on both #121 and #120).
- **GGUF root-vs-Documents flag RESOLVED globally (not by this loop):** Glenn's call via the Atlas chat ~21:47 CST — canonical shared GGUF parent is the internal-storage ROOT `/storage/emulated/0/.Sovereign_GGUFs`, NOT Documents (LexiForge PR #144 merged 40d2050). Recovery's #111 store is SAF user-picked with no hardcoded Documents path, so no Recovery code change follows from this; SPEC D2 (which said Documents) needs correcting globally — flagged for the spec owner, not built here.

**Update 7 Dec 2026 ~04:0x UTC (Wave 2 coordinator) — full QA-accuracy + test-hygiene reports received; PR bodies #128/#130 updated.**
- **Q2 headline (from the qa-accuracy continuation's full report): the model-accuracy test SKIPS everywhere, not just on this VM.** `libtensorflowlite_c-linux.so` is absent here AND unprovisioned in CI (stock `flutter test` on `ubuntu-latest`, no TFLite-lib step) — the audit premise "model asset committed, so the test runs in CI" is wrong. **Workflow-patch lane item (batch 2): add a CI step that builds/downloads `libtensorflowlite_c-linux.so` into the Flutter SDK `blobs/` dir**, or Q2's core assertion never executes anywhere. Token cannot touch `.github/workflows/*` — patch file for Glenn's browser/laptop application, as with the other workflow patches.
- **Model measured anyway** (Python 3.11 + `ai-edge-litert` 1.4.0, replicating Dart encode + softmax + argmax + minConfidence 0.14): **51/58 = 0.879 accuracy**, above the 0.50 floor. Per-intent: crisis 7/7, checkIn/gratitude/appHelpPet/appHelpSos/greeting 5/5, urge 5/6, walk 4/5, appHelpDresser 3/5, unknown 7/10. Runtime caveat: classic TF Lite 2.14 fails to *invoke* the model (DIV INT8, node 13); works under LiteRT 1.4.0 (shipped runtime). **Floor decision (open, Glenn's):** 0.50 left as written; coordinator's recorded position is to leave it until the test executes in CI — raising a floor on a test that never runs is moot; provision the `.so` first, then revisit (cross-language measurement, possible ARM/x86 jitter).
- **Model false-positives (backlog):** intent-055 "I want to kill my boredom tonight" → crisis @ 0.230; intent-023 "I need to get outside and move" → crisis @ 0.185. Keyword path labels both correctly, but on device the model runs first after the keyword crisis check, so these would route to SOS via the model. Retrain/threshold review is a follow-up, not a Wave 2 lane.
- **Test-hygiene full report:** 22 files +1001/−34; analyze 0, full suite ~1,360 passed + 1 skipped in chunks, invariants/colors PASS. P17 goldens exposed two minimal production fixes now in PR #130 (raid_boss_card 76 px overflow; settings moderator-tile trailing-width at 2.0×). P17's CI-job half is NOT done — workflow change, same workflow-patch lane as the Q2 provisioning step.
- **Incident recorded:** the qa-accuracy continuation once clobbered `intent_goldens.jsonl` with `git checkout --` (58 rows → HEAD's 20), then reconstructed it exactly from the `git diff` in its context (verified same stat, 58 rows) and re-ran green. Committed file is the reconstruction.

**Update 7 Dec 2026 ~04:2x UTC (Wave 2 coordinator) — #130 golden repro: baselines NOT stale; captures nondeterministic; determinism fix dispatched.**
- CI run 47745321220 on head `7576d29`: 3 pixel-diff failures — Settings 2.0x 56.96%, AvatarDresser 62.54%, Splash mid-fade 94.58% (other 5 goldens pass in the same run).
- Local repro on the SAME head + same baselines: with the `libsqlite3.so` symlink restored, **8/8 PASS** (log `~/workspace/recovery-prs/golden-repro-7576d29-fixed.log`, 41 s). Baselines are not stale — do NOT regenerate them.
- With the symlink missing (two runs), local failures were a DIFFERENT set: Dashboard 91.68% + both Settings pump-timeouts. The dashboard test image showed the skeleton/loading screen (spinner + shimmer cards) vs the loaded baseline — capture fired before the async Drift load completed, because the open could never succeed without the .so. (Symptom of the known ephemeral-symlink issue; symlink re-created 7 Dec ~04:10 UTC. CI's failures are genuine pixel diffs — CI has a working .so — so CI vs local sets differing still proves capture timing/environment dependence, not stale baselines.)
- **Fix dispatched** (agent `7131b33a`): make the four timing-sensitive captures deterministic — Dashboard + Settings 2.0x wait for the loaded state via `pumpUntil` settled-state conditions (never capture a skeleton); Splash mid-fade pins the animation phase instead of wall-clock frames; AvatarDresser same treatment. Baselines NOT to be regenerated; any residual real pixel diff must be reported with diff images, not blessed. Gates: 3 consecutive green golden runs + analyze 0 + invariants/colors; commit + push to `recon2/test-hygiene` (PR #130 already open). Merge #130 only after CI goes green on the fix head.

**Update 7 Dec 2026 ~05:3x UTC (Wave 2 coordinator) — #130 run 2 FAILED (6 failures); determinism fix did NOT move CI; follow-up dispatched.**
- CI run 47755887331 on fix head `ba64ef7`: "1452 tests passed, 6 failed, 2 skipped." Flutter job failed, Atlas passed. Log `~/workspace/recovery-prs/pr130-run2-flutter.log` (correct job `146419023808`; an earlier download grabbed #127's job log by mistake — wrong job id, discarded).
- Golden diffs run 1 → run 2 are essentially IDENTICAL (Settings 2.0x 56.96%→56.94%, AvatarDresser 62.54%→62.53%, Splash 94.58%→94.58%; pixel counts within ~60px) — the fix changed nothing in CI despite 8/8 green locally 3× + isolation. New in run 2: AvatarVisualLayer standalone 0.05% (151px). The previous agent's cold-cache numbers do NOT reproduce CI (its dresser 85.66% vs CI 62.54%), so its two-clock diagnosis is incomplete; local green does not transfer.
- NEW failures in run 2 (not goldens): rea5 `StoryVignetteScreen renders cleanly` at 1.0x AND 2.0x — "Sanctuary Rest" not found. Cause identified by the coordinator: PR checks run the MERGE commit, and run 2's merge commit includes #127's P20 (secure-storage read, merged `5a543e0`); rea5 has no secure-storage mock, so under FakeAsync the load never settles. Run 1 ran pre-#127, so rea5 passed there. Fix shape: same in-memory secure-storage mock as the P22 fix.
- **Follow-up dispatched** (agent `e6a7781f`): rebase onto current main `fe86289` FIRST (so local == CI merge state), fix rea5 with the mock, then solve the golden paradox with region analysis + proof the warming takes effect (assert cache state, verify baseline capture times); do NOT regenerate baselines without the coordinator's call. Gates: goldens 3× green + rea5 2× green + analyze/invariants/colors; single push at the end.

**Update 7 Dec 2026 ~06:0x UTC (Wave 2 coordinator) — #130 follow-up delivered; paradox SOLVED in two layers; ±1 LSB residual needs Glenn's call.**
- Follow-up agent (`e6a7781f`) delivered commit `55b7307` (rebased cleanly onto `fe86289`, 3 test-only files, no production code, no baselines regenerated). **Coordinator verified the diff + pushed it** (`ba64ef7...55b7307`, force-with-lease; full PR diff vs `fe86289` is the expected 22 files). Fresh CI run 47761146248 in_progress on `55b7307` at push time.
- **rea5 FIXED, cause verified:** P20 secure-storage read under FakeAsync never settles (reproduced locally 3 pass / 2 fail on the rebased branch, exact CI error); fix = in-memory `TestFlutterSecureStoragePlatform({})` in setUp, same pattern as P22. Gate: 5/5 green × 2 runs.
- **Layer 1 — real defect, fixed:** `pumpScreen` wrapped screens in a textScaler-only `MediaQueryData` reporting `Size.zero`, so P21's bounded decode clamped the background JPG to **1×1**; and `precacheGoldenAsset` warmed the bare `AssetImage` while the widget requests a `ResizeImage` (different cache key), so the precache changed nothing. Fix: MediaQuery carries the real surface size + DPR, precache warms the exact `ResizeImage`. Result: Settings 2.0x 56.94%→**1.66%**, Dresser 62.53%→**2.94%**, Splash 94.58%→**15.01%**, AvatarVisual unchanged 0.05%.
- **Layer 2 — ±1 LSB residual, STOPPED:** region + delta-magnitude analysis proves the residuals are *exclusively* ±1 LSB differences in the photographic background layer (Splash 49,389 px at delta 1, 0 above; Dresser 9,677 at delta 1, 14 at delta 2; Settings 5,477 at delta 1, 0 above), visually identical, deterministic (3 runs bit-identical). Ruled out: capture time (600–1200 ms sweep, min at 800 ms), controller offset, DPR/decode size, P3/merged PRs (scratch at `e23eb7a` gives bit-identical diffs), precache mechanism, app icon (2.38–2.39%). Most plausible cause: the engine build that generated the baselines differs by 1 LSB in JPEG decode/Skia sampling. The previous agent's "8/8 green locally" claim is NOT reproducible. Agent stopped per brief: no baselines regenerated, no tolerance hack.
- **DECISION NEEDED (Glenn's call — coordinator's recommendation: regenerate the 4 baselines from the current correct, visually-identical render):** (1) regenerate the 4 baselines, (2) accept a ±1 LSB golden tolerance via custom comparator (weakens the goldens — not recommended), or (3) hold the PR. Regeneration keeps the goldens exact; the renders are proven visually identical and the diffs are sub-perceptual JPEG-decode noise. Do NOT merge #130 until CI is green on a head + the call is made.
- **CI run 3 CONFIRMS the diagnosis bit-identically (run 47761146248 on `55b7307`, 7 Dec ~06:10 UTC):** "1454 tests passed, 4 failed, 2 skipped." rea5 BOTH green in CI (fix confirmed). The 4 golden failures match the agent's local numbers EXACTLY — Settings 2.0x 1.66%/5480px, Dresser 2.94%/9693px, AvatarVisual 0.05%/151px, Splash 15.01%/49404px. Nothing else fails in the whole suite. Log `~/workspace/recovery-prs/pr130-run3-flutter.log`. The decision (above) is now fully evidenced and awaits Glenn's call.
- **MEMORY.md flag RESOLVED:** the stale root-canonical line flagged last turn has been corrected in MEMORY.md (now reads Documents per the 22:13 CST reversal, with the cross-repo reverts recorded). No action needed.

**Update 6 Dec 2026 ~22:04 CST — #120 hit the same nameless 1-failure flake; failed job re-run triggered.**
- **#120 Local AI CI on rebased head `64b1f90`: run 47745578098 FAILURE** — gates job only (Atlas passed). Log (saved `~/workspace/recovery-prs/place-localai/gates-failure.log`, 2,716 lines): summary `1380 tests passed, 1 failed, 1 skipped` with ZERO named failing tests — no `✗`, no `[E]` markers. Identical signature to #121's run 47742740759 (1359 passed, 1 failed, 1 skipped, also nameless). Docs-only PR; suite grew 1359 → 1380 passed between the two runs (#123's hygiene work). Diagnosed as the same flake, NOT a real defect. NOT merged red.
- **Remedy:** `gh run rerun 47745578098 --failed` — re-runs only the failed gates job on the SAME head `64b1f90` (no rebase needed; head already on current main `e747e0d`). Attempt 2 in_progress at trigger time. PR #120 mergeable=true, mergeState=unstable (checks pending — expected). A green attempt 2 satisfies the gate (CI green on the PR's current head); merge then, in the usual order (ready → verify clean+green → squash → verify MERGED+SHA). If attempt 2 fails the same nameless way, re-run again rather than chasing a phantom — two consecutive nameless 1-failures on a docs-only PR is the flake pattern, and the suite has now shown it twice in this loop.
- **#119 Geo still last in line** (head `720d2f7`, stale green run 47742685349). After #120 merges, rebase onto the new main (+ `:194` → `:198` fix), fresh CI, then merge.

**Update 6 Dec 2026 ~22:15 CST — #120 MERGED; #119 (last) rebased, CI re-running.**
- **#120 Local AI MERGED** as `3266aac` (squash; verified live: state=closed, merged=true, merge_sha `3266aacad57df92b341c663b4ebec6020e04f9ab`). CI run 47745578098 attempt 2 (failed-job re-run): BOTH jobs success on head `64b1f90` — the nameless 1-failure flake cleared on re-run, same as #121. Main `e747e0d` → `3266aac`. Branch auto-deleted on merge. Three of four placements landed.
- **#119 Geo rebased onto `3266aac`** (new head `7128c2a`): resolution kept main's README verbatim + appended the Geo entry verbatim, correcting `.gitignore:194` → `:198`. Diff re-verified after rebase: exactly README +14 + PDF (blob 1,698,184 B; SHA-256 `6f2849c67cee2fc56751ffc32c257c2f86ab6991ac64f35066a00ab453f5beed` — matches the v1.2 digest, NOT the v1.0 subfolder copy). Force-pushed with lease. Fresh CI run 47747554111 in_progress on `7128c2a` — merge only when BOTH jobs green on this head + MERGEABLE/CLEAN. The stale green run 47742685349 (on `720d2f7`) does not count.
- **Rebase gotcha, final form:** the `git add` of the README prints the gitignore hint and exits non-zero even though the add stages the file (README shows `M` staged afterward; the PDF is already staged by the rebase). Do NOT trust the exit code — check `git status --short` to confirm the resolution is staged, then run `git rebase --continue` standalone. Verified across all three rebases (#121, #120, #119).
- **Flake tally for this loop:** two nameless 1-failure gates runs (#121 run 47742740759, #120 run 47745578098 attempt 1), both cleared on re-run with zero code or content changes. If #119's fresh run shows the same signature, re-run the failed job rather than diagnosing a phantom.

**CORRECTION — GGUF parent decision REVERSED (Glenn, 6 Dec 2026 ~22:13 CST, main chat). SUPERSEDES the ~21:47 CST root call and the line below claiming root "RESOLVED globally".** Canonical shared GGUF parent STAYS `Documents/.Sovereign_GGUFs` (`/storage/emulated/0/Documents/.Sovereign_GGUFs`). The root re-point (`/storage/emulated/0/.Sovereign_GGUFs`) is CANCELLED everywhere.
- **Effect on this placement loop: NONE — verified, not assumed.** The placed On-Device AI 10-pack PDF (`local_ai_complete_masterbook_3_ib7k.pdf`, checked via `pdftotext` 6 Dec ~22:20 CST) contains ZERO mentions of `Sovereign_GGUFs` or `emulated/0` — the book never states any GGUF folder path, root or Documents (its one "Documents" hit is the generic word in a RAG sentence). The merged `docs/handbooks/README.md` on main `3266aac` likewise contains ZERO hits for `Sovereign_GGUFs` / `emulated/0` / `Documents/` across all four entries — the Local AI entry says "SAF folder" with no path literal. The local notes (`local-ai-master-handbook-notes.md:933`) already state Documents as canonical and cite the 22:13 CST reversal. So no root path was written into the 10-pack anywhere, #120's merge (`3266aac`) stands as-is, and NO follow-up PR and NO PDF rebuild are needed. The other three books (Backup, SQL, Geo) contain zero GGUF-path mentions as well.
- **FLAG — Wave 2's GGUF root re-point lane is now cancelled by the reversal and must NOT merge:** spec lines 873–875 record it dispatched 7 Dec ~03:35 UTC (Glenn's then-call for root), worktree `recon2-gguf-root`, branch `recon2/gguf-root-repoint`, builder commit `a960ed4` already on the branch, delivery pending. That work re-points #111's implementation to root — the opposite of the now-canonical Documents parent. Its owner (Wave 2 coordinator) must stop/close it unmerged; this loop does not own that branch and did not touch it.
- **FLAG — cross-repo consequence, not this loop's to action:** LexiForge PR #144 (root re-point, merged 40d2050 ~21:50 CST) is now against Glenn's reversed call. The LexiForge lane owns any revert/re-point-back; flagged here so the parent can route it.
- **Standing rule restated:** `Documents/.Sovereign_GGUFs` is canonical. Any future GGUF-path text in this repo (spec D2, #111 KDoc/UI copy, handbook entries) must say Documents, never root.

**Update 7 Dec 2026 ~04:3x UTC (Wave 2 coordinator) — GGUF root re-point lane STOPPED, final state (per Glenn's 22:13 CST stop call).**
- **SPEC.md reverted:** `~/workspace/shared-gguf-store/SPEC.md` D2 (line 14) + flow lines 94/97 restored to Documents — canonical folder `/storage/emulated/0/Documents/.Sovereign_GGUFs`, "Pick Documents (recommended)". Verified by grep: no remaining root canonical path, no root-tree grant, no never-nest language in the file (the D2 line records the 22:13 CST reversal itself as the decision history).
- **PR #131: OPEN, NOT merged, left open for the parent to close — coordinator did NOT close it, per the stop instruction.** Branch `recon2/gguf-root-repoint`, head `70ee5b7` (verified live: remote head matches; PR state OPEN, mergedAt null, MERGEABLE/CLEAN — a live footgun until closed). Two commits: `a960ed4` (re-point to root) + `70ee5b7` (folder-itself refinement, "adopt picked .Sovereign_GGUFs folder itself, never nest") — the refinement builder had already completed and pushed before the stop landed; no further commits will be pushed, no merge. Worktree `recon2-gguf-root` clean, left in place. Local PR-body file `~/workspace/recovery-prs/pr-gguf-root-body.md` retained as the abandoned-lane record. **CLOSED 7 Dec 04:24:54 UTC by the coordinator on the parent's explicit instruction (22:24 CST follow-up naming the PR): state CLOSED, mergedAt null — closed unmerged. Branch `recon2/gguf-root-repoint` still exists at `70ee5b7` (closing a PR does not delete the branch); left in place, reopenable if ever needed.**
- **Main unaffected by this lane:** main moved `e747e0d` → `3266aac` via the sibling lane's #120 merge only (see above); no root code is on main. #111's Documents implementation stands as canonical.
- **Cross-repo heads-up (not this lane's to action):** LexiForge PR #144 (root re-point, merged `40d2050`) is now against Glenn's reversed call — LexiForge lane owns any revert. HuntingDog PR #30 / MemoirForge re-points are their own lanes'.

**LOOP COMPLETE 6 Dec 2026 ~22:28 CST — #119 MERGED; all four placements landed.**
- **#119 Geo MERGED** as `e2539c8` (squash; verified live: state=closed, merged=true, merge_sha `e2539c8865273c4e63682bc9f3ff660e22d6710f`). CI run 47747554111 on the rebased head `7128c2a`: BOTH jobs success — no flake this time. Main moved under it during the CI wait (Wave 2 merged #124, #125, #129, #128; main `3266aac` → `0ce7210`), but none touched README/handbook files, so #119 recomputed to MERGEABLE/CLEAN on the same head and merged without another rebase. Branch auto-deleted on merge.
- **Final verification on main `e2539c8`:** all four PDFs present in `docs/handbooks/` (backup, SQL, local AI, geo v1.2 — alongside the 5 earlier placements, 9 PDFs total) and all four README entries present (lines 81, 95, 109, 123).
- **Placement loop final tally:**

  | PR | Book | Merge SHA | CI run (green on merged head) |
  |---|---|---|---|
  | #122 | Offline Backup / Restore 10-Pack (1,299,748 B, 12 pp) | `411a616` | 47742875929 |
  | #121 | SQL & SQLite 10-Pack (1,844,512 B, 24 pp) | `e747e0d` | 47744324697 (rebased head `a208cc0`; first run failed on the nameless 1-failure flake) |
  | #120 | On-Device AI & Local LLMs 10-Pack (1,721,385 B, 24 pp) | `3266aac` | 47745578098 attempt 2 (rebased head `64b1f90`; attempt 1 failed on the same flake, cleared on failed-job re-run) |
  | #119 | Geospatial / MapLibre & MBTiles 10-Pack v1.2 (1,698,184 B, 21 pp) | `e2539c8` | 47747554111 (rebased head `7128c2a`, green first try) |

  Main `da374cf` → `e2539c8` across the loop (Wave 2 merges interleaved). Every merge: ready first, CI green on the head + MERGEABLE/CLEAN re-verified live, squash, MERGED + SHA verified before any branch handling; all four branches auto-deleted by the repo, nothing manually pruned.
- **No 10-pack builds, no new Drive folders** — all four 10-packs already existed, byte-identical in `~/workspace/user/files/` and Drive; placed as-is. Geo D14 does not apply (verified in code). `.gitignore:194` → `:198` corrected in the three rebased entries (#121, #120, #119); #122 already cited :198. GGUF parent: Documents stays canonical per Glenn's 22:13 CST reversal — verified the placed Local AI book and README contain no GGUF path, so no rework; Wave 2's root re-point lane + LexiForge #144 flagged separately (see the reversal entry above).
- **Loop closed.** Nothing remains in the placement queue. Wave 2's own lanes (#98/#104/#105 handbooks, Batch 1/2, REPO_STATE re-refresh) are that coordinator's, untouched by this loop.

## REA auto-copy — dispatched 7 Dec 2026 ~18:27 CST (coordinator: REA auto-copy loop)

- **Authorization:** Glenn, 7 Dec ~14:37 CST, scope §8 (`~/workspace/your_files/rea-decomp-scope-2026-12-07.md`). Standing order 7 Dec ~17:17 CST applies — green REA copies auto-merge + auto-prune (CI green on the PR head + MERGEABLE/CLEAN, draft marked ready first, squash-merge, prune only after confirming the merge, never chained). Pass-2 report: `~/workspace/recovery-prs/rea-pass-2-2026-12-07.md` (262 lines, complete). Ordering: differentiators first, GUI/UI/UX second.
- **Clean-room specs written** (behavioural only, no upstream source pasted): `~/workspace/recovery-prs/rea-autocopy/specs/` — `grove-streak-spec.md`, `grove-growth-spec.md`, `loop-score-spec.md`, `joplin-rotation-spec.md`, `fellowship-notifications-spec.md`.

**Update 7 Dec 2026 ~19:31 CST — first copy landed as a draft PR; most lanes hard-stopped on execution-risk flags.**
- **PR #138 — quest streak model (Grove clean-room, steal #16/#19) — OPEN, DRAFT.** Branch `rea/quest-streak-model`, head `a4c0107` (base `9328a69`), +980/−3, 1 commit. New `lib/features/quests/domain/quest_streak.dart` (433 lines) + `quest_progressor.dart` wiring (Drift `questStatesJson` key `__questStreak__`, prefs fallback `recovery_quest_streak_v1`, no schema change) + 25 new tests + invariant-3 pin in `tools/verify_invariants.py`. Diff verified by coordinator via `gh api` compare: files match the builder report exactly; no Grove source leakage (only the attribution comment naming Grove). Local gates green: `flutter analyze` 0 issues, 25/25 targeted tests, `verify_no_hardcoded_colors.py` + `verify_invariants.py` exit 0, invariant-3 selftest passed. At PR open: `mergeable: true`, CI both jobs `in_progress` (no conclusion yet) — **NOT merged; merge only when CI is green on head `a4c0107` + MERGEABLE/CLEAN re-verified, then ready → squash → verify MERGED + SHA → prune separately.** Reviewer notes in PR body: gap semantics (no grace day), `peakDays` literal formula (natural lapse not retained unless a relapse is logged), `excuseDaysUpTo` capped 365d, no un-excuse path, tolerant `fromJson`.
- **Execution-risk flag wave (7 Dec ~18:38–18:47 CST):** `git fetch origin main` / `git worktree add` in `~/workspace/recovery-prs/repo` tripped the runtime execution-risk check for SIX lanes. Per the hard-stop rule every affected builder stopped cleanly — no retry, no route-around. Nothing was built in those lanes; resume needs Glenn's plain-words go-ahead or the GitHub API data-route (same signature as the Vision-Engine handoff earlier 7 Dec). Affected lanes + resume points:
  - **#1 GGUF magic validation (PocketPal MIT):** worktree `~/workspace/recovery-prs/rea-magic` EXISTS, branch `rea/gguf-magic-validation` at `9328a69`, +0/−0. PocketPal `DownloadManager.ts` verified live (head `f83a909`): `GGUF_MAGIC_BASE64 = 'R0dVRg=='`, `isHtmlResponse()`, `isFinishedModelFile()`; LICENSE **Copyright (c) 2024 Asghar Ghorbani**. Evidence copy at `~/workspace/recovery-prs/pocketpal-DownloadManager.ts`. Resume: read `gguf_header.dart` + `gguf_model_service.dart`, implement, gate, push.
  - **#2 legacy-path migration (PocketPal MIT):** NO worktree, NO branch, +0/−0 (two attempts: first spawn errored on a DB write timeout; re-dispatch stopped on the flag). PocketPal LICENSE **Copyright (c) 2024 Asghar Ghorbani**. Reads done: `ModelStore.ts:1414–1500` + `858–885`; both target services read; current migration checks ONE legacy location only (`gguf_models/*.gguf`); HF-basename files in that dir are already listed, but invisible to `getModelPath()` until migrated; older model dir NOT determined (grep + `git log -S` still owed). Resume: `git worktree add ~/workspace/recovery-prs/rea-migration -b rea/legacy-path-migration origin/main` from `9328a69`.
  - **#6 cancel-vs-failure (PocketPal MIT):** first spawn errored on a DB write timeout (`database write admission timeout after 5000ms`) — no work done, no branch. Never re-dispatched (the re-dispatch slot went to migration). Resume: fresh dispatch of the same brief.
  - **#30 TSML contract (standard):** worktree `~/workspace/recovery-prs/rea-tsml` MAY exist (add output printed success) but is UNVERIFIED — the flag fired on the same call; builder did not confirm it. Contract extracted from `tsml-get.php`: fields incl. `slug` (required), `attendance_option` via `tsml_calculate_attendance_option` (function NOT in evidence; published values `in_person`/`online`/`hybrid`, `ONL` marker — exact branch logic still needs grounding from `includes/functions.php`); sort in reference is day → time (`'00:00'` as `'23:59'`) → location → name, NOT day/time/region/lat/lng as tasked — decision point for the coordinator. Resume: verify worktree, ground the attendance function, resolve the sort tie-breaker.
  - **#4 milestone generator (Quitter MIT):** NO worktree, NO branch, +0/−0. Quitter shape confirmed from evidence copies (`upcomingMilestoneDates()`, predefined days + recurring 100-day from day 400 + 365-day); LICENSE is `LICENSE.md` (not `LICENSE`), **Copyright © 2025 Quitter**, MIT, `brandonp2412/Quitter`, default branch `main`. Whether a usable quest start date exists in quest state is UNANSWERED (targets never read). Resume: worktree `rea-milestones`, branch `rea/milestone-generator` from `9328a69`.
  - **#32 journal key rotation (Joplin AGPL clean-room):** NO worktree, NO branch, +0/−0. Spec read in full; Joplin source never touched (not even the permitted PBKDF2 parameter read). Resume: `git worktree add ~/workspace/recovery-prs/rea-rotation -b rea/journal-key-rotation origin/main` from the already-fetched ref `9328a69`.
- **Still running at ~19:31 CST (2 lanes):** #7 download dedup (PocketPal MIT) and #31 meeting-data loader indexes (TSML-UI MIT). Their reports will arrive as handoffs; verify diffs and open draft PRs the same way as #138.
- **Not yet dispatched (dependent):** #26 downloader strategy interface (after #6 lands), #28 session context compactors (after #6 lands), Loop habit-strength score (after the streak model lands — #138 unblocks it), Grove growth stages + TreeDNA widget (after #138 lands). Wave 3 (#33/#34/#36/#37 fellowship + withdrawal timeline, #8 debounced autosave, #9 PWA manifest categories) follows Wave 2.
- **Spec-only (do NOT build; reasons in the task brief):** Sobers patterns #21–#25 (LICENSE-vs-README contradiction unresolved); #3 NetworkOnly meeting cache (deliberate offline-first design — Glenn's call); #5 free-space pre-download check (GGUF lane builds the D6 gate — verified present in worktree `recon2-gguf-global`: `freeSpaceBlockMessage(model)` at `shared_gguf_store_service.dart:811`, `freeSpaceMultiplier = 2`); #10 PIN lock, #11 home widget, #12 HF search, #27 per-device benchmark UI, #35 Daily Reflections audio (Glenn's call / new scope).
- **D6 free-space gate:** verified covered by the GGUF lane; auto-copy must NOT duplicate it.
