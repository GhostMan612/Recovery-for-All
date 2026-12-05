// lib/screens/daily_scenario_screen.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dashboard_providers.dart';
import '../core/motion/app_motion.dart';
import '../core/providers.dart' show databaseProvider;
import '../features/progression/domain/reward_policy.dart';
import '../features/scenarios/application/daily_scenario_service.dart';
import '../features/scenarios/domain/recovery_scenario_models.dart';
import '../services/feedback_service.dart';
import '../services/recovery_pet_service.dart';
import '../widgets/app_primitives.dart';

class DailyScenarioScreen extends ConsumerStatefulWidget {
  final DailyBriefingSelection? initialSelection;
  final ScenarioBalanceConfig? overrideBalance;

  const DailyScenarioScreen({
    super.key,
    this.initialSelection,
    this.overrideBalance,
  });

  @override
  ConsumerState<DailyScenarioScreen> createState() =>
      _DailyScenarioScreenState();
}

class _DailyScenarioScreenState extends ConsumerState<DailyScenarioScreen> {
  RecoveryPet? get _pet => ref.watch(dashboardDataProvider).pet;

  DailyBriefingSelection? _selection;
  ScenarioBalanceConfig _balance = const ScenarioBalanceConfig();
  bool _loading = true;
  String? _loadError;

  // Tab 0: Dilemma state
  bool? _pickedChoiceA;

  // Tab 1: Trap Reframe game state
  int _cardIndex = 0;
  int _correctCount = 0;
  bool? _lastAnswerCorrect;
  CognitiveTrapCard? _lastAnsweredCard;
  bool _roundFinished = false;
  bool _rewardClaimed = false;
  int _currentTab = 0;

  @override
  void initState() {
    super.initState();
    _initData();
  }

  Future<void> _initData() async {
    if (widget.initialSelection != null) {
      setState(() {
        _selection = widget.initialSelection;
        _balance = widget.overrideBalance ?? const ScenarioBalanceConfig();
        _loading = false;
      });
      return;
    }
    try {
      final bundle = await DailyScenarioService.loadBundle();
      final seed = await DailyScenarioService.resolveTodaySeed();
      final picked = await DailyScenarioService.pickDailyBriefing(
        bundle: bundle,
        seed: seed,
      );
      if (!mounted) return;
      setState(() {
        _balance = bundle.balance;
        _selection = picked;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = 'Could not load daily scenarios: $e';
        _loading = false;
      });
    }
  }

  Future<void> _selectDilemmaOption(bool isA) async {
    final sel = _selection;
    if (sel == null) return;
    setState(() => _pickedChoiceA = isA);
    await FeedbackService.selection();
    await DailyScenarioService.recordDilemmaSeen(sel.dilemma.id);
  }

  Future<void> _answerTrapCard(bool userSaysIsTrap) async {
    final sel = _selection;
    if (sel == null || _roundFinished) return;
    final card = sel.trapRound[_cardIndex];
    final correct = userSaysIsTrap == card.isTrap;
    await FeedbackService.selection();
    if (!mounted) return;
    setState(() {
      _lastAnsweredCard = card;
      _lastAnswerCorrect = correct;
      if (correct) _correctCount++;
      if (_cardIndex + 1 >= sel.trapRound.length) {
        _roundFinished = true;
      } else {
        _cardIndex++;
      }
    });
    if (_roundFinished) {
      await _claimPracticeReward();
    }
  }

  Future<void> _claimPracticeReward() async {
    if (_rewardClaimed) return;
    final sel = _selection;
    if (sel == null) return;
    final db = ref.read(databaseProvider);
    final res = await DailyScenarioService.completeDailyPractice(
      db: db,
      localDate: DateTime.now(),
      dilemmaId: sel.dilemma.id,
    );
    if (!mounted) return;
    setState(() => _rewardClaimed = true);
    if (res.outcome == RewardOutcome.granted && res.xpAwarded > 0) {
      await FeedbackService.reward();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
          content: Text(
            'Daily training complete · +${res.sparksAwarded} Sparks · +${res.xpAwarded} XP',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          ),
        ),
      );
    }
  }

  void _restartTrapRound() {
    setState(() {
      _cardIndex = 0;
      _correctCount = 0;
      _lastAnswerCorrect = null;
      _lastAnsweredCard = null;
      _roundFinished = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final petName = _pet?.name ?? 'Companion';

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        backgroundColor: scheme.surfaceContainer,
        iconTheme: IconThemeData(color: scheme.onSurface),
        title: Text(
          'Daily Scenarios & CBT',
          style: TextStyle(color: scheme.onSurface),
        ),
      ),
      body: _loading
          ? const AppScreenLoader(
              message: 'Preparing today\'s scenario…',
              skeletonCount: 2,
            )
          : _loadError != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      _loadError!,
                      style: TextStyle(color: scheme.error),
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: SegmentedButton<int>(
                        segments: const [
                          ButtonSegment(
                            value: 0,
                            icon: Icon(Icons.explore_outlined),
                            label: Text('Daily Dilemma'),
                          ),
                          ButtonSegment(
                            value: 1,
                            icon: Icon(Icons.psychology_alt_outlined),
                            label: Text('Urge Traps'),
                          ),
                        ],
                        selected: {_currentTab},
                        onSelectionChanged: (v) {
                          setState(() => _currentTab = v.first);
                        },
                      ),
                    ),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration:
                            AppMotion.duration(context, AppMotion.normal),
                        child: _currentTab == 0
                            ? _buildDilemmaTab(context, petName)
                            : _buildTrapGameTab(context),
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _buildDilemmaTab(BuildContext context, String petName) {
    final scheme = Theme.of(context).colorScheme;
    final sel = _selection!;
    final mod = sel.modifier;
    final dil = sel.dilemma;

    DilemmaChoice? chosen;
    if (_pickedChoiceA != null) {
      chosen = _pickedChoiceA! ? dil.choiceA : dil.choiceB;
    }

    return ListView(
      key: const ValueKey('tab_dilemma'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.wb_twilight_outlined,
                      size: 18, color: scheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Today\'s Weather: ${mod.name}',
                      style: TextStyle(
                        color: scheme.primary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                mod.headline,
                style: TextStyle(color: scheme.onSurface, fontSize: 13),
              ),
              const SizedBox(height: 6),
              Text(
                '$petName\'s note: ${mod.focusTip}',
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                dil.format,
                style: TextStyle(
                  color: scheme.tertiary,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                dil.title,
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                dil.prompt,
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 14,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.all(14),
                    side: BorderSide(
                      color: _pickedChoiceA == true
                          ? scheme.primary
                          : scheme.outlineVariant,
                    ),
                  ),
                  onPressed: () => _selectDilemmaOption(true),
                  child: Text(
                    'A · ${dil.choiceA.label}',
                    style: TextStyle(color: scheme.onSurface, fontSize: 13),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.all(14),
                    side: BorderSide(
                      color: _pickedChoiceA == false
                          ? scheme.primary
                          : scheme.outlineVariant,
                    ),
                  ),
                  onPressed: () => _selectDilemmaOption(false),
                  child: Text(
                    'B · ${dil.choiceB.label}',
                    style: TextStyle(color: scheme.onSurface, fontSize: 13),
                  ),
                ),
              ),
              if (chosen != null) ...[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: scheme.primary.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Outcome',
                        style: TextStyle(
                          color: scheme.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        chosen.outcome,
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Next ripple: ${chosen.followUp}',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTrapGameTab(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sel = _selection!;
    final total = sel.trapRound.length;

    if (_roundFinished) {
      final ratio = total > 0 ? _correctCount / total : 1.0;
      final stars = _balance.starsForRatio(ratio);
      return ListView(
        key: const ValueKey('tab_traps_done'),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          AppCard(
            child: Column(
              children: [
                Icon(Icons.verified_outlined, size: 42, color: scheme.primary),
                const SizedBox(height: 10),
                Text(
                  '$_correctCount / $total Spotted · $stars-Star Clarity',
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Spotting bargaining thoughts before acting turns an automatic urge into a conscious choice.',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 13,
                    height: 1.45,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 14),
                if (_lastAnsweredCard != null)
                  _ReframeBanner(
                    card: _lastAnsweredCard!,
                    wasCorrect: _lastAnswerCorrect ?? true,
                  ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _restartTrapRound,
                    child: const Text('Practice Again'),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final current = sel.trapRound[_cardIndex];

    return ListView(
      key: const ValueKey('tab_traps_play'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Card ${_cardIndex + 1} of $total',
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              'Score: $_correctCount',
              style: TextStyle(
                color: scheme.primary,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: (_cardIndex + 1) / total,
          minHeight: 6,
          backgroundColor: scheme.outlineVariant,
          color: scheme.primary,
          borderRadius: BorderRadius.circular(3),
        ),
        const SizedBox(height: 14),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Is this thought a Cognitive Urge Trap or Grounded Truth?',
                style: TextStyle(
                  color: scheme.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '"${current.statement}"',
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        foregroundColor: scheme.error,
                        side: BorderSide(color: scheme.error),
                      ),
                      onPressed: () => _answerTrapCard(true),
                      icon: const Icon(Icons.report_gmailerrorred_outlined,
                          size: 18),
                      label: const Text('Urge Trap'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        backgroundColor: scheme.primary,
                        foregroundColor: scheme.onPrimary,
                      ),
                      onPressed: () => _answerTrapCard(false),
                      icon: const Icon(Icons.check_circle_outline, size: 18),
                      label: const Text('Grounded Truth'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        if (_lastAnsweredCard != null && _lastAnswerCorrect != null) ...[
          const SizedBox(height: 12),
          _ReframeBanner(
            card: _lastAnsweredCard!,
            wasCorrect: _lastAnswerCorrect!,
          ),
        ],
      ],
    );
  }
}

class _ReframeBanner extends StatelessWidget {
  final CognitiveTrapCard card;
  final bool wasCorrect;

  const _ReframeBanner({
    required this.card,
    required this.wasCorrect,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = wasCorrect ? scheme.tertiary : scheme.error;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${wasCorrect ? "Spotted" : "Good catch to review"} · ${card.category}',
            style: TextStyle(
              color: accent,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            card.reframe,
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}
