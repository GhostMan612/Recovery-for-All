# Masterbook re-check — Recovery-for-All (8 Dec 2026)

**Re-check run:** 8 Dec 2026 ~09:58–10:00 CST (Codex Brain, report-only).
**Relayed to main chat:** 8 Dec ~10:01 CST.
**Verdict: NEEDS-UPDATE. NEED-NEW: none.**
**Drive:** unchanged — 64 sets + 1 zip, no new sets.
**Placed books on main:** 20 PDFs under `docs/handbooks/`.

## The 6 update items

1. **Local AI 4-pack errors** — in-book errors with no corrected Drive version.
   Fix is a rebuild on Drive, not an errata note.
2. **QA v1.2 contradicts D15** — rebuild as D15-conformant. D15 (Glenn, 6 Dec 2026):
   ONE JSON file per run at `docs/qa/runs/<date>_<sha>.json`;
   status `pass | fail | flaky | quarantined`.
3. **SQL README + AGENTS.md still say v18; the schema is v19** — the version
   references are stale; the code is ahead of the docs.
4. **No QA run attests current main** — the newest QA run records on main predate
   round 3; nothing attests the current head.
5. **OSS v1.2 C1/C3 in-book errors** — errata already in the README.
   C1: Pack 6 labels JUCE as GPLv3; JUCE 9 is AGPL-3.0-only (the AGPL network-use
   trigger DOES apply to JUCE) — do not cite GPLv3 for JUCE.
   C3: Pack 9's `scanners: "license"` + `severity: "HIGH,CRITICAL"` is wrong as
   printed — license findings carry no severity.
6. **Flutter Play Billing v1.1 C2/C3 in-book errors** — errata already in the README.
   C2: the Billing Library version floor is never stated in-book (and the v1.0
   notes' claim that `in_app_purchase_android` 0.5.5 wraps Billing 8.0.0 is
   withdrawn — 0.5.5 now wraps Billing 9.1.0, with the Billing 8 enforcement
   deadline moved to 31 Aug 2028). Verify the floor live before citing it.
   C3: Pack 8 still merges two apps' payloads into one pack (141 MB Whisper is
   Tagger's, 137 MB lexicon is LexiForge's) — do not copy verbatim.

## Evidence pointer

The live masterbook README copy for this re-check
(`~/workspace/masterbook-codex-brain/recovery-readme-2026-12-08.md`) is
byte-identical to `docs/handbooks/README.md` on main (blob `8d34f0da`) —
it is REFERENCED here, not duplicated into `docs/state/`.
The 6 items above are the re-check's findings; nothing here is invented.

## What this means for the laptop crew

- Top recommendations: Drive rebuilds for the Local AI 4-pack and for QA v1.2
  (D15-conformant). No new books are needed (NEED-NEW none).
- The SQL v18→v19 doc references and the missing current-main QA attestation
  are doc/test-record gaps, fixable from the laptop side.
