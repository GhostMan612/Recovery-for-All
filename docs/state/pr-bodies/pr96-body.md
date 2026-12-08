## Decision

Glenn's explicit decision: **WIRE** D3. This overrides the audit's delete recommendation and the reconciliation spec §1 Option A (both STALE). Nothing is deleted; no schema change (schema stays v18, `support_tickets` table untouched, no migration).

## What this wires

RP-05b support tickets were prod-dead (audit §D3): complete service + FSM + table + tests, no screen. Now a user can reach them end-to-end:

- **Inbox** — new `lib/screens/support_tickets_screen.dart`: lists tickets via `TicketService.list` (updatedAt desc) with status chips and reopen counts.
- **Detail sheet** — tap a ticket: decrypted note via `TicketService.decryptNote`, status, created date, reopen count, and **only** the legal next transitions, derived from `TicketFsm.canTransition` for the current status — the chain is never hardcoded in the UI. Reopen offered when done/canceled via `TicketService.reopen` (bumps reopenCount).
- **Create flow** — category picker + note (280-char cap, `TicketService.maxNoteLength`, visible live counter) → `TicketService.create`.
- **Entry** — a "Support tickets" row in Settings' "7th Tradition & Support" section, following the existing row/push pattern (same section as the 7th Tradition tile).
- **Local-only copy** — both the inbox header and the create sheet say tickets are stored only on this device and nothing is sent anywhere.

## Deliberately NOT changed (design constraints, not gaps)

- No remote write, status sync, or network call anywhere on this path. Tickets are LOCAL-ONLY under C5; `TicketService.assertNoRemoteWrites` still throws. A moderator claim + authorised path-bound channel must exist first.
- No schema bump, no table change.

## Choices to flag

- **Categories** (service takes a free String; existing tests use only `safety` and `meeting`): `safety`, `meeting`, `app` (App help), `fellowship`, `other`. Fixed list in the screen, not a domain enum — easy to extend.
- **Ticket ids**: `ticket_<millisecondsSinceEpoch>`, the repo convention for Drift row ids (cf. `coach_…`, `meeting_…`, `manual_…`). The audit's journal-`hashCode` collision note does not apply here — no hash is used.
- **Empty notes allowed** (service allows them; sheet shows "No note attached.").

## Tests

New `test/support_tickets_screen_test.dart` (2 widget tests, existing rp05 in-memory-DB + secure-storage key pattern):
1. Create flow through the UI → ticket appears in the list (FAQ), counter shows `N / 280`, stored note is encrypted.
2. Detail sheet advances faq → queued → inProgress → waitingForYou → unconfirmedDone → done using only the offered buttons, verifies no illegal jump is offered, reopens from done → queued with reopenCount 1.

Existing `test/rp05_ticket_fsm_test.dart` (4 tests) untouched.

## Verification

- Local (this VM): `python3 tools/verify_no_hardcoded_colors.py` PASS; `python3 tools/verify_invariants.py` PASS (14 invariants hold).
- No Flutter/Dart SDK on this VM — `flutter analyze` / `flutter test` are CI's job. **Do not merge on these local gates alone; wait for CI green on the head.**
- GHC-001 Genesis header on the new Dart files; explicit-path commit only; `context.mounted` after awaits; controllers disposed; colorScheme only, no hardcoded colors, no emoji.
- Device smoke (Moto G) still Glenn's step — not done here.
