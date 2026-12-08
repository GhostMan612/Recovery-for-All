// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// lib/services/meeting_finder_service.dart

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show debugPrint, visibleForTesting;
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/privacy/privacy_capability.dart';
import '../core/resources/resource_policy.dart';
import '../data/minnesota_pathway_meetings.dart';
import '../data/meeting_directories.dart';
import 'isolate_work.dart';

/// Canonical fellowship families — used for filtering, UI grouping, and 7th Tradition routing.
enum RecoveryFellowship {
  aa,
  na,
  cma, // Crystal Meth Anonymous
  ca, // Cocaine Anonymous
  oa, // Overeaters Anonymous
  smart,
  dharma,
  alanon, // Al-Anon / Alateen
  allRecovery, // All Recovery (secular, non-12-step)
  lifering,
  wfs, // Women for Sobriety
  cr, // Celebrate Recovery
  inTheRooms,
  other;

  /// Display name for UI
  String get displayName {
    switch (this) {
      case RecoveryFellowship.aa:
        return 'Alcoholics Anonymous';
      case RecoveryFellowship.na:
        return 'Narcotics Anonymous';
      case RecoveryFellowship.cma:
        return 'Crystal Meth Anonymous';
      case RecoveryFellowship.ca:
        return 'Cocaine Anonymous';
      case RecoveryFellowship.oa:
        return 'Overeaters Anonymous';
      case RecoveryFellowship.smart:
        return 'SMART Recovery';
      case RecoveryFellowship.dharma:
        return 'Recovery Dharma';
      case RecoveryFellowship.alanon:
        return 'Al-Anon / Alateen';
      case RecoveryFellowship.allRecovery:
        return 'All Recovery';
      case RecoveryFellowship.lifering:
        return 'LifeRing';
      case RecoveryFellowship.wfs:
        return 'Women for Sobriety';
      case RecoveryFellowship.cr:
        return 'Celebrate Recovery';
      case RecoveryFellowship.inTheRooms:
        return 'In The Rooms';
      case RecoveryFellowship.other:
        return 'Other';
    }
  }

  /// Short code for storage / URL mapping
  String get code {
    switch (this) {
      case RecoveryFellowship.aa:
        return 'AA';
      case RecoveryFellowship.na:
        return 'NA';
      case RecoveryFellowship.cma:
        return 'CMA';
      case RecoveryFellowship.ca:
        return 'CA';
      case RecoveryFellowship.oa:
        return 'OA';
      case RecoveryFellowship.smart:
        return 'SMART';
      case RecoveryFellowship.dharma:
        return 'Dharma';
      case RecoveryFellowship.alanon:
        return 'AlAnon';
      case RecoveryFellowship.allRecovery:
        return 'AllRecovery';
      case RecoveryFellowship.lifering:
        return 'LifeRing';
      case RecoveryFellowship.wfs:
        return 'WFS';
      case RecoveryFellowship.cr:
        return 'CR';
      case RecoveryFellowship.inTheRooms:
        return 'InTheRooms';
      case RecoveryFellowship.other:
        return 'Other';
    }
  }

  static RecoveryFellowship fromCode(String code) {
    return RecoveryFellowship.values.firstWhere(
      (f) => f.code.toLowerCase() == code.toLowerCase(),
      orElse: () => RecoveryFellowship.other,
    );
  }
}

class RecoveryMeeting {
  final String id;
  final String name;
  final double latitude;
  final double longitude;
  final String type;
  final String time;
  final String address;

  /// Fellowship family — drives path-tailored filtering.
  final String fellowship;

  /// Structured schedule (0 = Sunday … 6 = Saturday, minutes past midnight).
  /// Null = undated (shown at the tail, never filtered out entirely).
  final int? day;
  final int? minutes;

  /// Online conference URL (Zoom, etc.) — null for in-person only.
  final String? conferenceUrl;

  /// Direct 7th Tradition contribution link (Venmo, PayPal, etc.) — null if not provided.
  final String? seventhTraditionUrl;

  RecoveryMeeting({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
    required this.type,
    required this.time,
    required this.address,
    this.fellowship = 'Other',
    this.day,
    this.minutes,
    this.conferenceUrl,
    this.seventhTraditionUrl,
  });

  /// Exclude missing and malformed directory coordinates from map/distance use.
  /// The (0,0) pair is a sentinel for meetings without location data; a
  /// single zero latitude/longitude is valid near the Equator/Greenwich.
  bool get hasLocation =>
      latitude.isFinite &&
      longitude.isFinite &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180 &&
      (latitude != 0 || longitude != 0);

  bool get isDated => day != null && minutes != null;

  /// Returns the fellowship as a typed enum (defaults to .other)
  RecoveryFellowship get fellowshipEnum => RecoveryFellowship.fromCode(fellowship);

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'latitude': latitude,
        'longitude': longitude,
        'type': type,
        'time': time,
        'address': address,
        'fellowship': fellowship,
        'day': day,
        'minutes': minutes,
        'conferenceUrl': conferenceUrl,
        'seventhTraditionUrl': seventhTraditionUrl,
      };

  factory RecoveryMeeting.fromJson(Map<String, dynamic> j) => RecoveryMeeting(
        id: j['id'] as String,
        name: j['name'] as String,
        latitude: (j['latitude'] as num?)?.toDouble() ?? 0,
        longitude: (j['longitude'] as num?)?.toDouble() ?? 0,
        type: j['type'] as String? ?? '',
        time: j['time'] as String? ?? '',
        address: j['address'] as String? ?? '',
        fellowship: j['fellowship'] as String? ?? 'Other',
        day: j['day'] as int?,
        minutes: j['minutes'] as int?,
        conferenceUrl: j['conferenceUrl'] as String?,
        seventhTraditionUrl: j['seventhTraditionUrl'] as String?,
      );

  RecoveryMeeting withSchedule(int? day, int? minutes) => RecoveryMeeting(
        id: id,
        name: name,
        latitude: latitude,
        longitude: longitude,
        type: type,
        time: time,
        address: address,
        fellowship: fellowship,
        day: day ?? this.day,
        minutes: minutes ?? this.minutes,
        conferenceUrl: conferenceUrl,
        seventhTraditionUrl: seventhTraditionUrl,
      );
}

/// Real meeting directory backed by the two open standards the recovery
/// community already publishes:
///
///  * Meeting Guide / TSML JSON spec (Code for Recovery) — used by AA
///    intergroups and also emitted natively by BMLT root servers v4+.
///  * BMLT aggregator (`client_interface/tsml/?switcher=GetSearchResults`)
///    which federates ~85% of Narcotics Anonymous meetings worldwide.
///
/// Everything downloaded is cached locally so the finder keeps working
/// fully offline. A tiny synthetic sample remains as a last-resort fallback.
class MeetingFinderService {
  static const String _keySources = 'meeting_sources_v1';
  static const String _keyCache = 'meeting_cache_v1';
  static const String _keyCacheStamp = 'meeting_cache_stamp_v1';
  static const Duration cacheTtl = Duration(hours: 24);

  /// Verified live feeds speaking the Meeting Guide spec.
  /// Minnesota-first: real MN AA + NA directories; national coverage after.
  static const List<String> defaultSources = [
    // aaMinnesota — statewide AA intergroup data (1,900+ geocoded meetings).
    'https://aaminnesota.org/wp-content/tsml-cache-def4723d05.json',
    // NA Minnesota regional root server (geo-bounded per request).
    'https://bmlt.naminnesota.org/main_server/client_interface/tsml/?switcher=GetSearchResults',
    // BMLT aggregator — NA meetings worldwide (geo-bounded per request).
    'https://aggregator.bmltenabled.org/main_server/client_interface/tsml/?switcher=GetSearchResults',
    // Al-Anon / Alateen — WSO (geo-bounded).
    'https://al-anon.org/main_server/client_interface/tsml/?switcher=GetSearchResults',
    // All Recovery — secular non-12-step meetings.
    'https://allrecovery.org/main_server/client_interface/tsml/?switcher=GetSearchResults',
  ];

  static const String _bmltMarker = 'switcher=GetSearchResults';

  // ------------------------------------------------------------------
  // Public API
  // ------------------------------------------------------------------

  Future<List<String>> getSources() async {
    final prefs = SharedPreferencesAsync();
    final raw = await prefs.getString(_keySources);
    if (raw == null) return List<String>.from(defaultSources);
    try {
      final list = (jsonDecode(raw) as List).map((e) => e.toString()).toList();
      return list; // An explicit [] is an intentional opt-out, not reset-to-default.
    } catch (_) {
      return List<String>.from(defaultSources);
    }
  }

  /// Cleartext or local/IP feed endpoints must not receive location-scoped
  /// meeting queries. Enforces [ResourcePolicy] structural HTTPS rules and
  /// rejects embedded credentials or URL fragments on feed endpoints.
  static bool isSecureFeedUrl(String raw) {
    if (raw != raw.trim()) return false;
    final uri = Uri.tryParse(raw);
    if (uri == null || uri.hasFragment || uri.userInfo.isNotEmpty) {
      return false;
    }
    return ResourcePolicy.defaultPolicy.unsafeHttpsReason(uri) == null;
  }

  /// Injectable HTTP client for tests (mirrors
  /// `MapTileCache.clientForTesting`). Production always uses a fresh
  /// `http.Client`; tests set a `MockClient` so `refresh()` never touches
  /// live feed servers. The Q9 soak lane reuses this seam for its
  /// repeated-refresh bounded-growth tests: set it once in `setUp`, assert
  /// the request count, and reset it to null in `tearDown`.
  @visibleForTesting
  static http.Client? clientForTesting;

  /// Most recent failed source URLs from [refresh], keyed by host/URL for Settings UX.
  final Map<String, String> lastRefreshErrors = {};

  Future<void> setSources(List<String> urls) async {
    final prefs = SharedPreferencesAsync();
    await prefs.setString(_keySources, jsonEncode(urls));
  }

  Future<DateTime?> lastRefreshed() async {
    final prefs = SharedPreferencesAsync();
    final ms = await prefs.getInt(_keyCacheStamp);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  /// True when the cached directory is missing or older than [cacheTtl].
  /// Surfaces as an explicit offline affordance rather than a silent
  /// stale-data surprise: the user's locally saved meetings are still shown,
  /// only the "what's happening tonight" view is out of date.
  Future<bool> isCacheStale() async {
    final stamp = await lastRefreshed();
    if (stamp == null) return true;
    return DateTime.now().difference(stamp) > cacheTtl;
  }

  /// Meetings near (lat, lng): located meetings are filtered to [radiusKm],
  /// nearest first. Online / ungeocoded meetings (joinable from anywhere)
  /// follow, capped so the list stays human. Falls back to the built-in
  /// sample directory when nothing is cached and the network fails.
  // ---- schedule engine: "current or upcoming" only ----

  static const Duration inProgressWindow = Duration(hours: 2);
  static const Duration upcomingWindow = Duration(days: 7);

  /// Next occurrence of a weekly meeting after [now], or null if undated.
  static DateTime? nextOccurrence(RecoveryMeeting m, DateTime now) {
    if (!m.isDated) return null;
    // DateTime.weekday: Mon=1..Sun=7 → convert to 0=Sun..6=Sat.
    final todayDow = now.weekday % 7;
    var daysAhead = (m.day! - todayDow) % 7;
    if (daysAhead < 0) daysAhead += 7;
    var occ = DateTime(now.year, now.month, now.day)
        .add(Duration(days: daysAhead, minutes: m.minutes!));
    if (occ.isBefore(now)) occ = occ.add(const Duration(days: 7));
    return occ;
  }

  /// True when the meeting started within [inProgressWindow] and is live.
  static bool isInProgress(RecoveryMeeting m, DateTime now) {
    final next = nextOccurrence(m, now);
    if (next == null) return false;
    final prev = next.subtract(const Duration(days: 7));
    return now.isAfter(prev) && now.difference(prev) <= inProgressWindow;
  }

  /// Friendly label: "Now", "Today · 6:30 PM", "Tomorrow · 9:00 AM",
  /// "Sat · 11:00 AM".
  static String upcomingLabel(RecoveryMeeting m, DateTime now) {
    final next = nextOccurrence(m, now);
    if (next == null) return m.time;
    if (isInProgress(m, now)) {
      final hhmm =
          '${m.minutes! ~/ 60}:${(m.minutes! % 60).toString().padLeft(2, '0')}';
      return 'Now · started ${_formatTime(hhmm)}';
    }
    final daysAhead = next.difference(DateTime(now.year, now.month, now.day)).inDays;
    const names = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    final clock = _formatTime(
        '${m.minutes! ~/ 60}:${(m.minutes! % 60).toString().padLeft(2, '0')}');
    if (next.day == now.day) {
      return 'Today · $clock';
    }
    if (daysAhead == 1) {
      return 'Tomorrow · $clock';
    }
    return '${names[m.day!]} · $clock';
  }

  /// Keeps live + upcoming meetings (within [upcomingWindow]), sorted by
  /// next occurrence; undated entries ride at the tail (capped).
  static List<RecoveryMeeting> filterUpcoming(
    List<RecoveryMeeting> meetings,
    DateTime now, {
    int maxUndated = 10,
  }) {
    final dated = <RecoveryMeeting, DateTime>{};
    final undated = <RecoveryMeeting>[];
    for (final m in meetings) {
      final occ = nextOccurrence(m, now);
      if (occ == null) {
        undated.add(m);
        continue;
      }
      final prev = occ.subtract(const Duration(days: 7));
      final live = now.isAfter(prev) && now.difference(prev) <= inProgressWindow;
      final upcoming = occ.isBefore(now.add(upcomingWindow));
      if (live || upcoming) dated[m] = occ;
    }
    final datedSorted = dated.entries.toList()
      ..sort((a, b) {
        // Live meetings first, then soonest.
        final aLive = isInProgress(a.key, now) ? 0 : 1;
        final bLive = isInProgress(b.key, now) ? 0 : 1;
        if (aLive != bLive) return aLive - bLive;
        return a.value.compareTo(b.value);
      });
    return [
      ...datedSorted.map((e) => e.key),
      ...undated.take(maxUndated),
    ];
  }

  Future<List<RecoveryMeeting>> findNearbyMeetings(
    double lat,
    double lng, {
    double radiusKm = 50,
    int maxOnline = 30,
    Set<String>? fellowships,
    bool upcomingOnly = true,
  }) async {
    var meetings = await _cachedMeetings();

    if (meetings.isEmpty) {
      try {
        meetings = await refresh(lat: lat, lng: lng, fellowships: fellowships);
      } catch (_) {
        meetings = const <RecoveryMeeting>[];
      }
    } else {
      final stamp = await lastRefreshed();
      if (stamp == null ||
          DateTime.now().difference(stamp) > cacheTtl) {
        // Refresh opportunistically for next time; never block the UI.
        () async {
          try {
            await refresh(lat: lat, lng: lng, fellowships: fellowships);
          } catch (_) {}
        }();
      }
    }

    final seedMeetings = meetings.isNotEmpty
        ? meetings
        : <RecoveryMeeting>[
            ...MinnesotaPathwayMeetings.all,
            ...MeetingDirectories.allNewPathways,
          ];

    final sorted = sortByDistance(seedMeetings, lat, lng);
    final inRadius = <RecoveryMeeting>[];
    final online = <RecoveryMeeting>[];
    final seenIds = <String>{};
    void addUnique(List<RecoveryMeeting> dest, RecoveryMeeting m) {
      if (seenIds.add(m.id)) dest.add(m);
    }
    for (final m in sorted) {
      if (!m.hasLocation) {
        if (online.length < maxOnline) addUnique(online, m);
      } else if (distanceKm(lat, lng, m.latitude, m.longitude) <= radiusKm) {
        addUnique(inRadius, m);
      }
      // Located-but-far meetings are dropped entirely: a Colorado user
      // should never scroll past a California church basement.
    }
    // Curated Minnesota pathway meetings (Dharma/Wellbriety etc.) always
    // ride along when within radius (or online) — never inject synthetic SAMPLE data.
    if (meetings.isNotEmpty) {
      for (final m in [
        ...MinnesotaPathwayMeetings.all,
        ...MeetingDirectories.allNewPathways,
      ]) {
        if (!m.hasLocation) {
          addUnique(online, m);
        } else if (distanceKm(lat, lng, m.latitude, m.longitude) <= radiusKm) {
          addUnique(inRadius, m);
        }
      }
    }
    final result = [...inRadius, ...online];

    // Path-tailoring: when the user's chosen pathways map to fellowships,
    // keep only those — unless that would empty the circle entirely.
    var tailoring = fellowships != null && fellowships.isNotEmpty;
    if (tailoring) {
      final tailored =
          result.where((m) => fellowships.contains(m.fellowship)).toList();
      if (tailored.isNotEmpty) {
        return upcomingOnly ? filterUpcoming(tailored, DateTime.now()) : tailored;
      }
      tailoring = false;
    }
    return upcomingOnly ? filterUpcoming(result, DateTime.now()) : result;
  }

  /// Fellowship inferred from the source URL (feeds are single-fellowship).
  static String fellowshipForSource(String url) {
    final lower = url.toLowerCase();
    if (lower.contains('aaminnesota') || lower.contains('aa-')) return 'AA';
    if (lower.contains('lifering')) return 'LifeRing';
    if (lower.contains('womenforsobriety') || lower.contains('wfs')) {
      return 'WFS';
    }
    if (lower.contains('celebraterecovery')) return 'CR';
    if (lower.contains('smartrecovery')) return 'SMART';
    if (lower.contains('intherooms')) return 'InTheRooms';
    if (lower.contains('cma.mylifecycle') || lower.contains('crystal meth')) return 'CMA';
    if (lower.contains('ca.mylifecycle') || lower.contains('cocaine anonymous')) return 'CA';
    if (lower.contains('oa.org') || lower.contains('overeaters anonymous')) return 'OA';
    if (lower.contains('al-anon') || lower.contains('alateen')) return 'AlAnon';
    if (lower.contains('allrecovery') || lower.contains('all recovery')) return 'AllRecovery';
    if (lower.contains('na') || lower.contains('bmlt')) return 'NA';
    return 'Other';
  }

  /// Apply selected pathways before contacting third-party feed servers.
  /// No matching source means no network request, not a fallback to all feeds.
  @visibleForTesting
  static List<String> sourcesForFellowships(
      List<String> sources, Set<String>? fellowships) {
    if (fellowships == null || fellowships.isEmpty) return sources;
    return sources
        .where((url) => fellowships.contains(fellowshipForSource(url)))
        .toList();
  }

  /// Downloads every enabled source and rebuilds the local cache.
  Future<List<RecoveryMeeting>> refresh(
      {double? lat, double? lng, Set<String>? fellowships}) async {
    final allowed = await PrivacyCapabilityService.isGranted(PrivacyCapability.directoryRefresh);
    if (!allowed) {
      debugPrint('[meetings] Directory refresh denied by privacy policy — using cached directory');
      return _cachedMeetings();
    }

    final configuredSources = await getSources();
    final secureSources = configuredSources.where(isSecureFeedUrl).toList();
    if (secureSources.length != configuredSources.length) {
      debugPrint('[meetings] Skipped insecure or malformed saved feed URLs');
    }
    final sources = sourcesForFellowships(secureSources, fellowships);
    if (sources.isEmpty) {
      // No enabled, secure, or matching sources: keep the cached offline
      // directory rather than silently contacting every default feed.
      return _cachedMeetings();
    }
    final all = <String, RecoveryMeeting>{};
    var sourcesOk = 0;
    lastRefreshErrors.clear();

    // One client for the whole refresh (a MockClient in tests, a fresh
    // http.Client in production). The injected client is owned by the
    // test and must not be closed here — MapTileCache does the same.
    final client = clientForTesting ?? http.Client();
    try {
    for (final url in sources) {
      try {
        final uri = _buildUri(url, lat: lat, lng: lng);
        final response =
            await client.get(uri, headers: {'Accept': 'application/json'}).timeout(
          const Duration(seconds: 25),
        );
        if (response.statusCode != 200) {
          lastRefreshErrors[url] = 'HTTP ${response.statusCode}';
          continue;
        }
        // P24 (x-m12): feed bytes are decoded + parsed off the main
        // isolate. `parseFeedOnIsolate` returns null for a non-list
        // payload, which is the same 'Unexpected payload' branch as before;
        // a malformed body still throws into the `catch` below.
        final parsedJson = await parseFeedOnIsolate(
          response.bodyBytes,
          fellowshipForSource(url),
        );
        if (parsedJson == null) {
          lastRefreshErrors[url] = 'Unexpected payload';
          continue;
        }
        var parsed = 0;
        for (final j in parsedJson) {
          final m = RecoveryMeeting.fromJson(j);
          all[sourceScopedCacheKey(url, m.id)] = m;
          parsed++;
        }
        if (parsed > 0) {
          sourcesOk++;
        } else {
          lastRefreshErrors[url] = 'No parseable meetings';
        }
      } catch (e) {
        lastRefreshErrors[url] = e.runtimeType.toString();
      }
    }
    } finally {
      if (clientForTesting == null) client.close();
    }

    final meetings = all.values.toList();
    // Coverage gate. On flaky/offline wifi it is normal for only one or two of
    // a dozen directories to answer; previously that partial result replaced a
    // good cache and the stamp was refreshed, so the app reported a fresh,
    // 95%-missing directory for 24 hours. Only overwrite when we got at least
    // half the sources, or when we are topping up a cache that is itself small.
    final keepOldCache = shouldKeepExistingCache(
      attemptedSources: sources.length,
      successfulSources: sourcesOk,
      resultCount: meetings.length,
    );
    if (!keepOldCache && meetings.isNotEmpty) {
      await _writeCacheBlob(jsonEncode([for (final m in meetings) m.toJson()]));
      final prefs = SharedPreferencesAsync();
      await prefs.setInt(
        _keyCacheStamp,
        DateTime.now().millisecondsSinceEpoch,
      );
    }
    // Preserve what the user *sees*, not only the bytes on disk.
    // Earlier code correctly kept the full cache but returned the partial
    // feed response for the current screen, contradicting its coverage gate.
    if (keepOldCache) {
      final cached = await _cachedMeetings();
      if (cached.isNotEmpty) return cached;
    }
    return meetings;
  }

  @visibleForTesting
  static bool shouldKeepExistingCache({
    required int attemptedSources,
    required int successfulSources,
    required int resultCount,
  }) {
    if (resultCount == 0) return true;
    final halfSources = (attemptedSources / 2).ceil();
    return successfulSources < halfSources &&
        successfulSources < attemptedSources;
  }

  // ------------------------------------------------------------------
  // Parsing (Meeting Guide / TSML spec — shared by AA feeds and BMLT v4+)
  // ------------------------------------------------------------------

  /// Two distinct feeds can legitimately use the same meeting slug.
  /// Namespace only the in-memory merge key; preserve published source IDs
  /// on the stored record for compatibility with existing callers.
  @visibleForTesting
  static String sourceScopedCacheKey(String sourceUrl, String meetingId) =>
      jsonEncode([sourceUrl, meetingId]);

  /// A stable, content-derived fallback for feeds with no slug/ID. Do not use
  /// String.hashCode: equal meeting names collide, and hashes are not a
  /// cross-process or cross-platform persistence contract.
  static String _fallbackMeetingId({
    required String fellowship,
    required String name,
    required String address,
    required int? day,
    required int? minutes,
    required double? latitude,
    required double? longitude,
    String? conferenceUrl,
  }) {
    final canonical = jsonEncode([
      fellowship.toLowerCase(),
      name.toLowerCase().trim(),
      address.toLowerCase().trim(),
      day,
      minutes,
      latitude?.toStringAsFixed(6),
      longitude?.toStringAsFixed(6),
      conferenceUrl?.trim() ?? '',
    ]);
    final digest = sha256.convert(utf8.encode(canonical)).toString();
    return 'm_${digest.substring(0, 24)}';
  }

  static const List<String> _weekdays = [
    'Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat',
  ];

  static const Map<String, String> _typeCodes = {
    'O': 'Open',
    'C': 'Closed',
    'B': 'Big Book',
    'M': 'Men',
    'W': 'Women',
    'Y': 'Young People',
    'LGBTQ': 'LGBTQ+',
    'D': 'Discussion',
    'S': 'Speaker',
    'ST': 'Step Study',
    'T': 'Tradition Study',
    'BI': 'Beginner',
    'LOC': 'In Person',
    'ONL': 'Online',
    'VAR': 'Video',
    'TC': 'Phone',
  };

  // Location sent to meeting-directory servers is rounded to 3 decimal
  // places (~111 m) — precise enough for BMLT's geo-bounded search, and no
  // full-precision device fix ever leaves the device in a query string.
  static Uri _buildUri(String sourceUrl, {double? lat, double? lng}) {
    final isBmlt = sourceUrl.contains(_bmltMarker);
    if (isBmlt && lat != null && lng != null) {
      final sep = sourceUrl.contains('?') ? '&' : '?';
      return Uri.parse(
        '$sourceUrl${sep}lat_val=${lat.toStringAsFixed(3)}'
        '&long_val=${lng.toStringAsFixed(3)}&geo_width=100',
      );
    }
    return Uri.parse(sourceUrl);
  }

  @visibleForTesting
  static Uri buildUriForTest(String sourceUrl, {double? lat, double? lng}) =>
      _buildUri(sourceUrl, lat: lat, lng: lng);

  static List<RecoveryMeeting> parseTsmlFeed(
    List<dynamic> items, {
    String fellowship = 'Other',
  }) {
    final out = <RecoveryMeeting>[];
    for (final raw in items) {
      if (raw is! Map<String, dynamic>) continue;
      final rawName = (raw['name'] as String?)?.trim();
      // Feed-shape drift: a feed may rename `name` (the Q5 golden fixture
      // pins `meeting_name` as the known rename). An entry with neither
      // key still has no name and is skipped below.
      final name = rawName ??
          (raw['meeting_name'] as String?)?.trim();
      if (name == null || name.isEmpty) continue;

      // Coordinates: newer feeds nest them; others use flat keys or a
      // "lat,lng" string (BMLT tsml output).
      double? lat;
      double? lng;
      final coords = raw['coordinates'];
      if (coords is Map) {
        lat = _asDouble(coords['latitude']);
        lng = _asDouble(coords['longitude']);
      } else if (coords is String && coords.contains(',')) {
        final pair = coords.split(',');
        lat = _asDouble(pair.first.trim());
        lng = _asDouble(pair.length > 1 ? pair[1].trim() : null);
      }
      lat ??= _asDouble(raw['latitude']);
      lng ??= _asDouble(raw['longitude']);

      // Time label: "Mon · 6:30 PM".
      final dayIndex = _firstDay(raw['day']);
      final timeLabel = _formatTime(raw['time'] as String?);
      final parts = <String>[
        if (dayIndex != null) _weekdays[dayIndex],
        ?timeLabel,
      ];
      final time = parts.isNotEmpty ? parts.join(' · ') : 'By appointment';

      String? safeExternalUrl(dynamic rawVal) {
        if (rawVal is! String) return null;
        final trimmed = rawVal.trim();
        if (trimmed.isEmpty) return null;
        final u = Uri.tryParse(trimmed);
        if (u == null) return null;
        final scheme = u.scheme.toLowerCase();
        if (scheme == 'zoomus' && (u.host.isNotEmpty || u.path.isNotEmpty)) {
          return trimmed;
        }
        if (scheme == 'https' &&
            ResourcePolicy.defaultPolicy.unsafeHttpsReason(u) == null) {
          return trimmed;
        }
        return null;
      }

      final types = (raw['types'] as List?)?.map((e) => e.toString()).toList() ??
          const <String>[];
      final rawConference = safeExternalUrl(raw['conference_url']) ??
          safeExternalUrl(raw['website']) ??
          safeExternalUrl(raw['url']);
      final conferenceUrl = rawConference;

      // Extract validated 7th Tradition contribution URL from common field names.
      final seventhTraditionUrl = safeExternalUrl(raw['venmo']) ??
          safeExternalUrl(raw['paypal']) ??
          safeExternalUrl(raw['seventh_tradition']) ??
          safeExternalUrl(raw['payment_url']) ??
          safeExternalUrl(raw['seventh_tradition_url']);

      final isOnline = (conferenceUrl != null && conferenceUrl.isNotEmpty) ||
          types.any((t) => t == 'ONL' || t == 'VAR' || t == 'TC');

      final typeLabels = <String>[
        if (isOnline) 'Online',
        for (final t in types)
          if (_typeCodes[t] != null &&
              !(isOnline && (t == 'ONL' || t == 'VAR' || t == 'TC')))
            _typeCodes[t]!,
      ];
      final region = (raw['region'] as String?) ??
          ((raw['regions'] as List?)?.isNotEmpty == true
              ? raw['regions'].first.toString()
              : null);
      final type = typeLabels.isNotEmpty
          ? typeLabels.take(3).join(' · ')
          : (region ?? 'Meeting');

      final addressParts = <String>[
        if ((raw['address'] as String?)?.isNotEmpty == true)
          raw['address'].toString(),
        if ((raw['city'] as String?)?.isNotEmpty == true)
          raw['city'].toString(),
        if ((raw['state'] as String?)?.isNotEmpty == true)
          raw['state'].toString(),
      ];
      final formattedAddress = raw['formatted_address'] as String?;
      final address = addressParts.isNotEmpty
          ? addressParts.join(', ')
          : (formattedAddress ?? region ?? '');

      out.add(RecoveryMeeting(
        id: (raw['slug'] as String?) ??
            (raw['id']?.toString()) ??
            _fallbackMeetingId(
              fellowship: fellowship,
              name: name,
              address: address,
              day: dayIndex,
              minutes: _parseMinutes(raw['time'] as String?),
              latitude: lat,
              longitude: lng,
              conferenceUrl: conferenceUrl,
            ),
        name: name,
        latitude: lat ?? 0,
        longitude: lng ?? 0,
        type: type,
        time: time,
        address: address,
        fellowship: fellowship,
        day: dayIndex,
        minutes: _parseMinutes(raw['time'] as String?),
        conferenceUrl: conferenceUrl,
        seventhTraditionUrl: seventhTraditionUrl,
      ));
    }
    return out;
  }

  static double? _asDouble(dynamic v) {
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v);
    return null;
  }

  static int? _firstDay(dynamic day) {
    // Every path must pass the 0..6 range guard. The string branches used to
    // return int.tryParse directly, so a feed sending "7" produced
    // dayIndex == 7, which later indexed _weekdays[7] and threw RangeError.
    int? bounded(dynamic v) {
      final n = v is int ? v : (v is String ? int.tryParse(v) : null);
      if (n == null || n < 0 || n > 6) return null;
      return n;
    }
    if (day is int || day is String) return bounded(day);
    if (day is List && day.isNotEmpty) return bounded(day.first);
    return null;
  }

  /// Parses "H:mm" or "h:mm AM/PM" into 24-hour minutes.
  /// Returns null when unparseable or out of range.
  ///
  /// The old version only understood 24-hour input: `7:00 PM` parsed as
  /// h=7, and because 7 < 12 it was labelled AM *and* scheduled at 07:00, so
  /// an evening meeting showed as a morning one and could never go live.
  static int? _minutesOf(String? hhmm) {
    if (hhmm == null) return null;
    final raw = hhmm.trim();
    final match = RegExp(
      r'^(\d{1,2}):(\d{2})\s*([AaPp])\.?[Mm]\.?$',
    ).firstMatch(raw);
    int h;
    int m;
    if (match != null) {
      h = int.parse(match.group(1)!);
      m = int.parse(match.group(2)!);
      final isPm = match.group(3)!.toLowerCase() == 'p';
      if (h < 1 || h > 12 || m > 59) return null;
      h = h % 12 + (isPm ? 12 : 0);
    } else {
      final parts = raw.split(':');
      final parsedH = int.tryParse(parts[0].trim());
      final parsedM = parts.length > 1 ? int.tryParse(parts[1].trim()) : 0;
      h = parsedH ?? -1;
      m = parsedM ?? 0;
      if (h < 0 || h > 23 || m < 0 || m > 59) return null;
    }
    return h * 60 + m;
  }

  static String? _formatTime(String? hhmm) {
    final minutes = _minutesOf(hhmm);
    if (minutes == null) return null;
    final h = minutes ~/ 60;
    final m = minutes % 60;
    final suffix = h >= 12 ? 'PM' : 'AM';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:${m.toString().padLeft(2, '0')} $suffix';
  }

  static int? _parseMinutes(String? hhmm) => _minutesOf(hhmm);

  // ---- test seams over the three private parsers above ------------------
  // The day-index RangeError and the 12-hour-AM misread were both invisible to
  // the analyzer because each private helper was internally consistent.

  @visibleForTesting
  static int? firstDayForTest(dynamic day) => _firstDay(day);

  @visibleForTesting
  static int? parseMinutesForTest(String? hhmm) => _minutesOf(hhmm);

  @visibleForTesting
  static String? formatTimeForTest(String? hhmm) => _formatTime(hhmm);

  // ------------------------------------------------------------------
  // Cache + helpers
  // ------------------------------------------------------------------

  Future<List<RecoveryMeeting>> _cachedMeetings() async {
    final raw = await _readCacheBlob();
    if (raw == null || raw.isEmpty) return const <RecoveryMeeting>[];
    // P24 (x-m12): the ~1.19 MB cache blob is decoded off the main isolate.
    // A corrupt blob still yields an empty directory, exactly as before.
    final list = await decodeCacheOnIsolate(raw);
    return [for (final j in list) RecoveryMeeting.fromJson(j)];
  }

  /// Directory of the file-backed cache.
  ///
  /// The cache used to live in SharedPreferences, where it measured 1,188,794
  /// bytes on a real Moto G — 99.7% of the entire prefs file, in one key. The
  /// shared_preferences plugin parses that whole XML on first read, so every
  /// cold start parsed 1.19 MB of XML to fetch a theme preference, and every
  /// refresh rewrote all of it atomically. It is now a file under the app's
  /// documents directory; only the cheap freshness stamp stays in prefs.
  static Future<Directory> _cacheDir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, 'meeting_cache'));
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return dir;
  }

  static Future<File> _cacheFile() async =>
      File(p.join((await _cacheDir()).path, 'meetings.json'));

  /// Reads the cache, migrating the legacy SharedPreferences blob on first hit.
  static Future<String?> _readCacheBlob() async {
    try {
      final f = await _cacheFile();
      if (f.existsSync()) {
        final s = await f.readAsString();
        if (s.isNotEmpty) return s;
      }
    } catch (_) {
      // fall through to the legacy path
    }
    final prefs = SharedPreferencesAsync();
    final legacy = await prefs.getString(_keyCache);
    if (legacy == null || legacy.isEmpty) return null;
    // Migrate so the megabyte stops being parsed on every cold start.
    try {
      await (await _cacheFile()).writeAsString(legacy, flush: true);
      await prefs.remove(_keyCache);
      debugPrint('[meeting_cache] migrated ${legacy.length} bytes out of prefs');
    } catch (_) {
      // A failed migration is harmless; the legacy value is still readable.
    }
    return legacy;
  }

  static Future<void> _writeCacheBlob(String contents) async {
    // Write-then-rename so a crash mid-write cannot leave a truncated cache
    // that then fails jsonDecode and reads as "no meetings offline".
    final dir = await _cacheDir();
    final tmp = File(p.join(dir.path, 'meetings.json.tmp'));
    final target = await _cacheFile();
    await tmp.writeAsString(contents, flush: true);
    if (target.existsSync()) target.deleteSync();
    await tmp.rename(target.path);
  }

  /// Public accessor for widgets (R27). Returns cached meetings without network.
  Future<List<RecoveryMeeting>> cachedMeetings() => _cachedMeetings();

  List<RecoveryMeeting> sortByDistance(
    List<RecoveryMeeting> meetings,
    double lat,
    double lng,
  ) {
    double dist(RecoveryMeeting m) =>
        distanceKm(lat, lng, m.latitude, m.longitude);
    final sorted = [...meetings];
    sorted.sort((a, b) {
      if (a.hasLocation && b.hasLocation) {
        return dist(a).compareTo(dist(b));
      }
      if (a.hasLocation) return -1;
      if (b.hasLocation) return 1;
      return a.time.compareTo(b.time);
    });
    return sorted;
  }

  double distanceKm(double lat1, double lng1, double lat2, double lng2) {
    const r = 6371.0;
    final dLat = _rad(lat2 - lat1);
    final dLng = _rad(lng2 - lng1);
    final a = math.pow(math.sin(dLat / 2), 2) +
        math.cos(_rad(lat1)) *
            math.cos(_rad(lat2)) *
            math.pow(math.sin(dLng / 2), 2);
    return r * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  static double _rad(double d) => d * math.pi / 180.0;

  /// Built-in synthetic fallback (SAMPLE data only) for cold offline start.
  /// No payment links: fabricated meetings must never solicit donations.
  static List<RecoveryMeeting> sampleDirectory(double lat, double lng) {
    const templates = [
      {'name': 'SAMPLE Sunrise Serenity', 'type': 'AA · Open Discussion', 'time': 'Daily · 7:00 AM', 'fellowship': 'AA', 'seventhTraditionUrl': null},
      {'name': 'SAMPLE New Beginnings', 'type': 'NA · Step Study', 'time': 'Mon & Thu · 6:30 PM', 'fellowship': 'NA', 'seventhTraditionUrl': null},
      {'name': 'SAMPLE Midday Reset', 'type': 'SMART · CBT Tools', 'time': 'Tue & Fri · 12:15 PM', 'fellowship': 'SMART', 'seventhTraditionUrl': null},
      {'name': 'SAMPLE Still Water Sangha', 'type': 'Dharma · Meditation', 'time': 'Wed · 6:00 PM', 'fellowship': 'Dharma', 'seventhTraditionUrl': null},
      {'name': 'SAMPLE Four Directions Circle', 'type': 'Wellbriety · Medicine Wheel', 'time': 'Sun · 4:00 PM', 'fellowship': 'Wellbriety', 'seventhTraditionUrl': null},
      {'name': 'SAMPLE Open Hearts Group', 'type': 'AA · Speaker Meeting', 'time': 'Sat · 8:00 PM', 'fellowship': 'AA', 'seventhTraditionUrl': null},
      {'name': 'SAMPLE Evening Anchors', 'type': 'NA · Open Discussion', 'time': 'Nightly · 9:00 PM', 'fellowship': 'NA', 'seventhTraditionUrl': null},
      {'name': 'SAMPLE Secular Path', 'type': 'Secular · Check-in', 'time': 'Thu · 7:30 PM', 'fellowship': 'AllRecovery', 'seventhTraditionUrl': null},
      {'name': 'SAMPLE Crystal Clear', 'type': 'CMA · Step Study', 'time': 'Tue · 7:00 PM', 'fellowship': 'CMA', 'seventhTraditionUrl': null},
      {'name': 'SAMPLE Cocaine Free', 'type': 'CA · Open Discussion', 'time': 'Wed · 7:30 PM', 'fellowship': 'CA', 'seventhTraditionUrl': null},
      {'name': 'SAMPLE Food Freedom', 'type': 'OA · Big Book Study', 'time': 'Sat · 10:00 AM', 'fellowship': 'OA', 'seventhTraditionUrl': null},
      {'name': 'SAMPLE Family Recovery', 'type': 'Al-Anon · Family Group', 'time': 'Mon · 6:00 PM', 'fellowship': 'AlAnon', 'seventhTraditionUrl': null},
      {'name': 'SAMPLE LifeRing Circle', 'type': 'LifeRing · Secular Support', 'time': 'Fri · 7:00 PM', 'fellowship': 'LifeRing', 'seventhTraditionUrl': null},
    ];
    return [
      for (var i = 0; i < templates.length; i++)
        RecoveryMeeting(
          id: 'sample_meeting_$i',
          name: templates[i]['name']!,
          latitude: lat + 0.014 * ((i % 5) - 2) + i * 0.0011,
          longitude: lng + 0.011 * ((i % 3) - 1) - i * 0.0009,
          type: templates[i]['type']!,
          time: templates[i]['time']!,
          address: '${120 + i * 8} Fellowship Way, Suite ${i + 1}',
          fellowship: templates[i]['fellowship']!,
          seventhTraditionUrl: templates[i]['seventhTraditionUrl'],
        ),
    ];
  }
}
