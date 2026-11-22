// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter/material.dart';

import '../core/icon_registry.dart';
import '../database/recovery_database.dart';
import '../services/recovery_pet_service.dart';
import '../widgets/app_primitives.dart';

/// Dedicated view for the "Kin Remembers..." memory wall.
/// Shows the user's recovery event history (pet_events) chronologically,
/// newest first, paginated with a "Load more" pattern.
class MemoryWallScreen extends StatefulWidget {
  final RecoveryDatabase database;
  final String? petId;

  const MemoryWallScreen({
    super.key,
    required this.database,
    this.petId,
  });

  @override
  State<MemoryWallScreen> createState() => _MemoryWallScreenState();
}

class _MemoryWallScreenState extends State<MemoryWallScreen> {
  static const int _pageSize = 50;

  late final String _petId;
  late final Stream<List<PetEventRow>> _eventStream;

  @override
  void initState() {
    super.initState();
    _petId = widget.petId ?? RecoveryPetService.defaultPetId;
    _eventStream = widget.database.watchPetEvents(_petId);
  }

  String _formatTimestamp(int ms) {
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    final now = DateTime.now();
    final diff = now.difference(dt);

    if (diff.inDays == 0) {
      if (diff.inHours == 0) {
        return diff.inMinutes <= 1
            ? 'Just now'
            : '${diff.inMinutes}m ago';
      }
      return '${diff.inHours}h ago';
    }
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  String _memoryLine(PetEventRow e) {
    final t = e.eventType;
    if (t.startsWith('milestone_')) {
      return 'Kin remembers your ${t.substring(10)} chip.';
    }
    if (t.startsWith('signoff_step')) {
      return 'Kin remembers step ${t.substring(12)} signed off.';
    }
    if (t.startsWith('worksheet_step')) {
      return 'Kin remembers step ${t.substring(14)} worked through.';
    }
    if (t.startsWith('worksheet_')) {
      return 'Kin remembers a worksheet faced honestly.';
    }
    switch (t) {
      case 'battle_win':
        return 'Kin remembers a Trial won.';
      case 'battle_learned':
        return 'Kin remembers learning something the hard way.';
      case 'goal_complete':
        return 'Kin remembers a weekly goal finished.';
      case 'star':
        return 'Kin remembers a star added to your sky.';
      case 'meeting':
        return 'Kin remembers a room you walked into.';
      // `xp_fellowship_sync` is what XpEngineService writes — the old code wrote
      // a raw `fellowship_sync` event, which matched no case here and rendered
      // as the generic "a moment of care", throwing away the one fact that made
      // the event interesting. Both spellings are handled because the raw event
      // is already in existing users' databases.
      case 'fellowship_sync':
      case 'xp_fellowship_sync':
        return 'Kin remembers being connected with someone.';
      case 'walk':
      case 'walk_verified':
      case 'action_walk_verified':
      case 'walk_manual':
        return 'Kin remembers moving together.';
      case 'wellness':
        return 'Kin remembers the wellness wheel checked.';
      case 'check_in':
      case 'action_check_in':
        return 'Kin remembers a daily check-in.';
      case 'journal':
      case 'action_journal':
        return 'Kin remembers words put to page.';
      case 'gratitude':
      case 'action_gratitude':
        return 'Kin remembers a moment of gratitude.';
      case 'grounding':
      case 'action_grounding':
        return 'Kin remembers grounding breaths taken.';
      case 'meeting_self_report':
      case 'action_meeting_self_report':
        return 'Kin remembers showing up to a meeting.';
      case 'meeting_peer_attestation':
      case 'action_meeting_peer_attestation':
        return 'Kin remembers a fellowship peer handshake.';
      case 'quest_completed':
      case 'action_quest_completed':
        return 'Kin remembers completing a daily quest.';
      case 'battle_completed':
      case 'action_battle_completed':
        return 'Kin remembers standing firm in a Trial.';
      case 'support_intention':
      case 'action_support_intention':
        return 'Kin remembers setting a supportive intention.';
      case 'raid_victory':
        return 'Kin remembers overcoming a collective trial together.';
      case 'step_milestone':
        return 'Kin remembers a step milestone reached.';
      case 'pet_renamed':
        return 'Kin remembers receiving their name.';
      case 'species_ember_kit':
      case 'species_tide_kin':
      case 'species_moss_sprite':
      case 'species_star_whelp':
      case 'species_sovereign_linx':
      case 'species_riverglass_otter':
      case 'species_prairie_ember_hare':
      case 'species_north_star_loon':
        return 'Kin remembers a new form adopted.';
    }
    if (t.startsWith('xp_')) {
      return 'Kin remembers steady recovery growth.';
    }
    if (t.startsWith('relic_')) {
      return 'Kin remembers earning a new Recovery Relic.';
    }
    return 'Kin remembers a moment of care.';
  }

  Color _colorForEvent(String eventType) {
    final scheme = Theme.of(context).colorScheme;
    if (eventType.startsWith('milestone_') ||
        eventType.startsWith('relic_') ||
        eventType.startsWith('xp_')) {
      return scheme.primary;
    }
    if (eventType.startsWith('signoff_')) return scheme.tertiary;
    if (eventType.startsWith('worksheet_')) return scheme.secondary;
    switch (eventType) {
      case 'battle_win':
      case 'battle_completed':
      case 'action_battle_completed':
      case 'raid_victory':
        return scheme.tertiary;
      case 'battle_learned':
      case 'support_intention':
      case 'action_support_intention':
        return scheme.secondary;
      case 'goal_complete':
      case 'quest_completed':
      case 'action_quest_completed':
      case 'star':
      case 'check_in':
      case 'action_check_in':
      case 'step_milestone':
        return scheme.primary;
      case 'meeting':
      case 'meeting_self_report':
      case 'action_meeting_self_report':
      case 'meeting_peer_attestation':
      case 'action_meeting_peer_attestation':
      case 'fellowship_sync':
      case 'xp_fellowship_sync':
        return scheme.secondary;
      case 'walk':
      case 'walk_verified':
      case 'action_walk_verified':
      case 'walk_manual':
      case 'grounding':
      case 'action_grounding':
        return scheme.tertiary;
      case 'wellness':
      case 'journal':
      case 'action_journal':
      case 'gratitude':
      case 'action_gratitude':
      case 'pet_renamed':
        return scheme.primary;
      default:
        return scheme.onSurfaceVariant;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: const Text('Kin Remembers'),
        centerTitle: true,
      ),
      body: StreamBuilder<List<PetEventRow>>(
        stream: _eventStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(
              child: CircularProgressIndicator(color: Theme.of(context).colorScheme.primary),
            );
          }

          final allEvents = snapshot.data ?? const <PetEventRow>[];
          final events = allEvents.take(_pageSize).toList();

          if (events.isEmpty) {
            return _buildEmptyState();
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: events.length + (events.length < allEvents.length ? 1 : 0),
            itemBuilder: (context, index) {
              if (index == events.length) {
                return _buildLoadMoreIndicator(allEvents.length);
              }
              final event = events[index];
              return _buildEventCard(event);
            },
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.auto_awesome_outlined,
              size: 64,
              color: scheme.primary.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              'Your recovery constellation of memories will appear here as you log events.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 16,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Check in, journal, ground, take a walk — each moment becomes a star.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: scheme.outline,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadMoreIndicator(int totalCount) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      alignment: Alignment.center,
      child: Text(
        'Showing $_pageSize of $totalCount memories',
        style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 12),
      ),
    );
  }

  Widget _buildEventCard(PetEventRow event) {
    final color = _colorForEvent(event.eventType);
    final icon = IconRegistry.eventIcon(event.eventType);
    final timeAgo = _formatTimestamp(event.timestamp);
    final hasSparks = event.sparksDelta > 0;

    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      color: Theme.of(context).colorScheme.surfaceContainer.withValues(alpha: 0.7),
      borderColor: color.withValues(alpha: 0.15),
      radius: 14,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _memoryLine(event),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text(
                      timeAgo,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.outline,
                        fontSize: 11,
                      ),
                    ),
                    if (hasSparks) ...[
                      const SizedBox(width: 12),
                      Icon(Icons.auto_awesome,
                          size: 12, color: Theme.of(context).colorScheme.primary),
                      const SizedBox(width: 2),
                      Text(
                        '+${event.sparksDelta} ✦',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
