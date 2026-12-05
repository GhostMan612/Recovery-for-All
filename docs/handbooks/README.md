# Play Billing & Store Release Engineering Complete 10-Pack Masterbook (Dec 2026)

Reference set handed over by Glenn, 5 Dec 2026. Keep in repo so any agent working the app can read the same source.

- `play_billing_release_complete_masterbook_4_eitb.pdf` — Play Billing & Store Release Engineering Complete 10-Pack Masterbook, all 10 packs, 14 pp (Pack 10 sits first in the PDF file order, then Packs 1–9). Packs: 1 PBL 9.1 Core & Products; 2 Ack, Pending & Restore; 3 Offline Entitlements & Flavors; 4 Subscriptions & RTDN; 5 Play Integrity API; 6 App Signing & AAB Hygiene; 7 R8, Symbols & 16 KB / API 36; 8 Tracks, Vitals & Auto Backup; 9 Billing QA & Release CI; 10 Gallery, Decoder & Index (4 blueprints, 22-row decoder, 3 prompt templates, Top 8 Golden Rules).

Fit here, light-medium: Pack 7 AAR pins are already handled in-repo (forced pins for ML Kit / CameraX artifacts whose bundled .so files are 16 KB-aligned, with a comment naming the 4 KB offenders libbarhopper_v3.so, libimage_processing_util_jni.so). No Flutter billing path in the book (in_app_purchase / in_app_purchase_android pinning is not in it — needed for Tagger/Vision/Recovery).

Corrections: C5 — Feb 1, 2027 16 KB date VERIFIED against Google's official page-size guide — but Google has moved this date before, so re-check Play Console before release. C11 — no release.yml in any repo's own workflows; no bundleRelease in any CI. C4 — Pack 9's CI gate is broken three ways, do not copy verbatim. C13 — Pack 4 (RTDN) and Pack 5 (Integrity server-decode) have no backend to run on.

Decisions for Glenn: D2 signing route (upload key + CI secret vs Azure Trusted Signing ~$10/mo vs SignPath free for OSS — still open; no keystore exists anywhere); D3 release.yml adoption order (token-blocked, draft-from-here, Glenn applies).

Working notes (tuned to this repo): `~/workspace/research_notes/play-billing-release-master-handbook-notes.md` (338 lines) on Phoenix's side.
