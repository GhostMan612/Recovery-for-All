// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter/material.dart';

class IconRegistry {
  IconRegistry._();

  static const Map<String, IconData> eventIcons = {
    'battle_win': Icons.shield_outlined,
    'battle_learned': Icons.school_outlined,
    'goal_complete': Icons.flag_outlined,
    'star': Icons.star_outline,
    'meeting': Icons.groups_outlined,
    'walk': Icons.directions_walk_outlined,
    'walk_verified': Icons.directions_walk_outlined,
    'walk_manual': Icons.directions_walk,
    'wellness': Icons.favorite_border,
    'check_in': Icons.favorite_outline,
    'journal': Icons.book_outlined,
    'gratitude': Icons.sentiment_satisfied_outlined,
    'grounding': Icons.air_outlined,
    'meeting_self_report': Icons.groups_outlined,
    'meeting_peer_attestation': Icons.handshake_outlined,
    'quest_completed': Icons.flag_outlined,
    'battle_completed': Icons.shield_outlined,
    'support_intention': Icons.volunteer_activism_outlined,
    'raid_victory': Icons.bolt_outlined,
    'step_milestone': Icons.stairs_outlined,
    'pet_renamed': Icons.edit_outlined,
    'action_check_in': Icons.favorite_outline,
    'action_journal': Icons.book_outlined,
    'action_gratitude': Icons.sentiment_satisfied_outlined,
    'action_grounding': Icons.air_outlined,
    'action_meeting_self_report': Icons.groups_outlined,
    'action_meeting_peer_attestation': Icons.handshake_outlined,
    'action_walk_verified': Icons.directions_walk_outlined,
    'action_quest_completed': Icons.flag_outlined,
    'action_battle_completed': Icons.shield_outlined,
    'action_support_intention': Icons.volunteer_activism_outlined,
  };

  static const Map<String, IconData> toolIcons = {
    'Encrypted Journal': Icons.lock_outline,
    'Daily Reflections': Icons.menu_book_outlined,
    'Urge Surfing Timer': Icons.self_improvement,
    'Meditation Timer': Icons.timer_outlined,
    'Cost-Benefit Analysis': Icons.balance,
    'Meeting Finder': Icons.map_outlined,
    'Medicine Wheel': Icons.auto_awesome_outlined,
    'Wellness Check-In': Icons.donut_large_outlined,
  };

  static IconData eventIcon(String eventType) {
    if (eventType.startsWith('milestone_')) return Icons.emoji_events_outlined;
    if (eventType.startsWith('signoff_')) return Icons.verified_outlined;
    if (eventType.startsWith('worksheet_')) {
      return Icons.assignment_turned_in_outlined;
    }
    if (eventType.startsWith('xp_')) return Icons.trending_up_outlined;
    if (eventType.startsWith('relic_')) return Icons.workspace_premium_outlined;
    return eventIcons[eventType] ?? Icons.circle_outlined;
  }

  static IconData toolIcon(String tool) =>
      toolIcons[tool] ?? Icons.handyman_outlined;
}
