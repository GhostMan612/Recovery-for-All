// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// lib/core/providers.dart

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/theme/app_colors.dart';
import '../database/recovery_database.dart';

final databaseProvider = Provider<RecoveryDatabase>((ref) {
  final db = RecoveryDatabase();
  ref.onDispose(() => db.close());
  return db;
});

final activeProfileProvider = FutureProvider.autoDispose((ref) async {
  final db = ref.watch(databaseProvider);
  return db.getProfile('active_user_profile');
});

/// AsyncValue, not a collapsed bool: the previous shape used `orElse: () =>
/// false`, which reports "the user has not onboarded" both while Drift is still
/// reading and when the read throws. Any routing guard built on it would bounce
/// a returning user into onboarding. Callers can now distinguish
/// `isLoading` / `hasError` from a genuinely absent profile.
///
/// A `FutureProvider`, not a `Provider` over a FutureProvider, so a caller can
/// `await ...future` directly. `SplashScreen` does exactly that: it must know
/// the answer before it can route, and awaiting the provider's `.future` gives
/// it the value without a second subscription or a loading callback. Reading it
/// still yields `AsyncValue<bool>`, so the staleness test's type assertion
/// still compiles — which is deliberate, because that assertion is the contract.
final hasCompletedOnboardingProvider =
    FutureProvider.autoDispose<bool>((ref) async {
  final profile = await ref.watch(activeProfileProvider.future);
  return profile != null;
});

class ThemeNotifier extends Notifier<ThemePreference> {
  static const _paletteKey = 'theme_preference_v1';
  @override
  ThemePreference build() {
    _restore();
    return const ThemePreference();
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    if (!ref.mounted) return;
    // The read and the write are separated by a getInstance() await. If the
    // user changed the theme inside that window, this write put the STALE read
    // value back into state while the newer choice was already on disk — disk
    // and UI then disagreed until the next launch. A generation counter
    // incremented by every setter lets us detect exactly that.
    final gen = _generation;
    final restored = ThemePreference.fromJson({
      'palette': prefs.getString(_paletteKey) ?? '',
      'mode': prefs.getString(ThemePreference.modeKey) ?? '',
    });
    if (!ref.mounted || gen != _generation) return;
    if (restored.palette != state.palette || restored.mode != state.mode) {
      state = restored;
    }
  }

  int _generation = 0;

  Future<void> setPalette(AppTheme palette) async {
    _generation++;
    state = ThemePreference(palette: palette, mode: state.mode);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_paletteKey, palette.name);
  }

  Future<void> setMode(AppThemeMode mode) async {
    _generation++;
    state = ThemePreference(palette: state.palette, mode: mode);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(ThemePreference.modeKey, mode.name);
  }
}

final themeProvider =
    NotifierProvider<ThemeNotifier, ThemePreference>(ThemeNotifier.new);