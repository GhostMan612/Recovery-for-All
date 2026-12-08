// test/flutter_test_config.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:async';

import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

/// Runs before every test file. Production code constructs
/// `SharedPreferencesAsync()` directly, and its constructor throws a
/// `StateError` when no async platform instance is registered — which, in a
/// unit test, is always, because no plugin registrant runs. Install an
/// empty in-memory instance so unseeded prefs reads behave as "no value
/// set" instead of throwing at construction; tests that need values seed
/// both stores via `setMockPrefsValues` in `prefs_test_helper.dart`.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.empty();
  await testMain();
}
