#!/usr/bin/env bash
# tools/adb_smoke.sh
# ============================================================
# As Above, So Below. As Within, So Without.
# The Future Dictates the Past and the Past is Always Present.
# ============================================================
#
# Q19 (D-F3, Pack 3 §3.2): ADB smoke test for Recovery for All.
#
# Installs a release APK on a connected device, launches it, waits for the
# main activity to resume, and sweeps logcat for FATAL / Flutter errors.
# Device state changed by this script is restored in the same run.
#
# Usage:
#   SERIAL=<device-serial> tools/adb_smoke.sh [path/to/app-release.apk]
#
#   SERIAL       Required, from the environment — never hardcoded. Device
#                serials live in SESSION_HANDOFF.md, never in this script.
#   APK          Optional. Defaults to the standard Flutter release path
#                build/app/outputs/flutter-apk/app-release.apk.
#   FONT_SCALE   Optional. When set, the script records the device's current
#                font_scale, sets it for the run, and restores it on exit.
#                Unset: font scale is left untouched.
#   DISABLE_ANIMATIONS=1
#                Optional. When set, animation scales are recorded, set to 0
#                for the run, and restored on exit. Unset: left untouched.
#
# What the script does NOT do:
# - It does NOT treat `am start -W` status as the pass signal. The splash
#   alone runs ~12 s, so `am start` returns `Status: timeout` for this app
#   and that looks like failure and isn't (blueprints/lessons-learned.md).
#   The pass signal is `mResumedActivity` showing
#   com.recoveryforall/.MainActivity within a bounded 60 s poll.
# - It does NOT use a bare `back` or an `am start -n` with only -a/-c +
#   package: the latter silently no-ops here and leaves the launcher
#   foreground (lessons-learned). The full component name is always used.
#
# Device run of this script is Glenn-side; the script itself has never been
# run against a device from this VM. A pass is recorded per run in
# docs/qa/runs/<date>_<sha>.json (see docs/qa/README.md, Q21/D15).

set -euo pipefail

PACKAGE='com.recoveryforall'
ACTIVITY='com.recoveryforall/.MainActivity'
EXPECTED_SIGNER='CN=Glenn Lee Clark IV, OU=Recovery For All, O=Recovery'
POLL_TIMEOUT_SECONDS=60

if [[ -z "${SERIAL:-}" ]]; then
  echo "usage: SERIAL=<device-serial> $0 [path/to/app-release.apk]" >&2
  echo "SERIAL comes from the environment and is never hardcoded." >&2
  exit 2
fi

APK="${1:-build/app/outputs/flutter-apk/app-release.apk}"

if ! command -v adb >/dev/null 2>&1; then
  echo "adb not found on PATH" >&2
  exit 2
fi

if [[ ! -f "$APK" ]]; then
  echo "APK not found: $APK" >&2
  exit 2
fi

# --- Device state we may change, recorded so the EXIT trap can restore it.
# The AGENTS.md rule: device state is left clean. Only values this run
# actually changed are restored, and only to the values recorded here.
RESTORE_FONT_SCALE=''
RESTORE_ANIMATOR_SCALE=''
RESTORE_WINDOW_SCALE=''
RESTORE_TRANSITION_SCALE=''

cleanup() {
  local status=$?
  if [[ -n "$RESTORE_FONT_SCALE" ]]; then
    adb -s "$SERIAL" shell settings put system font_scale "$RESTORE_FONT_SCALE" >/dev/null 2>&1 || true
    echo "restored font_scale to $RESTORE_FONT_SCALE"
  fi
  if [[ -n "$RESTORE_ANIMATOR_SCALE" ]]; then
    adb -s "$SERIAL" shell settings put global animator_duration_scale "$RESTORE_ANIMATOR_SCALE" >/dev/null 2>&1 || true
    adb -s "$SERIAL" shell settings put global window_animation_scale "$RESTORE_WINDOW_SCALE" >/dev/null 2>&1 || true
    adb -s "$SERIAL" shell settings put global transition_animation_scale "$RESTORE_TRANSITION_SCALE" >/dev/null 2>&1 || true
    echo "restored animation scales to animator=$RESTORE_ANIMATOR_SCALE window=$RESTORE_WINDOW_SCALE transition=$RESTORE_TRANSITION_SCALE"
  fi
  exit "$status"
}
trap cleanup EXIT

echo "device: $SERIAL"
echo "apk: $APK"

STATE="$(adb -s "$SERIAL" get-state 2>&1)"
if [[ "$STATE" != 'device' ]]; then
  echo "device $SERIAL is not ready (adb get-state: $STATE)" >&2
  exit 1
fi

# Optional font scale for the run; record-then-set so the trap restores it.
if [[ -n "${FONT_SCALE:-}" ]]; then
  RESTORE_FONT_SCALE="$(adb -s "$SERIAL" shell settings get system font_scale | tr -d '\r')"
  echo "font_scale: current $RESTORE_FONT_SCALE -> $FONT_SCALE for this run"
  adb -s "$SERIAL" shell settings put system font_scale "$FONT_SCALE"
fi

# Optional animation disable for the run; record-then-set, trap restores.
if [[ "${DISABLE_ANIMATIONS:-}" == '1' ]]; then
  RESTORE_ANIMATOR_SCALE="$(adb -s "$SERIAL" shell settings get global animator_duration_scale | tr -d '\r')"
  RESTORE_WINDOW_SCALE="$(adb -s "$SERIAL" shell settings get global window_animation_scale | tr -d '\r')"
  RESTORE_TRANSITION_SCALE="$(adb -s "$SERIAL" shell settings get global transition_animation_scale | tr -d '\r')"
  echo "animations: disabling for this run (animator=$RESTORE_ANIMATOR_SCALE window=$RESTORE_WINDOW_SCALE transition=$RESTORE_TRANSITION_SCALE)"
  adb -s "$SERIAL" shell settings put global animator_duration_scale 0
  adb -s "$SERIAL" shell settings put global window_animation_scale 0
  adb -s "$SERIAL" shell settings put global transition_animation_scale 0
fi

# (1) Clear logcat so the FATAL / Flutter sweep below covers this run only.
adb -s "$SERIAL" logcat -c

# Signer check (invariant 14): a release build must carry the upload key,
# never a debug signature. Best-effort — apksigner may not be on PATH on
# every machine; a mismatch fails, a missing apksigner warns and continues.
if command -v apksigner >/dev/null 2>&1; then
  if apksigner verify --print-certs "$APK" 2>/dev/null | grep -qF "$EXPECTED_SIGNER"; then
    echo "signer: $EXPECTED_SIGNER"
  else
    echo "signer mismatch: expected '$EXPECTED_SIGNER' in apksigner output" >&2
    apksigner verify --print-certs "$APK" 2>&1 | grep -i 'certificate DN' >&2 || true
    exit 1
  fi
else
  echo "warning: apksigner not on PATH — signer NOT verified; confirm the signer DN by hand (AGENTS.md §5)" >&2
fi

# (2) Release install, preserving data.
adb -s "$SERIAL" install -r "$APK"

# (3) Launch. Its status is NOT the pass signal: the splash alone runs
# ~12 s, so this returns `Status: timeout` on a healthy launch.
echo "launching $ACTIVITY ..."
START_OUTPUT="$(adb -s "$SERIAL" shell am start -W -n "$ACTIVITY" 2>&1 || true)"
echo "$START_OUTPUT"

# (4) Poll with a condition (Pack 3 §3.2 `waitUntil` shape): loop
# `dumpsys activity activities` until mResumedActivity shows our activity,
# bounded at 60 s. Fail if it never resumes.
echo "waiting up to ${POLL_TIMEOUT_SECONDS}s for $ACTIVITY to resume ..."
RESUMED=0
for _ in $(seq 1 "$POLL_TIMEOUT_SECONDS"); do
  if adb -s "$SERIAL" shell dumpsys activity activities 2>/dev/null \
      | grep -m1 'mResumedActivity' \
      | grep -qF "$ACTIVITY"; then
    RESUMED=1
    break
  fi
  sleep 1
done
if [[ "$RESUMED" -ne 1 ]]; then
  echo "FAIL: $ACTIVITY did not resume within ${POLL_TIMEOUT_SECONDS}s" >&2
  exit 1
fi
echo "resumed: $ACTIVITY"

# (5) FATAL check (Pack 3 §3.2 verbatim shape) + Flutter-error sweep of the
# same logcat window. Any hit fails the run.
if adb -s "$SERIAL" logcat -d -s AndroidRuntime:E 2>/dev/null | grep -q 'FATAL EXCEPTION'; then
  echo "FAIL: FATAL EXCEPTION in logcat" >&2
  adb -s "$SERIAL" logcat -d -s AndroidRuntime:E 2>/dev/null | grep 'FATAL EXCEPTION' >&2
  exit 1
fi
FLUTTER_ERRORS="$(adb -s "$SERIAL" logcat -d -s flutter:E 2>/dev/null || true)"
if [[ -n "$FLUTTER_ERRORS" ]]; then
  echo "FAIL: Flutter errors in logcat" >&2
  echo "$FLUTTER_ERRORS" >&2
  exit 1
fi
echo "logcat: no FATAL EXCEPTION, no Flutter errors"

# (6) Restore happens in the EXIT trap, in the same run — including on
# failure above, so a failed smoke never leaves the device dirty.
echo "PASS: smoke clean on $SERIAL"
