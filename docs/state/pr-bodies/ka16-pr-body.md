## KA-16 — Gradle version catalog, pure move, pins identical

Introduces the Gradle version catalog and moves every hardcoded dependency/plugin
version into it. **No version was bumped, changed, or added.** Resolved versions
are byte-for-byte identical to `main` (4ea6627). Version *upgrades* are KA-31,
a separate PR.

### Files changed

| File | Change |
|---|---|
| `android/gradle/libs.versions.toml` | **New.** `[versions]` (23 pins), `[libraries]` (29 entries), `[plugins]` (6 entries). No `[bundles]` — the audit does not specify any. |
| `android/build.gradle` | 6 root plugin declarations → `alias(libs.plugins.*) apply false`. |
| `android/app/build.gradle` | 5 plugin applications → `alias(libs.plugins.*)`; 31 dependency declarations → `libs.*` accessors (incl. `platform(libs.androidx.compose.bom)`). |
| `android/sealer/build.gradle` | Dropped `ext.chaquopyVersion = '17.0.0'`; `compileOnly(libs.chaquopy.java)` and `implementation libs.kotlinx.coroutines.android`. |
| `android/settings.gradle` | Comment only — the catalog is auto-imported from `android/gradle/libs.versions.toml` (the Gradle root is `android/`); no declaration needed. |

### Before → after version table (all 38 versioned occurrences)

Mechanically verified: every coordinate below resolves through the catalog to
the exact version it had inline on `main`. 6 plugin versions + 32 library
occurrences; 23 distinct version values.

| Coordinate | Before (inline) | After (catalog) |
|---|---|---|
| `com.chaquo.python` (plugin) | 17.0.0 | `chaquopy` = 17.0.0 |
| `com.android.application` (plugin) | 8.13.2 | `agp` = 8.13.2 |
| `org.jetbrains.kotlin.android` (plugin) | 2.1.0 | `kotlin` = 2.1.0 |
| `org.jetbrains.kotlin.plugin.serialization` (plugin) | 2.1.0 | `kotlin` = 2.1.0 |
| `org.jetbrains.kotlin.plugin.compose` (plugin) | 2.1.0 | `kotlin` = 2.1.0 |
| `com.google.devtools.ksp` (plugin) | 2.1.0-1.0.29 | `ksp` = 2.1.0-1.0.29 |
| `androidx.biometric:biometric` | 1.1.0 | `biometric` = 1.1.0 |
| `androidx.core:core-ktx` | 1.13.1 | `core-ktx` = 1.13.1 |
| `androidx.lifecycle:lifecycle-process` | 2.8.7 | `lifecycle` = 2.8.7 |
| `androidx.lifecycle:lifecycle-viewmodel-ktx` | 2.8.7 | `lifecycle` = 2.8.7 |
| `androidx.lifecycle:lifecycle-runtime-compose` | 2.8.7 | `lifecycle` = 2.8.7 |
| `androidx.room:room-runtime` | 2.6.1 | `room` = 2.6.1 |
| `androidx.room:room-ktx` | 2.6.1 | `room` = 2.6.1 |
| `androidx.room:room-compiler` (ksp) | 2.6.1 | `room` = 2.6.1 |
| `androidx.room:room-testing` | 2.6.1 | `room` = 2.6.1 |
| `net.zetetic:android-database-sqlcipher` (×2: impl + androidTest) | 4.5.4 | `sqlcipher` = 4.5.4 |
| `androidx.sqlite:sqlite` | 2.4.0 | `sqlite` = 2.4.0 |
| `androidx.appcompat:appcompat` | 1.7.0 | `appcompat` = 1.7.0 |
| `org.jetbrains.kotlinx:kotlinx-coroutines-android` (×2: :app + :sealer) | 1.9.0 | `coroutines` = 1.9.0 |
| `org.jetbrains.kotlinx:kotlinx-coroutines-test` (×2: test + androidTest) | 1.9.0 | `coroutines` = 1.9.0 |
| `com.squareup.okhttp3:okhttp` | 4.12.0 | `okhttp` = 4.12.0 |
| `org.jetbrains.kotlinx:kotlinx-serialization-cbor` | 1.7.3 | `kotlinx-serialization` = 1.7.3 |
| `org.jetbrains.kotlinx:kotlinx-serialization-json` | 1.7.3 | `kotlinx-serialization` = 1.7.3 |
| `io.github.jaredmdobson:concentus` | 1.0.2 | `concentus` = 1.0.2 |
| `androidx.compose:compose-bom` (platform) | 2024.12.01 | `compose-bom` = 2024.12.01 |
| `androidx.activity:activity-compose` | 1.9.3 | `activity-compose` = 1.9.3 |
| `org.maplibre.gl:android-sdk` | 13.3.1 | `maplibre` = 13.3.1 |
| `androidx.camera:camera-camera2` | 1.3.4 | `camerax` = 1.3.4 |
| `androidx.camera:camera-lifecycle` | 1.3.4 | `camerax` = 1.3.4 |
| `androidx.camera:camera-view` | 1.3.4 | `camerax` = 1.3.4 |
| `com.google.zxing:core` | 3.5.3 | `zxing` = 3.5.3 |
| `junit:junit` | 4.13.2 | `junit` = 4.13.2 |
| `androidx.test.ext:junit` | 1.2.1 | `androidx-test-junit` = 1.2.1 |
| `androidx.test:runner` | 1.6.2 | `androidx-test-runner` = 1.6.2 |
| `com.chaquo.python.runtime:chaquopy_java` (:sealer compileOnly) | 17.0.0 | `chaquopy` = 17.0.0 |

### Deliberately left inline (not catalog versions)

| Item | Location | Reason |
|---|---|---|
| foojay-resolver-convention `1.0.0` | `android/settings.gradle` | The settings script's `plugins {}` block is evaluated before the generated `libs` accessors exist, so the catalog cannot express it. (Matches the AWS SDK for Kotlin tutorial pattern: catalog present, foojay still literal in settings.) Pin unchanged. |
| `ndkVersion '27.0.12077973'` | `android/app/build.gradle` | AGP extension property, not a dependency version; the catalog cannot express it. |
| CMake `version '3.22.1'` | `android/app/build.gradle` | `externalNativeBuild.cmake.version`, not a dependency version. |
| Chaquopy Python `version '3.13'` | `android/sealer/build.gradle` | Embedded CPython interpreter version, not a Gradle dependency. |
| pip pins (`requests==2.34.2`, `certifi`, `urllib3`, `idna`, `charset-normalizer`) | `android/sealer/build.gradle` | Python packages, not Gradle dependencies. `requests` pin alignment is KA-30/GR-4, not this PR. |
| `versionName "0.1.0"`, `versionCode 1`, `compileSdk`/`minSdk`/`targetSdk` | `android/app/build.gradle` | App version / SDK levels, not dependency versions. |
| Compose UI libs (`ui`, `ui-graphics`, `ui-tooling-preview`, `material3`, `ui-tooling`) | `android/app/build.gradle` | Version-less by design — the `compose-bom` platform entry (now cataloged) drives their versions. No version existed to move. |
| `org.jetbrains.kotlin.plugin.parcelize` | `android/app/build.gradle` | Applied with no version (resolved from the Kotlin plugin on the build classpath), unchanged. No pin to move. |
| `sealerprobe/` module | untouched | Not included in `settings.gradle` (`:app`, `:sealer` only); its deletion + pin alignment is KA-30. Out of scope here. |

No dependency coordinates, plugin IDs, repository declarations, or build logic
were changed. No workflow files touched.

### Verification

- **No local Gradle run possible:** no Android SDK / Java / Gradle on this VM,
  so resolution is **CI-only** (`assembleDebug` + `testDebugUnitTest` per the
  KA-16 acceptance). Do not merge on this PR's say-so alone — CI must resolve
  the catalog green first.
- **Mechanical before/after check (this VM):** a script extracted all 38
  versioned coordinates from the `main` versions of the three build files,
  resolved all 43 catalog references in the new files through the TOML
  (6 root plugin declarations + 5 `:app` plugin applications + 32 library
  references), and compared the resolved sets: **zero missing, zero extra,
  zero version differences**. (Reference count differs by design: `:app`'s 5
  plugin applications were version-less ids before and now resolve via the
  catalog to the same versions the root declares.)
- **Grep guard (manual):** after the change, no `group:name:version` literal
  remains in any of the three `build.gradle` files. Remaining version-like
  literals are exactly the documented exceptions above.
- TOML parses cleanly (validated with Python `tomllib`); no accessor
  collisions (e.g. no alias is both a leaf and a group — the version-less
  Compose UI libs were deliberately left as string literals for this reason).
