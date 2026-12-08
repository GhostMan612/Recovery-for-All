// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/dashboard_providers.dart';
import '../core/motion/app_motion.dart';
import '../core/providers.dart' show databaseProvider;
import '../core/theme/app_colors.dart';
import '../features/game/application/battle_session_service.dart';
import '../features/game/data/battle_catalog.dart';
import '../features/game/domain/battle_action.dart';
import '../features/game/domain/battle_state.dart';
import '../features/game/application/recovery_codex_service.dart';
import '../features/game/domain/daily_seed.dart';
import '../features/game/domain/fx_pool.dart';
import '../features/game/domain/hitstop_controller.dart';
import '../features/progression/application/metaprogression_service.dart';
import '../services/feedback_service.dart';
import '../services/hardware_tier_service.dart';
// Imported for the `RecoveryPet` TYPE only. This screen must not read pet
// state from the service — see the class doc below — but the type is declared
// there, and `dashboardDataProvider` hands back that same type.
import '../services/recovery_pet_service.dart';
import 'daily_scenario_screen.dart';
import 'lantern_walk_screen.dart';
import 'recovery_codex_screen.dart';
import '../widgets/game_sprite_stage.dart';
import '../widgets/themed_background.dart' show appReduceMotion;
import '../widgets/trial_monster_painter.dart';

class _Pop {
  String text = '';
  Color? color;
  double y = 0;
  double opacity = 1;

  _Pop();

  void reset() {
    text = '';
    color = null;
    y = 0;
    opacity = 1;
  }
}

/// A `ConsumerStatefulWidget` on purpose. This screen used to be a plain
/// `StatefulWidget` holding its own `RecoveryPet? _pet`, populated by calling
/// `RecoveryPetService.ensureHatched()` in `initState`.
///
/// That was a second live copy of the same row, and it is a copy of a value
/// that changes: `_buildLobby` gates an ability on `(_pet?.sparks ?? 0) ~/ 100
/// >= 5`. A one-shot read in `initState` meant the 500-Sparks ability stayed
/// locked for anyone who earned the 500th Spark anywhere else in the app, with
/// no way to re-read it — the navigation shell keeps destinations alive in an
/// `IndexedStack`, so this screen is not torn down and rebuilt either.
///
/// Reading `dashboardDataProvider` makes the duplicate impossible: one owner,
/// and it updates itself.
class PetTrialsScreen extends ConsumerStatefulWidget {
  const PetTrialsScreen({super.key});

  @override
  ConsumerState<PetTrialsScreen> createState() => _PetTrialsScreenState();
}

class _PetTrialsScreenState extends ConsumerState<PetTrialsScreen>
    with TickerProviderStateMixin {
  RecoveryPet? get _pet => ref.watch(dashboardDataProvider).pet;
  BattleState? _battle;
  bool _busy = false;
  BattleDifficulty _selectedDifficulty = BattleDifficulty.standard;
  bool _quietMode = false;
  late AnimationController _breath;
  late AnimationController _shake;
  late AnimationController _flash;

  /// Lunge offset and damage pops, held in ValueNotifiers (P4/x-m5): a pop
  /// or lunge writes one value and only the monster-stage overlay rebuilds,
  /// instead of setState rebuilding the whole battle screen 3x per pop
  /// (add, rise, fade) and 2x per lunge.
  final ValueNotifier<double> _lungeN = ValueNotifier<double>(0);
  final ValueNotifier<List<_Pop>> _popsN =
      ValueNotifier<List<_Pop>>(<_Pop>[]);

  // RP-03: fixed transient budget, recycled rather than allocated per hit.
  static const int _fxPoolCapacity = 64;
  late final FxPool<_Pop> _popPool = FxPool<_Pop>(
    _fxPoolCapacity,
    () => _Pop(),
    (pop) => pop.reset(),
  );
  final HitstopController _hitstop = HitstopController();
  List<String> _activeLoadoutIds = BattleAction.defaultLoadoutIds;
  TrialBuildModifiers _buildModifiers = const TrialBuildModifiers();
  int _relicCount = 0;

  /// Battles-today count, created once in initState (Track 4 minor: the
  /// `FutureBuilder` in `_buildLobby` created a fresh prefs read on every
  /// rebuild — and this screen rebuilds per animation frame while shaking /
  /// flashing). Re-created only when returning to the lobby after a battle,
  /// which is the one event that changes the count (`completeSession`
  /// increments it). Rebuilds never re-fire it.
  late Future<int> _battlesTodayFuture;

  TrialMonsterKind _kindFor(BattleMonster m) => m.kind;

  Color _colorFor(BattleMonster m) {
    if (m.kind == TrialMonsterKind.reaper) return Theme.of(context).colorScheme.error;
    if (m.kind == TrialMonsterKind.hound) return AppColors.monsterHound;
    if (m.kind == TrialMonsterKind.fog) return Theme.of(context).colorScheme.primary;
    return Theme.of(context).colorScheme.outline;
  }

  @override
  void initState() {
    super.initState();
    _breath = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 2200));
    _shake = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 320));
    _flash = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 260));
    _maybeShowTutorial();
    _restoreActiveSession();
    _loadMetaprogression();
    _battlesTodayFuture = BattleSessionService.getBattlesToday();
  }

  Future<void> _loadMetaprogression() async {
    final db = ref.read(databaseProvider);
    final pet = ref.read(dashboardDataProvider).pet;
    if (pet == null) return;
    try {
      final snap = await MetaprogressionService.loadSnapshot(db);
      final mods = await MetaprogressionService.computeBuildModifiers(
        db,
        pet: pet,
      );
      if (!mounted) return;
      setState(() {
        _relicCount = snap.unlockedRelicIds.length;
        if (snap.activeLoadoutIds.isNotEmpty) {
          _activeLoadoutIds = snap.activeLoadoutIds;
        }
        _buildModifiers = mods;
      });
    } catch (_) {}
  }

  Future<void> _toggleLoadoutSkill(String actionId, int maxSlots) async {
    final next = List<String>.from(_activeLoadoutIds);
    if (next.contains(actionId)) {
      if (next.length <= 1) return;
      next.remove(actionId);
    } else {
      if (next.length >= maxSlots) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'You can equip up to $maxSlots skills at your current Path Level.',
            ),
          ),
        );
        return;
      }
      next.add(actionId);
    }
    setState(() => _activeLoadoutIds = next);
    await MetaprogressionService.saveActiveLoadout(
      ref.read(databaseProvider),
      next,
    );
  }

  Future<void> _restoreActiveSession() async {
    final active = await BattleSessionService.loadActiveSession();
    if (mounted && active != null) {
      setState(() => _battle = active);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!appReduceMotion(context) && !_breath.isAnimating) {
      _breath.repeat();
    } else if (appReduceMotion(context) && _breath.isAnimating) {
      _breath.stop();
      _breath.value = 0;
    }
  }

  Future<void> _maybeShowTutorial() async {
    final prefs = SharedPreferencesAsync();
    if (await prefs.getBool('seen_trials_tutorial') ?? false) return;
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    await prefs.setBool('seen_trials_tutorial', true);
    if (!mounted) return;
    _showTutorialSheet();
  }

  void _showTutorialSheet() {
    showModalBottomSheet<void>(
      showDragHandle: true,
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.auto_stories, color: Theme.of(context).colorScheme.primary, size: 36),
          const SizedBox(height: 12),
          Text('How Trials work',
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 18,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          Text(
            'Focus is your inner steadiness. You start each battle with 2-4 Focus '
            '(boosted by Species & Relics) and gain +1 every turn (max 5).\n\n'
            'Take a Breath restores +2 Focus (free, always available).\n'
            'Customize your skill loadout in the Lobby as new Path Levels unlock '
            '(Play Tape Forward Lv 3, HALT Reset Lv 5, Values Compass Lv 7, Sponsor Call Lv 8).\n\n'
            'Win or lose, your companion learns. Nothing here can hurt your '
            'real progress.',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13, height: 1.45),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Begin'),
            ),
          ),
        ]),
      ),
    );
  }

  @override
  void dispose() {
    _breath.dispose();
    _shake.dispose();
    _flash.dispose();
    _lungeN.dispose();
    _popsN.dispose();
    super.dispose();
  }

  void _spawnPop(String text, Color color) {
    final pop = _popPool.acquire();
    if (pop == null) return; // budget full: drop the transient, never allocate
    pop.text = text;
    pop.color = color;
    pop.y = 0;
    pop.opacity = 1;
    _popsN.value = [..._popsN.value, pop];
    Future<void>.delayed(const Duration(milliseconds: 40), () {
      if (!mounted) return;
      pop.y = -42;
      // A new list identity notifies the listeners: the pop itself was
      // mutated in place, and `notifyListeners` is @protected.
      _popsN.value = List<_Pop>.of(_popsN.value);
    });
    Future<void>.delayed(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      pop.opacity = 0;
      _popsN.value =
          _popsN.value.where((p) => p != pop).toList(growable: false);
      _popPool.release(pop);
    });
  }

  void _doShake() {
    if (appReduceMotion(context)) return;
    _shake.forward(from: 0);
  }

  void _doFlash() {
    if (appReduceMotion(context)) return;
    _flash.forward(from: 0);
  }

  void _doLunge() async {
    // U14: same reduce-motion guard as [_doShake]/[_doFlash] — the lunge is
    // a positional jump, so under reduce-motion it is skipped outright
    // rather than played instantly (there is no end state to land on; the
    // monster simply does not move).
    if (appReduceMotion(context)) return;
    _lungeN.value = 14;
    await Future<void>.delayed(const Duration(milliseconds: 120));
    if (mounted) _lungeN.value = 0;
  }

  /// RP-03: freezes interaction for a few frames after an impact. Reduced
  /// motion and low-end devices get zero frames; the controller itself is pure
  /// and tick-driven so the frame counts are host-testable.
  Future<void> _runHitstop(int frames) async {
    if (appReduceMotion(context) || HardwareTierService.isLowEnd) return;
    _hitstop.trigger(frames);
    while (_hitstop.pending && mounted) {
      await Future<void>.delayed(const Duration(milliseconds: 16));
      _hitstop.tick();
    }
    _hitstop.reset();
  }

  Future<void> _startBattle() async {
    final pet = _pet;
    if (pet == null || _busy) return;
    _busy = true;

    final db = ref.read(databaseProvider);
    final mods = await MetaprogressionService.computeBuildModifiers(db, pet: pet);
    // RP-02: daily, install-scoped seed. Already persisted in BattleState JSON.
    final salt = await loadOrCreateDailyTrialSalt();
    final seed = dailyTrialSeed(date: DateTime.now(), installSalt: salt);
    final state = await BattleSessionService.startSession(
      db: db,
      petEnergy: pet.energy,
      petBond: pet.bond,
      petSparks: pet.sparks,
      difficulty: _selectedDifficulty,
      isQuietMode: _quietMode,
      modifiers: mods,
      customSeed: seed,
    );

    final synergyBonus = BattleCatalog.totalSynergyDamageBonus(_activeLoadoutIds);
    final hydratedState = state.copyWith(linkedSynergyBonus: synergyBonus);
    await BattleSessionService.saveActiveSession(hydratedState);

    if (!mounted) return;
    setState(() {
      _buildModifiers = mods;
      _battle = hydratedState;
      _busy = false;
    });
  }

  Future<void> _useAbility(BattleAction ability) async {
    final battle = _battle;
    if (battle == null || _busy || battle.phase != BattlePhase.playerTurn) return;
    if (battle.focus < ability.focusCost) return;
    _busy = true;

    // Trigger visual/haptic feedback for player action
    var didImpact = false;
    if (ability.type == BattleActionType.mindfulScan) {
      _spawnPop('Scanned! -15% DMG', Theme.of(context).colorScheme.tertiary);
      await FeedbackService.codexScan();
      RecoveryCodexService.markScanned(battle.monster.id);
    } else if (ability.type == BattleActionType.clarityBreakthrough) {
      didImpact = true;
      _doLunge();
      _doFlash();
      _spawnPop('Clarity Breakthrough!',
          Theme.of(context).colorScheme.primary);
      await FeedbackService.claritySurge();
    } else if (ability.type == BattleActionType.takeBreath) {
      _spawnPop('+2 Focus', Theme.of(context).colorScheme.primary);
      await FeedbackService.battleShield();
    } else if (ability.heals && ability.shields) {
      _spawnPop(
        '+${12 + battle.bonusHealAmount} & Shield',
        Theme.of(context).colorScheme.tertiary,
      );
      await FeedbackService.battleHeal();
    } else if (ability.minDamage > 0 && ability.shields) {
      didImpact = true;
      _doLunge();
      _doFlash();
      _spawnPop('Strike + Shield!', Theme.of(context).colorScheme.primary);
      await FeedbackService.battleHit();
    } else if (ability.heals) {
      _spawnPop(
        '+${15 + battle.bonusHealAmount}',
        Theme.of(context).colorScheme.tertiary,
      );
      await FeedbackService.battleHeal();
    } else if (ability.shields) {
      _spawnPop('Shield', Theme.of(context).colorScheme.tertiary);
      await FeedbackService.battleShield();
    } else if (ability.isEscape) {
      _spawnPop('Safe Exit', Theme.of(context).colorScheme.outline);
    } else if (ability.isReflection) {
      _spawnPop('Mindful', Theme.of(context).colorScheme.primary);
    } else {
      didImpact = true;
      _doLunge();
      _doFlash();
      _spawnPop('Hit!', Theme.of(context).colorScheme.primary);
      await FeedbackService.battleHit();
    }

    if (didImpact) await _runHitstop(6);
    if (!mounted) return;

    // Pure reducer evaluates turn and monster reaction
    final nextState = BattleSessionService.dispatch(battle, ability);
    setState(() => _battle = nextState);
    if (!nextState.isTerminal) {
      await BattleSessionService.saveActiveSession(nextState);
    }

    if (nextState.isTerminal) {
      final db = ref.read(databaseProvider);
      final reward =
          await BattleSessionService.completeSession(db, nextState);
      await _loadMetaprogression();
      if (!mounted) return;

      if (nextState.phase == BattlePhase.victory ||
          nextState.phase == BattlePhase.quietComplete) {
        _spawnPop('Victory!', Theme.of(context).colorScheme.primary);
        await FeedbackService.milestone();
      } else if (nextState.phase == BattlePhase.learnedDefeat) {
        await FeedbackService.battleDefeat();
      } else if (nextState.phase == BattlePhase.escaped) {
        _spawnPop('Safe retreat', Theme.of(context).colorScheme.outline);
      }
      // The branches above await feedback sounds; re-check mounted before
      // touching BuildContext again (use_build_context_synchronously).
      if (!mounted) return;
      final rewardMessage = reward?.message;
      if (rewardMessage != null && rewardMessage.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(rewardMessage)),
        );
      }
      if (!mounted) return;
      _busy = false;
      setState(() {});
      return;
    }

    // Delay for enemy attack juice if battle continues
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    if (!nextState.isQuietMode) {
      if (nextState.shieldActive) {
        _spawnPop('Blocked', Theme.of(context).colorScheme.tertiary);
      } else {
        await _runHitstop(4);
        _doShake();
        _doFlash();
      }
    }
    if (!mounted) return;
    _busy = false;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final pet = _pet;
    final battle = _battle;
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        iconTheme: IconThemeData(color: Theme.of(context).colorScheme.onSurface),
        title: Text('Trials of the Path',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
        actions: [
          IconButton(
            tooltip: 'Recovery Codex',
            icon: const Icon(Icons.menu_book_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const RecoveryCodexScreen()),
            ),
          ),
          IconButton(
            tooltip: 'How Trials work',
            icon: Icon(Icons.help_outline, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7)),
            onPressed: _showTutorialSheet,
          ),
        ],
      ),
      body: pet == null
          ? Center(
              child: CircularProgressIndicator(color: Theme.of(context).colorScheme.primary))
          : battle == null
              ? _buildLobby(pet)
              : _buildBattle(battle),
    );
  }

  List<Widget> _buildSynergyChips() {
    final synergies =
        BattleCatalog.computeLinkedPairSynergies(_activeLoadoutIds);
    if (synergies.isEmpty) return const <Widget>[];
    return <Widget>[
      const SizedBox(height: 8),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final synergy in synergies)
            Chip(
              visualDensity: VisualDensity.compact,
              label: Text(synergy.label,
                  style: const TextStyle(fontSize: 11)),
            ),
        ],
      ),
    ];
  }

  Widget _buildLobby(RecoveryPet pet) {
    return FutureBuilder<int>(
      future: _battlesTodayFuture,
      builder: (context, snapshot) {
        final battles = snapshot.data ?? 0;
        final remaining = BattleSessionService.maxBattlesPerDay - battles;
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.shield_outlined,
                    size: 56, color: Theme.of(context).colorScheme.primary),
                const SizedBox(height: 16),
                Text('Trials of the Path',
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 22,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(
                  remaining > 0
                      ? '$remaining trials remaining today.\n'
                          'Face a coping hurdle or practice quiet reflection.'
                      : 'You have faced enough for today.\n'
                          'Quiet reflection is always open.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 13,
                      height: 1.5),
                ),
                const SizedBox(height: 16),
                // Gear score & path level display
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          // Expanded, not intrinsic width: at 400dp the
                          // three labels need ~405dp under the Ahem test
                          // font (and overflow on device at 2.0x text
                          // scale), so each stat takes a third and its
                          // label wraps instead of pushing the Row over.
                          Expanded(
                            child: _GearStat(
                              label: 'Relics Earned',
                              value: _relicCount.toString(),
                              icon: Icons.workspace_premium_outlined,
                            ),
                          ),
                          Expanded(
                            child: _GearStat(
                              label: 'Path Level',
                              value: pet.pathLevelComputed.toString(),
                              icon: Icons.star_outline,
                            ),
                          ),
                          Expanded(
                            child: _GearStat(
                              label: 'Ability Slots',
                              value: pet.abilitySlots.toString(),
                              icon: Icons.inventory_2_outlined,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      LinearProgressIndicator(
                        value: (pet.pathXp % 100) / 100.0,
                        minHeight: 6,
                        backgroundColor: Theme.of(context).colorScheme.outlineVariant,
                        color: Theme.of(context).colorScheme.primary,
                        borderRadius: BorderRadius.circular(3),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'XP to next level: ${100 - (pet.pathXp % 100)} · '
                        '${MetaprogressionService.rankForLevel(pet.pathLevelComputed).title}',
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 11),
                      ),
                      if (_buildModifiers.activeSynergies.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Active Synergies (Species · Relics · Path · Values)',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.primary,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final syn in _buildModifiers.activeSynergies)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.surface,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .outlineVariant,
                                  ),
                                ),
                                child: Text(
                                  syn,
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.onSurface,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // Customizable Skill Loadout (up to pet.abilitySlots)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Skill Loadout (${_activeLoadoutIds.length.clamp(0, pet.abilitySlots)}/${pet.abilitySlots} slots)',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final skill in BattleAction.customizablePool)
                            Builder(builder: (context) {
                              final unlocked =
                                  pet.pathLevelComputed >= skill.unlockLevel;
                              final selected = _activeLoadoutIds
                                  .contains(skill.type.name);
                              return FilterChip(
                                label: Text(
                                  unlocked
                                      ? skill.name
                                      : '${skill.name} (Lv ${skill.unlockLevel})',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                selected: unlocked && selected,
                                onSelected: unlocked
                                    ? (_) => _toggleLoadoutSkill(
                                          skill.type.name,
                                          pet.abilitySlots,
                                        )
                                    : null,
                              );
                            }),
                        ],
                      ),
                      ..._buildSynergyChips(),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                // Difficulty selection & quiet mode
                SegmentedButton<BattleDifficulty>(
                  segments: const [
                    ButtonSegment(value: BattleDifficulty.guided, label: Text('Guided')),
                    ButtonSegment(value: BattleDifficulty.standard, label: Text('Standard')),
                    ButtonSegment(value: BattleDifficulty.challenge, label: Text('Challenge')),
                  ],
                  selected: {_selectedDifficulty},
                  onSelectionChanged: (val) {
                    setState(() => _selectedDifficulty = val.first);
                  },
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  title: const Text('Quiet / Reflection Mode',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  subtitle: const Text('Non-combat mindful coping with equal growth',
                      style: TextStyle(fontSize: 12)),
                  value: _quietMode,
                  onChanged: (val) => setState(() => _quietMode = val),
                  contentPadding: EdgeInsets.zero,
                ),
                const SizedBox(height: 16),
                if (remaining > 0 || _quietMode)
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      icon: Icon(_quietMode ? Icons.self_improvement : Icons.shield_outlined),
                      label: Text(_quietMode ? 'Begin Reflection' : 'Begin Trial',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 16)),
                      onPressed: _startBattle,
                    ),
                  ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.psychology_alt_outlined),
                    label: const Text('Daily Scenario & Urge Trap Training'),
                    onPressed: () => Navigator.push(
                      context,
                      AppMotion.pageRoute(
                        context,
                        builder: (_) => const DailyScenarioScreen(),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.grid_on_outlined),
                    label: const Text('Lantern Walk (7x7 Mindful Grid)'),
                    onPressed: () => Navigator.push(
                      context,
                      AppMotion.pageRoute(
                        context,
                        builder: (_) => const LanternWalkScreen(),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBattle(BattleState battle) {
    final monsterColor = _colorFor(battle.monster);
    final pet = _pet;
    final availableActions = BattleCatalog.resolveCombatDeck(
      isQuietMode: battle.isQuietMode,
      petLevel: pet?.pathLevelComputed ?? 1,
      abilitySlots: pet?.abilitySlots ?? 4,
      preferredIds: _activeLoadoutIds,
      includeScan: !battle.monsterScanned,
      clarityReady: battle.isClarityReady,
    );

    // M14: the shake offset is computed inside an AnimatedBuilder whose
    // child is the whole battle column, so each shake frame rebuilds only
    // the Transform — never the screen (no per-frame setState).
    // The battle column is scrollable on purpose: at 2.0x text scale the
    // monster card + 200px stage + status card + ability Wrap exceed a
    // 731dp-tall phone, and a bare Column RenderFlex-overflows instead of
    // scrolling. Pinned by test/game/battle_accessibility_test.dart, which
    // pumps this real screen at 2.0x.
    return AnimatedBuilder(
      animation: _shake,
      builder: (context, child) {
        final t = _shake.value;
        final decay = 1 - t;
        return Transform.translate(
          offset: Offset(math.sin(t * math.pi * 6) * 10 * decay, 0),
          child: child,
        );
      },
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(14),
                border:
                    Border.all(color: monsterColor.withValues(alpha: 0.4)),
              ),
              child: Column(
                children: [
                  Text(battle.monster.name,
                      style: TextStyle(
                          color: monsterColor,
                          fontSize: 16,
                          fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: battle.monster.maxHp > 0
                          ? battle.monster.currentHp / battle.monster.maxHp
                          : 0.0,
                      minHeight: 8,
                      backgroundColor: Theme.of(context).colorScheme.outlineVariant,
                      color: monsterColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text('${battle.monster.currentHp} / ${battle.monster.maxHp} HP',
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 11)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _buildMonsterStage(battle, monsterColor),
            const SizedBox(height: 12),
            // Fixed height, not Expanded: an Expanded child is illegal
            // inside the SingleChildScrollView above, and 180dp still shows
            // several log lines at 2.0x.
            SizedBox(
              height: 180,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
                ),
                child: ListView.builder(
                  itemCount: battle.battleLog.length,
                  itemBuilder: (context, index) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      battle.battleLog[index],
                      style: TextStyle(
                          color: index == 0
                              ? Theme.of(context).colorScheme.onSurface
                              : Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 13),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  Semantics(
                    label: 'Resolve ${battle.resolve} of ${battle.maxResolve}',
                    // UI/UX 6: the row below repeats "Resolve" and the
                    // numbers, so without this the label is read twice.
                    excludeSemantics: true,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Resolve',
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                        Text('${battle.resolve} / ${battle.maxResolve}',
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.tertiary,
                                fontSize: 12,
                                fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: ExcludeSemantics(
                      child: LinearProgressIndicator(
                        value: battle.maxResolve > 0
                            ? battle.resolve / battle.maxResolve
                            : 0.0,
                        minHeight: 8,
                        backgroundColor: Theme.of(context).colorScheme.outlineVariant,
                        color: Theme.of(context).colorScheme.tertiary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Clarity Surge',
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                              fontSize: 11)),
                      Text('${battle.claritySurge}%',
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.secondary,
                              fontSize: 11,
                              fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: ExcludeSemantics(
                      child: LinearProgressIndicator(
                        value: battle.claritySurge / 100.0,
                        minHeight: 6,
                        backgroundColor:
                            Theme.of(context).colorScheme.outlineVariant,
                        color: Theme.of(context).colorScheme.secondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Semantics(
                    label: 'Focus ${battle.focus} of 5',
                    // UI/UX 6, adapted: the shield chip nested in this row
                    // carries its OWN label ("Shield active, blocks the next
                    // hit"), so excluding the whole subtree would silence a
                    // gameplay state. The two duplicative Texts are excluded
                    // individually instead; the dots are already excluded.
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ExcludeSemantics(
                              child: Text('Focus',
                                  style: TextStyle(
                                      color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 11)),
                            ),
                            const SizedBox(width: 8),
                            for (var i = 0; i < 5; i++)
                              ExcludeSemantics(
                                child: Container(
                                  margin: const EdgeInsets.only(right: 4),
                                  width: 14,
                                  height: 14,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: i < battle.focus
                                        ? Theme.of(context).colorScheme.primary
                                        : Colors.transparent,
                                    border: Border.all(
                                        color: i < battle.focus
                                            ? Theme.of(context).colorScheme.primary
                                            : Theme.of(context).colorScheme.outlineVariant),
                                    boxShadow: i < battle.focus
                                        ? [
                                            BoxShadow(
                                                color: Theme.of(context).colorScheme.primary
                                                    .withValues(alpha: 0.5),
                                                blurRadius: 4)
                                          ]
                                        : null,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        Wrap(
                          spacing: 10,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            ExcludeSemantics(
                              child: Text('+1 / turn',
                                  style: TextStyle(
                                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                                      fontSize: 12)),
                            ),
                            if (battle.shieldActive)
                              Semantics(
                                label: 'Shield active, blocks the next hit',
                                // UI/UX 6: the chip below repeats "Shield", so
                                // without this the label is read twice.
                                excludeSemantics: true,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context).colorScheme.tertiary.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: Theme.of(context).colorScheme.tertiary),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      ExcludeSemantics(
                                        child: Icon(Icons.shield,
                                            size: 12, color: Theme.of(context).colorScheme.tertiary),
                                      ),
                                      const SizedBox(width: 4),
                                      Text('Shield',
                                          style: TextStyle(
                                              color: Theme.of(context).colorScheme.tertiary, fontSize: 12)),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (battle.phase == BattlePhase.playerTurn)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final ability in availableActions)
                    _AbilityButton(
                      ability: ability,
                      enabled: battle.focus >= ability.focusCost && !_busy,
                      onTap: () => _useAbility(ability),
                    ),
                ],
              )
            else if (battle.isTerminal)
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: (battle.phase == BattlePhase.victory ||
                            battle.phase == BattlePhase.quietComplete)
                        ? Theme.of(context).colorScheme.tertiary
                        : Theme.of(context).colorScheme.surfaceContainer,
                    foregroundColor: (battle.phase == BattlePhase.victory ||
                            battle.phase == BattlePhase.quietComplete)
                        ? Theme.of(context).colorScheme.onTertiary
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  onPressed: () {
                    // Returning to the lobby is the explicit refresh point:
                    // a completed battle increments the count, so the cached
                    // future is re-created here and only here.
                    setState(() {
                      _battle = null;
                      _battlesTodayFuture =
                          BattleSessionService.getBattlesToday();
                    });
                  },
                  child: Text(
                      (battle.phase == BattlePhase.victory ||
                              battle.phase == BattlePhase.quietComplete)
                          ? 'Victory — return'
                          : 'Learned something — return',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMonsterVisual(
    BattleState battle,
    Color monsterColor,
    double hitFlash,
  ) {
    final kind = _kindFor(battle.monster);
    final fallbackPainter = TrialMonsterPainter(
      kind: kind,
      baseColor: Color.lerp(
              monsterColor, Colors.white, hitFlash * 0.55) ??
          monsterColor,
      t: _breath.value,
      hitFlash: hitFlash,
    );

    if (kind != TrialMonsterKind.wraith) {
      return CustomPaint(painter: fallbackPainter);
    }

    final isResolved = battle.isTerminal &&
        (battle.phase == BattlePhase.victory ||
            battle.phase == BattlePhase.quietComplete);
    final isHit = hitFlash > 0.05;

    final int startFrame;
    final int frameCount;
    final Duration frameDuration;
    final bool loop;

    if (isResolved) {
      startFrame = CravingWraithSpriteConfig.fadeStart;
      frameCount = CravingWraithSpriteConfig.fadeCount;
      frameDuration = CravingWraithSpriteConfig.fadeDuration;
      loop = false;
    } else if (isHit) {
      startFrame = CravingWraithSpriteConfig.hitStart;
      frameCount = CravingWraithSpriteConfig.hitCount;
      frameDuration = CravingWraithSpriteConfig.hitDuration;
      loop = false;
    } else {
      startFrame = CravingWraithSpriteConfig.idleStart;
      frameCount = CravingWraithSpriteConfig.idleCount;
      frameDuration = CravingWraithSpriteConfig.idleDuration;
      loop = true;
    }

    return GameSpriteStage(
      key: ValueKey('wraith_${startFrame}_$loop'),
      assetPath: CravingWraithSpriteConfig.asset,
      startFrame: startFrame,
      frameCount: frameCount,
      frameDuration: frameDuration,
      loop: loop,
      staticFrame: CravingWraithSpriteConfig.staticFrame,
      flashColor: isHit ? Colors.white : null,
      flashAmount: isHit ? (hitFlash * 0.55).clamp(0.0, 1.0) : 0.0,
      fallback: CustomPaint(painter: fallbackPainter),
    );
  }

  Widget _buildMonsterStage(BattleState battle, Color monsterColor) {
    return SizedBox(
      height: 200,
      child: AnimatedBuilder(
        animation: _breath,
        builder: (context, _) => Stack(
          fit: StackFit.expand,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: CustomPaint(
                painter: TrialAmbiencePainter(
                    t: _breath.value, tint: monsterColor),
              ),
            ),
            Center(
              // P4 (x-m5): the lunge offset follows its notifier, so the
              // lunge rebuilds only this subtree, never the battle screen.
              child: ValueListenableBuilder<double>(
                valueListenable: _lungeN,
                builder: (context, lunge, _) => Transform.translate(
                  offset: Offset(lunge, 0),
                  child: SizedBox(
                    width: 160,
                    height: 160,
                    // M14: flash is scoped to the monster visual only — each
                    // flash frame rebuilds this AnimatedBuilder subtree, never
                    // the screen (no per-frame setState). Same value as before:
                    // hitFlash = 1 - _flash.value.
                    child: AnimatedBuilder(
                      animation: _flash,
                      builder: (context, _) => _buildMonsterVisual(
                        battle,
                        monsterColor,
                        1 - _flash.value,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // P4 (x-m5): pops follow their notifier — a pop writes one
            // value and only this overlay rebuilds, never the battle screen.
            ValueListenableBuilder<List<_Pop>>(
              valueListenable: _popsN,
              builder: (context, pops, _) => Stack(
                children: [
                  for (final pop in pops)
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 24 + pop.y,
                      child: IgnorePointer(
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 140),
                          opacity: pop.opacity,
                          child: Center(
                            child: Text(pop.text,
                                style: TextStyle(
                                    color: pop.color ??
                                        Theme.of(context).colorScheme.onSurface,
                                    fontSize: 22,
                                    fontWeight: FontWeight.w900,
                                    shadows: [
                                      Shadow(
                                          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.54),
                                          blurRadius: 6,
                                          offset: const Offset(0, 1))
                                    ])),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (battle.shieldActive)
              Positioned.fill(
                child: IgnorePointer(
                  child: Center(
                    child: Container(
                      width: 150,
                      height: 150,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: Theme.of(context).colorScheme.tertiary.withValues(alpha: 0.5),
                            width: 2),
                        boxShadow: [
                          BoxShadow(
                              color:
                                  Theme.of(context).colorScheme.tertiary.withValues(alpha: 0.18),
                              blurRadius: 18,
                              spreadRadius: 4),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AbilityButton extends StatelessWidget {
  final BattleAction ability;
  final bool enabled;
  final VoidCallback onTap;

  const _AbilityButton(
      {required this.ability, required this.enabled, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: enabled,
      label: '${ability.name}, ${ability.focusCost} Focus',
      // UI/UX 6, ToolCard pattern: the button below repeats the name and
      // the cost, so without this the label is read twice. `onTap` is
      // repeated because excluding the InkWell also drops its action.
      excludeSemantics: true,
      onTap: enabled ? onTap : null,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: enabled
              ? Theme.of(context).colorScheme.surfaceContainer
              : Theme.of(context).colorScheme.surfaceContainer.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: enabled ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
        child: Column(
          children: [
            Wrap(
              spacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(ability.name,
                    style: TextStyle(
                        color: enabled
                            ? Theme.of(context).colorScheme.onSurface
                            : Theme.of(context).colorScheme.outline,
                        fontSize: 13,
                        fontWeight: FontWeight.w600)),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(
                    color: enabled
                        ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.18)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                        color: enabled
                            ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.5)
                            : Theme.of(context).colorScheme.outlineVariant),
                  ),
                  child: Text('${ability.focusCost}●',
                      style: TextStyle(
                          color:
                              enabled ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.outline,
                          fontSize: 12,
                          fontWeight: FontWeight.bold)),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
                ability.heals && ability.shields
                    ? 'Heal + Shield'
                    : ability.minDamage > 0 && ability.shields
                        ? '${ability.minDamage}–${ability.maxDamage} + Shield'
                        : ability.shields
                            ? 'Block next hit'
                            : ability.heals
                                ? 'Restore Resolve'
                                : ability.isEscape
                                    ? 'Safe Exit'
                                    : ability.isReflection
                                        ? 'Mindful Step'
                                        : '${ability.minDamage}–${ability.maxDamage} dmg',
                style: TextStyle(
                    color: enabled ? Theme.of(context).colorScheme.onSurfaceVariant : Theme.of(context).colorScheme.outline,
                    fontSize: 12)),
          ],
        ),
        ),
      ),
    );
  }
}

/// Gear stat display widget for the Trials lobby.
class _GearStat extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;

  const _GearStat({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary, size: 24),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}
