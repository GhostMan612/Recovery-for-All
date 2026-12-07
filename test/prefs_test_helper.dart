// test/prefs_test_helper.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

/// Seeds the prefs stores tests read through, with the same values in both.
///
/// Production code reads through [SharedPreferencesAsync] everywhere except
/// the pet dual-write fallback (`RecoveryPetService._savePet` + the
/// `ensureHatched` mirror read), which deliberately still uses the legacy
/// sync API. The two APIs do NOT share an in-memory store in tests: the
/// legacy API reads `SharedPreferencesStorePlatform` (seeded by
/// `SharedPreferences.setMockInitialValues`, keys stored under the `flutter.`
/// prefix) while the async API reads `SharedPreferencesAsyncPlatform`
/// (keys stored bare). Seeding only one store would make a test see
/// different values depending on which API the code under test uses, so
/// every `setMockInitialValues` call site goes through here instead, and
/// both stores get the identical map.
///
/// On device the two APIs share the same platform storage, so this dual
/// seeding is a test-only concern. See P26 (x-m15) and `main.dart`
/// `_migratePrefsToAsync` for the production side of the same split.
void setMockPrefsValues(Map<String, Object> values) {
  SharedPreferences.setMockInitialValues(values);
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.withData(values);
}
