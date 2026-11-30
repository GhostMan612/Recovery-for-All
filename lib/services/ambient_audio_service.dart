// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// lib/services/ambient_audio_service.dart
//
// Optional, consent-gated calm ambience loop. The WAV is a bundled local asset
// (generated offline by Toxic Creationz Studio's stem worker + the vault audio
// master). There is NO network path and NO autoplay: audio starts only when the
// user explicitly switches it on in Settings, and stops when they switch it off
// or leave Settings. State is session-only on purpose — a persisted "on" would
// make the next launch play sound the user did not ask for at that moment.

import 'package:audioplayers/audioplayers.dart';

class AmbientAudioService {
  static const String asset = 'sounds/ambient_calm.wav';
  static const double defaultVolume = 0.35;

  static final AudioPlayer _player = AudioPlayer();

  static bool _playing = false;
  static bool get isPlaying => _playing;

  /// Start the bundled calm loop. Idempotent; never throws into the caller.
  static Future<bool> start() async {
    if (_playing) return true;
    try {
      await _player.setReleaseMode(ReleaseMode.loop);
      await _player.setVolume(defaultVolume);
      await _player.play(AssetSource(asset));
      _playing = true;
      return true;
    } catch (_) {
      _playing = false;
      return false;
    }
  }

  /// Stop the loop. Safe to call when not playing or after the player is gone.
  static Future<void> stop() async {
    _playing = false;
    try {
      await _player.stop();
    } catch (_) {
      // Audio garnish — never a blocker.
    }
  }

  static Future<bool> setEnabled(bool enabled) async {
    if (enabled) return start();
    await stop();
    return false;
  }
}
