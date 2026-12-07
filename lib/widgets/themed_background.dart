// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// lib/widgets/themed_background.dart

import 'package:flutter/material.dart';

import '../core/motion/app_motion.dart';
import '../services/hardware_tier_service.dart';
import 'celestial_artwork.dart';

/// Atmospheric intensity presets for [ThemedBackground].
enum BackgroundAtmosphere {
  /// Default screen atmosphere: backdrop artwork + subtle zenith aurora.
  standard,

  /// Hero/onboarding/constellation atmosphere: constellation lines + starlight.
  celestial,

  /// Quiet content-dense atmosphere: softened art + deeper readability scrim.
  subtle,

  /// Ultra-calm solid/gradient backdrop with zero decorative stars or motion
  /// (reserved for SOS, Grounding, and high-stress crisis screens).
  serene,
}

/// Reduce-motion predicate, kept for the existing call sites (constellation,
/// pet trials, grounding, and this file's own Ken Burns gates).
///
/// Phase 14 moved the actual decision to `core/motion/app_motion.dart` so that
/// there is one place to look; the three files that were reading
/// `MediaQuery.disableAnimationsOf` directly now go through the same source.
bool appReduceMotion(BuildContext context) => AppMotion.reduceMotionOf(context);

class ThemedBackground extends StatefulWidget {
  final Widget child;
  final String? assetPath;
  final double scrimOpacity;
  final bool enableKenBurns;
  final bool safeArea;
  final BackgroundAtmosphere atmosphere;

  const ThemedBackground({
    super.key,
    required this.child,
    this.assetPath,
    this.scrimOpacity = 0.72,
    this.enableKenBurns = true,
    this.safeArea = true,
    this.atmosphere = BackgroundAtmosphere.standard,
  });

  @override
  State<ThemedBackground> createState() => _ThemedBackgroundState();
}

class _ThemedBackgroundState extends State<ThemedBackground>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 28),
    );
    AppMotion.userReduceMotion.addListener(_handleMotionSettingChanged);
  }

  void _handleMotionSettingChanged() {
    if (!mounted) return;
    _syncController();
    setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncController();
  }

  @override
  void didUpdateWidget(covariant ThemedBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enableKenBurns != widget.enableKenBurns ||
        oldWidget.atmosphere != widget.atmosphere) {
      _syncController();
    }
  }

  void _syncController() {
    final reduce = appReduceMotion(context) || HardwareTierService.isLowEnd;
    final wantsMotion = widget.enableKenBurns &&
        widget.atmosphere != BackgroundAtmosphere.serene;
    final ctrl = _controller;
    if (ctrl == null) return;
    if (wantsMotion && !reduce) {
      if (!ctrl.isAnimating) {
        ctrl.repeat(reverse: true);
      }
    } else {
      ctrl.stop();
      ctrl.value = 0;
    }
  }

  @override
  void dispose() {
    AppMotion.userReduceMotion.removeListener(_handleMotionSettingChanged);
    _controller?.dispose();
    super.dispose();
  }

  String _resolveAsset(ColorScheme scheme) {
    final custom = widget.assetPath;
    if (custom != null &&
        custom.isNotEmpty &&
        custom != 'assets/images/screen_background.png') {
      return custom;
    }
    if (scheme.brightness == Brightness.light) {
      return 'assets/images/bg_celestial_dawn.jpg';
    }
    return 'assets/images/bg_celestial_night.jpg';
  }

  @override
  Widget build(BuildContext context) {
    final reduce = appReduceMotion(context) || HardwareTierService.isLowEnd;
    final animate = widget.enableKenBurns &&
        widget.atmosphere != BackgroundAtmosphere.serene &&
        !reduce &&
        _controller != null;

    final scheme = Theme.of(context).colorScheme;
    final isDark = scheme.brightness == Brightness.dark;
    final isOled = isDark && scheme.surface.computeLuminance() < 0.002;
    final resolvedAsset = _resolveAsset(scheme);

    // P21 (x-m1): decode the full-screen background at the display size
    // (plus the ~1.08x Ken Burns zoom headroom) instead of its 768x1376
    // native resolution on every screen. Clamped to >= 1: a MediaQueryData
    // built by hand (e.g. a test that sets only textScaler) reports
    // Size.zero, and Image asserts cacheWidth > 0.
    final displaySize = MediaQuery.sizeOf(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final decodeWidth =
        (displaySize.width * dpr * 1.08).ceil().clamp(1, 4096);
    final decodeHeight =
        (displaySize.height * dpr * 1.08).ceil().clamp(1, 4096);

    final baseGradient = Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.surface,
            Color.lerp(scheme.surface, scheme.surfaceContainer, 0.72)!,
            scheme.surface,
          ],
        ),
      ),
    );

    Widget artwork = baseGradient;
    if (widget.atmosphere != BackgroundAtmosphere.serene) {
      final artOpacity = switch ((isDark, isOled, widget.atmosphere)) {
        (true, true, _) => 0.34,
        (true, false, BackgroundAtmosphere.celestial) => 0.88,
        (true, false, BackgroundAtmosphere.subtle) => 0.48,
        (true, false, _) => 0.68,
        (false, _, BackgroundAtmosphere.celestial) => 0.85,
        (false, _, BackgroundAtmosphere.subtle) => 0.50,
        (false, _, _) => 0.68,
      };
      final auroraIntensity = switch (widget.atmosphere) {
        BackgroundAtmosphere.celestial => 1.0,
        BackgroundAtmosphere.subtle => 0.45,
        _ => 0.72,
      };

      artwork = Stack(
        fit: StackFit.expand,
        children: [
          baseGradient,
          // P3 (X-M3): paint-level alpha, not an Opacity widget. `Image.opacity`
          // folds the alpha into the drawImage paint (`paintImage` sets
          // `paint.color` from it), so the full-screen Ken Burns frame no
          // longer pays a saveLayer per frame. Visually identical to the
          // Opacity it replaces: the tint below is composited first, then
          // the whole image is modulated by artOpacity.
          // Rebase (hygiene #123, kept): bounded decode via cacheWidth/
          // cacheHeight so the full-res asset is never decoded at native size.
          Transform.scale(
            scale: 1.03,
            child: Image.asset(
              resolvedAsset,
              fit: BoxFit.cover,
              cacheWidth: decodeWidth,
              cacheHeight: decodeHeight,
              opacity: AlwaysStoppedAnimation(artOpacity),
              color: !isOled && scheme.primary.g > scheme.primary.b
                  ? scheme.tertiary.withValues(alpha: 0.14)
                  : null,
              colorBlendMode: !isOled && scheme.primary.g > scheme.primary.b
                  ? BlendMode.softLight
                  : null,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
          if (animate)
            AnimatedBuilder(
              animation: _controller!,
              builder: (context, _) => CustomPaint(
                painter: HorizonAuroraPainter(
                  scheme: scheme,
                  phase: _controller!.value,
                  intensity: auroraIntensity,
                  drawConstellationLines:
                      widget.atmosphere == BackgroundAtmosphere.celestial,
                ),
              ),
            )
          else
            CustomPaint(
              painter: HorizonAuroraPainter(
                scheme: scheme,
                phase: 0.25,
                intensity: auroraIntensity,
                drawConstellationLines:
                    widget.atmosphere == BackgroundAtmosphere.celestial,
              ),
            ),
        ],
      );

      if (animate) {
        artwork = AnimatedBuilder(
          animation: _controller!,
          builder: (context, child) {
            final t = _controller!.value;
            final scale = 1.0 + (0.045 * t);
            final dx = -0.015 + (0.03 * t);
            final dy = -0.01 + (0.02 * t);
            return Transform.scale(
              scale: scale,
              alignment: Alignment(dx, dy),
              child: child,
            );
          },
          child: artwork,
        );
      }
    }

    final effectiveScrim = switch (widget.atmosphere) {
      BackgroundAtmosphere.serene => 1.0,
      BackgroundAtmosphere.subtle =>
        (widget.scrimOpacity + 0.10).clamp(0.0, 0.94),
      BackgroundAtmosphere.celestial =>
        (widget.scrimOpacity - 0.18).clamp(0.18, 0.88),
      BackgroundAtmosphere.standard => widget.scrimOpacity.clamp(0.0, 0.94),
    };

    final content =
        widget.safeArea ? SafeArea(child: widget.child) : widget.child;

    return Stack(
      fit: StackFit.expand,
      children: [
        artwork,
        if (widget.atmosphere != BackgroundAtmosphere.serene)
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  scheme.surface.withValues(alpha: effectiveScrim * 0.78),
                  scheme.surface.withValues(alpha: effectiveScrim),
                  scheme.surface.withValues(alpha: effectiveScrim * 0.92),
                ],
                stops: const [0.0, 0.5, 1.0],
              ),
            ),
          ),
        content,
      ],
    );
  }
}
