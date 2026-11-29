// lib/screens/relapse_plan_screen.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter/material.dart';

import '../database/recovery_database.dart';
import '../features/progression/application/recovery_action_coordinator.dart';
import '../features/progression/domain/recovery_action.dart';
import '../services/encrypted_worksheet_service.dart';
import '../widgets/app_primitives.dart';
import 'tactical_playbook_screen.dart';

/// Encrypted Relapse Prevention & Safety Plan stored in SQLCipher
/// [EncryptedWorksheets] with bidirectional quick-summary sync for SOS mode.
class RelapsePlanScreen extends StatefulWidget {
  final RecoveryDatabase database;

  const RelapsePlanScreen({super.key, required this.database});

  @override
  State<RelapsePlanScreen> createState() => _RelapsePlanScreenState();
}

class _RelapsePlanScreenState extends State<RelapsePlanScreen> {
  final TextEditingController _triggersCtrl = TextEditingController();
  final TextEditingController _warningsCtrl = TextEditingController();
  final TextEditingController _copingCtrl = TextEditingController();
  final TextEditingController _placesCtrl = TextEditingController();
  final TextEditingController _emergencyNoteCtrl = TextEditingController();
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadPlan();
  }

  @override
  void dispose() {
    _triggersCtrl.dispose();
    _warningsCtrl.dispose();
    _copingCtrl.dispose();
    _placesCtrl.dispose();
    _emergencyNoteCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPlan() async {
    try {
      final plan = await EncryptedWorksheetService.loadRelapsePlan(
        widget.database,
      );
      if (!mounted) return;
      _triggersCtrl.text = plan.highRiskTriggers.join('\n');
      _warningsCtrl.text = plan.earlyWarningSigns.join('\n');
      _copingCtrl.text = plan.copingActions.join('\n');
      _placesCtrl.text = plan.safePlaces.join('\n');
      _emergencyNoteCtrl.text = plan.emergencyNote;
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  List<String> _splitLines(TextEditingController ctrl) => ctrl.text
      .split('\n')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();

  Future<void> _savePlan() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final plan = RelapseSafetyPlan(
        highRiskTriggers: _splitLines(_triggersCtrl),
        earlyWarningSigns: _splitLines(_warningsCtrl),
        copingActions: _splitLines(_copingCtrl),
        safePlaces: _splitLines(_placesCtrl),
        emergencyNote: _emergencyNoteCtrl.text.trim(),
      );
      await EncryptedWorksheetService.saveRelapsePlan(widget.database, plan);

      final todayKey = DateTime.now().toIso8601String().substring(0, 10);
      final result = await RecoveryActionCoordinator(
        database: widget.database,
        enableQuests: true,
      ).processAction(RecoveryAction(
        eventId: 'relapse_plan_$todayKey',
        actionType: RecoveryActionType.checkIn,
        createdAtUtcMs: DateTime.now().millisecondsSinceEpoch,
        origin: ActionOrigin.localUi,
        proofTier: ProofTier.selfReported,
        redactedMeta: const RedactedActionMeta(intentId: 'relapse_plan'),
      ));

      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
          content: Text(
            result.xpAwarded > 0
                ? 'Safety plan encrypted & synced with SOS · +${result.sparksAwarded} Sparks · +${result.xpAwarded} XP'
                : 'Safety plan encrypted and synced with SOS.',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not encrypt safety plan: $e')),
        );
      }
    }
  }

  Widget _sectionField({
    required String title,
    required String hint,
    required TextEditingController controller,
    int maxLines = 3,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: controller,
            maxLines: maxLines,
            style: TextStyle(color: scheme.onSurface, fontSize: 13),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(color: scheme.outline),
              filled: true,
              fillColor: scheme.surfaceContainer,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: scheme.outlineVariant),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: scheme.outlineVariant),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        backgroundColor: scheme.surfaceContainer,
        title: Text(
          'Relapse Prevention & Safety Plan',
          style: TextStyle(color: scheme.onSurface),
        ),
      ),
      body: _loading
          ? const AppScreenLoader(
              message: 'Decrypting safety plan…',
              skeletonCount: 2,
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: scheme.primary.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.lock_outline, color: scheme.primary, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Stored in SQLCipher AES-256-GCM encryption on this device. Your emergency reminder is surfaced in SOS when you need it fast.',
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.assignment_turned_in_outlined),
                    label: const Text('60-Second Event Playbook (GO-Codes)'),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            TacticalPlaybookScreen(database: widget.database),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _sectionField(
                  title: '1. High-Risk Triggers (one per line)',
                  hint: 'e.g. Friday paychecks, driving past Old Main St, intense conflict',
                  controller: _triggersCtrl,
                ),
                _sectionField(
                  title: '2. Early Warning Signs',
                  hint: 'e.g. Skipping sleep, isolating, romanticizing past use, HALT stacking',
                  controller: _warningsCtrl,
                ),
                _sectionField(
                  title: '3. Non-Negotiable Action Steps When Triggered',
                  hint: 'e.g. Wait 20 mins + Urge Surf, Call sponsor before deciding, Leave location',
                  controller: _copingCtrl,
                ),
                _sectionField(
                  title: '4. Safe Places & Distractions',
                  hint: 'e.g. Home group coffee shop, Gym, Walk with dog, Library',
                  controller: _placesCtrl,
                ),
                _sectionField(
                  title: '5. Quick SOS Personal Reminder (shown in SOS)',
                  hint: 'Message to read when an urge feels overwhelming...',
                  controller: _emergencyNoteCtrl,
                  maxLines: 2,
                ),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: scheme.primary,
                      foregroundColor: scheme.onPrimary,
                    ),
                    onPressed: _saving ? null : _savePlan,
                    icon: const Icon(Icons.save_outlined),
                    label: Text(
                      _saving ? 'Encrypting...' : 'Save Encrypted Safety Plan',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
