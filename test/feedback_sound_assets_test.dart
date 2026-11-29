// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// test/feedback_sound_assets_test.dart
//
// Pins the complete cue -> asset map and proves every mapped WAV ships.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/services/feedback_service.dart';

void main() {
  const expected = <FeedbackSound, String>{
    FeedbackSound.spark: 'sounds/spark.wav',
    FeedbackSound.milestone: 'sounds/milestone.wav',
    FeedbackSound.star: 'sounds/star.wav',
    FeedbackSound.hit: 'sounds/hit.wav',
    FeedbackSound.shield: 'sounds/shield.wav',
    FeedbackSound.heal: 'sounds/heal.wav',
    FeedbackSound.defeat: 'sounds/defeat.wav',
    FeedbackSound.petHatch: 'sounds/pet_hatch.wav',
    FeedbackSound.dresserEquip: 'sounds/dresser_equip.wav',
    // Phase 1 deliberately reuses committed cues for the new scan/surge hooks.
    FeedbackSound.scan: 'sounds/star.wav',
    FeedbackSound.surge: 'sounds/milestone.wav',
  };

  test('every FeedbackSound maps to a bundled WAV', () {
    expect(FeedbackSound.values.length, expected.length);
    final paths = <String>{};
    const reusable = <FeedbackSound>{FeedbackSound.scan, FeedbackSound.surge};
    for (final cue in FeedbackSound.values) {
      final path = FeedbackService.assetFor(cue);
      expect(path, expected[cue], reason: 'cue $cue changed asset mapping');
      if (!reusable.contains(cue)) {
        expect(paths.add(path), isTrue, reason: 'duplicate asset $path');
      }

      final file = File('assets/$path');
      expect(file.existsSync(), isTrue, reason: 'missing asset $path');
      final bytes = file.readAsBytesSync();
      expect(bytes.length, greaterThan(44), reason: 'empty WAV $path');
      expect(bytes.length, lessThan(300 * 1024), reason: 'oversized WAV $path');
      expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF');
      expect(String.fromCharCodes(bytes.sublist(8, 12)), 'WAVE');
    }
  });
}
