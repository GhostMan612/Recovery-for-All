// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================
//
// lib/widgets/companion_guide_overlay.dart
//
// Pet-avatar guide overlay — draggable, collapsible, reduce-motion aware.
// Shows the next eligible tutorial from CompanionGuideService.
// Self-healing: never crashes if a tutorial's route is missing.
// Uses AvatarVisualLayer + Lottie aura (reuses pet_home_screen avatar).

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lottie/lottie.dart';

import '../core/motion/app_motion.dart';
import '../services/companion_guide_service.dart';
import '../services/hardware_tier_service.dart';
import '../services/recovery_pet_service.dart';
import '../widgets/avatar_visual_layer.dart';

class CompanionGuideOverlay extends StatefulWidget {
  final CompanionGuideService guideService;

  const CompanionGuideOverlay({
    super.key,
    required this.guideService,
  });

  @override
  State<CompanionGuideOverlay> createState() => CompanionGuideOverlayState();
}

/// State is public (not private) so the dashboard shell can collapse the
/// expanded tutorial panel from its Android-back handler: back while the
/// panel is open collapses it instead of leaving the tab.
class CompanionGuideOverlayState extends State<CompanionGuideOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _expandController;
  late final AnimationController _auraController;
  late final AnimationController _bobController;

  StreamSubscription? _eligibleSub;
  RecoveryPet? _pet;
  CompanionTutorial? _currentTutorial;
  int _currentStepIndex = 0;
  bool _isExpanded = false;
  bool _isDragging = false;

  /// Drag position, held in a ValueNotifier (P4/x-m5): a drag writes one
  /// Offset and only the Positioned bubble rebuilds, instead of setState
  /// rebuilding the whole overlay — AvatarVisualLayer, Lottie aura, panel
  /// — per pan event. `_isDragging` is a plain flag now: nothing in build
  /// reads it, so it never needed a rebuild in the first place.
  final ValueNotifier<Offset> _overlayPositionN =
      ValueNotifier<Offset>(const Offset(16, 100));
  final GlobalKey _avatarKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _expandController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _auraController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    _bobController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );
    // The tickers are the cost, not the offsets: build() already zeroes the
    // bob/aura offsets under reduce-motion, but the controllers kept ticking
    // underneath. Start/stop the repeats from the motion setting, and keep
    // them in sync when the Settings toggle flips mid-session.
    // `platformReduceMotion` is the initState read (no MediaQuery ancestor
    // yet) — invariant 6 sanctions exactly this shape; splash_screen.dart:51
    // is the precedent. Low-end joins it: build() treats low-end as reduced
    // motion too, so a low-end ticker would be pure waste.
    _syncMotionRepeat();
    AppMotion.userReduceMotion.addListener(_syncMotionRepeat);

    _eligibleSub = widget.guideService.eligibleTutorials.listen((tutorials) {
      if (mounted) {
        setState(() {
          _currentTutorial = tutorials.firstOrNull;
          _currentStepIndex = 0;
        });
      }
    });

    unawaited(widget.guideService.loadEnabled());
    _loadPrefs();
    _loadPetAndTutorial();
  }

  /// Start the aura/bob repeats only when motion is wanted; stop them when
  /// it is not. A stopped controller holds its value, so build() keeps
  /// rendering the static frame — and toggling the preference back on
  /// resumes from there instead of needing a remount.
  void _syncMotionRepeat() {
    final reduced =
        AppMotion.platformReduceMotion || HardwareTierService.isLowEnd;
    if (reduced) {
      _auraController.stop();
      _bobController.stop();
    } else {
      if (!_auraController.isAnimating) {
        _auraController.repeat(reverse: true);
      }
      if (!_bobController.isAnimating) {
        _bobController.repeat(reverse: true);
      }
    }
  }

  Future<void> _loadPrefs() async {
    final prefs = SharedPreferencesAsync();
    // Awaited BEFORE setState: the closure is synchronous, so the reads
    // cannot live inside it (Async getters are Futures, unlike the old
    // sync API). Same values, same timing.
    final isCollapsed = await prefs.getBool('companion_guide_collapsed') ?? true;
    final posX = await prefs.getDouble('companion_guide_pos_x') ?? 16.0;
    final posY = await prefs.getDouble('companion_guide_pos_y') ?? 100.0;
    if (!mounted) return;
    setState(() {
      // Collapsed unless the user left it expanded: a fresh mount must
      // show the bubble only. Expanded-by-default put the full-screen
      // tutorial panel over the shell on open, which hid the tab bodies
      // from hit-testing (SkyCrown / Library) and painted a second
      // AvatarVisualLayer beside the bubble's.
      _isExpanded = !isCollapsed;
      _overlayPositionN.value = Offset(posX, posY);
    });
  }

  Future<void> _savePrefs() async {
    final prefs = SharedPreferencesAsync();
    await prefs.setBool('companion_guide_collapsed', !_isExpanded);
    await prefs.setDouble('companion_guide_pos_x', _overlayPositionN.value.dx);
    await prefs.setDouble('companion_guide_pos_y', _overlayPositionN.value.dy);
  }

  Future<void> _loadPetAndTutorial() async {
    final pet = await RecoveryPetService.ensureHatched();
    final pathways = await _getUserPathways();
    final tutorial = await widget.guideService.getNextEligibleTutorial(pathways.toSet());
    if (mounted) {
      setState(() {
        _pet = pet;
        _currentTutorial = tutorial;
      });
    }
  }

  Future<List<String>> _getUserPathways() async {
    final prefs = SharedPreferencesAsync();
    final raw = await prefs.getString('active_user_profile');
    if (raw == null) return [];
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final paths = map['activePaths'] as List?;
      return paths?.map((e) => e.toString()).toList() ?? [];
    } catch (_) {
      return [];
    }
  }

  @override
  void dispose() {
    _eligibleSub?.cancel();
    AppMotion.userReduceMotion.removeListener(_syncMotionRepeat);
    _overlayPositionN.dispose();
    _expandController.dispose();
    _auraController.dispose();
    _bobController.dispose();
    super.dispose();
  }

  void _nextStep() {
    if (_currentTutorial == null) return;
    if (_currentStepIndex < _currentTutorial!.steps.length - 1) {
      setState(() => _currentStepIndex++);
    } else {
      _completeTutorial();
    }
  }

  Future<void> _completeTutorial() async {
    if (_currentTutorial == null) return;
    await widget.guideService.markCompleted(_currentTutorial!.id);
  }

  Future<void> _dismissTutorial() async {
    if (_currentTutorial == null) return;
    await widget.guideService.dismissTutorial(_currentTutorial!.id);
  }

  void _toggleExpanded() {
    setState(() {
      _isExpanded = !_isExpanded;
      if (_isExpanded) {
        _expandController.forward();
      } else {
        _expandController.reverse();
      }
    });
    _savePrefs();
  }

  /// Collapses the expanded tutorial panel, if one is open. Returns true
  /// when a panel was open and is now collapsed, so the dashboard's
  /// Android-back handler can consume the gesture instead of navigating
  /// to the back target (or exiting). False when already collapsed —
  /// the gesture then proceeds to the shell's normal back handling.
  bool collapsePanel() {
    if (!_isExpanded) return false;
    _toggleExpanded();
    return true;
  }

  void _handleDragStart(DragStartDetails details) {
    _isDragging = true;
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (!_isDragging) return;
    // P4 (x-m5): notifier write only — no setState, so the drag repaints
    // just the bubble's Positioned instead of the whole overlay.
    final next = _overlayPositionN.value + details.delta;
    final size = MediaQuery.of(context).size;
    _overlayPositionN.value = Offset(
      next.dx.clamp(0, size.width - 100),
      next.dy.clamp(0, size.height - 200),
    );
  }

  void _handleDragEnd(DragEndDetails details) {
    _isDragging = false;
    _savePrefs();
  }

  @override
  Widget build(BuildContext context) {
    // The Settings toggle hides the guide live; the notifier is the single
    // source, so the overlay rebuilds from it rather than caching the flag.
    return ValueListenableBuilder<bool>(
      valueListenable: widget.guideService.enabled,
      builder: (context, guideEnabled, _) =>
          _buildGuide(context, guideEnabled),
    );
  }

  Widget _buildGuide(BuildContext context, bool guideEnabled) {
    if (!guideEnabled || _pet == null || _currentTutorial == null) {
      return const SizedBox.shrink();
    }

    final reducedMotion = AppMotion.reduceMotionOf(context) || HardwareTierService.isLowEnd;

    return Stack(
      children: [
        // Draggable avatar bubble (always visible when not expanded).
        // P4 (x-m5): the Positioned follows the drag notifier, so a pan
        // rebuilds only this subtree, never the overlay.
        ValueListenableBuilder<Offset>(
          valueListenable: _overlayPositionN,
          builder: (context, position, _) => Positioned(
            left: position.dx,
            top: position.dy,
            child: GestureDetector(
              onPanStart: _handleDragStart,
              onPanUpdate: _handleDragUpdate,
              onPanEnd: _handleDragEnd,
              onTap: _toggleExpanded,
              child: AnimatedBuilder(
                animation: Listenable.merge([_bobController, _auraController]),
                builder: (context, child) {
                  final bobOffset = reducedMotion
                      ? 0.0
                      : sin(_bobController.value * 2 * pi) * 4.0;
                  final auraScale = reducedMotion
                      ? 1.0
                      : 1.0 + 0.05 * sin(_auraController.value * 2 * pi);
                  return Transform.translate(
                    offset: Offset(0, bobOffset),
                    child: Transform.scale(
                      scale: auraScale,
                      child: _buildAvatarBubble(reducedMotion),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        // Expanded tutorial panel
        if (_isExpanded)
          Positioned.fill(
            child: _buildTutorialPanel(reducedMotion),
          ),
      ],
    );
  }

  Widget _buildAvatarBubble(bool reducedMotion) {
    return Container(
      key: _avatarKey,
      width: 80,
      height: 80,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
            blurRadius: 12,
            spreadRadius: 2,
          ),
]
                ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Lottie aura (reuses avatar aura system) — DotLottie
          if (!reducedMotion)
            Lottie.asset(
              'assets/lottie/aura_warm.lottie',
              width: 96,
              height: 96,
              repeat: true,
              animate: true,
              errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
            ),
          // Pet avatar
          AvatarVisualLayer(
            pet: _pet!,
            size: 72,
            showAura: false,
            compact: true,
          ),
          // Notification dot
          if (_currentStepIndex < (_currentTutorial?.steps.length ?? 1) - 1)
            Positioned(
              top: 4,
              right: 4,
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  // `onPrimary`, not Colors.black: the dot is a primary fill,
                  // and primary flips tone with brightness, so a hardcoded
                  // black ring vanishes against it in dark mode. The ring is
                  // the dot's outline, so it takes the role designed to pair
                  // with the primary fill — readable in both modes.
                  color: Theme.of(context).colorScheme.primary,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Theme.of(context).colorScheme.onPrimary,
                    width: 2,
                  ),
                ),
              ),
),
                  ],
                ),
    );
  }

  Widget _buildTutorialPanel(bool reducedMotion) {
    final tutorial = _currentTutorial!;
    final step = tutorial.steps[_currentStepIndex];
    final isLastStep = _currentStepIndex == tutorial.steps.length - 1;

    return Scaffold(
      backgroundColor: Colors.black.withValues(alpha: 0.3),
      body: GestureDetector(
        onTap: () => setState(() => _isExpanded = false),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: AnimatedBuilder(
            animation: _expandController,
            builder: (context, child) {
              return Transform.translate(
                offset: Offset(0, 100 * (1 - _expandController.value)),
                child: Opacity(
                  opacity: _expandController.value,
                  child: child,
                ),
              );
            },
            child: Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(20),
              constraints: const BoxConstraints(maxWidth: 360),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3)),
                boxShadow: [
                  BoxShadow(
                    // colorScheme.shadow, not Colors.black: the panel is a
                    // scheme surfaceContainer, so the shadow must come from
                    // the scheme too — invariant 9 flags a hardcoded black
                    // sitting on a scheme panel.
                    color: Theme.of(context).colorScheme.shadow.withValues(alpha: 0.4),
                    blurRadius: 24,
                    offset: const Offset(0, -8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tutorial.title,
                              style: TextStyle(
                                // onSurface, not Colors.white. The panel is
                                // `surfaceContainer`, which is near-white in
                                // light mode, so the tutorial title rendered
                                // invisible there — and being `const` it could
                                // not read the theme at all, which is how it
                                // survived so long.
                                color: Theme.of(context).colorScheme.onSurface,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              'Step ${_currentStepIndex + 1} of ${tutorial.steps.length}',
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurfaceVariant,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        icon: Icon(Icons.close, color: Theme.of(context).colorScheme.onSurfaceVariant),
                        onPressed: () => setState(() => _isExpanded = false),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // Avatar in panel (smaller)
                  Center(
                    child: AvatarVisualLayer(
                      pet: _pet!,
                      size: 80,
                      showAura: !reducedMotion,
                      compact: true,
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Step text
                  Text(
                    step.text,
                    style: TextStyle(
                      // onSurface, not Colors.white — same reasoning as the
                      // title: white on `surfaceContainer` is invisible in
                      // light mode, and this is the body copy the user is
                      // here to read.
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 15,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 20),
                  // Progress indicator
                  Row(
                    children: List.generate(tutorial.steps.length, (index) {
                      return Expanded(
                        child: Container(
                          height: 4,
                          margin: EdgeInsets.only(right: index < tutorial.steps.length - 1 ? 6 : 0),
                          decoration: BoxDecoration(
                            color: index <= _currentStepIndex
                                ? Theme.of(context).colorScheme.primary
                                : Theme.of(context).colorScheme.outlineVariant,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 20),
                  // Actions
                  Row(
                    children: _buildActionButtons(isLastStep),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildActionButtons(bool isLastStep) {
    final buttons = <Widget>[];
    if (!isLastStep) {
      buttons.add(
        Expanded(
          child: OutlinedButton(
            onPressed: _dismissTutorial,
            style: OutlinedButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
              side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
            child: const Text('Not now'),
          ),
        ),
      );
    } else {
      buttons.add(
        Expanded(
          child: OutlinedButton(
            onPressed: _dismissTutorial,
            style: OutlinedButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
              side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
            child: const Text('Dismiss'),
          ),
        ),
      );
    }
    buttons.add(const SizedBox(width: 12));
    buttons.add(
      Expanded(
        child: ElevatedButton(
          onPressed: isLastStep ? _completeTutorial : _nextStep,
          style: ElevatedButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.primary,
            // onPrimary, not Colors.black. M3 primary is a light tone in light
            // mode and a dark tone in dark mode, so a hardcoded black label is
            // invisible in light mode — and a hardcoded white one would fail
            // symmetrically in dark. This is invariant 9's exact case, and it
            // had been missed because the two properties sat on adjacent lines.
            foregroundColor: Theme.of(context).colorScheme.onPrimary,
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Text(
            isLastStep ? 'Complete' : 'Next',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
    return buttons;
  }
}

extension on List<CompanionTutorial> {
  CompanionTutorial? get firstOrNull => isEmpty ? null : first;
}