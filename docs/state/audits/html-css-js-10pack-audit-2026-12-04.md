# HTML/CSS/JS 10-Pack Audit — Recovery for All

**Repo:** GhostMan612/Recovery-for-All · **Audited head:** `1226aec` (main, fetched first; unchanged between dispatch and close — `git fetch origin` + `rev-parse origin/main` both returned `1226aec`) · **Date:** 5 Dec 2026 · **Lens notes:** `~/workspace/research_notes/html-css-js-master-handbook-notes.md` (1,148 lines) · **Worktree:** `~/workspace/recovery-prs/audit-htmlcssjs-main`, detached HEAD `1226aec`, clean · **Method:** coordinator + 3 read-only tracks (A shell/PWA, B Node + web CI, C transfer/non-transfer); every headline below was spot-verified by the coordinator in code before delivery · **Status:** read-only audit — no code changes, no PRs opened, no merges. Glenn is sole merge authority; the build decision on every plan below is his.

## Verdict: NOT RECONCILED under this lens — but the gap is small

**0 MAJORs. 3 new minors + 1 carried-forward nit + 1 carried-open decision item.**

The corrected fit held up exactly as the task stated: Recovery's web surface is the stock Flutter shell only — `web/` contains exactly 7 files (`index.html`, `manifest.json`, `favicon.png`, `icons/Icon-192.png`, `icons/Icon-512.png`, `icons/Icon-maskable-192.png`, `icons/Icon-maskable-512.png`); zero tracked `*.css`, zero tracked `*.js`, one tracked `*.html`. W1–W6 are closed, N1–N9 are closed, Packs 4–8 are verified non-transferable with grep evidence, and the two Node scripts are Pack-3-clean. What remains is brand polish on the PWA icons, one 16×16 favicon, and two CI-hardening slices (static shell validation + Node toolchain pinning) — both of which are Glenn-applies because the workflow file is token-blocked on this VM. Nothing here blocks a release on its own; the shell is branded, valid-shaped, and honest about what it cannot prove from source (CSP, PWA install behaviour).

## Ranked findings (new)

### H1 — Minor, NEW. All four PWA icons (and the favicon) are stock Flutter defaults, not the app icon

**Evidence (coordinator-verified).** Read both images directly:

- `web/icons/Icon-512.png` (512×512) renders the blue Flutter "F" chevron on white.
- `assets/images/app_icon_circle.png` (1024×1024 RGBA) is the real app icon — a neon compass-star in teal/gold/blue on dark slate.
- `web/index.html:28` — `<link rel="apple-touch-icon" href="icons/Icon-192.png">`, so the iOS home-screen icon is the Flutter logo too.
- `pubspec.yaml` `flutter_launcher_icons` block (image_path `assets/images/app_icon_circle.png`) declares `android:` + `ios:` only — **no `web:` entry**, so the web icons were never regenerated. Untouched template files from the initial commit.

**Why minor, not major.** Install still works; the defect is brand, not function. Track A's pixel sampling found 0 artwork pixels outside the central 80% safe-zone radius on `Icon-maskable-512.png` (corners opaque white) — the maskable files are geometrically compliant; only the artwork is wrong. (Pixel sampling is Track A's measurement; the coordinator verified sizes and visual content, not the sampling.) Safe-zone must still be re-checked against the new art in the fix PR, since `app_icon_circle.png` is itself a circle with transparent/black corners.

**Handbook basis.** Pack 1 production skeleton / shell identity — same basis as W1 (placeholder branding in user-visible surfaces). Stated honestly: the book has no verbatim "icon must match the app icon" row.

### WEB-CI-1 — Minor, NEW. No static validation of `web/index.html` / `web/manifest.json` in CI

**Evidence (coordinator-verified).** `.github/workflows/cmake-multi-platform.yml` has exactly two jobs — `flutter-quality` (`:21`) and `android-atlas` (`:73`) — and a repo-wide grep for `html-validate|playwright|flutter build web|bunx` in that file returns **nothing**. PR #94 (`967f6a2`) hand-edited both shell files (branding, viewport, theme-color, noscript) with no machine check. A malformed `manifest.json` (trailing comma, bad JSON) silently breaks PWA install, and `flutter build web` would not catch it — it copies `index.html` as-is.

**Handbook rule.** Pack 9 CI line (html-validate + Playwright), with C10 adaptations (config file required; `playwright install` first — **not** needed for this slice, since it adds no Playwright tests).

**Explicitly NOT re-filed.** Dart audit X-M19 (CI builds debug APK only — release gate) and QA audit B-M7 (Playwright: zero config/tests/screenshots). This is only the static-validation slice.

**Caveat for the plan.** html-validate on the Flutter shell needs a config — `<base href="$FLUTTER_BASE_HREF">` (`web/index.html:17`) is a template placeholder, not a valid URL, so defaults may flag it (C10 anticipates exactly this). Workflow-file changes are Glenn-applies (this VM's token cannot push `.github/workflows/*`).

### WEB-CI-2 — Minor, NEW. CI Node toolchain unpinned (`firebase-tools` floats; no Node pin)

**Evidence (coordinator-verified).** `.github/workflows/cmake-multi-platform.yml:70-71` — `npx -y firebase-tools setup:emulators:firestore` and `npx -y firebase-tools emulators:exec …` (unpinned, floating latest). Same file has no `setup-node`; the "Show toolchain" step (`:41-46`) only prints `node --version` — the matrix runs on whatever Node `ubuntu-latest` ships. (Track B's report cites `:48-53` for that step; the coordinator's read puts it at `:41-46`.)

**Provenance — not a re-file.** This was a deferred sub-note of N7 in the supplementary audit ("Related CI note… unpinned (floating latest CLI)") and PR-N6's "optionally pin firebase-tools in the workflow in the same PR or a follow-up — separate decision." It was never a numbered finding and was never merged — verified still unpinned at `1226aec`. The `engines >= 20` pin added by #88 is advisory only (npm does not enforce it without `engine-strict`), so it does not gate CI.

**Handbook rule.** Pack 9 CI line / supply-chain pinning theme. Track B reports current firebase-tools latest as 15.38.0 (released 3 Dec 2026, via web search) — the plan pins to the version the last green CI log actually ran, not to latest blind.

**Impact.** A firebase-tools major bump or a runner Node change can break or silently change the emulator matrix run.

### W7-residual — Nit, CARRIED FORWARD. Favicon still 16×16

**Evidence (coordinator-verified).** `file` + PIL both agree: `web/favicon.png` is PNG 16×16, 8-bit/color RGBA, 917 bytes. #94's stat confirms it changed only `web/index.html` + `web/manifest.json` (2 files, 12 insertions / 10 deletions) — the supplementary audit's plan to "fold a 32×32 variant into #94" did not happen. W7 is therefore HALF-CLOSED: the IE=Edge tag is gone; the favicon is not fixed.

## Corrections to closed items (fresh evidence, not re-filings)

### C-H1 — W2/W5 attribution: the viewport fix landed in #94, not #95

Track A verified via the diff: #94 (`967f6a2`) adds the viewport meta at `web/index.html:20` (`+  <meta name="viewport" content="width=device-width, initial-scale=1">`). #95 (`bdb9fa3`) touched only `SESSION_HANDOFF.md` (1 file, 2 insertions) and records the portrait-lock decision — i.e. it closed **W5**, not W2. Both #95's commit message ("docs: record PWA portrait-lock decision (W2) (#95)") and `SESSION_HANDOFF.md:7` ("(Supplementary audit W2.)") mislabel the portrait item; in the supplementary audit the portrait item is W5 and W2 is the viewport. Harmless docs-label slip, no code impact, no action proposed beyond noting it here.

### C-H2 — #86 is N9, not N7

Track B confirms the Git/CI-CD audit's correction: PR #86 closed N9 (`node:` prefixes). N7 (type/engines/deps) closed via #88 + #90. The reconciliation spec `:440` ("#86 | Node N7 import prefixes") is therefore wrong on both counts — already recorded in the Git/CI-CD audit; restated here because this audit's Track B re-verified it at `1226aec`.

## Closure tables (verified at `1226aec`, not re-filed)

### Web shell W1–W7 (supplementary audit)

| Item | Verdict | Evidence |
|---|---|---|
| W1 branding | CLOSED | `web/index.html`: title "Recovery for All" `:33`, description `:21`, theme-color `#0B5CFF` `:22`; `web/manifest.json`: name "Recovery for All", short_name "Recovery", theme/background `#0B5CFF` — all via #94 |
| W2 viewport | CLOSED | `web/index.html:20` viewport meta — via #94, not #95 (see C-H1) |
| W3 lang | CLOSED | `web/index.html:2` `<html lang="en">` |
| W4 theme-color | CLOSED | `web/index.html:22` + manifest `:6-7` `#0B5CFF` |
| W5 orientation | CLOSED (decision) | `web/manifest.json:9` keeps `portrait-primary` per Glenn's call, recorded in `SESSION_HANDOFF.md:7` via #95. Still Glenn's call if ever revisited. |
| W6 noscript | CLOSED | `web/index.html:37` noscript block |
| W7 IE=Edge + favicon | HALF-CLOSED | IE=Edge tag gone; favicon still 16×16 — see W7-residual above |

### Node scripts N1–N9 (supplementary audit)

| Item | Verdict | Verifying evidence at `1226aec` | Landed via |
|---|---|---|---|
| N1 symlink bypass | CLOSED | `tools/set_moderator_claim.mjs:7` imports `realpathSync`; `:27-38` realpaths both repoRoot and key (lexical fallback on throw for missing key) before the `relative()` check, exit 3 | #87 (`608ffb8`) |
| N2 cert() uncaught + PEM header | CLOSED | `:53-58` PEM header check (`-----BEGIN PRIVATE KEY-----`) + `client_email`, exit 5; `:98-104` `initializeApp`/`cert()` wrapped, clean message, exit 9 (distinct code; outside original 2–8 range, satisfies the fix) | #89 (`8f60afe`) |
| N3 `--uid` validation | CLOSED | `:66-80` — empty / flag-like (`--…`) / `>128` chars / duplicate `--uid` rejected with usage, exit 6 | #89 |
| N4 `firebase-admin` undeclared | CLOSED | `tools/package.json` exists: `firebase-admin: 13.10.0` exact, `engines node >=20`, `type: module`; `tools/package-lock.json:921-923` pins 13.10.0; error message at `set_moderator_claim.mjs:95` now names `npm ci in tools/` | #92 (`210009a`) |
| N5 emulator probe | CLOSED | `test/rules/firestore_v2_security_matrix.mjs:52` — `fetch(...{ signal: AbortSignal.timeout(5000) })`, exits 1 with "emulator not reachable" | #91 (`5598d9c`) |
| N6 host validation | CLOSED | Matrix `:19-43` `parseEmulatorHost`: exactly one `:`, non-empty host, integer port 1–65535; `:44-48` exit 2 with usage | #91 |
| N7 type/engines/deps | CLOSED (one deferred sub-note → WEB-CI-2 above) | `test/rules/package.json`: `"type": "module"`, `engines node >=20`, `firebase ^13.0.0`, `@firebase/rules-unit-testing ^6.0.0`; lockfile pins firebase **13.4.0** and rules-unit-testing **6.0.0** | #88 (`e9f800b`) + #90 (`1947c93`) |
| N8 error text + cleanup | CLOSED both halves | `set_moderator_claim.mjs:40-48` read errors → "Cannot read service-account key." separate from `:49-53` parse errors → "not valid JSON."; matrix tail: `} finally { await testEnv.cleanup(); }` | #89 (split) + #91 (finally) |
| N9 `node:` prefixes | CLOSED | `set_moderator_claim.mjs:7-9` and matrix `:8-10` all `node:fs` / `node:path` / `node:url` | #86 (`5cbf2e9`) — see C-H2 |

## Verified clean / non-transferable (with evidence)

### Pack 1 — shell skeleton, item by item (Track A, spot-checked by coordinator)

DOCTYPE `:1`, `lang="en"` `:2`, charset UTF-8 `:19` (book prints lowercase `utf-8`; case-insensitive per spec, not a finding), viewport `:20`, description `:21`, theme-color `:22`, title `:33`, manifest link `:34`, noscript `:37`, script loading `:46` — `<script src="flutter_bootstrap.js" async></script>` at end of body. The book wants `type="module"` or `defer` in `<head>`, but `async` at body-end with no dependents is non-blocking in effect; not filed. No `<link rel="stylesheet">` — correct, there is no stylesheet. No `<main>`/landmarks/skip link — correctly N/A for a shell; Flutter owns the semantics tree.

Manifest details (`web/manifest.json`, read verbatim by coordinator): `start_url: "."` `:4`, `display: "standalone"` `:5`, theme/background `#0B5CFF` `:6-7`, description `:8` identical to `index.html`, orientation `:9`, `prefer_related_applications: false` `:10`. All four icon entries resolve to existing files and declared sizes match PNG headers (192/512, verified via PIL). Both maskable purposes declared; regular icons carry no `purpose`, defaulting to `any`. Missing `id` field NOT filed — not in the book.

### Pack 2 / 4 / 7 / 8 — verified N/A

No `*.css`/`*.js` in `web/`; grep over `web/` for `<style`, `popover`, `<dialog>`, `<form>`, `<canvas>`, `innerHTML`, `document.write`, `onclick`, `onload` returns NONE. There is nothing for @layer, nesting, popovers, constraint validation, FormData, observers, view transitions, canvas, SVG, or Web Audio to attach to.

### Pack 5 / 6 — zero-surface verification (Track C, fresh greps at `1226aec`)

- 0 tracked `*.css`, 0 tracked `*.js`, 1 tracked `*.html` (`web/index.html`), 2 tracked `*.mjs` (Node scripts, not web code).
- `customElements.define` / `attachShadow` / `<template>`: 0 in `lib/`+`web/`.
- `new Worker` / `serviceWorker` / `indexedDB` / `localStorage`: 0. `serviceWorker` / `flutter_service_worker` / `service_worker`: 0 across `lib/`+`web/`+`tools/`+`test/`. `flutter_bootstrap.js` absent from the repo; `build/` has 0 tracked files and the directory does not exist.
- `dart:js_interop` / `package:web` / `dart:html` / `dart:js` / `js_util` / `HtmlElement`: 0 true hits. Only false positive: `package:webview_flutter` import at `lib/screens/resource_viewer/resource_web_screen.dart:9` (a native WebView plugin). 3 `window.` hits are the English word in comments/strings.
- `innerHTML` / `document.write` / `textContent` / `createElement` / `querySelector` / `addEventListener`: 0 each in `lib/`+`web/`. 4 raw `fetch(` hits in `lib/` are all Dart identifiers (`_fetch`, `_startPrefetch` in `meeting_map_screen.dart`), no JS fetch.
- Pack 4: `@layer` / `popover` / `@starting-style` / `@container` / `:has(` / `light-dark` / `color-scheme`: 0 each.
- Pack 7: `FormData` / `checkValidity` / observers / `startViewTransition`: 0. `showModal` 22 hits are Flutter's `showModalBottomSheet`; `getAll(` 3 hits are `CompanionTutorialRegistry.getAll`.
- Pack 8: Canvas / SVG / Web Audio: 0 each.
- Pack 6's Service Worker angle does NOT transfer by design (Flutter generates its own service worker at build time) — no finding filed, per the task brief.

**Nearest Dart surface checked, not a finding.** `ResourceWebScreen` (`lib/screens/resource_viewer/resource_web_screen.dart`, 501 lines) is already hardened: JavaScript disabled by default unless the host is on the interactive allowlist (`setJavaScriptMode`, `:126-133`), navigation delegate `_decide` (`:215-246`) prevents off-origin navigation, no `addJavaScriptChannel` / `runJavaScript` / `loadHtmlString` (grep 0). The allowlist itself (`lib/core/resources/resource_policy.dart`, `_buildTrustedOrigins`, `requiresInteractiveJs` at `:60`) was not audited — Dart policy review, outside this track's scope.

### Pack 3 — Node scripts clean (Track B)

- **`fetch()`**: exactly **one** occurrence across both `.mjs` files — the N5 probe, matrix `:52`, with `AbortSignal.timeout(5000)` (Pack 3 rule 6 satisfied). It deliberately does not check `res.ok` — comment `:50-51` documents that any HTTP response counts as reachable because the emulator root serves no 200. Correct shape for a reachability probe, not the Pack 3 `res.ok` gotcha. Zero `fetch(` in `set_moderator_claim.mjs`.
- **`innerHTML`**: zero hits in either file. No DOM exists in either file. C2/C11 distinction noted: there is no innerHTML at all here, static-literal or otherwise.
- **Storage/secrets**: zero `localStorage`/`sessionStorage` hits. `private_key` is presence- + PEM-header-checked only and never logged; the only stdout is `uid=` + `claims=` JSON (`set_moderator_claim.mjs:110-111`).
- **Timeouts**: only the probe timeout; zero `setTimeout`.
- **ES modules**: both files `.mjs`; both `package.json` files `"type": "module"`.
- Dart network guard already carries the Pack 3 shape: `meeting_finder_service.dart:530` does `http.get(...).timeout(...)`.

### Pack 9 — CSP verdict: no CSP exists, and pasting the template is unverifiable from code (do NOT file as a finding)

No `Content-Security-Policy` meta in `web/index.html` (grep clean). `firebase.json` is firestore-only by deliberate, documented design (header comment: "Do NOT add sections for targets this project does not deploy (no hosting, no functions, no emulators)") — read verbatim by the coordinator: `{"firestore": {"rules": "firestore/firestore_v2.rules"}}`, no hosting section, no headers, and no evidence this repo deploys any hosting at all, so there is no deployment to attach headers to. On the meta-CSP question: the shell itself is CSP-friendly (zero inline script — only external `flutter_bootstrap.js` at `:46`; zero inline `<style>`, so C9's inline-style breakage does not apply), but `flutter_bootstrap.js` is build-generated, not in the repo (`git ls-files web/` lists only 7 files), and what it injects at runtime (further scripts, wasm, workers) cannot be determined from the shell source. A strict `script-src 'self'` meta *might* be compatible and *might* break the bootstrap — unknowable without `flutter build web` + a browser run. Pack 9's template is an HTTP-header template, not a meta tag; do not paste it. **No PR plan for CSP.**

### Bun — plain answer (Track B)

No `bun.lock`, no `bunfig.toml`, zero `bun` references in the repo (excluding `bundle`/`bundled`). This repo has zero TypeScript and its Node surface runs under `node` + `npm ci` in CI. **`bunx` is not a real option here as-is** — using it would require adding Bun to the CI runner (a toolchain decision), not a translation. C10's "translate npx → bunx, do not re-platform" therefore resolves to: keep `npx` for any new CI step in this repo unless Glenn separately decides to adopt Bun in CI.

## Draft implementation-PR plans (plans only — do NOT open PRs)

### PR-H1 (S) — Regenerate PWA icons from the real app icon (H1)

- **Files:** binary replacements only — `web/icons/Icon-192.png`, `web/icons/Icon-512.png`, `web/icons/Icon-maskable-192.png`, `web/icons/Icon-maskable-512.png` (paths/sizes/purposes already correct). `web/index.html:28` needs no change; the apple-touch-icon fix rides along.
- **Change:** regenerate all four from `assets/images/app_icon_circle.png`. Two decisions before writing it: (1) maskable variants need full-bleed artwork with the compass art inside the central 80% safe zone — composite onto a solid brand background, not copy the transparency through; (2) confirm with Glenn whether the maskable background should be BrandZoom blue (`#0B5CFF`) or the icon's own dark slate — do not guess. `flutter_launcher_icons` has no `web:` entry — either add a `web:` config (check `^0.14.4` supports it) or generate with an image tool and commit the outputs.
- **Verification:** `flutter build web` + install the PWA on a phone; confirm install prompt, home-screen icon, splash, iOS apple-touch-icon all show the compass-star; re-run PIL size check (192/512) and safe-zone pixel sampling on the new maskable files.

### PR-W7 (XS) — 32×32 favicon (W7-residual)

- **Files:** `web/favicon.png` only (binary replacement). `web/index.html:31` link needs no change.
- **Change:** replace with a 32×32 render from `assets/images/app_icon_circle.png` (or downscaled from the PR-H1 512 asset). Can ride in the same PR as H1 or stand alone — coordinator's call is to fold it into PR-H1 unless Glenn wants them separate.

### PR-WEB-CI-1 (S) — Static validation of the web shell in CI (WEB-CI-1)

- **Files:** `.github/workflows/cmake-multi-platform.yml` (one new step in the `flutter-quality` job, after Checkout — or a tiny new job if the builder prefers isolation); new `.htmlvalidate.json` at repo root.
- **Change:** (a) `npx -y html-validate@<pinned major> web/index.html` with the config tuned to the Flutter shell — expect to allow the `$FLUTTER_BASE_HREF` placeholder (run once, tune config to the actual flags, commit config). (b) JSON validity: `node -e "JSON.parse(require('fs').readFileSync('web/manifest.json','utf8'))"` (or `python3 -m json.tool web/manifest.json > /dev/null`). Pin the html-validate version; do **not** add `playwright install` or any Playwright step (B-M7 owns that). Stays `npx` (see Bun answer above).
- **Verification:** CI run green on the PR; negative controls on a scratch branch — trailing comma in `manifest.json` must fail the step, and an unclosed tag in `index.html` must fail html-validate.
- **Constraint:** workflow-file edit is **Glenn-applies** (token cannot push `.github/workflows/*`).

### PR-WEB-CI-2 (S) — Pin the CI Node toolchain (WEB-CI-2)

- **Files:** `.github/workflows/cmake-multi-platform.yml` only.
- **Change:** (a) add `actions/setup-node@v4` with a pinned major (e.g. `22`, satisfying the `engines >=20` floor — Glenn's call on 20 vs 22) before the Firestore matrix step. (b) `npx -y firebase-tools` → `npx -y firebase-tools@<version>` pinned to the version the last green CI log actually ran (current latest reported as 15.38.0, 3 Dec 2026 — confirm against the CI log, do not pin latest blind). Apply to both `:70` and `:71` invocations.
- **Verification:** CI run green with the pinned versions; `node --version` and `firebase --version` output in the log match the pins; matrix step still green.
- **Constraint:** same Glenn-applies workflow constraint as PR-WEB-CI-1. Can ride with PR-WEB-CI-1 as one workflow PR or stand alone — coordinator's call is one combined workflow PR if Glenn prefers fewer workflow touches.

### Future plain-HTML pages — spec only, no PR (gated on D3)

Track C delivered a draft spec for the day a plain-HTML page ever exists (Template 1 shell + Template 3 hardened behaviour): brand token `--color-brand: #0B5CFF` from `brandZoom` at `lib/core/theme/app_colors.dart:138`; CSP carried from the hub's `style-src 'self' 'unsafe-inline'` line, never Pack 9's template verbatim on pages with inline `<style>`; `AbortSignal.timeout(8_000)` + `if (!res.ok)`; `textContent` only; Worker/IndexedDB/OPFS/SW only if the page needs offline, with the `if (r.ok)` guard on `c.put` (C8) and the hard boundary that this SW must never be pasted into the Flutter web build; AudioContext created/resumed inside the gesture (C7); HiDPI canvas via `devicePixelRatio` + `setTransform`; verification via html-validate + Playwright with `playwright install` first and `bunx` as Glenn's `npx` equivalent. No PR plan — this is a spec held until D3 is answered yes.

## Open questions for Glenn (do NOT decide — record only)

- **D3 (task brief):** Recovery — is the HTML book shell-reference only (as built, yes)?
- **D4 (task brief):** TCS Web Companion — Template 3 (hardened) still the pick for its first screen, or trim the hardening half for v1?
- **H1 background:** maskable PWA icons — BrandZoom blue (`#0B5CFF`) or the icon's own dark slate?
- **WEB-CI-2 Node major:** `setup-node` pinned to 20 or 22?
- **PR-H1 vs PR-W7:** fold the favicon into the icon-regeneration PR or stand alone?

## What cannot be verified from code (needs a run / log / device)

- PWA install/offline behaviour — needs `flutter build web` + a browser/device check; the service worker lives inside generated `flutter_bootstrap.js`.
- Whether the installed PWA actually shows the Flutter logo vs the app icon on a real home screen (H1's device proof).
- Viewport fix visually (W2) — code is correct, render is unconfirmed.
- Whether a strict `script-src 'self'` meta-CSP is compatible with the generated bootstrap — needs `flutter build web` + browser run.
- What html-validate actually flags on the Flutter shell (esp. the `$FLUTTER_BASE_HREF` placeholder) — needs a real html-validate run to tune the config.
- Dead-emulator probe behaviour end-to-end (clean exit 1 + message, no vacuous passes) — needs one stopped-emulator run; code reads correct, run is the proof.
- Whether the firebase 13 / rules-unit-testing 6 matrix is green on a live emulator at `1226aec` — needs a CI or local emulator run.
- Which Node version CI actually runs today — needs a CI log read (no `setup-node` pin).
- Whether `npx -y firebase-tools` currently resolves to a CLI version compatible with the matrix — needs a CI run.
- Whether any moderator claim has ever actually been issued via `set_moderator_claim.mjs` — operational history, not code.
- Web-shell render behaviour (PWA install prompt, theme-color, viewport scaling) — needs `flutter build web` + a browser/device check; static files read clean.
- Web icon artwork vs app icon — checked visually by Track A and re-verified by the coordinator from the image bytes (see H1); the on-device install appearance is still unconfirmed.
- Emulator/CI Node items from the dedup doc — unchanged.

## Dedup and scope notes

- Read first and not re-audited: `adversarial-audit-2026-12-04.md`, `supplementary-audit-web-node-2026-12-04.md`, `dart-flutter-10pack-audit-2026-12-04.md`, `git-cicd-10pack-audit-2026-12-04.md`, `qa-10pack-audit-2026-12-04.md`. D1–D4 wiring is complete (all four merged; main `1226aec`) — out of scope. PR #85 (this handbook, updated in place; branch `docs/handbooks-web-2026-12-04`, head `6a59ffb`, draft, OPEN) joins the queue like the other handbook PRs — not touched.
- Track A note (not ranked, no plan): no CI step validates `web/index.html` / `web/manifest.json` (e.g. JSON validity, name ≠ package name). Track B filed this as WEB-CI-1 above, so it is covered.
- Track B line-number correction recorded in WEB-CI-2: "Show toolchain" is at workflow `:41-46`, not `:48-53` as Track B's report states.
- Handbook-note status: the HTML/CSS/JS notes themselves were rewritten in place (488 → 1,148 lines) when the 10-pack landed; no further notes change is proposed by this audit.
- Open handbook PRs at close (all Glenn's call): #85 (TS/Node + HTML/CSS/JS), #98 (Dart/Flutter), #101 (Git/CI-CD), #102 (Testing/QA), #103 (React/Tailwind). Device-gated #54 (SQLCipher) and #56 (manifest) remain open; #4 (SOS draft) is never merged.
