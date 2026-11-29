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
