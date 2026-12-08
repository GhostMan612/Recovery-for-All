#!/usr/bin/env python3
"""Gate: architecture invariants that prose warnings cannot enforce.

The Phase 8/9 handoff documents several rules as markdown bullets. A
markdown bullet drifts; this file fails the build instead. Each invariant
below corresponds to a rule that has ALREADY caused or nearly caused a real
defect, so the failure mode is explicit rather than hypothetical.

Usage: python tools/verify_invariants.py
Exit code 0 = pass, 1 = fail.
"""
import io
import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LIB = ROOT / "lib"
MAIN = LIB / "main.dart"
PROVIDERS = LIB / "core" / "providers.dart"
CARD_FILES = {
    LIB / "widgets" / "dashboard_cards.dart",
    LIB / "widgets" / "dashboard_sections.dart",
}

failures = []
notes = []


def read(path):
    with io.open(path, encoding="utf-8", errors="ignore") as fh:
        return fh.read()


# ---------------------------------------------------------------------------
# 1. One database instance.
#
# `databaseProvider` lazily constructs a RecoveryDatabase. main.dart also
# builds one. Without the override, providers that watch databaseProvider get
# a SECOND SQLCipher connection to the same encrypted file, with its own key
# read. This was a real latent boot bug.
# ---------------------------------------------------------------------------
main_text = read(MAIN)
# Match the override INSIDE an overrides: list. A bare substring check would
# also be satisfied by a comment or by an override in some other provider
# list, so require the real shape.
override_re = re.compile(
    r"overrides:\s*\[[^\]]*databaseProvider\s*\.\s*overrideWithValue",
    re.S,
)
if not override_re.search(main_text):
    failures.append(
        "lib/main.dart: databaseProvider is NOT overridden. main.dart builds "
        "one RecoveryDatabase and databaseProvider lazily builds a second, "
        "giving two SQLCipher connections to the same encrypted file. "
        "Restore `overrides: [databaseProvider.overrideWithValue(database)]`."
    )

# The lazy constructor must still exist, but must not be the only path.
if "RecoveryDatabase()" not in read(PROVIDERS):
    notes.append(
        "lib/core/providers.dart: databaseProvider no longer constructs a "
        "RecoveryDatabase. Confirm the provider is still overridden in "
        "main.dart (invariant 1)."
    )

# ---------------------------------------------------------------------------
# 2. Exactly one SOS tile implementation.
#
# Phase 10 forbids a second SOS surface. A duplicate class would mean two
# places to fix when SOS behavior changes, and the risk of them diverging on
# a safety-critical path.
# ---------------------------------------------------------------------------
sos_decls = []
for path in sorted(LIB.rglob("*.dart")):
    text = read(path)
    for m in re.finditer(r"^class (_?SosTile)\b", text, re.M):
        sos_decls.append((path, m.group(1)))

if len(sos_decls) == 0:
    failures.append(
        "No SosTile class found. If it was intentionally removed, update the "
        "Phase 9/10 plan and this gate together."
    )
elif len(sos_decls) > 1:
    where = ", ".join("%s (%s)" % (p.relative_to(ROOT), n) for p, n in sos_decls)
    failures.append(
        "SOS TILE DUPLICATED: %d SosTile declarations (%s). Phase 10 forbids a "
        "second SOS surface. Keep the one in dashboard_cards.dart and delete "
        "the other." % (len(sos_decls), where)
    )

# The SOS entry point must remain exactly once, anywhere under lib/.
#
# Deliberately NOT pinned to dashboard_screen.dart: Phase 9 moves the shell,
# and a check that demands the function stay in one file would fail the gate
# on a correct refactor. What actually matters is that the definition exists
# exactly once and that the shell still exposes it, so assert both.
sos_defs = []
for path in sorted(LIB.rglob("*.dart")):
    for m in re.finditer(r"void (_showSosSheet)\s*\(", read(path)):
        sos_defs.append(path.relative_to(ROOT).as_posix())

if len(sos_defs) == 0:
    failures.append(
        "The _showSosSheet definition is gone from lib/. SOS must remain "
        "globally reachable from every destination (Phase 9/10)."
    )
elif len(sos_defs) > 1:
    failures.append(
        "SOS entry point DUPLICATED: _showSosSheet is defined in %s. Two "
        "definitions means two code paths on a safety-critical surface; keep "
        "one and route both callers to it." % ", ".join(sos_defs)
    )

# The shell that hosts the FAB must still be able to reach SOS. This is the
# check that would actually catch a Phase 9 regression, as opposed to a
# refactor that only moves the code.
#
# A CALL SITE is any reference that is not the definition itself. Checking for
# the bare name is not enough: the definition lives in the shell file, so a
# name-only check is satisfied by the definition even after every call site is
# deleted -- which would leave an SOS FAB wired to nothing.
CALL_SITE = re.compile(r"(?<!void )_showSosSheet\s*(?!\()")

shell_candidates = [
    p for p in sorted((LIB / "screens").glob("*.dart"))
    if "NavigationBar" in read(p)
]
if not shell_candidates:
    failures.append(
        "No shell screen found: expected a lib/screens/*.dart file that owns "
        "a NavigationBar. The app lost its primary navigation host."
    )
elif not any(CALL_SITE.search(read(p)) for p in shell_candidates):
    failures.append(
        "A navigation shell owns a NavigationBar but never CALLS "
        "_showSosSheet. The SOS FAB must be wired from the shell so it works "
        "on every destination; a dead definition is not a reachable SOS."
    )

# ---------------------------------------------------------------------------
# 3. SharedPreferences keys are live user data.
#
# Renaming any of these silently resets real users' saved data with no
# migration path: layout, radius, and theme choices — and, since the M11
# widening (Dec 2026, main 41fc2a7), SOS numbers and safety plan, the pet,
# sponsor pairing, meeting cache, step counts, quest/battle state, GGUF model
# choice, and every other durable preference in lib/.
# ---------------------------------------------------------------------------
# Each key is pinned to the file that must still read or write it. Pinning the
# owner rather than just the key means a PARTIAL rename is caught too: if the
# writer moves to _v2 but the reader still says _v1, the key still exists
# somewhere, and a set-only check would pass while real users silently lose
# their saved layout.
#
# Every entry below was verified against lib/ on main 41fc2a7 as a
# SharedPreferences read/write — NOT secure storage, NOT a Drift row id, NOT
# a Firestore collection. Deliberately EXCLUDED lookalikes, so a later reader
# does not "complete" the list with one of them:
#   secure storage (FlutterSecureStorage): journal_master_key_v1,
#     journal_pin_hash_v1, journal_pin_salt_v1,
#     journal_master_key_wrapped_v1, journal_pin_wrap_salt_v1 (T5 PIN
#     wrap), fellowship_id_public_v1,
#     fellowship_id_private_v1, sponsor_link_public_v1,
#     sponsor_link_private_v1, daily_trial_salt_v1,
#     recovery_db_sqlcipher_key_v1.
#   Drift row / coordinator ids: active_pet, active_meta,
#     meeting_${safeId}_$dayKey (a RecoveryAction eventId, not a prefs key).
#   Firestore: circle_v2, sponsor_bundles.
#   Drift record ids in EncryptedWorksheetService: steps_vault_v1,
#     cbt_tool_worksheets_v1, relapse_safety_plan_v1, tactical_playbooks_v1.
#   Notification channel id: sos_persistent. Alert type: sos_triggered.
#   Action-type strings (not keys at all): meeting_self_report,
#     meeting_peer_attestation, step_work, step_milestone, walk_verified,
#     walk_manual, daily_pledge, daily_reflection, daily_grounding,
#     daily_gratitude, daily_check_in, daily_intentions, daily_cost.
# `active_user_profile` IS pinned below even though the same string is also
# the Drift profile id: services/companion_guide_service.dart reads it from
# SharedPreferences too (a prefs read of the profile JSON), so the literal is
# a prefs key as well as a Drift id. Its owner here is the prefs reader.
#
# sponsor_registered_v1 is pinned here AND is the subject of the parallel
# sponsor-secure-storage PR (M9), which moves the pairing code into
# flutter_secure_storage and deletes this prefs entry. If that PR merges
# first, delete this entry (and its KEY_PAT literal) in the same merge —
# otherwise this gate fails on a key that no longer exists, correctly but
# confusingly.
REQUIRED_KEYS = {
    "dashboard_tool_order_v1": "core/dashboard_providers.dart",
    "dashboard_hidden_tools_v1": "core/dashboard_providers.dart",
    "dashboard_library_order_v1": "core/dashboard_providers.dart",
    "dashboard_hidden_library_v1": "core/dashboard_providers.dart",
    "dashboard_enforce_radius_v1": "core/meeting_radius_logic.dart",
    # Load-bearing since the Oct tester round: without this the dashboard's
    # meeting card fell back to statewide results and the map's slider
    # disagreed with the dashboard's. A rename would silently reopen that bug
    # with no gate failure.
    "meeting_search_radius_miles_v1": "core/meeting_radius_logic.dart",
    "last_known_location_lat_v1": "core/meeting_radius_logic.dart",
    "last_known_location_lng_v1": "core/meeting_radius_logic.dart",
    "last_known_location_time_v1": "core/meeting_radius_logic.dart",
    "theme_mode_v1": "core/theme/app_colors.dart",
    "theme_preference_v1": "core/providers.dart",
    # M11 widening (Dec 2026): every other durable prefs key in lib/, each
    # verified as a SharedPreferences read/write on main 41fc2a7.
    "constellation_sky_name_v1": "core/dashboard_providers.dart",
    "daily_pledge_date": "core/dashboard_providers.dart",
    "motion_reduce_enabled_v1": "core/motion/app_motion.dart",
    # The consent prefix itself is the literal in code
    # (PrivacyCapabilityService.keyPrefix); the per-capability keys
    # privacy_consent_v1_<capability> are built dynamically and are pinned
    # by the DYNAMIC_KEYS scanner below, not as literals.
    "privacy_consent_v1_": "core/privacy/privacy_capability.dart",
    "pet_trials_battles_v1": "features/game/application/battle_session_service.dart",
    "pet_trials_quiet_v1": "features/game/application/battle_session_service.dart",
    "pet_trials_active_session_v1": "features/game/application/battle_session_service.dart",
    "pet_trials_rewarded_sessions_v1": "features/game/application/battle_session_service.dart",
    "codex_scanned_v1": "features/game/application/recovery_codex_service.dart",
    # pet_quest_v1 is also held by services/recovery_pet_service.dart
    # (its _keyQuest); the quest orchestrator is pinned as the owner.
    "pet_quest_v1": "features/quests/application/quest_progressor.dart",
    "recovery_quest_instances_v1": "features/quests/application/quest_progressor.dart",
    # Quest streak (REA clean-room): Drift is the source of truth, this is
    # the SharedPreferences fallback written by QuestProgressor._saveStreak.
    "recovery_quest_streak_v1": "features/quests/application/quest_progressor.dart",
    "scenario_history_v1": "features/scenarios/application/daily_scenario_service.dart",
    "resilience_runes_v1": "features/vignettes/application/resilience_modifier_service.dart",
    "gguf_download_dismissed_v1": "screens/chatbot_screen.dart",
    "custom_workbooks_v1": "screens/custom_workbook_screen.dart",
    "motivation_favorites_v1": "screens/daily_motivation_screen.dart",
    "resources_show_all_v1": "screens/community_resources_screen.dart",
    "literature_show_all_v1": "screens/literature_library_screen.dart",
    # The four step keys are also read as legacy keys by
    # services/encrypted_worksheet_service.dart during its plaintext-prefs
    # migration; the screens are the live readers/writers and stay the owner.
    "steps_completed_v1": "screens/steps_viewer_screen.dart",
    "steps_worksheets_v1": "screens/steps_viewer_screen.dart",
    "steps_signoffs_v1": "screens/steps_viewer_screen.dart",
    "step_bundles_v1": "screens/steps_viewer_screen.dart",
    # Also read as a legacy key by encrypted_worksheet_service.dart; the
    # live reader/writer is the owner.
    "tool_worksheets_v1": "screens/worksheets_screen.dart",
    "seen_pet_card_tip": "screens/pet_home_screen.dart",
    "seen_trials_tutorial": "screens/pet_trials_screen.dart",
    "companion_guide_collapsed": "widgets/companion_guide_overlay.dart",
    "companion_guide_pos_x": "widgets/companion_guide_overlay.dart",
    "companion_guide_pos_y": "widgets/companion_guide_overlay.dart",
    "companion_guide_completed_v1": "services/companion_guide_service.dart",
    "companion_guide_dismissed_v1": "services/companion_guide_service.dart",
    "companion_guide_enabled_v1": "services/companion_guide_service.dart",
    # Read-only in the companion guide, from a prefs
    # key that shares its string with the Drift profile id; see the note at
    # the top of this section.
    "active_user_profile": "services/companion_guide_service.dart",
    "resource_link_health_v1": "services/resource_link_health.dart",
    "coach_tflite_force_keyword_v1": "services/coach_tflite_intent_service.dart",
    "feedback_sound_v1": "services/feedback_service.dart",
    "feedback_haptics_v1": "services/feedback_service.dart",
    "gentle_reminder_enabled_v1": "services/gentle_reminder_service.dart",
    "gentle_reminder_minutes_v1": "services/gentle_reminder_service.dart",
    "gguf_enabled_v1": "services/gguf_model_service.dart",
    "gguf_selected_model_v1": "services/gguf_model_service.dart",
    "gguf_downloaded_v1": "services/gguf_model_service.dart",
    # Shared GGUF store (Dec 2026): the SAF tree URI, the setup marker
    # (distinguishes "never set up" from "grant lost"), the JSON set of
    # moved legacy paths, and the app version a migration decline was
    # recorded at (declines ask again only on the next app update).
    "gguf_shared_tree_uri_v1": "services/shared_gguf_store_service.dart",
    "gguf_shared_setup_v1": "services/shared_gguf_store_service.dart",
    "gguf_shared_migrated_v1": "services/shared_gguf_store_service.dart",
    "gguf_shared_migrate_declined_v1": "services/shared_gguf_store_service.dart",
    # D10 (Dec 2026): the `.Sovereign_GGUFs` folder's document ID, stored
    # at setup so the folder resolves by ID rather than by name.
    "gguf_shared_folder_doc_id_v1": "services/shared_gguf_store_service.dart",
    "meeting_sources_v1": "services/meeting_finder_service.dart",
    "meeting_cache_v1": "services/meeting_finder_service.dart",
    "meeting_cache_stamp_v1": "services/meeting_finder_service.dart",
    "recovery_pet_v1": "services/recovery_pet_service.dart",
    "recovery_pet_walk_day_v1": "services/recovery_pet_service.dart",
    "recovery_pet_earn_day_v1": "services/recovery_pet_service.dart",
    # P20 (CF-1): `sos_sponsor_phone`, `sos_custom_help_phone`, and
    # `sos_safety_plan` no longer live in SharedPreferences — they moved
    # to flutter_secure_storage in services/sos_notification_service.dart,
    # so they are no longer pinned here. The remaining SOS prefs keys
    # (`sos_enabled`, `sos_lock_screen_public`,
    # `sos_notif_permission_requested_v1`) are non-sensitive booleans.
    "sos_enabled": "services/sos_notification_service.dart",
    "sos_lock_screen_public": "services/sos_notification_service.dart",
    "sos_notif_permission_requested_v1": "services/sos_notification_service.dart",
    "sponsor_registered_v1": "services/sponsor_link_service.dart",
    "sponsor_signoff_ledger_v1": "services/sponsor_link_service.dart",
    "step_sensor_offset_v1": "services/step_counter_service.dart",
    "daily_steps_v1": "services/step_counter_service.dart",
    "daily_steps_date_v1": "services/step_counter_service.dart",
    "last_sparks_award_step_v1": "services/step_counter_service.dart",
    "last_step_count": "services/step_counter_service.dart",
    "daily_sparks_awarded_v1": "services/step_counter_service.dart",
    "walk_verified_v1": "services/step_counter_service.dart",
    "walk_verification_steps_v1": "services/step_counter_service.dart",
    "walk_start_time_v1": "services/step_counter_service.dart",
    "pedometer_permission_requested_v1": "services/step_counter_service.dart",
    "tutorial_chatbot_history_v1": "services/tutorial_chatbot_service.dart",
    "tutorial_chatbot_welcome_v1": "services/tutorial_chatbot_service.dart",
    # Durable slice for the wired cooperative-quest section
    # (WellbrietyCirclesScreen): one versioned JSON blob holding
    # memberships + per-quest counts + processed contribution ids.
    "coop_quest_state_v1": "features/circle/application/cooperative_quest_coordinator.dart",
    # One-time legacy->async prefs migration marker (P26). Renaming it
    # re-runs the copy and overwrites newer async values with stale legacy
    # ones, so the literal is load-bearing. Owner is lib/main.dart, where
    # the migration runs before any other prefs read.
    "prefs_async_migration_completed_v1": "main.dart",
}

# The prefix set must cover every REQUIRED_KEYS entry, or a key can be listed
# as load-bearing and still never be found — which is exactly what happened to
# `meeting_search_radius_miles_v1`: it was added to REQUIRED_KEYS and the gate
# failed, because KEY_PAT below only matched dashboard_/theme_/
# last_known_location_. A listed key that the scanner cannot see is not a pin.
# tools/selftest_invariant3.py proves every REQUIRED_KEYS entry matches this
# pattern, and proves the colliding non-prefs literals below do NOT.
#
# Prefixes are used only where the prefix is prefs-only in this codebase
# (verified Dec 2026); everywhere else the full literal is listed, because
# the prefix collides with a non-prefs literal that would otherwise pollute
# the "unexpected keys" note forever:
#   sos_ collides with sos_persistent (notification channel id) and
#     sos_triggered (alert type); sponsor_ with sponsor_bundles (Firestore)
#     and sponsor_link_* (secure storage); meeting_ with
#     meeting_self_report / meeting_peer_attestation (action types); step_
#     with step_work / step_milestone; walk_ with walk_verified /
#     walk_manual (action types); daily_ with daily_pledge / daily_reflection
#     / daily_trial_salt_v1 (secure storage) and the other action types;
#     steps_ with steps_vault_v1 (a Drift record id).
KEY_PAT = re.compile(
    r"['\"]((?:dashboard_|theme_|last_known_location_|meeting_search_radius_|"
    r"gguf_|feedback_|seen_|pet_trials_|companion_guide_|tutorial_chatbot_|"
    r"gentle_reminder_|recovery_pet_|"
    r"meeting_cache_v1|meeting_cache_stamp_v1|meeting_sources_v1|"
    r"sos_enabled|"
    r"sos_lock_screen_public|sos_notif_permission_requested_v1|"
    r"sponsor_registered_v1|sponsor_signoff_ledger_v1|"
    r"step_sensor_offset_v1|step_bundles_v1|"
    r"daily_steps_v1|daily_steps_date_v1|daily_sparks_awarded_v1|"
    r"daily_pledge_date|"
    r"walk_verified_v1|walk_verification_steps_v1|walk_start_time_v1|"
    r"last_step_count|last_sparks_award_step_v1|"
    r"pedometer_permission_requested_v1|"
    r"codex_scanned_v1|scenario_history_v1|resilience_runes_v1|"
    r"motion_reduce_enabled_v1|coach_tflite_force_keyword_v1|"
    r"custom_workbooks_v1|motivation_favorites_v1|"
    r"resources_show_all_v1|literature_show_all_v1|"
    r"steps_completed_v1|steps_worksheets_v1|steps_signoffs_v1|"
    r"tool_worksheets_v1|constellation_sky_name_v1|"
    r"recovery_quest_instances_v1|recovery_quest_streak_v1|pet_quest_v1|privacy_consent_v1_|"
    r"resource_link_health_v1|active_user_profile|coop_quest_state_v1|"
    r"prefs_async_migration_completed_v1)"
    r"[A-Za-z0-9_]*)['\"]"
)

# Literals KEY_PAT matches that are NOT SharedPreferences keys, subtracted
# from the "unexpected keys" note. `gguf_models` is a directory name under
# the app documents dir (gguf_model_service.dart) — the P26 p.join()
# conversion exposed it as a bare literal, where the old interpolated form
# ('${base.path}/gguf_models') never matched because the quote sat before
# the interpolation. Do NOT add a real prefs key here; a real new key goes
# in REQUIRED_KEYS + KEY_PAT instead, so a future rename is caught.
NON_PREFS_KEY_LITERALS = frozenset({"gguf_models"})

# Dynamic keys: a second scanner (M11).
#
# Five families build their key at runtime by interpolating a base constant,
# so no literal of the full key exists anywhere for KEY_PAT to find:
#   pet_trials_battles_v1_date / _count, pet_trials_quiet_v1_date / _count
#     ('${_keyBattles}_date' etc. in battle_session_service.dart)
#   recovery_quest_instances_v1_<today>
#     ('${_keyQuestInstances}_$today' in quest_progressor.dart)
#   privacy_consent_v1_<capability>
#     ('$keyPrefix${capability.name}' / '$keyPrefix${cap.name}' in
#     privacy_capability.dart)
#   counter_chips_<counter.id>
#     ('counter_chips_${counter.id}' in sobriety_counter_screen.dart)
# Each entry pins (base literal, interpolation-template fragment, owner):
# the gate fails if the owner renames the base constant or drops the
# template. The base literals are themselves REQUIRED_KEYS entries, so the
# base half is double-pinned; the template half is the new coverage.
#
# DOCUMENTED BLIND SPOT (deliberate, see tools/selftest_invariant3.py):
# the gate pins the base constant and the interpolation template, but it
# cannot see the key the user actually has stored. Three residuals follow
# from that: (a) the privacy-consent template check covers only the
# '$keyPrefix${cap' head, so a change to the capability-name expression
# after it is invisible; (b) a brand-new dynamic family (a new base
# constant interpolated in a new file) is invisible until it is added to
# DYNAMIC_KEYS here; (c) a rename applied consistently to the base constant
# and every use passes this gate while orphaning stored data under the old
# key — the gate pins the string, not the migration, and that is equally
# true of the literal keys above. Likewise a brand-new literal prefs key
# under a prefix KEY_PAT does not cover is invisible to the "unexpected
# keys" note; the note only fires for covered prefixes. All of these are
# called out in the self-test's KNOWN_GAPS rather than silently assumed
# away.
DYNAMIC_KEYS = [
    # (base literal, template fragment, owner file relative to lib/)
    ("pet_trials_battles_v1", "${_keyBattles}_date",
     "features/game/application/battle_session_service.dart"),
    ("pet_trials_battles_v1", "${_keyBattles}_count",
     "features/game/application/battle_session_service.dart"),
    ("pet_trials_quiet_v1", "${_keyQuietBattles}_date",
     "features/game/application/battle_session_service.dart"),
    ("pet_trials_quiet_v1", "${_keyQuietBattles}_count",
     "features/game/application/battle_session_service.dart"),
    ("recovery_quest_instances_v1", "${_keyQuestInstances}_$today",
     "features/quests/application/quest_progressor.dart"),
    # Both spellings in privacy_capability.dart share this head:
    # '$keyPrefix${capability.name}' and '$keyPrefix${cap.name}'.
    ("privacy_consent_v1_", "$keyPrefix${cap",
     "core/privacy/privacy_capability.dart"),
    # No base constant exists for this family: the counter id is
    # interpolated straight into the literal, so the template itself is
    # the pin (base is None).
    (None, "counter_chips_${counter.id}",
     "screens/sobriety_counter_screen.dart"),
]


def check_prefs_keys(lib_dir):
    """Invariant 3 as a pure function, so selftest_invariant3.py can prove
    it goes red. Returns (failures, notes)."""
    out_failures = []
    out_notes = []
    found_keys = {}
    for path in sorted(lib_dir.rglob("*.dart")):
        rel = path.relative_to(lib_dir).as_posix()
        for m in KEY_PAT.finditer(read(path)):
            found_keys.setdefault(m.group(1), set()).add(rel)

    for key, owner in sorted(REQUIRED_KEYS.items()):
        holders = found_keys.get(key, set())
        if not holders:
            out_failures.append(
                "SharedPreferences key %s no longer exists anywhere in lib/. It "
                "holds real users' saved data; restore the exact string or migrate "
                "explicitly." % key
            )
        elif owner not in holders:
            out_failures.append(
                "SharedPreferences key %s is no longer read/written by its owner "
                "lib/%s (now only in %s). A partial rename silently desynchronises "
                "the writer from the reader and real users lose their saved "
                "settings." % (key, owner, ", ".join(sorted(holders)))
            )

    for base, template, owner in DYNAMIC_KEYS:
        owner_path = lib_dir / owner
        if not owner_path.exists():
            out_failures.append(
                "Dynamic SharedPreferences key family (%s) has no owner file "
                "lib/%s. If the file moved, update DYNAMIC_KEYS here."
                % (template, owner)
            )
            continue
        owner_text = read(owner_path)
        if base is not None and base not in owner_text:
            out_failures.append(
                "Dynamic SharedPreferences key base %s is gone from its owner "
                "lib/%s. The interpolated keys built from it (%s…) no longer "
                "match what readers expect; restore the base constant or "
                "migrate explicitly." % (base, owner, template)
            )
        if template not in owner_text:
            out_failures.append(
                "Dynamic SharedPreferences key template %s is gone from its "
                "owner lib/%s. The interpolated key it built is no longer "
                "written/read there; restore it or migrate explicitly."
                % (template, owner)
            )

    unexpected = sorted(
        set(found_keys) - set(REQUIRED_KEYS) - NON_PREFS_KEY_LITERALS
    )
    if unexpected:
        out_notes.append(
            "New SharedPreferences key(s) present: %s. Intentional? If so add them "
            "to REQUIRED_KEYS here so a future rename is caught." % ", ".join(unexpected)
        )
    return out_failures, out_notes


_prefs_failures, _prefs_notes = check_prefs_keys(LIB)
failures.extend(_prefs_failures)
notes.extend(_prefs_notes)

# ---------------------------------------------------------------------------
# 4. Dashboard view ownership.
#
# Phase 8 moved the dashboard's visual vocabulary into two files. New UI
# added inline to the screen means the extraction silently regresses.
# ---------------------------------------------------------------------------
for path in sorted(CARD_FILES):
    if not path.exists():
        failures.append(
            "%s is missing. Phase 8 extracted the dashboard view layer into "
            "this file; do not re-inline it into dashboard_screen.dart."
            % path.relative_to(ROOT)
        )

# ---------------------------------------------------------------------------
# 5. Retired dark-pinned AppColors statics.
#
# These encode a dark background. Re-adding one pins a screen to dark mode
# in a system that now has six light/dark schemes.
# ---------------------------------------------------------------------------
RETIRED_COLORS = re.compile(
    r"AppColors\.(bgDeep|bgCard|border|accent|success|danger|"
    r"textPrimary|textMuted|textDim|textHint)\b"
)

for path in sorted(LIB.rglob("*.dart")):
    if path.name == "app_colors.dart":
        continue
    hits = sorted(set(RETIRED_COLORS.findall(read(path))))
    if hits:
        failures.append(
            "%s references retired dark-pinned constant(s): %s. Use the "
            "ColorScheme slot for the current brightness instead."
            % (path.relative_to(ROOT), ", ".join("AppColors." + h for h in hits))
        )


# ---------------------------------------------------------------------------
# 6. One motion policy.
#
# Phase 14 found the "reduce motion" decision being made in five places: a
# helper in themed_background.dart plus three raw
# `MediaQuery.disableAnimationsOf` reads. Each was individually correct, which
# is exactly why they drifted: a new animation had no single place to consult,
# so onboarding's page transition shipped animating for users who had turned
# animations off.
#
# The rule is deliberately narrow. It does not forbid *using* the setting; it
# requires the setting to be READ in exactly one file, so there is a single
# answer to "should this move?" and a single place to change the policy.
# HardwareTierService.isLowEnd is a different question (can this device afford
# to animate?) and is deliberately NOT folded in here.
# ---------------------------------------------------------------------------
MOTION = LIB / "core" / "motion" / "app_motion.dart"


def strip_comments(text):
    """Drop comments so documentation cannot satisfy or trip a scan.

    Crude on purpose: it only needs to be good enough that a doc comment
    mentioning the API is not mistaken for a call. The negative lookbehind
    keeps `https://` inside a string literal from truncating the line.
    """
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
    return re.sub(r"(?<!:)//[^\n]*", "", text)


if not MOTION.exists():
    failures.append(
        "lib/core/motion/app_motion.dart is missing. Phase 14 consolidated the "
        "reduce-motion decision into this file so there is one place to look; "
        "do not go back to reading MediaQuery.disableAnimations at each call "
        "site."
    )
else:
    motion_readers = []
    for path in sorted(LIB.rglob("*.dart")):
        if "disableAnimations" in strip_comments(read(path)):
            motion_readers.append(path.relative_to(ROOT).as_posix())
    extra = [p for p in motion_readers if p != MOTION.relative_to(ROOT).as_posix()]
    if extra:
        failures.append(
            "REDUCE-MOTION READ OUTSIDE THE POLICY FILE: %s. The system "
            "animation setting is read in more than one place, which is how "
            "onboarding ended up animating for users who disabled animations. "
            "Use AppMotion.reduceMotionOf(context) (or "
            "AppMotion.platformReduceMotion in initState, where no MediaQuery "
            "exists)." % ", ".join(extra)
        )


# ---------------------------------------------------------------------------
# 7. No missing-brace string interpolation.
#
# `lib/screens/dashboard_screen.dart` shipped this for the whole UI/UX program:
#
#     Text('Welcome, $ref.watch(dashboardDataProvider).username')
#
# Dart interpolates ONLY the identifier `ref`. Everything after it -- the
# `.watch(...)` call and `.username` -- was LITERAL TEXT, so the app bar rendered
#   "Welcome, " + ref.toString() + ".watch(dashboardDataProvider).username"
# which is why it displayed "Welcome, DashboardScree…". The provider was never
# consulted, so the title could never show the user's name.
#
# This is the exact class of defect the analyzer cannot see: it is VALID Dart,
# just not the string anyone meant. The colour gate never reads strings, and no
# test asserted the title. It reached two devices and a clean install before a
# human read a screenshot. Hence a gate.
#
# The pattern that distinguishes the bug from correct code is a METHOD CALL or
# further chaining after the dot, not merely a dot:
#
#   BAD    '$ref.watch(x).y'      dot -> identifier -> '('   (missing brace)
#   GOOD   '$title. $subtitle'    dot -> space               (sentence separator)
#   GOOD   '$modelId.gguf'        dot -> identifier -> end   (file extension)
#   GOOD   '$tablePrefix.'        dot -> end
#
# So require the dot to be followed by an identifier and THEN a '(' or another
# dot. Generated *.g.dart files are skipped: they are build_runner output, must
# never be hand-edited, and legitimately build "prefix.name" identifiers.
BAD_INTERPOLATION = re.compile(
    r"""\$[A-Za-z_]\w*\.[A-Za-z_]\w*(?:\s*\(|\s*\.)"""
)

interp_hits = []
for path in sorted(LIB.rglob("*.dart")):
    if path.name.endswith(".g.dart"):
        continue
    text = strip_comments(read(path))
    for lineno, line in enumerate(text.splitlines(), start=1):
        # Only look inside single- or double-quoted string literals.
        for literal in re.findall(r"'([^'\n]*)'|\"([^\"\n]*)\"", line):
            segment = literal[0] or literal[1]
            if BAD_INTERPOLATION.search(segment):
                interp_hits.append(
                    "%s:%d: %s"
                    % (path.relative_to(ROOT).as_posix(), lineno, line.strip())
                )

if interp_hits:
    failures.append(
        "MISSING-BRACE STRING INTERPOLATION (invariant 7). In Dart, `$name` "
        "interpolates ONLY the identifier; anything after it is literal text. "
        "Each of these is a visible string that was never wired to its value: "
        + " || ".join(interp_hits)
        + " -- use `${name.field}` instead of `$name.field`."
    )


# ---------------------------------------------------------------------------
# INVARIANT 8 — riverpod single-owner: dashboardDataProvider owns pet state.
#
# AGENTS.md claimed this rule "is enforced, not merely documented", and for a
# while the gate did not check it. It was a prose rule only, and the violation
# existed: dashboard_screen.dart called RecoveryPetService.ensureHatched()
# directly (twice, to compute a Sparks delta) instead of reading the notifier.
#
# WHY a gate. A second owner is invisible to the analyzer and to every test: the
# service is a valid static call from a valid place. The failure mode is a
# split-brain read — the notifier's value and the raw service value disagree
# after any refresh, and the delta is computed from the stale one.
#
# The screen may still navigate to pet screens, and may legitimately call
# ensureHatched() during first-run bootstrap before the provider has produced a
# value. What it must not do is read the pet back out to compute state the
# notifier already owns.
# ---------------------------------------------------------------------------
PET_OWNER_ALLOWED_CALLERS = {
    # The notifier's own loader.
    "core/dashboard_providers.dart",
    # The service itself, and the widgets that render a pet handed to them.
    "services/recovery_pet_service.dart",
    "widgets/recovery_pet_card.dart",
    "widgets/dashboard_sections.dart",
    "widgets/skill_tree_modal.dart",
}

# Pushed-route and non-widget callers legitimately call ensureHatched() before a
# ProviderScope of the right kind is available, or to read a single stat for a
# one-off write. The rule that actually matters is narrower and is the one the
# original violation broke: the DASHBOARD — the screen that both watches the
# provider and renders its pet — must not read the pet back out of the service.
#
# Two separate rules, because they fail differently and neither is implied by
# the other:
#
#   A. No SCREEN may keep its own `RecoveryPet` state. If a screen calls
#      ensureHatched() and parks the result in a field, that is a second copy of
#      the row. The dashboard notifier is the only owner; a screen reads it.
#   B. A screen that WATCHES dashboardDataProvider must not also call
#      ensureHatched(), because then it is reading the same row twice by two
#      routes and the two can disagree.
#
# B is enforced over PET_OWNER_ENFORCED_CALLERS: the dashboard plus every
# screen whose one-shot reads were routed through the notifier. A is enforced
# over every screen, with one documented exception below.
#
# HISTORY — this rule was claimed by AGENTS.md as "enforced, not merely
# documented" while being substantially decorative. It scanned exactly one file
# (dashboard_screen.dart), and its private-`_pet`-field check was DEAD CODE: the
# `if "ensureHatched" not in line: continue` guard above it meant a field
# DECLARATION line, which never mentions ensureHatched, could never be examined.
# So the check that was supposed to catch a second owner could not fire, and
# pet_trials_screen.dart shipped holding `RecoveryPet? _pet` all along.
PET_OWNER_ENFORCED_CALLERS = {
    "screens/dashboard_screen.dart",
    # Recon2 hygiene pass (Dec 2026): one-shot reads routed through the
    # notifier, so the gate pins the fix — add a file here when its reads
    # are routed, never before (an unrouted file fails the gate).
    "screens/journal_screen.dart",
    "screens/gratitude_entry_screen.dart",
    "screens/chatbot_screen.dart",
}

# A local working copy is fine ONLY when the pet arrived as a constructor
# argument and is handed back to the caller — that is an edit buffer, not a
# second owner: it never reads the database, so it cannot disagree with anything.
# avatar_dresser_screen edits cosmetics locally and pops the result back.
PET_OWNER_LOCAL_EDIT_BUFFERS = {
    "screens/avatar_dresser_screen.dart",
}

# Screens allowed to call ensureHatched() as a one-off write. These are writers
# or pushed routes, not owners; they must not also hold a private pet field, and
# rule A below is what holds them to that.
PET_OWNER_ALLOWED_CALLERS = {
    # The notifier's own loader.
    "core/dashboard_providers.dart",
    # The service itself, and the widgets that render a pet handed to them.
    "services/recovery_pet_service.dart",
    "widgets/recovery_pet_card.dart",
    "widgets/dashboard_sections.dart",
    "widgets/skill_tree_modal.dart",
    # Writers. constellation_screen seeds a first star via logStar, which awards
    # Sparks through the service; it is a write path, not an owner. The notifier
    # now watches the pet row, so this cannot leave the dashboard stale.
    "screens/constellation_screen.dart",
}

owner_violations = []
for path in sorted(LIB.rglob("*.dart")):
    rel = path.relative_to(LIB).as_posix()

    # RULE A — no screen keeps its own RecoveryPet state.
    if rel.startswith("screens/") and rel not in PET_OWNER_LOCAL_EDIT_BUFFERS:
        text = strip_comments(read(path))
        for lineno, line in enumerate(text.splitlines(), start=1):
            if not re.search(r"RecoveryPet\??\s+_pet\b", line):
                continue
            # A GETTER is the fixed form and is exactly what we want:
            #   RecoveryPet? get _pet => ref.watch(dashboardDataProvider).pet;
            if re.search(r"get\s+_pet\b", line):
                continue
            # A named constructor parameter is the caller handing us a pet, not
            # us taking ownership of one.
            if re.search(r"\bthis\._pet\b|\brequired\s+.*\bpet\b", line):
                continue
            owner_violations.append(
                "%s:%d: private `_pet` field — dashboardDataProvider owns pet "
                "state; use `RecoveryPet? get _pet => "
                "ref.watch(dashboardDataProvider).pet;`" %
                (path.relative_to(ROOT).as_posix(), lineno)
            )

    if rel in PET_OWNER_ALLOWED_CALLERS or rel not in PET_OWNER_ENFORCED_CALLERS:
        continue
    text = strip_comments(read(path))
    for lineno, line in enumerate(text.splitlines(), start=1):
        if "ensureHatched" not in line:
            continue
        # Read-back for state the notifier owns.
        if re.search(r"=\s*\(?\s*await\s+RecoveryPetService\.ensureHatched", line) or \
           re.search(r"await\s+RecoveryPetService\.ensureHatched\(\)\s*\.", line):
            owner_violations.append(
                "%s:%d: reads pet state back out of the service instead of the "
                "notifier" % (path.relative_to(ROOT).as_posix(), lineno)
            )

if owner_violations:
    failures.append(
        "PET-STATE SINGLE OWNER (invariant 8). dashboardDataProvider is the only "
        "owner of pet state, and it now WATCHES the pet row, so a screen that "
        "keeps its own copy is both a split-brain source and needlessly stale: "
        + " || ".join(owner_violations)
        + " -- read `ref.watch(dashboardDataProvider).pet` instead."
    )


# ---------------------------------------------------------------------------
# INVARIANT 9 — no `Colors.white` / `Colors.black` / `Colors.grey[…]` used as a
# paired foreground.
#
# The colour gate catches `Color(0x…)` literals and retired AppColors names, but
# a foreground that is hardcoded white against `colorScheme.primary` slips
# straight past it. M3 palettes flip tone with brightness: `primary` is a light
# tone in dark theme and a dark tone in light theme, so `Colors.white` on
# `primary` is correct in one brightness and unreadable in the other. The worst
# instance was the unverified step count in walk_tracking_dialog, drawn white on
# colorScheme.surface — invisible in the default light palette until the user
# passed 500 steps.
#
# Only flag a hardcoded foreground when a colorScheme background appears in the
# SAME STATEMENT, because a white icon on an avatar or inside a canvas painter is
# a legitimate constant, not a tone mismatch.
#
# `Colors.grey[…]` is the same defect in a quieter shade: a mid-grey text on
# a scheme panel is unreadable in one brightness just like white/black, and
# the gate was blind to it until the recon2 hygiene pass (Dec 2026) extended
# both passes below and fixed the last instance (`Colors.grey[500]` in
# `onboarding_screen.dart`). The bare `Colors.grey` swatch (no index) is
# covered too.
#
# The statement, not the line. This used to be a per-line regex pairing, and that
# is how four unreadable pairings shipped past it:
#
#   lib/screens/sponsor_mode_screen.dart   tertiary / Colors.white
#   lib/screens/meeting_map_screen.dart    tertiary / Colors.white
#   lib/widgets/companion_guide_overlay.dart  primary / Colors.black
#   lib/screens/splash_screen.dart         dangerSoft / Colors.white (a `side:`)
#
# In every case the two properties were on ADJACENT lines inside one
# `ElevatedButton.styleFrom(...)` call, which no same-line check can see. The
# scan below balances parentheses instead, so the window is the whole argument
# list — which is what "same statement" was always trying to mean. But the
# whole argument list of an OUTER call is too wide on its own: a bottom sheet
# builder spans the sheet's scheme background and a nested button's hardcoded
# foreground 59 lines apart, which are not a pairing at all. So the statement
# pass additionally requires the two halves within 12 lines of each other
# (see `check_paired_foreground`); the window pass below uses the same radius.
# ---------------------------------------------------------------------------
# NB: `foregroundColor` needs its `\s*:` like the other alternatives. Without
# it the pattern only matches `foregroundColor Colors.white` (no colon), which
# is not valid Dart -- so the statement pass could never fire on the
# `foregroundColor: Colors.white` shape at all, and the four shipped pairings
# in the header comment above would still sail past it. Pinned by
# `tools/selftest_invariant9.py` ("statement pass" case).
HARD_FG = re.compile(
    r"(?:foregroundColor\s*:|labelStyle\s*:|checkmarkColor\s*:|thumbColor\s*:)"
    r"\s*(?:TextStyle\s*\([^)]*?color\s*:)?\s*Colors\.(?:white|black|grey(?:\[[0-9]+\])?)(?![\w\[])",
    re.IGNORECASE,
)
SCHEME_BG = re.compile(
    r"backgroundColor:\s*Theme\.of\(\s*\w+\s*\)\.colorScheme\."
)
# `BoxDecoration(color:)` inside the same widget as a hardcoded white TEXT
# colour. This is the shape that produced the two worst bugs in the sweep:
# `const TextStyle(color: Colors.white)` on a `surfaceContainer` panel — the
# Companion Guide tutorial body and the entire Community Resources link list
# were invisible in light mode.
#
# The panel colour comes in two shapes: the full
# `Theme.of(context).colorScheme.<role>` and a bare `colorScheme.<role>` local
# (`final colorScheme = Theme.of(context).colorScheme;`), which several
# screens use. Both are the same panel, so both must match. (A previous
# version of this pattern required a DOUBLE dot after `colorScheme` —
# `colorScheme\.\.` — which never occurs in real code, so the window pass
# below could only ever fire via APP_ACCENT_FILL, and a `Colors.black`
# border on a `primary` dot shipped straight past it. That is the bug this
# comment exists to prevent re-introducing: if you touch this pattern, run
# `tools/selftest_invariant9.py`, which pins the exact missed shape.)
SCHEME_PANEL = re.compile(
    r"color:\s*(?:Theme\.of\(\s*\w+\s*\)\.colorScheme\.|colorScheme\.)"
    r"(?:surface|surfaceContainer|surfaceContainerHigh|surfaceContainerHighest"
    r"|primary|tertiary|secondary|error)"
)
# A `side:`/`border:` carries the same tone question as a background: it is the
# edge of the same filled button, so a white label on a light border has the same
# contrast problem.
#
# NB: the two real shapes are `Border.all(...)` and `BorderSide(...)` -- the
# latter has NO dot between `Border` and `Side`. A previous version wrote
# `Border\.(?:all|side)`, which matches `Border.all` and the nonexistent
# `Border.side` but never the `BorderSide(` that real code uses, so a
# `side: BorderSide(color: ...)` pairing was invisible to the statement pass.
# Pinned by `tools/selftest_invariant9.py` ("side" case).
SCHEME_SIDE = re.compile(
    r"(?:side|border)\s*:\s*(?:Border\.all|BorderSide)\(\s*color\s*:\s*"
    r"(?:Theme\.of\(\s*\w+\s*\)\.colorScheme\.|AppColors\.)"
)
# Fixed, light domain fills whose only readable foreground is a dark one.
APP_ACCENT_FILL = re.compile(
    r"backgroundColor:\s*AppColors\.(?:pink|dangerSoft)\b"
)


def statements(text):
    """Yield (line_no, snippet) for each top-level-looking `(...)` argument list.

    Deliberately crude: track parenthesis depth from outside-in and treat each
    return to depth 1 as the end of one call's arguments. It does not need to
    understand Dart, only to keep a multi-line `styleFrom(...)` together, which
    is the whole job. The span it yields is the OUTER call's argument list, so
    it CAN join unrelated widgets -- a `showModalBottomSheet(builder: ...)`
    spans the sheet's background and every nested button's properties, because
    the builder closure's braces do not reset paren depth. Callers must not
    treat "same statement" as "same widget": `check_paired_foreground` pairs
    only halves within 12 lines of each other inside the span.
    """
    depth = 0
    start = 0
    start_line = 1
    for i, ch in enumerate(text):
        if ch == "(":
            if depth == 0:
                start = i
                start_line = text.count("\n", 0, i) + 1
            depth += 1
        elif ch == ")":
            depth -= 1
            if depth == 0:
                yield start_line, text[start : i + 1]
            if depth < 0:
                depth = 0


def check_paired_foreground(text):
    """Return ["lineno: snippet", ...] for hardcoded white/black foregrounds
    paired with a colorScheme panel/fill in one file's text (invariant 9).

    Two passes. The statement pass catches a `styleFrom(...)` whose properties
    span several lines. The window pass below catches the `const TextStyle(
    color: Colors.white)` form, where the text colour and the panel colour are
    in *different* constructs with no shared parentheses — so there is no
    statement that contains both, and only proximity can pair them.
    """
    found = []
    for lineno, stmt in statements(text):
        # The statement is the whole OUTER call's argument list, so on its own
        # it joins unrelated widgets: a `showModalBottomSheet(builder: ...)`
        # spans the sheet's scheme background AND a nested button's hardcoded
        # foreground, 59 lines apart (meeting_map_screen, the Zoom button --
        # white on the brightness-independent AppColors.brandZoom, explicitly
        # correct). The four shipped pairings were on adjacent lines inside
        # one styleFrom, so the two halves must ALSO be within 12 lines of
        # each other -- the same radius the window pass uses for "the same
        # widget". Without the radius, fixing HARD_FG's missing colon (which
        # had kept this pass silently dead) immediately false-positives on
        # that sheet.
        for fg in HARD_FG.finditer(stmt):
            fg_line = stmt.count("\n", 0, fg.start())
            near = False
            for pat in (SCHEME_BG, SCHEME_SIDE, APP_ACCENT_FILL):
                for m in pat.finditer(stmt):
                    if abs(stmt.count("\n", 0, m.start()) - fg_line) <= 12:
                        near = True
                        break
                if near:
                    break
            if not near:
                continue
            snippet = " ".join(stmt.split())
            found.append("%d: %s" % (lineno, snippet[:110]))
            break

    # Window pass: a hardcoded white/black text colour with a scheme panel or
    # accent fill within 12 lines, in either order. 12 is chosen to span a
    # `Text(...)` inside its parent's `Container`/`Card` decoration without
    # reaching the next widget on the screen — a wider window would start
    # pairing unrelated rows, and a gate that cries wolf gets ignored.
    LINES = text.splitlines()
    for i, line in enumerate(LINES):
        if not re.search(r"Colors\.(?:white|black|grey(?:\[[0-9]+\])?)(?![\w\[])", line, re.IGNORECASE):
            continue
        lo = max(0, i - 12)
        hi = min(len(LINES), i + 13)
        window = "\n".join(LINES[lo:hi])
        if not (SCHEME_PANEL.search(window) or APP_ACCENT_FILL.search(window)):
            continue
        snippet = " ".join(line.split())
        entry = "%d: %s" % (i + 1, snippet[:110])
        if entry not in found:
            found.append(entry)
    return found


paired_fg = []
for path in sorted(LIB.rglob("*.dart")):
    if path.name.endswith(".g.dart"):
        continue
    text = strip_comments(read(path))
    for lineno_snippet in check_paired_foreground(text):
        paired_fg.append(
            "%s:%s" % (path.relative_to(ROOT).as_posix(), lineno_snippet)
        )

if paired_fg:
    failures.append(
        "PAIRED FOREGROUND MUST BE A colorScheme ROLE (invariant 9). M3 primary, "
        "tertiary, surfaceContainer and error flip tone with brightness, so a "
        "hardcoded white/black/grey text colour is unreadable in one mode — and "
        "`const TextStyle(color: Colors.white)` cannot read the theme at all. "
        "Use onPrimary / onTertiary / onSurface / onSurfaceContainer, or "
        "AppColors.onDomainAccent for the brightness-independent pink and "
        "dangerSoft fills: " + " || ".join(paired_fg)
    )


# ---------------------------------------------------------------------------
# 10. Stack child order in the constellation canvas.
#
# A Stack hit-tests its LAST child first. The 3D view is an opaque
# `Positioned.fill` surface, so if it is declared after the controls it
# swallows every tap aimed at them: entering 3D mode became a ONE-WAY DOOR
# whose only exit was killing the app.
#
# This gate exists because the bug was invisible to both the analyzer and a
# careful read: the file carried a comment describing the CORRECT ordering
# immediately above the WRONG line. "The opaque 3D surface is declared BEFORE
# the toggle and the slider, not after" sat directly above the overlay, which
# was declared after. A comment is not an ordering guarantee.
#
# We compare the byte offset of the overlay's declaration against each
# interactive control's. `test/constellation_3d_controls_reachable_test.dart`
# pins the same behaviour behaviourally; this catches a revert at the source
# level, before anyone builds an APK.
#
# KNOWN LIMITATION, deliberately accepted: a raw `find()` offset scan cannot
# distinguish a declaration from a mention of the same text. It is the
# cheapest check that cannot silently pass on a missing widget (each needle
# raises if it is absent), and the behavioural test covers the real hit path.
# If this file is ever restructured so the ordering no longer appears in one
# `Stack(children: [...])`, the "could not locate" branch fires rather than
# quietly going green — that is the failure mode to preserve.
# ---------------------------------------------------------------------------
CANVAS = ROOT / "lib" / "screens" / "constellation_screen.dart"

if not CANVAS.exists():
    failures.append(
        "lib/screens/constellation_screen.dart is missing. Invariant 10 "
        "checks Stack child order there."
    )
else:
    canvas_src = read(CANVAS)
    # Matched on the widget name only, NOT on `Positioned.fill(child: ...` — that
    # exact single-line shape was reformatted when the fix landed, and a needle
    # pinned to it reported "the overlay is gone" instead of checking the order.
    # A gate that breaks on formatting is a gate that gets "fixed" by reverting
    # the formatting, which is how a gate stops gating.
    OVERLAY = "RecoveryConstellation3DWidget("
    overlay_at = canvas_src.find(OVERLAY)
    if overlay_at == -1:
        failures.append(
            "The 3D overlay declaration (Positioned.fill(child: "
            "RecoveryConstellation3DWidget) is gone from "
            "lib/screens/constellation_screen.dart. If 3D mode was removed on "
            "purpose, delete invariant 10 in this gate and in AGENTS.md in the "
            "same commit — do not leave the gate dangling."
        )
    else:
        # Each control is identified by a literal unique to its own
        # declaration site, so the offsets cannot drift onto a comment or a
        # different widget that happens to mention the same symbol.
        controls = {
            "3D view toggle": "label: _is3DView ? 'Switch to 2D view'",
            # P4 (recon2/perf-core): the slider no longer reads the `_zoom`
            # field — it reads the `zoom` builder parameter of the
            # ValueListenableBuilder on the `_zoomN` notifier. `value: zoom,`
            # occurs exactly once in constellation_screen.dart, at the slider.
            "zoom slider": "value: zoom,",
            "focus info badge": "child: _buildFocusInfo(",
            "sky name label": "widget.skyName != null",
        }
        for name, needle in sorted(controls.items()):
            control_at = canvas_src.find(needle)
            if control_at == -1:
                failures.append(
                    "Could not locate the %s declaration in "
                    "lib/screens/constellation_screen.dart (searched for %r). "
                    "Invariant 10 cannot verify Stack order, so it would pass "
                    "without checking anything — a gate that cannot see is not "
                    "a gate. Update the needle here." % (name, needle)
                )
            elif control_at < overlay_at:
                failures.append(
                    "STACK ORDER (invariant 10): the %s is declared BEFORE the "
                    "opaque 3D overlay in lib/screens/constellation_screen.dart, "
                    "so it is painted over and cannot be tapped while 3D mode is "
                    "active. A Stack hit-tests its LAST child first — move the "
                    "`if (_is3DView) Positioned.fill(...)` line to sit directly "
                    "after the 2D canvas AnimatedBuilder and before every "
                    "interactive control." % name
                )


# ---------------------------------------------------------------------------
# 11. Firestore rules are ownership-scoped.
#
# `firestore/firestore.rules` shipped
#
#     match /sponsor_bundles/{docId} {
#       allow read, write: if request.auth != null;
#     }
#
# on a collection of clinical step-work bundles. `request.auth != null` is not
# an authorisation check, it is a "is anyone signed in" check — so every
# authenticated user could read, sign, and rewrite every bundle anyone else had
# shared. It survived because nothing tested the rules and nothing in the Dart
# client would have revealed it: the client only ever reads documents it just
# created, so the missing boundary never produced a wrong value, only a
# reachable one.
#
# The gate scans BOTH rules files, because `firebase.json` deploys
# `firestore/firestore_v2.rules` — that file, not the legacy one, is what the
# emulator and production enforce. The legacy file is still scanned because
# it is still in the repo: if anyone deployed it again, moderation would
# regress silently (its `isModerator()` is dead code and its
# `community_feeds` update still lets any signed-in user bump counters).
# A missing file is a failure, not a skip: silently scanning nothing is how
# the deployed file went unscanned in the first place (M13).
#
# Two things must hold, and the second is the one that is easy to get wrong:
#
#   a. No `allow` may be gated on `request.auth != null` ALONE. That expression
#      is a session check and must never be the whole condition.
#   b. Every `match` block over a collection holding user content must bind at
#      least one path segment to `request.auth.uid`. A field-based check
#      (`resource.data.ownerUid == request.auth.uid`) is NOT sufficient and is
#      the trap: the document is written BY the caller, so the caller chooses
#      that field. Only the path is not caller-chosen.
#
#      D0-03 corrected the old "no custom claim" claim in this comment: a
#      server-issued `moderator` custom claim DOES exist now
#      (`tools/set_moderator_claim.mjs`, read by `isModerator()` in the
#      deployed rules). The claim is for MODERATION, a role; the path is
#      still the partition for OWNERSHIP, because ownership is per-document,
#      not a role.
# ---------------------------------------------------------------------------
RULES_FILES = [
    ROOT / "firestore" / "firestore_v2.rules",  # deployed (firebase.json)
    ROOT / "firestore" / "firestore.rules",  # legacy, still in the repo
]

for RULES in RULES_FILES:
    rel_rules = RULES.relative_to(ROOT).as_posix()
    if not RULES.exists():
        failures.append(
            "%s is missing. Invariant 11 checks that the cloud rules stay "
            "ownership-scoped." % rel_rules
        )
        continue
    rules_src = strip_comments(read(RULES))

    # (a) An `allow` whose condition is exactly the session check.
    #
    # EXEMPT — READ ONLY: `community_feeds` and `circle_v2`, whose reads are
    # intentionally shared — a Recovery Circle is the product, not an inbox,
    # so requiring a per-user path would make the feed single-user. Only the
    # bare `allow read` is exempted, never a write: a bare session check on
    # create/update/delete still fails the gate. `circle_v2`'s nested
    # `reactions` read is exempted with it, because reactions are visible on
    # the shared post (the block regex captures the nested block inside the
    # `circle_v2` body). The shared collections' writes are constrained by
    # the immutability pins in (b) instead, which is the meaningful boundary
    # there: anyone may read the circle, nobody may rewrite anyone's post.
    SHARED_READ_ONLY = {"community_feeds", "circle_v2"}

    for block in re.finditer(
        r"(match\s+/([A-Za-z_][A-Za-z0-9_]*)/\{(\w+)\}\s*\{)(.*?)\n(\s*)\}",
        rules_src,
        re.S,
    ):
        root = block.group(2)
        body = block.group(4)
        if not re.search(r"allow\s+", body):
            continue
        for m in re.finditer(
            r"allow\s+((?:read|write|create|update|delete)"
            r"(?:\s*,\s*(?:read|write|create|update|delete))*)"
            r"\s*:\s*if\s+([^;{]+)",
            body,
        ):
            ops = m.group(1)
            condition = " ".join(m.group(2).split())
            if condition == "request.auth != null":
                if root in SHARED_READ_ONLY and ops.strip() == "read":
                    continue
                line = (
                    rules_src[
                        : block.start(4) + m.start()
                    ].count("\n")
                    + 1
                )
                failures.append(
                    "FIREBASE RULE at %s:%d (`/%s`) is "
                    "gated on `request.auth != null` ALONE. That is a session "
                    "check, not an authorisation check — it grants the operation "
                    "to every signed-in user. Add an ownership condition (a path "
                    "segment bound to `request.auth.uid`); do not rely on a "
                    "document field, because the caller writes that field."
                    % (rel_rules, line, root)
                )

    # (b) Per-collection requirements. Two shapes, because there are two kinds of
    # collection here, and conflating them would either over- or under-enforce:
    #
    #   PRIVATE  — content only the owner may touch. `sponsor_bundles`,
    #              `sponsorBundles`, `care_alerts`. MUST bind a path segment to
    #              `request.auth.uid`. A `resource.data.<field> == request.auth.uid`
    #              test is NOT accepted: for a document the caller itself created,
    #              the caller chose that field.
    #
    #   SHARED   — `community_feeds` is a feed, not an inbox. Reads are meant to be
    #              shared, so a path partition would be wrong (it would make the
    #              Recovery Circle single-user). What must be protected instead is
    #              authorship: no client may rewrite `authorAlias`, `body`, or
    #              moderation `status` on a post it does not own. Moderation
    #              itself is moderator-only in the deployed rules through the
    #              server-issued custom claim (D0-03), so the only safe posture
    #              for a client update is that those three are IMMUTABLE.
    #
    #   CIRCLE_V2 — `circle_v2` is also a shared feed, so its read is exempted
    #              in (a) — but its DELETE is not path-bound and cannot be: the
    #              path segment is `postId`, an auto-id, not a uid, so no
    #              segment can equal `request.auth.uid`. Restructuring the path
    #              to `circle_v2/{ownerUid}/...` would break every existing
    #              client write and stored document, and is out of scope here.
    #              The delete is therefore checked differently: it trusts the
    #              STORED `resource.data.ownerUid` field, which the caller
    #              cannot choose on a delete — only which document to delete —
    #              and which was fixed at create time. So the gate pins the
    #              backstop: the CREATE rule in the same block must bind
    #              `request.resource.data.ownerUid == request.auth.uid`. If
    #              that create binding is ever weakened, the delete follows it
    #              with no gate firing — unless this check is here.
    PRIVATE_COLLECTIONS = {
        "sponsor_bundles": "clinical step-work bundles",
        "sponsorBundles": "the sponsor inbox (clinical step-work bundles)",
        "care_alerts": "distress signals",
    }
    IMMUTABLE_FEED_FIELDS = ("authorAlias", "body", "status")

    for block in re.finditer(
        r"match\s+/([A-Za-z_][A-Za-z0-9_]*)/\{(\w+)\}\s*\{(.*?)\n\s*\}",
        rules_src,
        re.S,
    ):
        root, segment, body = block.group(1), block.group(2), block.group(3)
        if not re.search(r"allow\s+(?:read|write|create|update|delete)", body):
            continue

        if root in PRIVATE_COLLECTIONS:
            if ("%s == request.auth.uid" % segment) not in body:
                failures.append(
                    "FIREBASE RULE: the `/%s/{%s}` block in "
                    "%s grants access without binding `%s` to "
                    "`request.auth.uid`. It holds %s, which is private, so the "
                    "partition must be the PATH. Checking "
                    "`resource.data.ownerUid == request.auth.uid` instead is not "
                    "equivalent: the caller writes that field." % (
                        root, segment, rel_rules, segment,
                        PRIVATE_COLLECTIONS[root])
                )
            # `allow read, write: if <auth-only>` is already caught above, but a
            # `write` alias can smuggle the same thing past that pass.
            if re.search(r"allow\s+(?:read\s*,\s*)?write\s*:\s*if\s+([^;{]+)", body):
                for m2 in re.finditer(
                    r"allow\s+(?:read\s*,\s*)?write\s*:\s*if\s+([^;{]+)", body
                ):
                    if "%s == request.auth.uid" % segment not in m2.group(1):
                        failures.append(
                            "FIREBASE RULE: `/%s/{%s}` grants `write` on a condition "
                            "that does not include `%s == request.auth.uid`."
                            % (root, segment, segment)
                        )

        elif root == "circle_v2":
            delete_m = re.search(
                r"allow\s+delete\s*:\s*if\s+([^;{]+)", body
            )
            if delete_m and (
                "resource.data.ownerUid == request.auth.uid"
                in " ".join(delete_m.group(1).split())
            ):
                # Field-only delete: the path segment is `postId`, an auto-id,
                # so there is no path binding to require. The create rule is
                # the only backstop — pin it (see the (b) comment above).
                if "request.resource.data.ownerUid == request.auth.uid" not in body:
                    failures.append(
                        "FIREBASE RULE: `/circle_v2/{postId}` in %s allows "
                        "delete on `resource.data.ownerUid == request.auth.uid` "
                        "alone, but the create rule in the same block does not "
                        "bind `request.resource.data.ownerUid` to "
                        "`request.auth.uid`. The stored field is only trustworthy "
                        "because the create rule fixes it at write time; without "
                        "that binding any caller could create a document with "
                        "another user's ownerUid and then delete it. Either "
                        "restore the create binding or bind the delete to a "
                        "path-segment uid." % rel_rules
                    )

        elif root == "community_feeds":
            if re.search(r"allow\s+update\s*:", body):
                for field in IMMUTABLE_FEED_FIELDS:
                    pin = "request.resource.data.%s == resource.data.%s" % (field, field)
                    if pin not in body:
                        failures.append(
                            "FIREBASE RULE: `/community_feeds/{docId}` allows update "
                            "without pinning `%s` (`%s` absent). Without it any "
                            "signed-in user can rewrite a post's %s — for `status` "
                            "that means approving or hiding anyone's post, including "
                            "their own past moderation. Moderation is moderator-only "
                            "in the deployed rules through the server-issued custom "
                            "claim (D0-03); a client update must leave these fields "
                            "immutable."
                            % (field, pin, field)
                        )


# ---------------------------------------------------------------------------
# 12. The companion's art is VECTOR, not system emoji.
#
# A tester filed: "the avatars for the recovery pet... we absolutely NEED custom
# generated stuff for that. not the emoji icons." The composite creature was
# already painted and the species picker was converted, but the DRESSER GRID, the
# starter-preset picker, the "Wearing Today" chips and three mood readouts still
# rendered font glyphs -- and the `emoji` field that fed them lived in the DATA
# file, so the visual identity of a cosmetic was a codepoint in
# `pet_cosmetic_catalog.dart`.
#
# Why a gate. Every other check in this repo passes happily with an emoji in the
# tree: an emoji is valid Dart, renders in `flutter test` (the test font has
# glyphs), and cannot break a layout the analyzer can see. It is a font
# DEPENDENCY that varies per device and renders as tofu on exactly the low-end
# builds the reduced-motion path exists for. So the whole class is invisible to
# every other gate, which is the definition of needing one.
#
# Two parts, because there were two ways back in:
#   a. no identifier from the removed emoji surface may be referenced, and
#   b. no companion DATA file may declare a glyph.
# (b) matters most. Re-adding `"emoji": "..."` to the catalogue would put a
# second, competing source of truth for how an item looks back in place, and the
# next person would reasonably reach for it.
#
# KNOWN LIMIT, deliberately accepted: this is a scan for the identifiers that
# were removed, not a scan for all non-ASCII text. A NEW emoji introduced under
# a fresh name would pass. Catching that needs a judgement call about which
# codepoints are art (the UI legitimately uses '·', '✦', '—'), and a gate that
# cries wolf about typography gets switched off.
#
# 2026-12-04 (M12): the limit was live, not hypothetical. Three surfaces
# passed the gate under fresh names: the gratitude mood map keyed its glyphs
# under the string key `'emoji':` (never matching `\.emoji\b`) in a file the
# gate did not list, the seventh-tradition list rendered glyphs inline in a
# `Text`, and `weatherEmoji()` returned glyphs from the service to the
# meeting-map chip. All three are now vector, and the gate covers them:
# the file list below grew to include all three surfaces, and the pattern
# now also matches the `weatherEmoji` helper name and the `'emoji':` map-key
# shape, so any of the three returning in its old form goes red.
# ---------------------------------------------------------------------------
COMPANION_ART_FILES = [
    "widgets/avatar_visual_layer.dart",
    "screens/avatar_dresser_screen.dart",
    "screens/pet_home_screen.dart",
    "screens/onboarding_screen.dart",
    "widgets/recovery_pet_card.dart",
    "screens/gratitude_entry_screen.dart",
    "screens/seventh_tradition_screen.dart",
    "screens/meeting_map_screen.dart",
    "services/weather_service.dart",
]
# Removed identifiers. `displayEmoji`/`emojiForCosmetic` were the lookup,
# `presetEmojis` the preset map, and `.emoji` / `mood.emoji` the fields.
# `weatherEmoji` was the WMO-code-to-glyph helper (now a Material icon), and
# `['"]?emoji['"]?\s*:` is the map-key shape the gratitude mood list hid
# behind — note the quote: `'emoji':` has a `'` between the name and the
# colon, so a bare `emoji\s*:` never matches it.
REMOVED_ART = re.compile(
    r"displayEmoji|emojiForCosmetic|presetEmojis|weatherEmoji|\.emoji\b|species\.emoji|['\"]?emoji['\"]?\s*:"
)
# Data files that must stay art-free.
COMPANION_DATA_FILES = [
    "services/pet_cosmetic_catalog.dart",
    "services/recovery_pet_service.dart",
]

art_hits = []
for rel in COMPANION_ART_FILES:
    path = LIB / rel
    if not path.exists():
        failures.append(
            "lib/%s is missing. Invariant 12 checks the companion art surfaces "
            "there; if the screen moved, update this gate." % rel
        )
        continue
    for lineno, line in enumerate(strip_comments(read(path)).splitlines(), 1):
        if REMOVED_ART.search(line):
            art_hits.append("lib/%s:%d: %s" % (rel, lineno, line.strip()[:100]))

for rel in COMPANION_DATA_FILES:
    path = LIB / rel
    if not path.exists():
        failures.append("lib/%s is missing. Invariant 12 checks it." % rel)
        continue
    text = strip_comments(read(path))
    if re.search(r"String\s+emoji\b|emoji\s*:", text):
        art_hits.append(
            "lib/%s declares an emoji field/literal. The visual identity of a "
            "cosmetic is a silhouette in CosmeticArt (widgets/"
            "cosmetic_icon_painter.dart); a glyph in the data file is a second "
            "source of truth for the same question." % rel
        )

if art_hits:
    failures.append(
        "COMPANION ART MUST BE VECTOR (invariant 12). These render a system font "
        "glyph as artwork, which varies per device and is tofu on the low-end "
        "builds that need the reduced-motion path most: " + " || ".join(art_hits)
    )

# The art must also EXIST, or deleting the emoji leaves a blank grid.
ICON_PAINTER = LIB / "widgets" / "cosmetic_icon_painter.dart"
if not ICON_PAINTER.exists():
    failures.append(
        "lib/widgets/cosmetic_icon_painter.dart is missing. Invariant 12 "
        "removed the emoji fallback; without this painter the dresser grid, the "
        "preset picker and the Wearing Today chips have nothing to draw."
    )


# ---------------------------------------------------------------------------
# 13. The fellowship reward is downstream of its signature check.
#
# The handshake paid 50 XP for scanning a QR carrying `{alias, ts}`. That is one
# directional (only the scanner was rewarded) and its 24-hour cooldown was keyed
# on the ALIAS, which the peer chooses -- so "BrightOak" -> "BrightOak2" reset
# the limit and the XP was farmable at an arbitrary rate.
#
# `FellowshipAttestationService` now signs a nonce pair with a per-install
# Ed25519 key, so both sides hold a signature from the other before either is
# paid. That guarantee lives or dies on ONE property of the screen: the verify
# call must come before the reward. A reorder compiles, passes every behavioural
# test (a valid code produces identical rows either way), and silently restores
# the exploit. Nothing else in the build catches it.
#
# Hence a gate on statement order. Comments are stripped first, because both the
# screen and this file DESCRIBE the ordering in prose that contains the very
# identifiers being searched for.
# ---------------------------------------------------------------------------
SYNC_SCREEN = LIB / "screens" / "fellowship_sync_screen.dart"

if not SYNC_SCREEN.exists():
    failures.append(
        "lib/screens/fellowship_sync_screen.dart is missing. Invariant 13 "
        "checks that the reward is downstream of the signature check there."
    )
else:
    sync_src = strip_comments(read(SYNC_SCREEN))

    # The scanner path, by brace balance, so a helper method's copy of a name
    # cannot satisfy or trip the check.
    def _handler_body(src):
        start = src.find("Future<void> _handleScanned")
        if start == -1:
            return None
        open_at = src.find("{", start)
        depth = 0
        for i in range(open_at, len(src)):
            if src[i] == "{":
                depth += 1
            elif src[i] == "}":
                depth -= 1
                if depth == 0:
                    return src[open_at : i + 1]
        return None

    body = _handler_body(sync_src)
    if body is None:
        failures.append(
            "Could not locate `_handleScanned` (or its braces are unbalanced) "
            "in lib/screens/fellowship_sync_screen.dart. Invariant 13 cannot "
            "check the verify/reward order, so it would pass without checking "
            "anything -- a gate that cannot see is not a gate. Update the "
            "needle here."
        )
    else:
        verify_at = body.find("FellowshipAttestationService.verify")
        reward_at = body.find("_completeHandshake")
        if verify_at == -1:
            failures.append(
                "FELLOWSHIP REWARD WITHOUT VERIFICATION (invariant 13): "
                "_handleScanned no longer calls FellowshipAttestationService."
                "verify, so a code with no signature would be scanned, recorded "
                "and paid. Either the attestation call was removed or this gate "
                "needs a new needle."
            )
        elif reward_at == -1:
            failures.append(
                "FELLOWSHIP REWARD WITHOUT VERIFICATION (invariant 13): "
                "_handleScanned no longer calls _completeHandshake. Update this "
                "gate's needle if the reward path was renamed."
            )
        elif verify_at > reward_at:
            failures.append(
                "FELLOWSHIP REWARD BEFORE VERIFICATION (invariant 13): in "
                "_handleScanned the handshake is recorded and paid before its "
                "signature is checked. Either order compiles, both produce "
                "identical rows for a valid code, and no behavioural test can "
                "see it -- but it silently restores the exploit invariant 13 "
                "was added for. Move the verify call above the reward."
            )

    # The cooldown must not be keyed on the peer-chosen alias alone.
    if "getRecentFellowshipSyncsForPeerKey" not in sync_src:
        failures.append(
            "FELLOWSHIP COOLDOWN KEYED ON A CALLER-CHOSEN STRING (invariant "
            "13): lib/screens/fellowship_sync_screen.dart no longer calls "
            "getRecentFellowshipSyncsForPeerKey. The alias is chosen by the "
            "peer, so keying the 24-hour limit on it means renaming defeats "
            "the limit. This is the same trap as the Firestore field-ownership "
            "rule in invariant 11: only the peer's public key is not "
            "renamable."
        )


# ---------------------------------------------------------------------------
# 14. A release build must never silently fall back to the debug key.
#
# `android/app/build.gradle.kts` used to end with
#   signingConfig = if (releaseSig.storeFile?.exists() == true) releaseSig
#                   else signingConfigs.getByName("debug")
# which reads like a safety net and is actually the opposite. A debug-signed
# AAB builds cleanly, `jarsigner -verify` reports `jar verified.`, and the
# failure surfaces only as an opaque Play signature rejection -- or as nothing,
# if nobody checks. Every step between the mistake and discovery is green.
#
# The fallback is still legal for a DEBUG build (release keys are gitignored,
# so a fresh clone legitimately has none and must still build). The two
# requirements cannot both be satisfied by one `if`, so this pins the pieces
# that make them separable:
#   (a) release detection inspects the requested task names, not an assumption;
#   (b) that flag guards a throw on the missing-keystore path;
#   (c) the debug fallback itself still exists, because debug needs a signer.
# Removing (b) re-opens the silent-debug-signing trap and fails the gate.
# Written as a pure function so `selftest_invariant14.py` can prove it goes red.
# ---------------------------------------------------------------------------
def check_release_signing(gradle_src):
    out = []
    flat = " ".join(gradle_src.split())
    # The guard as it must actually be WRITTEN, not merely mentioned. Checking
    # for the bare flag name would pass `if (false) { throw ... }`, which is
    # the original bug wearing a hat.
    GUARD = "if (RELEASE_VARIANT_REQUESTED)"

    if (
        'signingConfigs.getByName("debug")' not in gradle_src
        and "signingConfigs.getByName('debug')" not in gradle_src
    ):
        out.append(
            "RELEASE SIGNING NO LONGER HAS A DEBUG FALLBACK AT ALL (invariant "
            "14): expected the release buildType to reference "
            'signingConfigs.getByName("debug"). A debug APK built by `flutter '
            "build apk --debug` needs a signing config, and if that lookup has "
            "gone, debug builds may be failing or shipping unsigned."
        )

    if "startParameter.taskNames" not in flat:
        out.append(
            "RELEASE BUILD NO LONGER DETECTS THAT IT IS A RELEASE (invariant "
            "14): android/app/build.gradle.kts no longer inspects "
            "gradle.startParameter.taskNames. Without that check the build "
            "cannot tell 'asked for a release' from 'asked for a debug', which "
            "is the only thing that lets a missing keystore be fatal for "
            "release while staying harmless for debug."
        )

    if "RELEASE_VARIANT_REQUESTED" not in gradle_src:
        out.append(
            "MISSING-KEYSTORE RELEASE FALLBACK IS SILENT AGAIN (invariant 14): "
            "the RELEASE_VARIANT_REQUESTED guard is gone from "
            "android/app/build.gradle.kts. A release build with no keystore "
            "will again fall through to the debug key, build successfully, and "
            "verify successfully."
        )
    elif GUARD not in flat:
        # The flag exists but is not guarding anything. This is the subtle
        # case: the variable is computed, so the file still *reads* as though
        # release detection happened, while the branch that needs it has been
        # rewritten to a constant.
        out.append(
            "RELEASE DETECTION NO LONGER GUARDS THE MISSING-KEYSTORE BRANCH "
            "(invariant 14): RELEASE_VARIANT_REQUESTED is declared but the "
            'literal `%s` does not appear in android/app/build.gradle.kts. '
            "Computing the flag while the branch that needs it no longer tests "
            "it is the original bug with the guard still in the file."
            % GUARD
        )
    else:
        # Positional: the throw must be INSIDE the guarded branch, not merely
        # present somewhere later in the file. `GradleException` alone is not
        # enough -- `val ignored = GradleException(...)` keeps that string
        # while removing the failure entirely.
        tail = flat.split(GUARD, 1)[1][:300]
        if "throw" not in tail:
            out.append(
                "RELEASE VARIANT IS DETECTED BUT NOTHING IS THROWN (invariant "
                '14): the branch `%s` does not throw. Detecting a release '
                "build and then continuing with the debug key is the exact "
                "failure this invariant exists to stop; a warning is not a "
                "refusal." % GUARD
            )
        if "GradleException" not in gradle_src:
            out.append(
                "RELEASE MISSING-KEYSTORE FAILURE NO LONGER THROWS A "
                "GradleException (invariant 14): expected the guarded branch "
                "in android/app/build.gradle.kts to throw a GradleException."
            )
    # PB-m2: variant-agnostic lifecycle tasks (assemble/bundle/build) build
    # every variant, release included, so they must count as
    # release-requested. A bare `gradle :app:bundle` with no keystore used to
    # skip the throw because no task name contained "release".
    if 'in setOf("assemble", "bundle", "build")' not in flat:
        out.append(
            "RELEASE DETECTION NO LONGER COVERS BARE LIFECYCLE TASKS "
            "(invariant 14, PB-m2): RELEASE_VARIANT_REQUESTED must treat "
            "`assemble`, `bundle` and `build` as release-requested — those "
            "tasks build every variant, release included. Without that arm a "
            "bare `gradle :app:bundle` with no keystore skips the throw and "
            "debug-signs the release artifact."
        )
    # PB-m2: the debug fallback must be assigned only inside
    # `if (!RELEASE_VARIANT_REQUESTED)`, never as the plain else of the
    # keystore check — otherwise any invocation the detection misses lands
    # on the debug key.
    if "else if (!RELEASE_VARIANT_REQUESTED)" not in flat:
        out.append(
            "DEBUG FALLBACK IS NO LONGER GATED ON NON-RELEASE (invariant 14, "
            "PB-m2): the release buildType must assign the debug "
            "signingConfig only inside `if (!RELEASE_VARIANT_REQUESTED)`. An "
            "unconditional `else debug` lets any invocation the release "
            "detection misses silently debug-sign a release artifact."
        )
    return out


GRADLE_APP = ROOT / "android" / "app" / "build.gradle.kts"
if not GRADLE_APP.exists():
    notes.append("invariant 14: android/app/build.gradle.kts not present; skipped")
else:
    failures.extend(check_release_signing(read(GRADLE_APP)))


def main() -> int:
    for note in notes:
        print("NOTE: %s" % note)

    if failures:
        for f in failures:
            print("FAIL: %s" % f)
        print(
            "\n%d invariant failure(s). See AGENTS.md and "
            "blueprints/UI-UX-themes-plan.md for the intent behind each rule."
            % len(failures)
        )
        return 1

    print("PASS: %d architecture invariants hold" % 14)
    return 0


if __name__ == "__main__":
    sys.exit(main())
