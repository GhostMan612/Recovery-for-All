// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';

import '../core/motion/app_motion.dart';
import '../core/providers.dart';
import '../core/theme/app_colors.dart';
import '../database/recovery_database.dart';
import '../services/hardware_tier_service.dart';
import '../widgets/celestial_artwork.dart';
import '../widgets/themed_background.dart';
import 'dashboard_screen.dart';
import 'onboarding_screen.dart';

class SplashScreen extends ConsumerStatefulWidget {
  final RecoveryDatabase database;
  final Duration bootDelay;

  const SplashScreen({
    super.key,
    required this.database,
    this.bootDelay = const Duration(milliseconds: 1800),
  });

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnimation;
  Timer? _bootDelayTimer;
  bool _locked = false;

  /// Boot diagnostics: any startup failure surfaces HERE instead of
  /// hanging on splash forever. Paste this string back when reporting.
  String? _bootError;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: AppMotion.platformReduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 900),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _controller.forward();

    // Fire-and-forget is safe now: _routeToNextScreen catches everything
    // internally and reports through _bootError.
    _routeToNextScreen();
  }

  Future<void> _tryUnlock() async {
    try {
      final auth = LocalAuthentication();
      final ok = await auth.authenticate(
        localizedReason: 'Unlock your recovery companion',
        biometricOnly: true,
      );
      if (ok && mounted) {
        setState(() => _locked = false);
        _routeToNextScreen();
      }
    } catch (e) {
      // Device without enrolled biometrics cannot have the flag set, but if
      // it somehow is — allow PIN-less entry rather than a permanent lockout.
      debugPrint('[splash] biometric unavailable: $e');
      if (mounted) {
        setState(() {
          _locked = false;
          _bootError = null;
        });
        _routeToNextScreen();
      }
    }
  }

  Future<void> _routeToNextScreen() async {
    try {
      final delayDone = Completer<void>();
      _bootDelayTimer?.cancel();
      _bootDelayTimer = Timer(widget.bootDelay, () {
        if (!delayDone.isCompleted) delayDone.complete();
      });
      await delayDone.future;
      if (!mounted) return;

      // `hasCompletedOnboardingProvider` rather than a bare
      // `getProfile(...) != null`. The direct read collapsed three different
      // outcomes into one: "no profile yet" (onboard), "still reading" (wait),
      // and "the read threw" (…also treated as "no profile"). So a single
      // transient Drift failure on a returning user's device sent them into
      // onboarding as if they were new — the "fresh-install boot hang" screen
      // below is the same failure wearing a different hat.
      //
      // The provider returns `AsyncValue<bool>` precisely so those three are
      // distinguishable. Only `isData && value == false` routes to onboarding;
      // a load in progress waits, and an error surfaces the boot diagnostics.
      //
      // `autoDispose` matters here: this provider is only alive while the
      // splash is watching it, so the FutureProvider is created, read once, and
      // disposed — rather than pinned for the app's lifetime by a watch that
      // outlives the navigation.
      final onboarding = await ref
          .read(hasCompletedOnboardingProvider.future)
          .timeout(const Duration(seconds: 15));
      if (!mounted) return;

      // The profile object is still needed for the biometric gate. Read it
      // once, after the routing decision is known, so the two never disagree
      // about what the profile is.
      final profile =
          await widget.database.getProfile('active_user_profile');
      if (!mounted) return;

      if (profile?.biometricLockEnabled ?? false) {
        setState(() => _locked = true);
        unawaited(_tryUnlock());
        return;
      }

      if (!onboarding) {
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => OnboardingScreen(
              database: widget.database,
              onOnboardingComplete: () {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                      builder: (context) =>
                          DashboardScreen(database: widget.database, isFirstLaunch: true)),
                );
              },
            ),
          ),
        );
      } else {
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
              builder: (context) => DashboardScreen(database: widget.database)),
        );
      }
    } catch (e, stack) {
      debugPrint('[splash] BOOT FAILURE: $e\n$stack');
      if (!mounted) return;
      setState(() => _bootError =
          'Startup stalled at: ${e.runtimeType}\n$e\n\n'
          'Your data is still on this device — nothing has been deleted. Tap '
          'Retry, or Continue to start the app without onboarding.');
    }
  }

  void _retryBoot() {
    setState(() => _bootError = null);
    _routeToNextScreen();
  }

  /// Escape hatch when boot cannot determine the profile state.
///
/// Re-reads the profile once. This used to route unconditionally to
/// [OnboardingScreen], which is the *worst* available choice for the user in
/// this state: onboarding is reached because the app could not read, and
/// walking a returning user through setup is how their existing profile gets
/// overwritten with a fresh one.
///
/// So: a successful read with no profile means onboard; anything else — a
/// profile, or a read that failed again — means the dashboard, where every
/// query is null-tolerant and the user can see their real data.
Future<void> _continueOffline() async {
  var onboard = false;
  try {
    final profile =
        await widget.database.getProfile('active_user_profile');
    onboard = profile == null;
  } catch (e) {
    debugPrint('[splash] continue-offline profile read failed: $e');
    onboard = false;
  }
  if (!mounted) return;

  Navigator.pushReplacement(
    context,
    MaterialPageRoute(
      builder: (context) {
        if (!onboard) {
          return DashboardScreen(database: widget.database);
        }
        return OnboardingScreen(
          database: widget.database,
          onOnboardingComplete: () {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                  builder: (context) =>
                      DashboardScreen(database: widget.database, isFirstLaunch: true)),
            );
          },
        );
      },
    ),
  );
}

  @override
  void dispose() {
    _bootDelayTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reduce =
        AppMotion.reduceMotionOf(context) || HardwareTierService.isLowEnd;

    if (_locked) {
      return Scaffold(
        backgroundColor: scheme.surface,
        body: ThemedBackground(
          atmosphere: BackgroundAtmosphere.celestial,
          enableKenBurns: !reduce,
          scrimOpacity: 0.65,
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainer.withValues(alpha: 0.90),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CelestialCompassEmblem(
                        size: 84,
                        animate: !reduce,
                        useRasterCore: true,
                      ),
                      const SizedBox(height: 18),
                      Icon(Icons.lock_outline, size: 28, color: scheme.primary),
                      const SizedBox(height: 12),
                      Text(
                        'This space stays yours.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Unlock to continue — nothing is shared until you say so.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: scheme.primary,
                            foregroundColor: scheme.onPrimary,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 14,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(Icons.fingerprint),
                          label: const Text(
                            'Unlock',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          onPressed: _tryUnlock,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: scheme.surface,
      body: ThemedBackground(
        atmosphere: BackgroundAtmosphere.celestial,
        enableKenBurns: !reduce,
        scrimOpacity: scheme.brightness == Brightness.light ? 0.28 : 0.42,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CelestialCompassEmblem(
                      size: 138,
                      animate: !reduce,
                      useRasterCore: true,
                    ),
                    const SizedBox(height: 28),
                    Text(
                      'Recovery for All',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'The path you build.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: scheme.primary,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                    if (_bootError == null) ...[
                      const SizedBox(height: 36),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainer.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: scheme.outlineVariant.withValues(alpha: 0.65),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: scheme.primary,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Flexible(
                              child: Text(
                                'Opening your local sanctuary…',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else ...[
                      const SizedBox(height: 28),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: scheme.error.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(12),
                          border:
                              Border.all(color: AppColors.dangerSoft, width: 1),
                        ),
                        child: SelectableText(
                          '$_bootError',
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _retryBoot,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: scheme.onSurface,
                                side: BorderSide(color: AppColors.dangerSoft),
                              ),
                              child: const Text('Retry'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: _continueOffline,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: scheme.primary,
                                foregroundColor: scheme.onPrimary,
                              ),
                              child: const Text('Continue'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
