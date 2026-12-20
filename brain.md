<!-- Genesis: new file, 8 Dec 2026 — Recovery-for-All repo-root cognitive file, 4-file protocol (Vision-Engine PR #47 model). -->
# brain.md — Recovery-for-All

**What this file is.** Recovery-for-All's repo-root cognitive file under
the 4-file Cognitive Root Protocol. A map, not an encyclopedia:
directory / module topology, entry points, commands, and typed links to
external knowledge. Pointers only — never inline full docs. Every path
in the on-main sections below was verified against main's tree
(`44894f3`, 8 Dec 2026, 1,030 tree entries). Paths in open PRs are
marked as such and are NOT on main yet. Distinct from the Codex Brain
skill and from the Drive/SQLite Codex store. If this file disagrees
with `RULES.md`, `RULES.md` wins.

## Read order

`soul.md` → `intent.md` → `memory.md` → `brain.md`, before touching
code. (`AGENTS.md` carries the same instruction, plus `SESSION_HANDOFF.md`
§3/§7 as the cold-start entry point — read it first in a session.)

## Topology (on main)

```
.                               # repo root
├── soul.md / intent.md / memory.md / brain.md
│                               # 4-file Cognitive Root Protocol (this PR)
├── AGENTS.md / RULES.md / SESSION_HANDOFF.md
│                               # AGENTS.md: how to work here; RULES.md: canonical law (wins
│                               # every conflict); SESSION_HANDOFF.md: live state, update every session
├── README.md / PRIVACY_POLICY.md / LICENSE (MIT) / NOTICE
├── CHANGELOG.md / CONTRIBUTING.md
├── pubspec.yaml                # recovery_for_all 1.0.4+10004; versionCode derived by rule (see intent.md)
├── lib/                        # Flutter/Dart app (253 files)
├── test/                       # host tests (184 files)
├── android/                    # Android shell, incl. prebuilt GGUF .so files under
│                               # app/src/main/jniLibs/arm64-v8a/ (libllama, libggml, libmtmd, ...)
├── assets/                     # images/ models/ (committed INT8 TFLite coach model) lottie/ sounds/ game/
├── tools/                      # Python gates + codegen (verify_invariants.py, verify_no_hardcoded_colors.py,
│                               # selftest_invariant*.py, generate_code_package.py, train_coach_intent.py)
├── blueprints/                 # SPEC_IMPLEMENTATION_LEDGER.md (status source of truth),
│                               # UI-UX-themes-plan.md (17 phases, history now), dashboard-ia.md,
│                               # lessons-learned.md (mistake ledger), decisions/, category-platform/,
│                               # resource-viewer/ (local-only blueprints are gitignored — see AGENTS.md)
├── docs/                       # gitignored dir; force-added files only: REPO_STATE.md,
│                               # decisions/masterbook-closeout-2026-12-06.md, handbooks/ (20 PDFs + README),
│                               # qa/ (README + runs/<date>_<sha>.json, D15 format)
├── firestore/                  # firestore_v2.rules (+ firebase.json at root)
└── .github/workflows/          # cmake-multi-platform.yml, prune-merged-pr-branches.yml
                                # (token cannot touch these from the VM — Glenn's browser/laptop route)
```

## Modules

- `lib/main.dart` — entry. Guarded `Firebase.initializeApp()` (works
  without `android/app/google-services.json`; that file is gitignored
  and activates the google-services Gradle plugin conditionally).
  `databaseProvider` override lives here (invariant 1: a second
  SQLCipher connection to the same encrypted file).
- `lib/database/recovery_database.dart` — Drift, schema **v19**.
  Tables: profiles, counters, journal_entries, constellation_points,
  weekly_goals, wellness_check_ins, recovery_pets, pet_events,
  feed_posts, fellowship_syncs, active_raids (+ v14 reward-ledger,
  v15 `circle_outbox_entries`, v16 clinical/metaprogression, v17
  `sync_outbox_entries` + `support_tickets` +
  `journal_entries.labelsEncrypted`, v18 FKs + `VACUUM INTO` backup
  export + `PRAGMA quick_check`, v19 `circle_outbox_entries.attempt_count`).
  SQLCipher via `sqlcipher_flutter_libs` (`openCipherOnAndroid` override
  + PRAGMA key from flutter_secure_storage). Never edit
  `recovery_database.g.dart` by hand.
- `lib/services/meeting_finder_service.dart` — parses the Meeting-Guide
  / TSML JSON spec (aaMinnesota AA, BMLT TSML NA — `coordinates` may be
  a `"lat,lng"` STRING; curated MN pathway meetings in
  `lib/data/minnesota_pathway_meetings.dart`). Fellowship tags
  (AA/NA/Dharma/Wellbriety) drive path-tailored filtering; time filter
  keeps live (2 h window) + 7-day upcoming only.
- `lib/services/map_tile_cache.dart` — `flutter_map` + keyless OSM/CARTO
  /Esri/Topo tiles; cache-first TileProvider + offline prefetch packs,
  150 MB oldest-modified-first eviction, ±85.05° latitude clamp.
  `google_maps_flutter` was deliberately removed — do not re-add.
- `lib/services/community_feed_service.dart` — local Drift always +
  Firestore mirror when Firebase is up. Guardrails C1–C5 enforced in
  code + tests. Remote moderation writes are local-only by design (C5);
  `remoteWritesDisabled` is `kReleaseMode => true` until D0-03 + P0-09
  two-device acceptance pass.
- Fellowship handshake — `lib/screens/fellowship_sync_screen.dart` +
  `lib/services/fellowship_attestation_service.dart`: three-leg Ed25519
  exchange over QR (offer `nonceA` → answer `nonceB` + echo → confirm
  echoing `nonceB`). Only after a signature over BOTH nonces is the
  handshake recorded and paid; invariant 13 fails the build if that is
  reordered. Codes expire in 5 minutes; unsigned/legacy payloads are
  REFUSED. 24-hour cooldown keyed on `peerKeyB64`, never the alias.
  **It proves contemporaneous presence between two keys, NOT identity.**
- Coach — `lib/services/recovery_coach_service.dart` (scripted brain,
  the floor) + `lib/services/coach_tflite_intent_service.dart`
  (optional TFLite, between crisis keywords and keyword fallback).
  Safety order in `lib/screens/chatbot_screen.dart`: guardrail →
  crisis keywords → model (GGUF, output re-checked) → TFLite intent →
  scripted skills → keyword fallback → unknown redirect. Never reorder.
- Pet — `lib/services/recovery_pet_service.dart` + Drift v9 tables:
  `recovery_pets` + `pet_events`, atomic
  `transaction{upsertPet+addPetEvent}` (R28), prefs dual-write fallback
  for migration. Sparks daily cap 150 (milestones, meetings, walks
  exempt), walk cap 2/day, milestone rewards cap-exempt. Pet state has
  ONE owner, `dashboardDataProvider` (live — subscribes to
  `RecoveryPetService.watchPetStream()`); never re-add a private `_pet`
  field or a second `ensureHatched()` read in a screen.
- Avatar — `lib/widgets/avatar_painter.dart` (creature + species
  portraits) + `lib/widgets/cosmetic_icon_painter.dart` (cosmetic
  thumbnails + mood faces). All procedural vector, no emoji (invariant
  12). Silhouette first, colour second; colour is identity ONLY in the
  declared `skin/tone` + `hair/color` colourways.
- GGUF — shared store (`Documents/.Sovereign_GGUFs` via SAF; D9–D14 on
  main, #146): grant state, `models.json` index, scanner, suggester,
  shared downloader, fd loader; one `_loadFromPath` loader fed by the
  legacy path and `/proc/self/fd/<n>`. Prebuilt native libs committed
  under `android/app/src/main/jniLibs/arm64-v8a/` — don't delete or
  casually rebuild.
- Theme — `lib/core/theme/app_colors.dart`: `AppColors.themeDataFor`
  for 3 palettes × 2 brightness; brightness-pinned statics DELETED, only
  brightness-independent domain tokens remain. Never re-add one
  (`tools/verify_no_hardcoded_colors.py` fails on raw `Color(0x…)` and
  retired names). Reduce-motion reads escape only via
  `lib/core/motion/app_motion.dart` (invariant 6).
- Dashboard — `lib/widgets/dashboard_cards.dart` (`PledgeCard`,
  `ToolCard`, `SosTile`, `SupportLinkRow`) + `lib/widgets/dashboard_sections.dart`
  (`PathChips`, `MeetingSpotlight`, `ToolGrid`, `SkyCrown`,
  `CompanionSection`). Presentational only — plain values in, callbacks
  out, no Riverpod or DB reads. `SosTile` is the ONLY SOS surface.
- Navigation — `DashboardDestination` is the single source of truth
  for the four destinations AND the Android back target; the shell uses
  an `IndexedStack`, so every destination stays alive and must be told
  to refresh explicitly.

## Entry points

- `lib/main.dart` — app entry; guarded Firebase init; `databaseProvider`
  override; `SyncOutboxCoordinator.instance.attach(database)` (RP-04).
- `lib/database/recovery_database.dart` — Drift schema v19 + all
  `if (from < N)` migration blocks.
- `lib/screens/chatbot_screen.dart` — coach safety order (guardrail →
  crisis → model → TFLite → scripted → keywords → unknown redirect).
- `lib/screens/fellowship_sync_screen.dart` — QR handshake UI;
  `_handleScanned` verifies before `_completeHandshake`.
- `lib/services/meeting_finder_service.dart` — meeting discovery.
- `lib/services/map_tile_cache.dart` — offline map tiles.
- `tools/verify_invariants.py` — 14 architecture invariants (must exit
  0). `tools/selftest_invariant3.py` / `selftest_invariant7.py` /
  `selftest_invariant14.py` — prove the gates CAN fail (must exit 0).
  `tools/test_leak_scan.py` — proves the leak gate CAN fail.
- `tools/generate_code_package.py` — regenerates
  `blueprints/recovery_all_code.md`; never hand-edit that file.
- `tools/train_coach_intent.py` — coach-model training (`.venv-tf`,
  Python 3.12; system Python is 3.14 → no TF wheels).

## Commands (exact; laptop is the acceptance authority for device behaviour)

**Shell discipline (binding, `AGENTS.md` + `RULES.md` §1.5/§1.7): during
a plan, the Shell tool must not be called at all.** Read → edit → read
→ edit for the whole plan, then ONE batched shell block at the end.
If a plan cannot be completed without mid-flight verification, report a
blocked item and wait — do not run the command.

End-of-plan gate batch (once, batched, at the end):

```bash
flutter pub get
flutter analyze                 # must stay at zero issues
flutter test                    # host tests; most drift tests use NativeDatabase.memory
dart run build_runner build --delete-conflicting-outputs   # after ANY schema edit
dart run flutter_launcher_icons                            # after icon config/asset changes
python tools/generate_code_package.py                      # after code changes
python tools/verify_no_hardcoded_colors.py                 # standing UI gate (must exit 0)
python tools/verify_invariants.py                           # 14 architecture invariants (must exit 0)
python tools/test_leak_scan.py                             # proves the leak gate CAN fail (must exit 0)
python tools/selftest_invariant3.py                         # proves the prefs-key gate CAN fail (must exit 0)
python tools/selftest_invariant7.py                         # proves the gate above CAN fail (must exit 0)
python tools/selftest_invariant14.py                        # same, for the signing guard (must exit 0)
python tools/verify_resources.py                            # only if a URL actually changed
```

- Builds are PRE-AUTHORIZED (2026-09-30): `flutter build apk --debug`,
  `flutter build appbundle --release`, signed release bundles using
  `android/key.properties` + `upload-keystore.jks`. Builds happen only
  in the end-of-plan batch. After any release build, read the signer CN
  from `C:\android\Android Studio\jbr\bin\jarsigner.exe -verify
  -verbose -certs` (must be `CN=Glenn Lee Clark IV, OU=Recovery For
  All, O=Recovery`, never `CN=Android Debug`), then grep a literal
  unique to the change inside `base/lib/arm64-v8a/libapp.so` in the
  `.aab` to prove the artifact is not stale.
- VM notes: Flutter 3.47.7 at `~/workspace/flutter-sdk/flutter/bin/flutter`;
  run tests with `TMPDIR=~/workspace/...` + `--concurrency=1`
  (`/tmp` is wiped mid-task and nearly full). No Java/Android SDK and
  no device on this VM — Kotlin API errors are caught only by CI.
- Devices: Moto G 5G (2025, Android 16) is the target; BLU B160V,
  serial `7040016025040287`, Android 14 / API 34, is the
  USB-connected evidence device. Restore any device system setting
  changed during a device pass, in the same end-of-plan pass.
- Per-change docs (free, do them as you go): `SESSION_HANDOFF.md`
  §3/§7 + date line; `blueprints/SPEC_IMPLEMENTATION_LEDGER.md` when a
  spec's status/implementation/evidence changes (a docs-only change
  never advances a row); tick affected `blueprints/*.md` checklists;
  update `blueprints/lessons-learned.md` if a trip happened.

## Knowledge links (typed)

- **Handbooks on main** (`docs/handbooks/`, 20 PDFs + `README.md`):
  Dart/Flutter; Kotlin & Android; Android Gradle KTS/NDK/16 KB;
  Android Security Hardening; Android Graphics; Android Sensors/GNSS/
  CameraX; Android Background Work/Sensors/Thermal; Firebase Backend;
  Flutter Play Billing (RTDN/Integrity/PAD) v1.1; Play Billing & Store
  Release; Geo/MapLibre v1.2; Git/CI-CD; Testing/QA v1.2; SQL/SQLite;
  Local AI; Offline Backup/Restore; OSS Licensing/SBOM v1.2; React/
  Tailwind; HTML/CSS/JS; TS/Node.
- **Blueprints** (`blueprints/`): `SPEC_IMPLEMENTATION_LEDGER.md`
  (status source of truth), `UI-UX-themes-plan.md` (17 phases, history
  now — do not restart a phase), `dashboard-ia.md`,
  `lessons-learned.md` (mistake ledger), `decisions/` (incl.
  `masterbook-closeout-2026-12-06.md`), `category-platform/`
  (Phase 0–4; Phase 0 trust gates D0-01–D0-04 approved 2026-11-29),
  `resource-viewer/` (Phases 00–06, IMPLEMENTING — release blocked).
- **State** (`docs/`): `REPO_STATE.md` (snapshot 8 Dec 2026, Wave 2
  complete), `decisions/masterbook-closeout-2026-12-06.md`,
  `qa/README.md` + `qa/runs/` (D15 JSONs; two runs on main).
- **Local-only (gitignored, present on Glenn's machine only — never
  assume a clone has them):** `blueprints/roadmap-v2.md`,
  `blueprints/pet-store-rules.md` (Sparks economy + feed laws C1–C5),
  `blueprints/gguf-feasibility.md` (deferred LLM spec — 1 GB devices:
  never), `blueprints/avatar-art-spec.md` (SHIPPED), `blueprints/tacmap-extraction.md`,
  `blueprints/firebase-setup.md` (prefer the CLI:
  `firebase deploy --only firestore:rules`), checklists, `resource-system.md`.
- **Do not reference at all:** `SPRINT_PLAN.md` no longer exists.
- **Drive — "coding cheat sheets" folder** (Google Drive, link only —
  do not move; the Codex Brain skill inventories it by path).
  Masterbook buildout CLOSED 6 Dec 2026; "place them all" complete in
  this repo. PDFs are human reading; the canonical agent memory is
  Markdown.
- **Firebase project:** `recovery-for-all-c2ee8` (Firestore rules
  deployed from source via `firebase deploy --only firestore:rules`;
  never edit rules in the console — deployed copy and repo diverged for
  weeks that way). `firebase.json` must exist or the deploy refuses.
- **Local spec (not in the repo):**
  `~/workspace/recovery-prs/reconciliation-local-spec-2026-12-04.md`
  — Wave 2 merge table, decisions owed, Glenn-side items, Wave 3
  dispatch list. Workflow patches:
  `~/workspace/recovery-prs/recon2-workflow-patches/`.

## Pending — in open PRs, NOT on main (do not cite as on-main paths)

- REA clean-room draft #140 (download-dedup) — clean-room spec only;
  no PocketPal source pasted anywhere. (#143 growth stages and #144
  habit-strength have merged since Wave 2 closed.)
- State handoff #139 (`docs/state-handoff-2026-12-07`, main `9328a69`)
  — stale; superseded by `docs/REPO_STATE.md` #158 on main.
- Device-gated drafts #56 (manifest CAMERA + POST_NOTIFICATIONS) and
  #54 (SQLCipher on all platforms, M8) — stay open even if CI-green.
- PR #4 — never merges (content ported by #68). Do not merge to make
  the open-PR count zero.
- Wave 3 — NOT dispatched: fellowship notifications (#33/#34/#37),
  withdrawal timeline + trigger analysis (#36), debounced autosave
  journal UX (#8), PWA manifest categories (#9).
