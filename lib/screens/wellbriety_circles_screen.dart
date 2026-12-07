// lib/screens/wellbriety_circles_screen.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:math';

import 'package:flutter/material.dart';

import '../core/resources/external_launch_helper.dart';
import '../features/circle/application/cooperative_quest_coordinator.dart';
import '../features/circle/domain/cooperative_quest.dart';
import '../features/circle/domain/quest_contribution.dart';
import '../features/circle/ui/cooperative_quest_card.dart';
import '../services/fellowship_attestation_service.dart';

class _Circle {
  final String name;
  final String location;
  final String flyerUrl;
  const _Circle(this.name, this.location, this.flyerUrl);
}

/// Curated directory of White Bison Wellbriety circles.
///
/// Schedules and Zoom credentials live inside each official flyer image, so
/// tiles deep-link to the live flyer instead of copying details that would go
/// stale. Data courtesy of White Bison (whitebison.org).
///
/// The "Circle Quests" section at the top wires the cooperative-quest slice
/// (D1): a [CooperativeQuestCoordinator] renders one [CooperativeQuestCard]
/// per quest, with join / leave / contribute fully working. Membership,
/// contribution counts, and processed contribution ids persist in
/// SharedPreferences ([CooperativeQuestCoordinator.prefsKey]), so progress
/// survives a restart. The local actor is the fellowship Ed25519 public key
/// — the same per-install peer identity the circle sync outbox uses
/// (`SyncOutboxCoordinator.localOwnerKeyHash`) — never the sponsor signing
/// key and never a peer-chosen alias.
class WellbrietyCirclesScreen extends StatefulWidget {
  const WellbrietyCirclesScreen({
    super.key,
    this.coordinator,
    this.actorRef,
  });

  /// Injected for tests; production creates its own coordinator.
  final CooperativeQuestCoordinator? coordinator;

  /// Injected for tests; production resolves the fellowship public key.
  final String? actorRef;

  @override
  State<WellbrietyCirclesScreen> createState() =>
      _WellbrietyCirclesScreenState();
}

class _WellbrietyCirclesScreenState extends State<WellbrietyCirclesScreen> {
  late final CooperativeQuestCoordinator _coordinator;
  late final bool _ownsCoordinator;
  String? _actorRef;
  bool _identityFailed = false;
  int _contributionSeq = 0;

  static const List<_Circle> _circles = [
    _Circle('White Bison Sunday Night Meeting', 'Virtual',
        'https://whitebison.org/wp-content/uploads/2025/02/Sunday-Night-Meeting-Flyer.png'),
    _Circle('Red Road Journey to R Shuka', 'Virtual',
        'https://whitebison.org/wp-content/uploads/2026/08/08-2026-Red-Road-Journey-to-R-Shuka.jpg'),
    _Circle('Mashkiwizii Manido Sharing Circle & Book Study', 'Virtual',
        'https://whitebison.org/wp-content/uploads/2026/08/08-2026-Nat-Su-Online-Meeting.jpg'),
    _Circle('Arizona Wellbriety Recovery Meetings', 'Arizona & Virtual',
        'https://whitebison.org/wp-content/uploads/2026/04/04-2026-AZ-WELLBRIETY-RECOVERY-MEETING-SCHEDULE-pdf.jpg'),
    _Circle('Puyallup Tribe Re-Entry Meetings', 'Tacoma, WA & Virtual',
        'https://whitebison.org/wp-content/uploads/2026/04/04-2026-Puyallup-Tribe-Reentry-Meetings.png'),
    _Circle('ITCC Mending Basket Red Road', 'Willits, CA & Virtual',
        'https://whitebison.org/wp-content/uploads/2026/03/03-2026-ITCC-Mending-Basket-Red-Road-2026-pdf.jpg'),
    _Circle('Wellbriety.Online Women\'s Circle', 'Virtual',
        'https://whitebison.org/wp-content/uploads/2024/03/02-2024-Wellbriety.Online-New-womens-Wellbriety-Sat-flyer-2.jpg'),
    _Circle('Wellbriety.Online Men\'s Sacred Circle', 'Virtual',
        'https://whitebison.org/wp-content/uploads/2024/03/02-2024-New-Mens-Wellbriety-Thurs.jpg'),
    _Circle('Two Spirit Nation', 'Virtual',
        'https://whitebison.org/wp-content/uploads/2024/04/04-2024-Two-Spirit-Nation.jpeg'),
    _Circle('Youth Red Road to Wellbriety', 'Virtual',
        'https://whitebison.org/wp-content/uploads/2022/03/Youth-RR-Meeiting-_Glory-Lewis-464x600.jpg'),
    _Circle('Morning Star Wellbriety', 'Virtual',
        'https://whitebison.org/wp-content/uploads/2024/01/Untitled-408-x-528-px.png'),
    _Circle('Wellbriety Ireland', 'Virtual',
        'https://whitebison.org/wp-content/uploads/2025/01/01-2025-Wellbriety-Ireland-Zoom-Meeting.jpg'),
  ];

  static const String _allFlyersUrl =
      'https://whitebison.org/wellbriety-meeting-flyers/';
  static const String _inTheRoomsUrl = 'https://www.intherooms.com/home/';
  static const String _circleMeetingsUrl =
      'https://whitebison.org/circle-meetings/';
  static const String _meditationUrl =
      'https://wellbrietymovement.com/meditations/';

  @override
  void initState() {
    super.initState();
    _ownsCoordinator = widget.coordinator == null;
    _coordinator =
        widget.coordinator ?? CooperativeQuestCoordinator();
    _actorRef = widget.actorRef;
    // P-RT-5: a failed quest persist rolls the coordinator back and
    // increments persistFailures; surface it so the user knows the tap
    // did not stick instead of seeing joined state that will not
    // survive a restart.
    _coordinator.persistFailures.addListener(_onQuestPersistFailed);
    _loadQuestState();
  }

  @override
  void dispose() {
    _coordinator.persistFailures.removeListener(_onQuestPersistFailed);
    if (_ownsCoordinator) _coordinator.dispose();
    super.dispose();
  }

  void _onQuestPersistFailed() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        content: Text(
          "Couldn't save your Circle Quest change — it was undone. "
          'Please try again.',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
        ),
      ),
    );
  }

  Future<void> _loadQuestState() async {
    await _coordinator.restore();
    final actorRef = _actorRef;
    if (actorRef == null) {
      try {
        final resolved =
            await FellowshipAttestationService.publicKeyB64();
        if (!mounted) return;
        setState(() => _actorRef = resolved);
      } catch (_) {
        // Secure storage unreadable: the quests section renders an
        // honest unavailable note instead of fake buttons.
        if (!mounted) return;
        setState(() => _identityFailed = true);
      }
    } else if (mounted) {
      setState(() {});
    }
  }

  Future<void> _open(BuildContext context, String url, String title) {
    return ExternalLaunchHelper.openUrl(context, url, label: title);
  }

  /// One contribution per tap. The id is unique per tap (timestamp +
  /// per-screen sequence + random salt); the coordinator also dedupes by
  /// it, so a double-tap can never count twice.
  String _newContributionId(CooperativeQuest quest) {
    final salt = Random.secure().nextInt(1 << 32);
    return '${quest.questId}:${_actorRef!}:'
        '${DateTime.now().toUtc().millisecondsSinceEpoch}:'
        '${_contributionSeq++}:$salt';
  }

  void _contribute(CooperativeQuest quest) {
    final actorRef = _actorRef;
    if (actorRef == null) return;
    _coordinator.submitContribution(
      CircleQuestContribution(
        contributionId: _newContributionId(quest),
        questInstanceId: quest.questId,
        actorRef: actorRef,
        intentId: quest.intentId,
        createdAtUtcMs: DateTime.now().toUtc().millisecondsSinceEpoch,
      ),
    );
    // No setState needed: submitContribution notifies the questsNotifier,
    // and the ValueListenableBuilder below rebuilds the cards.
  }

  Widget _buildQuestsSection(ThemeData theme) {
    final scheme = theme.colorScheme;
    final actorRef = _actorRef;
    if (_identityFailed) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Circle Quests',
            style: theme.textTheme.titleMedium?.copyWith(
              color: scheme.onSurface,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Circle Quests are unavailable right now — the local circle '
            'identity could not be read. The meeting flyers below still work.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 14),
        ],
      );
    }
    if (actorRef == null) {
      // Identity still resolving: keep the section's place with its
      // header so the list below does not jump when the cards arrive.
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Circle Quests',
            style: theme.textTheme.titleMedium?.copyWith(
              color: scheme.onSurface,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 14),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Circle Quests',
          style: theme.textTheme.titleMedium?.copyWith(
            color: scheme.onSurface,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Small shared intentions with your circle. Join a quest, then '
          'tap Contribute when you show up.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 10),
        ValueListenableBuilder<List<CooperativeQuest>>(
          valueListenable: _coordinator.questsNotifier,
          builder: (context, quests, _) {
            return Column(
              children: [
                for (final quest in quests)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: CooperativeQuestCard(
                      quest: quest,
                      isMember:
                          _coordinator.isMember(quest.questId, actorRef),
                      onJoin: () => _coordinator.joinQuest(
                        quest.questId,
                        actorRef,
                      ),
                      onLeave: () => _coordinator.leaveQuest(
                        quest.questId,
                        actorRef,
                      ),
                      onContribute: () => _contribute(quest),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 4),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        title: const Text('Wellbriety Circles'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: scheme.primary.withValues(alpha: 0.25)),
            ),
            child: Text(
              'Recurring Wellbriety gatherings curated by White Bison. '
              'Tap any circle to open its official flyer with the current '
              'schedule and meeting link.',
              style: TextStyle(color: scheme.onSurface, fontSize: 13, height: 1.45),
            ),
          ),
          const SizedBox(height: 14),
          _buildQuestsSection(theme),
          for (final circle in _circles)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: scheme.surfaceContainer,
                borderRadius: BorderRadius.circular(14),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  leading: Icon(
                    circle.location == 'Virtual'
                        ? Icons.videocam_outlined
                        : Icons.location_on_outlined,
                    color: scheme.primary,
                  ),
                  title: Text(circle.name,
                      style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 15,
                          fontWeight: FontWeight.w600)),
                  subtitle: Text(circle.location,
                      style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12)),
                  trailing: Icon(Icons.open_in_new,
                      size: 18, color: scheme.onSurface.withValues(alpha: 0.5)),
                  onTap: () => _open(context, circle.flyerUrl, circle.name),
                ),
              ),
            ),
          const SizedBox(height: 10),
          Material(
            color: scheme.surfaceContainer.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(14),
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.explore_outlined, color: scheme.primary),
                  title: Text('All Meeting Flyers — whitebison.org',
                      style: TextStyle(color: scheme.onSurface, fontSize: 14)),
                  trailing: const Icon(Icons.chevron_right, size: 18),
                  onTap: () => _open(context, _allFlyersUrl, 'Wellbriety Flyers'),
                ),
                ListTile(
                  leading: Icon(Icons.groups_3, color: scheme.primary),
                  title: Text('24/7 Online Rooms — InTheRooms.com',
                      style: TextStyle(color: scheme.onSurface, fontSize: 14)),
                  subtitle: Text(
                      'Includes Wellbriety and other fellowship rooms',
                      style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12)),
                  trailing: const Icon(Icons.chevron_right, size: 18),
                  onTap: () => _open(context, _inTheRoomsUrl, 'InTheRooms'),
                ),
                ListTile(
                  leading: Icon(Icons.self_improvement, color: scheme.primary),
                  title: Text('About Wellbriety Circles',
                      style: TextStyle(color: scheme.onSurface, fontSize: 14)),
                  trailing: const Icon(Icons.chevron_right, size: 18),
                  onTap: () => _open(context, _circleMeetingsUrl, 'Wellbriety Circles'),
                ),
                ListTile(
                  leading: Icon(Icons.wb_twilight_outlined, color: scheme.primary),
                  title: Text("Elder's Meditation of the Day",
                      style: TextStyle(color: scheme.onSurface, fontSize: 14)),
                  subtitle: Text('Daily teaching · Coyhis Publishing',
                      style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12)),
                  trailing: const Icon(Icons.chevron_right, size: 18),
                  onTap: () => _open(context, _meditationUrl, "Elder's Meditation"),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}
