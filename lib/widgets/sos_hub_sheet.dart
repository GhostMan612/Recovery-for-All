// lib/widgets/sos_hub_sheet.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/resources/external_launch_helper.dart';
import '../database/recovery_database.dart';
import '../screens/craving_urge_screen.dart';
import '../screens/harm_reduction_screen.dart';
import '../screens/meeting_map_screen.dart';
import '../screens/relapse_plan_screen.dart';
import '../screens/tactical_playbook_screen.dart';
import '../services/sos_notification_service.dart';

/// Shared crisis & SOS modal hub used by Dashboard `_showSosSheet`, Coach crisis
/// guardrail, Community Crisis Door, Settings SOS preview, and Craving Screen.
///
/// NOTE: Named `SosHubSheet` deliberately so Invariant 2 (single `SosTile` &
/// single `_showSosSheet(` owner) remains strictly satisfied.
///
/// A `StatefulWidget` on purpose: the contacts future is created once in
/// `initState` (Track 4 minor: as a `StatelessWidget` the `FutureBuilder`
/// invoked an async closure — `SharedPreferences.getInstance()` plus three
/// reads — on every rebuild). Rebuilds never re-fire it; the sheet is
/// short-lived, so no refresh event is needed — reopening re-reads.
class SosHubSheet extends StatefulWidget {
  final RecoveryDatabase database;
  final VoidCallback? onActivateCareAlert;

  const SosHubSheet({
    super.key,
    required this.database,
    this.onActivateCareAlert,
  });

  static Future<void> show(
    BuildContext context, {
    required RecoveryDatabase database,
    VoidCallback? onActivateCareAlert,
  }) {
    return showModalBottomSheet<void>(
      showDragHandle: true,
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SosHubSheet(
        database: database,
        onActivateCareAlert: onActivateCareAlert,
      ),
    );
  }

  @override
  State<SosHubSheet> createState() => _SosHubSheetState();
}

class _SosHubSheetState extends State<SosHubSheet> {
  /// SOS contacts, read once in initState — including the
  /// `SharedPreferences.getInstance()` call, which previously ran per rebuild.
  late final Future<({String sponsor, String custom, String plan})>
      _contactsFuture;

  @override
  void initState() {
    super.initState();
    _contactsFuture = _loadContacts();
  }

  Future<({String sponsor, String custom, String plan})>
      _loadContacts() async {
    final prefs = await SharedPreferences.getInstance();
    return (
      sponsor:
          (prefs.getString(SosNotificationService.prefSponsor) ?? '').trim(),
      custom:
          (prefs.getString(SosNotificationService.prefCustom) ?? '').trim(),
      plan: (prefs.getString(SosNotificationService.prefSafetyPlan) ?? '')
          .trim(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FutureBuilder<({String sponsor, String custom, String plan})>(
      future: _contactsFuture,
      builder: (context, snapshot) {
        final data = snapshot.data ?? (sponsor: '', custom: '', plan: '');
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: scheme.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Icon(Icons.emergency_outlined, color: scheme.error, size: 26),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SOS Crisis Safety Gate',
                          style: TextStyle(
                            color: scheme.error,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'You are not alone. Help is here.',
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (data.plan.isNotEmpty) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: scheme.primary.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your Safety Plan Reminder',
                        style: TextStyle(
                          color: scheme.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        data.plan,
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              _SosActionTile(
                icon: Icons.phone_in_talk,
                accent: scheme.error,
                title: 'Call 988 Suicide & Crisis Lifeline',
                subtitle: 'Free, confidential 24/7 crisis support (US/Canada)',
                onTap: () {
                  widget.onActivateCareAlert?.call();
                  SosNotificationService.startPersistentSos();
                  ExternalLaunchHelper.dialNumber(context, '988');
                },
              ),
              _SosActionTile(
                icon: Icons.sms_outlined,
                accent: scheme.error,
                title: 'Text HOME to 741741 (Crisis Text Line)',
                subtitle: '24/7 text-based support when speaking is hard',
                onTap: () => ExternalLaunchHelper.sendSms(
                  context,
                  '741741',
                  body: 'HOME',
                ),
              ),
              _SosActionTile(
                icon: Icons.support_agent,
                accent: scheme.primary,
                title: 'Call SAMHSA Helpline (1-800-662-4357)',
                subtitle: '24/7 substance use treatment & peer referrals',
                onTap: () => ExternalLaunchHelper.dialNumber(
                  context,
                  '18006624357',
                ),
              ),
              if (data.sponsor.isNotEmpty)
                _SosActionTile(
                  icon: Icons.person_outline,
                  accent: scheme.tertiary,
                  title: 'Call Sponsor / Peer Support',
                  subtitle: data.sponsor,
                  onTap: () {
                    widget.onActivateCareAlert?.call();
                    ExternalLaunchHelper.dialNumber(context, data.sponsor);
                  },
                ),
              if (data.custom.isNotEmpty)
                _SosActionTile(
                  icon: Icons.contact_phone_outlined,
                  accent: scheme.tertiary,
                  title: 'Call Backup Contact / Clinic',
                  subtitle: data.custom,
                  onTap: () =>
                      ExternalLaunchHelper.dialNumber(context, data.custom),
                ),
              const Divider(height: 20),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => CravingUrgeScreen(database: widget.database),
                        ),
                      );
                    },
                    icon: const Icon(Icons.waves, size: 18),
                    label: const Text('Urge Surf Timer'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => RelapsePlanScreen(database: widget.database),
                        ),
                      );
                    },
                    icon: const Icon(Icons.health_and_safety_outlined, size: 18),
                    label: const Text('Safety Plan'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) =>
                              TacticalPlaybookScreen(database: widget.database),
                        ),
                      );
                    },
                    icon: const Icon(Icons.assignment_turned_in_outlined, size: 18),
                    label: const Text('Event Playbook'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const HarmReductionScreen(),
                        ),
                      );
                    },
                    icon: const Icon(Icons.medical_services_outlined, size: 18),
                    label: const Text('Overdose / Withdrawal'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => MeetingMapScreen(
                            initialMeetings: const [],
                            database: widget.database,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.groups_outlined, size: 18),
                    label: const Text('Find a Meeting'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SosActionTile extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _SosActionTile({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.surface,
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(icon, color: accent),
        title: Text(
          title,
          style: TextStyle(
            color: scheme.onSurface,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
        ),
        trailing: Icon(Icons.open_in_new, color: scheme.outline, size: 16),
        onTap: onTap,
      ),
    );
  }
}
