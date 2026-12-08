// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// lib/core/dashboard_providers.dart
//
// Phase 7 — dashboard state ownership.
//
// The dashboard used to hold every one of these fields as local State. They are
// persisted user preferences, so they belong to a notifier: that gives them one
// owner, makes them independently testable, and keeps the widget responsible
// only for presentation and navigation.
//
// Ephemeral interaction state (edit mode, tap-debounce timestamps) deliberately
// stays local to the widget — it is meaningless anywhere else.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../database/recovery_database.dart';
import '../services/raid_service.dart';
import '../services/recovery_pet_service.dart';
import 'clock.dart';
import 'meeting_radius_logic.dart' show MeetingRadiusPrefs;
import 'providers.dart' show databaseProvider;

/// Alias so this file names the keys the same way it names its own state.
class MeetingRadiusKeys {
  MeetingRadiusKeys._();
  static const String lat = MeetingRadiusPrefs.latKey;
  static const String lng = MeetingRadiusPrefs.lngKey;
  static const String time = MeetingRadiusPrefs.timeKey;
  static const String enforce = MeetingRadiusPrefs.enforceKey;
  static const String radiusMiles = MeetingRadiusPrefs.radiusMilesKey;
}

/// The shell's primary destinations.
///
/// Phase 9 promotes the app from a 2-tab shell to four. This enum is the
/// single source of truth for both the destination list and the selected
/// index, so the `NavigationBar` and any back handling cannot disagree about
/// what "index 2" means.
enum DashboardDestination {
  path('Path', Icons.home_outlined, Icons.home),
  companion('Companion', Icons.pets_outlined, Icons.pets),
  library('Library', Icons.menu_book_outlined, Icons.menu_book),
  profile('Profile', Icons.person_outline, Icons.person);

  const DashboardDestination(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;

  /// The destination Android back should return to when it is invoked from
  /// anywhere else. Deliberately [path]: it is the recovery journey, and it
  /// is the first thing a returning user should land on.
  static const DashboardDestination backTarget = DashboardDestination.path;
}

/// Ordering + visibility of the dashboard's tool and library cards.
class DashboardLayout {
  final List<String> toolOrder;
  final List<String> libraryOrder;
  final Set<String> hiddenTools;
  final Set<String> hiddenLibrary;

  const DashboardLayout({
    this.toolOrder = const [],
    this.libraryOrder = const [],
    this.hiddenTools = const {},
    this.hiddenLibrary = const {},
  });

  DashboardLayout copyWith({
    List<String>? toolOrder,
    List<String>? libraryOrder,
    Set<String>? hiddenTools,
    Set<String>? hiddenLibrary,
  }) {
    return DashboardLayout(
      toolOrder: toolOrder ?? this.toolOrder,
      libraryOrder: libraryOrder ?? this.libraryOrder,
      hiddenTools: hiddenTools ?? this.hiddenTools,
      hiddenLibrary: hiddenLibrary ?? this.hiddenLibrary,
    );
  }

  /// Applies a saved order to a freshly built card list. Unknown ids are
  /// dropped, and cards the user has never seen append in build order, so a
  /// newly shipped card is never hidden by a stale preference.
  List<T> ordered<T>(List<T> cards, String Function(T) labelOf, List<String> order,
      Set<String> hidden) {
    final visible = cards.where((c) => !hidden.contains(labelOf(c))).toList();
    if (order.isEmpty) return visible;
    final byLabel = {for (final c in visible) labelOf(c): c};
    final result = <T>[];
    for (final id in order) {
      final card = byLabel.remove(id);
      if (card != null) result.add(card);
    }
    result.addAll(byLabel.values);
    return result;
  }
}

List<String> _stringList(Object? value) {
  if (value is! List) return const <String>[];
  return value.map((e) => e.toString()).toList();
}

class DashboardLayoutNotifier extends Notifier<DashboardLayout> {
  static const String toolOrderKey = 'dashboard_tool_order_v1';
  static const String libraryOrderKey = 'dashboard_library_order_v1';
  static const String hiddenToolsKey = 'dashboard_hidden_tools_v1';
  static const String hiddenLibraryKey = 'dashboard_hidden_library_v1';

  @override
  DashboardLayout build() {
    _restore();
    return const DashboardLayout();
  }

  Future<void> _restore() async {
    final prefs = SharedPreferencesAsync();
    if (!ref.mounted) return;
    // One getAll() snapshot, not four sequential awaits: the awaits could
    // straddle a save/reset and restore a torn mix — the resetAll test
    // caught it, with the restore re-applying the pre-reset order after
    // resetAll had cleared it. The sync API read all four in one block;
    // getAll() is the async equivalent.
    final all = await prefs.getAll();
    final restored = DashboardLayout(
      toolOrder: _stringList(all[toolOrderKey]),
      libraryOrder: _stringList(all[libraryOrderKey]),
      hiddenTools: _stringList(all[hiddenToolsKey]).toSet(),
      hiddenLibrary: _stringList(all[hiddenLibraryKey]).toSet(),
    );
    if (restored.toolOrder.isNotEmpty ||
        restored.libraryOrder.isNotEmpty ||
        restored.hiddenTools.isNotEmpty ||
        restored.hiddenLibrary.isNotEmpty) {
      state = restored;
    }
  }

  Future<void> saveToolOrder(List<String> order, Set<String> hidden) async {
    state = state.copyWith(toolOrder: order, hiddenTools: hidden);
    final prefs = SharedPreferencesAsync();
    await prefs.setStringList(toolOrderKey, order);
    await prefs.setStringList(hiddenToolsKey, hidden.toList());
  }

  Future<void> saveLibraryOrder(List<String> order, Set<String> hidden) async {
    state = state.copyWith(libraryOrder: order, hiddenLibrary: hidden);
    final prefs = SharedPreferencesAsync();
    await prefs.setStringList(libraryOrderKey, order);
    await prefs.setStringList(hiddenLibraryKey, hidden.toList());
  }

  Future<void> resetAll() async {
    state = const DashboardLayout();
    final prefs = SharedPreferencesAsync();
    await prefs.remove(toolOrderKey);
    await prefs.remove(libraryOrderKey);
    await prefs.remove(hiddenToolsKey);
    await prefs.remove(hiddenLibraryKey);
  }
}

final dashboardLayoutProvider =
    NotifierProvider<DashboardLayoutNotifier, DashboardLayout>(
        DashboardLayoutNotifier.new);

/// Last known device location plus the user's radius-filter preference.
class MeetingRadiusState {
  final double? lat;
  final double? lng;
  final int? cachedAtMs;
  final bool enforce;

  /// Search radius in MILES, shared with the meeting map so both surfaces
  /// describe the same search. Defaults to 2 mi.
  final double radiusMiles;

  const MeetingRadiusState({
    this.lat,
    this.lng,
    this.cachedAtMs,
    this.enforce = true,
    this.radiusMiles = MeetingRadiusPrefs.defaultRadiusMiles,
  });

  bool get hasFix => lat != null && lng != null;

  MeetingRadiusState copyWith({
    double? lat,
    double? lng,
    int? cachedAtMs,
    bool? enforce,
    double? radiusMiles,
  }) {
    return MeetingRadiusState(
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      cachedAtMs: cachedAtMs ?? this.cachedAtMs,
      enforce: enforce ?? this.enforce,
      radiusMiles: radiusMiles ?? this.radiusMiles,
    );
  }
}

class MeetingRadiusNotifier extends Notifier<MeetingRadiusState> {
  @override
  MeetingRadiusState build() {
    _restore();
    return const MeetingRadiusState();
  }

  Future<void> _restore() async {
    final prefs = SharedPreferencesAsync();
    if (!ref.mounted) return;
    // One getAll() snapshot: five sequential awaits could straddle a
    // setFix/setEnforce and restore a torn mix (same class as the
    // DashboardLayoutNotifier restore race — see there).
    final all = await prefs.getAll();
    final restored = MeetingRadiusState(
      lat: all[MeetingRadiusKeys.lat] as double?,
      lng: all[MeetingRadiusKeys.lng] as double?,
      cachedAtMs: all[MeetingRadiusKeys.time] as int?,
      enforce: all[MeetingRadiusKeys.enforce] as bool? ?? true,
      radiusMiles: MeetingRadiusPrefs.sanitizeRadiusMiles(
        all[MeetingRadiusKeys.radiusMiles] as double?,
      ),
    );
    // Gate on having *anything worth restoring*. The old condition
    // (`hasFix || !enforce`) discarded the whole object — including the user's
    // chosen radius — whenever there was no location fix AND filtering was on.
    // That is the state of every fresh install and of every user who declined
    // location permission, so a 25-mile radius set on the map read back as the
    // 2-mile default for the whole session.
    final radiusChanged =
        restored.radiusMiles != MeetingRadiusPrefs.defaultRadiusMiles;
    if (restored.hasFix || !restored.enforce || radiusChanged) {
      state = restored;
    }
  }

  /// Record a fresh location fix. `MeetingRadiusLogic.cacheLocation` writes
  /// prefs directly, so the notifier kept serving its app-start value (usually
  /// no fix at all) for the rest of the session and the meeting card silently
  /// showed statewide results with no tier label. One owner, one value.
  Future<void> setFix(double lat, double lng, int atMs) async {
    final prefs = SharedPreferencesAsync();
    await prefs.setDouble(MeetingRadiusPrefs.latKey, lat);
    await prefs.setDouble(MeetingRadiusPrefs.lngKey, lng);
    await prefs.setInt(MeetingRadiusPrefs.timeKey, atMs);
    if (!ref.mounted) return;
    state = state.copyWith(lat: lat, lng: lng, cachedAtMs: atMs);
  }

  Future<void> setEnforce(bool value) async {
    state = state.copyWith(enforce: value);
    final prefs = SharedPreferencesAsync();
    await prefs.setBool(MeetingRadiusKeys.enforce, value);
  }

  /// Single owner for the search radius. The meeting map calls this on every
  /// slider change, and the dashboard reads [MeetingRadiusState.radiusMiles],
  /// so the two can no longer disagree.
  Future<void> setRadiusMiles(double miles) async {
    final safe = MeetingRadiusPrefs.sanitizeRadiusMiles(miles);
    if (safe == state.radiusMiles) return;
    state = state.copyWith(radiusMiles: safe);
    final prefs = SharedPreferencesAsync();
    await prefs.setDouble(MeetingRadiusKeys.radiusMiles, safe);
  }
}

final meetingRadiusProvider =
    NotifierProvider<MeetingRadiusNotifier, MeetingRadiusState>(
        MeetingRadiusNotifier.new);

/// Has the user made their daily pledge today? Persisted as a date string so a
/// new day resets it without a background job.
class DailyPledgeNotifier extends Notifier<bool> {
  static const String key = 'daily_pledge_date';

  /// Q14 test-only clock. Production reads the wall clock; tests set a
  /// fixed clock so the stored pledge date is deterministic. Reset with
  /// [resetClockForTesting] (a static, because Riverpod builds the
  /// notifier — there is no constructor to inject through, so this
  /// follows the repo's `clientForTesting` / `authUidForTesting` pattern).
  @visibleForTesting
  static Clock clockForTesting = systemClock;

  @visibleForTesting
  static void resetClockForTesting() {
    clockForTesting = systemClock;
  }

  @override
  bool build() {
    _restore();
    return false;
  }

  Future<void> _restore() async {
    final prefs = SharedPreferencesAsync();
    if (!ref.mounted) return;
    final pledged = await prefs.getString(key) == _today();
    if (pledged) state = true;
  }

  static String _today() =>
      clockForTesting().toIso8601String().substring(0, 10);

  Future<void> markPledged() async {
    state = true;
    final prefs = SharedPreferencesAsync();
    await prefs.setString(key, _today());
  }
}

final dailyPledgeProvider =
    NotifierProvider<DailyPledgeNotifier, bool>(DailyPledgeNotifier.new);

/// The user's saved constellation sky name.
/// Async domain state the dashboard needs on open: who the user is, their pet,
/// and any active community raid. Owned here rather than in the widget so the
/// load order is explicit and testable (pet before the XP bar, profile before
/// the sponsor phone), and so a tab switch cannot accidentally re-trigger a
/// load.
class DashboardDataState {
  final Profile? profile;
  final RecoveryPet? pet;
  final ActiveRaid? raid;
  final bool loading;

  const DashboardDataState({
    this.profile,
    this.pet,
    this.raid,
    this.loading = true,
  });

  /// Sentinel that separates "argument omitted" from "explicitly set to null".
  ///
  /// This was `pet: pet ?? this.pet`, which means `copyWith(pet: null)` was a
  /// silent no-op: there was no way to ever CLEAR the pet. That is invisible
  /// until something needs to clear it — and now the notifier subscribes to the
  /// pet row, so a deleted pet row has to be able to clear it.
  static const Object _unset = Object();

  DashboardDataState copyWith({
    Object? profile = _unset,
    Object? pet = _unset,
    Object? raid = _unset,
    bool? loading,
  }) {
    return DashboardDataState(
      profile: identical(profile, _unset) ? this.profile : profile as Profile?,
      pet: identical(pet, _unset) ? this.pet : pet as RecoveryPet?,
      raid: identical(raid, _unset) ? this.raid : raid as ActiveRaid?,
      loading: loading ?? this.loading,
    );
  }

  String get username {
    final name = profile?.anonymousUsername;
    if (name == null || name.isEmpty) return 'Friend';
    return name;
  }

  /// The profile stores these as JSON arrays; a malformed value must degrade
  /// to an empty list rather than taking down the dashboard.
  static List<String> decodeList(String? json) {
    if (json == null || json.isEmpty) return <String>[];
    try {
      return (jsonDecode(json) as List).map((e) => e.toString()).toList();
    } catch (_) {
      return <String>[];
    }
  }

  List<String> get paths => decodeList(profile?.activePaths);
  List<String> get tools => decodeList(profile?.selectedValues);
  String? get sponsorPhone => profile?.sponsorPhone;
}

class DashboardDataNotifier extends Notifier<DashboardDataState> {
  StreamSubscription<RecoveryPet?>? _petSub;

  @override
  DashboardDataState build() {
    _load();

    // The "single owner" of pet state has to be LIVE, or it is not an owner at
    // all — it is a snapshot that goes stale the first time somebody writes.
    //
    // Before this subscription, `pet` was read exactly once in `_load()` and
    // then only changed if some caller remembered to come back and call
    // setPet/refreshPet. Any write that went straight to
    // RecoveryPetService left the entire dashboard showing the pre-write value
    // until the process restarted. The concrete case: a brand-new user has an
    // empty sky, taps the seed card in Constellation, `logStar` awards Sparks
    // in the database — and the dashboard spark counter does not move, because
    // nobody told it. That is the split-brain this "single owner" was supposed
    // to prevent; it just moved the staleness from two owners to one stale one.
    //
    // `watchPetStream()` is Drift's watch on the pet row and reads the same
    // singleton `_db` that `_load()` already used, so this adds liveness
    // without changing WHICH database is consulted.
    //
    // A null emission is ignored rather than applied. It means "no pet row",
    // which `_load()` already represents as its own null pet, and honouring it
    // would let a stream that cannot reach a database (the `_db == null`
    // fallback, used under test) wipe a pet that `setPet` had just delivered.
    _petSub = RecoveryPetService.watchPetStream().listen((pet) {
      if (!ref.mounted || pet == null) return;
      state = state.copyWith(pet: pet);
    });
    ref.onDispose(() => _petSub?.cancel());

    return const DashboardDataState();
  }

  Future<void> _load() async {
    final db = ref.watch(databaseProvider);
    final profile = await db.getProfile('active_user_profile');
    final pet = await RecoveryPetService.ensureHatched();
    if (!ref.mounted) return;
    state = state.copyWith(profile: profile, pet: pet, loading: false);
    // Raid lookup is best-effort: a raid miss must not block the dashboard.
    try {
      final raid = await RaidService.getActiveRaid(db);
      if (!ref.mounted) return;
      state = state.copyWith(raid: raid);
    } catch (_) {}
  }

  Future<void> refreshPet() async {
    final pet = await RecoveryPetService.ensureHatched();
    if (!ref.mounted) return;
    state = state.copyWith(pet: pet);
  }

  Future<void> refreshProfile() async {
    final db = ref.watch(databaseProvider);
    final profile = await db.getProfile('active_user_profile');
    if (!ref.mounted) return;
    state = state.copyWith(profile: profile);
  }

  Future<void> setPet(RecoveryPet pet) async {
    if (!ref.mounted) return;
    state = state.copyWith(pet: pet);
  }

  Future<void> setRaid(ActiveRaid raid) async {
    if (!ref.mounted) return;
    state = state.copyWith(raid: raid);
  }
}

final dashboardDataProvider =
    NotifierProvider<DashboardDataNotifier, DashboardDataState>(
        DashboardDataNotifier.new);

class SkyNameNotifier extends Notifier<String?> {
  static const String key = 'constellation_sky_name_v1';

  @override
  String? build() {
    _restore();
    return null;
  }

  Future<void> _restore() async {
    final prefs = SharedPreferencesAsync();
    if (!ref.mounted) return;
    final name = await prefs.getString(key);
    if (name != null && name.isNotEmpty) state = name;
  }

  Future<void> setName(String value) async {
    state = value;
    final prefs = SharedPreferencesAsync();
    await prefs.setString(key, value);
  }
}

final skyNameProvider = NotifierProvider<SkyNameNotifier, String?>(
    SkyNameNotifier.new);
