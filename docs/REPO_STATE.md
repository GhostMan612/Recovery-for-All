# Recovery-for-All — repo state snapshot (6 Dec 2026, Wave 2)

Snapshot date: 6 Dec 2026. Generated from live GitHub state (`gh api` /
`gh pr list`) on 6 Dec 2026; local clone verified at the same SHA.

## Head

- **Main:** `8288edf88902aea2e526aa4c1e9a420b9c258c3f`
  ("fix(web): regenerate PWA icons + 32x32 favicon from app icon (H1, W7) (#116)")
- **Default branch:** `main`
- **Local clone:** `~/workspace/recovery-prs/repo`, clean tree at `8288edf`
- **Open issues:** 0

## Open PRs — 8

### Handbook 10-packs (docs-only, 5)

| PR | Branch | Title | State |
|----|--------|-------|-------|
| #105 | `docs/handbooks-flutter-play-billing-10pack-2026-12-05` | docs(handbooks): add Flutter Play Billing / RTDN / Integrity / PAD 10-Pack Masterbook (v1.1 Patched) | DRAFT |
| #104 | `docs/handbooks-play-billing-release-10pack-2026-12-04` | docs(handbooks): add Play Billing & Store Release 10-Pack Masterbook | DRAFT |
| #102 | `docs/handbooks-testing-qa-10pack-2026-12-04` | docs(handbooks): add Testing / QA 10-Pack Masterbook (v1.2 Patched) | DRAFT |
| #101 | `docs/handbooks-git-cicd-10pack-2026-12-04` | docs(handbooks): add Git / CI-CD 10-Pack Masterbook | OPEN (not draft) |
| #98 | `docs/handbooks-dart-flutter-10pack-2026-12-04` | docs(handbooks): add Dart / Flutter 10-Pack Masterbook | DRAFT |

### Code drafts (3)

| PR | Branch | Title | State |
|----|--------|-------|-------|
| #56 | `fix/manifest-permissions` | fix(manifest): declare CAMERA + POST_NOTIFICATIONS; request camera permission before QR scan | DRAFT — device-gated, stays open even if CI-green |
| #54 | `fix/sqlcipher-enforce-all-platforms` | fix(db): enforce SQLCipher on all platforms (M8) | DRAFT — device-gated, stays open even if CI-green |
| #4 | `security/sos-care-alert-consent-and-nested-rules-20261111` | security(draft): consent-gate SOS records and authorize bounded nested alerts | DRAFT — never merges (content ported by #68) |

## Merged since the last snapshot — Wave 1 (13 merges, main `1226aec` → `8288edf`)

| PR | Merge SHA | What |
|----|-----------|------|
| #107 | `56b902a` | P-PB-7 docs half: deterministic versionCode rule + CHANGELOG + fastlane changelog source |
| #106 | `024892b` | Closeout decisions + repo state snapshot (2026-12-06) |
| #85 | `2ffde55` | TS/Node + HTML/CSS/JS 10-Pack Masterbooks |
| #108 | `b074351` | P-PB-4 + P-PB-8: release signing guard + compileSdk force hardening |
| #103 | `ba1f2fe` | React / Tailwind 10-Pack Masterbook (rebased) |
| #109 | `48dbf79` | Git/CI-CD P5: leak_scan tool + pre-commit hook |
| #110 | `700935d` | Git/CI-CD P1–P4: .gitattributes + CODEOWNERS + merge-loop runbook |
| #111 | `90a50cd` | Shared GGUF model store — SAF folder, scanner, suggester, fd loader, migration |
| #112 | `82a03e8` | Invariant 9 gate fix (3 blind spots) + selftest |
| #113 | `f58b753` | Dart P1+P2: GGUF load wired (X-M1) + single-slot heavy-op guard (X-M2) |
| #114 | `d6cd6b2` | React P-RT-1–P-RT-4 a11y cluster |
| #115 | `a5a0040` | Flutter P-FP-1 PAD decision record + drop unreferenced 12.8 MB mp4 |
| #116 | `8288edf` | HTML PR-H1 + PR-W7: PWA icons + 32×32 favicon regenerated from app icon |

## Loop status

- **Wave 2 reconciliation IN FLIGHT (6 Dec 2026).** Glenn-authorized full
  code work (not docs-only): Dart perf cluster P3–P8, adaptive P10+P11,
  journal/SOS/hygiene batches, QA Q1–Q5/Q7–Q9/Q11–Q13/Q15/Q17–Q23,
  React P-RT-5–P-RT-9, residuals + workflow patches. Merge gate unchanged:
  both CI jobs green on the PR head + MERGEABLE/CLEAN, drafts marked ready
  first, SQUASH, verify merge + SHA before pruning. See
  `~/workspace/recovery-prs/reconciliation-local-spec-2026-12-04.md`
  (local spec, not in the repo).
- **Masterbook buildout CLOSED 6 Dec 2026** — 60 sets across 13 repos,
  zero book-sized Matrix gaps left.

## Key open decisions

- **Flutter D1 — monetize at all? OPEN.** Recovery is a free recovery
  companion; no paid tier exists. Billing is a product decision first,
  code second. If yes, D2 is a one-time lifetime unlock, not
  subscriptions. (See `docs/decisions/masterbook-closeout-2026-12-06.md`.)
- **Flutter C9 — PARKED until D1.** Pack 6 subscription state machine
  misses `PENDING` / `PENDING_PURCHASE_CANCELED` (latter must map to
  access OFF).
- **QA D15 — ADOPTED 6 Dec 2026.** One JSON file per run at
  `docs/qa/runs/<date>_<sha>.json`; status `pass | fail | flaky |
  quarantined`; v1.2 M15 field list verbatim (`device_model`,
  `android_api`, `git_sha`, `cold_start_ms`, `peak_rss_mb`,
  `timestamp_utc`, `suite_name`). Wave 2 Q21 lands the format.
- **Billing floor (verified live 6 Dec 2026):**
  `in_app_purchase_android` 0.5.5 wraps Billing 9.1.0; Billing 8
  enforcement deadline 31 Aug 2028. Pins still latest:
  `in_app_purchase` 3.3.1, Play Integrity 1.6.0,
  `asset-delivery-ktx` 2.3.0.
- **D2 signing route — OPEN. D3 release.yml adoption order — OPEN.**
- **#116 maskable background** — builder chose the icon's own slate
  `#343E48`; Glenn can flip to BrandZoom `#0B5CFF` in one line.

## Live catches / open gaps

- **Handbook rebases BLOCKED pending Glenn's confirmation.** #101, #102,
  #104, #105, #98 are CONFLICTING/DIRTY on `docs/handbooks/README.md`
  after #85/#103/#106 merged. Their rebase agents were stopped 6 Dec
  ~10:40 CST by a runtime execution-risk check on `git worktree add`;
  the check requires Glenn's own confirmation after being told of the
  risk. Do NOT work around it. Worktrees
  `~/workspace/recovery-prs/recon2-rebase-101`,
  `recon2-rebase-105`, `recon2-rebase-102` left in place; remote
  branches untouched.
- **QA-M15 device-result recording — still open in code.** No
  device-results log exists in this repo yet. Wave 2 Q21 lands the
  D15 format (`docs/qa/runs/<date>_<sha>.json`).
- **Billing C9 state-machine gap** — parked until the D1 product call
  (see above).
- **#113 known follow-up:** the chatbot load-failure fingerprint stats
  only the legacy file, so a shared-only model's `<modelId>@null`
  fingerprint never resets in-session (fix needs `lastModified` on
  `SharedModelInfo`; Wave 2 residuals lane).

## Notes

- `docs/` is gitignored in this repo (`.gitignore:194`). Files under
  `docs/` are force-added (`git add -f`), as with the handbook PRs
  (#85, #98, #101, #102, #105).
- App: Flutter, Android-first, offline-first addiction-recovery
  companion. Drift schema v18. `flutter analyze` must stay at zero
  issues; the Python gates (`verify_no_hardcoded_colors.py`,
  `verify_invariants.py`) are standing.
