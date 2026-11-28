// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// test/daily_seed_test.dart
//
// RP-02 contract. The battle reducer was already deterministic; this pins the
// missing piece — a stable daily seed — and that the salt is generated only
// once and never stored in SharedPreferences or under a signing identity.

import 'package:flutter_test/flutter_test.dart';
import 'package:recovery_for_all/features/game/domain/daily_seed.dart';

class _FakeStore implements SecureValueStore {
  final Map<String, String> values = <String, String>{};
  int writes = 0;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    writes++;
    values[key] = value;
  }
}

void main() {
  final date = DateTime(2026, 11, 28);

  test('same local day and salt produce the same seed', () {
    final morning = dailyTrialSeed(date: DateTime(2026, 11, 28, 8),
        installSalt: 'install-a');
    final evening = dailyTrialSeed(date: DateTime(2026, 11, 28, 23, 59),
        installSalt: 'install-a');
    expect(evening, morning);
  });

  test('a different day or a different salt changes the seed', () {
    final seed = dailyTrialSeed(date: date, installSalt: 'install-a');
    expect(dailyTrialSeed(date: DateTime(2026, 11, 29), installSalt: 'install-a'),
        isNot(seed));
    expect(dailyTrialSeed(date: date, installSalt: 'install-b'), isNot(seed));
  });

  test('seed is a non-negative 31-bit value', () {
    final seed = dailyTrialSeed(date: date, installSalt: 'install-a');
    expect(seed, greaterThanOrEqualTo(0));
    expect(seed, lessThan(1 << 31));
  });

  test('install salt is generated once and then reused', () async {
    final store = _FakeStore();
    final first = await loadOrCreateDailyTrialSalt(store: store);
    final second = await loadOrCreateDailyTrialSalt(store: store);

    expect(first, isNotEmpty);
    expect(second, first);
    expect(store.writes, 1);
    expect(store.values.containsKey(dailyTrialSaltKey), isTrue);
  });

  test('salt key is not a fellowship signing identity', () {
    expect(dailyTrialSaltKey.startsWith('fellowship_'), isFalse);
  });
}
