// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// lib/screens/onboarding_screen.dart

import 'package:flutter/material.dart';
import 'dart:convert';
import '../database/recovery_database.dart';
import '../core/motion/app_motion.dart';
import '../core/resources/external_launch_helper.dart';
import '../core/theme/app_colors.dart';
import '../services/recovery_pet_service.dart';
import '../services/sos_notification_service.dart';
import '../widgets/app_primitives.dart';
import '../widgets/celestial_artwork.dart';
import '../widgets/cosmetic_icon_painter.dart';
import '../widgets/themed_background.dart';
import '../widgets/avatar_visual_layer.dart';
import 'avatar_dresser_screen.dart';
import '../services/pet_cosmetic_catalog.dart';

class OnboardingScreen extends StatefulWidget {
  final RecoveryDatabase database;
  final VoidCallback onOnboardingComplete;
  
  const OnboardingScreen({
    super.key,
    required this.database,
    required this.onOnboardingComplete,
  });
  
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentStep = 0;
  bool _isFinalizing = false;
  
  // State Data
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _sponsorPhoneController = TextEditingController();
  final Set<String> _selectedGoals = {};
  final Set<String> _selectedPaths = {};
  final Set<String> _selectedTools = {};
  final Set<String> _selectedCoreValues = {};
  double _stressResponse = 0.5;
  double _coachTone = 0.6;
  double _spiritualOpenness = 0.5;

  static const int _valuesStepIndex = 4;
  static const int _phoneStepIndex = 5;
  static const int _lastStepIndex = 6;

  String? _selectedPreset;
  RecoveryPet? _draftPet;

  // Blueprint Data Pools — inclusive by design: users pick what fits and
  // the app tailors the dashboard around those choices, nothing more.
  final List<String> _goalsPool = [
    // Substances
    'Alcohol', 'Opioids', 'Nicotine / Vaping', 'Cannabis', 'Stimulants',
    'Prescription Meds',
    // Behaviors
    'Gambling', 'Gaming', 'Social Media', 'Shopping / Spending',
    'Food / Binge Eating', 'Pornography', 'Sex / Love Addiction',
    'Workaholism',
    // Underlying & emotional
    'Self-Harm', 'Trauma (PTSD)', 'Grief & Loss', 'Anxiety', 'Depression',
    'Anger / Rage', 'Codependency', 'People-Pleasing', 'Perfectionism',
    'Loneliness / Isolation',
  ];

  /// 25 core values — Schwartz foundations + recovery-relevant additions.
  /// Users pick up to 10.
  final List<String> _coreValuesPool = const [
    // Schwartz foundations
    'Self-Direction', 'Benevolence', 'Universalism', 'Security', 'Tradition',
    'Conformity', 'Hedonism', 'Achievement', 'Power', 'Stimulation',
    // Recovery additions
    'Honesty', 'Humility', 'Courage', 'Connection', 'Discipline',
    'Compassion', 'Gratitude', 'Creativity', 'Wisdom', 'Service to Others',
    'Integrity', 'Balance & Harmony', 'Growth', 'Freedom', 'Family',
  ];

  final Map<String, String> _pathwaysPool = {
    '12-Step (AA/NA)': 'Traditional step-based community and sponsorship.',
    'SMART Recovery': 'CBT-based practical tools for behavior change.',
    'Recovery Dharma': 'Buddhist-inspired mindfulness and meditation.',
    'Wellbriety': 'Indigenous cultural teachings and Medicine Wheel.',
    'Secular/Agnostic': 'Science-based, non-spiritual approaches.',
    'Therapy & CBT': 'Professional support, cognitive skills, coping tools.',
    'Celebrate Recovery':
        'Christ-centered 12 steps and the 8 Principles from the Beatitudes.',
    'LifeRing (Secular)':
        'Sobriety, Secularity, Self-Direction. Crosstalk-friendly peer meetings — you design your own plan.',
    'Women for Sobriety':
        'The New Life Program: thirteen acceptance statements built for women in recovery.',
  };

  /// Pathway → toolbox suggestions (pre-checked; user can untoggle).
  static const Map<String, List<String>> _pathToolSuggestions = {
    '12-Step (AA/NA)': ['Daily Reflections'],
    'SMART Recovery': ['Cost-Benefit Analysis'],
    'Recovery Dharma': ['Meditation Timer'],
    'Wellbriety': ['Medicine Wheel'],
    'Secular/Agnostic': [],
    'Therapy & CBT': ['Wellness Check-In'],
    'Celebrate Recovery': ['Daily Reflections'],
    'LifeRing (Secular)': ['Urge Surfing Timer', 'Cost-Benefit Analysis'],
    'Women for Sobriety': ['Daily Reflections', 'Wellness Check-In'],
  };

  Set<String> get _suggestedTools => _selectedPaths
      .expand((p) => _pathToolSuggestions[p] ?? const <String>[])
      .toSet();

  /// Suggestions explicitly turned off — respected until pathways change.
  final Set<String> _dismissedSuggestions = {};

  final Map<String, String> _toolsPool = {
    'Urge Surfing Timer': 'Visual tool to ride out cravings.',
    'Daily Reflections': 'Morning readings and intentions.',
    'Cost-Benefit Analysis': 'SMART tool to weigh choices.',
    'Medicine Wheel': 'Track balance across 4 quadrants.',
    'Meeting Finder': 'Locate local and virtual rooms.',
    'Encrypted Journal': 'Private space for deep reflection.',
    'Meditation Timer': 'Grounded breathing sessions.',
    'Wellness Check-In': 'Six-dimension balance check.',
  };

  @override
  void dispose() {
    _pageController.dispose();
    _usernameController.dispose();
    _sponsorPhoneController.dispose();
    super.dispose();
  }

  void _nextStep() {
    if (_currentStep == _valuesStepIndex && _selectedCoreValues.length < 3) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Pick at least 3 values that guide you.'),
          backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        ),
      );
      return;
    }
    // P-RT-6: the sponsor phone uses the same shared SOS rule as
    // Settings — a too-short number blocks leaving this step with the
    // same error Settings shows, so onboarding can no longer store a
    // number Settings would reject. Empty stays valid (optional).
    if (_currentStep == _phoneStepIndex) {
      final phoneError = SosNotificationService.validatePhoneNumber(
        _sponsorPhoneController.text,
      );
      if (phoneError != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(phoneError),
            backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
          ),
        );
        return;
      }
    }
    if (_currentStep < _lastStepIndex) {
      _goToStep(_currentStep + 1);
    } else if (!_isFinalizing) {
      _finalizeOnboarding();
    }
  }

  void _previousStep() {
    if (_currentStep > 0) {
      _goToStep(_currentStep - 1);
    }
  }

  /// U11: system-back guard, matching the resource-viewer PopScope pattern
  /// (`canPop: false` + `onPopInvokedWithResult`). Mid-flow back steps to
  /// the previous step, exactly like the on-screen Back button. On step 0
  /// there is no previous step, so back asks first: the answers live only
  /// in memory until finalize, and leaving discards them. While finalize
  /// is running the route is about to be replaced, so back is ignored
  /// rather than popping mid-write.
  Future<void> _handleBack() async {
    if (_isFinalizing) return;
    if (_currentStep > 0) {
      _previousStep();
      return;
    }
    final scheme = Theme.of(context).colorScheme;
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: scheme.surfaceContainer,
        title: Text('Leave setup?',
            style: TextStyle(color: scheme.onSurface, fontSize: 16)),
        content: Text(
          'Your answers so far won\'t be saved. You can replay onboarding '
          'any time from Settings.',
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text('Stay',
                style: TextStyle(color: scheme.onSurfaceVariant)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child:
                Text('Leave', style: TextStyle(color: scheme.primary)),
          ),
        ],
      ),
    );
    if (leave == true && mounted) Navigator.of(context).pop();
  }

  /// Phase 14: the step transition is the one piece of motion in this flow
  /// that ignored the system setting. Everyone who turned animations off was
  /// still given a 300ms slide on every Back and Next, so it now jumps.
  void _goToStep(int step) {
    setState(() => _currentStep = step);
    if (AppMotion.reduceMotionOf(context)) {
      _pageController.jumpToPage(step);
    } else {
      _pageController.animateToPage(
        step,
        duration: AppMotion.normal,
        curve: Curves.easeInOut,
      );
    }
  }

  Future<void> _finalizeOnboarding() async {
    setState(() => _isFinalizing = true);
    try {
      // U11: a replay overwrites the whole profile row. On first run there
      // is no row, so this stays `false` there; on a replay it carries the
      // biometric lock forward instead of silently switching it off.
      final existing =
          await widget.database.getProfile('active_user_profile');
      final profile = Profile(
        id: 'active_user_profile',
        anonymousUsername: _usernameController.text.isNotEmpty
            ? _usernameController.text.trim()
            : 'Anonymous',
        createdAt: DateTime.now().millisecondsSinceEpoch,
        biometricLockEnabled: existing?.biometricLockEnabled ?? false,
        selectedGoals: jsonEncode(_selectedGoals.toList()),
        activePaths: jsonEncode(_selectedPaths.toList()),
        selectedValues: jsonEncode(_selectedTools.toList()), // Storing tools in values column for MVP
        sponsorPhone: _sponsorPhoneController.text.trim().isEmpty
            ? null
            : _sponsorPhoneController.text.trim(),
        customHelpPhone: null,
        personalityJson: jsonEncode({
          'coreValues': _selectedCoreValues.toList(),
          'stressResponse': _stressResponse,
          'coachTone': _coachTone,
          'spiritualOpenness': _spiritualOpenness,
        }),
      );
      
      // 1. Provision Local Drift Database
      await widget.database.saveProfile(profile);

      // Seed active Counters from selected focus/substance goals on first setup.
      // One-shot read, not watchAllCounters().first: finalize only needs a
      // point-in-time answer, and a watch stream's disposal timer deadlocks
      // widget tests awaiting this future (see getAllCounters).
      final existingCounters = await widget.database.getAllCounters();
      if (existingCounters.isEmpty && _selectedGoals.isNotEmpty) {
        final nowMs = DateTime.now().millisecondsSinceEpoch;
        var idx = 0;
        for (final goal in _selectedGoals.take(5)) {
          await widget.database.addCounter(
            Counter(
              id: 'counter_${nowMs}_$idx',
              label: goal,
              startDateTime: nowMs,
              isActive: true,
              dailyCost: 0.0,
            ),
          );
          idx++;
        }
      }

      // The sponsor phone is already persisted with the profile above
      // (Drift `profiles.sponsor_phone`, the canonical copy — P20). It
      // used to be duplicated into plaintext SOS prefs here; that copy
      // is gone, and the SOS hub reads secure storage instead.

      // 2. Hatch Local Companion
      await RecoveryPetService.ensureHatched(
        name: _usernameController.text.isNotEmpty
            ? _usernameController.text.trim()
            : null,
      );
      if (_selectedPreset != null) {
        await RecoveryPetService.applyStarterPreset(_selectedPreset!);
      }
      if (_draftPet != null) {
        await RecoveryPetService.save(_draftPet!);
      }

      // 3. Complete and Route to Dashboard
      widget.onOnboardingComplete();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isFinalizing = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error initializing platform: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final motionDur = AppMotion.duration(context, AppMotion.normal);
    // U11: the exit guard lives here, not on the AppBar — the flow has no
    // AppBar back affordance, so only the system gesture could drop the
    // user out mid-setup. See [_handleBack].
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleBack();
      },
      child: Scaffold(
      backgroundColor: Colors.transparent,
      body: ThemedBackground(
        atmosphere: _currentStep == 0
            ? BackgroundAtmosphere.celestial
            : BackgroundAtmosphere.subtle,
        enableKenBurns: _currentStep == 0,
        scrimOpacity: _currentStep == 0 ? 0.54 : 0.80,
        child: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  Expanded(
                    child: PageView(
                      controller: _pageController,
                      physics: const NeverScrollableScrollPhysics(),
                      children: [
                        _buildStep0Welcome(),
                        _buildStep1Goals(),
                        _buildStep2Paths(),
                        _buildStep3Tools(),
                        _buildStep4Values(),
                        _buildStep5Dynamics(),
                        _buildStep6Avatar(),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 6, 24, 8),
                    child: Row(
                      children: [
                        for (var step = 0; step <= _lastStepIndex; step++) ...[
                          Expanded(
                            child: AnimatedContainer(
                              duration: motionDur,
                              height: 4,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(4),
                                color: step <= _currentStep
                                    ? scheme.primary
                                    : scheme.outlineVariant
                                        .withValues(alpha: 0.45),
                              ),
                            ),
                          ),
                          if (step < _lastStepIndex) const SizedBox(width: 6),
                        ],
                      ],
                    ),
                  ),
                  // Phase 12/13: seven steps behind a non-scrollable PageView
                  // with no indicator anywhere. A sighted user can swipe or
                  // read the copy; a screen-reader user had no way to know
                  // where they were or how much was left, and could not
                  // discover that the flow had more pages at all.
                  // liveRegion so the position is announced on every change.
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        'Step ${_currentStep + 1} of ${_lastStepIndex + 1}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (_currentStep > 0)
                          TextButton(
                            onPressed: _isFinalizing ? null : _previousStep,
                            child: Text('Back', style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 16)),
                          )
                        else
                          const SizedBox(width: 64),
                        // Phase 13: "Initialize Platform" at 16sp is ~280dp
                        // with Back in a 312dp row, and overflowed at 1.5x.
                        // Flexible lets the label shrink its padding rather
                        // than clip. foregroundColor, not a hardcoded text
                        // colour: this sits on a primary fill.
                        Flexible(
                          child: ElevatedButton(
                            onPressed: _isFinalizing ? null : _nextStep,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: scheme.primary,
                              foregroundColor: scheme.onPrimary,
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                            ),
                            child: Text(
                              _currentStep < _lastStepIndex ? 'Next' : 'Initialize Platform',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (_isFinalizing)
                Container(
                  color: scheme.surface.withValues(alpha: 0.92),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 360),
                        child: AppCard(
                          padding: const EdgeInsets.all(AppSpacing.xxl),
                          child: const AppLoadingState(
                            message: 'Constructing Your Path…',
                            subtitle:
                                'Encrypting local vault & awakening your companion',
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildStep0Welcome() {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28.0, vertical: 16.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CelestialCompassEmblem(
              size: 112,
              useRasterCore: true,
            ),
            const SizedBox(height: 24),
            Text(
              'The Path You Build.',
              style: TextStyle(color: scheme.onSurface, fontSize: 32, fontWeight: FontWeight.w900, height: 1.2),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            Text(
              'Recovery is deeply personal. No single program holds the monopoly on healing. This space is yours to build the exact combination of practices, teachings, and supports that keep you well.',
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 16, height: 1.5),
            ),
            const SizedBox(height: 36),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: scheme.surfaceContainer.withValues(alpha: 0.78),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: scheme.tertiary.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Icon(Icons.lock_outline, color: scheme.tertiary),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      'Zero-Knowledge Environment. Your data stays securely encrypted on this device.',
                      style: TextStyle(color: scheme.tertiary, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.pink,
                  side: const BorderSide(color: AppColors.pink, width: 1.2),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
                  backgroundColor: AppColors.pink.withValues(alpha: 0.08),
                ),
                icon: const Icon(Icons.emergency_outlined, size: 20),
                label: const Text(
                  'Need Help Now? (Rule 25 & Treatment)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                onPressed: _showRule25Sheet,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showRule25Sheet() {
    showModalBottomSheet<void>(
      showDragHandle: true,
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: AppColors.pink.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
                    child: Icon(Icons.health_and_safety_outlined, color: AppColors.pink),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Rule 25 & Treatment Access', style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 18, fontWeight: FontWeight.bold)),
                        Text('Minnesota — immediate, confidential', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: Theme.of(context).colorScheme.outlineVariant)),
                child: Text(
                  'Rule 25 is Minnesota’s chemical-use assessment that connects you to the right level of care — no wrong door.',
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13, height: 1.4),
                ),
              ),
              const SizedBox(height: 16),
              _Rule25Tile(
                icon: Icons.search_outlined,
                title: 'FastTrackerMN',
                subtitle: 'State directory for SUD programs • www.fasttrackermn.org',
                onTap: () => ExternalLaunchHelper.openUrl(
                  context,
                  'https://www.fasttrackermn.org/',
                ),
              ),
              const SizedBox(height: 10),
              _Rule25Tile(
                icon: Icons.phone_in_talk_outlined,
                title: 'Hennepin County SUD Assessment',
                subtitle: '612-348-4111 • confidential screening',
                onTap: () =>
                    ExternalLaunchHelper.dialNumber(context, '6123484111'),
              ),
              const SizedBox(height: 10),
              _Rule25Tile(
                icon: Icons.phone_in_talk_outlined,
                title: 'Ramsey County SUD Assessment',
                subtitle: '651-266-4008 • confidential screening',
                onTap: () =>
                    ExternalLaunchHelper.dialNumber(context, '6512664008'),
              ),
              const SizedBox(height: 16),
              Center(
                child: TextButton(
                  onPressed: () => Navigator.pop(sheetContext),
                  child: Text('Close', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStep1Goals() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Focus Areas', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 14, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
          const SizedBox(height: 8),
          Text('What are we overcoming?', style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 28, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Text('Select all that apply. Your counters will be built based on these.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 16)),
          const SizedBox(height: 32),
          Expanded(
            child: SingleChildScrollView(
              child: Wrap(
                spacing: 12.0,
                runSpacing: 16.0,
                children: _goalsPool.map((goal) {
                  final isSelected = _selectedGoals.contains(goal);
                  return FilterChip(
                    label: Text(goal, style: const TextStyle(fontSize: 15)),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    selected: isSelected,
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          _selectedGoals.add(goal);
                        } else {
                          _selectedGoals.remove(goal);
                        }
                      });
                    },
                    selectedColor: Theme.of(context).colorScheme.primary,
                    checkmarkColor: Theme.of(context).colorScheme.onSurface,
                    labelStyle: TextStyle(color: isSelected ? Theme.of(context).colorScheme.onSurface : Theme.of(context).colorScheme.onSurfaceVariant, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal),
                    backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep2Paths() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Communities', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 14, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
          const SizedBox(height: 8),
          Text('Select Your Pathways', style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 28, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Text('Mix and match. We will use these to find meetings and filter literature.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 16)),
          const SizedBox(height: 24),
          Expanded(
            child: ListView.separated(
              physics: const BouncingScrollPhysics(),
              itemCount: _pathwaysPool.keys.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final path = _pathwaysPool.keys.elementAt(index);
                final desc = _pathwaysPool[path]!;
                final isSelected = _selectedPaths.contains(path);
                return InkWell(
                  onTap: () {
                    setState(() {
                      if (isSelected) {
                        _selectedPaths.remove(path);
                      } else {
                        _selectedPaths.add(path);
                      }
                    });
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isSelected ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.15) : Theme.of(context).colorScheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isSelected ? Theme.of(context).colorScheme.primary : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(path, style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 18, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 4),
                              Text(desc, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
                            ],
                          ),
                        ),
                        if (isSelected) Icon(Icons.check_circle, color: Theme.of(context).colorScheme.primary),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep3Tools() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('The Toolbox', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 14, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
          const SizedBox(height: 8),
          Text('Assemble Your Dashboard', style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 28, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Text('Toggle the specific tools you want readily available on your home screen.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 16)),
          const SizedBox(height: 24),
          Expanded(
            child: Builder(builder: (context) {
              // Tailored toolbox: base pool + pathway-driven suggestions.
              final suggested = _suggestedTools;
              final pool = <String>{
                ..._toolsPool.keys,
                ...suggested,
              }.toList();
              return ListView.separated(
                physics: const BouncingScrollPhysics(),
                itemCount: pool.length,
                separatorBuilder: (_, _) =>
                    Divider(color: Theme.of(context).colorScheme.outlineVariant),
                itemBuilder: (context, index) {
                  final tool = pool[index];
                  final desc = _toolsPool[tool] ??
                      'Suggested for your chosen pathways.';
                  final isSelected = _selectedTools.contains(tool) ||
                      (suggested.contains(tool) &&
                          !_dismissedSuggestions.contains(tool));
                  return SwitchListTile(
                    title: Text(tool,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontWeight: FontWeight.w600)),
                    subtitle: Text(
                      suggested.contains(tool)
                          ? '$desc · suggested by your pathways'
                          : desc,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12),
                    ),
                    value: isSelected,
                    activeThumbColor: Theme.of(context).colorScheme.primary,
                    contentPadding: EdgeInsets.zero,
                    onChanged: (bool value) {
                      setState(() {
                        if (value) {
                          _selectedTools.add(tool);
                          _dismissedSuggestions.remove(tool);
                        } else {
                          _selectedTools.remove(tool);
                          if (suggested.contains(tool)) {
                            _dismissedSuggestions.add(tool);
                          }
                        }
                      });
                    },
                  );
                },
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildStep4Values() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Your Compass', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 14, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
          const SizedBox(height: 8),
          Text('What Guides You?', style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 28, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Text(
            'Choose 3 to 10 core values. These shape how your coach speaks and what your path celebrates.',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 16),
          ),
          const SizedBox(height: 16),
          Text(
            '${_selectedCoreValues.length} of 10 selected · minimum 3',
            style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 13),
          ),
          const SizedBox(height: 24),
          Expanded(
            child: SingleChildScrollView(
              child: Wrap(
                spacing: 12.0,
                runSpacing: 16.0,
                children: _coreValuesPool.map((value) {
                  final isSelected = _selectedCoreValues.contains(value);
                  return FilterChip(
                    label: Text(value, style: const TextStyle(fontSize: 15)),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    selected: isSelected,
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          if (_selectedCoreValues.length >= 10) return;
                          _selectedCoreValues.add(value);
                        } else {
                          _selectedCoreValues.remove(value);
                        }
                      });
                    },
                    selectedColor: Theme.of(context).colorScheme.primary,
                    checkmarkColor: Theme.of(context).colorScheme.onSurface,
                    labelStyle: TextStyle(color: isSelected ? Theme.of(context).colorScheme.onSurface : Theme.of(context).colorScheme.onSurfaceVariant, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal),
                    backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep5Dynamics() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Safety & Identity', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 14, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
            const SizedBox(height: 8),
            Text('Personal Dynamics', style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 28, fontWeight: FontWeight.bold)),
            const SizedBox(height: 32),
            Text('Anonymous Alias (Optional)', style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            TextField(
              controller: _usernameController,
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
              decoration: InputDecoration(
                hintText: 'What should your companion call you?',
                hintStyle: TextStyle(color: Theme.of(context).colorScheme.outline),
                filled: true,
                fillColor: Theme.of(context).colorScheme.surfaceContainer,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 24),
            Text('Sponsor / Lifeline Phone (Optional)', style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            TextField(
              controller: _sponsorPhoneController,
              keyboardType: TextInputType.phone,
              // P-RT-6: same dialable-characters filter as Settings.
              inputFormatters: [
                SosNotificationService.phoneInputFormatter,
              ],
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
              decoration: InputDecoration(
                hintText: 'For the immediate SOS dialer.',
                hintStyle: TextStyle(color: Theme.of(context).colorScheme.outline),
                prefixIcon: Icon(Icons.phone, color: Theme.of(context).colorScheme.outline),
                filled: true,
                fillColor: Theme.of(context).colorScheme.surfaceContainer,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 32),
            Text('Base Stress Response', style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('How do you typically react under immense pressure?', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
            const SizedBox(height: 16),
            SliderTheme(
              data: SliderThemeData(
                activeTrackColor: Theme.of(context).colorScheme.primary,
                inactiveTrackColor: Theme.of(context).colorScheme.outlineVariant,
                thumbColor: Theme.of(context).colorScheme.onSurface,
                overlayColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.2),
              ),
              child: Slider(
                value: _stressResponse,
                onChanged: (val) => setState(() => _stressResponse = val),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Phase 13: these end-labels are 232dp of text in a 312dp
                // row and overflow at 1.5x. Flexible + ellipsis on both ends
                // keeps the scale anchors readable without clipping.
                Flexible(
                  child: Text('Isolate / Withdraw', overflow: TextOverflow.ellipsis, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text('Reactive / Impulsive', textAlign: TextAlign.right, overflow: TextOverflow.ellipsis, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                ),
              ],
            ),
            const SizedBox(height: 32),
            Text('Coach Tone', style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('How direct should your coach be when things get hard?', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
            const SizedBox(height: 16),
            SliderTheme(
              data: SliderThemeData(
                activeTrackColor: Theme.of(context).colorScheme.primary,
                inactiveTrackColor: Theme.of(context).colorScheme.outlineVariant,
                thumbColor: Theme.of(context).colorScheme.onSurface,
                overlayColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.2),
              ),
              child: Slider(
                value: _coachTone,
                onChanged: (val) => setState(() => _coachTone = val),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text('Gentle & Soft', overflow: TextOverflow.ellipsis, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text('Direct & Grounded', textAlign: TextAlign.right, overflow: TextOverflow.ellipsis, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                ),
              ],
            ),
            const SizedBox(height: 32),
            Text('Spiritual Openness', style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text('How much spiritual framing feels right for you?', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
            const SizedBox(height: 16),
            SliderTheme(
              data: SliderThemeData(
                activeTrackColor: Theme.of(context).colorScheme.primary,
                inactiveTrackColor: Theme.of(context).colorScheme.outlineVariant,
                thumbColor: Theme.of(context).colorScheme.onSurface,
                overlayColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.2),
              ),
              child: Slider(
                value: _spiritualOpenness,
                onChanged: (val) => setState(() => _spiritualOpenness = val),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text('Secular / Practical', overflow: TextOverflow.ellipsis, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text('Deeply Spiritual', textAlign: TextAlign.right, overflow: TextOverflow.ellipsis, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep6Avatar() {
    final presets = RecoveryPetService.starterPresets.keys.toList();

    Future<void> openDresser() async {
      if (_draftPet == null) return;
      final updated = await Navigator.push<RecoveryPet>(
        context,
        MaterialPageRoute(
          builder: (context) => AvatarDresserScreen(
            initialPet: _draftPet!,
            onboardingMode: true,
            onChanged: (pet) {},
          ),
        ),
      );
      if (updated != null && mounted) {
        setState(() {
          _draftPet = updated;
          _selectedPreset = null; // custom look supersedes the preset
        });
      }
    }
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('The Guide', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 14, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
          const SizedBox(height: 8),
          Text('Your Companion', style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 28, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text('Pick a starter look. You can earn sparks to unlock everything else later.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 14)),
          const SizedBox(height: 24),
          if (_draftPet != null)
            Center(child: AvatarVisualLayer(pet: _draftPet!, size: 140))
          else
            Center(child: SizedBox(height: 140, child: Icon(Icons.auto_awesome, size: 64, color: Theme.of(context).colorScheme.outlineVariant))),
          const SizedBox(height: 12),
          if (_draftPet != null)
            Center(
              child: TextButton.icon(
                onPressed: openDresser,
                icon: Icon(Icons.checkroom_outlined,
                    size: 18, color: Theme.of(context).colorScheme.primary),
                label: Text('Fine-tune every detail',
                    style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 13)),
              ),
            ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView.separated(
              physics: const BouncingScrollPhysics(),
              itemCount: presets.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final id = presets[index];
                // The preset's icon is a real item FROM that preset's own
                // outfit, not a decorative glyph. The three emoji that used to
                // sit here (a boot, a wave, a flame) corresponded to nothing the
                // catalogue contains, so the picker advertised art the player
                // would never own.
                final iconItemId =
                    CosmeticArt.presetIconItem[id] ?? 'body_soft_glow';
                final iconItem = PetCosmeticCatalog.byId(iconItemId);
                final reaction = PetCosmeticCatalog.presetReactions[id] ?? 'A steady presence.';
                final selected = _selectedPreset == id;
                return InkWell(
                  onTap: () async {
                    setState(() => _selectedPreset = id);
                    var pet = await RecoveryPetService.ensureHatched(
                      name: _usernameController.text.isNotEmpty ? _usernameController.text.trim() : null,
                    );
                    pet = await RecoveryPetService.applyStarterPreset(id);
                    if (!mounted) return;
                    setState(() => _draftPet = pet);
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: selected ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.1) : Theme.of(context).colorScheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: selected ? Theme.of(context).colorScheme.primary : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: Row(
                      children: [
                        // SizedBox, not Text: the picker must render identically on a device whose
                        // system font has no glyph for what it used to ask for.
                        SizedBox(
                          height: 36,
                          width: 36,
                          child: CustomPaint(
                            painter: CosmeticIconPainter(
                              itemId: iconItemId,
                              item: iconItem,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                id[0].toUpperCase() + id.substring(1),
                                style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 4),
                              Text(reaction, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                            ],
                          ),
                        ),
                        if (selected) Icon(Icons.check_circle, color: Theme.of(context).colorScheme.primary),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _Rule25Tile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  const _Rule25Tile({required this.icon, required this.title, required this.subtitle, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: Theme.of(context).colorScheme.outlineVariant)),
          child: Row(
            children: [
              Icon(icon, color: AppColors.pink, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w600, fontSize: 14)),
                    Text(subtitle, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                  ],
                ),
              ),
              Icon(Icons.open_in_new, color: Theme.of(context).colorScheme.outline, size: 16),
            ],
          ),
        ),
      ),
    );
  }
}