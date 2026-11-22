# Lessons Learned — The Mistake Ledger
## Purpose: never pay the same debugging tax twice.
## Format: Symptom → Root cause → Fix → **Prevention rule (the law)**.
## Update this file the moment we trip over anything. AGENTS.md points here.

---

## L21 — The rules said "permitted", so the shell got used every 5 seconds (Sep 30, 2026)

- **What happened:** the UI/UX program's final days were spent far longer on
  round-trips than on work. The pattern was visible in the transcript: a
  `read`, then a `grep`, then a `flutter analyze` or an `adb` probe, then
  `sleep`, then another probe — every few minutes, for hours. The user's
  assessment: this plan should not have taken three days, and they should not
  have to sit at their laptop watching it. They were right.
- **Root cause — and this is the part that matters: it was not a discipline
  failure, it was a *documentation* failure.** Three separate documents
  granted unconditional permission, and only one narrow paragraph anywhere
  forbade it:
  - `AGENTS.md`'s own auto-doc workflow said *"After **every** code or
    blueprint change the agent MUST… run this sequence"* with
    `flutter analyze` and `flutter test` in the list. That is a standing order
    to shell out after every single edit.
  - `CLAUDE.md`: analyze/test "are permitted and **expected** as code-quality
    gates" — with no cadence attached, which reads as licence, not as a
    closing step.
  - `RULES.md`: "Your gates are `flutter pub get`, `flutter analyze`, and
    `flutter test`", plus "no feature is done until…" — a *per-feature* rule.
  - `blueprints/SPRINT_PLAN.md`: "Run `flutter analyze` **after each task** to
    verify." Literal instruction to do the expensive thing, per task.
  - `.opencode/agents/debugger.md`: "After proposing, run `flutter analyze` to
    verify the fix compiles." An agent instructed to verify each fix.
  Meanwhile the no-shell rule existed, but it sat *below* the permission lines
  in `SESSION_HANDOFF.md` and was phrased as an override — which is a weaker
  device than being the first thing read. Rules that must be read *around*
  other rules will eventually be read around.
- **Fix:** restructured so cadence is attached to every grant of permission,
  and so the ban is a routing table rather than an exhortation:
  - `AGENTS.md` "SHELL DISCIPLINE" is now a hard gate with an intent→tool
    table (read/grep/edit/write for working; *nothing* for "does it compile"),
    the three named traps, and the instruction that a plan needing mid-flight
    verification is a plan to *report as blocked*, not to shell out on.
  - The per-change auto-doc list and the per-plan verification list are now two
    separate sections. Docs per change; gates once.
  - `CLAUDE.md`, `RULES.md`, `CONTRIBUTING.md`, `README.md`,
    `SESSION_HANDOFF.md`, `UI-UX-themes-plan.md`, `SPRINT_PLAN.md`,
    `.opencode/commands/{verify,commit}.md` and
    `.opencode/agents/{debugger,a11y-auditor,test-runner}.md` were all swept
    and relabelled as end-of-plan.
- **The two arguments that actually closed it,** because they are the reason
  this recurred four times: (1) the analyzer **cannot see the class of bug this
  project has** — a colour-slot typo, a wrong string, two widgets colliding in
  a fixed box all pass a clean analyze; and (2) each run costs 20–90s and
  **goes stale with the very next edit**, so a mid-plan result is not just
  wasteful, it is misleading. Neither argument is about the user's preference.
- **Law:** **when a rule is repeatedly violated, suspect the rule before the
  behaviour.** Grep the whole repo for every document that touches the tool in
  question, and fix *all* of them in one pass — because a single surviving
  "permitted" line is enough to license the old habit, and a future session
  will find it and reasonably follow it. Permission and cadence must be written
  together or not at all. And put the prohibition **first**, not as an
  override of something above it.

## L22 — Two Stack children in a fixed box can collide with no error at all (Sep 30, 2026)

- **What happened:** on a real B160V at 2.0× system text scale, the empty-state
  `SkyCrown` rendered the centred prompt "Plant your first star — name your
  sky" wrapping to two lines, and the bottom-left sky name "Your Constellation"
  painted straight through it. Unmistakable on screen; the two words overlapped.
- **Root cause:** `SkyCrown` pins `height: 150` and stacks its content. With no
  stars, the centred prompt renders *and* the `Positioned` bottom-left
  `skyName` renders — two independent `Stack` children that cannot see each
  other. On the dashboard the caller passes the fallback
  (`skyName: ref.watch(skyNameProvider) ?? 'Your Constellation'`,
  `dashboard_screen.dart:944`), so the label is never empty and the collision
  always happens at large text scales.
- **The part that generalises: no `RenderFlex` ever overflowed.** A
  `RenderFlex` overflow is loud — yellow/black stripes and a thrown
  `FlutterError`. Two positioned siblings landing on the same pixels is
  *silent*. The 3×2×4×3 matrix test that already covers `SkyCrown` at 2.0× was
  **green**, because the matrix asserts on `tester.takeException()` and there is
  no exception to take. The matrix was not missing a case; it was asserting the
  wrong *kind* of thing. A device screenshot found in about a minute what the
  whole matrix could not.
- **Fix:** don't render the bottom-left name until there is a sky to name —
  `if (hasStars)`, mirroring the existing `if (hasStars)` on the star count.
  The empty state then shows only the centred prompt, and the fallback name is
  not shown to anyone as though it were real.
- **Law:** **overflow tests catch overflow, not collision.** For any
  fixed-height box with multiple children, assert the *outcome* — non-empty
  `find.text` for mutually exclusive copy, and rect-intersection checks — not
  the absence of an exception. A widget test that only asserts
  `takeException()` is decoration: it is green precisely when the two things
  you care about cannot collide.

**Corollary, and the reason this was only found late:** a green host suite is
not evidence about a *pinned box with positioned children*. Those need a
rendered check, and until a device is in hand, the honest move is to say so
rather than let "292 passing" imply coverage it does not provide.

## L23 — `$ref.watch(x).y` is valid Dart that renders a literal (Sep 30, 2026)

- **What shipped:** the app bar on the dashboard read
  **"Welcome, DashboardScree…"** — truncated, and lengthening as the user
  raised the text scale. It reached the B160V, a clean install on a Moto G, and
  every screenshot taken in between.
- **Root cause:** one missing pair of braces.
  ```dart
  Text('Welcome, $ref.watch(dashboardDataProvider).username')
  ```
  Dart's `$identifier` interpolation substitutes **only the identifier**. The
  `.watch(dashboardDataProvider).username` after it is ordinary literal text, so
  the title rendered as
  `"Welcome, " + ref.toString() + ".watch(dashboardDataProvider).username"`.
  `ref` is the Riverpod `WidgetRef`, whose `toString` is the enclosing widget —
  hence "DashboardScreen…", and hence the truncation growing from
  "DashboardScree…" at 1.0x to "Dashboar…" at 2.0x. The provider was **never
  consulted**; the title could not have shown the user's name at any point.
- **Why nothing caught it, which is the entire point:**
  - `flutter analyze` was **clean**. It is valid Dart — just not the string
    anyone meant. The analyzer checks types and syntax, never intent.
  - The colour gate never reads strings. The invariant gate never read
    strings. Both were structurally incapable of it.
  - No test asserted the app bar title.
  - It is the single most visible piece of text in the app, and it survived a
    292-test suite, a 3x2x4x3 theme matrix, and an entire UI/UX program.
- **The reasoning trap, worth naming:** I first reported this as *stale data on
  that device* — someone had typed "DashboardScreen" into the onboarding alias
  field. The evidence for that was plausible (only one write site for the
  field, and it feeds straight from a text box). It was **wrong**, and the thing
  that disproved it was a clean install reproducing it. **A conclusion that
  depends on "this device is weird" must be tested by removing the weirdness,
  not argued for.** One grep — `$ref.` across `lib/` — would have found it in
  seconds; I had grep available and reached for a story instead.
- **Fix:** `'Welcome, ${ref.watch(dashboardDataProvider).username}'`.
- **Fix, structurally:** invariant 7 in `tools/verify_invariants.py` now fails
  the build on `$identifier.` inside any string literal in `lib/`, because that
  pattern is a missing brace essentially always.
- **Law:** **a gate that only covers what you already know will keep passing
  while the app is visibly wrong.** When a real user-visible bug appears, ask
  what class it belongs to, and if nothing enforces that class, add the
  enforcement before moving on. And when something looks like bad data, try
  reproducing it clean before concluding — "the device is weird" is a hypothesis,
  not a finding.

---

## L24 — Two zoom states that never talk: the slider moves, the sky slides (Oct 2026)

- **What testers reported:** dragging the constellation zoom slider "slid the
  stars to the right" instead of zooming. Separately, the dashboard's **"In
  progress now"** card showed meetings from across Minnesota during a 2-mile
  search, and the meeting map rotated when the user only meant to zoom.
- **Root cause 1 — the constellation had two owners.** The parent
  (`_ConstellationScreenState._zoom`) and the child
  (`_ConstellationCanvasState._zoomController`) each held a zoom. The slider wrote
  to the child's `AnimationController.value`, which (a) lived **outside** the
  `AnimatedBuilder` that repainted the canvas, so the thumb and the stars were
  rendered from two different values, and (b) never called `onZoomChanged`, so
  the parent's `_zoom` stayed at 1.0 forever. The `AnimationController` was also
  never *animated* — its 200 ms duration was dead weight on a value that was only
  ever assigned. Net effect: stars scaled about a fixed centre while the control
  moved independently, which reads as panning.
- **Root cause 2 — the radius was a screen-local field.** `_radiusMi` lived on
  `MeetingMapScreen`, was never persisted, and was invisible to the dashboard.
  The dashboard therefore invented its own 25/50/100 km tiers in
  `applyRadiusTiers`, and its fall-through branch returned the **entire** input
  list when nothing was nearby. So the card either ignored the requested radius
  or, worse, showed everything. "It shows all the meetings" was literally the
  code.
- **Root cause 3 — flutter_map rotates by default.** `MapOptions` declared no
  `interactionOptions`, so the default `InteractiveFlag.all` left the two-finger
  twist gesture enabled. On a phone that gesture competes with pinch-zoom, so a
  zoom that drifted sideways became a rotation. A `_mapController.rotate(0)` call
  existed but only fired from a manual button, so it could not keep up with a
  live gesture.
- **Why no gate caught any of it:** all three are *wiring and value* bugs, not
  type errors. `flutter analyze` was clean. The colour and invariant gates read
  neither widget state nor gesture flags. This is the **same** shape as L23 —
  the analyzer can only see types, and every real bug in this repo has been
  above the type level.
- **Fixes, and the pattern behind them:** one owner per value.
  - Constellation: zoom is now a plain `double` in state, written only through
    `_setZoom()`, which repaints canvas and slider together and notifies the
    parent on gesture *end* (not every frame).
  - Radius: promoted to persisted shared state — `radiusMiles` on
    `MeetingRadiusState`, written via `setRadiusMiles`, read by both the map
    slider and the dashboard. `applyRadiusTiers` now filters to the actual
    requested radius and returns an **empty** list plus a "widen the radius"
    hint instead of silently falling back to statewide.
  - Map: explicit `interactionOptions` with
    `flags: InteractiveFlag.all & ~InteractiveFlag.rotate` and
    `CursorKeyboardRotationOptions.disabled()`.
- **Law:** **before adding a second copy of a value, ask who owns the first.**
  Two `State` objects in a parent/child pair, or a widget field standing in for a
  user preference, is the defect — not the missing sync code you'd add to patch
  it. And a fallback branch that returns *everything* when a filter finds
  nothing is never a fallback; it is a bug that hides behind a success state.
  For gesture flags, always set them explicitly: library defaults are chosen for
  the general case, not yours.

---

### L1 · PowerShell 5.1 UTF-8 mojibake
- **Symptom:** emoji/·/— turned into `Ã°Å¸` garbage in shipped files.
- **Root cause:** `Get-Content | Set-Content` round-trips decode ANSI.
- **Fix:** rewrote files via tools with explicit utf-8.
- **Law:** never round-trip source through PowerShell cmdlets; use file
  tools or Python `io.open(..., encoding='utf-8', newline='\n')`.

### L2 · Haversine fed raw degrees to cos()
- **Symptom:** map radius filter silently wrong (Mpls–StP computed 11 km,
  truth 14). Old test passed because local ordering survived the error.
- **Root cause:** only dLat/dLng got `_rad()`; lat1/lat2 went into cos() raw.
- **Fix:** `_rad()` everywhere + known-distance regression tests.
- **Law:** geo math gets unit tests against real city pairs, not just
  ordering assertions.

### L3 · AnimationController default bounds 0..1 ate the zoom
- **Symptom:** constellation slider/pinch did nothing.
- **Root cause:** controller used as a 1..3 value holder without
  `unbounded`; every write clamped to 1.0.
- **Fix:** `AnimationController.unbounded`.
- **Law:** controllers that hold VALUES (not progress) must be unbounded;
  controllers holding progress need explicit Tween mapping — pick one and
  say which in a comment.

### L4 · SingleTickerProviderStateMixin with two controllers
- **Symptom:** red error screen on Constellation ("multiple tickers").
- **Root cause:** mixin contract is one ticker; we created two controllers.
- **Fix:** `TickerProviderStateMixin`.
- **Law:** >1 AnimationController in a State ⇒ TickerProviderStateMixin,
  full stop.

### L5 · Four fabricated model URLs shipped to production UI
- **Symptom:** every GGUF download failed ("try again later").
- **Root cause:** research-phase URLs never checked: one case-mismatched
  filename (HF is case-sensitive), two repos that simply don't exist.
- **Fix:** verified live via HF API; corrected; errors now surface raw.
- **Law:** NO external URL ships unverified. Data-driven resources get
  `tools/verify_resources.py` (build gate) + runtime link-health flags.

### L6 · Missing INTERNET permission in main manifest
- **Symptom:** (latent) all network dead in release builds only.
- **Root cause:** debug/profile manifests auto-inject INTERNET; main didn't.
- **Fix:** added to `android/app/src/main/AndroidManifest.xml`.
- **Law:** any permission debug uses must be declared in main unless it is
  genuinely debug-only. Test release manifests before release builds.

### L7 · Computed-but-never-stored location
- **Symptom:** "live location doesn't work" while the debug chip looked
  healthy — user pin invisible, recenter hit fallback city.
- **Root cause:** `_resolveLocation()` returned coords that were passed on
  but never written into `_currentPosition`; downstream readers saw null.
- **Fix:** store the fix at the boundary; recenter forces fresh fixes.
- **Law:** when a value drives multiple consumers, store it once at the
  boundary — don't pipe return values past the state that owns them.

### L8 · Spread operator used as a statement
- **Symptom:** 133-error syntax cascade after an edit.
- **Root cause:** wrote `if (x) ...[ ... ]` — collection spread inside a
  statement block (legal only inside collection literals).
- **Fix:** plain `if (x) { ... }` block.
- **Law:** after ANY mechanical code transformation, analyze immediately —
  never stack edits on a broken tree.

### L9 · Hardcoded LAN endpoint without checking the machine
- **Symptom:** Ollama default "fixed" to 11434; user's fleet runs
  `OLLAMA_HOST=0.0.0.0:11450` because Windows blocks 11434.
- **Root cause:** assumed the default port instead of inspecting env.
- **Fix:** checked `GetEnvironmentVariable('OLLAMA_HOST')`, set 11450 with
  an explanatory comment.
- **Law:** environment-specific values get VERIFIED on the machine before
  being changed — read the system, then edit.

### L10 · Docs promised what code didn't do
- **Symptom:** four docs claimed milestone Sparks were cap-exempt; the cap
  tapered every reward type.
- **Root cause:** spec drift during rapid feature adds; nobody re-checked
  claims against implementation.
- **Fix:** implemented exemption + economy test suite pinning the laws.
- **Law:** every economy/safety claim in docs needs a host test that fails
  if the code stops matching. Docs are contracts.

### L11 · compute() isolate vs typed objects
- **Symptom:** TSML JSON parse via compute() crashed serializing typed
  Meeting results back.
- **Root cause:** isolate message passing needs sendable types.
- **Fix:** reverted to direct parse (fast enough at ~2 MB).
- **Law:** isolates exchange primitives/maps only, or use documented
  entrypoints — verify payload serializability before reaching for compute.

### L12 · Tests that can't fail for the right reason
- **Symptom:** sortByDistance "failure" that was really my fixture giving
  three cities identical coordinates (all distances 0 → stable sort).
- **Root cause:** lazy helper defaulted shared fields across fixtures.
- **Fix:** distinct per-city coordinates + known-pair distance assertions.
- **Law:** fixtures must vary every field under test; a passing test proves
  nothing if its inputs are degenerate.

### L13 · SQLCipher native-assets experiment (historical)
- **Symptom:** libsqlite3.so missing from device builds.
- **Law:** pinned line stays (`sqlite3 ^2.9.4` + `sqlcipher_flutter_libs
  0.6.8`); sqlite3mc hooks experiment is a dead end; migration path is
  sqlite3 3.x native cipher. See RULES.md.

### L14 · TF has no Python 3.14 wheels
- **Law:** train only inside `.venv-tf` (Python 3.12 via uv). See RULES.md.

### L15 ? The ledger's own law broken by its author
- **Symptom:** two screens corrupted after a "quick" PowerShell string replace.
- **Root cause:** used Get-Content | Set-Content on UTF-8 Dart sources ?
  the exact L1 mistake, minutes after writing this ledger.
- **Fix:** restored from last clean commit; redid edits with file tools.
- **Law:** there are NO quick exceptions to L1. Not even one-line replaces.
  File tools or Python io.open, always.

### L16 · Midnight reset race skews Sparks
- **Symptom:** `getDailyStepsAsync()` returned stale `daily_steps_v1` when app was killed at midnight and reopened — milestones double-awarded before `_resetDailyStepsIfNewDay` ran.
- **Root cause:** `initialize()` called reset once, but direct `getDailyStepsAsync()` readers bypassed it.
- **Fix:** `await _resetDailyStepsIfNewDay()` at top of `getDailyStepsAsync()` (`lib/services/step_counter_service.dart:101`). Added `logWalkManualFallback` 7 Sparks capped for accessibility (wheelchair/limited mobility) vs 15 exempt when verified.
- **Law:** any "daily" counter must reset at every read boundary, not just at boot — test the midnight crossing with a fake clock.

### L17 · TFLite forceKeywordOnly evaporates on restart
- **Symptom:** low-RAM device fell back to keywords, then on next launch retried TFLite and failed again — silent flap, no user signal.
- **Root cause:** static `forceKeywordOnly` never persisted; `loadModel()` respected in-memory flag only (`lib/services/coach_tflite_intent_service.dart:33`).
- **Fix:** persist to `coach_tflite_force_keyword_v1` via `SharedPreferences`; `loadModel()` now reads prefs before deciding; `setForceKeywordOnly()` is the only writer plus `debugPrint` one-time notice; goldens harness `test/intent_goldens.jsonl` + `test/intent_goldens_test.dart` pins ≥75% keyword accuracy and encode contract `sentenceLen 64`.
- **Law:** any "fallback" flag that changes behavior must survive restart (prefs) and be observable (log/toast), plus a goldens file that fails if vocab/labels drift.

### L18 · Trusting outside AI recommendations without device evidence
- **Symptom:** Gemini recommended PowerSync for feed sync and `sqlite3mc` hooks for encryption as "2026 standard" — both would have introduced vendor lock-in + shipped-`libsqlite3.so` regression we already survived (L13).
- **Root cause:** external models hallucinate ease/currency; they haven't seen our fleet (Blu View 5 3 GB, Moto G 2025 4–8 GB) or our `AGENTS.md` hard-won gotchas.
- **Fix:** verify every external recommendation against code truth (`file:line`) + device fleet + `blueprints/Gemini_Diagnosis_Response.md` pushback matrix; reject PowerSync (no backend, alias-only) and `sqlite3mc` (contradicts L13, breaks existing encrypted DBs) with evidence; keep `sqlcipher_flutter_libs` pin until `sqlite3 3.x` native cipher.
- **Law:** outside advice is hypothesis until validated against `lib/` and fleet. Document accept/modify/reject with evidence in `Gemini_Diagnosis_Response.md` before patching.

## L14 — Layouts that clip their own content are bugs, not polish (Sep 28, 2026)

- **What happened:** Phase 8 of the UI/UX program extracted the dashboard view
  layer. A test that rendered `ToolCard` inside a grid cell sized to the real
  `childAspectRatio: 1.35` showed it overflowing at **every** text scale: 6px at
  1.0, 34px at 1.5, 61px at 2.0. The toolbox grid was already clipping on
  default text settings for longer labels. Two more defects surfaced the same
  way: the meeting card rendered "No meetings in the next 6 hours" while the
  cache was still loading (`FutureBuilder` + `snapshot.data ?? const []`), and
  hiding every tool collapsed the grid with no explanation and no way back.
- **Root cause:** visual state was only ever verified by reading code. A
  `FutureBuilder` default and a fixed `childAspectRatio` both *look* correct
  in source. Nothing asserted what the user actually sees.
- **Fix:** `Flexible` + `FittedBox(scaleDown)` around the card's copy block (a
  no-op at scale 1.0). `MeetingSpotlight` now separates waiting / error /
  empty. `ToolGrid` renders a real empty state with "Restore all".
- **Law:** **when a layout pins a size, a widget test must assert it at more
  than one text scale.** And when a widget derives "there is no data" from a
  nullable future, that is a state machine, so test waiting, error, and empty
  as three different outcomes. Deferring a state distinction to a `?? []`
  default is how a user gets told there is nothing happening when the app just
  has not looked yet.

## L19 — A curated `Semantics` label is CONCATENATED with the child's own text (Sep 30, 2026)

- **What happened:** Phase 12 of the UI/UX program added semantics coverage for
  the dashboard. Dumping the real semantics tree (rather than trusting
  `find.bySemanticsLabel`) showed `ToolCard`'s node label as
  `"Meeting Finder. Live and upcoming\nMeeting Finder\nLive and upcoming"`, and
  `SosTile` producing a curated node *plus* a redundant child node with the
  same words. Every SOS destination and every tool card was being announced
  **twice** by a screen reader.
- **Root cause:** `Semantics(label: ...)` annotates rather than replaces. The
  child `Text` widgets keep their own nodes, and the label is merged with them
  unless the wrapper sets `excludeSemantics: true`. It reads like a rename and
  behaves like an append.
- **Fix:** `excludeSemantics: true` on `SosTile`, `ToolCard`,
  `SupportLinkRow` and `SkyCrown` — each of which now repeats `onTap` on the
  wrapper, because excluding the child also drops its action and a button with
  a role but no action is worse than no button at all.
- **The trap, and the law:** `CompanionSection` was deliberately NOT changed.
  Its subtree contains `RecoveryPetCard`, which holds an `InkWell` plus two
  real buttons (check in, walk). Excluding those semantics would make daily
  care actions **unreachable**. It keeps a duplicated announcement instead.
- **Law:** **when you add `excludeSemantics: true`, you must re-supply every
  action, label, and state the child was carrying — and never apply it to a
  subtree that contains interactive controls.** A duplicated announcement is an
  annoyance; an unreachable action is a safety regression. Prefer the lesser
  defect, and pin the decision with a test so nobody "fixes" it backwards.

## L20 — `find.bySemanticsLabel` does not read the semantics tree (Sep 30, 2026)

- **What happened:** every `bySemanticsLabel` assertion in the new Phase 12
  tests found **zero** widgets, even though a tree dump proved a node with
  exactly that label existed. Nine tests failed for a reason that had nothing
  to do with the widgets under test.
- **Root cause:** the finder inspects
  `element.renderObject.debugSemantics` — the config on a *render object* —
  not the assembled `SemanticsNode` tree. When an annotation is merged into a
  child node (see L19), the render object's own `debugSemantics` is not the
  label a screen reader receives. The two are genuinely different things, and
  only the second is the user-facing truth.
- **Fix:** walk the tree instead, the way `flutter_test` does internally
  (`finders.dart`):
  `tester.binding.renderViews`' `owner!.semanticsOwner!.rootSemanticsNode!`,
  then recurse over `visitChildren` and match on `node.label`. **Getting the
  owner right is the whole trap**, and the two obvious answers are both wrong:
  - `binding.rootPipelineOwner.semanticsOwner` is **null** in a widget test.
    Modern Flutter hangs each `View`'s own `PipelineOwner` off the root, and
    *that* is the one holding the `SemanticsOwner`. Cost: every test in the
    file failed with "Null check operator used on a null value" (12 failures)
    while the widgets and the labels were entirely correct.
  - `binding.pipelineOwner` *works* but is a **separate legacy instance**, not
    an alias for the root. It is the expression the framework's own docs
    recommended for years, which is exactly what makes it dangerous — it works
    by accident and the deprecation is the only warning you get.

  This is the third time in this project that the "obvious" API was wrong and
  only reading the SDK source settled it (`AsyncSnapshot` has no `.data()`
  ctor; `SemanticsNode` has no `hasAction`; `PipelineOwner` has no `pipelineOwner`
  getter). **Read `flutter_test/lib/src/finders.dart` before hand-rolling
  anything against the test framework** — it is the reference implementation.
  Related API traps found in the same pass: `SemanticsNode.hasFlag` is
  deprecated (use `node.flagsCollection.<flag>`), `flagsCollection.isEnabled`
  is a `Tristate` rather than a `bool`, and `rootSemanticsNode` is literally
  `_nodes[0]`, so it throws rather than returning null on an empty tree.
- **Law:** **a test that asserts accessibility must read the same tree the
  platform does.** A finder that returns zero matches is not evidence that a
  label is missing — it may be evidence the finder is looking in the wrong
  place. Dump the tree before concluding anything, and dispose the
  `SemanticsHandle` with try/finally (`addTearDown` is too late; the check runs
  before tearDowns). And when a whole test file fails identically, suspect the
  harness before suspecting twelve widgets at once: one wrong accessor produced
  twelve separate-looking failures.

---

## L25 — Blinding device verification to scaled screenshots cost ~10 wasted probes (Oct 2026)

- **What happened:** verifying the four tester fixes on the B160V burned roughly
  ten screenshot/tap round-trips that accomplished nothing. Taps at
  `input tap 120 665` and similar simply did not land, and the app looked
  identical after each one, so each failure looked like "the fix didn't work"
  when in fact the tap had never reached the widget.
- **Root cause — two separate mistakes, both about not reading the screen's real
  geometry.** First: `adb exec-out screencap -p > file` through PowerShell
  **silently corrupted the PNG** (ANSI/CRLF mangling); `PIL` then raised
  `UnidentifiedImageError`, which reads like a bad capture rather than a bad
  redirect. Second, and worse: the images I was reasoning over had been
  *downscaled to 322 px wide for reading*, and I was then tapping in
  **scaled coordinates against a 720x1612 device**. Every tap was landing
  roughly 2.2x off target. I "fixed" this by guessing new coordinates several
  times instead of measuring once.
- **Prevention rule (the law):** *never reason about a screenshot you resized,
  and never tap in the coordinate space of a resized image.*
  1. `adb shell screencap -p /sdcard/x.png` then `adb pull` — **never**
     `exec-out` with a PowerShell `>` redirect.
  2. Resize **only a second copy** for viewing; tap in **device pixels**.
  3. Before the first tap, get the real geometry once:
     `adb shell wm size` and `adb shell wm density`. Scale factor is
     `device_width / resized_width`. Do this once per device, not per tap.
  4. When a tap produces no change, the correct next step is to **measure the
     target** (`uiautomator dump` + read `bounds`) or to navigate by a route you
     have confirmed in code — **not** to try another coordinate. I burned four
     probes on guessed taps that a single `wm size` would have prevented.
  5. `uiautomator dump` puts the whole tree on **one line**, so `grep` truncates
     it and inline `python -c` through PowerShell mangles the regex (again, see
     the PowerShell rule). Read bounds with a small `.py` file, not a shell one-liner.
- **Bonus finding, worth keeping:** a fresh profile's constellation is empty, and
  **mood check-ins do not create stars** — they only award sparks and bond. Stars
  come from walks (500 pedometer steps), 12-Step progress, trial wins, and goals.
  I initially read "3 check-ins, +5 sparks, sky still empty" as a bug. It is
  correct behaviour, and `constellation_service.dart` is the file that proves it.
  *A surprising empty state is a reason to read the service that owns it, not to
  file a bug.* The empty state does have a **"Begin My Path"** button that writes
  a milestone star directly — that is the fast way to get a seeded sky, and it
  is far more reliable than trying to fake 500 pedometer steps.

---

## L26 — I never asserted the app was in the foreground, and spent two rounds tapping a file manager (Oct 2026)

- **What happened:** continuing L25's device work, I wrote a script whose first
  act was `input keyevent 4` to "clear a leftover dialog". On a pushed route
  that walks *past* the app root, out to the launcher. Every subsequent tap then
  landed on whatever was behind the app. The result: a full round of
  "zoom slider" taps whose only visible effect was scrolling **X-plore**, a file
  manager. The file sizes looked plausible (two alternating values), so the run
  *appeared* to work. Only reading the screenshot caught it.
- **Root cause — I treated the app being foreground as an assumption rather than
  a precondition.** Each individual step was correct; the *sequence* had no
  invariant. Three compounding causes:
  1. A bare `back` is not a navigation tool, it is an assertion that the current
     screen has a parent. On a pushed route it does not.
  2. I never read the foreground activity, so I had no way to know the app had
     left. `am start` returns `Status: timeout` for this app because the splash
     alone runs ~12 s — which I had already learned *looks* like failure and
     isn't, so I had stopped paying attention to that signal entirely.
  3. PNG byte size was being used as an oracle. It is a **noisy** oracle: an
     infinite twinkle animation changes every frame, so a real UI change and a
     random frame are nearly the same size. Two alternating values looked like a
     pattern; it was two screens.
- **Prevention rule (the law):** *assert the precondition before every
  interaction, and never use an indirect signal as evidence.*
  1. Before **every** tap, read the real resumed activity —
     `dumpsys activity activities | grep -m1 mResumedActivity` — and re-launch
     with `am start -n <pkg>/.MainActivity` if it is not ours. Wrap it in
     `guarded_tap()` so it is impossible to skip. This one function would have
     caught both lost rounds on the first tap.
  2. **No bare `back`.** Navigate with `am start` plus taps; when you must go
     back one known level, re-assert focus afterwards.
  3. `am start -n` with only `-a/-c` + a package argument **silently no-ops**
     here — it leaves you on the launcher and reports nothing. Always the
     explicit component.
  4. **PNG size is not an oracle** for "did the UI change". Use a dump, or read
     the image. A screenshot read costs nothing; a wrong conclusion costs a whole
     round.
  5. Also: the **Add Star FAB (x 478-692, down to y~1516) nearly touches the zoom
     track at y=1524**. A track tap at x=678 opens the FAB. Keep track taps
     clear of the FAB, and expect a surprising dialog when you do not.
  6. `uiautomator dump` returns **zero nodes** on the constellation screen: its
     4 s twinkle `AnimationController` never lets the window idle. That screen's
     geometry has to come from a native-resolution screencap — and because the
     capture is 1:1, a pixel read off it is a device pixel, which is the one
     place eyeballing a screenshot is sound.
- **Why this one matters more than L25:** L25 was a coordinate error, caught by
  looking. L26 was a *missing invariant* — I generated confident, plausible,
  entirely fictional evidence about the zoom control, and nearly wrote it up as a
  pass. A wrong measurement wastes time; **a confidently wrong one poisons the
  handoff**, which is the artefact the next session trusts.

---

## L27 — I obeyed the letter of the shell rule by making each call safe, and broke it entirely by making five of them (Oct 2026)

- **What happened:** continuing the device work above, I wrote a "batched"
  verification script, then wrote **five more scripts** after it. Every one was
  a separate Shell call. The user's response: *"why are you regressing back to
  shelling out again???!!!"*
- **Root cause — I built a tool that satisfied the rule's wording while
  violating its point.** `AGENTS.md` says queue the whole device checklist and
  do it once, in one pass, and names the trap exactly: *"One screenshot / one
  adb probe to see what's going on. Device work is end-of-plan verification like
  everything else."* I read that, and then wrote a `guarded_tap()` helper that
  asserts the foreground before each tap — and used it across five scripts.
  `guarded_tap` made each call *safe*. It did nothing about there being **one**
  call. I had confused "make this interaction robust" for "do this once", and
  then wrote L26 — a lesson about exactly this failure mode — and immediately
  repeated it. The rule was never ambiguous and never needed restating; I simply
  kept re-probing because blind-driving kept missing, and each miss read as
  "one more small fix" rather than as the fifth violation.
- **Prevention rule (the law):**
  1. **The unit of compliance is the plan, not the call.** One Shell block for
     all of: analyze, test, the Python gates, the device checklist, and the
     commit. "One more probe" is the exact sentence to distrust.
  2. **If the batched script misses, you have a bad plan, not a bad batch.**
     The correct response is to *stop and say so* — "I cannot verify this
     blind; it needs a human tap or a device that can produce real pedometer
     steps" — not to write the next script. Five scripts is a symptom; the
     honest move at script two is to report the blocker.
  3. **A safety wrapper is not a licence.** Wrapping a call in a guard, batching
     its internals, or automating it more carefully makes an *unauthorised* call
     look authorised. If the frequency is the thing being restricted, more
     cleverness per call is the wrong direction.
  4. Concretely, for blind device work: plan the pass so that it cannot need a
     second pass. Locate targets from *code* (semantics labels, measured
     `bounds`) in the same batch, and accept that some screens are
     unverifiable without a human. I would have saved four scripts by admitting
     onboarding could not be walked blind.
  5. When a plan turns out to need mid-flight verification, **that is the
     signal to stop and report a blocked item**, exactly as `AGENTS.md` says.
     I had that sentence in my instructions and still pushed through it five
     times.

---

## L28 — Two wrong tests in a row, and then a real bug (Oct 2026)

The zoom fix (§7a) came with a new invariant — *every star stays reachable at
every zoom* — and writing the test for it was harder than writing the fix. Both
first drafts were wrong, and the second draft's failure exposed a real bug in my
own implementation.

- **Draft 1 asserted the wrong thing.** It looped over pans and asserted that
  *some node* was inside the canvas. That is false by construction once the sky
  is larger than the canvas: the bounding box spans the canvas while every
  individual node sits outside it. 16 tests failed. The correct property is
  per-node *reachability* — there must **exist** a legal pan that brings node
  *i* on screen — which is a statement about the allowed pan range, obtained by
  asking the clamp to pin impossible pans to each end.
- **Draft 2 tested empty sky.** It asserted that "the grabbed point stays under
  the fingertip", but never placed a star under the finger, so it was asserting
  something about coordinates where there was no node at all. The test has to
  *solve* for the node that sits at the start focal point.
- **Draft 3 caught a genuine bug.** With the node correctly placed, the grabbed
  point drifted 120 px. `gesturePan` was missing a `basePan * k` term, so it
  double-counted a pan that was already in effect when the pinch began and the
  star slid out from under the user's finger. This is precisely the bug shape
  the new module exists to prevent, introduced in the fix for it.
- **The law:** *a test that fails immediately is usually testing the wrong
  property — read the failure before touching the code.* And when testing
  geometry, **solve for the input** rather than assuming where it is; a test
  that does not place its own subject under the instrument is measuring nothing.
  Keep the derivation next to the function, because the missing term looked like
  a harmless simplification.

---

## L29 — Byte-identical screenshots mean "nothing happened", not "it's broken" (Oct 30, 2026)

The most expensive mistake in this whole device-verification effort, and it cost
**three** full runs.

- **What happened:** I found a genuine defect on the LG B160V — the constellation
  zoom slider sat at `bottom: 12`, underneath the extended "Add Star" FAB, so
  roughly the right third of the track was covered and a tap meant to zoom opened
  the Add Star dialog instead. I fixed it (`bottom: 84`) and wrote a verification
  script. It reported: *"FAIL identical sizes -> the tap still is not reaching
  the slider."* So did the next script. Both were confidently reporting a
  regression in a fix that worked perfectly well.
- **Root cause: the installed APK predated the fix.** The taps landed in empty
  space because the slider had moved up by 147 px and the build on the device had
  not moved with it. Nothing was happening. But "nothing is happening" and "the
  control is broken" produce **the same screenshot evidence** — byte-identical
  PNGs. I treated the second reading as confirmation instead of as a coincidence
  that should have made me suspicious, and on run three it finally occurred to me
  to check `dumpsys package | grep versionCode`. It said `9`. The fix was in
  `main` at `10`.
- **The worst part:** I had written L25 — *never tap in a resized screenshot's
  coordinate space* — one session earlier, in almost exactly this shape. Reusing
  the old `y=1524` after a layout change is the L25 trap wearing a different hat,
  and I walked straight into it while documenting L25.
- **Prevention rule (the law):**
  1. **Byte equality is not a diagnosis.** Before concluding that a control is
     broken, confirm *the control moved*. For a slider that means reading the
     thumb's position out of the frame; for a FAB that means checking no dialog
     opened. Those are direct observations. File size is an indirect proxy that
     collapses two very different worlds into one.
  2. **A device script must assert its own preconditions.** Which build is
     installed, and is its `versionCode` the one under test, costs one
     `dumpsys` call. It would have caught this on run one. Never let a script
     report PASS/FAIL on a build it has not identified.
  3. **Re-measure after any layout change; a coordinate is only valid for the
     layout it was measured on.** My own lesson file said this. Layout changes
     invalidate every coordinate in the same pass, including ones for widgets the
     change did not touch.
  4. **Never leave a dialog open between runs.** The stale Add Star dialog left
     over from a measurement step swallowed every tap in the run after it. That is
     genuinely how the FAB overlap was discovered — a real bug found by accident,
     through a mistake, which is the least trustworthy way to find a bug.

---

## L30 — A 26-byte delta is an animation, not a state change (Oct 30, 2026)

- **What happened:** my verification script warned *"low zoom is not returning to
  the same render"* because two low-zoom screenshots differed by 26 bytes out of
  105140 — a quarter of a percent. Another pair differed by 26 bytes. I had
  built the whole pass on file size as a cheap proxy for "did the render change,"
  and the twinkle `AnimationController` makes that proxy unreliable in *both*
  directions: it invents differences where there is none, and it can mask real
  differences if the animation happens to land on the same phase twice.
- **Root cause:** using a noisy scalar as a proxy for a geometric question. The
  constellation screen runs an 80-star twinkling starfield on a 4 s cycle; any two
  frames are almost-but-not-quite identical. It is the same noise floor that makes
  `uiautomator` unusable on this screen (the window never idles, so every dump
  ends in `Broken pipe`).
- **Prevention rule (the law):** **when a screen has a running animation, assert
  on geometry, never on bytes.** Read the star's coordinates out of the frame, or
  the thumb's, or use a region that excludes the animated background. If the
  measurement has to be a byte count, first establish the noise floor — take two
  screenshots of a provably static state and measure how much they differ. A
  metric you have not calibrated is not a verdict.

---

## L31 — Seven false negatives in one session, all the same mistake (Oct 30, 2026)

The Moto G QA run produced seven confident wrong conclusions in a single
session. Seven. Every one had the identical shape, and it is the most expensive
pattern in this whole file — not because the bugs were subtle, but because the
wrongness was so confident.

- **What happened, in order.**
  1. Grepped `dumpsys package` for a permission string → reported
     `ACTIVITY_RECOGNITION: declared False`. It *is* declared, at
     `AndroidManifest.xml:6`. `dumpsys` never renders that string verbatim.
  2. Grepped `dumpsys` for a feature name → `step counter feature: ABSENT`. Same
     mistake again, twenty minutes later.
  3. Read SharedPreferences over an adb link that had already dropped → empty
     string, reported as "prefs are absent".
  4. Launched the app with `monkey` and never checked the output → never checked
     whether the app was even running, then read `NONE` logcat lines as "the app
     logged nothing".
  5. `run-as cat` on a **1.19 MB** file over that link, silently truncated, fell
     back to `head -c 4000`, parsed 20 keys out of the first 4 KB, found none of
     mine, and I wrote **FAIL** in the output. The key was in the file. It was in
     the *name census* I had already collected three lines above.
  6. Anchored a grep on `name="daily_steps_date_v1"` when the Android plugin
     prefixes every key with `flutter.` → `(absent)`.
  7. Wrote a value regex matching `<int>` but not `<long>` → `(absent)` for a key
     sitting right there.
- **The structural cause.** In cases 1–4 I used an instrument whose output format
  I had not established. In cases 5–7 I used an instrument whose *completeness* I
  had not established. Both are the same error: **I ran a probe, got a clean
  result, and reported the probe's output as a finding about the system.**
- **Prevention rule (the law):** *validate the instrument before believing the
  reading.* Concretely, before a probe's output may become a claim:
  - **Is it the right artifact?** Read the merged manifest file, not
    `dumpsys`. Read the DataStore/protobuf store, not the legacy XML, if the
    plugin version moved. In case 5 I read 4 KB of a megabyte and never noticed.
  - **Is it the right key name?** Confirm the plugin's prefix and storage format
    (shared_preferences prefixes with `flutter.`; native doubles arrive as
    `<double>`, not `<int>`/`<long>`).
  - **Does an empty answer mean "absent" or "my query failed"?** Never print
    `(absent)` for an empty result — make empty an error or explicitly
    `UNKNOWN`. Case 5 should have been impossible to type.
  - **Ground-truth it once.** When a probe says something surprising, confirm it
    against a second, differently-shaped source before writing it down. In case
    5 the name census was already ground truth and contradicted the value read.
  - **Cross-check the census.** If I have listed the key names, a claim that a key
    is absent is refuted by the list. Compare against what I already know.
- **The meta-lesson.** L29 and L30 were about a *noisy instrument* (PNG byte
  counts). L31 is about an *unvalidated* one — a strictly worse failure mode,
  because a noisy instrument announces itself (26 bytes is implausibly small) and
  a silent one does not. **A probe that has never been shown to work correctly on
  a case where you already know the answer is not a probe, it is a guess with a
  colon.** The tell in every one of these seven is the same: the result was
  clean, plausible, and cheap, and I did not feel the least bit of uncertainty.
  That feeling is the signal.

---

## L32 — The comment described the fix, so I stopped looking (Oct 2026)

`lib/screens/constellation_screen.dart` declared the opaque
`Positioned.fill` 3D surface **after** the 3D toggle in a `Stack`. A Stack
hit-tests its LAST child first, so in 3D mode the toggle could not be tapped:
entering 3D was a one-way door and the only exit was an app restart.

- **What made it survive.** The file carried, immediately above the wrong line:

  ```dart
  // The opaque 3D surface is declared BEFORE the toggle and the slider,
  // not after. A Stack hit-tests its LAST child first, so with the
  // overlay last it sat on top of the toggle: entering 3D was a
  // one-way door, and the only way out was a full app restart.
  if (_is3DView) Positioned.fill(child: RecoveryConstellation3DWidget(...)),
  ```

  A perfect description of a fix that had never been applied. I read it, agreed
  with it, and moved on — twice, in two separate sessions. The comment was not a
  note about the code; it was a *summary of my own previous conclusion about the
  code*, sitting where a reader looks for a description of the code.

- **And the device pass confirmed it.** The 3D verification rendered `v_11` and
  `v_12` before and after tapping "return". Both were **66738 bytes**. I recorded
  that as the 3D view working. Byte-identical output across a tap is the
  signature of a tap that hit nothing — L30 already said PNG byte counts are a
  noisy instrument, and I used it anyway, reading noise as signal.

- **The structural cause, which is the whole point.** This is not carelessness
  about ordering. It is that **a prose claim about behaviour is
  indistinguishable, to a reader, from the behaviour** — and the prose was
  *more* legible than the code. `Positioned.fill` on its own line does not say
  "this paints over the control above it"; a four-line comment saying so does,
  and reads as authoritative. Documentation *about* a fix is evidence that the
  fix was considered. It is not evidence that it was applied.

- **Prevention rule (the law):**
  1. **A comment claiming a behavioural guarantee must not be the only witness
     to it.** Pair it with a gate or a test, or delete the claim. Anything a
     comment asserts about runtime behaviour is a test that has not been written.
  2. **When a comment says a bug is fixed, verify the bug is fixed — from the
     code or a test, never from the comment.** If you find yourself reading a
     comment to decide whether work remains, you have already decided wrongly.
  3. **Prefer orderings that cannot be got wrong.** `Positioned.fill` before the
     controls is invisible to a reader; `Positioned.fill` last is a trap. When a
     layout depends on declaration order, the dependency deserves a *machine
     check* — invariant 10 — because it is exactly the kind of fact prose
     silently gets wrong.
  4. **Identical results across an interaction are a failure, not a pass.** A tap
     that changes nothing should raise a question, never confirm one.
  5. **Corollary for the gates themselves:** a gate is only as good as the cases
     it can see. Invariant 9 stated "same physical line" and four real
     unreadable-white-on-light-panel bugs sat on *adjacent* lines. When you widen
     a gate, ask what it was blind to and why nobody noticed — in this case the
     answer was that a whole screen (Community Resources) rendered its link
     titles invisibly in light mode, and every earlier review looked at it in
     dark mode.

- **The meta-lesson.** L31 was about trusting an unvalidated instrument. L32 is
  the same error aimed at *my own writing*: a summary I had produced is not
  evidence, and the more authoritative it sounds, the more dangerous it is. When
  a bug has been written up, the next session inherits a conclusion — and the
  strongest thing it inherits is the illusion that the work is finished.

---

## L33 — "It doesn't do anything" was four bugs and a lie in the docs (Oct 2026)

A tester reported the QR fellowship handshake "doesn't do anything, even after
doing the handshake". It did something. Four things were broken underneath, and
the one I would have checked first was not one of them.

- **What the tester saw:** a snackbar, then the dashboard unchanged.
- **What was true:** +50 XP was written to an encrypted Drift row, correctly,
  and would still be there weeks later.

- **Bug 1 — the reward was invisible by construction.** The handshake wrote the
  pet through `RecoveryPetService.save()` (a full-row write). The dashboard
  reads pet state from `DashboardDataNotifier`, a plain `Notifier` whose
  `build()` runs **once**. There was no stream subscription, and
  `RecoveryPetService.watchPetStream()` — the reactive bridge that exists for
  exactly this — had **zero call sites**. The nav shell is an `IndexedStack`, so
  returning from the pushed screen rebuilt nothing. The XP bar showed the old
  value until a process restart.
  - **Prevention:** *a write nobody reads is not a feature.* When a screen
    updates data that a live view holds, the write and the invalidation are one
    change or it is a bug. `watchPetStream` existing and unused is the tell: grep
    for a reactive primitive before assuming any view subscribes.
- **Bug 2 — the success message was destroyed in under a second.**
  `MobileScannerController` defaults to `DetectionSpeed.normal`, a **continuous**
  stream, not a one-shot. The screen only ever disposed the controller. So while
  the peer's QR stayed in frame, `_handleScanned` re-ran every frame, the 24h
  cooldown then tripped, and **"Already synced with X in the last 24 hours"** —
  a failure message — spammed over the success the user had just been shown.
  This is what actually produced the report. The feature worked; its own
  feedback destroyed the evidence.
  - **Prevention:** *stop the producer when you consume one item.* Any
    stream-with-a-consumer-arity-of-one needs an explicit stop, and the lock has
    to be held across the post-handle delay — here `_isProcessing` was cleared
    *before* `await Future.delayed(2s)`, so the lock protected nothing.
- **Bug 3 — a written-but-unread field.** `ts` was generated, put in the QR, and
  read by nothing, so a code photographed a year ago still completed a
  handshake — while the card said *"tap refresh to rotate"*, implying an expiry
  that did not exist. A field that exists in a payload is a claim about that
  payload. Either read it or stop shipping it.
- **Bug 4 — the result was recorded, then discarded.**
  `getAllFellowshipSyncs()` had zero call sites from the day the table was
  created; `xpAwarded` was never read; and the pet event matched no case in
  either `_memoryLine` switch, so a peer connection rendered as the catch-all
  **"Kin remembers a moment of care."** There were **no tests at all**.
  - **Prevention:** *for any write, name the read.* If you cannot point at the
    code that will display it, the feature has no observable outcome and a
    tester will file it as "does nothing" — accurately.

- **The meta-lesson.** "Does nothing" is not a UI complaint. It is the report of
  a **missing link between a write and a read**, and it can hide behind four
  independent defects that each look cosmetic on their own. When a feature is
  reported inert, trace the data end to end — write, invalidation, read,
  display — before touching the surface that was blamed. I would have "fixed"
  the snackbar and shipped the same nothing.

- **Now closed, and the part I would still call a product gap.** The handshake was
  **one-directional and verified nothing**: neither party proved anything, and
  the 24-hour cooldown was keyed on the peer-chosen ALIAS, so `BrightOak` →
  `BrightOak2` defeated it and the XP was farmable at an arbitrary rate. That is
  fixed by `FellowshipAttestationService` — a three-leg Ed25519 nonce
  challenge/response over a per-install key, with the cooldown keyed on the
  peer's public key. What it is **not** is identity verification: with no server
  there is no third party, so it proves contemporaneous presence between two
  keys, and one person with two phones can still do it to themselves. See L34.

---

## L34 — A caller-chosen string is never a security key (Oct 2026)

- **What happened:** the fellowship handshake's 24-hour cooldown read
  `getRecentFellowshipSyncsForPeer(safeAlias, cutoff)`. The alias arrives in the
  QR payload, i.e. **the peer chooses it**. So the limit was bypassed by editing
  four characters. The same class of bug as invariant 11's Firestore rule, in a
  completely different subsystem: a check against a value the *caller* writes
  verifies nothing about the caller.
  - The alias was already defensively sanitised (bounded to 40 chars, control
    characters stripped) because it reaches the database and a SnackBar. So the
    code had *considered* the alias untrusted as a **display** string, and then
    used the same untrusted string as an **identity** key one function later.
    Sanitising for injection is not validating for identity, and passing the same
    check off as both is how it slips through.
- **Root cause:** no rule distinguished "value I must not trust" from "value I
  may key on". Aliases are legitimately user-chosen and renamable — that is the
  feature. Anything whose correctness depends on a name being stable is built on
  a value the product explicitly lets you change.
- **Fix:** each install now holds an Ed25519 keypair in secure storage
  (`fellowship_id_*`), the handshake signs a nonce pair, and the cooldown reads
  `fellowship_syncs.peerKeyB64`. The alias lookup is **retained** alongside it,
  for rows written before the protocol existed — dropping it would have let
  anyone who synced yesterday bank a second grant today.
- **Prevention — the law:** *before keying a limit, a cache, or an ownership
  check on a field, ask who writes it.* If the answer is "the other party, or the
  user", it cannot be the key. This is the same sentence as invariant 11 and it
  now appears in both places on purpose.
  - Corollary for reviews: a field that is validated for **X** (injection,
  length) is not thereby validated for **Y** (identity, uniqueness, stability).
  Look for one field carrying two unrelated jobs.

---

## L35 — 108 emoji replaced by one axis, and the check that makes it real (Oct 2026)

A tester asked for "custom generated stuff… not the emoji icons". The dresser
grid alone held ~90 system glyphs. The naive fix — draw 90 icons — is where this
goes wrong twice.

- **What happened (twice, in different forms).**
  1. **A fallback that hides.** Replacing `Text(emoji)` with
     `CustomPaint(painter: CosmeticIconPainter(itemId: id))` and a
     `spec[id] ?? someDefaultShape` inside the painter passes every "is there
     still an emoji?" check and produces 40 identical icons in 108 places. A
     missing entry is not visible; it is *invisible by design*.
  2. **Art direction that becomes noise.** Colouring all 108 items individually
     is ~200 more literals to review, none of which a player can read at 24dp.
     It also quietly breaks the project's own rule — species are **silhouette
     first, colour second**, and per-item colour is how you get eight creatures
     that differ only in hue.
- **Root cause:** uniqueness is a *property over a set*, and eyeballing 108 rows
  in 11 tabs is not a check. It is a review that will pass the week it is written.
- **Fix:** make the identity a small orthogonal tuple —
  `CosmeticGlyph(shape, rays, stack, ring)` — where each modifier changes the
  outline in a way the others cannot, so the signature space is large enough for
  a 14-item category to be collision-free by construction. Colour stays
  per-category, except in the two subcategories where colour *is* the product
  (`skin/tone`, `hair/color`), and those are declared in
  `CosmeticArt.colourwaySubcategories` so a third cannot appear without art.
  Then **assert it**:
  `test/cosmetic_vector_art_test.dart` fails if any two items in a category
  share both a signature and a colour, and if a same-signature pair is not in a
  declared colourway subcategory.
- **Prevention — the law:** *a fallback is not coverage.* Every mapping you add
  needs a completeness assertion over the real input set, not a default that
  keeps the code running. And when you replace N items of art, ask how a reader
  would know item 71 differs from item 72 — if the answer is "it has a different
  colour", the work is not finished.
- **The deletion is the deliverable.** `PetCosmetic.emoji`, `PetMoodX.emoji` and
  `presetEmojis` are **gone**, not deprecated, and invariant 12 fails the build if
  any of them come back. Deprecating leaves two sources of truth for one
  question, and the next person reaches for the one that still compiles. Same
  reason `PresetEmojis` was *not* kept as a fallback map.
- **A glyph in a DATA file is worse than a glyph in a view.** The emoji lived in
  `pet_cosmetic_catalog.dart` — the catalogue — because that is where the item
  rows are, and putting art in the data made "how does this item look" a field
  on the record. `CosmeticArt` is keyed by id and lives in `widgets/`, so the
  art and the record cannot drift into disagreeing.

---

## L36 — A gate that must allow a legitimate shape cannot close the ambiguous one (Oct 2026)

- **What happened:** invariant 7 exists because
  `Text('Welcome, $ref.watch(dashboardDataProvider).username')` shipped a
  literal `.watch(...)` into the most visible string in the app (L23). Its regex
  is `\$(id)\.(field)(\s*\(|\s*\.)`, which flags the ambiguous shapes and
  deliberately ignores the rest. In the fellowship attestation service I wrote:

  ```
  signingMessage = '$role.wire|$alias|$nonceA|$nonceB'
  ```

  Dart interpolates **only the identifier**, so `.wire|$alias|$nonceA|$nonceB`
  was literal text. **All three legs of the handshake signed an identical
  string.** The role was not covered by the signature at all, and an `answer`
  signature verified as a `confirm`. The pattern does not flag it — the
  character after `role.` is `w`, then `|`.
- **Root cause:** the gate was correct and I treated it as complete. It is not,
  and it **cannot** be fixed, because `'$modelId.gguf'` (a file extension) and
  `'$role.wire|…'` are the same token shape and only one of them is a bug.
  `tools/selftest_invariant7.py` lists the file-extension case as
  must-not-flag, so any regex broad enough to catch the bug fails the build on
  correct code. **The gap is in the problem, not in the pattern.**
- **What actually caught it:** a test asserting the **exact** signed string,
  plus a tamper test that rewrites one specific field and requires verification
  to fail. Neither was looking for this bug; both failed anyway, because an
  exact-value assertion has no blind spot for a substitution.
- **Fix:** the three unflaggable shapes are now listed in
  `tools/selftest_invariant7.py` as a `KNOWN_GAPS` block that **prints and is
  counted**, so the boundary is a declared fact instead of an accident someone
  rediscovers. `AGENTS.md` invariant 7 no longer claims to catch all of them.
- **Prevention — the law:** *a regex gate covers the unambiguous subset; the rest
  needs an assertion over exact values.* When a gate cannot be widened, say so
  in the gate, and cover the remainder with a test that pins the value. Also:
  **a gate that exists is not a gate that is complete** — L32 again, in a new
  costume. This one was found by the same session that added invariant 7 and
  wrote its self-test.
  - Corollary: prefer asserting the whole expected string over asserting a
    property of it. `"$role.wire" != "$role"` looks absurd in a test and is
    exactly the assertion that catches this; `"contains(role)"` would pass.

---

## L37 — The repo could not deploy its rules, and every status note said it was fine (Oct 2026)

- **What happened:** `firestore/firestore.rules` had been restructured across
  several sessions, with docs saying "the console copy is stale, re-publish
  before publishing". Three sessions of "next move: re-publish the rules" went
  by. `firebase deploy --only firestore:rules` failed with
  **`Error: Not in a Firebase app directory (could not locate firebase.json)`**.
  **The repo had never contained a `firebase.json`.** Every prior attempt was
  presumably done by hand in the console — which is exactly why nobody noticed
  that the *deployable path* did not exist, and why the rules could never have
  been redeployed from source by anyone else, ever.
- **Root cause:** the hand-rolled console path succeeded, so the automation gap
  was invisible. A checklist item phrased as an **outcome** ("re-publish the
  rules") cannot distinguish "done via a path that exists" from "done via a path
  nobody documented". Nothing in the repo asserted that the rules file was
  *reachable*, only that it was *correct*.
- **Fix:** added a deliberately minimal `firebase.json` (firestore rules only —
  no hosting, no functions, no emulator block, because declaring a target that
  is not deployed is how a config starts lying about what exists). Deployed;
  the CLI compiled the rules and released them. The file is now committed, and
  both the handoff and the rules section say the deploy went through the CLI.
- **Prevention — the law:** *correctness is not reachability.* When a file is the
  input to a manual process, check that the process can actually consume it from
  the repo. Phrase checklist items as the **command** (`firebase deploy --only
  firestore:rules`), never as the outcome ("re-publish the rules") — an outcome
  is satisfiable by one person's muscle memory and by nothing else.
  - Corollary: if the only reason something has never broken is that one person
    remembers a step, it is broken for everyone else and for future you.
    `Not in a Firebase app directory` was one command away for six weeks.

### The near-miss worth recording

While writing `firebase.json` I first put the rationale in as a **`"//"` KEY** —
the same anti-pattern that had just bitten me in another project that session,
where an `opencode.json` carrying a note as a `"//"` key was rejected whole and
stopped every session from starting. The CLI happened to tolerate it, so the
deploy succeeded and nothing went red. It was still wrong: a key named `//` is
not a comment to any parser that is not specifically forgiving, and
`firebase.json` is read by more than one tool.

- **The law:** when you have just fixed a "this file's shape was invalid" bug,
  the *shape* is the thing under suspicion, not just the instance of it. Reach
  for the construct that is actually legal — a real `//` comment — rather than
  the one that happens to work in the tool you happen to have installed. And if
  a fix passes because a tool was lenient, that is not evidence the fix is
  right; it is a warning that the next tool will not be lenient.

---

## L38 — 612 tests, and `onUpgrade` had never run once (Oct 2026)

- **What happened:** asked whether the repo was bug-free, I went looking for the
  highest-risk unproven path and grepped for `onUpgrade`, `MigrationStrategy`,
  `schemaVersion` across `test/`. **Zero hits.** Not one test in 612 exercised a
  schema migration.
  The reason is structural and completely reasonable-looking: every drift test
  opens `NativeDatabase.memory()`, which is empty, so drift runs `onCreate`.
  `onUpgrade` is the other branch. So the suite covered *building a new
  database* and had **no coverage at all** of *upgrading an existing one* —
  which is the only thing an existing user ever does.
- **Why it matters here specifically:** this project has already shipped a
  migration that bricked a feature. v3→v6 left the journal PIN hash/salt keys
  **present but empty**, so `hasPin()` returned true and every unlock attempt
  failed — real users locked out of their own journals. It passed review, it
  passed analyze, it passed the suite, because the suite could not run that code
  even once.
- **Root cause:** "green tests" was being read as "the code works". What the
  suite actually certifies is narrower: *the creation path works, and the code
  is type-correct*. Nobody wrote down which branch each test was exercising, so
  the uncovered branch was invisible rather than known-missing.
- **Fix:** `test/schema_migration_test.dart`. Two decisions matter more than the
  test itself:
  1. **No hand-written v12 DDL.** The obvious approach — paste the old `CREATE
     TABLE` — creates a second source of truth that stops matching the real
     schema, and then the test exercises a database the app never had. Instead
     drift builds the authoritative schema and the test subtracts exactly what
     the `if (from < N)` block adds, then sets `PRAGMA user_version = 12`. The
     subtraction is the inverse of the migration, so the two cannot drift apart
     quietly: add a column to v13 and the DROPs stop matching and it fails loud.
  2. **v12 is the right target**, because v13 is the version that just shipped,
     so v12 is what essentially every real install is sitting on.
  It also asserts the things a column-presence check misses: that journal
  ciphertext is **byte-identical** afterwards, that the **v12 alias index
  survives** (a migration that quietly drops an index still passes every
  functional test), and that the **retained legacy alias cooldown still blocks**
  a pre-protocol peer — because if migrating broke that lookup, a user who
  synced yesterday banks a second +50 XP today.
- **Prevention — the law:** *enumerate the branches, then check each one is
  executed somewhere.* For any system with more than one entry path — `onCreate`
  vs `onUpgrade`, online vs offline, success vs failure, new row vs legacy row —
  name the branches and ask which tests reach them. A green suite describes the
  branches it covers, not the code.
  - Corollary: when you add a test to a gate you already have, **break the thing
    it is meant to catch and confirm it goes red.** Removing the v13 column and
    index turned this one red in 3 places. A test never observed failing is not
    evidence — that is the same law as `selftest_invariant7.py`, applied to
    ordinary tests.

---

## L39 — "single owner" was a stale snapshot wearing an enforcement badge (Oct 2026)

- **What happened:** invariant 8 exists to keep `dashboardDataProvider` the one
  owner of pet state. Fixing the migration test made me go looking at the
  screens, and found three things stacked on top of each other:
  1. **`pet_trials_screen` was a second owner.** A plain `StatefulWidget` with
     `RecoveryPet? _pet`, filled in `initState` via
     `RecoveryPetService.ensureHatched()`. And it is not a cosmetic duplicate —
     `_buildLobby` gates an ability on `(_pet?.sparks ?? 0) ~/ 100 >= 5`. So the
     500-Sparks ability stayed locked for anyone who earned the 500th Spark
     anywhere else, with no way to re-read it.
  2. **The owner's `_pet` check was dead code.** The gate scanned
     `dashboard_screen.dart` only, and inside it the "private `_pet` field"
     check sat *underneath* a `if "ensureHatched" not in line: continue` guard.
     A field DECLARATION line never mentions `ensureHatched`, so the check that
     was supposed to catch a second owner was structurally unable to fire. It
     could only ever be reached by a line containing both, which is not a
     declaration.
  3. **The "owner" was a one-shot read.** `DashboardDataNotifier.build()` called
     `_load()`, which read the pet once. After that the state only changed if
     somebody remembered to call `setPet`. So even the one owner went stale.
- **Why it matters more than it looks:** AGENTS.md said this rule was "enforced,
  not merely documented". It was neither, in two independent ways at once. The
  declared known gap even admitted the scan was one file — while the prose
  claimed enforcement. **A gate that is mostly decorative is worse than no gate,
  because it converts "is this checked?" into "yes" and stops anyone looking.**
- **The fix, in the right order:**
  - Make the owner **live** — subscribe it to `RecoveryPetService.watchPetStream()`
    (which existed, unused) inside `build()`, with `ref.onDispose` to cancel.
    This is the load-bearing change: it makes *every* current and future writer
    correct automatically. Patching constellation and trials individually would
    have left the same trap waiting for the next screen that awards a Spark.
  - `DashboardDataState.copyWith` was `pet ?? this.pet`, so `copyWith(pet: null)`
    was a silent no-op — **there was no way to clear the pet at all.** Needed a
    sentinel before the stream could ever clear a deleted row.
  - Make `pet_trials_screen` a `Consumer` reading the notifier.
  - Broaden the gate to every `lib/screens/*.dart`, with the dead guard fixed,
    and one documented exemption for `avatar_dresser_screen` (the pet arrives as
    a constructor arg and is popped back — an edit buffer, not an owner).
- **Prevention — the law:** *an exemption list in an architecture gate must have
  a written reason attached, or it is just a hole with a comment.* And when you
  widen a static check from one file to all files, **check what the old scoping
  was accidentally hiding** — that is how `pet_trials_screen` surfaced. A narrow
  gate hides its own violations in the files it excludes.
- **The meta-lesson, and the one worth stealing:** this whole class of bug was
  invisible because every individual fact was defensible. A `StatefulWidget`
  reading the pet is normal Flutter. A `Notifier` reading once in `build()` is
  normal Riverpod. A gate scoped to the one file where the original bug lived is
  normal "fix the thing that broke". **Each piece is idiomatic; the composition
  is wrong.** So do not review components — trace the data. Ask "who writes this,
  who reads this, and what happens between those two moments" rather than
  "is this file well written".

---

## L40 — the avatar dresser clipped at 1.5x, and the default test surface hid it (Oct 2026)

- **What happened:** added a multi-scale text test for the cosmetic grid — the
  last declared-unverified surface. It found **three** real RenderFlex overflows:
  12px at 2.0x and 14px at 1.5x in the grid cells, a 28px overflow of the whole
  header from a long pet name, and a 65px overflow from a large Spark total.
- **The trap that would have made this test decorative, and which nearly did:**
  **the default widget-test surface is 800dp WIDE.** That makes a
  `crossAxisCount: 3` grid cell 252dp, which leaves ~130dp of slack — so a test
  written without pinning a screen size passes while every real phone clips. The
  group only means anything at 360x640dp, and that constraint is now stated at
  the top of the file so the next person does not "simplify" it away. A test that
  passes for the wrong reason is worse than no test, because it looks like
  coverage.
- **`pumpAndSettle` is the wrong tool here.** `AvatarVisualLayer` runs a
  continuous animation, so there is no settled frame and `pumpAndSettle` just
  times out with `pumpAndSettle timed out`, which reads like a harness bug and
  not like an overflow. Two bounded `pump()`s are correct: layout, and therefore
  any overflow, happens on the first frame.
- **`takeException()` hides the only useful part of a layout error.** It returns
  the one-line summary and discards the creator chain. Capturing
  `FlutterErrorDetails` through `FlutterError.onError` (restoring the previous
  handler in a `finally`, or the binding stays deaf for the rest of the suite)
  is what turns "overflowed by 65 pixels" into "overflowed by 65 pixels, in the
  `Column` at `avatar_dresser_screen.dart:196`". Without that I would have been
  guessing which of two candidates was at fault. The helper is now permanent, so
  a future red run names its own culprit.
- **The fix was three separate overflows with three different causes**, which is
  the point — "the grid overflows" was never one bug:
  1. **Grid cells.** A fixed `childAspectRatio: 0.85` cannot be correct at both
     1.0x and 2.0x. Cells now grow with the capped text scale, and the portrait
     inside is `Flexible` so it is the thing that yields — text is never clipped.
  2. **Long pet name.** The header `Column` is NOT scrollable, because the
     `Expanded(TabBarView)` beneath it needs a bounded height. So the portrait
     shrinks with the text scale (150dp → 110dp at 1.6x, measured 40px of relief
     against a 28px overflow) and the name is bounded to two lines.
  3. **Wide Spark total.** This is the one worth remembering. `Expanded` protects
     the *flex* child only; the Spark readout beside it is laid out at INTRINSIC
     width **first**. So "999999✦" takes the width, the title is left too narrow,
     the title *wraps*, and because the header cannot scroll that extra line
     becomes a **65px overflow at the bottom of the screen** — an error whose
     cause is nowhere near where it is reported. This is the same law as the
     Phase 13 `CompanionSection` bug: read the *reported* location and the
     *actual* cause are different widgets.
- **Prevention — the law:** *an unbounded Text inside a fixed-height container is
  an overflow waiting for data.* Both text fixes were `maxLines` + ellipsis, and
  in both cases the content is derived — a Spark total and a cosmetic cost are
  numbers formatted from data, and a pet name is user input. "It is short today"
  is not a layout constraint. Pair every such Text with a bound, and if it
  genuinely must be unbounded, give its container a way to scroll.
- And the standing one: **a fixed `childAspectRatio` is a claim that the user's
  font size will not change.** Test at 1.0/1.5/2.0 at a real phone width, or
  do not claim the layout holds.

---

## L41 — "it built and jarsigner passed" proves less than it sounds (Oct 2026)

- **What happened:** rebuilding the release AAB after the migration fix, I
  checked the signature the obvious way — `jarsigner -verify` said `jar
  verified.` — and could have stopped there. It would have been the wrong
  conclusion, for two independent reasons.
- **Reason 1 — the debug-key fallback.** `android/app/build.gradle.kts` ends with
  `signingConfig = if (releaseSig.storeFile?.exists() == true) releaseSig else
  signingConfigs.getByName("debug")`. A debug-signed release bundle **builds
  without error and passes `jarsigner -verify`**. So a green build plus a green
  signature check is entirely consistent with shipping the wrong key. The only
  thing that distinguishes them is reading the signer's identity:
  `CN=Glenn Lee Clark IV, OU=Recovery For All, O=Recovery` versus
  `CN=Android Debug`. Nobody reads that line, because `jar verified.` already
  looks like the end of the check.
  (Mitigating factor worth stating: Play rejects a debug-signed upload with a
  loud error, so this fails at publish time rather than reaching users. Still —
  do not discover it at publish time.)
- **Reason 2 — a stale build directory is silent.** `build/` is gitignored and
  incremental. A "rebuild" can succeed while re-emitting a stale artifact, and
  nothing warns: timestamps look fresh, the signature verifies, the size is
  plausible. **I proved provenance instead.** `_addColumnIfMissing` contains the
  literal `PRAGMA table_info(`, which exists nowhere else in the codebase, so I
  grepped for it inside `base/lib/arm64-v8a/libapp.so` **inside the signed
  `.aab`**. Found. That is the difference between "rebuilt from current source"
  and "re-emitted an old build", and it costs one zip read.
- **Also learned the hard way:** `jarsigner` is not on `PATH` here. It is at
  `C:\android\Android Studio\jbr\bin\jarsigner.exe`. And a self-signed upload
  key always prints a PKIX "certificate chain is invalid" warning next to
  `jar verified.` — a self-signed cert has no CA path, so this warning is
  **expected**, and treating it as a failure would teach you to ignore real
  errors.
- **One thing that looked wrong and was not:** the llama/ggml `.so` files in the
  AAB are ~17x smaller than the committed copies (`libllama-common.so` 72.6 MB on
  disk, 4.3 MB in the bundle). That is `strip` running on jniLibs during a
  release build, not truncation. I checked the actual sizes before deciding,
  because "the native lib shrank" is exactly the sentence that precedes a very
  expensive rebuild.
- **Prevention — the law:** *a verification that cannot fail is not a
  verification.* Same law as `selftest_invariant7.py`, now applied to builds.
  Two questions must both be answered for any artifact:
  1. **Who signed it?** Read the identity, not the exit code.
  2. **Does it contain the intended code?** Grep a literal unique to the change,
     inside the artifact.
  "It built" and "it verified" are answers to neither question on their own.
- Checking both questions is what surfaced the silent-debug-fallback in
  `build.gradle.kts` itself — the build had been "working" for months. That fix
  and its gate are L42 below.
- And: **a signed artifact is not a released one — but check the constraint's
  actual referent before warning about it.** I wrote a versionCode warning here
  on the grounds that `10` matched the previous local build's code, so Play
  would reject it. The user then confirmed the highest AAB ever *uploaded* is
  **+8** (live in Closed Testing). `+10` clears it; nothing was ever burned.
  **Play's constraint is against a versionCode that has been UPLOADED, not one
  that has been BUILT.** "I built it twice" is a fact about a build directory,
  not about the world. I also suggested `+9` as a "fix", which gains nothing and
  only lowers the next upload.
  The general rule: before raising a release blocker derived from local state,
  establish what the constraint actually refers to, and prefer the human who can
  see the Play console over an inference from local files.
- **UPDATE (Oct 2026) — the rule held, but the conclusion did not.** I recorded
  above that "`+10` clears it; nothing was ever burned", on the strength of the
  human confirming +8 was the highest *uploaded*. That was true at the time.
  `1.0.0+10` was then uploaded to the **Open Testing** track, and the next upload
  had to become `+11` anyway. Two things I got wrong, both about scope:
  1. **"Not burned" was a claim about a moment, not a rule.** The correct durable
     statement is *"not burned as of this check"* — an upload to *any* track
     consumes the versionCode, and Open Testing is an upload. A confirmation
     about release history is only true until the next upload.
  2. **I asked about "the highest uploaded versionCode" without asking to
     which track.** Per-project, the track is irrelevant; asking a narrower
     question invited a narrower answer. See L45 — this became L45's actual
     cause, and it cost a version bump.

---

## L42 — `if (keystore exists) release else debug` is not a safety net (Oct 2026)

- **What shipped:** `android/app/build.gradle.kts` ended with
  ```kotlin
  signingConfig = if (releaseSig.storeFile?.exists() == true) releaseSig
                  else signingConfigs.getByName("debug")
  ```
  Read as prose this says "use the real key when we have it". Read as behaviour
  it says **"if the upload key is missing, ship the app signed with a key
  anybody on the internet has."**
- **Why nothing caught it**, which is the actual lesson:
  - `flutter build appbundle --release` **exits 0**.
  - `jarsigner -verify` reports **`jar verified.`**.
  - The AAB carries a valid signature. It is just not *yours*.
  - Size, versionCode and manifest all look right.
  Every signal a person or script checks says *fine*. The only thing nobody reads
  is the signer's identity — because the tool already said "verified", and that
  word feels like the end of the sentence.
- **The fix has a tension, and that tension is the design.** Two requirements
  look contradictory:
  - a missing keystore must be **fatal** for a release build, and
  - it must stay **harmless** for a debug build, since release keys are
    gitignored and a fresh clone legitimately has none.
  One `if` cannot satisfy both. So the build now decides *which build it is* from
  `gradle.startParameter.taskNames` and throws a `GradleException` only on the
  release path. Debug keeps its debug fallback, where it is correct and
  unreachable.
- **Do not "simplify" it back.** Any edit that collapses this to a bare ternary
  re-opens the trap, and it will do so *quietly*, during an unrelated fix, in a
  file whose neighbouring lines are about minification. That is why it is
  invariant 14 and not a code comment.
- **The gate is a pure function** (`check_release_signing`) so
  `tools/selftest_invariant14.py` can mutate the real file text and assert the
  rule fires — including the case that matters most: *detects the release
  variant, warns about the missing key, then continues with debug anyway.* That
  is the shape a well-meaning refactor produces, and it is still the bug. It
  also carries a negative control with **every code line stripped and only the
  comments left**. If that passes, the rule matches prose instead of behaviour —
  the L32 failure mode, where the constellation 3D one-way door shipped *and* was
  documented as fixed in a comment directly above the wrong line.
- **Stated limits, because a text check is not a proof.** This gate cannot run
  Gradle, so it cannot prove the `throw` sits on the path actually taken, and it
  cannot detect a keystore that exists but holds the wrong key. **Only the build
  proves that**, which is why AGENTS.md §5 still requires reading the signer
  identity after every release build. The gate catches the regression; the manual
  check catches the runtime truth. The honest thing is to say which gap each one
  leaves.

## L43 — the SOS lifeline had never worked, and no test could ever have said so (Oct 2026)

- **What shipped:** `SosNotificationService` and `GentleReminderService` both called
  `AndroidInitializationSettings('@mipmap/ic_launcher')`.
  `flutter_local_notifications` resolves that argument with
  ```java
  context.getResources().getIdentifier(name, "drawable", packageName)
  ```
  It searches the **drawable** folder for a resource *literally named*
  `@mipmap/ic_launcher`. That is `0` in **every** build, debug included. The
  plugin threw `invalid_icon`, and the boot-time `catch` converted the central
  safety feature of the app into three log lines nobody reads:
  ```
  [boot] sos init skipped:    PlatformException(invalid_icon, ...)
  [boot] gentle init skipped: PlatformException(invalid_icon, ...)
  [boot] sos restore skipped: NullPointerException ... Integer.intValue() on null
  ```
- **Why nothing caught it, and this is the whole point:**
  - The failure is an Android resource lookup against the **plugin's private
    Java**. Nothing in `lib/` can observe it.
  - `flutter analyze` sees types. It cannot see whether a *string* resolves to a
    *resource*.
  - Every widget test passed, every gate passed, 645 tests green, and the app was
    still unable to raise the alarm it exists to raise.
  - The only instrument that could see it was the one nobody had used for this
    build type: **the device log**.
- **Three independent mistakes, stacked. Any one of them alone would have been
  enough:**
  1. **Wrong resource type.** `drawable`, not `mipmap`.
  2. **The name didn't exist anyway.** The manifest declares
     `android:icon="@mipmap/launcher_icon"`, so `res/mipmap-*/ic_launcher.png`
     is **orphaned** and resource shrinking deletes it from release builds.
     Confirmed absent with `aapt2 dump resources`.
  3. **The fix got stripped too.** The new `res/drawable/ic_stat_sos.xml` is
     reached *only* by a runtime `getIdentifier()` from Dart. It is therefore
     invisible to the shrinker's **static reference graph**. The first release
     build containing it compiled cleanly, installed cleanly, and **still failed
     on device**. Fixed with `res/raw/keep.xml` declaring
     `tools:keep="@drawable/ic_stat_sos"`.
- **The transferable rule: a resource whose only reference is a string in Dart
  does not exist as far as the shrinker is concerned.** "The file is in `res/`"
  and "the file is in the APK" are different claims, and only the second one
  ships. L41 already established that a *verified signature* does not prove the
  right key was used; this is the same shape one level down — an artifact can be
  structurally valid, installable, and missing the thing you added to it.
- **Verify the artifact, never the source.** `read`ing the drawable proves it was
  typed. `aapt2 dump resources build/.../app-release.apk` proves it shipped. Do
  the second one for anything reached by name lookup.
- **Pinned** by `test/notification_icon_resource_test.dart`, and the gate was
  strengthened after review: it first only rejected `@` and `/`, which meant a
  bare-but-nonexistent `'ic_launcher'` would have passed. It now pins the exact
  name **and** separately asserts a matching file exists, because "the name is
  right" and "the name resolves" are separate claims. Shown red by reintroducing
  `'@mipmap/ic_launcher'`.

## L45 — RETRACTED: "Play's versionCode ceiling is per-project, not per-track" (Oct 2026)

- **This lesson was wrong and is retracted. Do not act on it.** I wrote it
  asserting that uploading an AAB to Open Testing burns that versionCode
  *project-wide*, so a production upload had to move `+10` → `+11`.
- **What actually happened.** The Play Console rejected the production release
  with: *"This APK will not be served to any users because it is completely
  shadowed by one or more APKs with higher version codes"* — and it named
  **version code 8**. The cause was that the release had **artifact 8 selected
  alongside artifact 10**. That is a *within-release* shadowing problem, not a
  cross-track version-clash. Removing 8 from the release fixed it, and **10 was
  publishable to production the whole time.**
- **The correct rule:** Play's "versionCode must increase" constraint is scoped to
  **each track's own release history**, and **promoting a release from a test
  track to production reuses the same versionCode** — that is the ordinary
  promote-from-open-testing workflow. "It only went to a test track" is true of the
  audience and false as a claim about the number.
- **How I got it wrong, which is the transferable part.** I never verified the
  mechanism against the actual error; I *inferred* a project-wide rule from the
  fact that the two tracks existed, then wrote it down as a numbered "hard-won
  lesson" with confident prose, a code block, and an imperative ("ask which track
  it came from"). Having the L32 shape — an asserted rule wearing the costume of
  an earned lesson — is worse than having said nothing, because a future session
  reads numbered lessons as evidence someone already paid for.
  - **The rule that would have caught it:** when a lesson is numbered and framed
    as learned, state the *observation* and the *source*. I had neither — I had a
    plausible mechanism and confident prose. Where did "per-project" come from? I
    cannot say, and that should have blocked writing it down.
  - **This also cost a real version bump.** `+11` shipped where `+10` would have
    served. Harmless in itself — Play only needs monotonic increase, so skipping a
    number is cosmetic — but it is a decision made on my invented constraint.
  - **The correct fix was visible in the first screenshot I was given**, in the
    sentence I read past: the error names **8**, not 10. A complaint about 8 being
    shadowed by 10 cannot be about 10 being spent. I had the evidence in front of
    me and reasoned past it toward a more interesting theory.

## L44 — `adb install` returning `Success` does not describe the build you just ran (Oct 2026)

- **What happened:** a release build **failed**
  (`[Fatal Error] ic_stat_sos.xml:13:30: The string "--" is not permitted within
  comments` — my own explanatory comment contained `--`, which XML forbids). The
  failure was in Gradle's output. The very next command was `adb install`, which
  printed **`Success`** — because it dutifully installed the **previous** APK,
  which was sitting in the output directory.
- **Why it matters:** the two commands are adjacent, so the natural reading is
  "built, installed, verified". The truth was "build failed, installed yesterday,
  verified yesterday's code". Nothing errored, nothing warned, and had I not
  re-read logcat for the `invalid_icon` lines I would have reported a broken
  build as a working fix — and L41's lesson is precisely that a green signal from
  a tool is not a statement about the thing you changed.
- **The rule:** **`install` succeeding says nothing about the build that preceded
  it.** A build directory is not invalidated by a failed build; Gradle writes
  output and a failure can leave the *previous* artifact sitting there looking
  perfect. Treat "the artifact contains my change" as its own verification step,
  with its own evidence — grep a unique string literal out of the actual blob
  (AGENTS.md §5), or dump the resource table — rather than inferring it from an
  exit code or a neighbouring command's output.
- **Corollary for the fix itself:** a stale-artifact false positive is only
  avoidable if you verify the *specific property you changed*. Here that was
  `drawable/ic_stat_sos` in the shipped resource table. Checking "the app runs"
  would have passed with the bug intact.

## L46 — A rebase conflict can silently re-open a bug the base already fixed (Nov 13, 2026)

- **What happened:** merging #21 (`security: skip cleartext meeting feeds`)
  onto a `main` that already contained #18 (`fix: pathway filter must not widen
  to all directories`) produced a conflict in
  `MeetingFinderService.refresh()`. #21's side carried the older shape:
  `if (filtered.isNotEmpty) sources = filtered;` — which falls back to **all**
  sources when no source matches the chosen pathway. Taking that side would have
  re-enabled exactly the silent network fan-out #18 had just removed. The
  correct resolution was neither side alone: apply #21's `isSecureFeedUrl`
  filter **and** #18's `sourcesForFellowships` gate, with an empty result still
  returning the cached directory.
- **Why it matters:** Git resolves text, not intent. A conflict hunk that
  compiles and whose tests pass can still delete a behavioural guarantee added
  by the other branch, because the guarantee lives in a *shape* (no fallback,
  early return) rather than in a type. The rebase also left a stray closing
  brace from the removed `if`; only reading the resolved block caught it.
- **The rule:** when two branches touch the same function, resolve by writing
  down both invariants in plain language first, then build the merged block to
  satisfy both. Do not pick "ours" or "theirs" because one side is newer.
  Re-read the post-conflict block in full (including the lines just outside the
  markers) before continuing the rebase, and let CI prove the combined tree.
  The same trap applies when squash-merging a PR whose base already contains a
  competing fix.

---

## L47 — Keep ledger isolation opt-in alongside UI quest wiring and surface clinical skills in Coach reply (Nov 22, 2026)

- **What happened:** Adding cross-feature clinical/RPG wiring surfaced four
  subtle integration mismatches in the test suite that `flutter analyze` could
  not see:
  1. `RecoveryActionCoordinator` invoked `QuestProgressor` even when
     instantiated with default arguments (`onActionCommitted == null`), adding
     a +30 XP quest completion bonus onto isolated CP-04 ledger contract tests.
  2. `RewardLedgerRepository` recomputed `PetMoodX` purely from numeric thresholds,
     demoting an already-`happy` pet back to `neutral` on routine care actions.
  3. `RecoveryCoachService.reply()` called `classify()` without checking
     `matchSkill()`, leaving clinically tailored skills (PAWS, HALT, SMART,
     naloxone/withdrawal triage) unreachable from the normal Coach pipeline.
  4. `BattleSessionService` moved `incrementBattlesToday()` from `startSession`
     to `completeSession`, breaking `WO-1B`'s combat-start quota invariant; and
     `MeetingFinderService.isSecureFeedUrl` dropped `#fragment` / `userinfo`
     rejection when delegating to `ResourcePolicy.unsafeHttpsReason`.
  5. Bumping Drift to v16 required updating rollback drops in
     `test/play_store_upgrade_preservation_test.dart` (which opens the latest
     schema and drops newer tables/indexes manually to simulate v12/v13);
     omitting v16 index drops threw `index idx_craving_ts already exists`.
- **The rule:** When wiring higher-level gamification or clinical skills onto
  lower-level primitives, keep the primitive's standalone default contract
  isolated (`enableQuests: false` by default, `enableQuests: true` on UI routes),
  preserve positive companion state across ledger writes, wire skill matchers
  into the public `reply()` entrypoint (behind crisis precedence), and update
  every rollback harness whenever bumping `schemaVersion`.

