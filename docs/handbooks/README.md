# Web Handbooks (Dec 2026)

Reference sets handed over by Glenn, 4 Dec 2026. Keep in repo so any agent working the web pages and Node API surface can read the same source.

- `ts_node_master_handbook_all_4_packs_22_36th.pdf` — TypeScript/Node master set, all 4 packs (TS core, Node LTS runtime, backend APIs/Zod/tooling, capstone)
- `html_css_js_master_handbook_all_4_packs_20_n0zf.pdf` — HTML/CSS/JS master set, all 4 packs (semantic HTML/forms/a11y, CSS layout, vanilla JS ES2024+, capstone)

Fit call: the zero-framework HTML/CSS/JS stack is complete with no build step — plain HTML + Tailwind beats React for simple static pages (see the React/Tailwind notes). Hono is the pick for any Node API surface.

Working notes (tuned to this repo): `~/workspace/research_notes/ts-node-master-handbook-notes.md` and `~/workspace/research_notes/html-css-js-master-handbook-notes.md` on Phoenix's side.

## Update — HTML/CSS/JS 10-Pack (Dec 2026)

The HTML/CSS/JS 4-pack PDF (833,641 bytes) has been swapped for the HTML/CSS/JS Complete 10-Pack Masterbook (`html_css_js_complete_masterbook_0_j1hh.pdf`, 17 pp). The TypeScript/Node PDF is untouched (737,317 bytes). Packs 1–3 reproduced VERBATIM (same sections, code blocks, diagrams; footers still read "Pack n of 4"), including the Pack 3 cover-line glitch "Async &WriteStorage" — still present, unfixed by the reprint. Packs 4–9 NEW: 4 @layer, Nesting, Popovers & @starting-style; 5 Web Components & Shadow DOM; 6 Offline Web — IndexedDB, Web Workers, OPFS & Service Workers; 7 Constraint Validation, FormData, Observers & View Transitions; 8 Canvas 2D (HiDPI), Inline SVG, Web Audio API & Browser I/O; 9 Web Security (XSS, CSP, CORS), DevTools Profiling & CI. Pack 10 revised gallery (first in file order): 4 blueprints rewritten (A Semantic Shell + @layer CSS; B Portable Web Component Widget; C Offline-First PWA & Worker Engine; D Hardened Canvas/Audio Web Tool); 23-row strict-superset decoder — all 13 original rows preserved + 10 new, verified row-by-row, no regression; 3 prompt templates rewritten (Template 3 is now "Hardened Offline Vanilla ES Module App" — Worker + IndexedDB/OPFS + strict CSP + html-validate + Playwright); Top 8 Golden Rules revised (rules 1, 3, 4 kept; 2 merged with flat-specificity; 5 expanded with CSP; 6 kept; 7 replaced — delegate events → "Keep Main Thread Free"; 8 replaced — delegate events → "Verify Before Shipping").

Fit correction — the 4-pack notes' Recovery fit claim is WRONG as built. Recovery's web surface is the stock Flutter shell only (web/index.html = flutter_bootstrap.js loader + manifest + theme-color #0B5CFF); zero hand-written JS/CSS in the repo. The rendered UI is Dart/Flutter, so Packs 1–3 do not touch it — only the shell HTML + web/manifest.json are HTML. The book's Recovery value is shell hygiene + future plain-HTML pages. Pack 6's Service Worker angle does NOT transfer (Flutter generates its own service worker at build time).

Decisions for Glenn: D3 Recovery — is the HTML book shell-reference only (as built, yes); D4 TCS Web Companion — Template 3 (hardened) still the pick for its first screen, or trim the hardening half for v1.

Working notes: ~/workspace/research_notes/html-css-js-master-handbook-notes.md (488 → 1,148 lines) on Phoenix's side.
