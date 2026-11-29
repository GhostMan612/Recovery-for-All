# Phase 1 Blueprint — 3-Slot Overlapping SFX Pool & `CoachPromptState` Completion

**REA Sources:** Everweave `0.11.5` (`AudioService._getPool` / `playSfxOverlapping`, `processorState` typed interactive cards)
**Difficulty:** Low · **Estimated Files:** 3 modified + 1 new test file · **Schema Change:** None (stays Drift v16)

---

## 1. Architectural Goal

1. **Eliminate Single-Player Audio Clipping (`lib/services/feedback_service.dart`):**
   Currently `FeedbackService` holds one `AudioPlayer _player` and calls `await _player.stop()` before every `play(...)`, cutting off overlapping reward/battle/codex cues on rapid multi-step interactions. Replace that single player with Everweave's **3-slot round-robin `AudioPlayer` pool**, lazily allocating up to 3 players (`poolCapacity = 3`) and adding `FeedbackSound.scan` + `FeedbackSound.surge` (reusing committed `.wav` assets so no binary assets need generating).
2. **Complete Reserved `CoachPromptKind` Variants (`lib/features/coach/domain/coach_prompt_state.dart`):**
   Keep `CoachPromptState.forIntent(...)` 100% backwards-compatible (so `CoachIntent.crisis` ALWAYS fails closed to `CoachPromptState.none`), and expose `CoachPromptState.forSkillContext(String topic)` to hydrate `CoachPromptKind.urgeSurfing` and `CoachPromptKind.trialRoll` with accessible native actions.
3. **Ensure Card Badge Clarity (`lib/widgets/coach_prompt_card.dart`):**
   Preserve existing constructor signature `(state, onAction)` and add an optional subtle semantic header chip driven solely by `ColorScheme` tokens (zero raw hex, zero `Colors.white`/`Colors.black`).

---

## 2. File Manifest

| Action | Path | Notes |
|---|---|---|
| Replace | `lib/services/feedback_service.dart` | 3-slot round-robin SFX pool + `scan`/`surge` cues + test hook |
| Replace | `lib/features/coach/domain/coach_prompt_state.dart` | Add `forSkillContext(...)` wiring `urgeSurfing` & `trialRoll` |
| Replace | `lib/widgets/coach_prompt_card.dart` | Keep exact public API; render contextual icon via `ColorScheme` |
| Create | `test/rea_phase1_audio_and_coach_test.dart` | Pool slot cycling, sound-off gating, crisis fail-closed, 320dp @ 2.0x layout |

---

## 3. Complete Implementation Specifications

### 3.1 `lib/services/feedback_service.dart`

```dart
// lib/services/feedback_service.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum FeedbackSound {
  spark,
  milestone,
  star,
  hit,
  shield,
  heal,
  defeat,
  petHatch,
  dresserEquip,
  scan,
  surge,
}

enum FeedbackHaptic { light, medium, heavy, tick }

class FeedbackService {
  static const String _keySound = 'feedback_sound_v1';
  static const String _keyHaptics = 'feedback_haptics_v1';

  /// Everweave `AudioService` 3-slot round-robin pool prevents consecutive
  /// UI/combat SFX from abruptly clipping each other while bounding memory.
  static const int poolCapacity = 3;

  static final List<AudioPlayer?> _pool =
      List<AudioPlayer?>.filled(poolCapacity, null);
  static int _nextSlot = 0;

  /// Optional test hook capturing `(slotIndex, assetPath)` instead of opening
  /// native platform audio channels during host tests.
  @visibleForTesting
  static Future<void> Function(int slot, String asset)? debugPlayHook;

  @visibleForTesting
  static void debugResetPool() {
    _nextSlot = 0;
    debugPlayHook = null;
  }

  static Future<bool> soundEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keySound) ?? true;
  }

  static Future<void> setSound(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keySound, value);
  }

  static Future<bool> hapticsEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyHaptics) ?? true;
  }

  static Future<void> setHaptics(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyHaptics, value);
  }

  /// Asset path for a cue. Public so tests can pin the complete mapping
  /// without opening an audio plugin channel.
  static String assetFor(FeedbackSound sound) => switch (sound) {
        FeedbackSound.spark => 'sounds/spark.wav',
        FeedbackSound.milestone => 'sounds/milestone.wav',
        FeedbackSound.star => 'sounds/star.wav',
        FeedbackSound.hit => 'sounds/hit.wav',
        FeedbackSound.shield => 'sounds/shield.wav',
        FeedbackSound.heal => 'sounds/heal.wav',
        FeedbackSound.defeat => 'sounds/defeat.wav',
        FeedbackSound.petHatch => 'sounds/pet_hatch.wav',
        FeedbackSound.dresserEquip => 'sounds/dresser_equip.wav',
        FeedbackSound.scan => 'sounds/star.wav',
        FeedbackSound.surge => 'sounds/milestone.wav',
      };

  static AudioPlayer _playerForSlot(int slot) {
    final existing = _pool[slot];
    if (existing != null) return existing;
    final created = AudioPlayer();
    _pool[slot] = created;
    return created;
  }

  static Future<void> _play(FeedbackSound sound) async {
    try {
      if (!await soundEnabled()) return;
      final slot = _nextSlot;
      _nextSlot = (_nextSlot + 1) % poolCapacity;
      final asset = assetFor(sound);
      final hook = debugPlayHook;
      if (hook != null) {
        await hook(slot, asset);
        return;
      }
      final player = _playerForSlot(slot);
      await player.stop();
      await player.play(AssetSource(asset));
    } catch (_) {
      // Audio garnish — never a blocker.
    }
  }

  static Future<void> _haptic(FeedbackHaptic kind) async {
    try {
      if (!await hapticsEnabled()) return;
      switch (kind) {
        case FeedbackHaptic.light:
          await HapticFeedback.lightImpact();
        case FeedbackHaptic.medium:
          await HapticFeedback.mediumImpact();
        case FeedbackHaptic.heavy:
          await HapticFeedback.heavyImpact();
        case FeedbackHaptic.tick:
          await HapticFeedback.selectionClick();
      }
    } catch (_) {}
  }

  /// Small reward (check-in, journal, gratitude, meeting…).
  static Future<void> reward() async {
    await _haptic(FeedbackHaptic.light);
    await _play(FeedbackSound.spark);
  }

  /// Big moment (milestone chip, sponsor sign-off, goal complete).
  static Future<void> milestone() async {
    await _haptic(FeedbackHaptic.heavy);
    await _play(FeedbackSound.milestone);
  }

  /// Constellation star added.
  static Future<void> star() async {
    await _haptic(FeedbackHaptic.medium);
    await _play(FeedbackSound.star);
  }

  /// Subtle selection tick (haptics only, no sound).
  static Future<void> selection() => _haptic(FeedbackHaptic.tick);

  static Future<void> battleHit() async {
    await _haptic(FeedbackHaptic.medium);
    await _play(FeedbackSound.hit);
  }

  static Future<void> battleShield() async {
    await _haptic(FeedbackHaptic.light);
    await _play(FeedbackSound.shield);
  }

  static Future<void> battleHeal() async {
    await _haptic(FeedbackHaptic.light);
    await _play(FeedbackSound.heal);
  }

  static Future<void> battleDefeat() async {
    await _haptic(FeedbackHaptic.heavy);
    await _play(FeedbackSound.defeat);
  }

  /// Visor / mindfulness scan discovery cue.
  static Future<void> codexScan() async {
    await _haptic(FeedbackHaptic.tick);
    await _play(FeedbackSound.scan);
  }

  /// Clarity Surge breakthrough release cue.
  static Future<void> claritySurge() async {
    await _haptic(FeedbackHaptic.heavy);
    await _play(FeedbackSound.surge);
  }

  /// A new companion joins the journey (species adoption / hatch).
  static Future<void> petHatch() async {
    await _haptic(FeedbackHaptic.medium);
    await _play(FeedbackSound.petHatch);
  }

  /// An item was equipped in the dresser.
  static Future<void> dresserEquip() async {
    await _haptic(FeedbackHaptic.tick);
    await _play(FeedbackSound.dresserEquip);
  }
}
```

### 3.2 `lib/features/coach/domain/coach_prompt_state.dart`

```dart
// lib/features/coach/domain/coach_prompt_state.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter/foundation.dart';

import '../../../services/recovery_coach_service.dart'
    show CoachActionType, CoachIntent;

/// What kind of native card a coach reply should render.
enum CoachPromptKind {
  plain,
  cravingCheckIn,
  urgeSurfing,
  trialRoll,
  journalPrompt,
  choiceSet,
}

/// A single typed choice on a coach prompt card.
@immutable
class CoachPromptOption {
  final String id;
  final String label;
  final CoachActionType action;

  const CoachPromptOption({
    required this.id,
    required this.label,
    required this.action,
  });
}

/// Immutable, presentational prompt state carried by [CoachReply].
@immutable
class CoachPromptState {
  final CoachPromptKind kind;
  final String title;
  final String body;
  final List<CoachPromptOption> options;

  const CoachPromptState._({
    required this.kind,
    required this.title,
    required this.body,
    this.options = const <CoachPromptOption>[],
  });

  /// The default: renders nothing beyond the existing transcript.
  static const CoachPromptState none = CoachPromptState._(
    kind: CoachPromptKind.plain,
    title: '',
    body: '',
  );

  bool get isPlain => kind == CoachPromptKind.plain;

  /// Hydrates specialized prompt cards for deep skill guidance topics
  /// (e.g. `urge_surf`, `relapse_plan`, `trial_prep`). Fails closed to [none]
  /// if any crisis keyword appears or the context is unrecognized.
  static CoachPromptState forSkillContext(String topic) {
    final normalized = topic.trim().toLowerCase();
    if (normalized.contains('crisis') ||
        normalized.contains('suicide') ||
        normalized.contains('overdose') ||
        normalized.contains('harm')) {
      return none;
    }
    if (normalized.contains('urge') || normalized.contains('crav')) {
      return const CoachPromptState._(
        kind: CoachPromptKind.urgeSurfing,
        title: 'Ride the 15-minute urge wave',
        body: 'Notice where the sensation sits in your body without fighting it. '
            'Open the wave timer or review your encrypted playbook.',
        options: <CoachPromptOption>[
          CoachPromptOption(
            id: 'skill_urge_timer',
            label: 'Start Urge Surf',
            action: CoachActionType.openCravingSurf,
          ),
          CoachPromptOption(
            id: 'skill_relapse_plan',
            label: 'Safety Plan',
            action: CoachActionType.openRelapsePlan,
          ),
        ],
      );
    }
    if (normalized.contains('trial') ||
        normalized.contains('scenario') ||
        normalized.contains('resilience') ||
        normalized.contains('play the tape')) {
      return const CoachPromptState._(
        kind: CoachPromptKind.trialRoll,
        title: 'Practice a steady response',
        body: 'Preparation gives you real-world leverage before a hard hour hits. '
            'Review CBT tools or enter your safety playbook.',
        options: <CoachPromptOption>[
          CoachPromptOption(
            id: 'skill_worksheets',
            label: 'CBT Tools',
            action: CoachActionType.openWorksheets,
          ),
          CoachPromptOption(
            id: 'skill_meetings',
            label: 'Find a Meeting',
            action: CoachActionType.openMeetings,
          ),
        ],
      );
    }
    return none;
  }

  /// Maps a scripted intent to a prompt state. Unknown and crisis intents fall
  /// back to [none] rather than inventing a card — a crisis reply must never
  /// be buried under structured choices.
  static CoachPromptState forIntent(CoachIntent intent) {
    switch (intent) {
      case CoachIntent.urge:
        return const CoachPromptState._(
          kind: CoachPromptKind.cravingCheckIn,
          title: 'Urge check-in',
          body: 'Name it, breathe, and choose one small next step. You do not '
              'have to act on an urge.',
          options: <CoachPromptOption>[
            CoachPromptOption(
              id: 'urge_surf',
              label: 'Open Urge Surf',
              action: CoachActionType.openCravingSurf,
            ),
            CoachPromptOption(
              id: 'ground',
              label: 'Log grounding',
              action: CoachActionType.logGrounding,
            ),
          ],
        );
      case CoachIntent.checkIn:
        return const CoachPromptState._(
          kind: CoachPromptKind.choiceSet,
          title: 'Check-in',
          body: 'A short, honest check-in is enough. No perfect answers.',
          options: <CoachPromptOption>[
            CoachPromptOption(
              id: 'start_check_in',
              label: 'Start check-in',
              action: CoachActionType.suggestCheckIn,
            ),
          ],
        );
      case CoachIntent.walk:
        return const CoachPromptState._(
          kind: CoachPromptKind.choiceSet,
          title: 'Movement',
          body: 'Small movement counts. Log it when you are ready — no step '
              'counter required.',
          options: <CoachPromptOption>[
            CoachPromptOption(
              id: 'log_walk',
              label: 'Log a walk',
              action: CoachActionType.suggestWalk,
            ),
          ],
        );
      case CoachIntent.gratitude:
        return const CoachPromptState._(
          kind: CoachPromptKind.journalPrompt,
          title: 'One gratitude',
          body: 'Write one specific person, moment, or quiet win worth keeping '
              'offline on this device.',
        );
      case CoachIntent.crisis:
      case CoachIntent.appHelpPet:
      case CoachIntent.appHelpSos:
      case CoachIntent.appHelpDresser:
      case CoachIntent.greeting:
      case CoachIntent.unknown:
        return none;
    }
  }
}
```

### 3.3 `lib/widgets/coach_prompt_card.dart`

```dart
// lib/widgets/coach_prompt_card.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter/material.dart';

import '../features/coach/domain/coach_prompt_state.dart';
import '../services/recovery_coach_service.dart' show CoachActionType;
import 'app_primitives.dart' show AppCard;

class CoachPromptCard extends StatelessWidget {
  final CoachPromptState state;
  final ValueChanged<CoachActionType> onAction;

  const CoachPromptCard({
    super.key,
    required this.state,
    required this.onAction,
  });

  IconData _iconForKind(CoachPromptKind kind) => switch (kind) {
        CoachPromptKind.cravingCheckIn => Icons.psychology_alt_outlined,
        CoachPromptKind.urgeSurfing => Icons.waves,
        CoachPromptKind.trialRoll => Icons.explore_outlined,
        CoachPromptKind.journalPrompt => Icons.menu_book_outlined,
        CoachPromptKind.choiceSet => Icons.check_circle_outline,
        CoachPromptKind.plain => Icons.chat_bubble_outline,
      };

  @override
  Widget build(BuildContext context) {
    if (state.isPlain) {
      return const SizedBox.shrink();
    }
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                _iconForKind(state.kind),
                size: 18,
                color: scheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  state.title,
                  style: textTheme.titleSmall?.copyWith(color: scheme.onSurface),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            state.body,
            style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          if (state.options.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final option in state.options)
                  FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      tapTargetSize: MaterialTapTargetSize.padded,
                    ),
                    onPressed: () => onAction(option.action),
                    child: Text(option.label),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
```

### 3.4 `test/rea_phase1_audio_and_coach_test.dart`

```dart
// test/rea_phase1_audio_and_coach_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recovery_for_all/features/coach/domain/coach_prompt_state.dart';
import 'package:recovery_for_all/services/feedback_service.dart';
import 'package:recovery_for_all/services/recovery_coach_service.dart';
import 'package:recovery_for_all/widgets/coach_prompt_card.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FeedbackService.debugResetPool();
  });

  tearDown(() {
    FeedbackService.debugResetPool();
  });

  group('Phase 1 — 3-slot SFX pool', () {
    test('cycles cleanly across all 3 pool slots on rapid overlapping cues',
        () async {
      final played = <({int slot, String asset})>[];
      FeedbackService.debugPlayHook = (slot, asset) async {
        played.add((slot: slot, asset: asset));
      };

      await FeedbackService.reward();
      await FeedbackService.battleHit();
      await FeedbackService.codexScan();
      await FeedbackService.claritySurge();
      await FeedbackService.star();

      expect(played.length, 5);
      expect(played.map((e) => e.slot).toList(), <int>[0, 1, 2, 0, 1]);
      expect(played[2].asset, FeedbackService.assetFor(FeedbackSound.scan));
      expect(played[3].asset, FeedbackService.assetFor(FeedbackSound.surge));
    });

    test('suppresses all pool slots when soundEnabled is false', () async {
      await FeedbackService.setSound(false);
      var callCount = 0;
      FeedbackService.debugPlayHook = (_, _) async {
        callCount++;
      };

      await FeedbackService.reward();
      await FeedbackService.milestone();
      await FeedbackService.codexScan();

      expect(callCount, 0);
    });

    test('maps every FeedbackSound to a concrete wav asset path', () {
      for (final sound in FeedbackSound.values) {
        final asset = FeedbackService.assetFor(sound);
        expect(asset, startsWith('sounds/'));
        expect(asset, endsWith('.wav'));
      }
    });
  });

  group('Phase 1 — CoachPromptState completion & card layout', () {
    test('forSkillContext hydrates urgeSurfing & trialRoll and blocks crisis',
        () {
      expect(
        CoachPromptState.forSkillContext('crisis_help').isPlain,
        isTrue,
      );
      expect(
        CoachPromptState.forSkillContext('overdose rescue').isPlain,
        isTrue,
      );

      final surf = CoachPromptState.forSkillContext('urge_surf wave');
      expect(surf.kind, CoachPromptKind.urgeSurfing);
      expect(
        surf.options.map((o) => o.action),
        contains(CoachActionType.openCravingSurf),
      );

      final roll = CoachPromptState.forSkillContext('resilience trial');
      expect(roll.kind, CoachPromptKind.trialRoll);
      expect(
        roll.options.map((o) => o.action),
        contains(CoachActionType.openWorksheets),
      );
    });

    for (final scale in <double>[1.0, 2.0]) {
      testWidgets('renders urgeSurfing card without overflow at ${scale}x',
          (tester) async {
        final state = CoachPromptState.forSkillContext('urge_surf');
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: const Size(320, 640),
                textScaler: TextScaler.linear(scale),
              ),
              child: Scaffold(
                body: SingleChildScrollView(
                  child: CoachPromptCard(
                    state: state,
                    onAction: (_) {},
                  ),
                ),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.text('Ride the 15-minute urge wave'), findsOneWidget);
      });
    }
  });
}
```

---

## 4. Phase 1 Self-Check Before Advancing

- Zero `Color(0x...)`, `Colors.white`, `Colors.black`, or `disableAnimations` added.
- `test/coach_prompt_state_test.dart` and `test/coach_prompt_card_test.dart` remain green.
- Wait to run tests until all Phases are implemented (or if executing Phase 1 standalone, run the end-of-plan gate batch once after all file edits are complete).
