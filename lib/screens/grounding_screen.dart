// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/providers.dart' show databaseProvider;
import '../core/theme/app_colors.dart';
import '../features/progression/application/recovery_action_coordinator.dart';
import '../features/progression/domain/recovery_action.dart';
import '../services/recovery_pet_service.dart';
import '../widgets/themed_background.dart' show appReduceMotion;

/// Full-screen grounding / breathing exercise.
/// Two modes: Box Breathing (4-4-4-4) and 4-7-8 (inhale-hold-exhale).
/// Designed for crisis: large targets, minimal text, no guilt.
class GroundingScreen extends StatefulWidget {
  const GroundingScreen({super.key});

  @override
  State<GroundingScreen> createState() => _GroundingScreenState();
}

enum _BreathMode { select, box, extended }

enum _BreathPhase { inhale, hold, exhale }

class _GroundingScreenState extends State<GroundingScreen>
    with SingleTickerProviderStateMixin {
  _BreathMode _mode = _BreathMode.select;
  int _remaining = 0;
  int _totalSeconds = 0;
  Timer? _timer;
  late AnimationController _breathController;
  String _phase = 'Inhale';
  int _cycle = 0;

  // 4-7-8 specific
  int _phaseSecondsLeft = 0;
  _BreathPhase _extendedPhase = _BreathPhase.inhale;

  @override
  void initState() {
    super.initState();
    _breathController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
    _breathController.addListener(_onBreathTick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The circle used to pulse before the user even picked a mode, with no
    // reduce-motion check. The TEXT countdown below is what actually conveys
    // pace, so it stays unconditional; only the scale animation is gated.
    if (appReduceMotion(context)) {
      _breathController.stop();
      _breathController.value = 0;
    } else if (!_breathController.isAnimating) {
      _breathController.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _breathController.dispose();
    super.dispose();
  }

  void _onBreathTick() {
    if (_mode == _BreathMode.box) {
      final v = _breathController.value;
      final next = v < 0.5 ? 'Inhale' : 'Exhale';
      if (next != _phase && mounted) setState(() => _phase = next);
    }
  }

  Future<void> _recordGroundingCompletion() async {
    try {
      final db = ProviderScope.containerOf(context, listen: false).read(databaseProvider);
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      await RecoveryActionCoordinator(
        database: db,
        enableQuests: true,
      ).processAction(RecoveryAction(
        eventId: 'grounding_session_$nowMs',
        actionType: RecoveryActionType.grounding,
        createdAtUtcMs: nowMs,
        origin: ActionOrigin.localUi,
        proofTier: ProofTier.locallyObserved,
        redactedMeta: const RedactedActionMeta(intentId: 'breathing_grounding'),
      ));
      return;
    } catch (_) {}
    await RecoveryPetService.logGrounding();
  }

  void _startBox() {
    setState(() {
      _mode = _BreathMode.box;
      _totalSeconds = 60;
      _remaining = _totalSeconds;
    });
    _breathController.duration = const Duration(seconds: 4);
    if (!appReduceMotion(context)) {
      _breathController.repeat(reverse: true);
    }
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_remaining <= 1) {
        t.cancel();
        if (mounted) setState(() => _remaining = 0);
        _recordGroundingCompletion();
        return;
      }
      if (mounted) setState(() => _remaining--);
    });
  }

  void _startExtended() {
    setState(() {
      _mode = _BreathMode.extended;
      _totalSeconds = 76; // 4 cycles x 19s
      _remaining = _totalSeconds;
      _cycle = 0;
      _extendedPhase = _BreathPhase.inhale;
      _phaseSecondsLeft = 4;
      _phase = 'Inhale';
    });
    _breathController.stop();
    _runExtendedCycle();
  }

  void _runExtendedCycle() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) { t.cancel(); return; }
      setState(() => _phaseSecondsLeft--);

      if (_phaseSecondsLeft <= 0) {
        t.cancel();
        switch (_extendedPhase) {
          case _BreathPhase.inhale:
            _extendedPhase = _BreathPhase.hold;
            _phase = 'Hold';
            _phaseSecondsLeft = 7;
            HapticFeedback.mediumImpact();
          case _BreathPhase.hold:
            _extendedPhase = _BreathPhase.exhale;
            _phase = 'Exhale';
            _phaseSecondsLeft = 8;
            HapticFeedback.lightImpact();
          case _BreathPhase.exhale:
            _cycle++;
            if (_cycle >= 4) {
              setState(() => _remaining = 0);
              _recordGroundingCompletion();
              return;
            }
            _extendedPhase = _BreathPhase.inhale;
            _phase = 'Inhale';
            _phaseSecondsLeft = 4;
            HapticFeedback.selectionClick();
        }
        _runExtendedCycle();
        return;
      }
      setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: _mode == _BreathMode.select
              ? _buildModeSelector()
              : _buildExercise(),
        ),
      ),
    );
  }

  Widget _buildModeSelector() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => Navigator.of(context).maybePop(),
            child:
                Text('Close', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
        ),
        const Spacer(),
        Text('Choose your breathing pattern',
            style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 20,
                fontWeight: FontWeight.bold)),
        const SizedBox(height: 32),
        _ModeCard(
          title: 'Box Breathing',
          subtitle: 'Inhale 4 · Hold 4 · Exhale 4\n60 seconds',
          icon: Icons.crop_square,
          onTap: _startBox,
        ),
        const SizedBox(height: 16),
        _ModeCard(
          title: '4-7-8 Breathing',
          subtitle: 'Inhale 4 · Hold 7 · Exhale 8\n4 cycles (~76 seconds)',
          icon: Icons.air,
          onTap: _startExtended,
        ),
        const SizedBox(height: 16),
        Text(
          'Both patterns activate the parasympathetic\nnervous system — rest and digest.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 12),
        ),
        const Spacer(),
      ],
    );
  }

  Widget _buildExercise() {
    final progress = _totalSeconds > 0 ? 1.0 - (_remaining / _totalSeconds) : 0.0;
    final isDone = _remaining <= 0;
    final isExtended = _mode == _BreathMode.extended;
    final breathScale = isExtended
        ? (_extendedPhase == _BreathPhase.exhale ? 0.75 : 1.1)
        : Tween<double>(begin: 0.75, end: 1.15)
            .animate(CurvedAnimation(
                parent: _breathController, curve: Curves.easeInOut))
            .value;

    return Column(
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () {
              _timer?.cancel();
              Navigator.of(context).maybePop();
            },
            child:
                Text('Close', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
        ),
        const Spacer(),
        // liveRegion: the phase IS the function of a breathing pacer, and
        // with the scale animation reduced the text is the only cue left.
        Semantics(
          liveRegion: true,
          child: Text(
            isDone
                ? 'You showed up for yourself.'
                : isExtended
                    ? '$_phase, $_phaseSecondsLeft seconds'
                    : _phase,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 32),
        ScaleTransition(
          scale: AlwaysStoppedAnimation(breathScale),
          child: Container(
            width: 180,
            height: 180,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  Theme.of(context).colorScheme.primary.withValues(alpha: 0.9),
                  AppColors.accentSky.withValues(alpha: 0.3),
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.35),
                  blurRadius: 40,
                  spreadRadius: 8,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 40),
        Text(
          isDone ? 'Done' : '$_remaining s',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 22,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 8,
            backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        const Spacer(),
        Text(
          isExtended
              ? 'Inhale through your nose.\nExhale slowly through your mouth.'
              : 'Feel your feet on the floor.\nName one thing you can see.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Theme.of(context).colorScheme.outline,
            fontSize: 15,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

class _ModeCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  const _ModeCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainer,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3)),
          ),
          child: Row(
            children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary, size: 32),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontSize: 17,
                            fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text(subtitle,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13,
                            height: 1.3)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.38)),
            ],
          ),
        ),
      ),
    );
  }
}
