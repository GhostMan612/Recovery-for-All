// lib/screens/craving_urge_screen.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../core/motion/app_motion.dart';
import '../database/recovery_database.dart';
import '../features/progression/application/recovery_action_coordinator.dart';
import '../features/progression/domain/recovery_action.dart';
import '../services/journal_crypto_service.dart';
import '../widgets/sos_hub_sheet.dart';

/// Interactive chemical-dependency Urge-Surfing wave timer and Craving/HALT
/// trigger logger backed by SQLCipher [CravingLogs].
class CravingUrgeScreen extends StatefulWidget {
  final RecoveryDatabase database;

  const CravingUrgeScreen({super.key, required this.database});

  @override
  State<CravingUrgeScreen> createState() => _CravingUrgeScreenState();
}

class _CravingUrgeScreenState extends State<CravingUrgeScreen>
    with SingleTickerProviderStateMixin {
  static const List<String> _substances = [
    'Alcohol',
    'Opioids',
    'Stimulants',
    'Nicotine',
    'Cannabis',
    'Benzodiazepines / Sedatives',
    'General Craving',
  ];

  static const List<String> _haltTriggers = [
    'Hungry',
    'Angry',
    'Lonely',
    'Tired',
    'Stressed',
    'HALT / Environmental Cue',
    'Social Pressure',
    'Physical Pain',
  ];

  static const List<String> _copingTools = [
    'Urge Surfing',
    '4-7-8 / Box Breathing',
    'Play the Tape Forward',
    'Called Support / Sponsor',
    'Changed Location',
    'Cold Water Reset',
  ];

  late final AnimationController _waveController;
  final TextEditingController _noteController = TextEditingController();

  String _selectedSubstance = 'Alcohol';
  final Set<String> _selectedHalts = {};
  String _selectedCoping = 'Urge Surfing';
  int _intensityBefore = 6;
  int _intensityAfter = 3;
  int _selectedDurationSec = 180;
  int _remainingSec = 180;
  bool _running = false;
  bool _saving = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_running && !AppMotion.reduceMotionOf(context)) {
      if (!_waveController.isAnimating) _waveController.repeat(reverse: true);
    } else if (_waveController.isAnimating) {
      _waveController.stop();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _waveController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _setDuration(int seconds) {
    if (_running) return;
    setState(() {
      _selectedDurationSec = seconds;
      _remainingSec = seconds;
    });
  }

  void _toggleTimer() {
    if (_running) {
      _timer?.cancel();
      _waveController.stop();
      setState(() => _running = false);
      return;
    }
    setState(() => _running = true);
    if (!AppMotion.reduceMotionOf(context)) {
      _waveController.repeat(reverse: true);
    }
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_remainingSec <= 1) {
        t.cancel();
        _waveController.stop();
        setState(() {
          _remainingSec = 0;
          _running = false;
        });
        return;
      }
      setState(() => _remainingSec--);
    });
  }

  String _formatClock(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _saveLog() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final elapsed = (_selectedDurationSec - _remainingSec)
          .clamp(0, _selectedDurationSec);
      String encryptedNote = '';
      final rawNote = _noteController.text.trim();
      if (rawNote.isNotEmpty) {
        try {
          final entries = await widget.database.getRecentJournals();
          final key = await JournalCryptoService.loadMasterKey(
            hasExistingEntries: entries.isNotEmpty,
          );
          encryptedNote = await JournalCryptoService.encrypt(rawNote, key);
        } catch (_) {
          encryptedNote = '';
        }
      }

      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final id = 'craving_$nowMs';
      await widget.database.addCravingLog(CravingLogRow(
        id: id,
        createdAtUtcMs: nowMs,
        substance: _selectedSubstance,
        intensityBefore: _intensityBefore,
        intensityAfter: _intensityAfter,
        haltFlagsJson: jsonEncode(_selectedHalts.toList()),
        copingTool: _selectedCoping,
        surfSeconds: elapsed,
        noteEncrypted: encryptedNote,
      ));

      final coordinator = RecoveryActionCoordinator(
        database: widget.database,
        enableQuests: true,
      );
      final reward = await coordinator.processAction(RecoveryAction(
        eventId: 'urge_surf_$nowMs',
        actionType: RecoveryActionType.grounding,
        createdAtUtcMs: nowMs,
        origin: ActionOrigin.localUi,
        proofTier: elapsed >= 30
            ? ProofTier.locallyObserved
            : ProofTier.selfReported,
        redactedMeta: const RedactedActionMeta(intentId: 'urge_surf'),
      ));

      if (!mounted) return;
      _noteController.clear();
      setState(() {
        _remainingSec = _selectedDurationSec;
        _saving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
          content: Text(
            reward.xpAwarded > 0
                ? 'Craving surfed & logged · +${reward.sparksAwarded} Sparks · +${reward.xpAwarded} XP'
                : 'Craving log saved privately on-device.',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save craving log: $e')),
        );
      }
    }
  }

  Map<String, int> _summarizeHalts(List<CravingLogRow> logs) {
    final counts = <String, int>{};
    for (final row in logs) {
      try {
        final flags = (jsonDecode(row.haltFlagsJson) as List)
            .map((e) => e.toString());
        for (final f in flags) {
          counts[f] = (counts[f] ?? 0) + 1;
        }
      } catch (_) {}
    }
    return counts;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final progress = _selectedDurationSec > 0
        ? 1.0 - (_remainingSec / _selectedDurationSec)
        : 0.0;

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        backgroundColor: scheme.surfaceContainer,
        title: Text(
          'Urge Surfing & Craving Log',
          style: TextStyle(color: scheme.onSurface),
        ),
        actions: [
          TextButton.icon(
            onPressed: () =>
                SosHubSheet.show(context, database: widget.database),
            icon: Icon(Icons.emergency_outlined, color: scheme.error, size: 18),
            label: Text('SOS', style: TextStyle(color: scheme.error)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Interactive Wave Timer
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: scheme.surfaceContainer,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: scheme.primary.withValues(alpha: 0.35)),
            ),
            child: Column(
              children: [
                Text(
                  'Notice the wave — cravings peak and pass like ocean swells.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 12),
                AnimatedBuilder(
                  animation: _waveController,
                  builder: (context, _) {
                    final pulse = _running && !AppMotion.reduceMotionOf(context)
                        ? _waveController.value
                        : 0.0;
                    return Container(
                      width: 124 + pulse * 16,
                      height: 124 + pulse * 16,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: scheme.primary.withValues(alpha: 0.14),
                        border: Border.all(color: scheme.primary, width: 2.5),
                      ),
                      alignment: Alignment.center,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _formatClock(_remainingSec),
                            style: TextStyle(
                              color: scheme.onSurface,
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                          Text(
                            _running
                                ? (pulse < 0.5 ? 'Breathe in' : 'Release')
                                : (_remainingSec == 0 ? 'Wave passed' : 'Ready'),
                            style: TextStyle(
                              color: scheme.primary,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                LinearProgressIndicator(
                  value: progress.clamp(0.0, 1.0),
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(4),
                  backgroundColor: scheme.outlineVariant,
                  color: scheme.primary,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final mins in [3, 5, 10])
                      ChoiceChip(
                        label: Text('$mins min'),
                        selected: _selectedDurationSec == mins * 60,
                        onSelected: _running
                            ? null
                            : (_) => _setDuration(mins * 60),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _toggleTimer,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: scheme.primary,
                      foregroundColor: scheme.onPrimary,
                    ),
                    icon: Icon(_running ? Icons.pause : Icons.waves),
                    label: Text(
                      _running
                          ? 'Pause Wave Timer'
                          : (_remainingSec == 0
                              ? 'Surf Another Wave'
                              : 'Start Urge Surf'),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Substance & HALT Triggers
          Text(
            'What are you riding out right now?',
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final s in _substances)
                ChoiceChip(
                  label: Text(s, style: const TextStyle(fontSize: 12)),
                  selected: _selectedSubstance == s,
                  onSelected: (_) => setState(() => _selectedSubstance = s),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'HALT & Immediate Triggers (select any)',
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final flag in _haltTriggers)
                FilterChip(
                  label: Text(flag, style: const TextStyle(fontSize: 12)),
                  selected: _selectedHalts.contains(flag),
                  onSelected: (selected) {
                    setState(() {
                      if (selected) {
                        _selectedHalts.add(flag);
                      } else {
                        _selectedHalts.remove(flag);
                      }
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 14),

          // Intensity Sliders
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: scheme.surfaceContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Urge Intensity Before: $_intensityBefore / 10',
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Slider(
                  value: _intensityBefore.toDouble(),
                  min: 1,
                  max: 10,
                  divisions: 9,
                  onChanged: (v) =>
                      setState(() => _intensityBefore = v.round()),
                ),
                Text(
                  'Urge Intensity After Coping: $_intensityAfter / 10',
                  style: TextStyle(
                    color: scheme.tertiary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Slider(
                  value: _intensityAfter.toDouble(),
                  min: 1,
                  max: 10,
                  divisions: 9,
                  activeColor: scheme.tertiary,
                  onChanged: (v) =>
                      setState(() => _intensityAfter = v.round()),
                ),
                const SizedBox(height: 6),
                Text(
                  'Coping skill used',
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final tool in _copingTools)
                      ChoiceChip(
                        label: Text(tool, style: const TextStyle(fontSize: 12)),
                        selected: _selectedCoping == tool,
                        onSelected: (_) =>
                            setState(() => _selectedCoping = tool),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Play the Tape Forward note (encrypted at rest)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: scheme.surfaceContainer,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Play the Tape Forward (encrypted note)',
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'If I use vs. if I wait 20 minutes: how will tomorrow morning feel?',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _noteController,
                  maxLines: 3,
                  style: TextStyle(color: scheme.onSurface, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'Optional private thought...',
                    hintStyle: TextStyle(color: scheme.outline),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: scheme.tertiary,
                foregroundColor: scheme.onTertiary,
              ),
              onPressed: _saving ? null : _saveLog,
              icon: const Icon(Icons.check_circle_outline),
              label: Text(
                _saving ? 'Saving...' : 'Log Urge & Earn Recovery XP',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Pattern Analytics from Drift CravingLogs
          StreamBuilder<List<CravingLogRow>>(
            stream: widget.database.watchRecentCravingLogs(limit: 25),
            builder: (context, snapshot) {
              final logs = snapshot.data ?? const <CravingLogRow>[];
              if (logs.isEmpty) {
                return Text(
                  'Your urge-surf history and top HALT patterns will appear here.',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                );
              }
              final halts = _summarizeHalts(logs);
              final topHalts = halts.entries.toList()
                ..sort((a, b) => b.value.compareTo(a.value));
              final avgDrop = logs
                      .where((l) => l.intensityAfter != null)
                      .map((l) => l.intensityBefore - l.intensityAfter!)
                      .fold<int>(0, (a, b) => a + b) /
                  logs.where((l) => l.intensityAfter != null).length.clamp(1, 999);

              return Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Craving Pattern Insights (${logs.length} logged)',
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Average urge relief: -${avgDrop.toStringAsFixed(1)} points per session',
                      style: TextStyle(
                        color: scheme.tertiary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (topHalts.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Top triggers: ${topHalts.take(3).map((e) => '${e.key} (${e.value})').join(' · ')}',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
