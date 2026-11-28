// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// test/coach_prompt_card_test.dart
//
// RP-01 rendering contract. Fixed-aspect pinned layouts in this repo have
// overflowed before, so the card is exercised at three text scales on a
// 320dp surface rather than only at the default scale.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/features/coach/domain/coach_prompt_state.dart';
import 'package:recovery_for_all/services/recovery_coach_service.dart';
import 'package:recovery_for_all/widgets/coach_prompt_card.dart';

Widget _card(
  CoachPromptState state,
  ValueChanged<CoachActionType> onAction,
  double scale,
) {
  return MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(
        size: const Size(320, 640),
        textScaler: TextScaler.linear(scale),
      ),
      child: Scaffold(
        body: Center(
          child: SingleChildScrollView(
            child: CoachPromptCard(state: state, onAction: onAction),
          ),
        ),
      ),
    ),
  );
}

void main() {
  for (final scale in <double>[1.0, 1.5, 2.0]) {
    testWidgets('urge card renders on a 320dp surface at ${scale}x text',
        (tester) async {
      await tester.pumpWidget(
        _card(CoachPromptState.forIntent(CoachIntent.urge), (_) {}, scale),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Urge check-in'), findsOneWidget);
      expect(find.text('Open Urge Surf'), findsOneWidget);
      expect(find.text('Log grounding'), findsOneWidget);
    });
  }

  testWidgets('a typed option dispatches exactly one action', (tester) async {
    final actions = <CoachActionType>[];
    await tester.pumpWidget(
      _card(CoachPromptState.forIntent(CoachIntent.urge), actions.add, 1.0),
    );
    await tester.tap(find.text('Open Urge Surf'));
    await tester.pump();
    expect(actions, <CoachActionType>[CoachActionType.openCravingSurf]);
  });

  testWidgets('a plain prompt renders no card', (tester) async {
    await tester.pumpWidget(
      _card(CoachPromptState.none, (_) {}, 1.0),
    );
    expect(find.byType(CoachPromptCard), findsOneWidget);
    expect(find.text('Urge check-in'), findsNothing);
  });
}
