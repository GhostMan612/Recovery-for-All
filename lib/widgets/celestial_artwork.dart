// lib/widgets/celestial_artwork.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/motion/app_motion.dart';
import '../services/hardware_tier_service.dart';

/// Theme-adaptive braided compass star & ascending northern path emblem.
///
/// Mirrors the visual geometry of `assets/images/app_icon_circle.png` in pure
/// vector form, so it scales sharply at any density and adapts automatically
/// across Midnight Slate, Deep Forest, OLED Pitch, Light Mode, and Dark Mode.
class CelestialCompassEmblem extends StatefulWidget {
  final double size;
  final bool animate;
  final bool showMedallion;
  final bool useRasterCore;

  const CelestialCompassEmblem({
    super.key,
    this.size = 96,
    this.animate = true,
    this.showMedallion = true,
    this.useRasterCore = false,
  });

  @override
  State<CelestialCompassEmblem> createState() => _CelestialCompassEmblemState();
}

class _CelestialCompassEmblemState extends State<CelestialCompassEmblem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMotion();
  }

  @override
  void didUpdateWidget(covariant CelestialCompassEmblem oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncMotion();
  }

  void _syncMotion() {
    final reduce =
        AppMotion.reduceMotionOf(context) || HardwareTierService.isLowEnd;
    if (widget.animate && !reduce) {
      if (!_controller.isAnimating) {
        _controller.repeat(reverse: true);
      }
    } else {
      _controller.stop();
      _controller.value = 0.35;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final size = widget.size;
    // P21 (x-m1): the 1024x1024 raster core is shown at 0.72x the emblem
    // size — decode at that display size instead of full resolution.
    // Clamped to >= 1: a zero-size emblem would otherwise pass cacheWidth
    // 0, which Image asserts against.
    final rasterDecode =
        (size * 0.72 * MediaQuery.devicePixelRatioOf(context))
            .ceil()
            .clamp(1, 1024);

    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final pulse = _controller.value;
          return SizedBox(
            width: size,
            height: size,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CustomPaint(
                  size: Size.square(size),
                  painter: _CompassHaloPainter(
                    scheme: scheme,
                    phase: pulse,
                    showMedallion: widget.showMedallion,
                  ),
                ),
                if (widget.useRasterCore)
                  ClipOval(
                    child: SizedBox.square(
                      dimension: size * 0.72,
                      child: Image.asset(
                        'assets/images/app_icon_circle.png',
                        fit: BoxFit.cover,
                        cacheWidth: rasterDecode,
                        cacheHeight: rasterDecode,
                        errorBuilder: (_, _, _) => CustomPaint(
                          size: Size.square(size * 0.72),
                          painter: _CompassVectorPainter(
                            scheme: scheme,
                            phase: pulse,
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  CustomPaint(
                    size: Size.square(size * 0.78),
                    painter: _CompassVectorPainter(
                      scheme: scheme,
                      phase: pulse,
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CompassHaloPainter extends CustomPainter {
  final ColorScheme scheme;
  final double phase;
  final bool showMedallion;

  // Not const: the reused Paint fields below are not constant expressions.
  _CompassHaloPainter({
    required this.scheme,
    required this.phase,
    required this.showMedallion,
  });

  // P4 (x-m6): paints reused across paints; only colours/shaders change.
  // The shaders stay per-paint — they depend on the phase and the size.
  final Paint _glowPaint = Paint();
  final Paint _basePaint = Paint();
  final Paint _rimPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.25;
  final Paint _orbitPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.0;
  final Paint _pipPaint = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final isDark = scheme.brightness == Brightness.dark;

    // Soft atmospheric radial aura
    final auraColor = Color.lerp(scheme.primary, scheme.tertiary, phase)!;
    _glowPaint.shader = RadialGradient(
      colors: [
        auraColor.withValues(alpha: isDark ? 0.24 : 0.16),
        scheme.primary.withValues(alpha: isDark ? 0.08 : 0.05),
        scheme.surface.withValues(alpha: 0.0),
      ],
      stops: const [0.25, 0.72, 1.0],
    ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, _glowPaint);

    if (showMedallion) {
      _basePaint.color = isDark
          ? Color.lerp(scheme.surfaceContainer, scheme.surface, 0.2)!
              .withValues(alpha: 0.92)
          : scheme.surfaceContainerLowest.withValues(alpha: 0.92);
      canvas.drawCircle(center, radius * 0.76, _basePaint);

      _rimPaint.shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          scheme.primary.withValues(alpha: 0.55),
          scheme.tertiary.withValues(alpha: 0.35),
          scheme.outlineVariant.withValues(alpha: 0.4),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius * 0.76));
      canvas.drawCircle(center, radius * 0.76, _rimPaint);
    }

    // Orbiting hairline solstice ring + polar pip
    final orbitRadius = radius * (0.86 + 0.025 * math.sin(phase * math.pi));
    _orbitPaint.color = scheme.primary.withValues(alpha: 0.22);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: orbitRadius),
      -math.pi * 0.8,
      math.pi * 1.15,
      false,
      _orbitPaint,
    );
    _orbitPaint.color = scheme.tertiary.withValues(alpha: 0.22);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: orbitRadius),
      math.pi * 0.52,
      math.pi * 0.55,
      false,
      _orbitPaint,
    );

    final angle = -math.pi / 4 + (phase - 0.5) * 0.35;
    final pipOffset = Offset(
      center.dx + orbitRadius * math.cos(angle),
      center.dy + orbitRadius * math.sin(angle),
    );
    _pipPaint.color = scheme.tertiary.withValues(alpha: 0.85);
    canvas.drawCircle(
      pipOffset,
      math.max(2.0, radius * 0.04),
      _pipPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _CompassHaloPainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.scheme != scheme ||
      oldDelegate.showMedallion != showMedallion;
}

class _CompassVectorPainter extends CustomPainter {
  final ColorScheme scheme;
  final double phase;

  // Not const: the reused Paint fields below are not constant expressions.
  _CompassVectorPainter({
    required this.scheme,
    required this.phase,
  });

  // P4 (x-m6): paints reused across paints; the three paths are
  // size-only, so they are cached per size and rebuilt only when the
  // canvas size changes. Shaders stay per-paint (phase/size dependent).
  final Paint _ringPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  final Paint _innerArcPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  final Paint _starStroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round;
  final Paint _arrowGlow = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  final Paint _headPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  Size? _cachedSize;
  Path? _starPath;
  Path? _shaft;
  Path? _headPath;

  void _ensureGeometry(Size size) {
    if (_cachedSize == size) return;
    _cachedSize = size;
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 * 0.88;

    // 4-point cardinal star outline
    final starPath = Path();
    for (var i = 0; i < 4; i++) {
      final a = -math.pi / 2 + i * (math.pi / 2);
      final tip = Offset(c.dx + r * 0.92 * math.cos(a), c.dy + r * 0.92 * math.sin(a));
      final left = Offset(
        c.dx + r * 0.22 * math.cos(a - math.pi / 4),
        c.dy + r * 0.22 * math.sin(a - math.pi / 4),
      );
      final right = Offset(
        c.dx + r * 0.22 * math.cos(a + math.pi / 4),
        c.dy + r * 0.22 * math.sin(a + math.pi / 4),
      );
      if (i == 0) {
        starPath.moveTo(tip.dx, tip.dy);
      } else {
        starPath.lineTo(tip.dx, tip.dy);
      }
      starPath.lineTo(right.dx, right.dy);
      final nextA = -math.pi / 2 + ((i + 1) % 4) * (math.pi / 2);
      final nextTip = Offset(
        c.dx + r * 0.92 * math.cos(nextA),
        c.dy + r * 0.92 * math.sin(nextA),
      );
      starPath.lineTo(nextTip.dx, nextTip.dy);
      starPath.lineTo(left.dx, left.dy);
    }
    starPath.close();
    _starPath = starPath;

    // Ascending NE path arrow echoing the braided upward hope vector
    final arrowStart = Offset(c.dx - r * 0.42, c.dy + r * 0.42);
    final arrowEnd = Offset(c.dx + r * 0.56, c.dy - r * 0.56);
    final arrowControl = Offset(c.dx + r * 0.04, c.dy + r * 0.14);
    _shaft = Path()
      ..moveTo(arrowStart.dx, arrowStart.dy)
      ..quadraticBezierTo(
        arrowControl.dx,
        arrowControl.dy,
        arrowEnd.dx,
        arrowEnd.dy,
      );

    // Crisp chevron arrowhead pointing NE
    const headAngle = -math.pi / 4;
    final wing = r * 0.25;
    _headPath = Path()
      ..moveTo(
        arrowEnd.dx - wing * math.cos(headAngle - 0.55),
        arrowEnd.dy - wing * math.sin(headAngle - 0.55),
      )
      ..lineTo(arrowEnd.dx, arrowEnd.dy)
      ..lineTo(
        arrowEnd.dx - wing * math.cos(headAngle + 0.55),
        arrowEnd.dy - wing * math.sin(headAngle + 0.55),
      );
  }

  @override
  void paint(Canvas canvas, Size size) {
    _ensureGeometry(size);
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 * 0.88;
    final strokeW = math.max(1.5, size.width * 0.036);

    final primary = scheme.primary;
    final tertiary = scheme.tertiary;
    final dawnGold = Color.lerp(tertiary, scheme.error, 0.38)!;

    // Outer broken compass ring
    _ringPaint
      ..strokeWidth = strokeW
      ..shader = SweepGradient(
        colors: [tertiary, primary, dawnGold, tertiary],
      ).createShader(Rect.fromCircle(center: c, radius: r));
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -math.pi * 0.42,
      math.pi * 1.56,
      false,
      _ringPaint,
    );
    _innerArcPaint
      ..strokeWidth = strokeW * 0.72
      ..color = dawnGold.withValues(alpha: 0.65);
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r * 0.78),
      math.pi * 0.08,
      math.pi * 1.38,
      false,
      _innerArcPaint,
    );

    _starStroke
      ..strokeWidth = strokeW * 0.92
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [tertiary, primary],
      ).createShader(Rect.fromCircle(center: c, radius: r));
    canvas.drawPath(_starPath!, _starStroke);

    _arrowGlow
      ..strokeWidth = strokeW * 1.15
      ..color = Color.lerp(dawnGold, primary, 0.2 + phase * 0.2)!;
    canvas.drawPath(_shaft!, _arrowGlow);

    _headPaint
      ..strokeWidth = strokeW * 1.15
      ..color = _arrowGlow.color;
    canvas.drawPath(_headPath!, _headPaint);
  }

  @override
  bool shouldRepaint(covariant _CompassVectorPainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.scheme != scheme;
}

/// Subtle procedural starlight, zenith aurora arc, and quiet contour horizon
/// painted cleanly with [ColorScheme] tokens so it adapts across every palette
/// and never uses hardcoded hex colors.
class HorizonAuroraPainter extends CustomPainter {
  final ColorScheme scheme;
  final double phase;
  final double intensity;
  final bool drawConstellationLines;

  // Not const: the reused Paint fields below are not constant expressions.
  HorizonAuroraPainter({
    required this.scheme,
    this.phase = 0.0,
    this.intensity = 1.0,
    this.drawConstellationLines = false,
  });

  /// Deterministic starfield, precomputed once (P4/x-m6): positions and
  /// radii are size fractions, so no `Random(42)` + 100 `nextDouble()` calls
  /// happen per paint on the 28 s Ken Burns loop. The draw order (x, y,
  /// radius per star) matches the old per-paint sequence, so the field is
  /// pixel-identical for both star counts (22 / 34 share a prefix).
  static final List<_AuroraStar> _stars = _buildStars();

  static List<_AuroraStar> _buildStars() {
    final rnd = math.Random(42);
    final stars = <_AuroraStar>[];
    for (var i = 0; i < 34; i++) {
      stars.add(_AuroraStar(
        rnd.nextDouble(),
        rnd.nextDouble() * 0.58,
        0.7 + rnd.nextDouble() * 1.3,
        i * 0.9,
        i % 3 == 0 ? 0 : (i % 5 == 0 ? 1 : 2),
      ));
    }
    return stars;
  }

  // P4 (x-m6): paints, shader and ridge path reused across paints instead
  // of allocated per paint. The scheme/intensity are fixed per painter
  // instance, so the shader and ridge path are keyed on size alone.
  final Paint _auroraPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 26);
  final Paint _starPaint = Paint();
  final Paint _linePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.85;
  final Paint _ridgePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.0;
  Shader? _auroraShader;
  Size? _auroraShaderSize;
  Path? _ridgePath;
  Size? _ridgeSize;

  @override
  void paint(Canvas canvas, Size size) {
    final isDark = scheme.brightness == Brightness.dark;
    final baseAlpha = (isDark ? 0.14 : 0.08) * intensity;

    // Gentle aurora ribbon arc at top fifth. The path is phase-dependent
    // (the control point drifts with the phase), so it is rebuilt per paint
    // — one small path, not the per-paint Random + shader it used to be.
    final auroraPath = Path()
      ..moveTo(-size.width * 0.1, size.height * 0.18)
      ..quadraticBezierTo(
        size.width * (0.35 + 0.04 * math.sin(phase * 2 * math.pi)),
        size.height * 0.07,
        size.width * 1.1,
        size.height * 0.21,
      );
    if (_auroraShader == null || _auroraShaderSize != size) {
      _auroraShader = LinearGradient(
        colors: [
          scheme.tertiary.withValues(alpha: baseAlpha * 0.55),
          scheme.primary.withValues(alpha: baseAlpha),
          scheme.tertiary.withValues(alpha: baseAlpha * 0.4),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height * 0.3));
      _auroraShaderSize = size;
    }
    _auroraPaint
      ..strokeWidth = size.height * 0.11
      ..shader = _auroraShader;
    canvas.drawPath(auroraPath, _auroraPaint);

    // Deterministic delicate zenith starfield
    final starCount = drawConstellationLines ? 34 : 22;
    final anchorNodes = <Offset>[];
    for (var i = 0; i < starCount; i++) {
      final star = _stars[i];
      final sx = star.xFrac * size.width;
      final sy = star.yFrac * size.height;
      final twinkle = 0.55 +
          0.45 * math.sin(phase * 2 * math.pi + star.phase);
      final tint = star.tint == 0
          ? scheme.tertiary
          : (star.tint == 1 ? scheme.onSurface : scheme.primary);
      _starPaint.color = tint.withValues(
        alpha: (isDark ? 0.42 : 0.24) * twinkle * intensity,
      );
      canvas.drawCircle(Offset(sx, sy), star.radius, _starPaint);
      if (drawConstellationLines && i < 6 && sy < size.height * 0.42) {
        anchorNodes.add(Offset(sx, sy));
      }
    }

    if (drawConstellationLines && anchorNodes.length >= 2) {
      anchorNodes.sort((a, b) => a.dx.compareTo(b.dx));
      _linePaint.color = scheme.primary.withValues(
        alpha: (isDark ? 0.16 : 0.10) * intensity,
      );
      for (var i = 0; i < anchorNodes.length - 1; i++) {
        canvas.drawLine(anchorNodes[i], anchorNodes[i + 1], _linePaint);
      }
    }

    // Quiet distant mountain ridge contour line at bottom edge. Size-only,
    // so the path is cached per size.
    if (_ridgePath == null || _ridgeSize != size) {
      _ridgePath = Path()
        ..moveTo(0, size.height * 0.90)
        ..quadraticBezierTo(
          size.width * 0.28,
          size.height * 0.84,
          size.width * 0.54,
          size.height * 0.88,
        )
        ..quadraticBezierTo(
          size.width * 0.80,
          size.height * 0.92,
          size.width,
          size.height * 0.85,
        );
      _ridgeSize = size;
    }
    _ridgePaint.color = scheme.primary.withValues(
      alpha: (isDark ? 0.12 : 0.08) * intensity,
    );
    canvas.drawPath(_ridgePath!, _ridgePaint);
  }

  @override
  bool shouldRepaint(covariant HorizonAuroraPainter oldDelegate) =>
      oldDelegate.phase != phase ||
      oldDelegate.scheme != scheme ||
      oldDelegate.intensity != intensity ||
      oldDelegate.drawConstellationLines != drawConstellationLines;
}

/// One precomputed aurora star: size-fraction position, radius, twinkle
/// phase, and tint bucket (0 = tertiary, 1 = onSurface, 2 = primary).
class _AuroraStar {
  final double xFrac;
  final double yFrac;
  final double radius;
  final double phase;
  final int tint;

  const _AuroraStar(this.xFrac, this.yFrac, this.radius, this.phase, this.tint);
}

/// Custom orbital breathing halo painter used inside loading and empty states.
class BreathingHaloPainter extends CustomPainter {
  final ColorScheme scheme;
  final double phase;

  // Not const: the reused Paint fields below are not constant expressions.
  BreathingHaloPainter({
    required this.scheme,
    required this.phase,
  });

  // P4 (x-m6): paints reused across paints; only colours change.
  final Paint _outerPaint = Paint()..style = PaintingStyle.fill;
  final Paint _ringPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.0;
  final Paint _tickPaint = Paint()
    ..strokeWidth = 1.4
    ..strokeCap = StrokeCap.round;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = size.width / 2;

    final outerR = maxR * (0.82 + 0.12 * math.sin(phase * math.pi));
    _outerPaint.color = scheme.primary.withValues(alpha: 0.08 + 0.05 * phase);
    canvas.drawCircle(center, outerR, _outerPaint);

    _ringPaint.color = scheme.tertiary.withValues(alpha: 0.22);
    canvas.drawCircle(center, maxR * 0.72, _ringPaint);

    // Subtle 4 cardinal compass ticks around the ring
    _tickPaint.color = scheme.primary.withValues(alpha: 0.45);
    for (var i = 0; i < 4; i++) {
      final a = i * (math.pi / 2);
      final p1 = Offset(
        center.dx + (maxR * 0.72) * math.cos(a),
        center.dy + (maxR * 0.72) * math.sin(a),
      );
      final p2 = Offset(
        center.dx + (maxR * 0.86) * math.cos(a),
        center.dy + (maxR * 0.86) * math.sin(a),
      );
      canvas.drawLine(p1, p2, _tickPaint);
    }
  }

  @override
  bool shouldRepaint(covariant BreathingHaloPainter oldDelegate) =>
      oldDelegate.phase != phase || oldDelegate.scheme != scheme;
}
