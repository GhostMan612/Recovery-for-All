// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// test/coach_prompt_state_test.dart
//
// RP-01 contract. The mapping is fail-closed: crisis and non-scripted intents
// must never produce a structured card that could bury the SOS path.

import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/features/coach/domain/coach_prompt_state.dart';
import 'package:recovery_for_all/services/recovery_coach_service.dart';

void main() {
  test('crisis and non-scripted intents fail closed to plain', () {
    for (final intent in <CoachIntent>[
      CoachIntent.crisis,
      CoachIntent.greeting,
      CoachIntent.unknown,
      CoachIntent.appHelpSos,
      CoachIntent.appHelpPet,
      CoachIntent.appHelpDresser,
    ]) {
      final state = CoachPromptState.forIntent(intent);
      expect(state.isPlain, isTrue, reason: '$intent must not emit a card');
      expect(state.options, isEmpty);
    }
  });

  test('urge maps to a typed check-in with two safe actions', () {
    final state = CoachPromptState.forIntent(CoachIntent.urge);
    expect(state.kind, CoachPromptKind.cravingCheckIn);
    expect(state.title, isNotEmpty);
    expect(state.body, isNotEmpty);
    expect(
      state.options.map((option) => option.action),
      containsAll(<CoachActionType>[
        CoachActionType.openCravingSurf,
        CoachActionType.logGrounding,
      ]),
    );
    expect(
      state.options.every((option) => option.action != CoachActionType.none),
      isTrue,
    );
  });

  test('check-in, walk and gratitude map to their existing actions', () {
    final checkIn = CoachPromptState.forIntent(CoachIntent.checkIn);
    expect(checkIn.kind, CoachPromptKind.choiceSet);
    expect(checkIn.options.single.action, CoachActionType.suggestCheckIn);

    final walk = CoachPromptState.forIntent(CoachIntent.walk);
    expect(walk.kind, CoachPromptKind.choiceSet);
    expect(walk.options.single.action, CoachActionType.suggestWalk);

    final gratitude = CoachPromptState.forIntent(CoachIntent.gratitude);
    expect(gratitude.kind, CoachPromptKind.journalPrompt);
    expect(gratitude.options, isEmpty);
  });

  test('scripted replies carry a prompt; a crisis reply never does', () async {
    final urge = await RecoveryCoachService.replyFromIntent(CoachIntent.urge);
    expect(urge.prompt.kind, CoachPromptKind.cravingCheckIn);

    final crisis = await RecoveryCoachService.replyFromIntent(CoachIntent.crisis);
    expect(crisis.isCrisis, isTrue);
    expect(crisis.prompt.isPlain, isTrue);
  });

  test('existing action and actionLabel fields are preserved', () async {
    final urge = await RecoveryCoachService.replyFromIntent(CoachIntent.urge);
    expect(urge.action, CoachActionType.logGrounding);
    expect(urge.actionLabel, 'Log grounding');
  });
}
