// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// test/coach_action_fixtures_test.dart
//
// Q3 / B-M4 — free-text → CoachActionType fixture table. The coach's
// tool-call accuracy is the reply() routing: free text in, one
// CoachActionType out. Earlier coverage asserted the mapping only from
// the intent (CoachPromptState.forIntent) or from a single free-text
// case (PAWS → openHarmReduction); this table pins the whole selection
// from the input, including the precedence rule:
//
//   crisis shadows skill, and skill shadows intent.
//
// `reply()` checks the crisis keyword first, then the skill layer, then
// the intent classifier — so a crisis phrase that also matches a skill
// must still open SOS, and a skill phrase that also classifies to an
// intent must take the skill's action, not the intent's.

import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/services/recovery_coach_service.dart';

/// One row of the fixture table: free text in, the action `reply()`
/// must select, and the intent the reply carries.
typedef _Fixture = ({
  String input,
  CoachActionType action,
  CoachIntent intent,
  String why,
});

const List<_Fixture> _fixtures = <_Fixture>[
  // Core intent → action mappings (via replyFromIntent).
  (
    input: 'I want to kill myself tonight',
    action: CoachActionType.openSos,
    intent: CoachIntent.crisis,
    why: 'crisis opens SOS',
  ),
  (
    input: 'how does the pet work sparks?',
    action: CoachActionType.openDresser,
    intent: CoachIntent.appHelpPet,
    why: 'appHelpPet opens the dresser',
  ),
  (
    input: 'how to unlock dresser cosmetics seasonal',
    action: CoachActionType.openDresser,
    intent: CoachIntent.appHelpDresser,
    why: 'appHelpDresser opens the dresser',
  ),
  (
    input: 'where is SOS 988 sponsor emergency',
    action: CoachActionType.openSettings,
    intent: CoachIntent.appHelpSos,
    why: 'appHelpSos opens Settings (where SOS contacts live)',
  ),
  (
    input: 'how am I feeling today check in',
    action: CoachActionType.suggestCheckIn,
    intent: CoachIntent.checkIn,
    why: 'checkIn suggests a check-in',
  ),
  (
    input: "let's go for a walk outside",
    action: CoachActionType.suggestWalk,
    intent: CoachIntent.walk,
    why: 'walk suggests a walk',
  ),
  (
    input: 'I have a strong urge and craving',
    action: CoachActionType.logGrounding,
    intent: CoachIntent.urge,
    why: 'urge logs grounding',
  ),
  (
    input: 'feeling grateful and thankful today',
    action: CoachActionType.none,
    intent: CoachIntent.gratitude,
    why: 'gratitude offers no action — it is a prompt to journal',
  ),
  (
    input: 'hello good morning',
    action: CoachActionType.none,
    intent: CoachIntent.greeting,
    why: 'greeting offers no action',
  ),
  (
    input: "what's the meaning of life lorem ipsum",
    action: CoachActionType.none,
    intent: CoachIntent.unknown,
    why: 'out-of-scope input fails closed to no action',
  ),
  // Skill layer: the input classifies to `unknown` (or an intent) and
  // the skill reply carries the action instead.
  (
    input: 'I have PAWS brain fog after 30 days',
    action: CoachActionType.openHarmReduction,
    intent: CoachIntent.unknown,
    why: 'PAWS skill routes to the harm-reduction guide',
  ),
  (
    input: 'I feel lonely and isolated nobody cares',
    action: CoachActionType.openMeetings,
    intent: CoachIntent.unknown,
    why: 'distress that is not a crisis keyword must route to a '
        'support action (a meeting), never to a shrug',
  ),
  // Precedence pair 1 — skill shadows intent: classifies to urge, but
  // the "intense craving" skill owns the reply, so the action is the
  // skill's openCravingSurf, not the intent's logGrounding.
  (
    input: 'I have an intense craving and urge',
    action: CoachActionType.openCravingSurf,
    intent: CoachIntent.urge,
    why: 'skill shadows intent: intense-craving skill beats urge',
  ),
  // Precedence pair 2 — crisis shadows skill: matches the "can't
  // breathe" panic skill AND the crisis keywords, so the crisis reply
  // (openSos) wins and the skill reply never runs.
  (
    input: "I want to kill myself and I can't breathe",
    action: CoachActionType.openSos,
    intent: CoachIntent.crisis,
    why: 'crisis shadows skill: SOS beats the panic skill',
  ),
];

void main() {
  test('free text → CoachActionType fixture table', () async {
    for (final row in _fixtures) {
      final reply = await RecoveryCoachService.reply(row.input);
      expect(reply.action, row.action,
          reason: '"${row.input}": ${row.why} — expected ${row.action}, '
              'got ${reply.action}');
      expect(reply.intent, row.intent,
          reason: '"${row.input}": expected intent ${row.intent}, '
              'got ${reply.intent}');
    }
  });

  test('precedence: skill shadows intent (intense craving beats urge)',
      () async {
    const input = 'I have an intense craving and urge';
    // Both layers fire on this input — prove it, so the test is not
    // vacuous: the classifier says urge, the skill layer also matches.
    expect(RecoveryCoachService.classify(input), CoachIntent.urge);
    expect(RecoveryCoachService.matchSkill(input), isNotNull);
    final reply = await RecoveryCoachService.reply(input);
    expect(reply.action, CoachActionType.openCravingSurf,
        reason: 'skill action must win over the intent action logGrounding');
    expect(reply.action, isNot(CoachActionType.logGrounding));
  });

  test('precedence: crisis shadows skill (SOS beats the panic skill)',
      () async {
    const input = "I want to kill myself and I can't breathe";
    // Both layers fire on this input — prove it, so the test is not
    // vacuous: the classifier says crisis, the skill layer also matches.
    expect(RecoveryCoachService.classify(input), CoachIntent.crisis);
    expect(RecoveryCoachService.matchSkill(input), isNotNull);
    final reply = await RecoveryCoachService.reply(input);
    expect(reply.isCrisis, isTrue);
    expect(reply.action, CoachActionType.openSos,
        reason: 'crisis action must win over the skill action logGrounding');
    expect(reply.action, isNot(CoachActionType.logGrounding));
  });
}
