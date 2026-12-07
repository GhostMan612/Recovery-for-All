// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';
import 'feedback_service.dart';
import '../database/recovery_database.dart';
import 'constellation_service.dart';
import 'pet_cosmetic_catalog.dart';
import 'step_counter_service.dart';

enum PetMoodX {
  happy('Happy'),
  neutral('Neutral'),
  sad('Sad');

  final String label;
  const PetMoodX(this.label);

  /// REMOVED. This used to return an emoji per mood, drawn as a `Text` glyph on
  /// the pet card and twice on the pet home screen — including inside the
  /// "Meet {name}!" headline.
  ///
  /// A face is drawn by `PetMoodGlyphPainter`
  /// (lib/widgets/cosmetic_icon_painter.dart) instead: real geometry, identical
  /// on every device, and it cannot render as tofu on the low-end builds that
  /// the reduced-motion path exists for. The text [label] remains, because a
  /// screen reader needs words and a painter does not provide them.

  static PetMoodX fromName(String name) {
    return PetMoodX.values.firstWhere(
      (e) => e.name == name, 
      orElse: () => PetMoodX.neutral
    );
  }
}

enum OutfitUnlockStatus {
  notEnoughSparks,
  bondTooLow,
  seasonLocked,
  unknownItem,
  alreadyOwned,
  available
}

class RecoveryPet {
  final String id;
  final String name;
  final int energy;
  final int bond;
  final PetMoodX mood;
  final int sparks;
  final List<String> unlockedItems;
  final String equippedOutfit;
  final Map<String, String> equippedSlots;
  final String speciesId;
  final int lastFedAt;
  final int createdAt;
  // R19: Trials gear score & path level
  final int pathLevel;
  final int pathXp;

  RecoveryPet({
    required this.id,
    required this.name,
    required this.energy,
    required this.bond,
    required this.mood,
    required this.sparks,
    required this.unlockedItems,
    required this.equippedOutfit,
    required this.equippedSlots,
    this.speciesId = PetSpeciesCatalog.emberKitId,
    required this.lastFedAt,
    required this.createdAt,
    this.pathLevel = 1,
    this.pathXp = 0,
  });

  String? slot(dynamic category) {
    if (category == null) return null;
    final catName = category.toString().split('.').last;
    return equippedSlots[catName];
  }

  /// Low energy means restful, never dead ("I'm here when you are").
  bool get isResting => energy < 25;

  /// Calculates the total gear score based on equipped cosmetics.
  /// Each equipped item contributes its cost as gear score.
  /// Free/base items (cost 0) contribute 0.
  /// Seasonal/launch items count if currently equipped.
  int get gearScore {
    int score = 0;
    for (final entry in equippedSlots.entries) {
      final itemId = entry.value;
      final item = PetCosmeticCatalog.all
          .where((c) => c.id == itemId)
          .firstOrNull;
      if (item != null) {
        score += item.cost;
      }
    }
    return score;
  }

  /// Calculates the Path Level based on total gear score and path XP.
  /// Each 500 gear score = 1 Path Level.
  /// Each 100 path XP = 1 Path Level.
  int get pathLevelComputed {
    final gearLevels = gearScore ~/ 500;
    final xpLevels = pathXp ~/ 100;
    return 1 + gearLevels + xpLevels;
  }

  /// Number of ability slots available in Trials based on Path Level.
  /// Base 2 slots at Level 1, +1 slot every 2 levels (max 6).
  int get abilitySlots {
    final level = pathLevelComputed;
    return (2 + (level - 1) ~/ 2).clamp(2, 6);
  }

  /// Creates a copy of this pet with the given fields replaced.
  RecoveryPet copyWith({
    String? id,
    String? name,
    int? energy,
    int? bond,
    PetMoodX? mood,
    int? sparks,
    List<String>? unlockedItems,
    String? equippedOutfit,
    Map<String, String>? equippedSlots,
    String? speciesId,
    int? lastFedAt,
    int? createdAt,
    int? pathLevel,
    int? pathXp,
  }) {
    return RecoveryPet(
      id: id ?? this.id,
      name: name ?? this.name,
      energy: energy ?? this.energy,
      bond: bond ?? this.bond,
      mood: mood ?? this.mood,
      sparks: sparks ?? this.sparks,
      unlockedItems: unlockedItems ?? this.unlockedItems,
      equippedOutfit: equippedOutfit ?? this.equippedOutfit,
      equippedSlots: equippedSlots ?? this.equippedSlots,
      speciesId: speciesId ?? this.speciesId,
      lastFedAt: lastFedAt ?? this.lastFedAt,
      createdAt: createdAt ?? this.createdAt,
      pathLevel: pathLevel ?? this.pathLevel,
      pathXp: pathXp ?? this.pathXp,
    );
  }
}

/// Adoptable companion styles ("single companion vs unlockable species"
/// checklist decision: multi-species, cosmetic-gated like everything else).
class PetSpecies {
  final String id;
  final String label;
  final String tagline;

  /// Catalog body form applied when this species is adopted.
  final String bodyItemId;

  /// Aura equipped alongside the body form.
  final String defaultAuraId;
  final int unlockSparks;
  final double unlockBond; // 0..1 fraction

  const PetSpecies({
    required this.id,
    required this.label,
    required this.tagline,
    required this.bodyItemId,
    required this.defaultAuraId,
    required this.unlockSparks,
    required this.unlockBond,
  });
}

class PetSpeciesCatalog {
  static const String emberKitId = 'ember_kit';
  static const List<PetSpecies> all = [
    PetSpecies(
      id: emberKitId,
      label: 'Ember Kit',
      tagline: 'A warm little flame that never burns out.',
      bodyItemId: 'body_ember',
      defaultAuraId: 'aura_warm',
      unlockSparks: 0,
      unlockBond: 0,
    ),
    PetSpecies(
      id: 'tide_kin',
      label: 'Tide Kin',
      tagline: 'Soft as the shore, steady as the moon.',
      bodyItemId: 'body_tide',
      defaultAuraId: 'aura_calm_blue',
      unlockSparks: 40,
      unlockBond: 0.15,
    ),
    PetSpecies(
      id: 'moss_sprite',
      label: 'Moss Sprite',
      tagline: 'Grows a little every single day.',
      bodyItemId: 'body_moss',
      defaultAuraId: 'aura_forest',
      unlockSparks: 55,
      unlockBond: 0.25,
    ),
    PetSpecies(
      id: 'star_whelp',
      label: 'Star Whelp',
      tagline: 'Carries its own night sky.',
      bodyItemId: 'body_starlit',
      defaultAuraId: 'aura_starfield',
      unlockSparks: 90,
      unlockBond: 0.45,
    ),
    PetSpecies(
      id: 'sovereign_linx',
      label: 'Sovereign Lynx',
      tagline: 'Quiet dignity earned over miles.',
      bodyItemId: 'body_sovereign',
      defaultAuraId: 'aura_sovereign',
      unlockSparks: 150,
      unlockBond: 0.65,
    ),
    PetSpecies(
      id: 'riverglass_otter',
      label: 'Riverglass Otter',
      tagline: 'Plays through every season.',
      bodyItemId: 'body_tide',
      defaultAuraId: 'aura_calm_blue',
      unlockSparks: 70,
      unlockBond: 0.35,
    ),
    PetSpecies(
      id: 'prairie_ember_hare',
      label: 'Prairie Ember Hare',
      tagline: 'Quick heart, warm burrow.',
      bodyItemId: 'body_ember',
      defaultAuraId: 'aura_warm',
      unlockSparks: 120,
      unlockBond: 0.55,
    ),
    PetSpecies(
      id: 'north_star_loon',
      label: 'North Star Loon',
      tagline: 'Minnesota\'s state bird carries its own compass.',
      bodyItemId: 'body_starlit',
      defaultAuraId: 'aura_starfield',
      unlockSparks: 200,
      unlockBond: 0.75,
    ),
  ];

  /// Fail-closed (P23/x-m8): an unknown species id returns null instead of
  /// silently rendering the wrong pet form (the first species).
  static PetSpecies? byId(String id) {
    for (final s in all) {
      if (s.id == id) return s;
    }
    return null;
  }
}

class RecoveryPetService {
  static const String _keyPet = 'recovery_pet_v1';
  static const String _keyWalkDay = 'recovery_pet_walk_day_v1';
  // Legacy daily-earn ledger (M4 migration — NOT the live ledger): before
  // M4 the cap was tracked in SharedPreferences under this key. The live
  // ledger is now the Drift `pet_events` sum read by [earnedToday]. The
  // literal MUST stay in this file: invariant 3 pins it
  // (tools/verify_invariants.py REQUIRED_KEYS), and
  // [migrateLegacyEarnDayLedger] reads it once to carry any same-day
  // balance into Drift, then removes it. Do not delete this constant
  // until the migration itself is deleted in the same change.
  static const String _keyEarnDayLegacy = 'recovery_pet_earn_day_v1';
  static const String defaultName = 'Kin';
  static const String defaultPetId = 'active_pet';

  static const int sparksCheckIn = 5;
  static const int sparksJournal = 10;
  static const int sparksGround = 8;
  static const int sparksWalk = 15;
  static const int sparksGratitude = 5;
  static const int sparksMeeting = 8;
  static const int sparksWellness = 6;
  static const int sparksGoalComplete = 15;
  static const int sparksWorksheet = 15;
  static const int sparksSignOff = 40;
  static const int sparksStar = 20;
  static const int outfitUnlockCost = 40;
  static const int maxWalksPerDay = 2;

  /// Soft ceiling on earned Sparks per calendar day across ALL actions.
  /// Store-rule #1: the economy cannot be gamed, and nobody should feel
  /// they must grind to keep their companion well.
  /// CAP-EXEMPT streams (product decision, Aug 25): milestones/seeds,
  /// meeting attendance, and walks — showing up and moving your body
  /// should never be tapered. Exercise-style rewards, if ever added,
  /// stay capped (unverifiable → abusable).
  static const int dailyEarnCap = 150;

  /// Compassionate idle decay (pet checklist §2): after [idleGracePeriod]
  /// of quiet days the companion winds down toward rest at
  /// [idleDecayPerDay] Energy per day, floored at [restingFloor] — it
  /// rests, it never starves, and Bond never decays. Any care action
  /// resets the clock (every reward stamps lastFedAt).
  static const Duration idleGracePeriod = Duration(hours: 48);
  static const int idleDecayPerDay = 4;

  /// Floor inside the resting zone (< 25) — reachable, never crossed.
  static const int restingFloor = 20;

  /// Pure idle-decay math: energy [energy] last interacted at
  /// [lastFedAtMs], evaluated at [now]. Unit-testable by design.
  static int decayedEnergy(int energy, int lastFedAtMs, DateTime now) {
    if (energy <= restingFloor) return energy;
    final idleMs = now.millisecondsSinceEpoch - lastFedAtMs;
    if (idleMs <= idleGracePeriod.inMilliseconds) return energy;
    final idleDays =
        (idleMs - idleGracePeriod.inMilliseconds) ~/
            const Duration(hours: 24).inMilliseconds;
    if (idleDays <= 0) return energy;
    return max(energy - idleDays * idleDecayPerDay, restingFloor);
  }

  static RecoveryPet evaluateLevel(RecoveryPet pet) {
    final calculated = (pet.pathXp / 100).floor() + 1;
    if (calculated > pet.pathLevel) return pet.copyWith(pathLevel: calculated);
    return pet;
  }

  /// Counter milestone chip rewards by label tier.
  static const Map<String, int> milestoneRewards = {
    '24 Hours': 25,
    '30 Days': 40,
    '60 Days': 55,
    '90 Days': 70,
    '6 Months': 85,
    '1 Year': 100,
    '2 Years': 150,
  };

  // ---- Daily gentle quest (pet-expansion-spec P3.1) ----

  static const String _keyQuest = 'pet_quest_v1';
  static const int sparksQuestBonus = 10;

  /// Invitations only — never assignments. Unfinished quests vanish at
  /// midnight unmentioned; no streaks, no makeups, no guilt copy.
  static const Map<String, String> questCatalog = {
    'journal': 'Write one honest journal reflection',
    'gratitude': 'Note one thing you are grateful for',
    'grounding': 'Take sixty slow grounding breaths',
    'wellness': 'Check in with your wellness wheel',
    'walk': 'Step outside for a short walk',
    'meeting': 'Sit with your recovery circle',
  };

  /// Today's invitation, rolling over at local midnight. Deterministic
  /// day-of-year rotation so both fresh installs and old pets agree.
  static Future<({String id, String title, bool done})> todayQuest() async {
    final prefs = SharedPreferencesAsync();
    final raw = await prefs.getString(_keyQuest);
    final today = _todayKey();
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        if (decoded['date'] == today &&
            questCatalog.containsKey(decoded['id'])) {
          return (
            id: decoded['id'] as String,
            title: questCatalog[decoded['id']]!,
            done: decoded['done'] as bool? ?? false,
          );
        }
      } catch (_) {}
    }
    final dayOfYear = DateTime.now().difference(DateTime(
            DateTime.now().year, 1, 1))
        .inDays;
    final ids = questCatalog.keys.toList();
    final id = ids[dayOfYear % ids.length];
    await prefs.setString(
        _keyQuest, jsonEncode({'date': today, 'id': id, 'done': false}));
    return (id: id, title: questCatalog[id]!, done: false);
  }

  /// If [type] matches today's unfinished invitation, mark it done and
  /// return the bonus Sparks (a CAPPED stream — quests are app actions).
  ///
  /// [earnedSoFar] is the capped-stream Sparks already earned today,
  /// including the grant this bonus rides on, so the bonus can only fill
  /// what is left of the daily cap. The bonus itself is recorded by the
  /// caller's Drift pet event (folded into that event's sparksDelta);
  /// there is no separate prefs ledger any more (M4).
  static Future<int> _consumeQuestBonus(
    String type, {
    required int earnedSoFar,
  }) async {
    try {
      final prefs = SharedPreferencesAsync();
      final raw = await prefs.getString(_keyQuest);
      if (raw == null) return 0;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      if (decoded['done'] == true || decoded['id'] != type) return 0;
      await prefs.setString(
        _keyQuest,
        jsonEncode({
          'date': decoded['date'],
          'id': decoded['id'],
          'done': true,
        }),
      );

      // Bonus respects the same global cap (never exempt).
      final remaining = dailyEarnCap - earnedSoFar;
      if (remaining <= 0) return 0;
      return sparksQuestBonus.clamp(0, remaining);
    } catch (_) {
      return 0;
    }
  }

  static RecoveryDatabase? _db;

  static const Map<String, String> starterPresets = {
    'pathwalker': 'pathwalker',
    'tidekeeper': 'tidekeeper',
    'embersmith': 'embersmith'
  };

  /// Binds the Drift database.
  ///
  /// Nullable so a test can restore the previous binding in `tearDown`;
  /// `main.dart` is the only production caller and always passes a real
  /// database. A non-nullable parameter would force every test that rebinds to
  /// leave the service pointing at a closed database after the suite ended,
  /// failing an unrelated later file.
  static void bindDatabase(RecoveryDatabase? database) {
    _db = database;
  }

  static RecoveryDatabase? get database => _db;

  // --- Drift mappers (R28) ---
  /// Public mapper for tests and external use.
  static RecoveryPet petFromRow(RecoveryPetRow row) {
    List<String> unlocked;
    try {
      unlocked = (jsonDecode(row.unlockedItems) as List).map((e) => e.toString()).toList();
    } catch (_) {
      unlocked = <String>['starter_glow'];
    }
    Map<String, String> slots;
    try {
      final raw = jsonDecode(row.equippedSlotsJson) as Map<String, dynamic>;
      slots = raw.map((k, v) => MapEntry(k, v.toString()));
    } catch (_) {
      slots = {};
    }
    // Backfill free items + default slots for rows saved before R28
    unlocked.addAll(PetCosmeticCatalog.freeIds.where((id) => !unlocked.contains(id)));
    PetCosmeticCatalog.defaultEquippedSlots.forEach((category, itemId) {
      slots.putIfAbsent(category.name, () => itemId);
    });
    return RecoveryPet(
      id: row.id,
      name: row.name,
      energy: (row.energy * 100).round().clamp(0, 100),
      bond: (row.bond * 100).round().clamp(0, 100),
      mood: PetMoodX.fromName(row.mood),
      sparks: row.sparks,
      unlockedItems: unlocked,
      equippedOutfit: row.equippedOutfit,
      equippedSlots: slots,
      speciesId: row.speciesOrStyle,
      lastFedAt: row.lastFedAt,
      createdAt: row.createdAt,
      pathLevel: row.pathLevel,
      pathXp: row.pathXp,
    );
  }

  /// Public mapper for tests and external use.
  static RecoveryPetRow rowFromPet(RecoveryPet pet) {
    return RecoveryPetRow(
      id: pet.id,
      name: pet.name,
      speciesOrStyle: pet.speciesId,
      energy: (pet.energy / 100).clamp(0.0, 1.0),
      bond: (pet.bond / 100).clamp(0.0, 1.0),
      mood: pet.mood.name,
      sparks: pet.sparks,
      unlockedItems: jsonEncode(pet.unlockedItems),
      equippedOutfit: pet.equippedOutfit,
      lastFedAt: pet.lastFedAt,
      createdAt: pet.createdAt,
      equippedSlotsJson: jsonEncode(pet.equippedSlots),
      pathLevel: pet.pathLevel,
      pathXp: pet.pathXp,
    );
  }

  static Future<RecoveryPet> ensureHatched({String? name}) async {
    // 1. Try Drift first (R28 primary)
    final db = _db;
    if (db != null) {
      try {
        final row = await db.getPet(defaultPetId);
        if (row != null) {
          var pet = petFromRow(row);
          final rested = decayedEnergy(pet.energy, pet.lastFedAt, DateTime.now());
          if (rested != pet.energy) {
            pet = pet.copyWith(energy: rested);
            await save(pet);
          }
          return pet;
        }
      } catch (e) {
        // A DB ERROR is not the same as "there is no pet yet". Falling through
        // to the legacy-prefs branch on an error meant that when the encrypted
        // DB could not be opened (cold start, key not yet available) and the
        // legacy key was also absent — the normal state for any R28-migrated
        // user — a brand-new 100-energy / 0-spark pet was created and written
        // OVER the existing row. Irreversible loss of Sparks, Bond, level and
        // unlocked items. Rethrow instead: a caller can retry, but nobody can
        // silently manufacture a default pet over real data.
        developer.log('[pet] Drift read failed; refusing to fabricate a pet: $e');
        rethrow;
      }
    }
    // 2. Fallback to legacy prefs (migration path)
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString(_keyPet);
    if (jsonStr != null) {
      try {
        final decoded = jsonDecode(jsonStr);
        final unlocked = (decoded['unlockedItems'] as List?)
                ?.map((e) => e.toString()).toList() ??
            <String>['starter_glow'];
        final slots = Map<String, String>.from(decoded['equippedSlots'] ?? {});
        unlocked.addAll(
          PetCosmeticCatalog.freeIds.where((id) => !unlocked.contains(id)),
        );
        PetCosmeticCatalog.defaultEquippedSlots.forEach((category, itemId) {
          slots.putIfAbsent(category.name, () => itemId);
        });
        var pet = RecoveryPet(
          id: decoded['id'] ?? defaultPetId,
          name: decoded['name'] ?? defaultName,
          energy: decoded['energy'] ?? 100,
          bond: decoded['bond'] ?? 0,
          mood: PetMoodX.fromName(decoded['mood'] ?? 'neutral'),
          sparks: decoded['sparks'] ?? 0,
          unlockedItems: unlocked,
          equippedOutfit: decoded['equippedOutfit'] ?? 'default',
          equippedSlots: slots,
          speciesId: decoded['speciesId'] is String
              ? decoded['speciesId'] as String
              : PetSpeciesCatalog.emberKitId,
          lastFedAt: decoded['lastFedAt'] ?? DateTime.now().millisecondsSinceEpoch,
          createdAt: decoded['createdAt'] ?? DateTime.now().millisecondsSinceEpoch,
          pathLevel: decoded['pathLevel'] ?? 1,
          pathXp: decoded['pathXp'] ?? 0,
        );
        final rested = decayedEnergy(pet.energy, pet.lastFedAt, DateTime.now());
        if (rested != pet.energy) {
          pet = pet.copyWith(energy: rested);
        }
        // Migrate to Drift
        await save(pet);
        return pet;
      } catch (_) {}
    }
    final newPet = RecoveryPet(
      id: defaultPetId,
      name: name ?? defaultName,
      energy: 100,
      bond: 0,
      mood: PetMoodX.neutral,
      sparks: 0,
      unlockedItems: PetCosmeticCatalog.freeIds,
      equippedOutfit: 'default',
      equippedSlots: PetCosmeticCatalog.defaultEquippedSlots
          .map((category, itemId) => MapEntry(category.name, itemId)),
      lastFedAt: DateTime.now().millisecondsSinceEpoch,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    await save(newPet);
    return newPet;
  }

  static Future<RecoveryPet> applyStarterPreset(String presetId) async {
    var pet = await ensureHatched();
    final slots = Map<String, String>.from(pet.equippedSlots);
    final presetSlots = PetCosmeticCatalog.starterPresets[presetId];
    if (presetSlots != null) {
      presetSlots.forEach((category, itemId) {
        slots[category.name] = itemId;
      });
    }
    final updated = pet.copyWith(equippedOutfit: presetId, equippedSlots: slots);
    await save(updated);
    return updated;
  }

  static Future<void> save(RecoveryPet pet) async {
    // Dual-write: Drift primary + prefs fallback (R28 transition)
    final db = _db;
    if (db != null) {
      try {
        await db.upsertPet(rowFromPet(pet));
      } catch (_) {}
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await _savePet(pet, prefs);
    } catch (_) {}
  }

  /// Renames the primary companion atomically in Drift and prefs mirror.
  static Future<RecoveryPet?> renamePet(String rawName) async {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) return null;
    final safeName = trimmed.length > 24 ? trimmed.substring(0, 24) : trimmed;
    final pet = await ensureHatched();
    final updated = pet.copyWith(name: safeName);
    final db = _db;
    if (db != null) {
      try {
        await db.renamePet(defaultPetId, safeName);
        await db.addPetEvent(PetEventRow(
          id: 'pet_event_${DateTime.now().microsecondsSinceEpoch}_rename',
          petId: defaultPetId,
          eventType: 'pet_renamed',
          sparksDelta: 0,
          timestamp: DateTime.now().millisecondsSinceEpoch,
          metaJson: jsonEncode({'name': safeName}),
        ));
      } catch (_) {}
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await _savePet(updated, prefs);
    } catch (_) {}
    return updated;
  }

  /// Drift stream for reactive UI (R28).
  static Stream<RecoveryPet?> watchPetStream() {
    final db = _db;
    if (db == null) return Stream.value(null);
    return db.watchPet(defaultPetId).map((row) => row == null ? null : petFromRow(row));
  }

  // ---- Reward hooks (pet checklist Â§3.1 / Â§8 integration map) ----

  /// Daily mood check-in â†’ Sparks + Mood update.
  static Future<RecoveryPet> logCheckIn({PetMoodX mood = PetMoodX.happy}) {
    return _applyReward(type: 'check_in', sparksDelta: sparksCheckIn, bondDelta: 1, mood: mood);
  }

  /// Journal entry save â†’ Sparks + Energy.
  static Future<RecoveryPet> logJournalEntry() {
    return _applyReward(type: 'journal', sparksDelta: sparksJournal, energyDelta: 5);
  }

  /// Gratitude entry â†’ Sparks.
  static Future<RecoveryPet> logGratitude() {
    return _applyReward(type: 'gratitude', sparksDelta: sparksGratitude, energyDelta: 3, mood: PetMoodX.happy);
  }

  /// Grounding / breath complete → Sparks + Energy.
  static Future<RecoveryPet> logGrounding() {
    return _applyReward(type: 'grounding', sparksDelta: sparksGround, energyDelta: 6);
  }

  /// Honest meeting attendance (paired with a reflection) → Sparks + Bond.
  static Future<RecoveryPet> logMeeting() {
    return _applyReward(type: 'meeting', sparksDelta: sparksMeeting, bondDelta: 2);
  }

  /// Wellness wheel check-in → Sparks + Energy.
  static Future<RecoveryPet> logWellness() {
    return _applyReward(type: 'wellness', sparksDelta: sparksWellness, energyDelta: 4);
  }

  /// Weekly goal fully completed → bigger Sparks + Bond.
  static Future<RecoveryPet> logGoalComplete() {
    return _applyReward(
        type: 'goal_complete', sparksDelta: sparksGoalComplete, bondDelta: 3);
  }

  /// 12-step worksheet completed → Sparks + Energy.
  static Future<RecoveryPet> logWorksheet(int stepNumber) {
    return _applyReward(
        type: 'worksheet_step$stepNumber', sparksDelta: sparksWorksheet, energyDelta: 4);
  }

  /// Tool worksheet (R2 registry) completed → Sparks + Energy.
  static Future<RecoveryPet> logToolWorksheet(String toolId) {
    return _applyReward(
        type: 'worksheet_$toolId', sparksDelta: sparksWorksheet, energyDelta: 4);
  }

  /// Sponsor confirmed a step → big Sparks + big Bond (safety is care).
  static Future<RecoveryPet> logSignOff(int stepNumber) {
    return _applyReward(
        type: 'signoff_step$stepNumber', sparksDelta: sparksSignOff, bondDelta: 5);
  }

  /// Battle victory → Sparks + Bond (R9 pet RPG) + constellation star.
  static Future<RecoveryPet> logBattleWin() async {
    final reward = 15 + Random.secure().nextInt(26); // 15–40
    final pet = await _applyReward(type: 'battle_win', sparksDelta: reward, bondDelta: 3);
    await ConstellationService.addBattleWinStar();
    return pet;
  }

  /// Battle defeat → small Bond gain (learned something, never punitive).
  static Future<RecoveryPet> logBattleLearned() {
    return _applyReward(type: 'battle_learned', bondDelta: 2);
  }

  /// Constellation star added (manual or milestone) → Sparks.
  static Future<RecoveryPet> logStar(String title) {
    return _applyReward(type: 'star', sparksDelta: sparksStar, mood: PetMoodX.happy);
  }

  /// Counter milestone chip earned → tiered Sparks (cap-exempt by design:
  /// milestones bypass the daily cap — they're the whole point).
  static Future<RecoveryPet> logMilestone(String chipLabel) {
    final reward = milestoneRewards[chipLabel] ?? 25;
    return _applyReward(
        type: 'milestone_$chipLabel', sparksDelta: reward, bondDelta: 5);
  }

  /// Sparks earned so far today across all actions (cap accounting).
  ///
  /// Single-ledger read (M4): the Drift `pet_events` sum since local
  /// midnight — the same source the coordinator's cap
  /// (`RewardLedgerRepository`) sums — so coordinator grants and direct
  /// `log*` grants share one daily allowance of [dailyEarnCap]. The
  /// retired SharedPreferences string `recovery_pet_earn_day_v1` only
  /// ever saw direct `log*` grants, so the two paths could each pay
  /// 150 Sparks in one day. Cap-exempt streams (milestones, meetings,
  /// walks) are excluded by `getPetEventsSparksSince`, matching
  /// [_applyReward]. Returns 0 when no database is bound (no ledger,
  /// no accounting — production always binds one in `main.dart`).
  /// Runs [migrateLegacyEarnDayLedger] first, so a same-day balance left
  /// in the retired prefs ledger by a pre-M4 build counts toward the cap
  /// instead of being silently dropped.
  static Future<int> earnedToday() async {
    await migrateLegacyEarnDayLedger();
    return _ledgerEarnedToday();
  }

  /// Drift-only cap read: today's capped-stream `pet_events` sum.
  static Future<int> _ledgerEarnedToday() async {
    final db = _db;
    if (db == null) return 0;
    final now = DateTime.now();
    final midnightMs =
        DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;
    return db.getPetEventsSparksSince(defaultPetId, midnightMs);
  }

  /// One-time migration of the retired prefs earn-day ledger (M4).
  ///
  /// Pre-M4 builds tracked the daily cap in SharedPreferences under
  /// [_keyEarnDayLegacy] (`'<day>:<total>'`). Every grant that raised
  /// that total also wrote a Drift `pet_events` row for the same Sparks
  /// (see the pre-M4 `_applyReward`: the prefs write and the
  /// `addPetEvent` with `totalSparks = grantedSparks + questBonus`
  /// bracketed the same grant), so in production — where `main.dart`
  /// always binds a database — the balance is already in Drift and
  /// this only removes the stale key. The carry-over below is the
  /// belt-and-braces for the one case where it is not: a grant made
  /// while no database was bound (no Drift row was written, so
  /// `_recordEvent` was a no-op). In that case the shortfall between
  /// the legacy total and today's Drift sum is written back as a
  /// single `legacy_earn_day_migration` pet event, so the Sparks are
  /// neither lost nor double-counted: the event is a capped-stream
  /// type, so it counts toward today's allowance exactly like the
  /// grants it stands for. A stale (non-today) value is dropped
  /// without a carry-over — yesterday's allowance is worthless.
  /// Idempotent: the key is removed, so a second call is a no-op.
  /// Best-effort: on any failure the key is left in place and the
  /// next cap read retries; the Drift ledger stays authoritative.
  static Future<void> migrateLegacyEarnDayLedger() async {
    // No database bound: there is nowhere to carry the balance into.
    // Check FIRST, before touching SharedPreferences — a
    // SharedPreferencesAsync read never completes in a harness that never
    // registered a prefs store (a widget test without setMockInitialValues), and a best-effort
    // migration must not block the caller on that. The key stays in
    // place for a retry once a database is bound (same as before; the
    // old code checked _db after the prefs read, which is exactly the
    // order that hung the daily-reflection save).
    if (_db == null) return;
    try {
      // Bounded read: a prefs store that cannot answer (unmocked
      // harness, unavailable store) must not stall a grant — the disk
      // read is milliseconds when the store works, so 500ms only ever
      // fires when it never would have returned. The key stays in place
      // and the next cap read retries.
      final prefs = SharedPreferencesAsync();
      final stored = await prefs
          .getString(_keyEarnDayLegacy)
          .timeout(const Duration(milliseconds: 500));
      if (stored == null) return;
      final dayKey = _todayKey();
      if (stored.startsWith(dayKey)) {
        final legacyTotal = int.tryParse(stored.split(':').last) ?? 0;
        final ledgerTotal = await _ledgerEarnedToday();
        final shortfall = legacyTotal - ledgerTotal;
        if (shortfall > 0) {
          await _recordEvent('legacy_earn_day_migration', shortfall);
        }
      }
      await prefs.remove(_keyEarnDayLegacy);
    } catch (_) {
      // Best-effort (see doc comment): leave the key for a retry.
    }
  }

  static String _todayKey() {
    final now = DateTime.now();
    return '${now.year}-${now.month}-${now.day}';
  }

  /// Verified walk → Sparks + Energy + Bond (capped daily).
  /// Requires step counter verification (min 500 steps in 30 min window).
  /// Falls back to manual if pedometer unavailable.
  /// ASK-4: manual fallback grants 7 (capped, not exempt) for accessibility
  /// (wheelchair/limited mobility) — still honors movement, but not full exempt.
  static const int sparksWalkManual = 7;

  static Future<RecoveryPet> logWalk(
      {bool requireVerification = true, bool isManualFallback = false}) async {
    final prefs = SharedPreferencesAsync();
    final dayKey = _todayKey();
    final stored = await prefs.getString(_keyWalkDay);
    final count = stored == null || !stored.startsWith(dayKey)
        ? 0
        : int.tryParse(stored.split(':').last) ?? 0;
    if (count >= maxWalksPerDay) {
      return ensureHatched();
    }

    if (isManualFallback) {
      // Graceful manual override — reduced, capped stream (accessibility).
      //
      // `manuallyVerifyWalk()` is called here as well as in the branch below,
      // because it sets `walk_verified_v1` — the flag the Steps viewer and the
      // companion UI read to show "walk logged". Omitting it left the manual
      // path granting Sparks while the UI still reported no walk, which reads
      // as a bug in the app rather than as an accessibility affordance.
      await StepCounterService.instance.manuallyVerifyWalk();
      await prefs.setString(_keyWalkDay, '$dayKey:${count + 1}');
      return _applyReward(
          type: 'walk_manual', sparksDelta: sparksWalkManual, energyDelta: 4, bondDelta: 1);
    }

    // Check step counter verification
    if (requireVerification) {
      final verified = await StepCounterService.instance.stopWalkTracking();
      if (!verified) {
        // Walk not verified - return pet without rewards
        return ensureHatched();
      }
    } else {
      // Manual override (testing, pedometer unavailable) — uses exempt 15
      // only when sensor truly unavailable; prefer isManualFallback for UX.
      await StepCounterService.instance.manuallyVerifyWalk();
    }

    await prefs.setString(_keyWalkDay, '$dayKey:${count + 1}');
    return _applyReward(type: 'walk', sparksDelta: sparksWalk, energyDelta: 4, bondDelta: 1);
  }

  /// Convenience for accessibility manual walk (7 Sparks, capped).
  ///
  /// This existed but had **no caller**: the dashboard's "Override" button on
  /// the unverified-walk snackbar called `logWalk(requireVerification: false)`,
  /// which pays the full walk-exempt [sparksWalk] AND consumes one of the two
  /// daily walk slots. So the accessibility path — the one a wheelchair or
  /// limited-mobility user is forced onto because the pedometer cannot see
  /// their movement — was the *most* generously rewarded walk in the app, and
  /// had to be repeated to farm. That is backwards, and it was reachable by
  /// anyone who simply failed the 500-step check and tapped Override.
  ///
  /// Also note it does NOT consume a walk slot in a way the sensor ledger
  /// disagrees with: the manual branch returns before the walk-count write, so
  /// the day counter is bumped once and the reward is capped by the normal
  /// daily allowance instead of being walk-exempt.
  static Future<RecoveryPet> logWalkManualFallback() =>
      logWalk(requireVerification: false, isManualFallback: true);

  /// Step-count milestone (1000, 2500, …). Its own stream: NOT cap-exempt (so
  /// it cannot be farmed past the daily allowance by a burst of milestones) and
  /// NOT walk-counted (so hitting a step goal does not consume one of the two
  /// walks per day). Calling [logWalk] here would have done both.
  static Future<RecoveryPet> logStepMilestone(int milestone) => _applyReward(
        type: 'step_milestone',
        sparksDelta: 5,
        energyDelta: 2,
        bondDelta: 1,
        meta: '{"milestone":$milestone}',
      );

  static Future<RecoveryPet> _applyReward({
    String type = 'reward',
    int sparksDelta = 0,
    int energyDelta = 0,
    int bondDelta = 0,
    PetMoodX? mood,
    String? meta,
  }) async {
    final pet = await ensureHatched();

    // Store-rule #1: global soft daily cap. Actions still count toward the
    // audit trail and energy/bond — only extra Sparks taper off.
    // CAP-EXEMPT streams (store-rules §1): milestones/seeds, meeting
    // attendance, and walks — a chip earned on a hard day, a room walked
    // into, and steps taken always pay in full and never consume the
    // daily allowance.
    //
    // The cap is read from the single Drift ledger (M4): `earnedToday()`
    // sums today's `pet_events`, so coordinator grants count here too.
    // The pet event written below IS the ledger record — it carries what
    // was ACTUALLY granted, not what was requested, so a partially
    // granted action cannot inflate the ledger past the cap.
    final earned = await earnedToday();
    var grantedSparks = sparksDelta;
    final capExempt = type.startsWith('milestone_') ||
        type == 'meeting' ||
        type == 'walk';
    if (grantedSparks > 0 && !capExempt) {
      if (earned >= dailyEarnCap) {
        grantedSparks = 0;
      } else {
        grantedSparks =
            grantedSparks.clamp(0, dailyEarnCap - earned);
      }
    }

    // Gentle quest: completing today's invited action grants a one-time
    // bonus (capped stream — quests are app actions, not exempt).
    // Exempt grants never consume the allowance, so they do not shrink
    // the bonus either.
    final questBonus = await _consumeQuestBonus(
      type,
      earnedSoFar: earned + (capExempt ? 0 : grantedSparks),
    );

    // copyWith — the raw constructor would reset anything added to RecoveryPet
    // later without a matching line here (this is how pathLevel/pathXp were
    // silently zeroed by two other call sites).
    final updated = pet.copyWith(
      energy: (pet.energy + energyDelta).clamp(0, 100),
      bond: (pet.bond + bondDelta).clamp(0, 100),
      mood: mood,
      sparks: pet.sparks + grantedSparks + questBonus,
      lastFedAt: DateTime.now().millisecondsSinceEpoch,
    );
    // R28 atomic: pet + event in one drift transaction (crash-safe)
    final totalSparks = grantedSparks + questBonus;
    final db = _db;
    if (db != null) {
      try {
        await db.transaction(() async {
          await db.upsertPet(rowFromPet(updated));
          await db.addPetEvent(
            PetEventRow(
              // Unique per event. The old id mixed a millisecond stamp with a
              // small modulo of the payload, so two same-type events with the
              // same Sparks value in the same millisecond collided on the
              // primary key and the audit row was silently dropped by the
              // catch below.
              id: 'pet_event_${DateTime.now().microsecondsSinceEpoch}_$type',
              petId: defaultPetId,
              eventType: type,
              sparksDelta: totalSparks,
              timestamp: DateTime.now().millisecondsSinceEpoch,
              metaJson: meta,
            ),
          );
        });
        // Dual-write prefs for transition
        try {
          final prefs = await SharedPreferences.getInstance();
          await _savePet(updated, prefs);
        } catch (_) {}
      } catch (_) {
        await save(updated);
        await _recordEvent(type, totalSparks);
      }
    } else {
      await save(updated);
      await _recordEvent(type, totalSparks);
    }
    if (type.startsWith('milestone_')) {
      await FeedbackService.milestone();
    } else if (type.startsWith('signoff_')) {
      await FeedbackService.milestone();
    } else if (type == 'star') {
      await FeedbackService.star();
    } else if (grantedSparks > 0) {
      await FeedbackService.reward();
    }
    return updated;
  }

  /// Best-effort audit trail in Drift; rewards never depend on it.
  static Future<void> _recordEvent(String eventType, int sparksDelta) async {
    final db = _db;
    if (db == null) return;
    try {
      await db.addPetEvent(
        PetEventRow(
          id: 'pet_event_${DateTime.now().millisecondsSinceEpoch}_${(sparksDelta * 31 + eventType.length) % 9973}',
          petId: defaultPetId,
          eventType: eventType,
          sparksDelta: sparksDelta,
          timestamp: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    } catch (_) {}
  }

  static OutfitUnlockStatus unlockStatus(RecoveryPet pet, String itemId) {
    if (pet.unlockedItems.contains(itemId)) {
      return OutfitUnlockStatus.alreadyOwned;
    }
    final item = PetCosmeticCatalog.byId(itemId);
    if (item == null) {
      return OutfitUnlockStatus.unknownItem;
    }
    if (!item.isAvailableAt(DateTime.now())) {
      return OutfitUnlockStatus.seasonLocked;
    }
    // Bond is stored 0..100; catalog gates are 0..1 fractions.
    if (pet.bond / 100.0 < item.requiredBond) {
      return OutfitUnlockStatus.bondTooLow;
    }
    if (!item.free && pet.sparks < item.cost) {
      return OutfitUnlockStatus.notEnoughSparks;
    }
    return OutfitUnlockStatus.available;
  }

  static PetCosmetic? cosmeticById(String itemId) =>
      PetCosmeticCatalog.byId(itemId);

  static Future<RecoveryPet> equipCosmetic(String itemId) async {
    final pet = await ensureHatched();
    final item = PetCosmeticCatalog.byId(itemId);
    final slots = Map<String, String>.from(pet.equippedSlots);
    if (item != null) {
      slots[item.category.name] = itemId;
    } else {
      slots['last_equipped'] = itemId;
    }
    // copyWith, NOT the raw constructor: RecoveryPet's constructor defaults
    // pathLevel/pathXp to 1/0, so rebuilding by hand silently reset Trials
    // progress every time a cosmetic was equipped.
    final updated = pet.copyWith(equippedSlots: slots);
    await save(updated);
    return updated;
  }

  static Future<({RecoveryPet pet, bool unlocked, OutfitUnlockStatus status})> tryUnlockCosmetic(String itemId, int cost) async {
    final pet = await ensureHatched();
    if (pet.unlockedItems.contains(itemId)) {
      return (pet: pet, unlocked: false, status: OutfitUnlockStatus.alreadyOwned);
    }
    if (pet.sparks < cost) {
      return (pet: pet, unlocked: false, status: OutfitUnlockStatus.notEnoughSparks);
    }
    final status = unlockStatus(pet, itemId);
    if (status == OutfitUnlockStatus.seasonLocked || status == OutfitUnlockStatus.unknownItem) {
      return (pet: pet, unlocked: false, status: status);
    }
    if (status == OutfitUnlockStatus.bondTooLow) {
      return (pet: pet, unlocked: false, status: status);
    }
    final newSparks = pet.sparks - cost;
    final item = PetCosmeticCatalog.byId(itemId);
    final updated = RecoveryPet(
      id: pet.id,
      name: pet.name,
      energy: pet.energy,
      bond: pet.bond,
      mood: pet.mood,
      sparks: newSparks,
      unlockedItems: [...pet.unlockedItems, itemId],
      equippedOutfit: pet.equippedOutfit,
      speciesId: pet.speciesId,
      equippedSlots: item != null ? {...pet.equippedSlots, item.category.name: itemId} : pet.equippedSlots,
      lastFedAt: pet.lastFedAt,
      createdAt: pet.createdAt,
      pathLevel: pet.pathLevel,
      pathXp: pet.pathXp,
    );
    await save(updated);
    return (pet: updated, unlocked: true, status: OutfitUnlockStatus.available);
  }

  static Future<({RecoveryPet pet, bool unlocked, OutfitUnlockStatus status})> tryUnlockCosmeticLegacy(String itemId) => tryUnlockCosmetic(itemId, PetCosmeticCatalog.byId(itemId)?.cost ?? 0);

  static List<String> subcategoriesOf(dynamic category) {
    if (category is CosmeticCategory) {
      return PetCosmeticCatalog.subcategoriesOf(category);
    }
    return [];
  }

  static List<PetCosmetic> listByCategory(dynamic category) {
    if (category is CosmeticCategory) {
      return PetCosmeticCatalog.byCategory(category);
    }
    return [];
  }

  // ---- Species (adoptable companion styles) ----

  /// Already adopted → alreadyOwned; otherwise gates on sparks + bond.
  static OutfitUnlockStatus speciesStatus(RecoveryPet pet, String speciesId) {
    if (pet.speciesId == speciesId) return OutfitUnlockStatus.alreadyOwned;
    final species = PetSpeciesCatalog.all
        .where((s) => s.id == speciesId)
        .firstOrNull;
    if (species == null) return OutfitUnlockStatus.unknownItem;
    if (pet.bond / 100.0 < species.unlockBond) {
      return OutfitUnlockStatus.bondTooLow;
    }
    if (pet.sparks < species.unlockSparks) {
      return OutfitUnlockStatus.notEnoughSparks;
    }
    return OutfitUnlockStatus.available;
  }

  /// Adopts a species: spends Sparks (if any), applies the body form and its
  /// signature aura. Adoption is a change of style, never a reset of progress.
  static Future<RecoveryPet> adoptSpecies(String speciesId) async {
    final pet = await ensureHatched();
    final status = speciesStatus(pet, speciesId);
    if (status != OutfitUnlockStatus.available &&
        status != OutfitUnlockStatus.alreadyOwned) {
      return pet;
    }
    final species = PetSpeciesCatalog.byId(speciesId);
    if (species == null) {
      // Fail-closed (P23/x-m8): unreachable while speciesStatus gates
      // unknown ids to unknownItem, but adoption must never dereference a
      // null species if that gate changes — keep the current form.
      return pet;
    }
    final cost = pet.speciesId == speciesId ? 0 : species.unlockSparks;
    // copyWith so pathLevel/pathXp survive — see equipCosmetic above.
    final updated = pet.copyWith(
      sparks: pet.sparks - cost,
      equippedSlots: {
        ...pet.equippedSlots,
        CosmeticCategory.body.name: species.bodyItemId,
        CosmeticCategory.aura.name: species.defaultAuraId,
      },
      speciesId: species.id,
      lastFedAt: DateTime.now().millisecondsSinceEpoch,
    );
    await save(updated);
    await _recordEvent('species_${species.id}', 0);
    return updated;
  }

  // Deliberately still the sync API (P26): this is the Drift fallback
  // mirror, and the sync and async APIs store under different physical keys
  // (legacy prefixes `flutter.`), so this write and the ensureHatched
  // mirror read must stay on the SAME API or the fallback splits in two.
  static Future<void> _savePet(RecoveryPet pet, SharedPreferences prefs) async {
    final Map<String, dynamic> data = {
      'id': pet.id,
      'name': pet.name,
      'energy': pet.energy,
      'bond': pet.bond,
      'mood': pet.mood.name,
      'sparks': pet.sparks,
      'unlockedItems': pet.unlockedItems,
      'equippedOutfit': pet.equippedOutfit,
      'equippedSlots': pet.equippedSlots,
      'speciesId': pet.speciesId,
      'lastFedAt': pet.lastFedAt,
      'createdAt': pet.createdAt,
      // R19: Trials gear score & path level
      'pathLevel': pet.pathLevel,
      'pathXp': pet.pathXp,
    };
    await prefs.setString(_keyPet, jsonEncode(data));
  }
}