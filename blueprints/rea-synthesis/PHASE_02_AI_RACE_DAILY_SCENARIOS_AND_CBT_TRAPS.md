# Phase 2 Blueprint — AI Race Data-Driven Daily Scenarios & CBT Trap Reframe Mini-Game

**REA Sources:** `D:\rea\ai race [1.4.1]` (`tagesszenario.json`, `ereignisse.json`, `minispiele.json` / `FangfragenSpielState`, `balance.json` `wiederholung` anti-repeat formula)
**Difficulty:** Medium · **Estimated Files:** 4 created + 2 modified + 1 new test file · **Schema Change:** None (Drift v16 untouched)

---

## 1. Architectural Goal

Translate **AI Race 1.4.1**'s cleanest architectural strength — **externalized JSON simulation data + anti-repeat deck weighting + pure Flutter vector mini-games** — into a practical, evidence-based daily cognitive training tool for addiction recovery:

1. **Externalized Balance & Scenario Data (`assets/game/recovery_scenarios.json`):**
   - `"balance"`: tuning numbers (`repeatWeight: 0.35`, `lastShownWeight: 0.30`, `cardsPerRound: 6`) separated cleanly from Flutter UI code.
   - `"dailyModifiers"`: Daily Recovery Weather (like AI Race `lagen` — e.g., Payday Friday, HALT Crosswind, Quiet Sunday) picked deterministically per calendar day via `dailyTrialSeed(...)`.
   - `"dilemmas"`: Two-choice recovery dilemmas (`ereignisse` format with realistic message/location header badge like `TEXT MESSAGE · 21:15`), showing immediate honest consequence + compassionate follow-up reflection (`fx`).
   - `"trapCards"`: **CBT Trap / Distortion Reframe Game** (adapted cleanly from AI Race `minispiele.json` `halluzination` & `rotteam` `FangfragenSpielState`) — the user distinguishes **Urge Rationalizations / Cognitive Traps** (e.g., *"One drink tonight proves I have total control"*) from **Grounded Recovery Truths**, immediately seeing the evidence-based CBT reframe on every card!
2. **Idempotent Progression Integration:**
   - Completing a daily dilemma + Trap Reframe round grants one daily idempotent `RecoveryActionType.grounding` award (`eventId: 'daily_scenario_$todayKey'`, `intentId: 'reframe_minigame'`) via `RecoveryActionCoordinator`. Unlimited replay without inflation.

---

## 2. File Manifest

| Action | Path | Notes |
|---|---|---|
| Edit | `pubspec.yaml` | Add `    - assets/game/` under `flutter: assets:` |
| Create | `assets/game/recovery_scenarios.json` | Balanced config, 8 modifiers, 8 dilemmas, 16 CBT trap/truth cards |
| Create | `lib/features/scenarios/domain/recovery_scenario_models.dart` | Pure immutable models + anti-repeat selector |
| Create | `lib/features/scenarios/application/daily_scenario_service.dart` | JSON loader, history tracking, idempotent reward award |
| Create | `lib/screens/daily_scenario_screen.dart` | `ConsumerStatefulWidget`, 320dp @ 2.0x safe, TalkBack-friendly |
| Edit | `lib/screens/pet_trials_screen.dart` | Add Lobby entry button to `DailyScenarioScreen` |
| Create | `test/rea_phase2_daily_scenarios_test.dart` | Unit + widget + anti-repeat math + idempotency tests |

---

## 3. Exact `pubspec.yaml` Edit

Add `- assets/game/` right after `- assets/game/sprites/` in `pubspec.yaml`:

```yaml
flutter:
  uses-material-design: true
  assets:
    - assets/
    - assets/images/
    - assets/models/
    - assets/lottie/
    - assets/sounds/
    - assets/game/
    - assets/game/sprites/
```

---

## 4. Complete Implementation Specifications

### 4.1 `assets/game/recovery_scenarios.json`

```json
{
  "balance": {
    "repeatWeight": 0.35,
    "lastShownWeight": 0.30,
    "cardsPerRound": 6,
    "threeStarThreshold": 0.85,
    "twoStarThreshold": 0.65
  },
  "dailyModifiers": [
    {
      "id": "payday_friday",
      "name": "Payday Friday",
      "headline": "Fresh balance in the account and Friday evening noise.",
      "focusTip": "Route funds early or carry only what you need for groceries and transit."
    },
    {
      "id": "halt_crosswind",
      "name": "HALT Crosswind",
      "headline": "Skipped lunch and poor sleep raise baseline craving sensitivity.",
      "focusTip": "Feed the body and drop one optional errand before making big decisions."
    },
    {
      "id": "quiet_sunday",
      "name": "Unstructured Sunday",
      "headline": "Open, unscheduled hours leave extra room for wandering thoughts.",
      "focusTip": "Anchor two simple timestamps today: one call and one outdoor walk."
    },
    {
      "id": "anniversary_echo",
      "name": "Memory Echo",
      "headline": "A familiar song, street, or season stirs old emotional associations.",
      "focusTip": "Notice the feeling as weather passing through rather than an instruction."
    },
    {
      "id": "social_invitation",
      "name": "Social Gathering",
      "headline": "People you care about gather where old habits used to be normal.",
      "focusTip": "Keep your own transport and an exit sentence ready before walking in."
    },
    {
      "id": "sleep_debt_fog",
      "name": "Sleep-Debt Fog",
      "headline": "Fatigue narrows patience and makes shortcuts look kinder than they are.",
      "focusTip": "Postpone hard conversations until tomorrow morning when clarity returns."
    },
    {
      "id": "clear_morning",
      "name": "Clear Horizon",
      "headline": "Steady mood today — ideal for storing tools while waves are calm.",
      "focusTip": "Update one line in your Safety Plan while your thinking is sharp."
    },
    {
      "id": "midweek_grind",
      "name": "Midweek Friction",
      "headline": "Small frustrations accumulate across work, transit, and bills.",
      "focusTip": "Take three slow physiological sighs between tasks to reset your baseline."
    }
  ],
  "dilemmas": [
    {
      "id": "old_contact_text",
      "format": "TEXT MESSAGE · 21:15",
      "title": "The Late Check-In",
      "prompt": "Someone from your old using circle texts: 'Passing by your neighborhood in 20 minutes, come hang out just for a bit.'",
      "choiceA": {
        "label": "Reply 'Just heading to sleep' and mute the thread",
        "outcome": "Your pulse drops within five minutes. You protected tonight without turning it into an argument.",
        "followUp": "Tomorrow morning starts with zero regret and full energy."
      },
      "choiceB": {
        "label": "Reply 'Maybe, who else is there?' to keep the door open",
        "outcome": "Curiosity turns into negotiation for the next hour, draining your focus before bed.",
        "followUp": "Notice how ambiguity invites bargaining — clarity is kinder to your nervous system."
      }
    },
    {
      "id": "friday_detour",
      "format": "COMMUTE · 17:20",
      "title": "The Familiar Exit",
      "prompt": "It has been an exhausting week and traffic slows right beside an old liquor store or spot you used to stop at.",
      "choiceA": {
        "label": "Take the next well-lit street and call a safe contact hands-free",
        "outcome": "Changing physical cues breaks the autopilot loop immediately.",
        "followUp": "You gave your brain proof that fatigue does not require an old exit."
      },
      "choiceB": {
        "label": "Tell yourself you are only stopping for a soda or snack",
        "outcome": "Walking into a high-cue room spikes cravings unnecessarily, even if you leave empty-handed.",
        "followUp": "Environmental boundaries beat raw willpower every day of the week."
      }
    },
    {
      "id": "celebration_pressure",
      "format": "FAMILY DINNER · 19:40",
      "title": "One Toast Won't Hurt?",
      "prompt": "A cousin raises glasses and insists: 'Come on, it's a special night — just hold one so it isn't awkward.'",
      "choiceA": {
        "label": "Keep sparkling water in your hand and say 'I'm good with this, happy for you!'",
        "outcome": "The moment passes in four seconds. Nobody cares nearly as much as the urge predicted.",
        "followUp": "Having a drink already in your hand prevents 90% of offers."
      },
      "choiceB": {
        "label": "Explain your entire medical/recovery history at the table",
        "outcome": "Over-explaining drains you and invites unsolicited advice during dinner.",
        "followUp": "Short, warm boundaries keep your privacy intact."
      }
    },
    {
      "id": "paws_anhedonia",
      "format": "QUIET EVENING · PAWS WAVE",
      "title": "Nothing Feels Fun Yet",
      "prompt": "Two weeks clear, every hobby feels muted and gray. A voice whispers: 'What is the point if sober life feels this flat?'",
      "choiceA": {
        "label": "Name it 'Post-Acute Withdrawal healing' and do a 10-minute gentle walk",
        "outcome": "Naming dopamine receptor recalibration removes the panic. Flatness softens slightly.",
        "followUp": "Flat days are temporary biology repairing itself, not a permanent forecast."
      },
      "choiceB": {
        "label": "Isolate in the dark and scroll until 2:00 AM",
        "outcome": "Exhaustion deepens tomorrow's fog and lowers resilience.",
        "followUp": "Small sensory shifts (warm shower, light meal, short walk) work better than waiting for motivation."
      }
    },
    {
      "id": "unexpected_cash",
      "format": "BANK ALERT · 13:05",
      "title": "Surplus Refund",
      "prompt": "An unexpected refund hits your account. Immediately your mind maps out how nobody would notice if a little disappeared.",
      "choiceA": {
        "label": "Move it to savings/bills right now and treat yourself to a safe meal or coffee",
        "outcome": "Securing the surplus removes secret bargaining while still honoring a real reward.",
        "followUp": "Recovery works better when rewards stay visible and guilt-free."
      },
      "choiceB": {
        "label": "Withdraw cash 'just to carry in your wallet'",
        "outcome": "Unallocated cash lowers friction during a weak five-minute window later tonight.",
        "followUp": "Reducing pocket cash friction is practical harm-prevention."
      }
    },
    {
      "id": "argument_spiral",
      "format": "CONFLICT · 16:10",
      "title": "Burned by Unfair Blame",
      "prompt": "Someone snaps at you unfairly. Anger tightens your chest and says: 'They deserve to watch me spiral — then they will care.'",
      "choiceA": {
        "label": "Step outside for cold air and play the tape 24 hours forward",
        "outcome": "You realize drinking/using hurts you, not the person who snapped.",
        "followUp": "Staying steady preserves your self-respect when someone else loses theirs."
      },
      "choiceB": {
        "label": "Fire back an impulsive message right away",
        "outcome": "Escalation keeps adrenaline surging for hours.",
        "followUp": "A 15-minute pause turns reaction into choice."
      }
    },
    {
      "id": "good_day_complacency",
      "format": "MORNING CHECK · DAY 21",
      "title": "Feeling Fixed Too Soon",
      "prompt": "You slept great and haven't had a craving in four days. A thought says: 'You are totally cured — no need for meetings or check-ins this week.'",
      "choiceA": {
        "label": "Keep one lightweight routine today while energy is high",
        "outcome": "Maintenance while feeling good feels effortless instead of heavy.",
        "followUp": "The roof is easiest to check while the sun is out."
      },
      "choiceB": {
        "label": "Drop every support habit all at once",
        "outcome": "When a surprise stressor arrives next Tuesday, your safety net is offline.",
        "followUp": "Consistency beats intensity — one 2-minute check-in keeps the net warm."
      }
    },
    {
      "id": "pharmacy_anxiety",
      "format": "CLINIC WAITING ROOM · 10:30",
      "title": "Honest Medical Disclosure",
      "prompt": "A clinician asks about current substances and sleep medication before prescribing something new.",
      "choiceA": {
        "label": "Share honestly so they can keep interactions safe",
        "outcome": "Your care team chooses safer options without accidental triggers or interactions.",
        "followUp": "Medical candor protects your body — clinicians work for your survival."
      },
      "choiceB": {
        "label": "Hide it out of embarrassment",
        "outcome": "Hidden interactions or unhelpful prescriptions create avoidable risk.",
        "followUp": "Shame thrives in secrecy; factual honesty gets better care."
      }
    }
  ],
  "trapCards": [
    {
      "id": "trap_control_test",
      "statement": "Having just one tonight will prove I finally have willpower over it.",
      "isTrap": true,
      "category": "Euphoric Recall / Testing",
      "reframe": "Using to test control reactivates the exact reward pathway you are resting. True control is not needing to run the test."
    },
    {
      "id": "truth_wave_peak",
      "statement": "Most intense physical cravings peak and fade within 15 to 20 minutes if I do not feed them.",
      "isTrap": false,
      "category": "Neurobiology",
      "reframe": "Urges behave like ocean waves — rising sharply, cresting, and subsiding without requiring action."
    },
    {
      "id": "trap_all_or_nothing",
      "statement": "I felt a strong craving today, so all my weeks of effort meant nothing.",
      "isTrap": true,
      "category": "All-or-Nothing Thinking",
      "reframe": "A craving is an automatic conditioned signal, not a failure or relapse. Surviving an urge strengthens recovery muscle."
    },
    {
      "id": "truth_progress_not_perfection",
      "statement": "If a slip happens, returning to support the same day cuts harm far more than giving up in shame.",
      "isTrap": false,
      "category": "Compassion & Harm Reduction",
      "reframe": "Progress is cumulative. Every clear hour, honest call, and safe meal still counts."
    },
    {
      "id": "trap_deserve_reward",
      "statement": "I worked so hard all month — I deserve one wild escape night without consequences.",
      "isTrap": true,
      "category": "Bargaining",
      "reframe": "Your body deserves real rest and joy, not borrowing tomorrow's anxiety and hangover at high interest."
    },
    {
      "id": "truth_halt",
      "statement": "Checking Hunger, Anger, Loneliness, and Tiredness often solves half the intensity behind a sudden urge.",
      "isTrap": false,
      "category": "HALT Awareness",
      "reframe": "The brain often mislabels low blood sugar or exhaustion as an urge for quick dopamine."
    },
    {
      "id": "trap_only_positive_memory",
      "statement": "Remember how warm and relaxed the first twenty minutes used to feel?",
      "isTrap": true,
      "category": "Euphoric Recall",
      "reframe": "Euphoric recall crops out the next morning, the cost, and the numbness. Play the whole tape to the end."
    },
    {
      "id": "truth_environment",
      "statement": "Leaving a triggering room five minutes early is a smart tactical move, not weakness.",
      "isTrap": false,
      "category": "Environmental Control",
      "reframe": "Changing your physical surroundings drops cue-driven cravings faster than silent endurance."
    },
    {
      "id": "trap_burden_sponsor",
      "statement": "Calling my sponsor or peer support at 9 PM would annoy them and prove I am weak.",
      "isTrap": true,
      "category": "Isolation Myth",
      "reframe": "Peers in recovery want the call — helping someone through a tough hour strengthens their recovery too."
    },
    {
      "id": "truth_paws",
      "statement": "Mood swings and brain fog weeks after quitting are normal signs of nervous-system healing (PAWS).",
      "isTrap": false,
      "category": "Recovery Science",
      "reframe": "Recognizing Post-Acute Withdrawal keeps you from mistaking temporary recalibration for failure."
    },
    {
      "id": "trap_nobody_knows",
      "statement": "Since nobody will find out tonight, it cannot really hurt anyone.",
      "isTrap": true,
      "category": "Secrecy Trap",
      "reframe": "Secrecy drains self-trust — the hardest trust to rebuild. You deserve honesty with yourself."
    },
    {
      "id": "truth_breathing",
      "statement": "Slowing the exhale longer than the inhale activates the parasympathetic vagus brake within minutes.",
      "isTrap": false,
      "category": "Somatic Tool",
      "reframe": "Box breathing or 4-7-8 pacing lowers heart rate physically so rational thought can come back online."
    },
    {
      "id": "trap_switch_substance",
      "statement": "My main problem wasn't this other substance, so leaning hard on a substitute tonight is completely safe.",
      "isTrap": true,
      "category": "Cross-Addiction Trap",
      "reframe": "Using another intoxicant lowers judgment and often re-opens the exact craving loop you stepped away from."
    },
    {
      "id": "truth_medications",
      "statement": "Evidence-based medications like Naltrexone or Buprenorphine are valid medical care, not 'cheating' recovery.",
      "isTrap": false,
      "category": "Medical Pathways",
      "reframe": "Medical treatment reduces overdose risk and gives the brain breathing room to build new habits."
    },
    {
      "id": "trap_mind_reading",
      "statement": "Everyone at that meeting can tell I don't belong here and is judging my past.",
      "isTrap": true,
      "category": "Mind Reading",
      "reframe": "Almost everyone in a recovery room remembers their own nervous first day and is rooting silently for you."
    },
    {
      "id": "truth_safe_backup",
      "statement": "Having a pre-written exit plan ready makes social events dramatically less stressful.",
      "isTrap": false,
      "category": "Preparedness",
      "reframe": "Deciding your exit plan while calm prevents panic decisions when adrenaline rises."
    }
  ]
}
```

### 4.2 `lib/features/scenarios/domain/recovery_scenario_models.dart`

```dart
// lib/features/scenarios/domain/recovery_scenario_models.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:math' as math;

import 'package:flutter/foundation.dart';

@immutable
class ScenarioBalanceConfig {
  final double repeatWeight;
  final double lastShownWeight;
  final int cardsPerRound;
  final double threeStarThreshold;
  final double twoStarThreshold;

  const ScenarioBalanceConfig({
    this.repeatWeight = 0.35,
    this.lastShownWeight = 0.30,
    this.cardsPerRound = 6,
    this.threeStarThreshold = 0.85,
    this.twoStarThreshold = 0.65,
  });

  factory ScenarioBalanceConfig.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const ScenarioBalanceConfig();
    return ScenarioBalanceConfig(
      repeatWeight: (json['repeatWeight'] as num?)?.toDouble() ?? 0.35,
      lastShownWeight: (json['lastShownWeight'] as num?)?.toDouble() ?? 0.30,
      cardsPerRound: (json['cardsPerRound'] as num?)?.toInt() ?? 6,
      threeStarThreshold:
          (json['threeStarThreshold'] as num?)?.toDouble() ?? 0.85,
      twoStarThreshold:
          (json['twoStarThreshold'] as num?)?.toDouble() ?? 0.65,
    );
  }

  int starsForRatio(double ratio) {
    if (ratio >= threeStarThreshold) return 3;
    if (ratio >= twoStarThreshold) return 2;
    return 1;
  }
}

@immutable
class DailyRecoveryModifier {
  final String id;
  final String name;
  final String headline;
  final String focusTip;

  const DailyRecoveryModifier({
    required this.id,
    required this.name,
    required this.headline,
    required this.focusTip,
  });

  factory DailyRecoveryModifier.fromJson(Map<String, dynamic> json) {
    return DailyRecoveryModifier(
      id: json['id'] as String,
      name: json['name'] as String,
      headline: json['headline'] as String,
      focusTip: json['focusTip'] as String,
    );
  }
}

@immutable
class DilemmaChoice {
  final String label;
  final String outcome;
  final String followUp;

  const DilemmaChoice({
    required this.label,
    required this.outcome,
    required this.followUp,
  });

  factory DilemmaChoice.fromJson(Map<String, dynamic> json) {
    return DilemmaChoice(
      label: json['label'] as String,
      outcome: json['outcome'] as String,
      followUp: json['followUp'] as String,
    );
  }
}

@immutable
class RecoveryDilemma {
  final String id;
  final String format;
  final String title;
  final String prompt;
  final DilemmaChoice choiceA;
  final DilemmaChoice choiceB;

  const RecoveryDilemma({
    required this.id,
    required this.format,
    required this.title,
    required this.prompt,
    required this.choiceA,
    required this.choiceB,
  });

  factory RecoveryDilemma.fromJson(Map<String, dynamic> json) {
    return RecoveryDilemma(
      id: json['id'] as String,
      format: json['format'] as String,
      title: json['title'] as String,
      prompt: json['prompt'] as String,
      choiceA: DilemmaChoice.fromJson(json['choiceA'] as Map<String, dynamic>),
      choiceB: DilemmaChoice.fromJson(json['choiceB'] as Map<String, dynamic>),
    );
  }
}

@immutable
class CognitiveTrapCard {
  final String id;
  final String statement;
  final bool isTrap;
  final String category;
  final String reframe;

  const CognitiveTrapCard({
    required this.id,
    required this.statement,
    required this.isTrap,
    required this.category,
    required this.reframe,
  });

  factory CognitiveTrapCard.fromJson(Map<String, dynamic> json) {
    return CognitiveTrapCard(
      id: json['id'] as String,
      statement: json['statement'] as String,
      isTrap: json['isTrap'] as bool,
      category: json['category'] as String,
      reframe: json['reframe'] as String,
    );
  }
}

@immutable
class RecoveryScenarioBundle {
  final ScenarioBalanceConfig balance;
  final List<DailyRecoveryModifier> dailyModifiers;
  final List<RecoveryDilemma> dilemmas;
  final List<CognitiveTrapCard> trapCards;

  const RecoveryScenarioBundle({
    required this.balance,
    required this.dailyModifiers,
    required this.dilemmas,
    required this.trapCards,
  });

  factory RecoveryScenarioBundle.fromJson(Map<String, dynamic> json) {
    return RecoveryScenarioBundle(
      balance: ScenarioBalanceConfig.fromJson(
        json['balance'] as Map<String, dynamic>?,
      ),
      dailyModifiers: (json['dailyModifiers'] as List<dynamic>)
          .map((e) => DailyRecoveryModifier.fromJson(e as Map<String, dynamic>))
          .toList(),
      dilemmas: (json['dilemmas'] as List<dynamic>)
          .map((e) => RecoveryDilemma.fromJson(e as Map<String, dynamic>))
          .toList(),
      trapCards: (json['trapCards'] as List<dynamic>)
          .map((e) => CognitiveTrapCard.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// Pure anti-repeat selector adapted cleanly from AI Race `balance.json`.
///
/// Each item starts at weight 1.0, decays by `pow(repeatWeight, seenCount)`,
/// and if shown most recently receives an additional `lastShownWeight` factor.
String selectAntiRepeatId({
  required List<String> candidateIds,
  required Map<String, int> seenCounts,
  required String? lastShownId,
  required ScenarioBalanceConfig config,
  required math.Random rng,
}) {
  if (candidateIds.isEmpty) {
    throw ArgumentError('candidateIds must not be empty');
  }
  final weights = <double>[];
  var total = 0.0;
  for (final id in candidateIds) {
    final count = seenCounts[id] ?? 0;
    var w = math.pow(config.repeatWeight, count).toDouble();
    if (lastShownId != null && id == lastShownId) {
      w *= config.lastShownWeight;
    }
    w = math.max(0.0001, w);
    weights.add(w);
    total += w;
  }

  var pick = rng.nextDouble() * total;
  for (var i = 0; i < candidateIds.length; i++) {
    pick -= weights[i];
    if (pick <= 0) {
      return candidateIds[i];
    }
  }
  return candidateIds.last;
}
```

### 4.3 `lib/features/scenarios/application/daily_scenario_service.dart`

```dart
// lib/features/scenarios/application/daily_scenario_service.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../database/recovery_database.dart';
import '../../game/domain/daily_seed.dart';
import '../../progression/application/recovery_action_coordinator.dart';
import '../../progression/domain/recovery_action.dart';
import '../../progression/domain/reward_policy.dart';
import '../domain/recovery_scenario_models.dart';

class DailyBriefingSelection {
  final DailyRecoveryModifier modifier;
  final RecoveryDilemma dilemma;
  final List<CognitiveTrapCard> trapRound;

  const DailyBriefingSelection({
    required this.modifier,
    required this.dilemma,
    required this.trapRound,
  });
}

class DailyScenarioService {
  DailyScenarioService._();

  static const String assetPath = 'assets/game/recovery_scenarios.json';
  static const String _historyKey = 'scenario_history_v1';

  static RecoveryScenarioBundle? _cachedBundle;

  static Future<RecoveryScenarioBundle> loadBundle({
    Future<String> Function(String path)? loader,
  }) async {
    if (loader == null && _cachedBundle != null) {
      return _cachedBundle!;
    }
    final raw = loader != null
        ? await loader(assetPath)
        : await rootBundle.loadString(assetPath);
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final bundle = RecoveryScenarioBundle.fromJson(decoded);
    if (loader == null) {
      _cachedBundle = bundle;
    }
    return bundle;
  }

  static Future<DailyBriefingSelection> pickDailyBriefing({
    required RecoveryScenarioBundle bundle,
    required int seed,
    int? trapCardOverrideCount,
  }) async {
    final rng = math.Random(seed);
    final modifier =
        bundle.dailyModifiers[rng.nextInt(bundle.dailyModifiers.length)];

    final prefs = await SharedPreferences.getInstance();
    final historyRaw = prefs.getString(_historyKey);
    var seenCounts = <String, int>{};
    String? lastDilemmaId;
    if (historyRaw != null) {
      try {
        final decoded = jsonDecode(historyRaw) as Map<String, dynamic>;
        lastDilemmaId = decoded['lastDilemmaId'] as String?;
        final rawCounts =
            decoded['seenCounts'] as Map<String, dynamic>? ?? const {};
        seenCounts = rawCounts.map(
          (k, v) => MapEntry(k, (v as num).toInt()),
        );
      } catch (_) {}
    }

    final dilemmaIds = bundle.dilemmas.map((d) => d.id).toList();
    final selectedDilemmaId = selectAntiRepeatId(
      candidateIds: dilemmaIds,
      seenCounts: seenCounts,
      lastShownId: lastDilemmaId,
      config: bundle.balance,
      rng: rng,
    );
    final dilemma =
        bundle.dilemmas.firstWhere((d) => d.id == selectedDilemmaId);

    // Deterministic balanced deck ordering for Trap Reframe mini-game.
    final trapPool = List<CognitiveTrapCard>.from(bundle.trapCards)
      ..shuffle(rng);
    final roundSize =
        (trapCardOverrideCount ?? bundle.balance.cardsPerRound)
            .clamp(1, trapPool.length);

    return DailyBriefingSelection(
      modifier: modifier,
      dilemma: dilemma,
      trapRound: trapPool.take(roundSize).toList(),
    );
  }

  static Future<void> recordDilemmaSeen(String dilemmaId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final historyRaw = prefs.getString(_historyKey);
      var seenCounts = <String, int>{};
      if (historyRaw != null) {
        try {
          final decoded = jsonDecode(historyRaw) as Map<String, dynamic>;
          final rawCounts =
              decoded['seenCounts'] as Map<String, dynamic>? ?? const {};
          seenCounts = rawCounts.map(
            (k, v) => MapEntry(k, (v as num).toInt()),
          );
        } catch (_) {}
      }
      seenCounts[dilemmaId] = (seenCounts[dilemmaId] ?? 0) + 1;
      await prefs.setString(
        _historyKey,
        jsonEncode({
          'lastDilemmaId': dilemmaId,
          'seenCounts': seenCounts,
        }),
      );
    } catch (_) {}
  }

  static Future<RewardResult> completeDailyPractice({
    required RecoveryDatabase db,
    required DateTime localDate,
    String? dilemmaId,
  }) async {
    if (dilemmaId != null) {
      await recordDilemmaSeen(dilemmaId);
    }
    final dateKey = '${localDate.year.toString().padLeft(4, '0')}-'
        '${localDate.month.toString().padLeft(2, '0')}-'
        '${localDate.day.toString().padLeft(2, '0')}';
    return RecoveryActionCoordinator(
      database: db,
      enableQuests: true,
    ).processAction(
      RecoveryAction(
        eventId: 'daily_scenario_$dateKey',
        actionType: RecoveryActionType.grounding,
        createdAtUtcMs: DateTime.now().toUtc().millisecondsSinceEpoch,
        origin: ActionOrigin.localUi,
        proofTier: ProofTier.selfReported,
        redactedMeta: const RedactedActionMeta(intentId: 'reframe_minigame'),
      ),
    );
  }

  /// Resolves today's daily seed via RP-02 secure keystore salt.
  static Future<int> resolveTodaySeed() async {
    final salt = await loadOrCreateDailyTrialSalt();
    return dailyTrialSeed(date: DateTime.now(), installSalt: salt);
  }
}
```

### 4.4 `lib/screens/daily_scenario_screen.dart`

```dart
// lib/screens/daily_scenario_screen.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dashboard_providers.dart';
import '../core/motion/app_motion.dart';
import '../core/providers.dart' show databaseProvider;
import '../features/progression/domain/reward_policy.dart';
import '../features/scenarios/application/daily_scenario_service.dart';
import '../features/scenarios/domain/recovery_scenario_models.dart';
import '../services/feedback_service.dart';
import '../services/recovery_pet_service.dart';
import '../widgets/app_primitives.dart';

class DailyScenarioScreen extends ConsumerStatefulWidget {
  final DailyBriefingSelection? initialSelection;
  final ScenarioBalanceConfig? overrideBalance;

  const DailyScenarioScreen({
    super.key,
    this.initialSelection,
    this.overrideBalance,
  });

  @override
  ConsumerState<DailyScenarioScreen> createState() =>
      _DailyScenarioScreenState();
}

class _DailyScenarioScreenState extends ConsumerState<DailyScenarioScreen> {
  RecoveryPet? get _pet => ref.watch(dashboardDataProvider).pet;

  DailyBriefingSelection? _selection;
  ScenarioBalanceConfig _balance = const ScenarioBalanceConfig();
  bool _loading = true;
  String? _loadError;

  // Tab 0: Dilemma state
  bool? _pickedChoiceA;

  // Tab 1: Trap Reframe game state
  int _cardIndex = 0;
  int _correctCount = 0;
  bool? _lastAnswerCorrect;
  CognitiveTrapCard? _lastAnsweredCard;
  bool _roundFinished = false;
  bool _rewardClaimed = false;
  int _currentTab = 0;

  @override
  void initState() {
    super.initState();
    _initData();
  }

  Future<void> _initData() async {
    if (widget.initialSelection != null) {
      setState(() {
        _selection = widget.initialSelection;
        _balance = widget.overrideBalance ?? const ScenarioBalanceConfig();
        _loading = false;
      });
      return;
    }
    try {
      final bundle = await DailyScenarioService.loadBundle();
      final seed = await DailyScenarioService.resolveTodaySeed();
      final picked = await DailyScenarioService.pickDailyBriefing(
        bundle: bundle,
        seed: seed,
      );
      if (!mounted) return;
      setState(() {
        _balance = bundle.balance;
        _selection = picked;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = 'Could not load daily scenarios: $e';
        _loading = false;
      });
    }
  }

  Future<void> _selectDilemmaOption(bool isA) async {
    final sel = _selection;
    if (sel == null) return;
    setState(() => _pickedChoiceA = isA);
    await FeedbackService.selection();
    await DailyScenarioService.recordDilemmaSeen(sel.dilemma.id);
  }

  Future<void> _answerTrapCard(bool userSaysIsTrap) async {
    final sel = _selection;
    if (sel == null || _roundFinished) return;
    final card = sel.trapRound[_cardIndex];
    final correct = userSaysIsTrap == card.isTrap;
    await FeedbackService.selection();
    setState(() {
      _lastAnsweredCard = card;
      _lastAnswerCorrect = correct;
      if (correct) _correctCount++;
      if (_cardIndex + 1 >= sel.trapRound.length) {
        _roundFinished = true;
      } else {
        _cardIndex++;
      }
    });
    if (_roundFinished) {
      await _claimPracticeReward();
    }
  }

  Future<void> _claimPracticeReward() async {
    if (_rewardClaimed) return;
    final sel = _selection;
    if (sel == null) return;
    final db = ref.read(databaseProvider);
    final res = await DailyScenarioService.completeDailyPractice(
      db: db,
      localDate: DateTime.now(),
      dilemmaId: sel.dilemma.id,
    );
    if (!mounted) return;
    setState(() => _rewardClaimed = true);
    if (res.outcome == RewardOutcome.granted && res.xpAwarded > 0) {
      await FeedbackService.reward();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
          content: Text(
            'Daily training complete · +${res.sparksAwarded} Sparks · +${res.xpAwarded} XP',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          ),
        ),
      );
    }
  }

  void _restartTrapRound() {
    setState(() {
      _cardIndex = 0;
      _correctCount = 0;
      _lastAnswerCorrect = null;
      _lastAnsweredCard = null;
      _roundFinished = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final petName = _pet?.name ?? 'Companion';

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        backgroundColor: scheme.surfaceContainer,
        iconTheme: IconThemeData(color: scheme.onSurface),
        title: Text(
          'Daily Scenarios & CBT',
          style: TextStyle(color: scheme.onSurface),
        ),
      ),
      body: _loading
          ? const AppScreenLoader(
              message: 'Preparing today\'s scenario…',
              skeletonCount: 2,
            )
          : _loadError != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      _loadError!,
                      style: TextStyle(color: scheme.error),
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: SegmentedButton<int>(
                        segments: const [
                          ButtonSegment(
                            value: 0,
                            icon: Icon(Icons.explore_outlined),
                            label: Text('Daily Dilemma'),
                          ),
                          ButtonSegment(
                            value: 1,
                            icon: Icon(Icons.psychology_alt_outlined),
                            label: Text('Urge Traps'),
                          ),
                        ],
                        selected: {_currentTab},
                        onSelectionChanged: (v) {
                          setState(() => _currentTab = v.first);
                        },
                      ),
                    ),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration:
                            AppMotion.duration(context, AppMotion.normal),
                        child: _currentTab == 0
                            ? _buildDilemmaTab(context, petName)
                            : _buildTrapGameTab(context),
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _buildDilemmaTab(BuildContext context, String petName) {
    final scheme = Theme.of(context).colorScheme;
    final sel = _selection!;
    final mod = sel.modifier;
    final dil = sel.dilemma;

    DilemmaChoice? chosen;
    if (_pickedChoiceA != null) {
      chosen = _pickedChoiceA! ? dil.choiceA : dil.choiceB;
    }

    return ListView(
      key: const ValueKey('tab_dilemma'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.wb_twilight_outlined,
                      size: 18, color: scheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Today\'s Weather: ${mod.name}',
                      style: TextStyle(
                        color: scheme.primary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                mod.headline,
                style: TextStyle(color: scheme.onSurface, fontSize: 13),
              ),
              const SizedBox(height: 6),
              Text(
                '$petName\'s note: ${mod.focusTip}',
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                dil.format,
                style: TextStyle(
                  color: scheme.tertiary,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                dil.title,
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                dil.prompt,
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 14,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.all(14),
                    side: BorderSide(
                      color: _pickedChoiceA == true
                          ? scheme.primary
                          : scheme.outlineVariant,
                    ),
                  ),
                  onPressed: () => _selectDilemmaOption(true),
                  child: Text(
                    'A · ${dil.choiceA.label}',
                    style: TextStyle(color: scheme.onSurface, fontSize: 13),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.all(14),
                    side: BorderSide(
                      color: _pickedChoiceA == false
                          ? scheme.primary
                          : scheme.outlineVariant,
                    ),
                  ),
                  onPressed: () => _selectDilemmaOption(false),
                  child: Text(
                    'B · ${dil.choiceB.label}',
                    style: TextStyle(color: scheme.onSurface, fontSize: 13),
                  ),
                ),
              ),
              if (chosen != null) ...[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: scheme.primary.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Outcome',
                        style: TextStyle(
                          color: scheme.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        chosen.outcome,
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Next ripple: ${chosen.followUp}',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTrapGameTab(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sel = _selection!;
    final total = sel.trapRound.length;

    if (_roundFinished) {
      final ratio = total > 0 ? _correctCount / total : 1.0;
      final stars = _balance.starsForRatio(ratio);
      return ListView(
        key: const ValueKey('tab_traps_done'),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          AppCard(
            child: Column(
              children: [
                Icon(Icons.verified_outlined, size: 42, color: scheme.primary),
                const SizedBox(height: 10),
                Text(
                  '$_correctCount / $total Spotted · $stars-Star Clarity',
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Spotting bargaining thoughts before acting turns an automatic urge into a conscious choice.',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 13,
                    height: 1.45,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 14),
                if (_lastAnsweredCard != null)
                  _ReframeBanner(
                    card: _lastAnsweredCard!,
                    wasCorrect: _lastAnswerCorrect ?? true,
                  ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _restartTrapRound,
                    child: const Text('Practice Again'),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final current = sel.trapRound[_cardIndex];

    return ListView(
      key: const ValueKey('tab_traps_play'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Card ${_cardIndex + 1} of $total',
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              'Score: $_correctCount',
              style: TextStyle(
                color: scheme.primary,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: (_cardIndex + 1) / total,
          minHeight: 6,
          backgroundColor: scheme.outlineVariant,
          color: scheme.primary,
          borderRadius: BorderRadius.circular(3),
        ),
        const SizedBox(height: 14),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Is this thought a Cognitive Urge Trap or Grounded Truth?',
                style: TextStyle(
                  color: scheme.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '"${current.statement}"',
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        foregroundColor: scheme.error,
                        side: BorderSide(color: scheme.error),
                      ),
                      onPressed: () => _answerTrapCard(true),
                      icon: const Icon(Icons.report_gmailerrorred_outlined,
                          size: 18),
                      label: const Text('Urge Trap'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        backgroundColor: scheme.primary,
                        foregroundColor: scheme.onPrimary,
                      ),
                      onPressed: () => _answerTrapCard(false),
                      icon: const Icon(Icons.check_circle_outline, size: 18),
                      label: const Text('Grounded Truth'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (_lastAnsweredCard != null && _lastAnswerCorrect != null) ...[
          const SizedBox(height: 12),
          _ReframeBanner(
            card: _lastAnsweredCard!,
            wasCorrect: _lastAnswerCorrect!,
          ),
        ],
      ],
    );
  }
}

class _ReframeBanner extends StatelessWidget {
  final CognitiveTrapCard card;
  final bool wasCorrect;

  const _ReframeBanner({
    required this.card,
    required this.wasCorrect,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = wasCorrect ? scheme.tertiary : scheme.error;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${wasCorrect ? "Spotted" : "Good catch to review"} · ${card.category}',
            style: TextStyle(
              color: accent,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            card.reframe,
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
```

### 4.5 Wiring into `lib/screens/pet_trials_screen.dart`

In `lib/screens/pet_trials_screen.dart`:
1. Add import at top:
   ```dart
   import 'daily_scenario_screen.dart';
   ```
2. Inside `_buildLobby(RecoveryPet pet)` right below the primary `Begin Trial` / `Begin Reflection` button block (`const SizedBox(height: 10),`), add:
   ```dart
   SizedBox(
     width: double.infinity,
     height: 48,
     child: OutlinedButton.icon(
       icon: const Icon(Icons.psychology_alt_outlined),
       label: const Text('Daily Scenario & Urge Trap Training'),
       onPressed: () => Navigator.push(
         context,
         AppMotion.pageRoute(
           context,
           builder: (_) => const DailyScenarioScreen(),
         ),
       ),
     ),
   ),
   ```
*(Make sure `import '../core/motion/app_motion.dart';` is imported in `pet_trials_screen.dart`!)*

### 4.6 `test/rea_phase2_daily_scenarios_test.dart`

```dart
// test/rea_phase2_daily_scenarios_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:io';
import 'dart:math' as math;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recovery_for_all/core/providers.dart' show databaseProvider;
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/features/progression/domain/reward_policy.dart';
import 'package:recovery_for_all/features/scenarios/application/daily_scenario_service.dart';
import 'package:recovery_for_all/features/scenarios/domain/recovery_scenario_models.dart';
import 'package:recovery_for_all/screens/daily_scenario_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecoveryDatabase db;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    db = RecoveryDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  test('assets/game/recovery_scenarios.json parses cleanly without empty pools',
      () async {
    final bundle = await DailyScenarioService.loadBundle(
      loader: (path) => File(path).readAsString(),
    );
    expect(bundle.dailyModifiers.length, greaterThanOrEqualTo(6));
    expect(bundle.dilemmas.length, greaterThanOrEqualTo(6));
    expect(bundle.trapCards.length, greaterThanOrEqualTo(12));
    expect(bundle.balance.starsForRatio(0.9), 3);
    expect(bundle.balance.starsForRatio(0.7), 2);
    expect(bundle.balance.starsForRatio(0.3), 1);
  });

  test('anti-repeat weighting strongly avoids repeating lastShownId', () {
    const config = ScenarioBalanceConfig(
      repeatWeight: 0.35,
      lastShownWeight: 0.30,
    );
    final rng = math.Random(12345);
    var lastCount = 0;
    for (var i = 0; i < 100; i++) {
      final pick = selectAntiRepeatId(
        candidateIds: const ['a', 'b', 'c'],
        seenCounts: const {'a': 3},
        lastShownId: 'a',
        config: config,
        rng: rng,
      );
      if (pick == 'a') lastCount++;
    }
    expect(lastCount, lessThan(10));
  });

  test('completing daily practice awards idempotent grounding once per day',
      () async {
    final date = DateTime(2026, 11, 29);
    final first = await DailyScenarioService.completeDailyPractice(
      db: db,
      localDate: date,
      dilemmaId: 'old_contact_text',
    );
    expect(first.outcome, RewardOutcome.granted);
    expect(first.xpAwarded, greaterThan(0));

    final second = await DailyScenarioService.completeDailyPractice(
      db: db,
      localDate: date,
      dilemmaId: 'old_contact_text',
    );
    expect(second.outcome, RewardOutcome.alreadyApplied);
  });

  for (final scale in <double>[1.0, 2.0]) {
    testWidgets('DailyScenarioScreen renders dilemma & traps at ${scale}x',
        (tester) async {
      final bundle = await DailyScenarioService.loadBundle(
        loader: (path) => File(path).readAsString(),
      );
      final picked = await DailyScenarioService.pickDailyBriefing(
        bundle: bundle,
        seed: 777,
        trapCardOverrideCount: 2,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: const Size(320, 640),
                textScaler: TextScaler.linear(scale),
              ),
              child: DailyScenarioScreen(
                initialSelection: picked,
                overrideBalance: bundle.balance,
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text(picked.dilemma.title), findsOneWidget);

      await tester.tap(find.text('Urge Traps'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Urge Trap'), findsOneWidget);
      expect(find.text('Grounded Truth'), findsOneWidget);
    });
  }
}
```
