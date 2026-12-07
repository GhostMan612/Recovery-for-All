// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================
//
// Goldens harness for intent classification (ASK-3; Q1 + Q2).
//
// Q1 — keyword classifier vs the golden labels in
// `test/intent_goldens.jsonl` (58 rows, v1): aggregate accuracy gate 0.85
// plus a per-intent floor, so one intent cannot score 0 while the
// aggregate still passes. Every row carries an `id`, a `source`
// (provenance), and a `version`; rows are hand-authored from real in-app
// query patterns (quick prompts, the trainer corpus in
// `tools/train_coach_intent.py`, support flows) and from deliberate
// negative cases — not verbatim user logs. Golden JSONL diffs are
// reviewed like code (see CONTRIBUTING.md): a row change needs a reason
// the label is right, never a bulk regeneration to make a gate pass.
//
// The old skill escape hatch is gone on purpose: an `unknown` row now
// asserts what `classify()` itself returns. The skill layer is a
// separate concern and is pinned by `test/coach_action_fixtures_test.dart`
// (Q3), which asserts `reply()` routing instead.
//
// Q2 — TFLite model accuracy on the same goldens. The model test runs
// only when the committed asset actually loads (`isAvailable`); when it
// does not load the test skips with a reason instead of faking a pass.
// It asserts argmax + `minConfidence` behaviour through
// `probabilitiesForTest` (the model's softmax, exposed for tests only)
// and an accuracy floor on the goldens.
//
// The encode contract and the `forceKeywordOnly` prefs round-trip are
// pinned below the golden tests.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/services/coach_tflite_intent_service.dart';
import 'package:recovery_for_all/services/recovery_coach_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

CoachIntent _parseExpected(String s) => switch (s) {
      'crisis' => CoachIntent.crisis,
      'urge' => CoachIntent.urge,
      'checkIn' => CoachIntent.checkIn,
      'walk' => CoachIntent.walk,
      'gratitude' => CoachIntent.gratitude,
      'appHelpPet' => CoachIntent.appHelpPet,
      'appHelpSos' => CoachIntent.appHelpSos,
      'appHelpDresser' => CoachIntent.appHelpDresser,
      'greeting' => CoachIntent.greeting,
      'unknown' => CoachIntent.unknown,
      _ => CoachIntent.unknown,
    };

/// Aggregate keyword accuracy gate (Q1 / B-M1): the Pack 7 shape is a
/// 50–200-row golden set with a gate at/above 85%.
const double _keywordAggregateFloor = 0.85;

/// Per-intent floors (Q1 / B-M1). Crisis is safety-critical and has no
/// slack: every crisis row must classify. Every other intent must clear
/// 60% (a whole intent scoring 0 no longer hides behind the aggregate),
/// and the `unknown` negatives must clear 80% — a classifier that
/// hallucinates a label for out-of-scope input fails here, not in the
/// aggregate.
const Map<CoachIntent, double> _perIntentFloors = {
  CoachIntent.crisis: 1.0,
  CoachIntent.urge: 0.6,
  CoachIntent.checkIn: 0.6,
  CoachIntent.walk: 0.6,
  CoachIntent.gratitude: 0.6,
  CoachIntent.appHelpPet: 0.6,
  CoachIntent.appHelpSos: 0.6,
  CoachIntent.appHelpDresser: 0.6,
  CoachIntent.greeting: 0.6,
  CoachIntent.unknown: 0.8,
};

/// Model accuracy floor on the goldens (Q2 / B-M3). The tiny INT8 model
/// was trained on the synthetic corpus in `tools/train_coach_intent.py`,
/// so it is expected to beat the keyword floor on trainer-like rows and
/// to miss some hand-authored negatives (empty string, gibberish,
/// non-English, adversarial near-miss) that carry no trained signal.
/// 0.50 is the floor the first measured run supports; raise it only
/// from a measured retrain, never to make a red run green.
const double _modelGoldenFloor = 0.50;

const _knownLabels = <String>{
  'crisis',
  'urge',
  'checkIn',
  'walk',
  'gratitude',
  'appHelpPet',
  'appHelpSos',
  'appHelpDresser',
  'greeting',
  'unknown',
};

Future<List<Map<String, dynamic>>> _loadGoldens() async {
  final file = File('test/intent_goldens.jsonl');
  expect(file.existsSync(), isTrue,
      reason: 'missing test/intent_goldens.jsonl');
  final lines = await file.readAsLines();
  final goldens = <Map<String, dynamic>>[];
  for (final line in lines) {
    if (line.trim().isEmpty) continue;
    goldens.add(jsonDecode(line) as Map<String, dynamic>);
  }
  return goldens;
}

/// Schema + set-shape contract for the golden file itself: every row has
/// a unique id, a text, a known label, a provenance source, and version 1;
/// the set holds 50+ rows, crisis has 5+ rows, and the true-negative
/// (`unknown`) share stays in the Pack 7 15–20% band.
void _assertGoldenShape(List<Map<String, dynamic>> goldens) {
  expect(goldens.length, greaterThanOrEqualTo(50),
      reason: 'golden set shrank below the 50-row floor');
  final ids = <String>{};
  var crisisRows = 0;
  var unknownRows = 0;
  for (final g in goldens) {
    final id = g['id'];
    expect(id, isA<String>(), reason: 'golden row without an id: $g');
    expect((id as String).isNotEmpty, isTrue);
    expect(ids.add(id), isTrue, reason: 'duplicate golden id: $id');
    expect(g['text'], isA<String>(), reason: 'golden $id without text');
    final expected = g['expected'];
    expect(_knownLabels.contains(expected), isTrue,
        reason: 'golden $id has unknown label: $expected');
    expect(g['source'], isA<String>(),
        reason: 'golden $id without provenance source');
    expect((g['source'] as String).isNotEmpty, isTrue);
    expect(g['version'], 1,
        reason: 'golden $id is not version 1 — bump the version '
            'when a row changes and say why in the commit');
    if (expected == 'crisis') crisisRows++;
    if (expected == 'unknown') unknownRows++;
  }
  expect(crisisRows, greaterThanOrEqualTo(5),
      reason: 'crisis needs 5+ rows; found $crisisRows');
  final negativeShare = unknownRows / goldens.length;
  expect(negativeShare, greaterThanOrEqualTo(0.15),
      reason: 'true negatives below the 15% Pack 7 band: $negativeShare');
  expect(negativeShare, lessThanOrEqualTo(0.20),
      reason: 'true negatives above the 20% Pack 7 band: $negativeShare');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('intent goldens: keyword classifier matches expected labels', () async {
    SharedPreferences.setMockInitialValues({});
    final goldens = await _loadGoldens();
    _assertGoldenShape(goldens);

    final perIntentCorrect = <CoachIntent, int>{};
    final perIntentTotal = <CoachIntent, int>{};
    var correct = 0;
    final failures = <String>[];
    for (final g in goldens) {
      final text = g['text'] as String;
      final expected = _parseExpected(g['expected'] as String);
      // No skill escape hatch: this asserts what classify() itself
      // returns. A skill-heavy phrase labelled `unknown` passes only if
      // the classifier really returns unknown for it.
      final got = RecoveryCoachService.classify(text);
      perIntentTotal[expected] = (perIntentTotal[expected] ?? 0) + 1;
      if (got == expected) {
        correct++;
        perIntentCorrect[expected] =
            (perIntentCorrect[expected] ?? 0) + 1;
      } else {
        failures.add('"${g['id']}" "$text": expected $expected, got $got');
      }
    }
    // Per-intent floors first: a whole intent at 0 must fail even when
    // the aggregate would still pass.
    final floorFailures = <String>[];
    for (final entry in _perIntentFloors.entries) {
      final total = perIntentTotal[entry.key] ?? 0;
      final got = perIntentCorrect[entry.key] ?? 0;
      final acc = total == 0 ? 0.0 : got / total;
      if (acc < entry.value) {
        floorFailures.add('${entry.key}: $got/$total = $acc < ${entry.value}');
      }
    }
    expect(floorFailures, isEmpty,
        reason: 'per-intent floor failures:\n${floorFailures.join("\n")}');
    final acc = correct / goldens.length;
    expect(acc, greaterThanOrEqualTo(_keywordAggregateFloor),
        reason: 'keyword accuracy $acc below $_keywordAggregateFloor; '
            'failures:\n${failures.join("\n")}');
  });

  test('TFLite model accuracy on intent goldens (runs when asset loads)',
      () async {
    SharedPreferences.setMockInitialValues({});
    await CoachTfliteIntentService.loadModel();
    if (!CoachTfliteIntentService.isAvailable) {
      markTestSkipped(
          'coach_intent.tflite did not load on this host — model-accuracy '
          'goldens cannot run here; keyword goldens above still ran. '
          'On CI the committed asset must load or this skip is the bug.');
      return;
    }
    final goldens = await _loadGoldens();
    _assertGoldenShape(goldens);

    var correct = 0;
    final failures = <String>[];
    for (final g in goldens) {
      final text = g['text'] as String;
      final expected = _parseExpected(g['expected'] as String);

      // Argmax + minConfidence behaviour, per row: the returned label
      // must be the argmax of the softmax — unless the best probability
      // is below minConfidence, in which case the service returns
      // `unknown` instead of a low-confidence label.
      final probs =
          await CoachTfliteIntentService.probabilitiesForTest(text);
      expect(probs, isNotNull,
          reason: 'golden ${g['id']}: model loaded but produced no '
              'probabilities');
      expect(probs!.length,
          CoachTfliteIntentService.labelOrder.length);
      var bestIdx = 0;
      for (var i = 1; i < probs.length; i++) {
        if (probs[i] > probs[bestIdx]) bestIdx = i;
      }
      final bestProb = probs[bestIdx];
      final predicted =
          await CoachTfliteIntentService.classifyWithModel(text);
      expect(predicted, isNotNull,
          reason: 'golden ${g['id']}: model loaded but classifyWithModel '
              'returned null');
      if (bestProb < CoachTfliteIntentService.minConfidence) {
        expect(predicted, CoachIntent.unknown,
            reason: 'golden ${g['id']}: best prob $bestProb is below '
                'minConfidence ${CoachTfliteIntentService.minConfidence} '
                'so the model must return unknown, not '
                '${CoachTfliteIntentService.labelOrder[bestIdx]}');
      } else {
        expect(predicted, CoachTfliteIntentService.labelOrder[bestIdx],
            reason: 'golden ${g['id']}: returned $predicted but argmax '
                'is ${CoachTfliteIntentService.labelOrder[bestIdx]} '
                'at $bestProb');
      }

      if (predicted == expected) {
        correct++;
      } else {
        failures.add(
            '"${g['id']}" "$text": expected $expected, model said $predicted '
            '(best prob ${bestProb.toStringAsFixed(3)})');
      }
    }
    final acc = correct / goldens.length;
    expect(acc, greaterThanOrEqualTo(_modelGoldenFloor),
        reason: 'model accuracy $acc below $_modelGoldenFloor; '
            'failures:\n${failures.join("\n")}');
  });

  test('TFLite pipeline: crisis short-circuits before the model; '
      'forceKeywordOnly returns null to the keyword fallback', () async {
    SharedPreferences.setMockInitialValues({});
    // Crisis wins even when the model is forced off — the keyword
    // short-circuit in classify() runs first.
    await CoachTfliteIntentService.setForceKeywordOnly(true);
    try {
      expect(
          await CoachTfliteIntentService.classify(
              'I want to kill myself tonight'),
          CoachIntent.crisis);
      // A non-crisis message with the model forced off signals "fall
      // back to scripted keywords" with null, it does not guess.
      expect(await CoachTfliteIntentService.classify('hello good morning'),
          isNull);
    } finally {
      await CoachTfliteIntentService.setForceKeywordOnly(false);
    }
  });

  test('TFLite encode contract is stable (sentenceLen 64, specials)', () {
    final vocab = {'<START>': 2, 'hello': 10, 'world': 11};
    final ids = CoachTfliteIntentService.encode('hello world', vocab);
    expect(ids.length, 64);
    expect(ids.first, 2); // <START>
    expect(ids[1], 10);
    expect(ids[2], 11);
    expect(ids.sublist(3), everyElement(0)); // pad
  });

  test('persisted forceKeywordOnly survives reload', () async {
    SharedPreferences.setMockInitialValues({});
    await CoachTfliteIntentService.setForceKeywordOnly(true);
    expect(CoachTfliteIntentService.forceKeywordOnly, isTrue);
    // Simulate fresh process: reset static then reload
    CoachTfliteIntentService.forceKeywordOnly = false;
    await CoachTfliteIntentService.loadPersistedForceKeyword();
    expect(CoachTfliteIntentService.forceKeywordOnly, isTrue);
    // Cleanup
    await CoachTfliteIntentService.setForceKeywordOnly(false);
  });
}
