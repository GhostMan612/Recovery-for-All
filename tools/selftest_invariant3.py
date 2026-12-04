"""Self-test for invariant 3 (SharedPreferences keys are live user data).

A gate that cannot fail is worse than no gate. Invariant 3's original
failure mode was exactly that: REQUIRED_KEYS listed keys KEY_PAT could not
see, so a rename of any of them passed the gate silently (M11 — the gate
was blind to ~65 of ~77 prefs keys, and the audit's own count of 12 listed
keys was itself wrong; the code listed 11).

This test proves three things about the real gate (imported, not copied —
a duplicated regex can drift from the gate it claims to test):

  1. Every REQUIRED_KEYS entry is visible to KEY_PAT. A listed-but-
     unscannable key is not a pin (lessons-learned L31): if this fails,
     the gate would pass while the key it claims to pin is unguarded.
  2. The colliding non-prefs literals do NOT match KEY_PAT. The pattern
     is prefix-based in places, and the prefixes were chosen to avoid
     exactly these lookalikes; a match here would pollute the "unexpected
     keys" note forever and train everyone to ignore it.
  3. Mutating a real copy of lib/ makes the gate go red in the right way:
     deleting a pinned key, renaming it in its owner file only, and
     dropping a dynamic-key template each produce the expected failure;
     adding a new literal under a covered prefix surfaces as an
     "unexpected keys" note; the unmutated copy passes clean.

It also declares, as KNOWN_GAPS, the shapes the gate provably CANNOT catch.
That block is load-bearing: it is the written record of where this gate
stops. Do not widen KEY_PAT to close them — the collision list in case 2
is why the pattern is shaped the way it is.
"""
import io
import shutil
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LIB = ROOT / "lib"

sys.path.insert(0, str(ROOT / "tools"))
from verify_invariants import (  # noqa: E402
    DYNAMIC_KEYS,
    KEY_PAT,
    REQUIRED_KEYS,
    check_prefs_keys,
)

failed = 0


def check(name, ok, detail=""):
    global failed
    print("%-8s %-6s %s %s" % ("CAUGHT" if ok else "clean",
                               "ok" if ok else "WRONG", name, detail))
    if not ok:
        failed += 1


# --- 1. Every pinned key must be visible to the scanner --------------------
for key in sorted(REQUIRED_KEYS):
    hit = KEY_PAT.search("'%s'" % key)
    check("KEY_PAT sees %s" % key, bool(hit) and hit.group(1) == key)

# --- 2. Colliding non-prefs literals must NOT match -------------------------
# Secure-storage keys, Drift row/record ids, Firestore collections,
# notification channel id, alert type, and action-type strings. Each was
# verified in lib/ on main 41fc2a7 as NOT a SharedPreferences key.
NOT_PREFS = [
    # Secure storage (FlutterSecureStorage).
    "journal_master_key_v1",
    "journal_pin_hash_v1",
    "journal_pin_salt_v1",
    "fellowship_id_public_v1",
    "fellowship_id_private_v1",
    "sponsor_link_public_v1",
    "sponsor_link_private_v1",
    "daily_trial_salt_v1",
    "recovery_db_sqlcipher_key_v1",
    # Drift row / coordinator ids.
    "active_pet",
    "active_meta",
    # Firestore collections.
    "circle_v2",
    "sponsor_bundles",
    # Drift record ids in EncryptedWorksheetService.
    "steps_vault_v1",
    "cbt_tool_worksheets_v1",
    "relapse_safety_plan_v1",
    "tactical_playbooks_v1",
    # Notification channel id / alert type.
    "sos_persistent",
    "sos_triggered",
    # Action-type strings (not keys at all).
    "meeting_self_report",
    "meeting_peer_attestation",
    "step_work",
    "step_milestone",
    "walk_verified",
    "walk_manual",
    "daily_pledge",
    "daily_reflection",
    "daily_grounding",
    "daily_gratitude",
    "daily_check_in",
    "daily_intentions",
    "daily_cost",
]
for literal in NOT_PREFS:
    hit = KEY_PAT.search("'%s'" % literal)
    check("KEY_PAT ignores %s" % literal, not hit)

# --- 3. Dynamic families: base + template present in the real owner -------
for base, template, owner in DYNAMIC_KEYS:
    text = io.open(LIB / owner, encoding="utf-8").read()
    if base is not None:
        check("dynamic base %s in %s" % (base, owner), base in text)
    check("dynamic template %s in %s" % (template, owner), template in text)

# --- 4. Mutations on a real copy of lib/ must go red -----------------------
with tempfile.TemporaryDirectory() as tmp:
    copy = Path(tmp) / "lib"
    shutil.copytree(LIB, copy)

    # Baseline: the unmutated copy passes with no unexpected keys.
    base_failures, base_notes = check_prefs_keys(copy)
    check("unmutated lib/ passes", not base_failures, str(base_failures))
    check("unmutated lib/ has no unexpected keys", not base_notes,
          str(base_notes))

    # (a) Deleting a pinned key entirely.
    pet = copy / "services" / "recovery_pet_service.dart"
    pet_text = io.open(pet, encoding="utf-8").read()
    io.open(pet, "w", encoding="utf-8").write(
        pet_text.replace("'recovery_pet_v1'", "'recovery_pet_v2'"))
    failures, _ = check_prefs_keys(copy)
    check("renamed recovery_pet_v1 fails",
          any("recovery_pet_v1" in f for f in failures), str(failures))
    io.open(pet, "w", encoding="utf-8").write(pet_text)

    # (b) Renaming in the owner file only (the partial-rename trap: the key
    # still exists somewhere, so a set-only check would pass).
    # gguf_download_dismissed_v1's literal lives in two files: its owner
    # (chatbot_screen.dart, where it is defined) and settings_screen.dart
    # (which removes it). Renaming only the owner's copy must fail as an
    # owner failure, not as a missing key.
    gguf_screen = copy / "screens" / "chatbot_screen.dart"
    gguf_screen_text = io.open(gguf_screen, encoding="utf-8").read()
    io.open(gguf_screen, "w", encoding="utf-8").write(
        gguf_screen_text.replace("'gguf_download_dismissed_v1'",
                                 "'gguf_download_dismissed_v2'"))
    failures, _ = check_prefs_keys(copy)
    check("owner-only rename of gguf_download_dismissed_v1 fails",
          any("gguf_download_dismissed_v1" in f and "owner" in f
              for f in failures),
          str(failures))
    io.open(gguf_screen, "w", encoding="utf-8").write(gguf_screen_text)

    # (c) Dropping a dynamic-key template.
    battles = copy / "features" / "game" / "application" / \
        "battle_session_service.dart"
    battles_text = io.open(battles, encoding="utf-8").read()
    io.open(battles, "w", encoding="utf-8").write(
        battles_text.replace("'${_keyBattles}_date'", "'${_keyBattles}_day'"))
    failures, _ = check_prefs_keys(copy)
    check("dropped dynamic template fails",
          any("${_keyBattles}_date" in f for f in failures), str(failures))
    io.open(battles, "w", encoding="utf-8").write(battles_text)

    # (d) A new literal under a covered prefix surfaces as unexpected.
    gguf = copy / "services" / "gguf_model_service.dart"
    gguf_text = io.open(gguf, encoding="utf-8").read()
    io.open(gguf, "w", encoding="utf-8").write(
        gguf_text.replace("'gguf_enabled_v1'",
                          "'gguf_enabled_v1'\n  static const String _keyNew = 'gguf_new_model_v1';"))
    _, notes = check_prefs_keys(copy)
    check("new gguf_ key is noted as unexpected",
          any("gguf_new_model_v1" in n for n in notes), str(notes))
    io.open(gguf, "w", encoding="utf-8").write(gguf_text)

# Shapes the gate CANNOT catch, listed so the boundary is explicit rather
# than accidental. These are covered by the comment in verify_invariants.py
# (invariant 3, DYNAMIC_KEYS), not by a pattern:
KNOWN_GAPS = [
    # The privacy-consent template check covers only the '$keyPrefix${cap'
    # head, so a change to the capability-name expression after it (e.g.
    # '${capability.name}' -> '${capability.value}') is invisible.
    "'$keyPrefix${capability.name}' tail change (head-only template check)",
    # A brand-new dynamic family — a new base constant interpolated in a
    # new file — is invisible until it is added to DYNAMIC_KEYS.
    "new dynamic family (not yet in DYNAMIC_KEYS)",
    # A brand-new literal prefs key under a prefix KEY_PAT does not cover:
    # the "unexpected keys" note only fires for covered prefixes.
    "'brand_new_prefix_key_v1' (uncovered prefix)",
    # A rename applied consistently to a base constant and every use passes
    # this gate while orphaning stored data under the old key: the gate pins
    # the string, not the migration. Equally true of the literal keys.
    "consistent rename (gate pins the string, not the migration)",
    # Secure-storage keys are deliberately NOT pinned here; they are a
    # different store with their own rotation story.
    "'journal_master_key_v1' (secure storage, not prefs)",
]

for gap in KNOWN_GAPS:
    print("%-8s %-6s %s   <- documented blind spot, not covered by this gate"
          % ("clean", "gap", gap))

print()
print("Note: %d known gap(s) above are NOT covered by this gate and never"
      % len(KNOWN_GAPS))
print("      can be, without breaking the must-not-match cases in section 2.")
print("      Do not 'fix' KEY_PAT to close them — that is what breaks the")
print("      collision list. Record a new key in REQUIRED_KEYS + KEY_PAT")
print("      when it lands instead.")
print()
if failed:
    print("SELF-TEST FAILED: %d case(s) wrong" % failed)
    sys.exit(1)
print("SELF-TEST PASSED")
