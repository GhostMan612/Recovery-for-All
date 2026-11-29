// lib/features/playbook/domain/tactical_playbook.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter/foundation.dart';

/// Pre-committed high-risk situation briefing & GO-Code contingency plan
/// adapted from tactical pre-planning architecture into offline SUD care.
@immutable
class TacticalPlaybook {
  final String id;
  final String eventName;
  final String situationBriefing;
  final List<String> pocketKit;
  final String goAlphaSignal;
  final String goAlphaAction;
  final String goBravoTrigger;
  final String goBravoScript;
  final String goCharlieThreshold;
  final String goCharlieExitPlan;
  final bool isPinnedActive;
  final int updatedAtMs;

  const TacticalPlaybook({
    required this.id,
    required this.eventName,
    required this.situationBriefing,
    this.pocketKit = const [],
    required this.goAlphaSignal,
    required this.goAlphaAction,
    required this.goBravoTrigger,
    required this.goBravoScript,
    required this.goCharlieThreshold,
    required this.goCharlieExitPlan,
    this.isPinnedActive = false,
    this.updatedAtMs = 0,
  });

  TacticalPlaybook copyWith({
    String? id,
    String? eventName,
    String? situationBriefing,
    List<String>? pocketKit,
    String? goAlphaSignal,
    String? goAlphaAction,
    String? goBravoTrigger,
    String? goBravoScript,
    String? goCharlieThreshold,
    String? goCharlieExitPlan,
    bool? isPinnedActive,
    int? updatedAtMs,
  }) {
    return TacticalPlaybook(
      id: id ?? this.id,
      eventName: eventName ?? this.eventName,
      situationBriefing: situationBriefing ?? this.situationBriefing,
      pocketKit: pocketKit ?? this.pocketKit,
      goAlphaSignal: goAlphaSignal ?? this.goAlphaSignal,
      goAlphaAction: goAlphaAction ?? this.goAlphaAction,
      goBravoTrigger: goBravoTrigger ?? this.goBravoTrigger,
      goBravoScript: goBravoScript ?? this.goBravoScript,
      goCharlieThreshold: goCharlieThreshold ?? this.goCharlieThreshold,
      goCharlieExitPlan: goCharlieExitPlan ?? this.goCharlieExitPlan,
      isPinnedActive: isPinnedActive ?? this.isPinnedActive,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'eventName': eventName,
        'situationBriefing': situationBriefing,
        'pocketKit': pocketKit,
        'goAlphaSignal': goAlphaSignal,
        'goAlphaAction': goAlphaAction,
        'goBravoTrigger': goBravoTrigger,
        'goBravoScript': goBravoScript,
        'goCharlieThreshold': goCharlieThreshold,
        'goCharlieExitPlan': goCharlieExitPlan,
        'isPinnedActive': isPinnedActive,
        'updatedAtMs': updatedAtMs,
      };

  factory TacticalPlaybook.fromJson(Map<String, dynamic> json) {
    return TacticalPlaybook(
      id: (json['id'] as String?) ?? 'playbook_custom',
      eventName: (json['eventName'] as String?) ?? '',
      situationBriefing: (json['situationBriefing'] as String?) ?? '',
      pocketKit: (json['pocketKit'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      goAlphaSignal: (json['goAlphaSignal'] as String?) ?? '',
      goAlphaAction: (json['goAlphaAction'] as String?) ?? '',
      goBravoTrigger: (json['goBravoTrigger'] as String?) ?? '',
      goBravoScript: (json['goBravoScript'] as String?) ?? '',
      goCharlieThreshold: (json['goCharlieThreshold'] as String?) ?? '',
      goCharlieExitPlan: (json['goCharlieExitPlan'] as String?) ?? '',
      isPinnedActive: json['isPinnedActive'] as bool? ?? false,
      updatedAtMs: (json['updatedAtMs'] as num?)?.toInt() ?? 0,
    );
  }

  /// Four pre-built recovery contingency templates ready in 1 tap.
  static const List<TacticalPlaybook> starterTemplates = [
    TacticalPlaybook(
      id: 'tpl_social_event',
      eventName: 'Celebration / Open Bar Event',
      situationBriefing:
          'Loud social venue where alcohol or substances are handed out freely.',
      pocketKit: [
        'Independent ride / car keys in my pocket',
        'Sparkling water with lime already in hand',
        'Safe support contact on speed-dial',
      ],
      goAlphaSignal: 'Scanning the bar or romanticizing just one drink.',
      goAlphaAction: 'Step to restroom or fresh air for 3 minutes & Urge Surf.',
      goBravoTrigger: 'Someone insists "Come on, have just one with us."',
      goBravoScript: '"I\'m sticking with soda tonight — great to see you!"',
      goCharlieThreshold: 'Craving stays above 7/10 for 10+ minutes.',
      goCharlieExitPlan:
          'Leave without long goodbyes, drive home or call Sponsor immediately.',
    ),
    TacticalPlaybook(
      id: 'tpl_payday_friday',
      eventName: 'Payday Friday Commute',
      situationBriefing:
          'Direct deposit clears after an exhausting week along an old route.',
      pocketKit: [
        'Groceries ordered / dinner prepped before 4 PM',
        'Excess cash left at home; card lock/transfer ready',
        'Podcast or trusted friend on phone for drive home',
      ],
      goAlphaSignal: 'Feeling resentful that "I earned an escape tonight."',
      goAlphaAction: 'Eat a real meal first (HALT check) and run Urge Surf.',
      goBravoTrigger: 'Mind urges "Just pull over at the old spot for snacks."',
      goBravoScript: '"Take the lit bypass street straight home — no detours."',
      goCharlieThreshold: 'Hands shaking or strong tunnel vision to buy/use.',
      goCharlieExitPlan:
          'Call Sponsor/peer while driving straight to safe meeting or home.',
    ),
    TacticalPlaybook(
      id: 'tpl_family_tension',
      eventName: 'Difficult Family Conversation',
      situationBriefing:
          'Old grievances or blame tend to spike shame and urge to numb out.',
      pocketKit: [
        'Clear time cap (90 minutes max)',
        'Own transportation parked unblocked on street',
        'Reminder card: someone else\'s anger is not my relapse ticket',
      ],
      goAlphaSignal: 'Chest tightness, jaw clenching, or urge to snap back.',
      goAlphaAction: 'Excuse yourself for cold water on wrists + 5 slow breaths.',
      goBravoTrigger: 'Conversation turns circular or personal attacks start.',
      goBravoScript:
          '"I care about us, so I\'m pausing this talk for tonight so we stay respectful."',
      goCharlieThreshold: 'Escalation keeps spiking after two boundary pauses.',
      goCharlieExitPlan: 'Pick up coat, depart calmly, log grounding in car.',
    ),
    TacticalPlaybook(
      id: 'tpl_lonely_weekend',
      eventName: 'Unstructured Lonely Weekend',
      situationBriefing:
          'Long silent evening with zero plans where boredom feels heavy.',
      pocketKit: [
        'Two scheduled anchors (meeting + daytime walk)',
        'Warm food & clean sheets ready early',
        'Phone charged in living room overnight',
      ],
      goAlphaSignal: 'Refreshing old contacts or scrolling aimlessly past 9 PM.',
      goAlphaAction: 'Open Daily Scenarios or Lantern Walk + hot tea reset.',
      goBravoTrigger: 'An acquaintance texts "Bored? Come slide through."',
      goBravoScript:
          '"Thanks for checking in, turning in early tonight — catch you later."',
      goCharlieThreshold: 'Strong isolation spiral lasting over 30 minutes.',
      goCharlieExitPlan:
          'Join an online meeting from Community tab or call Sponsor.',
    ),
  ];
}
