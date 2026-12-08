## CV-11 — Pack 2 close/backpressure discipline on existing camera code

Makes the Pack 2 discipline explicit on the three existing camera sites. No camera behaviour changes; no new camera surface.

### Per-site summary

**1. `ChatTerminal.kt` — capture path (`TacticalCamera`, `onCaptureSuccess`) — CHANGED**
`image.close()` was called on the success path only. It now runs in a `finally`, so the frame is released on every path, including an exception between capture and close (e.g. if `onCapture` throws). Single close, exactly once. The `toJpegBytes()` helper is unchanged (it already wraps everything in `runCatching`).

**2. `ChatTerminal.kt` (`TacticalCamera`) + `QrCameraScanner.kt` (`QrScanner`) — backpressure — DOCUMENTED, no code change**
A comment at both `LifecycleCameraController` bind sites now records the posture: the controller's `setImageAnalysisAnalyzer` exposes **no** backpressure strategy, so `STRATEGY_KEEP_ONLY_LATEST` **cannot** be set there and this PR does not claim it is. The controller's internal analysis runs `KEEP_ONLY_LATEST` by CameraX default. A future analyzer on a raw `ImageAnalysis.Builder` (CV-3) must set it explicitly there. The `TacticalCamera` controller is preview + single-shot capture only — no analyzer is ever attached, so there is no frame stream whose backpressure needs setting.

**3. `QrCameraScanner.kt` (`QrAnalyzer.analyze`) — ALREADY CORRECT, untouched**
`image.close()` was already in a `finally` (with `reader.reset()`), closing every frame exactly once regardless of outcome. Left untouched; the new test pins it so a future refactor cannot regress it.

**4. `CredentialActivity.kt` — dead imports — REMOVED (optional CV-11 leg)**
Six unused ZXing decode imports left over from before the `QrAnalyzer` extraction (`BinaryBitmap`, `DecodeHintType`, `MultiFormatReader`, `NotFoundException`, `PlanarYUVLuminanceSource`, `HybridBinarizer`). Only the encode side is used (`QRCodeWriter` / `BarcodeFormat` / `EncodeHintType`).

### New test

`CameraCloseDisciplineTest` (JVM, repo's established `SourceScan` shape — the JVM cannot run CameraX): asserts `onCaptureSuccess` and `QrAnalyzer.analyze` each close in `finally` exactly once, both bind sites stay on the controller path (no `ImageAnalysis.Builder`, no `setBackpressureStrategy`), the backpressure comment is present at both sites, and the dead decode imports are gone from `CredentialActivity`.

### Deliberately NOT changed

- Camera behaviour: preview, analysis, capture, QR decode — all untouched.
- No `KEEP_ONLY_LATEST` setter added anywhere: the controller API does not allow it (see above).
- No surrounding-code refactor; no other production files; no `.github/workflows/*`.
- No manifest change — both QR hosts / `MainActivity` declaration is KA-1's scope, not this PR's.

### Verification

- **CI-only on this PR** (no Android SDK / Java / Gradle on the build VM): `testDebugUnitTest` + `assembleDebug` must pass. No local build/test claim is made.
- **Glenn-side device step (KA-1-gated):** after KA-1 declares the camera hosts, on the Moto G open the QR scanner, scan a code, leave and re-enter the scanner, then open the tactical viewfinder and capture a photo — confirm no CameraX "camera already in use" error on re-entry and the QR scan still decodes. (Device leg is gated on KA-1 because both QR hosts are currently undeclared in the manifest; the code change itself is compile-time-safe.)

### Notes

- Base: `main` `4a12e4c`. Does not touch PR #80 (KP-5) or #81 (LA-3+BG-6) files.
- No credential-shaped literals in this diff (leak-scan gate safe).
