## KP-22 — Shared `MainDispatcherRule` for tests

Audit: Kotlin/Performance 10-pack, KP-22 (Pack 9 §9.1). Prerequisite for QA-7 (Turbine) — this PR does **not** do QA-7's work.

### What changed

- **New shared rule** — `android/app/src/test/java/com/sovereign/mantle/MainDispatcherRule.kt` (package `com.sovereign.mantle`, the test tree's shared root package). A `TestWatcher` that installs a `StandardTestDispatcher` as `Dispatchers.Main` in `starting()` and calls `resetMain()` in `finished()`. It takes an optional `testDispatcher: TestDispatcher = StandardTestDispatcher()` and exposes it as `testDispatcher`, so tests can share one scheduler between `runTest(...)` and Main — including the `MainDispatcherRule(StandardTestDispatcher())` form QA-7 requires.
- **Migrated test** — `android/app/src/test/java/com/sovereign/mantle/data/NaraIndexInitializerTest.kt:44-53`: the hand-rolled `Dispatchers.setMain(dispatcher)` / `Dispatchers.resetMain()` in `setUp()` / `tearDown()` is replaced by `@get:Rule val mainDispatcherRule = MainDispatcherRule()`, with the test's `dispatcher` now delegating to `mainDispatcherRule.testDispatcher`. All assertions and `runTest(dispatcher)` call sites are unchanged.

Acceptance: the rule exists and is used by at least one test; no test sets Main by hand. After this PR the only `setMain`/`resetMain` calls in the test tree are inside the rule itself. No new test dependency was needed — `kotlinx-coroutines-test` (1.9.0) is already a `testImplementation` dependency (`android/gradle/libs.versions.toml:70`, `android/app/build.gradle:468`).

### Deliberately NOT changed

- No production code touched.
- No other test migrated — scope is the one hand-rolled site the audit names. A tree-wide migration is out of scope for this PR.
- No QA-7 (Turbine) work: no Turbine dependency, no FakeRepo tests.
- No leak-scan allow-marker conventions touched; no credential-shaped literals added.
- No workflow files touched; no dependencies added.

### Verification

CI-only: no Android SDK / Java / Gradle on this VM, so the Kotlin tests could not be compiled or run locally. Verification is `testDebugUnitTest` + `assembleDebug` on this PR. The code was checked against neighbouring test code for compile-time correctness (imports, `TestWatcher`/`@get:Rule` JUnit4 APIs as already used in the tree, `kotlinx-coroutines-test` 1.9.0 APIs already used by the migrated test).
