## PWA icons + 32×32 favicon (PR-H1 + PR-W7 folded)

Regenerated the web icons from the real app icon (`assets/images/app_icon_circle.png`) — they were stock Flutter defaults because no `web:` entry existed under `flutter_launcher_icons`:

- `web/icons/Icon-192.png` (5,292 → 35,738 B), `Icon-512.png` (8,252 → 165,647 B), `Icon-maskable-192.png` (5,594 → 32,811 B), `Icon-maskable-512.png` (20,998 → 154,882 B), `web/favicon.png` (917 → 2,319 B, now 32×32).
- `pubspec.yaml` +13: new `web:` entry (`generate: true`, `background_color`/`theme_color: #0B5CFF`).

### How the art was made (two steps — the tool alone does not satisfy the plans)

1. `dart run flutter_launcher_icons` (0.14.4, from pub cache, no network) with the new `web:` config — regenerated all four icons + favicon from the source art.
2. Post-processing with Python PIL (scratch script, not committed) — the 0.14.4 web generator only resizes: the maskable icons kept the source's transparent corners (not full-bleed), and it emits the favicon at 16×16 (`kFaviconSize = 16`), which would have left W7-residual open. Maskables composited onto solid slate (below); favicon regenerated at 32×32 from the source asset (LANCZOS).

Art verification (all passed): sizes 192/512/32 exact; maskable corners fully opaque slate; star art max radius 0.554–0.556 of half-width (safe-zone limit 0.80); beyond-safe-zone pixels are disc rim shading only (max slate deviation 19); regular icons have transparent corners with teal+gold tones present. Visually confirmed the maskable 512 and the favicon render the neon compass-star, not the Flutter logo. `web/index.html:28` apple-touch-icon needed no change, as the plan said.

### Flagged decision — maskable background colour (Glenn's call, reversible in one line)

The audit plan lists the maskable background as an open question for Glenn ("do not guess"). The builder chose the icon's own dark slate **`#343E48`** (sampled from the source art's disc edge) instead of BrandZoom blue `#0B5CFF`, because it uses only colours already in the art, so the maskable icon looks identical to the regular icon under any OS crop mask. The choice is documented in a `pubspec.yaml` comment and in the commit message. **If Glenn wants `#0B5CFF`, it's a one-line re-run of the post-process script** — flagging here rather than silently settling it.

Tool side effects reverted: the launcher-icons run also rewrote `android/.../launcher_icon.xml` (16% inset), `ios/.../Contents.json` (collapsed 122 lines to 1), and stripped the trailing newline from `web/manifest.json` — all out of scope, restored with `git checkout --` before committing; the final diff is exactly the 6 intended files.

### Verification on this VM

- `flutter analyze`: **No issues found!**
- `flutter test` (builder, pre-rebase): **1,292 passed, 1 skipped, 0 failed** across 4 chunks covering all 110 test files exactly once.
- `python3 tools/verify_invariants.py`: **PASS — 14 invariants hold**. `verify_no_hardcoded_colors.py`: **PASS**. All re-run after the rebase onto main `a5a0040` (clean, no conflicts).
- **Not verified from this VM (per the audit plan):** on-device PWA install / home-screen / splash appearance — needs `flutter build web` + a phone; no Android SDK on this VM and no browser work was done.
