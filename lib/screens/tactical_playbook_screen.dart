// lib/screens/tactical_playbook_screen.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:async';

import 'package:flutter/material.dart';

import '../core/motion/app_motion.dart';
import '../database/recovery_database.dart';
import '../features/playbook/domain/tactical_playbook.dart';
import '../features/progression/application/recovery_action_coordinator.dart';
import '../features/progression/domain/recovery_action.dart';
import '../services/encrypted_worksheet_service.dart';
import '../services/feedback_service.dart';
import '../widgets/app_primitives.dart';
import '../widgets/sos_hub_sheet.dart';
import 'craving_urge_screen.dart';

/// Encrypted 60-Second High-Risk Situation Playbook with pre-committed
/// GO-ALPHA / GO-BRAVO / GO-CHARLIE contingency triggers.
class TacticalPlaybookScreen extends StatefulWidget {
  final RecoveryDatabase database;

  const TacticalPlaybookScreen({
    super.key,
    required this.database,
  });

  @override
  State<TacticalPlaybookScreen> createState() => _TacticalPlaybookScreenState();
}

class _TacticalPlaybookScreenState extends State<TacticalPlaybookScreen> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _briefingCtrl = TextEditingController();
  final TextEditingController _kitCtrl = TextEditingController();
  final TextEditingController _alphaSignalCtrl = TextEditingController();
  final TextEditingController _alphaActionCtrl = TextEditingController();
  final TextEditingController _bravoTriggerCtrl = TextEditingController();
  final TextEditingController _bravoScriptCtrl = TextEditingController();
  final TextEditingController _charlieThresholdCtrl = TextEditingController();
  final TextEditingController _charlieExitCtrl = TextEditingController();

  List<TacticalPlaybook> _saved = const [];
  String _editingId = 'playbook_${DateTime.now().millisecondsSinceEpoch}';
  bool _loading = true;
  bool _saving = false;
  bool _liveBriefingMode = false;

  @override
  void initState() {
    super.initState();
    _loadPlaybooks();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _briefingCtrl.dispose();
    _kitCtrl.dispose();
    _alphaSignalCtrl.dispose();
    _alphaActionCtrl.dispose();
    _bravoTriggerCtrl.dispose();
    _bravoScriptCtrl.dispose();
    _charlieThresholdCtrl.dispose();
    _charlieExitCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPlaybooks() async {
    try {
      final list = await EncryptedWorksheetService.loadTacticalPlaybooks(
        widget.database,
      );
      if (!mounted) return;
      setState(() {
        _saved = list;
        _loading = false;
      });
      if (list.isNotEmpty) {
        _populateFromPlaybook(list.first);
      } else {
        _applyTemplate(TacticalPlaybook.starterTemplates.first);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      _applyTemplate(TacticalPlaybook.starterTemplates.first);
    }
  }

  void _populateFromPlaybook(TacticalPlaybook p) {
    _editingId = p.id;
    _nameCtrl.text = p.eventName;
    _briefingCtrl.text = p.situationBriefing;
    _kitCtrl.text = p.pocketKit.join('\n');
    _alphaSignalCtrl.text = p.goAlphaSignal;
    _alphaActionCtrl.text = p.goAlphaAction;
    _bravoTriggerCtrl.text = p.goBravoTrigger;
    _bravoScriptCtrl.text = p.goBravoScript;
    _charlieThresholdCtrl.text = p.goCharlieThreshold;
    _charlieExitCtrl.text = p.goCharlieExitPlan;
  }

  void _applyTemplate(TacticalPlaybook template) {
    setState(() {
      _editingId = template.id;
      _populateFromPlaybook(template);
    });
  }

  TacticalPlaybook _buildDraft() {
    final kit = _kitCtrl.text
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    return TacticalPlaybook(
      id: _editingId,
      eventName: _nameCtrl.text.trim().isEmpty
          ? 'Custom Event Playbook'
          : _nameCtrl.text.trim(),
      situationBriefing: _briefingCtrl.text.trim(),
      pocketKit: kit,
      goAlphaSignal: _alphaSignalCtrl.text.trim(),
      goAlphaAction: _alphaActionCtrl.text.trim(),
      goBravoTrigger: _bravoTriggerCtrl.text.trim(),
      goBravoScript: _bravoScriptCtrl.text.trim(),
      goCharlieThreshold: _charlieThresholdCtrl.text.trim(),
      goCharlieExitPlan: _charlieExitCtrl.text.trim(),
      isPinnedActive: true,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
  }

  Future<void> _savePlaybook() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final draft = _buildDraft();
      final next = [
        draft,
        ..._saved
            .where((p) => p.id != draft.id)
            .map((p) => p.copyWith(isPinnedActive: false)),
      ];
      await EncryptedWorksheetService.saveTacticalPlaybooks(
        widget.database,
        next,
      );

      final todayKey = DateTime.now().toIso8601String().substring(0, 10);
      final reward = await RecoveryActionCoordinator(
        database: widget.database,
        enableQuests: true,
      ).processAction(
        RecoveryAction(
          eventId: 'tactical_playbook_$todayKey',
          actionType: RecoveryActionType.checkIn,
          createdAtUtcMs: DateTime.now().millisecondsSinceEpoch,
          origin: ActionOrigin.localUi,
          proofTier: ProofTier.selfReported,
          redactedMeta: const RedactedActionMeta(intentId: 'tactical_playbook'),
        ),
      );

      if (!mounted) return;
      await FeedbackService.reward();
      if (!mounted) return;
      setState(() {
        _saved = next;
        _saving = false;
        _liveBriefingMode = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
          content: Text(
            reward.xpAwarded > 0
                ? 'Playbook encrypted · +${reward.sparksAwarded} Sparks · +${reward.xpAwarded} XP'
                : 'Playbook encrypted on this device.',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not encrypt playbook: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        backgroundColor: scheme.surfaceContainer,
        iconTheme: IconThemeData(color: scheme.onSurface),
        title: Text(
          'Tactical Event Playbook',
          style: TextStyle(color: scheme.onSurface),
        ),
        actions: [
          IconButton(
            tooltip: _liveBriefingMode ? 'Edit Playbook' : 'Live GO-Code View',
            icon: Icon(
              _liveBriefingMode
                  ? Icons.edit_outlined
                  : Icons.play_circle_outline,
            ),
            onPressed: () {
              setState(() => _liveBriefingMode = !_liveBriefingMode);
            },
          ),
        ],
      ),
      body: _loading
          ? const AppScreenLoader(
              message: 'Decrypting event playbooks…',
              skeletonCount: 2,
            )
          : AnimatedSwitcher(
              duration: AppMotion.duration(context, AppMotion.normal),
              child: _liveBriefingMode
                  ? _buildLiveExecutionView(context)
                  : _buildPlannerView(context),
            ),
    );
  }

  Widget _buildLiveExecutionView(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final draft = _buildDraft();
    return ListView(
      key: const ValueKey('playbook_live'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'ACTIVE BRIEFING',
                style: TextStyle(
                  color: scheme.primary,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                draft.eventName,
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (draft.situationBriefing.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  draft.situationBriefing,
                  style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
                ),
              ],
              if (draft.pocketKit.isNotEmpty) ...[
                const SizedBox(height: 10),
                for (final item in draft.pocketKit)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.check_circle_outline,
                            size: 16, color: scheme.tertiary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            item,
                            style: TextStyle(
                                color: scheme.onSurface, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        _GoCodeActionCard(
          codeLabel: 'GO-ALPHA · EARLY SIGNAL',
          accent: scheme.tertiary,
          signal: draft.goAlphaSignal,
          actionText: draft.goAlphaAction,
          buttonLabel: 'Open 3-Min Urge Surf',
          buttonIcon: Icons.waves,
          onPressed: () {
            Navigator.push(
              context,
              AppMotion.pageRoute(
                context,
                builder: (_) => CravingUrgeScreen(database: widget.database),
              ),
            );
          },
        ),
        const SizedBox(height: 10),
        _GoCodeActionCard(
          codeLabel: 'GO-BRAVO · BOUNDARY SCRIPT',
          accent: scheme.primary,
          signal: draft.goBravoTrigger,
          actionText: draft.goBravoScript,
          buttonLabel: 'Copy / Rehearse Refusal',
          buttonIcon: Icons.record_voice_over_outlined,
          onPressed: () async {
            await FeedbackService.selection();
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                backgroundColor: scheme.surfaceContainer,
                content: Text(
                  'Say cleanly: ${draft.goBravoScript}',
                  style: TextStyle(color: scheme.onSurface),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 10),
        _GoCodeActionCard(
          codeLabel: 'GO-CHARLIE · IMMEDIATE EXTRACTION',
          accent: scheme.error,
          signal: draft.goCharlieThreshold,
          actionText: draft.goCharlieExitPlan,
          buttonLabel: 'Trigger SOS / Call Support',
          buttonIcon: Icons.emergency_outlined,
          onPressed: () {
            SosHubSheet.show(
              context,
              database: widget.database,
              onActivateCareAlert: () =>
                  unawaited(SosHubSheet.writeCareAlert()),
            );
          },
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: OutlinedButton.icon(
            onPressed: () => setState(() => _liveBriefingMode = false),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit Briefing or Pick Another Template'),
          ),
        ),
      ],
    );
  }

  Widget _buildPlannerView(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      key: const ValueKey('playbook_edit'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        AppCard(
          child: Row(
            children: [
              Icon(Icons.lock_outline, color: scheme.primary, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Pre-decide your exit before stress hits. Playbooks stay SQLCipher + AES-256-GCM encrypted on this device.',
                  style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Quick Templates',
          style: TextStyle(
            color: scheme.onSurface,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final tpl in TacticalPlaybook.starterTemplates)
              ActionChip(
                label: Text(tpl.eventName, style: const TextStyle(fontSize: 12)),
                onPressed: () => _applyTemplate(tpl),
              ),
          ],
        ),
        const SizedBox(height: 14),
        _PlaybookField(
          label: 'Event Name',
          controller: _nameCtrl,
          maxLines: 1,
        ),
        _PlaybookField(
          label: 'Situation Briefing',
          controller: _briefingCtrl,
          maxLines: 2,
        ),
        _PlaybookField(
          label: 'Pocket Kit (one item per line)',
          controller: _kitCtrl,
          maxLines: 3,
        ),
        _PlaybookField(
          label: 'GO-ALPHA Signal (Early Warning)',
          controller: _alphaSignalCtrl,
          maxLines: 2,
        ),
        _PlaybookField(
          label: 'GO-ALPHA Grounding Action',
          controller: _alphaActionCtrl,
          maxLines: 2,
        ),
        _PlaybookField(
          label: 'GO-BRAVO Trigger (Social Pressure)',
          controller: _bravoTriggerCtrl,
          maxLines: 2,
        ),
        _PlaybookField(
          label: 'GO-BRAVO Word-for-Word Refusal Script',
          controller: _bravoScriptCtrl,
          maxLines: 2,
        ),
        _PlaybookField(
          label: 'GO-CHARLIE Red-Line Threshold',
          controller: _charlieThresholdCtrl,
          maxLines: 2,
        ),
        _PlaybookField(
          label: 'GO-CHARLIE Immediate Exit Plan',
          controller: _charlieExitCtrl,
          maxLines: 2,
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: scheme.primary,
              foregroundColor: scheme.onPrimary,
            ),
            onPressed: _saving ? null : _savePlaybook,
            icon: const Icon(Icons.shield_outlined),
            label: Text(
              _saving
                  ? 'Encrypting Playbook…'
                  : 'Encrypt & Activate Live Briefing',
            ),
          ),
        ),
      ],
    );
  }
}

class _PlaybookField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final int maxLines;

  const _PlaybookField({
    required this.label,
    required this.controller,
    required this.maxLines,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          TextField(
            controller: controller,
            maxLines: maxLines,
            style: TextStyle(color: scheme.onSurface, fontSize: 13),
            decoration: InputDecoration(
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
}

class _GoCodeActionCard extends StatelessWidget {
  final String codeLabel;
  final Color accent;
  final String signal;
  final String actionText;
  final String buttonLabel;
  final IconData buttonIcon;
  final VoidCallback onPressed;

  const _GoCodeActionCard({
    required this.codeLabel,
    required this.accent,
    required this.signal,
    required this.actionText,
    required this.buttonLabel,
    required this.buttonIcon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            codeLabel,
            style: TextStyle(
              color: accent,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          ),
          if (signal.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Watch for: $signal',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            actionText,
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 48),
                foregroundColor: accent,
                side: BorderSide(color: accent),
              ),
              onPressed: onPressed,
              icon: Icon(buttonIcon, size: 18),
              label: Text(buttonLabel),
            ),
          ),
        ],
      ),
    );
  }
}
