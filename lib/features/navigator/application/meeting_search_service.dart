// lib/features/navigator/application/meeting_search_service.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show visibleForTesting;

import '../../../../services/meeting_finder_service.dart';

/// Representation of a scored meeting search match.
class MeetingSearchResult {
  final RecoveryMeeting meeting;
  final int score;
  final double? distanceKm;

  const MeetingSearchResult({
    required this.meeting,
    required this.score,
    this.distanceKm,
  });
}

/// Offline-first, fast in-memory search service across cached recovery meetings.
///
/// Supports searching across meeting name, fellowship acronym/name, street address,
/// city, and day of week with multi-word cross-field matching and lightweight ranking.
///
/// The search path runs through a [MeetingSearchIndex] built once per data load:
/// the index narrows the candidate set before scoring, so a filtered lookup
/// stops scanning the whole directory. Scoring itself is unchanged from the
/// original linear scan; see [linearSearch], kept as the equivalence oracle.
class MeetingSearchService {
  static const Map<int, List<String>> _daySynonyms = {
    0: ['sunday', 'sun'],
    1: ['monday', 'mon'],
    2: ['tuesday', 'tue', 'tues'],
    3: ['wednesday', 'wed'],
    4: ['thursday', 'thu', 'thur', 'thurs'],
    5: ['friday', 'fri'],
    6: ['saturday', 'sat'],
  };

  static const Map<String, List<String>> _fellowshipSynonyms = {
    'aa': ['aa', 'alcoholics anonymous', '12 step', '12-step'],
    'na': ['na', 'narcotics anonymous'],
    'cma': ['cma', 'crystal meth anonymous'],
    'ca': ['ca', 'cocaine anonymous'],
    'oa': ['oa', 'overeaters anonymous'],
    'smart': ['smart', 'smart recovery'],
    'dharma': ['dharma', 'recovery dharma', 'buddhist'],
    'alanon': ['alanon', 'al-anon', 'al anon', 'alateen'],
    'allrecovery': ['all recovery', 'allrecovery', 'all-recovery', 'secular'],
    'lifering': ['lifering', 'life ring', 'life-ring'],
    'wfs': ['wfs', 'women for sobriety'],
    'cr': ['cr', 'celebrate recovery'],
    'intherooms': ['in the rooms', 'intherooms', 'itr'],
  };

  /// Index cached for the most recently searched list. Keyed by list identity:
  /// every load / refresh hands over a new list object, which rebuilds the
  /// index; the same list object reuses it. A stale index can never serve a
  /// newer list because [MeetingSearchIndex.isCurrentFor] is an identity
  /// check against the list the index was built from.
  static MeetingSearchIndex? _cachedIndex;

  static MeetingSearchIndex _indexFor(List<RecoveryMeeting> meetings) {
    final cached = _cachedIndex;
    if (cached == null || !cached.isCurrentFor(meetings)) {
      final built = MeetingSearchIndex.build(meetings);
      _cachedIndex = built;
      return built;
    }
    return cached;
  }

  /// Calculates Haversine distance in kilometers between two coordinate pairs.
  static double _haversineKm(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371.0;
    final dLat = (lat2 - lat1) * math.pi / 180.0;
    final dLon = (lon2 - lon1) * math.pi / 180.0;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180.0) *
            math.cos(lat2 * math.pi / 180.0) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return r * c;
  }

  /// Day name string for a given day index (0 = Sunday ... 6 = Saturday).
  static String formatDayName(int? day) {
    switch (day) {
      case 0:
        return 'Sunday';
      case 1:
        return 'Monday';
      case 2:
        return 'Tuesday';
      case 3:
        return 'Wednesday';
      case 4:
        return 'Thursday';
      case 5:
        return 'Friday';
      case 6:
        return 'Saturday';
      default:
        return 'Schedule varies';
    }
  }

  /// Extracts city name from meeting address.
  static String extractCity(RecoveryMeeting meeting) {
    if (meeting.address.startsWith('Online')) return 'Online';
    final parts = meeting.address.split(',').map((e) => e.trim()).toList();
    for (final part in parts) {
      if (part.endsWith(', MN') || part == 'MN') {
        final idx = parts.indexOf(part);
        if (idx > 0) return parts[idx - 1];
      }
    }
    final mn = parts.where((p) => p.contains('MN')).toList();
    if (mn.isNotEmpty) {
      final i = parts.indexOf(mn.first);
      if (i > 0) return parts[i - 1];
    }
    return '';
  }

  /// Searches [meetings] matching [query].
  ///
  /// For multi-word queries, every term must match across at least one field of the meeting
  /// (e.g. `"Tuesday AA"` matches meeting with day=Tuesday and fellowship=AA).
  ///
  /// The optional filters narrow the candidate set through the index BEFORE
  /// scoring; with no filters the candidate set is the whole list and results
  /// are identical to [linearSearch]. Filters are caller-supplied only — free-
  /// text query terms are never used to narrow, because a term may match a
  /// meeting through any field (a meeting named "Tuesday Group" that meets on
  /// Wednesday still matches the term "tuesday" through its name, so a weekday
  /// index must not be applied to it).
  static List<MeetingSearchResult> search({
    required String query,
    required List<RecoveryMeeting> meetings,
    double? userLat,
    double? userLon,
    String? region,
    int? weekday,
    String? timeBucket,
    String? type,
    double? north,
    double? south,
    double? east,
    double? west,
    double? maxDistanceKm,
  }) {
    return _indexFor(meetings).search(
      query: query,
      userLat: userLat,
      userLon: userLon,
      region: region,
      weekday: weekday,
      timeBucket: timeBucket,
      type: type,
      north: north,
      south: south,
      east: east,
      west: west,
      maxDistanceKm: maxDistanceKm,
    );
  }

  /// The original linear scan, kept verbatim as the equivalence oracle for
  /// the indexed search: `search` with no filters must return the same
  /// ordered results as this method on the same list. Test-only.
  @visibleForTesting
  static List<MeetingSearchResult> linearSearch({
    required String query,
    required List<RecoveryMeeting> meetings,
    double? userLat,
    double? userLon,
  }) {
    final terms = _termsFor(query);
    if (terms == null) return const [];

    final results = <MeetingSearchResult>[];

    for (final meeting in meetings) {
      final match = _evaluateMeeting(
        meeting: meeting,
        cleanQuery: query.trim().toLowerCase(),
        terms: terms,
        userLat: userLat,
        userLon: userLon,
      );
      if (match != null) {
        results.add(match);
      }
    }

    _sortResults(results);
    return results;
  }

  /// Lowercased query terms, or null when the query carries no terms.
  static List<String>? _termsFor(String query) {
    final cleanQuery = query.trim().toLowerCase();
    if (cleanQuery.isEmpty) return null;
    final terms = cleanQuery.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    if (terms.isEmpty) return null;
    return terms;
  }

  /// Sort by descending score, then ascending distance.
  static void _sortResults(List<MeetingSearchResult> results) {
    results.sort((a, b) {
      final cmp = b.score.compareTo(a.score);
      if (cmp != 0) return cmp;
      if (a.distanceKm != null && b.distanceKm != null) {
        return a.distanceKm!.compareTo(b.distanceKm!);
      }
      return 0;
    });
  }

  static MeetingSearchResult? _evaluateMeeting({
    required RecoveryMeeting meeting,
    required String cleanQuery,
    required List<String> terms,
    double? userLat,
    double? userLon,
  }) {
    final nameLower = meeting.name.toLowerCase();
    final addressLower = meeting.address.toLowerCase();
    final cityLower = extractCity(meeting).toLowerCase();
    final fellowshipCode = meeting.fellowship.toLowerCase();
    final fellowshipDisplay = meeting.fellowshipEnum.displayName.toLowerCase();
    final fellowshipWords = fellowshipDisplay.split(RegExp(r'[\s\-/]+'));
    final fellowshipSyns = _fellowshipSynonyms[meeting.fellowshipEnum.code.toLowerCase()] ?? [];
    final daySyns = meeting.day != null ? (_daySynonyms[meeting.day] ?? []) : <String>[];
    final timeLower = meeting.time.toLowerCase();

    // Verification: EVERY term must match at least one field
    for (final term in terms) {
      final matchesName = nameLower.contains(term);
      final matchesAddress = addressLower.contains(term) || cityLower.contains(term);
      final matchesFellowship = fellowshipCode == term ||
          fellowshipWords.any((w) => w == term || w.startsWith(term) || (term.length >= 4 && w.contains(term))) ||
          fellowshipSyns.any((s) => s == term || s.startsWith(term) || (term.length >= 3 && term.startsWith(s)));
      final matchesDay = daySyns.any((s) => s.startsWith(term) || term.startsWith(s));
      final matchesTime = timeLower.contains(term);

      if (!matchesName && !matchesAddress && !matchesFellowship && !matchesDay && !matchesTime) {
        return null; // Term missed all fields -> excluded
      }
    }

    // Ranking Score computation
    var score = 0;

    // 1. Exact meeting-name match
    if (nameLower == cleanQuery) {
      score += 1000;
    }
    // 2. Meeting-name prefix match
    else if (nameLower.startsWith(cleanQuery)) {
      score += 500;
    }
    // 3. Meeting-name substring match
    else if (nameLower.contains(cleanQuery)) {
      score += 300;
    }

    // Term-by-term scoring
    for (final term in terms) {
      if (nameLower.contains(term)) {
        score += 100;
      }
      if (addressLower.contains(term) || cityLower.contains(term)) {
        score += 60;
      }
      if (fellowshipCode == term ||
          fellowshipWords.any((w) => w == term || w.startsWith(term)) ||
          fellowshipSyns.any((s) => s == term || s.startsWith(term))) {
        score += 40;
      }
      if (daySyns.any((s) => s.startsWith(term) || term.startsWith(s))) {
        score += 30;
      }
      if (timeLower.contains(term)) {
        score += 15;
      }
    }

    // Distance calculation & subtle proximity boost (tiebreaker)
    double? distKm;
    if (userLat != null && userLon != null && meeting.hasLocation) {
      distKm = _haversineKm(userLat, userLon, meeting.latitude, meeting.longitude);
      // Small proximity bonus up to 10 points for closer meetings
      score += (10.0 / (1.0 + distKm * 0.1)).round();
    }

    return MeetingSearchResult(
      meeting: meeting,
      score: score,
      distanceKm: distKm,
    );
  }
}

// Index shape adapted from TSML-UI (MIT License) — tsml-ui load/index shape:
// indexes by region, time, weekday, and type built once at load, plus a
// distance/bounds structure. Copyright (c) 2023 Code for Recovery.
//
// Unlike TSML-UI, the indexes here hold meeting objects (not slugs), the
// region key is the meeting city, and the spatial structure is a
// latitude-sorted list with binary search instead of a computed bounds box.

/// In-memory indexes over one meeting-list snapshot, built once per data load.
///
/// The index is immutable after [build]: it snapshots the source list, so a
/// later load / refresh must hand over a new list object (which is what
/// [MeetingFinderService.refresh] and the map screen already do — they
/// reassign the list rather than mutating it in place). [isCurrentFor] is an
/// identity check against that list, so a stale index can never serve results
/// from an older list.
class MeetingSearchIndex {
  /// Time buckets, following the TSML-UI load shape: a meeting may belong to
  /// several buckets (e.g. 11:30 is both morning and midday). Undated
  /// meetings (no `minutes`) land in [bucketAppointment], as in TSML-UI.
  static const String bucketMorning = 'morning';
  static const String bucketMidday = 'midday';
  static const String bucketEvening = 'evening';
  static const String bucketNight = 'night';
  static const String bucketAppointment = 'appointment';

  /// Buckets for a minutes-past-midnight value, per the TSML-UI windows:
  /// morning 04:00–11:59, midday 11:00–16:59, evening 16:00–20:59,
  /// night 20:00–04:59.
  static List<String> timeBucketsFor(int? minutes) {
    if (minutes == null) return const [bucketAppointment];
    final buckets = <String>[];
    if (minutes >= 240 && minutes < 720) buckets.add(bucketMorning);
    if (minutes >= 660 && minutes < 1020) buckets.add(bucketMidday);
    if (minutes >= 960 && minutes < 1260) buckets.add(bucketEvening);
    if (minutes >= 1200 || minutes < 300) buckets.add(bucketNight);
    return buckets;
  }

  /// The list this index was built from; used only for the identity check in
  /// [isCurrentFor], never read for data after the build.
  final List<RecoveryMeeting> _source;

  /// Immutable snapshot of the source list, in original order.
  final List<RecoveryMeeting> _all;

  /// Region index: lowercase city (via [MeetingSearchService.extractCity]).
  final Map<String, List<RecoveryMeeting>> _byRegion;

  /// Weekday index: `day` (0 = Sunday ... 6 = Saturday).
  final Map<int, List<RecoveryMeeting>> _byWeekday;

  /// Time-bucket index: a meeting appears in every bucket it belongs to.
  final Map<String, List<RecoveryMeeting>> _byTimeBucket;

  /// Type/fellowship index: lowercase fellowship code and lowercase
  /// meeting-type string (e.g. `aa`, `open discussion`).
  final Map<String, List<RecoveryMeeting>> _byType;

  /// Spatial index: meetings with a location, sorted by latitude ascending.
  /// Bounds queries binary-search the latitude window and then filter
  /// longitude; distance queries take a bounding box first and then apply
  /// the exact Haversine check. No geo library is involved.
  final List<RecoveryMeeting> _byLatitude;

  MeetingSearchIndex._({
    required this._source,
    required this._all,
    required this._byRegion,
    required this._byWeekday,
    required this._byTimeBucket,
    required this._byType,
    required this._byLatitude,
  });

  /// Builds all indexes in a single pass over [meetings].
  factory MeetingSearchIndex.build(List<RecoveryMeeting> meetings) {
    final all = List<RecoveryMeeting>.unmodifiable(meetings);
    final byRegion = <String, List<RecoveryMeeting>>{};
    final byWeekday = <int, List<RecoveryMeeting>>{};
    final byTimeBucket = <String, List<RecoveryMeeting>>{};
    final byType = <String, List<RecoveryMeeting>>{};
    final byLatitude = <RecoveryMeeting>[];

    for (final meeting in all) {
      final city = MeetingSearchService.extractCity(meeting).toLowerCase();
      if (city.isNotEmpty) {
        (byRegion[city] ??= []).add(meeting);
      }
      if (meeting.day != null) {
        (byWeekday[meeting.day!] ??= []).add(meeting);
      }
      for (final bucket in timeBucketsFor(meeting.minutes)) {
        (byTimeBucket[bucket] ??= []).add(meeting);
      }
      final fellowshipKey = meeting.fellowshipEnum.code.toLowerCase();
      (byType[fellowshipKey] ??= []).add(meeting);
      final typeKey = meeting.type.trim().toLowerCase();
      if (typeKey.isNotEmpty && typeKey != fellowshipKey) {
        (byType[typeKey] ??= []).add(meeting);
      }
      if (meeting.hasLocation) {
        byLatitude.add(meeting);
      }
    }
    byLatitude.sort((a, b) => a.latitude.compareTo(b.latitude));

    return MeetingSearchIndex._(
      source: meetings,
      all: all,
      byRegion: byRegion,
      byWeekday: byWeekday,
      byTimeBucket: byTimeBucket,
      byType: byType,
      byLatitude: byLatitude,
    );
  }

  /// Number of meetings in the snapshot.
  int get length => _all.length;

  /// True only when [meetings] is the exact list object this index was built
  /// from (and still the same length — a guard against in-place truncation).
  /// The source list must not be mutated in place after the build; loads and
  /// refreshes hand over a new list, which makes this check fail and forces
  /// a rebuild.
  bool isCurrentFor(List<RecoveryMeeting> meetings) =>
      identical(meetings, _source) && meetings.length == _all.length;

  /// Narrows the snapshot to the meetings matching every supplied filter,
  /// intersecting smallest-first. With no filters, returns the whole snapshot
  /// in original order. The result is always in original list order, so
  /// scoring ties sort exactly as the linear scan does.
  List<RecoveryMeeting> candidates({
    String? region,
    int? weekday,
    String? timeBucket,
    String? type,
    double? north,
    double? south,
    double? east,
    double? west,
    double? maxDistanceKm,
    double? userLat,
    double? userLon,
  }) {
    final lists = <List<RecoveryMeeting>>[];

    if (region != null) {
      final hit = _byRegion[region.trim().toLowerCase()];
      if (hit == null) return const [];
      lists.add(hit);
    }
    if (weekday != null) {
      final hit = _byWeekday[weekday];
      if (hit == null) return const [];
      lists.add(hit);
    }
    if (timeBucket != null) {
      final hit = _byTimeBucket[timeBucket.trim().toLowerCase()];
      if (hit == null) return const [];
      lists.add(hit);
    }
    if (type != null) {
      final hit = _byType[type.trim().toLowerCase()];
      if (hit == null) return const [];
      lists.add(hit);
    }
    if (north != null || south != null || east != null || west != null) {
      // A missing edge is unbounded. Antimeridian wrap (west > east) is not
      // supported; the Minnesota directory never crosses it.
      lists.add(_inBounds(
        south ?? -90.0,
        north ?? 90.0,
        west ?? -180.0,
        east ?? 180.0,
      ));
    }
    if (maxDistanceKm != null && userLat != null && userLon != null) {
      lists.add(_withinDistance(userLat, userLon, maxDistanceKm));
    }

    if (lists.isEmpty) return _all;

    lists.sort((a, b) => a.length.compareTo(b.length));
    final smallest = lists.first;
    final rest = lists.skip(1).map((l) => l.toSet()).toList();
    final kept = smallest.where((m) => rest.every((s) => s.contains(m))).toSet();
    if (kept.isEmpty) return const [];
    // Restore original list order (the smallest list may be latitude order).
    // One cheap identity-set pass; the expensive scoring still runs only on
    // the narrowed set.
    return _all.where(kept.contains).toList();
  }

  /// Indexed search: narrows candidates through the indexes first, then
  /// scores exactly as [MeetingSearchService.linearSearch] does. With no
  /// filters the results are identical — same meetings, same scores, same
  /// order — to the linear scan.
  List<MeetingSearchResult> search({
    required String query,
    double? userLat,
    double? userLon,
    String? region,
    int? weekday,
    String? timeBucket,
    String? type,
    double? north,
    double? south,
    double? east,
    double? west,
    double? maxDistanceKm,
  }) {
    final terms = MeetingSearchService._termsFor(query);
    if (terms == null) return const [];
    final cleanQuery = query.trim().toLowerCase();

    final results = <MeetingSearchResult>[];
    for (final meeting in candidates(
      region: region,
      weekday: weekday,
      timeBucket: timeBucket,
      type: type,
      north: north,
      south: south,
      east: east,
      west: west,
      maxDistanceKm: maxDistanceKm,
      userLat: userLat,
      userLon: userLon,
    )) {
      final match = MeetingSearchService._evaluateMeeting(
        meeting: meeting,
        cleanQuery: cleanQuery,
        terms: terms,
        userLat: userLat,
        userLon: userLon,
      );
      if (match != null) {
        results.add(match);
      }
    }

    MeetingSearchService._sortResults(results);
    return results;
  }

  /// Meetings with a location inside the latitude/longitude box, via binary
  /// search on the latitude-sorted list.
  List<RecoveryMeeting> _inBounds(double south, double north, double west, double east) {
    final lo = _lowerBoundLat(south);
    final hi = _upperBoundLat(north);
    final out = <RecoveryMeeting>[];
    for (var i = lo; i < hi; i++) {
      final meeting = _byLatitude[i];
      if (meeting.longitude >= west && meeting.longitude <= east) {
        out.add(meeting);
      }
    }
    return out;
  }

  /// Meetings within [maxKm] of the point: bounding-box pre-filter, then the
  /// exact Haversine check. Meetings without a location can never match.
  List<RecoveryMeeting> _withinDistance(double lat, double lon, double maxKm) {
    final latDelta = maxKm / 111.0;
    final lonScale = math.cos(lat * math.pi / 180.0).abs().clamp(0.01, 1.0);
    final lonDelta = maxKm / (111.0 * lonScale);
    return _inBounds(lat - latDelta, lat + latDelta, lon - lonDelta, lon + lonDelta)
        .where((m) =>
            MeetingSearchService._haversineKm(lat, lon, m.latitude, m.longitude) <= maxKm)
        .toList();
  }

  /// First index with latitude >= [lat].
  int _lowerBoundLat(double lat) {
    var lo = 0;
    var hi = _byLatitude.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (_byLatitude[mid].latitude < lat) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return lo;
  }

  /// First index with latitude > [lat].
  int _upperBoundLat(double lat) {
    var lo = 0;
    var hi = _byLatitude.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (_byLatitude[mid].latitude <= lat) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return lo;
  }
}
