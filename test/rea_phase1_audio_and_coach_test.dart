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
