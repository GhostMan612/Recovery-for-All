// lib/features/quests/domain/quest_streak.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter/foundation.dart';

import 'habit_strength.dart';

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

  /// Habit-strength score in [0, 1] (see [habit_strength.dart]). Unlike the
  /// streak length, which is derived from the day sets on every read, the
  /// score is a stored value updated on events: each recorded active day
  /// applies one observation, and each missed day between the last update
  /// and the new event is swept as a missed-day (value 0) observation
  /// first. Excused days are frozen and never decay the score. Use
  /// [strengthAsOf] for the decayed view at a later date without mutating
  /// the stored value.
  final double strengthScore;

  /// Calendar-date key of the last day the strength score was updated
  /// (`null` when no strength observation has ever been recorded).
  final String? strengthUpdatedOn;

  const QuestStreak({
    this.mode = QuestStreakMode.abstain,
    this.activeDays = const {},
    this.excusedDays = const {},
    this.isFrozen = false,
    this.freezeSyncedThrough,
    this.relapses = const [],
    this.checkIns = const {},
    this.strengthScore = 0.0,
    this.strengthUpdatedOn,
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

  /// Habit-strength score decayed forward to [day] without mutating the
  /// stored value: every calendar day after [strengthUpdatedOn] up to and
  /// including [day] counts as one missed-day (value 0) observation,
  /// unless the day is active or excused. Returns the stored
  /// [strengthScore] unchanged when there is no update history or when
  /// [day] is not after the last update.
  ///
  /// The stored score only moves on events (see [recordActiveDay]); this
  /// derived view is how the score is read on a day with no event yet —
  /// the same derived-on-read shape as [currentStreak].
  double strengthAsOf(DateTime day, {double frequency = 1.0}) {
    final lastUpdate = _parseDateKey(strengthUpdatedOn);
    if (lastUpdate == null) return strengthScore;
    final target = _dateOnly(day);
    if (!target.isAfter(lastUpdate)) return strengthScore;
    var score = strengthScore;
    var cursor = lastUpdate.add(const Duration(days: 1));
    while (!cursor.isAfter(target)) {
      final key = dateKey(cursor);
      if (!activeDays.contains(key) && !excusedDays.contains(key)) {
        score = updateHabitStrength(
          previousScore: score,
          checkmarkValue: 0,
          frequency: frequency,
        );
      }
      cursor = cursor.add(const Duration(days: 1));
    }
    return score;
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
  ///
  /// Also advances the habit-strength score ([strengthScore]) when the day
  /// is newly active: missed days between the last strength update and
  /// [day] are swept as missed-day (value 0) observations first (excused
  /// days are frozen and skipped), then [day] itself is applied with
  /// [strengthValue] (1 for a completed check-in, a partial value in
  /// (0, 1) for a partial completion). Re-recording an already-active day
  /// is a no-op for the score, and a backdated day (before
  /// [strengthUpdatedOn]) leaves the stored score alone — the day was
  /// already swept as missed when the later update ran, and the stored
  /// value cannot rewind history.
  QuestStreak recordActiveDay(
    DateTime day, {
    double strengthValue = 1.0,
    double frequency = 1.0,
  }) {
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
    var nextStrength = strengthScore;
    var nextStrengthUpdatedOn = strengthUpdatedOn;
    if (!activeDays.contains(key)) {
      final dayOnly = _dateOnly(day);
      final lastUpdate = _parseDateKey(strengthUpdatedOn);
      if (lastUpdate == null || !dayOnly.isBefore(lastUpdate)) {
        var score = strengthScore;
        if (lastUpdate != null) {
          var cursor = lastUpdate.add(const Duration(days: 1));
          while (cursor.isBefore(dayOnly)) {
            final missedKey = dateKey(cursor);
            if (!activeDays.contains(missedKey) &&
                !excusedDays.contains(missedKey)) {
              score = updateHabitStrength(
                previousScore: score,
                checkmarkValue: 0,
                frequency: frequency,
              );
            }
            cursor = cursor.add(const Duration(days: 1));
          }
        }
        nextStrength = updateHabitStrength(
          previousScore: score,
          checkmarkValue: strengthValue,
          frequency: frequency,
        );
        nextStrengthUpdatedOn = key;
      }
    }
    return copyWith(
      activeDays: nextActive,
      isFrozen: frozen,
      strengthScore: nextStrength,
      strengthUpdatedOn: nextStrengthUpdatedOn,
    );
  }

  /// Records a check-in for [day] (check-in mode): the day becomes active
  /// and gains a timestamp plus an optional note. A later call with a note
  /// updates the note; a call without a note keeps the existing one.
  ///
  /// [value] is the check-in's strength value (1 for a completed
  /// check-in, partial in (0, 1) for a partial completion); it is applied
  /// to the habit-strength score by [recordActiveDay] only when the day
  /// is newly active.
  QuestStreak recordCheckIn(
    DateTime day, {
    DateTime? at,
    String? note,
    double value = 1.0,
    double frequency = 1.0,
  }) {
    final key = dateKey(day);
    final next = recordActiveDay(
      day,
      strengthValue: value,
      frequency: frequency,
    );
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
  ///
  /// The habit-strength score is deliberately left alone by a relapse: a
  /// relapse is neither a check-in nor a missed day, and the score decays
  /// through the missed days that follow it like any other gap.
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
    double? strengthScore,
    String? strengthUpdatedOn,
  }) {
    return QuestStreak(
      mode: mode ?? this.mode,
      activeDays: activeDays ?? this.activeDays,
      excusedDays: excusedDays ?? this.excusedDays,
      isFrozen: isFrozen ?? this.isFrozen,
      freezeSyncedThrough: freezeSyncedThrough ?? this.freezeSyncedThrough,
      relapses: relapses ?? this.relapses,
      checkIns: checkIns ?? this.checkIns,
      strengthScore: strengthScore ?? this.strengthScore,
      strengthUpdatedOn: strengthUpdatedOn ?? this.strengthUpdatedOn,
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
        'strengthScore': strengthScore,
        'strengthUpdatedOn': strengthUpdatedOn,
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
      // Stored before this change? Defaults to an unscored streak.
      strengthScore:
          ((json['strengthScore'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 1.0),
      strengthUpdatedOn: _parseDateKey(json['strengthUpdatedOn'] as String?) !=
              null
          ? json['strengthUpdatedOn'] as String
          : null,
    );
  }
}
