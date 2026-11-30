// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// test/ambient_audio_service_test.dart
//
// The calm loop is opt-in only and must exist as a bundled local asset.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/services/ambient_audio_service.dart';

void main() {
  test('ambience is not playing until the user opts in', () {
    expect(AmbientAudioService.isPlaying, isFalse);
    expect(AmbientAudioService.defaultVolume, lessThanOrEqualTo(0.5));
  });

  test('calm loop ships as a bounded local WAV', () {
    expect(AmbientAudioService.asset, 'sounds/ambient_calm.wav');
    final file = File('assets/${AmbientAudioService.asset}');
    expect(file.existsSync(), isTrue);
    final bytes = file.readAsBytesSync();
    expect(bytes.length, greaterThan(44));
    expect(bytes.length, lessThan(2 * 1024 * 1024));
    expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF');
    expect(String.fromCharCodes(bytes.sublist(8, 12)), 'WAVE');
  });
}
