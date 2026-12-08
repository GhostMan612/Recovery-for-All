// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

class ConstellationNode3D {
  final String id;
  final String title;
  final String category;
  final DateTime timestamp;
  final double x;
  final double y;
  final double z;

  ConstellationNode3D({
    required this.id,
    required this.title,
    required this.category,
    required this.timestamp,
    required this.x,
    required this.y,
    required this.z,
  });

  factory ConstellationNode3D.calculate({
    required String id,
    required String title,
    required String category,
    required DateTime timestamp,
    required int index,
  }) {
    double theta;
    switch (category.toLowerCase()) {
      case 'spiritual':
        theta = pi / 4;
        break;
      case 'community':
        theta = 3 * pi / 4;
        break;
      case 'service':
        theta = 5 * pi / 4;
        break;
      case 'mindfulness':
        theta = 7 * pi / 4;
        break;
      default:
        theta = 0.0;
    }

    final int titleHash = title.hashCode;
    final Random random = Random(titleHash);

    final double thetaJitter = (random.nextDouble() - 0.5) * (pi / 6);
    final double finalTheta = theta + thetaJitter;

    final double phi = (random.nextDouble() - 0.5) * (pi / 3) + (pi / 2);

    final double baseRadius = 0.15 + (index * 0.08);
    final double radiusJitter = (random.nextDouble() - 0.5) * 0.05;
    final double radius = (baseRadius + radiusJitter).clamp(0.1, 0.45);

    final double x = radius * sin(phi) * cos(finalTheta);
    final double y = radius * sin(phi) * sin(finalTheta);
    final double z = radius * cos(phi);

    return ConstellationNode3D(
      id: id,
      title: title,
      category: category,
      timestamp: timestamp,
      x: x,
      y: y,
      z: z,
    );
  }
}

class RecoveryConstellation3DWidget extends StatefulWidget {
  final List<ConstellationNode3D> nodes;

  /// 2D zoom, carried across from [_ConstellationCanvas] so the slider keeps
  /// meaning the same thing in both modes.
  ///
  /// This used to be absent, and that was a bug of its own. The zoom slider
  /// sits OUTSIDE the `_is3DView` conditional, so it is on screen in 3D mode;
  /// it was simply ignored by the 3D painter, which hard-defaulted `zoom` to
  /// 1.0. A slider that renders and does nothing is worse than a hidden one —
  /// the user drags it, nothing moves, and the app looks broken.
  ///
  /// It is deliberately NOT passed through raw. [_zoomFor3D] maps the 1.0-10.0
  /// 2D range onto a much smaller 3D range; at the raw value the projection's
  /// perspective term (300/(300+z+150)) is already near 0.5, so 10.0 would put
  /// every star hundreds of logical pixels off-screen.
  final double zoom;

  /// 2D pan, so a user who has framed part of their sky and then switches to
  /// 3D does not silently lose their framing.
  final Offset pan;

  const RecoveryConstellation3DWidget({
    super.key,
    required this.nodes,
    this.zoom = 1.0,
    this.pan = Offset.zero,
  });

  /// Maps the 2D zoom range onto a 3D range that keeps stars on screen.
  ///
  /// 1.0-10.0 becomes 0.85-2.6. Below 1.0 the sky shrinks toward the centre
  /// hub and the branch lines become unreadable; above ~2.6 the outermost
  /// stars leave the viewport entirely, which is the 2D `clampSkyPan`
  /// problem again in a projection that has no clamp.
  static double _zoomFor3D(double zoom2d) => zoomFor3D(zoom2d);

  @override
  State<RecoveryConstellation3DWidget> createState() => // <-- Warning resolved here
      _RecoveryConstellation3DWidgetState();
}

/// Maps the 2D canvas zoom (1.0-10.0) onto the 3D projection's usable range.
///
/// Top-level and visible-for-testing rather than a private static, because the
/// mapping is the part with arithmetic worth pinning: an off-by-one in the
/// divisor sends every star off-screen, and that is only observable by
/// rendering — the cheapest possible check is to assert the numbers.
///
/// 1.0-10.0 becomes 0.85-2.6, clamped at both ends. Above ~2.6 the outermost
/// stars leave the viewport, which is the `clampSkyPan` problem again in a
/// projection that has no clamp; below 1.0 the branch lines collapse into the
/// centre hub and stop being readable.
double zoomFor3D(double zoom2d) =>
    (0.85 + (zoom2d - 1.0) * (2.6 - 0.85) / 9.0).clamp(0.85, 2.6);

/// Star-label font size in 3D mode, scaled by the ambient text scaler.
///
/// Top-level and visible-for-testing like [zoomFor3D]: the 9.0 base, the
/// depth fade and the zoom scale are the arithmetic worth pinning, and a
/// canvas label does not inherit text scaling from the widget tree — the
/// scaler has to be applied here, explicitly.
double labelFontSize3D({
  required double depthAlpha,
  required double sizeScale,
  required TextScaler textScaler,
}) =>
    textScaler.scale(9.0 * depthAlpha * sizeScale);

class _RecoveryConstellation3DWidgetState
    extends State<RecoveryConstellation3DWidget> {
  /// Drag rotation, held in a ValueNotifier instead of setState (P4/X-M4).
  /// A pan update writes one Offset; the painter repaints itself through
  /// its `repaint` listenable and the widget tree never rebuilds mid-drag.
  /// `dx` is yaw, `dy` is pitch.
  final ValueNotifier<Offset> _rotation = ValueNotifier<Offset>(Offset.zero);

  @override
  void dispose() {
    _rotation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // The 3D surface is drawn by TextPainter/canvas calls, which emit no
    // semantics of their own — without this a screen-reader user gets an
    // unlabelled region where the star list used to be (same class of bug as
    // the Wellness Check-In).
    return Semantics(
      label: '3D constellation view. ${widget.nodes.length} '
          '${widget.nodes.length == 1 ? 'star' : 'stars'}. Drag to rotate.',
      child: GestureDetector(
        onPanUpdate: (details) {
          _rotation.value +=
              Offset(details.delta.dx * 0.01, details.delta.dy * 0.01);
        },
        // `HitTestBehavior.opaque`, not the default `deferToChild`.
        //
        // This widget fills the Stack, so it is the last child in hit-test
        // order for every pixel it covers. With `deferToChild` the gesture
        // arena only claims a tap when one of its DESCENDANTS hits — and this
        // subtree ends in an `ExcludeSemantics` over a plain `Container` plus
        // canvas draws, none of which are hit-testable. Taps would therefore
        // fall straight through the 3D surface onto the 2D star canvas beneath
        // it, so a drag aimed at "leave 3D" would silently pan stars behind a
        // surface the user believes is solid.
        //
        // Opaque states the real intent: while 3D mode is on, this region
        // belongs to 3D mode. Combined with invariant 10 — which requires the
        // overlay to be declared BEFORE the controls — the split is correct.
        // Controls declared after it win the hit test; everything else belongs
        // to the 3D canvas and drags to rotate.
        behavior: HitTestBehavior.opaque,
        child: ExcludeSemantics(
          child: Container(
            width: double.infinity,
            height: double.infinity,
            color: theme.colorScheme.surface,
            // P4: isolates the canvas so a repaint never touches siblings.
            child: RepaintBoundary(
              child: CustomPaint(
                painter: Constellation3DPainter(
                  nodes: widget.nodes,
                  rotation: _rotation,
                  zoom: RecoveryConstellation3DWidget._zoomFor3D(widget.zoom),
                  pan: widget.pan,
                  textScaler: MediaQuery.textScalerOf(context),
                  centerColor: theme.colorScheme.primary,
                  linkColor: AppColors.accentSky,
                  starColor: theme.colorScheme.onSurface,
                  labelColor: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class Constellation3DPainter extends CustomPainter {
  final List<ConstellationNode3D> nodes;

  /// Rotation source. When the widget drives rotation from a
  /// `ValueNotifier` (P4/X-M4) this is the painter's `repaint` listenable
  /// and `yaw`/`pitch` read live from it, so a drag repaints without a
  /// widget rebuild. When null (direct construction, e.g. tests), the
  /// plain [yaw]/[pitch] values below are used instead.
  final ValueListenable<Offset>? rotation;

  // Backing fields for [yaw]/[pitch] when no rotation notifier is given.
  // Assigned in the constructor body (not the initializer list) so the
  // named `yaw`/`pitch` parameters — the public API the tests pin — stay
  // as they are.
  late double _yaw;
  late double _pitch;

  /// Yaw read live from [rotation] when present, else the constructed value.
  double get yaw => rotation?.value.dx ?? _yaw;

  /// Pitch read live from [rotation] when present, else the constructed value.
  double get pitch => rotation?.value.dy ?? _pitch;

  final double zoom;

  /// The ambient text scaler. Star labels are canvas text, so they do not
  /// inherit scaling the way widgets do — without this a 2.0x user reads
  /// 9px labels next to 2.0x UI (T6). Defaults to no scaling so direct
  /// constructions (tests, previews) keep the old size.
  final TextScaler textScaler;

  final Color centerColor;
  final Color linkColor;
  final Color starColor;
  final Color labelColor;

  /// Screen-space offset applied after projection, carrying the 2D pan into 3D.
  ///
  /// Applied in *pixels*, not before the perspective divide, so it shifts the
  /// finished image rather than moving stars in 3D space. Multiplying it by
  /// [zoom] would be wrong: pan is a framing offset, not a position in the
  /// scene, and the user did not drag these stars sideways in 3D — they
  /// dragged the 2D sky.
  final Offset pan;

  // P4 (x-m6): paints and scratch buffers reused across paints instead of
  // allocated per node per paint. `paint` is synchronous on the UI isolate,
  // so sharing these mutable objects is safe.
  late final Paint _centerPaint = Paint()
    ..color = centerColor.withValues(alpha: 0.3)
    ..style = PaintingStyle.fill;
  late final Paint _corePaint = Paint()
    ..color = centerColor
    ..style = PaintingStyle.fill;
  late final Paint _linePaint = Paint()
    ..color = linkColor.withValues(alpha: 0.3)
    ..strokeWidth = 1.5
    ..style = PaintingStyle.stroke;
  final Paint _glowPaint = Paint()..style = PaintingStyle.fill;
  final Paint _starPaint = Paint()..style = PaintingStyle.fill;

  /// Shared blur for the star glow — one const, not one per star per paint.
  static const MaskFilter _glowBlur = MaskFilter.blur(BlurStyle.normal, 6.0);

  /// Projected points and depths, reused across paints.
  final List<Offset> _projectedPoints = [];
  final List<double> _depths = [];

  /// Label painters cached per node index. A label's style depends on depth
  /// (quantised to a 0.05 bucket), the fixed label colour/size scale, and
  /// the text scaler, so a rotation that stays inside a bucket reuses the
  /// laid-out painter instead of allocating + laying out a fresh TextPainter.
  final Map<int, _CachedLabel> _labelCache = {};

  Constellation3DPainter({
    required this.nodes,
    double yaw = 0.0,
    double pitch = 0.0,
    this.rotation,
    this.zoom = 1.0,
    this.pan = Offset.zero,
    this.textScaler = TextScaler.noScaling,
    required this.centerColor,
    required this.linkColor,
    required this.starColor,
    required this.labelColor,
  }) : super(repaint: rotation) {
    _yaw = yaw;
    _pitch = pitch;
    _glowPaint.maskFilter = _glowBlur;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final double cx = size.width / 2;
    final double cy = size.height / 2;
    final double perspective = 300.0;

    // The hub circle is drawn before the `nodes.isEmpty` early return, so it
    // moves with the pan too — otherwise an empty-but-panned sky renders a
    // centre dot that contradicts every other framing cue.
    final hub = Offset(cx + pan.dx, cy + pan.dy);

    canvas.drawCircle(hub, 8.0, _centerPaint);

    canvas.drawCircle(hub, 4.0, _corePaint);

    if (nodes.isEmpty) return;

    final cosY = cos(yaw);
    final sinY = sin(yaw);
    final cosP = cos(pitch);
    final sinP = sin(pitch);

    // Reused scratch buffers (P4/x-m6): no per-paint list allocation.
    _projectedPoints.clear();
    _depths.clear();

    for (var node in nodes) {
      double x1 = node.x * (size.width * 0.5);
      double y1 = node.y * (size.height * 0.5);
      double z1 = node.z * (size.width * 0.5);

      double x2 = x1 * cosY - z1 * sinY;
      double z2 = x1 * sinY + z1 * cosY;

      double y3 = y1 * cosP - z2 * sinP;
      double z3 = y1 * sinP + z2 * cosP;

      double scale = (perspective / (perspective + z3 + 150.0)) * zoom;
      double px = cx + x2 * scale + pan.dx;
      double py = cy + y3 * scale + pan.dy;

      _projectedPoints.add(Offset(px, py));
      _depths.add(z3);
    }

    // The hub the branch lines radiate from must move by the SAME pan as the
    // stars. Leaving it at the geometric centre while the stars are offset
    // detaches every line from its origin — the lines would still point at the
    // right star but start from the wrong place, which reads as a rendering
    // bug rather than as a panned view.
    for (int i = 0; i < _projectedPoints.length; i++) {
      canvas.drawLine(
        hub,
        _projectedPoints[i],
        _linePaint,
      );
      if (i > 0) {
        canvas.drawLine(_projectedPoints[i - 1], _projectedPoints[i], _linePaint);
      }
    }

    // Star and label size follow the zoom, not just the star spacing.
    //
    // Scaling only the positions is the exact flaw the 2D painter already
    // fixed once ("starScale is what makes zoom legible: without it a star
    // stayed 6px at every zoom level and zooming only moved it around"). The
    // same reasoning applies here: if the stars merely spread apart, the view
    // reads as panning rather than as approaching.
    //
    // `min(zoom, 1.8)` on the size factor: position zoom goes to 2.6 but a
    // 4px star at 2.6x is a 10px star with a 26px blur, and at depth the
    // glow swamps the label it is meant to sit behind.
    final double sizeScale = zoom.clamp(0.85, 1.8);

    for (int i = 0; i < _projectedPoints.length; i++) {
      final zVal = _depths[i];
      final double depthAlpha = ((150.0 - zVal) / 300.0).clamp(0.1, 1.0);

      final catColor = _categoryColor(nodes[i].category);
      // Reused paints (P4/x-m6): only the colour changes per star.
      _glowPaint.color = catColor.withValues(alpha: 0.4 * depthAlpha);
      _starPaint.color = starColor.withValues(alpha: depthAlpha);

      canvas.drawCircle(
          _projectedPoints[i], 10.0 * depthAlpha * sizeScale, _glowPaint);
      canvas.drawCircle(
          _projectedPoints[i], 4.0 * depthAlpha * sizeScale, _starPaint);

      // Cached label (P4/x-m6): the style depends only on the quantised
      // depth bucket, so most drag frames reuse the laid-out TextPainter
      // instead of allocating + laying out a fresh one per node per paint.
      final bucket = (depthAlpha * 20).round();
      // TextScaler.linear(f).scale(1.0) is the factor the labels are drawn
      // at; it joins the cache key so a text-size change re-lays the label
      // instead of reusing a painter laid out at the old size.
      final textScaleFactor = textScaler.scale(1.0);
      final cached = _labelCache[i];
      final TextPainter textPainter;
      if (cached == null ||
          cached.bucket != bucket ||
          cached.textScaleFactor != textScaleFactor) {
        textPainter = TextPainter(
          text: TextSpan(
            text: nodes[i].title,
            style: TextStyle(
              color: labelColor.withValues(alpha: depthAlpha),
              fontSize: labelFontSize3D(
                depthAlpha: depthAlpha,
                sizeScale: sizeScale,
                textScaler: textScaler,
              ),
              fontWeight: FontWeight.bold,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        _labelCache[i] = _CachedLabel(textPainter, bucket, textScaleFactor);
      } else {
        textPainter = cached.painter;
      }
      textPainter.paint(
        canvas,
        Offset(_projectedPoints[i].dx + 8.0, _projectedPoints[i].dy - 6.0),
      );
    }
  }

  static Color _categoryColor(String category) {
    switch (category) {
      case 'step_work': return AppColors.starStepWork;
      case 'community': return AppColors.starCommunity;
      case 'service': return AppColors.starService;
      case 'mindfulness': return AppColors.starMindfulness;
      case 'spiritual': return AppColors.starSpiritual;
      default: return AppColors.starMilestone; // milestone = gold
    }
  }

  @override
  bool shouldRepaint(covariant Constellation3DPainter oldDelegate) {
    // `pan` was missing from this list, so panning the 2D sky and then
    // switching to 3D left the painter believing nothing had changed: no
    // repaint, stale positions, and the view appeared to ignore the pan
    // entirely. The same class of bug as an un-repainted AnimationController
    // that this repo has hit before.
    return oldDelegate.yaw != yaw ||
        oldDelegate.pitch != pitch ||
        oldDelegate.nodes != nodes ||
        oldDelegate.zoom != zoom ||
        oldDelegate.pan != pan ||
        oldDelegate.textScaler != textScaler;
  }
}

/// A laid-out star label plus the depth bucket and text-scale factor it was
/// laid out for. Re-layouting happens when the bucket changes (P4/x-m6) or
/// when the text scaler changes (T6) — otherwise a cached painter laid out
/// at 1.0x would keep serving 9px labels to a 2.0x user.
class _CachedLabel {
  final TextPainter painter;
  final int bucket;
  final double textScaleFactor;

  const _CachedLabel(this.painter, this.bucket, this.textScaleFactor);
}