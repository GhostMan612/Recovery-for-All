// test/prefs_migration_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// P26 (x-m15): the legacy -> async prefs migration.
//
// The legacy sync API stores keys under the `flutter.` prefix while
// SharedPreferencesAsync stores them bare, so a bare API swap would orphan
// every stored setting. `main.dart` runs the official migration utility
// once at startup, gated by [prefsAsyncMigrationCompletedKey]. These tests
// prove the utility copies legacy values into the async store, marks the
// migration complete, and never overwrites newer async values on a second
// run.
//
// The legacy store is seeded directly here (not via setMockPrefsValues,
// which seeds both stores): the whole point is that the async store starts
// EMPTY, exactly as a real user's first launch after the update does.

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences/util/legacy_to_async_migration_util.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:recovery_for_all/main.dart' show prefsAsyncMigrationCompletedKey;

Future<void> _migrate() async {
  final legacy = await SharedPreferences.getInstance();
  await migrateLegacySharedPreferencesToSharedPreferencesAsyncIfNecessary(
    legacySharedPreferencesInstance: legacy,
    sharedPreferencesAsyncOptions: const SharedPreferencesOptions(),
    migrationCompletedKey: prefsAsyncMigrationCompletedKey,
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  test('legacy values are copied into the async store', () async {
    SharedPreferences.setMockInitialValues({
      'theme_mode_v1': 'dark',
      'daily_steps_v1': 42,
      'dashboard_tool_order_v1': ['b', 'a'],
      'walk_verified_v1': true,
    });
    final asyncPrefs = SharedPreferencesAsync();
    expect(await asyncPrefs.getString('theme_mode_v1'), isNull,
        reason: 'async store starts empty, as on a real first launch');

    await _migrate();

    expect(await asyncPrefs.getString('theme_mode_v1'), 'dark');
    expect(await asyncPrefs.getInt('daily_steps_v1'), 42);
    expect(
      await asyncPrefs.getStringList('dashboard_tool_order_v1'),
      ['b', 'a'],
    );
    expect(await asyncPrefs.getBool('walk_verified_v1'), isTrue);
    expect(
      await asyncPrefs.getBool(prefsAsyncMigrationCompletedKey),
      isTrue,
      reason: 'the marker records that the copy ran',
    );
    // The legacy store is left intact: the pet dual-write fallback still
    // reads it, and a second migration must not depend on it being gone.
    expect(
      (await SharedPreferences.getInstance()).getString('theme_mode_v1'),
      'dark',
    );
  });

  test('a second run does not overwrite newer async values', () async {
    SharedPreferences.setMockInitialValues({'theme_mode_v1': 'dark'});
    final asyncPrefs = SharedPreferencesAsync();
    await _migrate();
    expect(await asyncPrefs.getString('theme_mode_v1'), 'dark');

    // The user changes the setting after migrating; the legacy value is
    // now stale.
    await asyncPrefs.setString('theme_mode_v1', 'light');

    await _migrate();

    expect(await asyncPrefs.getString('theme_mode_v1'), 'light',
        reason: 'the completed marker short-circuits the copy');
  });

  test('migration with no legacy values still marks itself complete', () async {
    final asyncPrefs = SharedPreferencesAsync();
    await _migrate();
    expect(
      await asyncPrefs.getBool(prefsAsyncMigrationCompletedKey),
      isTrue,
    );
  });
}
