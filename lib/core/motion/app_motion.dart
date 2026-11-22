// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// lib/core/motion/app_motion.dart
//
// Phase 14. Before this file the "reduce motion" decision was made in five
// separate places: a helper in `widgets/themed_background.dart` (used by four
// screens) and three raw `MediaQuery.disableAnimationsOf(context)` reads in
// `avatar_visual_layer.dart`, `companion_guide_overlay.dart` and
// `splash_screen.dart`. Nothing was wrong with any of them individually; the
// problem was that there was no single place to look, so a new animation
// would reasonably have been written without consulting any of them.
//
// This is the one place that answers "should this move?", for ACCESSIBILITY
// reasons only. It is deliberately NOT the same question as "is this device
// too slow to animate?" — that is `HardwareTierService.isLowEnd`, a
// performance decision, and the two are combined at their call sites rather
// than conflated here.

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppMotion {
  const AppMotion._();

  static const String _reduceMotionKey = 'motion_reduce_enabled_v1';

  /// In-app "Reduce motion" preference (Settings -> Appearance), synced to
  /// SharedPreferences and combined with the platform accessibility setting.
  static final ValueNotifier<bool> userReduceMotion = ValueNotifier<bool>(false);

  /// Load persisted motion preference at app boot before first frame.
  static Future<void> initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      userReduceMotion.value = prefs.getBool(_reduceMotionKey) ?? false;
    } catch (_) {
      userReduceMotion.value = false;
    }
  }

  /// Persist and broadcast user reduce-motion preference.
  static Future<void> setUserReduceMotion(bool enabled) async {
    userReduceMotion.value = enabled;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_reduceMotionKey, enabled);
    } catch (_) {}
  }

  /// Test-only reset for [userReduceMotion].
  @visibleForTesting
  static void debugReset() {
    userReduceMotion.value = false;
  }

  /// Named durations. Kept short on purpose: the Phase 14 rule is that motion
  /// communicates state, so these are transitions, not decoration.
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 250);
  static const Duration slow = Duration(milliseconds: 400);

  /// Whether motion should be reduced (platform accessibility OR in-app pref).
  ///
  /// `maybeOf` rather than `of`, because this is called from places that may
  /// legitimately have no MediaQuery ancestor, and "no ancestor" must not
  /// become a crash on a screen that is about to start an animation.
  static bool reduceMotionOf(BuildContext context) {
    final platform = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return platform || userReduceMotion.value;
  }

  /// Returns [base] unchanged, or [Duration.zero] when the user asked for
  /// reduced motion, so call sites can pass their natural duration and get
  /// the right behaviour without branching.
  static Duration duration(BuildContext context, Duration base) {
    return reduceMotionOf(context) ? Duration.zero : base;
  }

  /// Smooth fade-and-rise route that collapses to an instant transition when
  /// reduced motion is active.
  static Route<T> pageRoute<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    RouteSettings? settings,
  }) {
    final reduce = reduceMotionOf(context);
    final forward = reduce ? Duration.zero : normal;
    final reverse = reduce ? Duration.zero : fast;
    return PageRouteBuilder<T>(
      settings: settings,
      transitionDuration: forward,
      reverseTransitionDuration: reverse,
      pageBuilder: (ctx, _, _) => builder(ctx),
      transitionsBuilder: (ctx, animation, _, child) {
        if (reduceMotionOf(ctx) || forward == Duration.zero) {
          return child;
        }
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.025),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  /// The same setting, read without a [BuildContext].
  ///
  /// `initState` has no MediaQuery ancestor, so a screen that starts an
  /// animation during construction (the splash's cold-start motion)
  /// cannot use [reduceMotionOf]. It reads the platform feature directly
  /// rather than inventing a third way of asking.
  static bool get platformReduceMotion {
    final platform = WidgetsBinding
        .instance.platformDispatcher.accessibilityFeatures.disableAnimations;
    return platform || userReduceMotion.value;
  }
}
