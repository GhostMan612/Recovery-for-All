// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// test/dashboard_providers_test.dart
//
// Phase 7 gate: state extracted from the dashboard widget must be independently
// testable AND behaviour-preserving. These tests pin the two things that were
// easy to get wrong in the move:
//   * ordering/hiding semantics, including "a new card is never hidden by a
//     stale preference", and
//   * persistence round-trips through the existing key names, because a key
//     rename would silently reset every existing user's layout.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recovery_for_all/core/dashboard_providers.dart';
import 'prefs_test_helper.dart';

ProviderContainer _container() {
  final c = ProviderContainer();
  addTearDown(c.dispose);
  return c;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DashboardLayout.ordered', () {
    final cards = ['a', 'b', 'c', 'd'];

    test('returns build order when no preference is stored', () {
      const layout = DashboardLayout();
      expect(layout.ordered(cards, (c) => c, const [], const {}), cards);
    });

    test('applies a stored order', () {
      const layout = DashboardLayout();
      expect(
        layout.ordered(cards, (c) => c, ['c', 'a'], const {}),
        ['c', 'a', 'b', 'd'],
      );
    });

    test('hides cards in the hidden set', () {
      const layout = DashboardLayout();
      expect(
        layout.ordered(cards, (c) => c, const [], {'b', 'd'}),
        ['a', 'c'],
      );
    });

    test('drops ids that no longer exist, and never hides a new card',
        () {
      // 'zz' was removed from the app; 'd' is brand new and unlisted.
      const layout = DashboardLayout();
      final result = layout.ordered(cards, (c) => c, ['c', 'zz'], const {'a'});
      expect(result, ['c', 'b', 'd'],
          reason: 'unknown ids drop, new cards still appear');
    });
  });

  group('DashboardLayoutNotifier persistence', () {
    setUp(() => setMockPrefsValues({}));
    tearDown(() => setMockPrefsValues({}));

    test('saveToolOrder round-trips under the pre-existing key', () async {
      final c = _container();
      await c.read(dashboardLayoutProvider.notifier).saveToolOrder(
            ['b', 'a'],
            {'z'},
          );
      final prefs = SharedPreferencesAsync();
      expect(await prefs.getStringList('dashboard_tool_order_v1'), ['b', 'a']);
      expect(await prefs.getStringList('dashboard_hidden_tools_v1'), ['z']);
    });

    test('restores a previously saved layout', () async {
      setMockPrefsValues({
        'dashboard_tool_order_v1': <String>['b', 'a'],
        'dashboard_hidden_library_v1': <String>['q'],
      });
      final c = _container();
      await Future<void>.delayed(Duration.zero);
      c.read(dashboardLayoutProvider);
      await Future<void>.delayed(Duration.zero);
      final s = c.read(dashboardLayoutProvider);
      expect(s.toolOrder, ['b', 'a']);
      expect(s.hiddenLibrary, {'q'});
    });

    test('resetAll clears persisted layout', () async {
      final c = _container();
      await c.read(dashboardLayoutProvider.notifier)
          .saveLibraryOrder(['x'], {'y'});
      await c.read(dashboardLayoutProvider.notifier).resetAll();
      final s = c.read(dashboardLayoutProvider);
      expect(s.libraryOrder, isEmpty);
      expect(s.hiddenLibrary, isEmpty);
    });
  });

  group('MeetingRadiusNotifier', () {
    setUp(() => setMockPrefsValues({}));
    tearDown(() => setMockPrefsValues({}));

    test('defaults to enforcing the radius with no cached fix', () {
      final c = _container();
      final s = c.read(meetingRadiusProvider);
      expect(s.enforce, isTrue);
      expect(s.hasFix, isFalse);
    });

    test('restores a cached fix and the stored enforce flag', () async {
      setMockPrefsValues({
        'last_known_location_lat_v1': 44.9778,
        'last_known_location_lng_v1': -93.2650,
        'last_known_location_time_v1': 123,
        'dashboard_enforce_radius_v1': false,
      });
      final c = _container();
      c.read(meetingRadiusProvider);
      await Future<void>.delayed(Duration.zero);
      final s = c.read(meetingRadiusProvider);
      expect(s.lat, 44.9778);
      expect(s.lng, -93.2650);
      expect(s.cachedAtMs, 123);
      expect(s.enforce, isFalse);
      expect(s.hasFix, isTrue);
    });

    test('setEnforce toggles without losing the cached fix', () async {
      setMockPrefsValues({
        'last_known_location_lat_v1': 44.9,
        'last_known_location_lng_v1': -93.2,
      });
      final c = _container();
      c.read(meetingRadiusProvider);
      await Future<void>.delayed(Duration.zero);
      await c.read(meetingRadiusProvider.notifier).setEnforce(false);
      final s = c.read(meetingRadiusProvider);
      expect(s.enforce, isFalse);
      expect(s.hasFix, isTrue, reason: 'toggling must not discard the fix');
      final prefs = SharedPreferencesAsync();
      expect(await prefs.getBool('dashboard_enforce_radius_v1'), isFalse);
    });
  });

  group('DailyPledgeNotifier', () {
    setUp(() => setMockPrefsValues({}));
    tearDown(() => setMockPrefsValues({}));

    test('starts unpledged and persists today on mark', () async {
      // Q14/C-m3: freeze the clock so the expected date string is a
      // literal, not derived from the wall clock in the test itself.
      DailyPledgeNotifier.clockForTesting =
          () => DateTime.utc(2026, 12, 4, 12, 0);
      addTearDown(DailyPledgeNotifier.resetClockForTesting);
      final c = _container();
      expect(c.read(dailyPledgeProvider), isFalse);
      await c.read(dailyPledgeProvider.notifier).markPledged();
      expect(c.read(dailyPledgeProvider), isTrue);
      final prefs = SharedPreferencesAsync();
      expect(
        await prefs.getString('daily_pledge_date'),
        '2026-12-04',
      );
    });

    test('a stale date does not count as pledged', () async {
      setMockPrefsValues({'daily_pledge_date': '1999-01-01'});
      final c = _container();
      c.read(dailyPledgeProvider);
      await Future<void>.delayed(Duration.zero);
      expect(c.read(dailyPledgeProvider), isFalse);
    });
  });

  group('DashboardDataState', () {
    test('username falls back to Friend when unset or blank', () {
      expect(const DashboardDataState().username, 'Friend');
      expect(
        const DashboardDataState().copyWith().username,
        'Friend',
      );
    });

    test('decodeList tolerates null, empty, and malformed JSON', () {
      expect(DashboardDataState.decodeList(null), isEmpty);
      expect(DashboardDataState.decodeList(''), isEmpty);
      expect(DashboardDataState.decodeList('{not json'), isEmpty);
      expect(DashboardDataState.decodeList('[1,2]'), ['1', '2']);
    });

    test('a malformed profile list degrades to empty, never throws', () {
      // The dashboard must still render if the stored profile is corrupt.
      expect(DashboardDataState.decodeList('oops'), isEmpty);
    });

    test('copyWith keeps prior values when a field is omitted', () {
      const first = DashboardDataState(loading: false);
      final second = first.copyWith();
      expect(second.loading, isFalse);
      expect(second.profile, isNull);
    });

    test('loading starts true and is cleared by copyWith', () {
      expect(const DashboardDataState().loading, isTrue);
      expect(const DashboardDataState().copyWith(loading: false).loading,
          isFalse);
    });
  });

  group('SkyNameNotifier', () {
    setUp(() => setMockPrefsValues({}));
    tearDown(() => setMockPrefsValues({}));

    test('restores and updates the saved sky name', () async {
      setMockPrefsValues(
          {'constellation_sky_name_v1': 'Old Sky'});
      final c = _container();
      c.read(skyNameProvider);
      await Future<void>.delayed(Duration.zero);
      expect(c.read(skyNameProvider), 'Old Sky');
      await c.read(skyNameProvider.notifier).setName('New Sky');
      expect(c.read(skyNameProvider), 'New Sky');
      final prefs = SharedPreferencesAsync();
      expect(await prefs.getString('constellation_sky_name_v1'), 'New Sky');
    });
  });
}
