#!/usr/bin/env bash
# tools/release_build_gate.sh
# ============================================================
# As Above, So Below. As Within, So Without.
# The Future Dictates the Past and the Past is Always Present.
# ============================================================
#
# P19 (X-M19) — release build gate (VM/laptop-runnable, CI-independent).
#
# Proves the release-mode compilation path works: `flutter build apk
# --release` from the current tree, packaged and signed — with a THROWAWAY
# keystore generated for this run only, never the upload key.
#
# What it proves:
#   * the release variant compiles (Dart AOT + R8 minify) and packages
#     into an APK from the current tree;
#   * the APK is signed, and signed with THIS RUN'S throwaway key (the
#     signer CN is checked) — not the debug key, not the upload key.
#
# What it does NOT prove:
#   * upload-key signing (D2-gated: the real keystore lives on Glenn's
#     machine; this script never touches it and never ships an artifact);
#   * on-device behaviour, Play upload, or anything about the harness.
#   The APK is deleted at the end of every run, pass or fail. The gate
#   proves the path, it does not produce a releasable artifact.
#
# Prerequisites (checked up front, loud failure when absent):
#   * a JDK providing `keytool` (generates the throwaway keystore and
#     reads the APK signer);
#   * an Android SDK (ANDROID_HOME or ANDROID_SDK_ROOT, or ~/Android/sdk,
#     or /usr/lib/android-sdk);
#   * `flutter` on PATH.
#
# Safety around android/key.properties:
#   * If the file already exists (a real key config, e.g. Glenn's laptop),
#     it is BACKED UP to build/release-gate/key.properties.bak, replaced
#     for the build, and RESTORED by the exit trap. It is never deleted.
#   * If it does not exist (a fresh clone / this VM), the temporary one
#     is REMOVED by the trap.
#   * A kill -9 mid-run defeats the trap: the backup, if one was made, is
#     at build/release-gate/key.properties.bak — restore it by hand. The
#     leftover temporary key.properties points at a keystore that was
#     deleted with build/release-gate/, so a later release build fails
#     CLOSED (invariant 14) rather than silently debug-signing.
#
# Usage:
#   tools/release_build_gate.sh
#
# Exit status: 0 when the release build + signer check pass; non-zero with
# a named reason otherwise. This script is NOT wired into CI (the workflow
# half of X-M19 is Glenn's browser/laptop patch) — run it on a machine
# with an Android SDK.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GATE_DIR="$ROOT/build/release-gate"
KEYSTORE="$GATE_DIR/throwaway.jks"
KEYPROPS="$ROOT/android/key.properties"
KEYPROPS_BACKUP="$GATE_DIR/key.properties.bak"
APK="$ROOT/build/app/outputs/flutter-apk/app-release.apk"
THROWAWAY_CN="Release Gate (throwaway)"

fail() {
  echo "release_build_gate: FAIL: $*" >&2
  exit 1
}

# Cleanup runs on every exit (success, failure, INT, TERM — not KILL).
# Order matters: restore/remove key.properties FIRST, then delete the
# scratch dir (which holds the backup) and the APK.
cleanup() {
  if [ -f "$KEYPROPS_BACKUP" ]; then
    mv -f "$KEYPROPS_BACKUP" "$KEYPROPS"
    echo "release_build_gate: restored existing android/key.properties"
  else
    rm -f "$KEYPROPS"
  fi
  rm -rf "$GATE_DIR"
  rm -f "$APK"
}
trap cleanup EXIT

# --- Prerequisites: fail loudly, before touching anything. ---

command -v keytool >/dev/null 2>&1 \
  || fail "keytool not found — install a JDK (it generates the throwaway keystore and reads the APK signer)"

SDK_ROOT="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}"
if [ -z "$SDK_ROOT" ]; then
  for candidate in "$HOME/Android/sdk" "/usr/lib/android-sdk"; do
    if [ -d "$candidate" ]; then SDK_ROOT="$candidate"; break; fi
  done
fi
[ -n "$SDK_ROOT" ] && [ -d "$SDK_ROOT" ] \
  || fail "no Android SDK found — set ANDROID_HOME (or ANDROID_SDK_ROOT) to an SDK that has platforms;android-36 and build-tools;36.0.0, or install one under ~/Android/sdk"

command -v flutter >/dev/null 2>&1 \
  || fail "flutter not on PATH"

# --- Throwaway keystore + temporary key.properties. ---

rm -rf "$GATE_DIR"
mkdir -p "$GATE_DIR"

if [ -f "$KEYPROPS" ]; then
  cp "$KEYPROPS" "$KEYPROPS_BACKUP"
  echo "release_build_gate: existing android/key.properties backed up (restored on exit)"
fi

keytool -genkeypair \
  -keystore "$KEYSTORE" \
  -alias throwaway \
  -keyalg RSA -keysize 2048 -validity 1 \
  -storepass throwaway -keypass throwaway \
  -dname "CN=$THROWAWAY_CN, OU=Recovery For All, O=Recovery" \
  -noprompt \
  || fail "keytool could not generate the throwaway keystore"

# The passwords below are THROWAWAY literals for a key deleted at the end
# of this run. They are not secrets and must never be reused for a real key.
cat > "$KEYPROPS" <<EOF
storeFile=$KEYSTORE
keyAlias=throwaway
keyPassword=throwaway
storePassword=throwaway
EOF

# --- Release build from the current tree. ---

echo "release_build_gate: building release APK from $ROOT"
(cd "$ROOT" && flutter pub get) \
  || fail "flutter pub get failed"
(cd "$ROOT" && flutter build apk --release --no-pub) \
  || fail "flutter build apk --release failed"

[ -s "$APK" ] \
  || fail "release APK missing or empty at $APK"

# --- Signer check: the APK must be signed with THIS run's throwaway key. ---

SIGNER="$(keytool -printcert -jarfile "$APK" 2>/dev/null \
  | grep -F "Owner:" || true)"
case "$SIGNER" in
  *"CN=$THROWAWAY_CN"*)
    ;;
  *)
    fail "APK signer is not the throwaway key (got: ${SIGNER:-<none>}) — refusing to call this a pass"
    ;;
esac

APK_SIZE="$(wc -c < "$APK" | tr -d ' ')"
echo "release_build_gate: PASS"
echo "release_build_gate: release APK built and packaged ($APK_SIZE bytes), signed with the throwaway key ($THROWAWAY_CN)"
echo "release_build_gate: proved: release-mode compile + package + sign from the current tree"
echo "release_build_gate: NOT proved: upload-key signing (D2-gated), on-device behaviour, Play upload"
echo "release_build_gate: artifact discarded (deleted by the exit trap); this gate ships nothing"
