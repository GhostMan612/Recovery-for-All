# Phase 4 Blueprint — Metroid Prime Visor Scan Codex & FF7 Clarity Surge + Linked Skills

**REA Sources:**
- `D:\rea\metroid prime` (`SCAN` visor targets + `STRG` Logbook lore + `Tweaks.Pak` tuning separation)
- `D:\rea\FinalFantasy7 [1.1.1]` (Limit Break pressure-to-breakthrough gauge + Linked Materia skill pairing)

**Difficulty:** Medium-High · **Estimated Files:** 4 created + 5 modified + 1 new test file · **Schema Change:** None (Drift v16 untouched)

---

## 1. Architectural Goal

Upgrade **Trials of the Path** from a simple button loop into a psychologically deep, non-punitive tactical encounter without breaking any existing enum order or test:

1. **Metroid Prime Visor Scan + Offline Recovery Codex (`assets/game/recovery_codex.json`, `RecoveryCodexScreen`):**
   - A new **Mindful Scan (`0` Focus)** action in Trials inspects the active hurdle (`Craving Wraith`, `Trigger Hound`, `Isolation Fog`, `Doubt Mirage`), unlocks its evidence-based neurobiology/CBT card in the persistent offline **Recovery Codex** (`SharedPreferences` `codex_scanned_v1`), grants `+15` Clarity Surge, and cuts the monster's incoming damage by **15%** (`"Understanding an urge lowers its grip"`).
2. **FF7 Clarity Surge Gauge (`claritySurge: 0..100`) & Clarity Breakthrough:**
   - Every time the user endures urge damage in Trials, **Clarity Surge** charges (`+10` when blocked by Shield, `(dmg * 4).clamp(12, 45)` when absorbed unshielded).
   - At `100%`, a glowing **Clarity Breakthrough (`0` Focus)** button unlocks — dealing `32 + bonusAttackDamage + linkedSynergyBonus` damage, healing `18 + bonusHealAmount` Resolve, raising a `Grounding Shield`, and resetting `claritySurge = 0`.
3. **FF7 Linked Skill Pair Synergies (`BattleCatalog.computeLinkedPairSynergies`):**
   - Equipping complementary coping skills together in `_activeLoadoutIds` grants automatic passive synergy bonuses (e.g., `groundingShield` + `playTapeForward` -> `'Anchored Foresight (+2 DMG)'`).

---

## 2. File Manifest

| Action | Path | Notes |
|---|---|---|
| Create | `assets/game/recovery_codex.json` | 12 neuroscience, trigger, and coping logbook entries |
| Create | `lib/features/game/domain/codex_models.dart` | Pure `CodexEntry` model |
| Create | `lib/features/game/application/recovery_codex_service.dart` | Loads JSON & stores scanned IDs in `codex_scanned_v1` |
| Replace | `lib/features/game/domain/battle_action.dart` | Append `mindfulScan` & `clarityBreakthrough` (preserve existing enum order!) |
| Replace | `lib/features/game/domain/battle_state.dart` | Add `claritySurge`, `monsterScanned`, `linkedSynergyBonus` + complete `copyWith` |
| Replace | `lib/features/game/domain/battle_rules.dart` | Pure deterministic logic for scan mitigation, surge charging & breakthrough |
| Replace | `lib/features/game/data/battle_catalog.dart` | Linked Skill Pair synergies & deck builder integration |
| Create | `lib/screens/recovery_codex_screen.dart` | Filterable offline Logbook (`320dp @ 2.0x` safe) |
| Edit | `lib/screens/pet_trials_screen.dart` | Render Clarity Surge bar, Scanned badge, Linked Synergies, Codex button |
| Create | `test/rea_phase4_codex_and_surge_test.dart` | Codex parse, scan 15% mitigation, surge 100% gate, linked pairs, widget tests |

---

## 3. Complete Implementation Specifications

### 3.1 `assets/game/recovery_codex.json`

```json
[
  {
    "id": "craving_wraith",
    "category": "Trial Hurdle",
    "linkedMonsterId": "craving_wraith",
    "title": "Craving Wraith (Acute Dopamine Spike)",
    "whatHappensInBrain": "External cues fire the ventral striatum milliseconds before conscious thought, creating an illusion of permanent urgency.",
    "tacticalCounter": "Most acute craving waves peak and recede within 15 to 20 minutes if not reinforced.",
    "compassionateReminder": "Feeling a strong urge means your conditioned memory fired — not that you lost progress."
  },
  {
    "id": "trigger_hound",
    "category": "Trial Hurdle",
    "linkedMonsterId": "trigger_hound",
    "title": "Trigger Hound (Environmental Autopilot)",
    "whatHappensInBrain": "Habit loops in the basal ganglia link specific streets, payday notifications, songs, or stress directly to old motor routines.",
    "tacticalCounter": "Break physical proximity first: change rooms, switch routes, or hold cold water for 30 seconds.",
    "compassionateReminder": "Stepping out of a high-cue space is tactical wisdom, never cowardice."
  },
  {
    "id": "isolation_fog",
    "category": "Trial Hurdle",
    "linkedMonsterId": "isolation_fog",
    "title": "Isolation Fog (Cortisol & Secrecy)",
    "whatHappensInBrain": "Social withdrawal removes co-regulation from the prefrontal cortex, making minor stressors loom catastrophic.",
    "tacticalCounter": "A 60-second factual check-in text or call restores perspective faster than silent rumination.",
    "compassionateReminder": "You do not have to deliver a speech to connect — 'Checking in today, feeling stretched' is enough."
  },
  {
    "id": "doubt_mirage",
    "category": "Trial Hurdle",
    "linkedMonsterId": "doubt_mirage",
    "title": "Doubt Mirage (Shame & All-or-Nothing Distortion)",
    "whatHappensInBrain": "When tiredness hits, the amygdala amplifies black-and-white judgments ('Either perfect forever or ruined completely').",
    "tacticalCounter": "Anchor to 'Progress, Not Perfection': look only at the next safe hour.",
    "compassionateReminder": "Every clear morning is earned independently of yesterday's weather."
  },
  {
    "id": "neuro_paws",
    "category": "Neurobiology",
    "linkedMonsterId": "",
    "title": "PAWS (Post-Acute Withdrawal Recalibration)",
    "whatHappensInBrain": "Brain fog, sleep fragmentation, and flat mood (anhedonia) occur while dopamine and GABA receptors gradually up-regulate over weeks.",
    "tacticalCounter": "Track sleep and meals cleanly rather than trusting hopeless thoughts on low-energy afternoons.",
    "compassionateReminder": "Temporary flatness is tissue repair in progress."
  },
  {
    "id": "neuro_euphoric_recall",
    "category": "Cognitive Trap",
    "linkedMonsterId": "",
    "title": "Euphoric Recall (Memory Cropping)",
    "whatHappensInBrain": "State-dependent memory highlights the first 15 minutes of relief while muting the next 12 hours of hangover, cost, and anxiety.",
    "tacticalCounter": "Run 'Play the Tape Forward' past midnight all the way to 8:00 AM tomorrow.",
    "compassionateReminder": "Remembering the whole movie restores honest choice."
  },
  {
    "id": "neuro_halt",
    "category": "Somatic Check",
    "linkedMonsterId": "",
    "title": "HALT Stacking (Hungry · Angry · Lonely · Tired)",
    "whatHappensInBrain": "Low blood glucose and sleep debt blunt prefrontal impulse braking by up to half while keeping craving reactivity high.",
    "tacticalCounter": "Fix physical hunger or exhaustion before debating any major emotional choice.",
    "compassionateReminder": "Sometimes what feels like a moral crisis is actually an empty stomach and 5 hours of sleep."
  },
  {
    "id": "neuro_extinction_burst",
    "category": "Neurobiology",
    "linkedMonsterId": "",
    "title": "Extinction Burst (Why Urges Flare Before Fading)",
    "whatHappensInBrain": "When an old reward circuit stops getting fed, the brain briefly turns up volume one last time to test if the old button still works.",
    "tacticalCounter": "Recognize sudden late spikes as proof your new boundary is working, not failing.",
    "compassionateReminder": "The loudest knock often happens right before the circuit powers down."
  },
  {
    "id": "skill_vagus_brake",
    "category": "Coping Science",
    "linkedMonsterId": "",
    "title": "Physiological Sigh & Longer Exhales",
    "whatHappensInBrain": "Extending exhale length triggers acetylcholine release on the vagus nerve, measurably slowing heart rate in 3 to 5 breaths.",
    "tacticalCounter": "Inhale through nose + small top-up sip of air, then exhale twice as long.",
    "compassionateReminder": "Your breath is portable medicine that works offline anywhere."
  },
  {
    "id": "skill_urge_surfing",
    "category": "Coping Science",
    "linkedMonsterId": "",
    "title": "Urge Surfing Wave Dynamics",
    "whatHappensInBrain": "Neurochemical craving signals decay exponentially when neither suppressed with panic nor obeyed with action.",
    "tacticalCounter": "Observe location, warmth, and tightness with neutral curiosity for 3 minutes.",
    "compassionateReminder": "Waves crest and collapse without needing you to dive into them."
  },
  {
    "id": "skill_implementation_intention",
    "category": "Behavioral Strategy",
    "linkedMonsterId": "",
    "title": "If-Then Pre-Commitments (GO-Codes)",
    "whatHappensInBrain": "Pre-rehearsed If-Then scripts bypass slow deliberation under adrenaline by handing control to a pre-mapped safe reflex.",
    "tacticalCounter": "Write one exact exit sentence before entering a risky room.",
    "compassionateReminder": "Preparedness frees you from improvising under stress."
  },
  {
    "id": "skill_coregulation",
    "category": "Fellowship & Care",
    "linkedMonsterId": "",
    "title": "Safe Co-Regulation & Mutual Aid",
    "whatHappensInBrain": "Trusted human voices dampen threat reactivity in the insula and restore executive balance.",
    "tacticalCounter": "Keep one sponsor, meeting room, or clinician reachable before late evening.",
    "compassionateReminder": "Reaching out lets someone else carry half the weight of a hard hour."
  }
]
```

### 3.2 `lib/features/game/domain/codex_models.dart`

```dart
// lib/features/game/domain/codex_models.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter/foundation.dart';

@immutable
class CodexEntry {
  final String id;
  final String category;
  final String linkedMonsterId;
  final String title;
  final String whatHappensInBrain;
  final String tacticalCounter;
  final String compassionateReminder;

  const CodexEntry({
    required this.id,
    required this.category,
    required this.linkedMonsterId,
    required this.title,
    required this.whatHappensInBrain,
    required this.tacticalCounter,
    required this.compassionateReminder,
  });

  factory CodexEntry.fromJson(Map<String, dynamic> json) {
    return CodexEntry(
      id: json['id'] as String,
      category: json['category'] as String,
      linkedMonsterId: (json['linkedMonsterId'] as String?) ?? '',
      title: json['title'] as String,
      whatHappensInBrain: json['whatHappensInBrain'] as String,
      tacticalCounter: json['tacticalCounter'] as String,
      compassionateReminder: json['compassionateReminder'] as String,
    );
  }
}
```

### 3.3 `lib/features/game/application/recovery_codex_service.dart`

```dart
// lib/features/game/application/recovery_codex_service.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/codex_models.dart';

class RecoveryCodexService {
  RecoveryCodexService._();

  static const String assetPath = 'assets/game/recovery_codex.json';
  static const String scannedIdsKey = 'codex_scanned_v1';

  static List<CodexEntry>? _cachedEntries;

  static Future<List<CodexEntry>> loadEntries({
    Future<String> Function(String path)? loader,
  }) async {
    if (loader == null && _cachedEntries != null) {
      return _cachedEntries!;
    }
    final raw = loader != null
        ? await loader(assetPath)
        : await rootBundle.loadString(assetPath);
    final decoded = jsonDecode(raw) as List<dynamic>;
    final entries = decoded
        .map((e) => CodexEntry.fromJson(e as Map<String, dynamic>))
        .toList();
    if (loader == null) {
      _cachedEntries = entries;
    }
    return entries;
  }

  static Future<Set<String>> getScannedIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return (prefs.getStringList(scannedIdsKey) ?? const <String>[]).toSet();
    } catch (_) {
      return <String>{};
    }
  }

  static Future<bool> markScanned(String entryId) async {
    if (entryId.trim().isEmpty) return false;
    try {
      final prefs = await SharedPreferences.getInstance();
      final current =
          (prefs.getStringList(scannedIdsKey) ?? const <String>[]).toSet();
      final added = current.add(entryId);
      if (added) {
        await prefs.setStringList(scannedIdsKey, current.toList()..sort());
      }
      return added;
    } catch (_) {
      return false;
    }
  }
}
```

### 3.4 `lib/features/game/domain/battle_action.dart`

```dart
// lib/features/game/domain/battle_action.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

/// Action type identifiers for tactical trials and coping battles.
/// Preserves existing enum order; appends Phase 4 actions at the end.
enum BattleActionType {
  takeBreath,
  groundingShield,
  meetingRally,
  gratitudeHeal,
  stepStrike,
  playTapeForward,
  haltReset,
  valuesCompass,
  sponsorShield,
  peacefulRetreat,
  quietReflect,
  mindfulScan,
  clarityBreakthrough,
}

/// An immutable action dispatched during a trial or coping encounter.
class BattleAction {
  final BattleActionType type;
  final String name;
  final String description;
  final int focusCost;
  final int minDamage;
  final int maxDamage;
  final bool heals;
  final bool shields;
  final bool isEscape;
  final bool isReflection;
  final int unlockLevel;

  const BattleAction({
    required this.type,
    required this.name,
    required this.description,
    required this.focusCost,
    this.minDamage = 0,
    this.maxDamage = 0,
    this.heals = false,
    this.shields = false,
    this.isEscape = false,
    this.isReflection = false,
    this.unlockLevel = 1,
  });

  static const BattleAction takeBreath = BattleAction(
    type: BattleActionType.takeBreath,
    name: 'Take a Breath',
    description: 'Restore +2 Focus. Free, always available to recenter.',
    focusCost: 0,
  );

  static const BattleAction mindfulScan = BattleAction(
    type: BattleActionType.mindfulScan,
    name: 'Mindful Scan',
    description:
        'Decode this hurdle (-15% incoming pressure, +15% Clarity, unlocks Codex).',
    focusCost: 0,
  );

  static const BattleAction clarityBreakthrough = BattleAction(
    type: BattleActionType.clarityBreakthrough,
    name: 'Clarity Breakthrough',
    description:
        'Unleash 100% Clarity Surge: heavy breakthrough +18 Resolve + Shield.',
    focusCost: 0,
    minDamage: 32,
    maxDamage: 32,
    heals: true,
    shields: true,
  );

  static const BattleAction groundingShield = BattleAction(
    type: BattleActionType.groundingShield,
    name: 'Grounding Shield',
    description: 'Raise inner grounding to absorb most of the incoming impact.',
    focusCost: 1,
    shields: true,
  );

  static const BattleAction meetingRally = BattleAction(
    type: BattleActionType.meetingRally,
    name: 'Meeting Rally',
    description: 'Draw strength from fellowship to dissipate the hurdle.',
    focusCost: 2,
    minDamage: 12,
    maxDamage: 20,
  );

  static const BattleAction gratitudeHeal = BattleAction(
    type: BattleActionType.gratitudeHeal,
    name: 'Gratitude Heal',
    description: 'Restore 15 Resolve through intentional gratitude.',
    focusCost: 2,
    heals: true,
  );

  static const BattleAction stepStrike = BattleAction(
    type: BattleActionType.stepStrike,
    name: 'Step Strike',
    description: 'Focus practiced recovery principles into decisive action.',
    focusCost: 3,
    minDamage: 25,
    maxDamage: 40,
  );

  static const BattleAction playTapeForward = BattleAction(
    type: BattleActionType.playTapeForward,
    name: 'Play Tape Forward',
    description: 'See tomorrow clearly: steady damage + sharp self-awareness.',
    focusCost: 2,
    minDamage: 18,
    maxDamage: 26,
    unlockLevel: 3,
  );

  static const BattleAction haltReset = BattleAction(
    type: BattleActionType.haltReset,
    name: 'HALT Reset',
    description: 'Address Hungry/Angry/Lonely/Tired: heal +12 Resolve & Shield.',
    focusCost: 2,
    heals: true,
    shields: true,
    unlockLevel: 5,
  );

  static const BattleAction valuesCompass = BattleAction(
    type: BattleActionType.valuesCompass,
    name: 'Values Compass',
    description: 'Channel your core values into a high-impact breakthrough.',
    focusCost: 3,
    minDamage: 30,
    maxDamage: 46,
    unlockLevel: 7,
  );

  static const BattleAction sponsorShield = BattleAction(
    type: BattleActionType.sponsorShield,
    name: 'Sponsor Call',
    description: 'Borrow fellowship strength: heavy damage + Shield.',
    focusCost: 2,
    minDamage: 16,
    maxDamage: 24,
    shields: true,
    unlockLevel: 8,
  );

  static const BattleAction peacefulRetreat = BattleAction(
    type: BattleActionType.peacefulRetreat,
    name: 'Peaceful Retreat',
    description: 'Step back safely to preserve energy. No shame in resting.',
    focusCost: 0,
    isEscape: true,
  );

  static const BattleAction quietReflect = BattleAction(
    type: BattleActionType.quietReflect,
    name: 'Quiet Reflection',
    description: 'Mindfully process feelings without tactical confrontation.',
    focusCost: 0,
    isReflection: true,
  );

  static const List<BattleAction> customizablePool = [
    groundingShield,
    meetingRally,
    gratitudeHeal,
    stepStrike,
    playTapeForward,
    haltReset,
    valuesCompass,
    sponsorShield,
  ];

  static const List<String> defaultLoadoutIds = [
    'groundingShield',
    'meetingRally',
    'gratitudeHeal',
    'stepStrike',
  ];

  static const List<BattleAction> standardDeck = [
    takeBreath,
    mindfulScan,
    groundingShield,
    meetingRally,
    gratitudeHeal,
    stepStrike,
    peacefulRetreat,
  ];
}
```

### 3.5 `lib/features/game/domain/battle_state.dart`

```dart
// lib/features/game/domain/battle_state.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter/foundation.dart';
import '../../../../widgets/trial_monster_painter.dart';

/// Phase of the tactical trial encounter.
enum BattlePhase {
  playerTurn,
  enemyTurn,
  victory,
  learnedDefeat,
  escaped,
  quietComplete,
}

/// User-selectable difficulty bands for compassionate pacing.
enum BattleDifficulty {
  guided,
  standard,
  challenge,
}

/// An immutable monster / hurdle representation.
@immutable
class BattleMonster {
  final String id;
  final String name;
  final TrialMonsterKind kind;
  final int maxHp;
  final int currentHp;
  final int minDamage;
  final int maxDamage;
  final bool heals;

  const BattleMonster({
    required this.id,
    required this.name,
    required this.kind,
    required this.maxHp,
    required this.currentHp,
    required this.minDamage,
    required this.maxDamage,
    this.heals = false,
  });

  BattleMonster copyWith({
    String? id,
    String? name,
    TrialMonsterKind? kind,
    int? maxHp,
    int? currentHp,
    int? minDamage,
    int? maxDamage,
    bool? heals,
  }) {
    return BattleMonster(
      id: id ?? this.id,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      maxHp: maxHp ?? this.maxHp,
      currentHp: currentHp ?? this.currentHp,
      minDamage: minDamage ?? this.minDamage,
      maxDamage: maxDamage ?? this.maxDamage,
      heals: heals ?? this.heals,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'kind': kind.name,
        'maxHp': maxHp,
        'currentHp': currentHp,
        'minDamage': minDamage,
        'maxDamage': maxDamage,
        'heals': heals,
      };

  factory BattleMonster.fromJson(Map<String, dynamic> json) {
    return BattleMonster(
      id: json['id'] as String,
      name: json['name'] as String,
      kind: TrialMonsterKind.values.firstWhere(
        (k) => k.name == json['kind'],
        orElse: () => TrialMonsterKind.wraith,
      ),
      maxHp: (json['maxHp'] as num).toInt(),
      currentHp: (json['currentHp'] as num).toInt(),
      minDamage: (json['minDamage'] as num).toInt(),
      maxDamage: (json['maxDamage'] as num).toInt(),
      heals: json['heals'] as bool? ?? false,
    );
  }
}

/// Immutable state of a tactical battle or quiet reflection session.
@immutable
class BattleState {
  final String sessionId;
  final int seed;
  final int turnNumber;
  final BattlePhase phase;
  final BattleDifficulty difficulty;
  final bool isQuietMode;
  final int resolve;
  final int maxResolve;
  final int bonusAttackDamage;
  final int bonusHealAmount;
  final int focus;
  final int maxFocus;
  final bool shieldActive;
  final int claritySurge;
  final bool monsterScanned;
  final int linkedSynergyBonus;
  final BattleMonster monster;
  final List<String> battleLog;
  final String? lastOutcomeMessage;

  const BattleState({
    required this.sessionId,
    required this.seed,
    required this.turnNumber,
    required this.phase,
    required this.difficulty,
    this.isQuietMode = false,
    required this.resolve,
    required this.maxResolve,
    this.bonusAttackDamage = 0,
    this.bonusHealAmount = 0,
    required this.focus,
    this.maxFocus = 5,
    required this.shieldActive,
    this.claritySurge = 0,
    this.monsterScanned = false,
    this.linkedSynergyBonus = 0,
    required this.monster,
    required this.battleLog,
    this.lastOutcomeMessage,
  });

  bool get isTerminal =>
      phase == BattlePhase.victory ||
      phase == BattlePhase.learnedDefeat ||
      phase == BattlePhase.escaped ||
      phase == BattlePhase.quietComplete;

  bool get isClarityReady => claritySurge >= 100;

  BattleState copyWith({
    String? sessionId,
    int? seed,
    int? turnNumber,
    BattlePhase? phase,
    BattleDifficulty? difficulty,
    bool? isQuietMode,
    int? resolve,
    int? maxResolve,
    int? bonusAttackDamage,
    int? bonusHealAmount,
    int? focus,
    int? maxFocus,
    bool? shieldActive,
    int? claritySurge,
    bool? monsterScanned,
    int? linkedSynergyBonus,
    BattleMonster? monster,
    List<String>? battleLog,
    String? lastOutcomeMessage,
  }) {
    return BattleState(
      sessionId: sessionId ?? this.sessionId,
      seed: seed ?? this.seed,
      turnNumber: turnNumber ?? this.turnNumber,
      phase: phase ?? this.phase,
      difficulty: difficulty ?? this.difficulty,
      isQuietMode: isQuietMode ?? this.isQuietMode,
      resolve: resolve ?? this.resolve,
      maxResolve: maxResolve ?? this.maxResolve,
      bonusAttackDamage: bonusAttackDamage ?? this.bonusAttackDamage,
      bonusHealAmount: bonusHealAmount ?? this.bonusHealAmount,
      focus: focus ?? this.focus,
      maxFocus: maxFocus ?? this.maxFocus,
      shieldActive: shieldActive ?? this.shieldActive,
      claritySurge: claritySurge ?? this.claritySurge,
      monsterScanned: monsterScanned ?? this.monsterScanned,
      linkedSynergyBonus: linkedSynergyBonus ?? this.linkedSynergyBonus,
      monster: monster ?? this.monster,
      battleLog: battleLog ?? this.battleLog,
      lastOutcomeMessage: lastOutcomeMessage ?? this.lastOutcomeMessage,
    );
  }

  Map<String, dynamic> toJson() => {
        'sessionId': sessionId,
        'seed': seed,
        'turnNumber': turnNumber,
        'phase': phase.name,
        'difficulty': difficulty.name,
        'isQuietMode': isQuietMode,
        'resolve': resolve,
        'maxResolve': maxResolve,
        'bonusAttackDamage': bonusAttackDamage,
        'bonusHealAmount': bonusHealAmount,
        'focus': focus,
        'maxFocus': maxFocus,
        'shieldActive': shieldActive,
        'claritySurge': claritySurge,
        'monsterScanned': monsterScanned,
        'linkedSynergyBonus': linkedSynergyBonus,
        'monster': monster.toJson(),
        'battleLog': battleLog,
        'lastOutcomeMessage': lastOutcomeMessage,
      };

  factory BattleState.fromJson(Map<String, dynamic> json) {
    return BattleState(
      sessionId: json['sessionId'] as String,
      seed: (json['seed'] as num).toInt(),
      turnNumber: (json['turnNumber'] as num).toInt(),
      phase: BattlePhase.values.firstWhere(
        (p) => p.name == json['phase'],
        orElse: () => BattlePhase.playerTurn,
      ),
      difficulty: BattleDifficulty.values.firstWhere(
        (d) => d.name == json['difficulty'],
        orElse: () => BattleDifficulty.standard,
      ),
      isQuietMode: json['isQuietMode'] as bool? ?? false,
      resolve: (json['resolve'] as num).toInt(),
      maxResolve: (json['maxResolve'] as num).toInt(),
      bonusAttackDamage: (json['bonusAttackDamage'] as num?)?.toInt() ?? 0,
      bonusHealAmount: (json['bonusHealAmount'] as num?)?.toInt() ?? 0,
      focus: (json['focus'] as num).toInt(),
      maxFocus: (json['maxFocus'] as num?)?.toInt() ?? 5,
      shieldActive: json['shieldActive'] as bool? ?? false,
      claritySurge: ((json['claritySurge'] as num?)?.toInt() ?? 0).clamp(0, 100),
      monsterScanned: json['monsterScanned'] as bool? ?? false,
      linkedSynergyBonus: (json['linkedSynergyBonus'] as num?)?.toInt() ?? 0,
      monster: BattleMonster.fromJson(json['monster'] as Map<String, dynamic>),
      battleLog: (json['battleLog'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      lastOutcomeMessage: json['lastOutcomeMessage'] as String?,
    );
  }
}
```

### 3.6 `lib/features/game/domain/battle_rules.dart`

```dart
// lib/features/game/domain/battle_rules.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:math' as math;

import 'battle_action.dart';
import 'battle_state.dart';

/// Pure reducer and deterministic rules for trials and coping battles.
class BattleRules {
  /// Evaluates one player turn and subsequent enemy reaction deterministically.
  ///
  /// Zero BuildContext, storage, or wall-clock dependencies.
  static BattleState reduce(
    BattleState state,
    BattleAction action,
    math.Random rng,
  ) {
    if (state.isTerminal || state.phase != BattlePhase.playerTurn) {
      return state;
    }

    if (state.focus < action.focusCost) {
      return state;
    }

    if (action.type == BattleActionType.clarityBreakthrough &&
        state.claritySurge < 100) {
      return state;
    }

    final newLog = List<String>.from(state.battleLog);
    void log(String msg) {
      newLog.insert(0, msg);
      if (newLog.length > 25) newLog.removeLast();
    }

    var focus = math.max(0, state.focus - action.focusCost);
    var resolve = state.resolve;
    var shieldActive = state.shieldActive;
    var claritySurge = state.claritySurge;
    var monsterScanned = state.monsterScanned;
    var monster = state.monster;

    if (action.isEscape) {
      log('You mindfully step back from the encounter.');
      return state.copyWith(
        phase: BattlePhase.escaped,
        focus: focus,
        battleLog: newLog,
        lastOutcomeMessage: 'Stepped back safely to rest and regroup.',
      );
    }

    if (action.isReflection || state.isQuietMode) {
      const dmg = 25;
      final newHp = math.max(0, monster.currentHp - dmg);
      monster = monster.copyWith(currentHp: newHp);
      log('You reflect mindfully on the feeling without judgment.');
      if (newHp <= 0) {
        log('Inner peace restored through gentle reflection.');
        return state.copyWith(
          phase: BattlePhase.quietComplete,
          monster: monster,
          focus: focus,
          battleLog: newLog,
          lastOutcomeMessage: 'Completed mindful reflection with steady peace.',
        );
      }
      focus = math.min(state.maxFocus, focus + 1);
      return state.copyWith(
        turnNumber: state.turnNumber + 1,
        monster: monster,
        focus: focus,
        battleLog: newLog,
      );
    }

    final attackBonus = state.bonusAttackDamage + state.linkedSynergyBonus;
    final healAmount = 15 + state.bonusHealAmount;

    if (action.type == BattleActionType.takeBreath) {
      focus = math.min(state.maxFocus, focus + 2);
      log('You breathe and center — Focus restored (+2).');
    } else if (action.type == BattleActionType.mindfulScan) {
      monsterScanned = true;
      claritySurge = math.min(100, claritySurge + 15);
      log(
        'Visor Scan complete on ${monster.name}! Pressure softened by 15% '
        'and Codex entry unlocked (+15% Clarity).',
      );
    } else if (action.type == BattleActionType.clarityBreakthrough) {
      claritySurge = 0;
      shieldActive = true;
      final breakHeal = 18 + state.bonusHealAmount;
      resolve = math.min(state.maxResolve, resolve + breakHeal);
      final dmg = 32 + attackBonus;
      final newHp = math.max(0, monster.currentHp - dmg);
      monster = monster.copyWith(currentHp: newHp);
      log(
        'Clarity Breakthrough! Dealt $dmg DMG, restored +$breakHeal Resolve, '
        'and raised Grounding Shield!',
      );
      if (newHp <= 0) {
        log('The ${monster.name} fades. Clarity won the moment.');
        return state.copyWith(
          phase: BattlePhase.victory,
          monster: monster,
          focus: focus,
          shieldActive: shieldActive,
          resolve: resolve,
          claritySurge: claritySurge,
          monsterScanned: monsterScanned,
          battleLog: newLog,
          lastOutcomeMessage: 'Broke through the wave with full clarity.',
        );
      }
    } else if (action.type == BattleActionType.haltReset) {
      final haltHeal = 12 + state.bonusHealAmount;
      resolve = math.min(state.maxResolve, resolve + haltHeal);
      shieldActive = true;
      log('HALT Reset restored +$haltHeal Resolve and raised a Grounding Shield.');
    } else if (action.type == BattleActionType.sponsorShield) {
      final spread = action.maxDamage - action.minDamage;
      final base = spread > 0
          ? action.minDamage + rng.nextInt(spread + 1)
          : action.minDamage;
      final dmg = base + attackBonus;
      final newHp = math.max(0, monster.currentHp - dmg);
      monster = monster.copyWith(currentHp: newHp);
      shieldActive = true;
      log('${action.name} deals $dmg damage and raises a Grounding Shield!');
      if (newHp <= 0) {
        log('The ${monster.name} fades. You stood your ground.');
        return state.copyWith(
          phase: BattlePhase.victory,
          monster: monster,
          focus: focus,
          shieldActive: shieldActive,
          resolve: resolve,
          claritySurge: claritySurge,
          monsterScanned: monsterScanned,
          battleLog: newLog,
          lastOutcomeMessage: 'Stood your ground and cleared the hurdle.',
        );
      }
    } else if (action.heals) {
      resolve = math.min(state.maxResolve, resolve + healAmount);
      log('$healAmount Resolve restored by ${action.name}.');
    } else if (action.shields) {
      shieldActive = true;
      log('Grounding Shield raised.');
    } else {
      final spread = action.maxDamage - action.minDamage;
      final base = spread > 0
          ? action.minDamage + rng.nextInt(spread + 1)
          : action.minDamage;
      final dmg = base + attackBonus;
      final newHp = math.max(0, monster.currentHp - dmg);
      monster = monster.copyWith(currentHp: newHp);
      log('${action.name} deals $dmg damage!');

      if (newHp <= 0) {
        log('The ${monster.name} fades. You stood your ground.');
        return state.copyWith(
          phase: BattlePhase.victory,
          monster: monster,
          focus: focus,
          shieldActive: shieldActive,
          resolve: resolve,
          claritySurge: claritySurge,
          monsterScanned: monsterScanned,
          battleLog: newLog,
          lastOutcomeMessage: 'Stood your ground and cleared the hurdle.',
        );
      }
    }

    // 5. Enemy Turn (Deterministic via injected RNG + Scan Mitigation + Clarity Surge)
    if (monster.heals && rng.nextBool()) {
      final heal = 5 + rng.nextInt(4);
      final newHp = math.min(monster.maxHp, monster.currentHp + heal);
      monster = monster.copyWith(currentHp: newHp);
      log('${monster.name} absorbs $heal HP.');
    } else {
      final spread = monster.maxDamage - monster.minDamage;
      var dmg = spread > 0
          ? monster.minDamage + rng.nextInt(spread + 1)
          : monster.minDamage;

      if (monsterScanned) {
        dmg = (dmg * 0.85).round().clamp(1, 999);
      }

      if (shieldActive) {
        dmg = (dmg * 0.3).round();
        shieldActive = false;
        claritySurge = math.min(100, claritySurge + 10);
        log('Grounding Shield absorbed most of the hit! ($dmg taken)');
      } else {
        final gain = (dmg * 4).clamp(12, 45);
        claritySurge = math.min(100, claritySurge + gain);
        log('${monster.name} deals $dmg damage.');
      }
      resolve = math.max(0, resolve - dmg);
    }

    if (resolve <= 0) {
      log('The ${monster.name} retreats. Your companion learned something.');
      return state.copyWith(
        phase: BattlePhase.learnedDefeat,
        resolve: 0,
        monster: monster,
        focus: focus,
        shieldActive: shieldActive,
        claritySurge: claritySurge,
        monsterScanned: monsterScanned,
        battleLog: newLog,
        lastOutcomeMessage: 'Your companion learned something valuable.',
      );
    }

    focus = math.min(state.maxFocus, focus + 1);

    return state.copyWith(
      turnNumber: state.turnNumber + 1,
      phase: BattlePhase.playerTurn,
      resolve: resolve,
      focus: focus,
      shieldActive: shieldActive,
      claritySurge: claritySurge,
      monsterScanned: monsterScanned,
      monster: monster,
      battleLog: newLog,
    );
  }
}
```

### 3.7 `lib/features/game/data/battle_catalog.dart`

```dart
// lib/features/game/data/battle_catalog.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import '../../../../widgets/trial_monster_painter.dart';
import '../domain/battle_action.dart';
import '../domain/battle_state.dart';

class LinkedSkillSynergy {
  final String label;
  final int bonusDamage;

  const LinkedSkillSynergy({
    required this.label,
    required this.bonusDamage,
  });
}

/// Catalog of monsters, coping hurdles, linked skill pairs, and balancing params.
class BattleCatalog {
  static const BattleMonster cravingWraith = BattleMonster(
    id: 'craving_wraith',
    name: 'Craving Wraith',
    kind: TrialMonsterKind.wraith,
    maxHp: 40,
    currentHp: 40,
    minDamage: 4,
    maxDamage: 9,
  );

  static const BattleMonster triggerHound = BattleMonster(
    id: 'trigger_hound',
    name: 'Trigger Hound',
    kind: TrialMonsterKind.hound,
    maxHp: 30,
    currentHp: 30,
    minDamage: 6,
    maxDamage: 11,
  );

  static const BattleMonster isolationFog = BattleMonster(
    id: 'isolation_fog',
    name: 'Isolation Fog',
    kind: TrialMonsterKind.fog,
    maxHp: 55,
    currentHp: 55,
    minDamage: 3,
    maxDamage: 8,
    heals: true,
  );

  static const BattleMonster doubtMirage = BattleMonster(
    id: 'doubt_mirage',
    name: 'Doubt Mirage',
    kind: TrialMonsterKind.reaper,
    maxHp: 80,
    currentHp: 80,
    minDamage: 7,
    maxDamage: 13,
  );

  static const List<BattleMonster> standardPool = [
    cravingWraith,
    triggerHound,
    isolationFog,
  ];

  /// FF7 Materia-inspired linked skill pair synergies from active loadout IDs.
  static List<LinkedSkillSynergy> computeLinkedPairSynergies(
    List<String> loadoutIds,
  ) {
    final equipped = loadoutIds.toSet();
    final pairs = <LinkedSkillSynergy>[];
    if (equipped.contains('groundingShield') &&
        (equipped.contains('playTapeForward') ||
            equipped.contains('stepStrike'))) {
      pairs.add(const LinkedSkillSynergy(
        label: 'Anchored Foresight (+2 DMG)',
        bonusDamage: 2,
      ));
    }
    if (equipped.contains('gratitudeHeal') &&
        equipped.contains('meetingRally')) {
      pairs.add(const LinkedSkillSynergy(
        label: 'Fellowship Warmth (+2 DMG)',
        bonusDamage: 2,
      ));
    }
    if (equipped.contains('haltReset') && equipped.contains('sponsorShield')) {
      pairs.add(const LinkedSkillSynergy(
        label: 'Supported Reset (+3 DMG)',
        bonusDamage: 3,
      ));
    }
    return pairs;
  }

  static int totalSynergyDamageBonus(List<String> loadoutIds) {
    var total = 0;
    for (final s in computeLinkedPairSynergies(loadoutIds)) {
      total += s.bonusDamage;
    }
    return total;
  }

  static BattleMonster configureMonster(
    BattleMonster base,
    BattleDifficulty difficulty,
  ) {
    switch (difficulty) {
      case BattleDifficulty.guided:
        final maxHp = (base.maxHp * 0.8).round();
        final minDmg = (base.minDamage * 0.75).round().clamp(1, 99);
        final maxDmg = (base.maxDamage * 0.75).round().clamp(minDmg, 99);
        return base.copyWith(
          maxHp: maxHp,
          currentHp: maxHp,
          minDamage: minDmg,
          maxDamage: maxDmg,
        );
      case BattleDifficulty.standard:
        return base.copyWith(currentHp: base.maxHp);
      case BattleDifficulty.challenge:
        final maxHp = (base.maxHp * 1.25).round();
        final minDmg = (base.minDamage * 1.15).round();
        final maxDmg = (base.maxDamage * 1.15).round();
        return base.copyWith(
          maxHp: maxHp,
          currentHp: maxHp,
          minDamage: minDmg,
          maxDamage: maxDmg,
        );
    }
  }

  static int initialFocus(BattleDifficulty difficulty) {
    switch (difficulty) {
      case BattleDifficulty.guided:
        return 3;
      case BattleDifficulty.standard:
      case BattleDifficulty.challenge:
        return 2;
    }
  }

  static List<BattleAction> actionsForSession({required bool isQuietMode}) {
    if (isQuietMode) {
      return const [
        BattleAction.quietReflect,
        BattleAction.takeBreath,
        BattleAction.peacefulRetreat,
      ];
    }
    return BattleAction.standardDeck;
  }

  static List<BattleAction> resolveCombatDeck({
    required bool isQuietMode,
    required int petLevel,
    required int abilitySlots,
    List<String> preferredIds = const [],
    bool includeScan = false,
    bool clarityReady = false,
  }) {
    if (isQuietMode) {
      return actionsForSession(isQuietMode: true);
    }
    final unlocked = BattleAction.customizablePool
        .where((a) => petLevel >= a.unlockLevel)
        .toList();
    final byName = {for (final a in unlocked) a.type.name: a};
    final chosen = <BattleAction>[];
    for (final id in preferredIds) {
      final act = byName[id];
      if (act != null && !chosen.any((c) => c.type == act.type)) {
        chosen.add(act);
      }
      if (chosen.length >= abilitySlots) break;
    }
    for (final fallbackId in BattleAction.defaultLoadoutIds) {
      if (chosen.length >= abilitySlots) break;
      final act = byName[fallbackId];
      if (act != null && !chosen.any((c) => c.type == act.type)) {
        chosen.add(act);
      }
    }
    for (final act in unlocked) {
      if (chosen.length >= abilitySlots) break;
      if (!chosen.any((c) => c.type == act.type)) {
        chosen.add(act);
      }
    }
    return [
      if (clarityReady) BattleAction.clarityBreakthrough,
      BattleAction.takeBreath,
      if (includeScan) BattleAction.mindfulScan,
      ...chosen,
      BattleAction.peacefulRetreat,
    ];
  }
}
```

### 3.8 `lib/screens/recovery_codex_screen.dart`

```dart
// lib/screens/recovery_codex_screen.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter/material.dart';

import '../features/game/application/recovery_codex_service.dart';
import '../features/game/domain/codex_models.dart';
import '../services/feedback_service.dart';
import '../widgets/app_primitives.dart';

/// Offline Recovery Logbook & Neurobiology Codex unlocked by Mindful Scan
/// in Trials or study taps here. Zero network calls.
class RecoveryCodexScreen extends StatefulWidget {
  final List<CodexEntry>? initialEntries;
  final Set<String>? initialScannedIds;

  const RecoveryCodexScreen({
    super.key,
    this.initialEntries,
    this.initialScannedIds,
  });

  @override
  State<RecoveryCodexScreen> createState() => _RecoveryCodexScreenState();
}

class _RecoveryCodexScreenState extends State<RecoveryCodexScreen> {
  List<CodexEntry> _entries = const [];
  Set<String> _scannedIds = <String>{};
  bool _loading = true;
  String? _selectedCategory;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.initialEntries != null) {
      setState(() {
        _entries = widget.initialEntries!;
        _scannedIds = Set<String>.from(widget.initialScannedIds ?? const {});
        _loading = false;
      });
      return;
    }
    try {
      final entries = await RecoveryCodexService.loadEntries();
      final scanned = await RecoveryCodexService.getScannedIds();
      if (!mounted) return;
      setState(() {
        _entries = entries;
        _scannedIds = scanned;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _markStudied(CodexEntry entry) async {
    final added = await RecoveryCodexService.markScanned(entry.id);
    if (!mounted) return;
    if (added) {
      await FeedbackService.codexScan();
      if (!mounted) return;
      setState(() {
        _scannedIds = {..._scannedIds, entry.id};
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final categories = _entries.map((e) => e.category).toSet().toList()..sort();
    final filtered = _selectedCategory == null
        ? _entries
        : _entries.where((e) => e.category == _selectedCategory).toList();

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        backgroundColor: scheme.surfaceContainer,
        iconTheme: IconThemeData(color: scheme.onSurface),
        title: Text(
          'Recovery Codex (${_scannedIds.length}/${_entries.length})',
          style: TextStyle(color: scheme.onSurface),
        ),
      ),
      body: _loading
          ? const AppScreenLoader(
              message: 'Opening offline logbook…',
              skeletonCount: 3,
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              children: [
                if (categories.isNotEmpty)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('All'),
                        selected: _selectedCategory == null,
                        onSelected: (_) =>
                            setState(() => _selectedCategory = null),
                      ),
                      for (final cat in categories)
                        ChoiceChip(
                          label: Text(cat),
                          selected: _selectedCategory == cat,
                          onSelected: (_) =>
                              setState(() => _selectedCategory = cat),
                        ),
                    ],
                  ),
                const SizedBox(height: 12),
                for (final entry in filtered)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _CodexEntryCard(
                      entry: entry,
                      unlocked: _scannedIds.contains(entry.id),
                      onStudy: () => _markStudied(entry),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _CodexEntryCard extends StatelessWidget {
  final CodexEntry entry;
  final bool unlocked;
  final VoidCallback onStudy;

  const _CodexEntryCard({
    required this.entry,
    required this.unlocked,
    required this.onStudy,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                unlocked ? Icons.visibility_outlined : Icons.radar_outlined,
                size: 18,
                color: unlocked ? scheme.tertiary : scheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  entry.title,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            entry.category,
            style: TextStyle(
              color: scheme.primary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            entry.whatHappensInBrain,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Counter: ${entry.tacticalCounter}',
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            entry.compassionateReminder,
            style: TextStyle(
              color: scheme.tertiary,
              fontSize: 12,
              fontStyle: FontStyle.italic,
            ),
          ),
          if (!unlocked) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onStudy,
                icon: const Icon(Icons.check, size: 16),
                label: const Text('Log Study Scan'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
```

### 3.9 Wiring into `lib/screens/pet_trials_screen.dart`

Make these exact edits to `lib/screens/pet_trials_screen.dart`:
1. Add imports:
   ```dart
   import '../features/game/application/recovery_codex_service.dart';
   import 'recovery_codex_screen.dart';
   ```
2. In `_startBattle()`: apply `linkedSynergyBonus: BattleCatalog.totalSynergyDamageBonus(_activeLoadoutIds)` onto the started `BattleState` before calling `BattleSessionService.saveActiveSession(...)`:
   ```dart
   final synergyBonus =
       BattleCatalog.totalSynergyDamageBonus(_activeLoadoutIds);
   final hydratedState = state.copyWith(linkedSynergyBonus: synergyBonus);
   await BattleSessionService.saveActiveSession(hydratedState);
   ```
   (And assign `_battle = hydratedState;`.)
3. In `_useAbility(BattleAction ability)`:
   - Handle `ability.type == BattleActionType.mindfulScan`: call `_spawnPop('Scanned! -15% DMG', Theme.of(context).colorScheme.tertiary); await FeedbackService.codexScan(); RecoveryCodexService.markScanned(battle.monster.id);`
   - Handle `ability.type == BattleActionType.clarityBreakthrough`: call `didImpact = true; _doLunge(); _doFlash(); _spawnPop('Clarity Breakthrough!', Theme.of(context).colorScheme.primary); await FeedbackService.claritySurge();`
4. In `AppBar.actions`: add an `IconButton(tooltip: 'Recovery Codex', icon: const Icon(Icons.menu_book_outlined), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RecoveryCodexScreen())))`.
5. In `_buildLobby`: below the `Skill Loadout` `Wrap`, show `BattleCatalog.computeLinkedPairSynergies(_activeLoadoutIds)` chips when non-empty!
6. In `_buildBattle`: pass `includeScan: !battle.monsterScanned, clarityReady: battle.isClarityReady` into `BattleCatalog.resolveCombatDeck(...)`, and render a compact `Clarity Surge: ${battle.claritySurge}%` `LinearProgressIndicator` right beneath the Resolve bar (using `Theme.of(context).colorScheme.secondary`).

### 3.10 `test/rea_phase4_codex_and_surge_test.dart`

```dart
// test/rea_phase4_codex_and_surge_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recovery_for_all/features/game/application/recovery_codex_service.dart';
import 'package:recovery_for_all/features/game/data/battle_catalog.dart';
import 'package:recovery_for_all/features/game/domain/battle_action.dart';
import 'package:recovery_for_all/features/game/domain/battle_rules.dart';
import 'package:recovery_for_all/features/game/domain/battle_state.dart';
import 'package:recovery_for_all/screens/recovery_codex_screen.dart';
import 'package:recovery_for_all/widgets/trial_monster_painter.dart';

BattleState _makeBattle({
  int claritySurge = 0,
  bool monsterScanned = false,
  int linkedSynergyBonus = 0,
}) {
  return BattleState(
    sessionId: 'phase4_test',
    seed: 101,
    turnNumber: 1,
    phase: BattlePhase.playerTurn,
    difficulty: BattleDifficulty.standard,
    resolve: 40,
    maxResolve: 60,
    focus: 3,
    maxFocus: 5,
    shieldActive: false,
    claritySurge: claritySurge,
    monsterScanned: monsterScanned,
    linkedSynergyBonus: linkedSynergyBonus,
    monster: const BattleMonster(
      id: 'craving_wraith',
      name: 'Craving Wraith',
      kind: TrialMonsterKind.wraith,
      maxHp: 60,
      currentHp: 60,
      minDamage: 10,
      maxDamage: 10,
    ),
    battleLog: const ['Encounter started'],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('recovery_codex.json loads 12 entries and persists scanned IDs',
      () async {
    final entries = await RecoveryCodexService.loadEntries(
      loader: (path) => File(path).readAsString(),
    );
    expect(entries.length, 12);
    expect(await RecoveryCodexService.getScannedIds(), isEmpty);

    await RecoveryCodexService.markScanned('craving_wraith');
    final saved = await RecoveryCodexService.getScannedIds();
    expect(saved, contains('craving_wraith'));
  });

  test('mindfulScan mitigates damage and charges claritySurge; breakthrough resets it',
      () {
    final start = _makeBattle(linkedSynergyBonus: 2);
    final afterScan = BattleRules.reduce(
      start,
      BattleAction.mindfulScan,
      math.Random(1),
    );
    expect(afterScan.monsterScanned, isTrue);
    // Scanned mitigates 10 dmg -> 9 dmg, clarity +15 + (9*4)=36 => 51
    expect(afterScan.resolve, 31);
    expect(afterScan.claritySurge, 51);

    // Rejects clarityBreakthrough below 100
    final blockedBreakthrough = BattleRules.reduce(
      afterScan,
      BattleAction.clarityBreakthrough,
      math.Random(1),
    );
    expect(blockedBreakthrough.turnNumber, afterScan.turnNumber);

    // Fires cleanly at 100
    final charged = afterScan.copyWith(claritySurge: 100);
    final unleashed = BattleRules.reduce(
      charged,
      BattleAction.clarityBreakthrough,
      math.Random(1),
    );
    expect(unleashed.monster.currentHp, 26); // 60 - (32 + 2)
    expect(unleashed.claritySurge, 10); // reset to 0 then +10 from shield block
    expect(unleashed.resolve, greaterThan(31));
  });

  test('computeLinkedPairSynergies detects complementary recovery skills', () {
    final pairs = BattleCatalog.computeLinkedPairSynergies(
      const ['groundingShield', 'playTapeForward', 'gratitudeHeal', 'meetingRally'],
    );
    expect(pairs.length, 2);
    expect(
      BattleCatalog.totalSynergyDamageBonus(
        const ['groundingShield', 'playTapeForward'],
      ),
      2,
    );
  });

  for (final scale in <double>[1.0, 2.0]) {
    testWidgets('RecoveryCodexScreen renders cleanly at ${scale}x',
        (tester) async {
      final entries = await RecoveryCodexService.loadEntries(
        loader: (path) => File(path).readAsString(),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(320, 640),
              textScaler: TextScaler.linear(scale),
            ),
            child: RecoveryCodexScreen(
              initialEntries: entries,
              initialScannedIds: const {'craving_wraith'},
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Recovery Codex (1/12)'), findsOneWidget);
    });
  }
}
```
