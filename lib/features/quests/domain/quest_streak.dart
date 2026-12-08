// lib/features/quests/domain/quest_streak.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter/foundation.dart';

// Streak model per Grove's streak design (GPL, ideas-only, clean-room
// reimplementation — no Grove code). Behaviour source is the clean-room spec
// (specs/grove-streak-spec.md): consecutive active days, freeze/excused days,
// non-erasing relapse events, abstain/check-in modes with check-in notes.
//
// A "gap" is the calendar-day difference between successive active days:
// consecutive days have a gap of exactly 1 and never reset; a gap of more
// than 1 day resets the run (the previous run no longer counts) unless every
// missed day in between is excused. Excused days count toward the streak
// length. The streak is never a stored counter: it is derived from the
// active/excused day sets every time it is read, so it cannot go stale.

/// Streak mode: `abstain` counts days without a behaviour, `checkIn`
/// counts days with a completed check-in.
enum QuestStreakMode { abstain, checkIn }

/// One relapse event: a timestamp (backdatable), a free-text reason, and
/// the peak streak length reached before that relapse.
@immutable
class QuestRelapseEvent {
  final DateTime timestamp;
  final String reason;
  final int peakDays;

  const QuestRelapseEvent({
    required this.timestamp,
    required this.reason,
    required this.peakDays,
  });

  Map<String, dynamic> toJson() => {
        'timestamp': timestamp.toIso8601String(),
        'reason': reason,
        'peakDays': peakDays,
      };

  factory QuestRelapseEvent.fromJson(Map<String, dynamic> json) {
    return QuestRelapseEvent(
      timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      reason: json['reason'] as String? ?? '',
      peakDays: (json['peakDays'] as num?)?.toInt() ?? 0,
    );
  }
}

/// One check-in record: when the check-in happened, plus an optional note.
@immutable
class QuestCheckIn {
  final DateTime timestamp;
  final String? note;

  const QuestCheckIn({required this.timestamp, this.note});

  Map<String, dynamic> toJson() => {
        'timestamp': timestamp.toIso8601String(),
        'note': note,
      };

  factory QuestCheckIn.fromJson(Map<String, dynamic> json) {
    return QuestCheckIn(
      timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      note: json['note'] as String?,
    );
  }
}

/// Immutable quest streak: consecutive active days, excused (frozen) days,
/// non-erasing relapse history, and check-in records.
///
/// Days are stored as local calendar-date keys (`yyyy-MM-dd`). Timestamps
/// (relapse / check-in) are stored as ISO-8601 strings.
@immutable
class QuestStreak {
  final QuestStreakMode mode;

  /// Calendar days on which at least one quest / check-in was completed.
  final Set<String> activeDays;

  /// Calendar days the user explicitly marked as excused. Excused days do
  /// not break a run and count toward the streak length.
  final Set<String> excusedDays;

  /// Whether the streak is currently frozen (set by an explicit excuse
  /// action, cleared when the user records an active day after the frozen
  /// span). Freezing is never automatic.
  final bool isFrozen;

  /// The date through which freezes have been synced: excusing days up to
  /// this date folds every missed day up to it into [excusedDays].
  final String? freezeSyncedThrough;

  /// Relapse history, oldest first. Never erased by a later relapse.
  final List<QuestRelapseEvent> relapses;

  /// Per-day check-in records, keyed by calendar-date key. Only populated
  /// in [QuestStreakMode.checkIn].
  final Map<String, QuestCheckIn> checkIns;

  const QuestStreak({
    this.mode = QuestStreakMode.abstain,
    this.activeDays = const {},
    this.excusedDays = const {},
    this.isFrozen = false,
    this.freezeSyncedThrough,
    this.relapses = const [],
    this.checkIns = const {},
  });

  /// Local calendar-date key (`yyyy-MM-dd`) for [day].
  static String dateKey(DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  static DateTime _dateOnly(DateTime day) =>
      DateTime(day.year, day.month, day.day);

  static DateTime? _parseDateKey(String? key) {
    if (key == null) return null;
    final parts = key.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  /// Days that count toward a run: active days plus excused days.
  Set<String> get _countedDays => {...activeDays, ...excusedDays};

  /// Relapse dates (local calendar days) that split runs: a run never
  /// crosses a relapse date — the run restarts the day after.
  Set<String> get _relapseDates =>
      relapses.map((r) => dateKey(r.timestamp)).toSet();

  bool isActiveOn(DateTime day) => activeDays.contains(dateKey(day));

  bool isExcusedOn(DateTime day) => excusedDays.contains(dateKey(day));

  /// Current streak: consecutive counted days ending today, or yesterday
  /// if today has not been completed yet. A gap of more than 1 day between
  /// successive active days ends the run (unless the missed days are
  /// excused); a run never crosses a relapse date.
  int currentStreak({DateTime? asOf}) {
    final anchor = _dateOnly(asOf ?? DateTime.now());
    final counted = _countedDays;
    var cursor = anchor;
    if (!counted.contains(dateKey(cursor))) {
      cursor = cursor.subtract(const Duration(days: 1));
      if (!counted.contains(dateKey(cursor))) return 0;
    }
    final boundary = _latestRelapseOnOrBefore(cursor);
    var length = 0;
    while (counted.contains(dateKey(cursor)) &&
        (boundary == null || cursor.isAfter(boundary))) {
      length++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return length;
  }

  /// Longest single run of consecutive counted days ending on or before
  /// [day]. A run breaks on a gap of more than 1 day and on the day after
  /// a relapse date.
  int longestRunUpTo(DateTime day) {
    final end = _dateOnly(day);
    final counted = _countedDays;
    final relapseDates = _relapseDates;
    final days = counted
        .map(_parseDateKey)
        .whereType<DateTime>()
        .where((d) => !d.isAfter(end))
        .toList()
      ..sort();
    var best = 0;
    var run = 0;
    DateTime? prev;
    for (final d in days) {
      if (prev == null ||
          d.difference(prev).inDays != 1 ||
          relapseDates.contains(dateKey(prev))) {
        run = 1;
      } else {
        run++;
      }
      if (run > best) best = run;
      prev = d;
    }
    return best;
  }

  /// Peak streak: the maximum run ever reached — the current streak, or
  /// the largest `peakDays` across relapse events.
  int get peakDays {
    var peak = currentStreak();
    for (final r in relapses) {
      if (r.peakDays > peak) peak = r.peakDays;
    }
    return peak;
  }

  DateTime? _latestRelapseOnOrBefore(DateTime day) {
    DateTime? latest;
    for (final key in _relapseDates) {
      final d = _parseDateKey(key);
      if (d != null && !d.isAfter(day) && (latest == null || d.isAfter(latest))) {
        latest = d;
      }
    }
    return latest;
  }

  /// Records [day] as an active day (a completed quest / check-in).
  /// Idempotent per day. Clears [isFrozen] once the user is active again
  /// after the frozen span.
  QuestStreak recordActiveDay(DateTime day) {
    final key = dateKey(day);
    final nextActive = Set<String>.from(activeDays)..add(key);
    // The freeze is over once the user is active on or after the latest
    // excused day. An active day strictly before the latest excused day is
    // a backfill and leaves the freeze alone.
    final latestExcused = excusedDays
        .map(_parseDateKey)
        .whereType<DateTime>()
        .fold<DateTime?>(null,
            (max, d) => max == null || d.isAfter(max) ? d : max);
    final frozen = latestExcused != null &&
            _dateOnly(day).isBefore(latestExcused)
        ? isFrozen
        : false;
    return copyWith(activeDays: nextActive, isFrozen: frozen);
  }

  /// Records a check-in for [day] (check-in mode): the day becomes active
  /// and gains a timestamp plus an optional note. A later call with a note
  /// updates the note; a call without a note keeps the existing one.
  QuestStreak recordCheckIn(
    DateTime day, {
    DateTime? at,
    String? note,
  }) {
    final key = dateKey(day);
    final next = recordActiveDay(day);
    final nextCheckIns = Map<String, QuestCheckIn>.from(next.checkIns);
    final existing = nextCheckIns[key];
    nextCheckIns[key] = QuestCheckIn(
      timestamp: at ?? existing?.timestamp ?? DateTime.now().toUtc(),
      note: note ?? existing?.note,
    );
    return next.copyWith(checkIns: nextCheckIns);
  }

  /// Explicit user action: marks a single [day] as excused. Never
  /// automatic. Sets [isFrozen] and folds the day into
  /// [freezeSyncedThrough].
  QuestStreak markExcused(DateTime day) {
    final key = dateKey(day);
    final nextExcused = Set<String>.from(excusedDays)..add(key);
    final synced = freezeSyncedThrough == null
        ? key
        : (key.compareTo(freezeSyncedThrough!) > 0 ? key : freezeSyncedThrough);
    return copyWith(
      excusedDays: nextExcused,
      isFrozen: true,
      freezeSyncedThrough: synced,
    );
  }

  /// Explicit user action: excuses every missed day up to [through],
  /// folding them into [excusedDays] and recording [through] as
  /// [freezeSyncedThrough]. The fold starts at the earliest recorded
  /// active day and is capped at 365 days back from [through] so a stale
  /// first-active date cannot excuse unbounded history; only days in the
  /// current contiguous run affect the streak count.
  QuestStreak excuseDaysUpTo(DateTime through) {
    final end = _dateOnly(through);
    final nextExcused = Set<String>.from(excusedDays);
    if (activeDays.isNotEmpty) {
      var start = activeDays
          .map(_parseDateKey)
          .whereType<DateTime>()
          .reduce((a, b) => a.isBefore(b) ? a : b);
      final cap = end.subtract(const Duration(days: 365));
      if (start.isBefore(cap)) start = cap;
      var day = start;
      while (!day.isAfter(end)) {
        final key = dateKey(day);
        if (!activeDays.contains(key)) nextExcused.add(key);
        day = day.add(const Duration(days: 1));
      }
    }
    final throughKey = dateKey(end);
    final synced = freezeSyncedThrough == null
        ? throughKey
        : (throughKey.compareTo(freezeSyncedThrough!) > 0
            ? throughKey
            : freezeSyncedThrough);
    return copyWith(
      excusedDays: nextExcused,
      isFrozen: true,
      freezeSyncedThrough: synced,
    );
  }

  /// Logs a relapse: the event is appended (never erased), its `peakDays`
  /// is the longest run reached before the relapse timestamp, and the
  /// current streak restarts from 0 — later active days count only from
  /// the day after the relapse. Active/excused history is kept; only the
  /// run is broken.
  QuestStreak logRelapse({DateTime? at, required String reason}) {
    final when = at ?? DateTime.now().toUtc();
    final event = QuestRelapseEvent(
      timestamp: when,
      reason: reason,
      peakDays: longestRunUpTo(when),
    );
    return copyWith(
      relapses: [...relapses, event],
      isFrozen: false,
    );
  }

  QuestStreak copyWith({
    QuestStreakMode? mode,
    Set<String>? activeDays,
    Set<String>? excusedDays,
    bool? isFrozen,
    String? freezeSyncedThrough,
    List<QuestRelapseEvent>? relapses,
    Map<String, QuestCheckIn>? checkIns,
  }) {
    return QuestStreak(
      mode: mode ?? this.mode,
      activeDays: activeDays ?? this.activeDays,
      excusedDays: excusedDays ?? this.excusedDays,
      isFrozen: isFrozen ?? this.isFrozen,
      freezeSyncedThrough: freezeSyncedThrough ?? this.freezeSyncedThrough,
      relapses: relapses ?? this.relapses,
      checkIns: checkIns ?? this.checkIns,
    );
  }

  Map<String, dynamic> toJson() => {
        'mode': mode.name,
        'activeDays': (activeDays.toList()..sort()),
        'excusedDays': (excusedDays.toList()..sort()),
        'isFrozen': isFrozen,
        'freezeSyncedThrough': freezeSyncedThrough,
        'relapses': relapses.map((r) => r.toJson()).toList(),
        'checkIns': {
          for (final e in checkIns.entries) e.key: e.value.toJson(),
        },
      };

  /// Tolerant read: unknown or missing fields fall back to defaults so a
  /// corrupt stored blob degrades to an empty streak instead of wiping the
  /// user's history by throwing.
  factory QuestStreak.fromJson(Map<String, dynamic> json) {
    QuestStreakMode mode = QuestStreakMode.abstain;
    final rawMode = json['mode'] as String?;
    if (rawMode != null) {
      mode = QuestStreakMode.values.firstWhere(
        (m) => m.name == rawMode,
        orElse: () => QuestStreakMode.abstain,
      );
    }
    Set<String> stringSet(dynamic value) {
      if (value is! List) return {};
      return {
        for (final e in value)
          if (e is String && _parseDateKey(e) != null) e,
      };
    }

    final relapses = <QuestRelapseEvent>[];
    final rawRelapses = json['relapses'];
    if (rawRelapses is List) {
      for (final e in rawRelapses) {
        if (e is Map<String, dynamic>) {
          try {
            relapses.add(QuestRelapseEvent.fromJson(e));
          } catch (_) {
            // Skip a single malformed event; keep the rest.
          }
        } else if (e is Map) {
          try {
            relapses.add(QuestRelapseEvent.fromJson(
                Map<String, dynamic>.from(e)));
          } catch (_) {}
        }
      }
    }
    final checkIns = <String, QuestCheckIn>{};
    final rawCheckIns = json['checkIns'];
    if (rawCheckIns is Map) {
      for (final e in rawCheckIns.entries) {
        final key = e.key.toString();
        if (_parseDateKey(key) == null) continue;
        try {
          final value = e.value;
          if (value is Map<String, dynamic>) {
            checkIns[key] = QuestCheckIn.fromJson(value);
          } else if (value is Map) {
            checkIns[key] =
                QuestCheckIn.fromJson(Map<String, dynamic>.from(value));
          }
        } catch (_) {
          // Skip a single malformed check-in; keep the rest.
        }
      }
    }
    return QuestStreak(
      mode: mode,
      activeDays: stringSet(json['activeDays']),
      excusedDays: stringSet(json['excusedDays']),
      isFrozen: json['isFrozen'] as bool? ?? false,
      freezeSyncedThrough: json['freezeSyncedThrough'] as String?,
      relapses: relapses,
      checkIns: checkIns,
    );
  }
}
