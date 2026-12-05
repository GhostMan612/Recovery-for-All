# Dart / Flutter Complete 10-Pack Masterbook (Dec 2026)

Reference set handed over by Glenn, 4 Dec 2026. Keep in repo so any agent working the app can read the same source.

- `dart_flutter_complete_masterbook_1_qje5.pdf` — Dart / Flutter Complete 10-Pack Masterbook, all 10 packs, 29 pp (UI/Layouts/Screens; CustomPainter/Audio/GLSL; State/Isolates/Native; DevTools/Impeller/Profiling; Dart 3 Sealed/Patterns/Records; go_router & Adaptive Layouts; Offline Storage/Drift/Files; Pigeon/FFI/Heavy-Op Guards; Testing/Goldens/Flutter CI; Master Index & Visual Gallery). This is the 10-pack EXPANSION of the original 4-pack (Packs 1–3 reproduced verbatim — 6+4+4 pp, which is why this book is 29 pp instead of 21; Packs 4–9 new; Pack 10 revised). The 4-pack's 18-widget gallery and T1–T3 templates are NOT reprinted — retained in the notes §28, still valid.

Fit here: Pack 1 (UI/layouts), Pack 4 (DevTools/Impeller/Profiling — first Flutter-side frame measurement in ANY set), Pack 6 (go_router — web deep links + SelectionArea/CallbackShortcuts), Pack 9 (Testing/Goldens/Flutter CI). Pack 8's FFI row has no fit here (web — no native bridges). BrandZoom blue confirmed at app_colors.dart:138 (Color(0xFF0B5CFF)); web/manifest.json exists.

Corrections: the book invents identifiers that look Tagger-shaped but aren't in any repo — verify every identifier against the repo before pasting. Pack 4 §2 snippet is broken as printed (dev.log('...') string literal breaks across two lines — Dart syntax error, corrected in the notes). Stale flags: --trace-skia is legacy (Perfetto is the current path); --enable-impeller is a no-op (Impeller is default); flutter drive is the legacy route (modern: flutter test integration_test).

NOTE: docs/ is gitignored in this repo (.gitignore:194) — these files were force-added, as with the TS/Node + HTML/CSS/JS handbooks in PR #85.

Working notes (tuned to this repo): `~/workspace/research_notes/dart-flutter-master-handbook-notes.md` (357 → 1,134 lines) on Phoenix's side.
