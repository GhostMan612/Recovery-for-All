// lib/features/game/domain/codex_models.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter/foundation.dart';

@immutable
class CodexEntry {
  final String id;
  final String category;
  final String linkedMonsterId;
  final String title;
  final String whatHappensInBrain;
  final String tacticalCounter;
  final String compassionateReminder;

  const CodexEntry({
    required this.id,
    required this.category,
    required this.linkedMonsterId,
    required this.title,
    required this.whatHappensInBrain,
    required this.tacticalCounter,
    required this.compassionateReminder,
  });

  factory CodexEntry.fromJson(Map<String, dynamic> json) {
    return CodexEntry(
      id: json['id'] as String,
      category: json['category'] as String,
      linkedMonsterId: (json['linkedMonsterId'] as String?) ?? '',
      title: json['title'] as String,
      whatHappensInBrain: json['whatHappensInBrain'] as String,
      tacticalCounter: json['tacticalCounter'] as String,
      compassionateReminder: json['compassionateReminder'] as String,
    );
  }
}
