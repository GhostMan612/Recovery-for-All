## KA-1 decision: RESTORE (not retire)

**Decision (coordinator, under Glenn's 6 Dec 2026 full authorization):** restore the
manifest declarations cut by `482c440`, do not retire the Spoke shell.

**Reasoning:** retiring would delete ~15,000 lines of the product core
(8,177-line `SovereignNodeService`, 2,467-line `MainActivity`, 2,032-line
`SecuritySettingsActivity`) to match a manifest cut silently by an unrelated UI
commit (`482c440`, "fix(ui): InAppBrowser WebSettings…", 11 Nov) that rewrote
the manifest 160 → 30 lines with no mention in its message. No decision record
anywhere retires the Spoke shell. Restoring declarations is the conservative,
reversible choice; retiring live code on the basis of a silent cut is not. The
dead shell is internally coherent, not bit-rotted: every spoke is still wired
(`MainActivity` renders all six `SpokeDestinations` composables;
`SpokeRoutes` launches all eight activities), and every other audit (SG-1–SG-3,
KP-2/KP-3, QT-D1, QA-2, KA-2/4/6/13) treats the shell as gated-on-KA-1, not
dead code to delete.

## What this PR restores

Source of truth: the pre-cut manifest (`eb13021` / `482c440^`), adjusted for
what main re-added since (PR #31 re-declared CAMERA / ACCESS_FINE_LOCATION /
RECORD_AUDIO — not duplicated; Vault re-added by `145a8f3` — not duplicated).

| Component | Lines | Restore |
|---|---|---|
| `MainActivity` | 2,467 | Declared, `exported=false`, `Theme.SovereignMantle` |
| `SecuritySettingsActivity` | 2,032 | Declared, `exported=false`, label "Settings" |
| `AncestryGraphActivity` | 97 | Declared, `exported=false`, label "Ancestry Graph" |
| `CredentialActivity` | 362 | Declared, `exported=false`, label "Signed Attribute Disclosure" |
| `MedicalActivity` | 418 | Declared, `exported=false`, label "Medical Directive" |
| `MedicalEmergencyActivity` | 120 | Declared, `exported=false`, `showWhenLocked` + `turnScreenOn` + `excludeFromRecents` |
| `HubPairingActivity` | 314 | Declared, `exported=false`, label "Hub Pairing" |
| `PeerEscrowActivity` | 283 | Declared, `exported=false`, label "Peer Escrow" |
| `SectorRecoveryActivity` | 563 | Declared, `exported=false`, label "Sector Key Recovery" |
| `SovereignNodeService` | 8,177 | Declared, `foregroundServiceType="dataSync\|microphone"` (as in `eb13021`) |
| `SovereignPttAccessibilityService` | 236 | Declared exactly as `eb13021` (`exported=true`, `BIND_ACCESSIBILITY_SERVICE`, intent-filter, `@xml/ptt_accessibility_service` — XML still in tree) |
| Splash | — | `USB_ACCESSORY_ATTACHED` intent-filter + `@xml/accessory_filter` meta-data restored (filter file still in tree) |
| Permissions | — | `NFC` (+ optional `android.hardware.nfc` feature), `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_DATA_SYNC`, `FOREGROUND_SERVICE_MICROPHONE`, `WAKE_LOCK`, `POST_NOTIFICATIONS`, `MODIFY_AUDIO_SETTINGS`, `BLUETOOTH_SCAN` / `CONNECT` / `ADVERTISE`, `NEARBY_WIFI_DEVICES` (`neverForLocation`), `MANAGE_EXTERNAL_STORAGE`, `USE_FULL_SCREEN_INTENT`, `CHANGE_WIFI_MULTICAST_STATE`, `CHANGE_WIFI_STATE`, `com.termux.permission.RUN_COMMAND`, `<queries>` for `com.termux`, optional features (usb host/accessory, ble, wifi aware/direct, compass) |
| `HIDE_OVERLAY_WINDOWS` | — | **Kept, not removed** — SG-4 corrected the "unused" claim (`BaseSecureActivity.kt:47` calls `window.setHideOverlayWindows(true)`) |

Deliberately **not** restored: `ACCESS_COARSE_LOCATION` stays removed (only the
fine fix is used). `ACCESS_WIFI_STATE` stays `tools:node="remove"` as on main —
`eb13021` declared it, but the KA-1 brief's restore list omits it; re-adding it
is a follow-up if the Wi-Fi Direct code needs it. Library manifests
(`android/sealer/`, `android/sealerprobe/`) untouched — they declare only
`INTERNET`.

## Doc corrections (same PR)

- `SplashActivity.kt:34` KDoc — fixed: the handoff goes to `ResearchActivity`,
  not `MainActivity` (stale since the Research shell replaced the launch path).
- `SovereignPaths.kt:16–23`, `SecuritySettingsActivity.kt:299–302`
  ("`MANAGE_EXTERNAL_STORAGE` … this app already declares") and
  `MainActivity.kt:814–816` (BT permissions "declared in the manifest") were
  **false** at this head and become **true again via this restore** — their text
  is unchanged, the manifest is the correction.
- `BootConfigHolder.kt:4–16` ("seeded once by `MainActivity`" / "only activity
  that ever receives a `BootConfiguration`") is still stale — `ResearchActivity.kt:90`
  also seeds it now — but reconciling it belongs to whichever PR settles the
  launch path (decision (b) below), so it is left untouched here and flagged.

## Scope boundary — what this PR does NOT do

1. **No launch-path re-point.** `SplashActivity.kt:175` still forwards to
   `ResearchActivity`. Restoring declarations alone does **not** make
   `MainActivity` (or any restored component) reachable — it is not exported
   and has no intent-filter. Re-pointing Splash back to `MainActivity` is a
   **second, separate Glenn decision**, explicitly not part of KA-1.
2. **No KP-2 settlement.** The service declaration uses `dataSync|microphone`
   as in `eb13021`; KP-2's FGS-type product decision (always-on node vs bounded
   sync) stays open.
3. **`ShellGuardTest.kt:224–235` left unchanged — KNOWN-STALE TEST, flagged.**
   It asserts "Splash must forward the validated destination to MainActivity",
   which is false (Splash forwards to `ResearchActivity`), but it passes
   because it only string-matches `putExtra`. Fixing it now would lock in
   either launch path by test; it must be fixed by whichever PR touches the
   launch-path decision.

## Declared ≠ reachable (bonus correction)

`VaultActivity` is declared but **unreachable from the live path**: its only
launchers are `SpokeRoutes.openVault` (dead shell) and `MedicalActivity.kt:130`
(dead). `ResearchActivity.kt` contains zero `startActivity` calls and zero
references to any undeclared component. Restoring declarations does not make
anything reachable — it makes components launchable and `ActivityScenario`-
testable again.

## What this unblocks (without building any of it)

KA-2/SG-15, KA-4/SG-16, KA-6/SG-18, KA-13, KA-15, KP-2/KP-3, KP-16/25/30/34/35,
QA-2, QA-6/10, SG-1–SG-4, and QT-D1's `ActivityScenario` gate (which requires
the activity declared in the manifest). None of those plans is implemented here.

## Verification

- `AndroidManifest.xml` parses as well-formed XML (`python3 xml.etree.ElementTree`, exit 0).
- Grep-verified: all 9 restored activities + both services declared exactly
  once each, every class exists in the tree, no duplicate declarations or
  permissions. Post-restore counts: 13 activities + 2 services = 15 components
  (4 → 15).
- **CI-only for compilation:** no Java/Android SDK on this VM, so no local
  build or test run is claimed. Verification is `testDebugUnitTest` +
  `assembleDebug` on this PR.
- Device acceptance N/A for declarations; launch-path/device behavior is
  unchanged (Splash still forwards to `ResearchActivity`).

Full decision brief: `~/workspace/recovery-prs/scope/ka1-brief.md` (KA-1 RESTORE
recommendation, per-component evidence table, dependency map).
