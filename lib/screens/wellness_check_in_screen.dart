// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter/material.dart';

import '../database/recovery_database.dart';
import '../features/progression/application/recovery_action_coordinator.dart';
import '../features/progression/domain/recovery_action.dart';
import '../features/sync/application/encrypted_outbox_service.dart';
import '../features/sync/application/sync_outbox_coordinator.dart';
import '../widgets/wellness_wheel_widget.dart';

/// Six-dimension wellness wheel check-in (NWI model) with a 7-check-in trend.
class WellnessCheckInScreen extends StatefulWidget {
  final RecoveryDatabase database;

  const WellnessCheckInScreen({super.key, required this.database});

  @override
  State<WellnessCheckInScreen> createState() => _WellnessCheckInScreenState();
}

class _Dimension {
  final String key;
  final String label;
  final IconData icon;
  const _Dimension(this.key, this.label, this.icon);
}

class _WellnessCheckInScreenState extends State<WellnessCheckInScreen> {
  static const List<_Dimension> _dimensions = [
    _Dimension('spiritual', 'Spiritual', Icons.self_improvement),
    _Dimension('intellectual', 'Intellectual', Icons.psychology_outlined),
    _Dimension('emotional', 'Emotional', Icons.favorite_outline),
    _Dimension('physical', 'Physical', Icons.directions_run),
    _Dimension('social', 'Social', Icons.groups_2_outlined),
    _Dimension('occupational', 'Occupational', Icons.work_outline),
  ];

  final Map<String, double> _scores = {
    for (final d in _dimensions) d.key: 5,
  };
  final Set<String> _haltFlags = {};

  List<WellnessCheckIn>? _history;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final end = DateTime.now().millisecondsSinceEpoch + 86400000;
    final start = end - 30 * 86400000;
    final rows = await widget.database.getCheckInsForRange(start, end);
    if (mounted) setState(() => _history = rows.take(7).toList());
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final checkIn = WellnessCheckIn(
      id: 'checkin_$nowMs',
      timestamp: nowMs,
      spiritual: _scores['spiritual']!,
      intellectual: _scores['intellectual']!,
      emotional: _scores['emotional']!,
      physical: _scores['physical']!,
      social: _scores['social']!,
      occupational: _scores['occupational']!,
    );
    await widget.database.addWellnessCheckIn(checkIn);
    try {
      await EncryptedOutboxService.append(
        db: widget.database,
        ownerKeyHash: await SyncOutboxCoordinator.localOwnerKeyHash(),
        entityType: 'wellness_check_in',
        entityId: checkIn.id,
        deltaJson:
            '{"timestamp":${checkIn.timestamp},"spiritual":${checkIn.spiritual},"intellectual":${checkIn.intellectual},"emotional":${checkIn.emotional},"physical":${checkIn.physical},"social":${checkIn.social},"occupational":${checkIn.occupational}}',
        nowMs: nowMs,
      );
      SyncOutboxCoordinator.instance.triggerFlush();
    } catch (_) {}
    if (!mounted) return;
    final coordinator = RecoveryActionCoordinator(
      database: widget.database,
      enableQuests: true,
    );
    final eventId = RecoveryAction.generateEventId();
    final action = RecoveryAction(
      eventId: eventId,
      actionType: RecoveryActionType.checkIn,
      createdAtUtcMs: DateTime.now().toUtc().millisecondsSinceEpoch,
      origin: ActionOrigin.localUi,
    );
    final result = await coordinator.processAction(action);
    if (!mounted) return;
    final sparks = result.sparksAwarded;
    final xp = result.xpAwarded;
    final levelSuffix = result.leveledUp ? ' • LEVEL UP!' : '';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          sparks > 0
              ? 'Check-in saved · +$sparks Sparks · +$xp XP$levelSuffix${result.raidSuffix}'
              : 'Check-in saved · your wheel is balanced by honesty, not perfection',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
        ),
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
      ),
    );
    Navigator.pop(context);
  }

  String _averageOf(WellnessCheckIn row) {
    final avg = (row.spiritual +
            row.intellectual +
            row.emotional +
            row.physical +
            row.social +
            row.occupational) /
        6;
    return avg.toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        iconTheme: IconThemeData(color: Theme.of(context).colorScheme.onSurface),
        title: Text('Wellness Check-In', style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'How full is each spoke today?',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'Slide honestly from 1 to 10. Low numbers are information, not failure.',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13),
          ),
          const SizedBox(height: 12),
          Center(
            child: WellnessWheelWidget(
              key: ValueKey(_scores.values.map((v) => v.round()).join('_')),
              initialScores: {
                for (final d in _dimensions)
                  d.label: ((_scores[d.key] ?? 5.0) / 10.0).clamp(0.0, 1.0),
              },
              onScoresChanged: (updated) {
                setState(() {
                  for (final d in _dimensions) {
                    final norm = updated[d.label];
                    if (norm != null) {
                      _scores[d.key] = (norm * 10).roundToDouble().clamp(1, 10);
                    }
                  }
                });
              },
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Quick HALT Physical & Emotional Check',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final flag in ['Hungry', 'Angry', 'Lonely', 'Tired'])
                      FilterChip(
                        label: Text(flag, style: const TextStyle(fontSize: 12)),
                        selected: _haltFlags.contains(flag),
                        onSelected: (sel) => setState(() {
                          if (sel) {
                            _haltFlags.add(flag);
                          } else {
                            _haltFlags.remove(flag);
                          }
                        }),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          for (final d in _dimensions)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(d.icon, color: Theme.of(context).colorScheme.primary, size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(d.label,
                                style: TextStyle(
                                    color: Theme.of(context).colorScheme.onSurface, fontSize: 14)),
                            Text(_scores[d.key]!.round().toString(),
                                style: TextStyle(
                                    color: Theme.of(context).colorScheme.primary,
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold)),
                          ],
                        ),
                        SliderTheme(
                          data: SliderThemeData(
                            activeTrackColor: Theme.of(context).colorScheme.primary,
                            inactiveTrackColor: Theme.of(context).colorScheme.outlineVariant,
                            // surface, not Colors.white. The thumb sits at the
                            // boundary between `primary` and
                            // `outlineVariant`, so it needs to contrast with
                            // BOTH. A white thumb is invisible against the
                            // light `outlineVariant` in light mode — the
                            // control looks like a bare track with no handle.
                            // `surface` contrasts with primary and with
                            // outlineVariant in both brightnesses.
                            thumbColor: Theme.of(context).colorScheme.surface,
                            overlayColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.15),
                            trackHeight: 3,
                          ),
                          child: Slider(
                            value: _scores[d.key]!,
                            min: 1,
                            max: 10,
                            divisions: 9,
                            onChanged: (v) => setState(() => _scores[d.key] = v),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.primary,
                foregroundColor: Theme.of(context).colorScheme.onPrimary,
              ),
              onPressed: _saving ? null : _save,
              child: _saving
                  ? SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Theme.of(context).colorScheme.onSurface))
                  : const Text('Save Check-In',
                      style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
          const SizedBox(height: 24),
          Text('Recent Check-Ins',
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface, fontSize: 16, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          if (_history == null)
            Center(child: CircularProgressIndicator(color: Theme.of(context).colorScheme.primary))
          else if (_history!.isEmpty)
            Text('Your history will appear here after your first check-in.',
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13))
          else
            ..._history!.map((row) {
              final date =
                  DateTime.fromMillisecondsSinceEpoch(row.timestamp);
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainer.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Text('${date.month}/${date.day}',
                        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                    const Spacer(),
                    Text('avg ${_averageOf(row)} / 10',
                        style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 13)),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}
