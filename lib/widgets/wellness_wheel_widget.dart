// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

class WellnessWheelWidget extends StatefulWidget {
  final Map<String, double> initialScores;
  final ValueChanged<Map<String, double>>? onScoresChanged;

  const WellnessWheelWidget({
    super.key,
    required this.initialScores,
    this.onScoresChanged,
  });

  @override
  State<WellnessWheelWidget> createState() => _WellnessWheelWidgetState();
}

class _WellnessWheelWidgetState extends State<WellnessWheelWidget> {
  /// Scores and the focused spoke, held in ValueNotifiers (P4/x-m5): a drag
  /// writes one value and the painter repaints itself through its `repaint`
  /// listenable, instead of setState rebuilding the whole widget — and
  /// notifying the parent — per drag event.
  late final ValueNotifier<Map<String, double>> _scoresN;
  late final ValueNotifier<int> _focusedSpokeN;

  /// Merged listenable driving the wheel painter's repaints.
  late final Listenable _wheelRepaint;

  /// Which spoke the screen reader is currently adjusting. The wheel is a
  /// radial slider, so without this there is no way to express "increase"
  /// against six independent values.
  int get _focusedSpoke => _focusedSpokeN.value;

  final List<String> _dimensions = [
    'Spiritual',
    'Intellectual',
    'Emotional',
    'Physical',
    'Social',
    'Occupational',
  ];

  @override
  void initState() {
    super.initState();
    final scores = Map<String, double>.from(widget.initialScores);
    for (final dim in _dimensions) {
      scores.putIfAbsent(dim, () => 0.5);
    }
    _scoresN = ValueNotifier<Map<String, double>>(scores);
    _focusedSpokeN = ValueNotifier<int>(0);
    _wheelRepaint = Listenable.merge([_scoresN, _focusedSpokeN]);
  }

  @override
  void dispose() {
    _scoresN.dispose();
    _focusedSpokeN.dispose();
    super.dispose();
  }

  /// Screen-reader equivalent of dragging out from the centre.
  void _adjustFocusedSpoke(double delta) {
    final dim = _dimensions[_focusedSpoke];
    final next = ((_scoresN.value[dim] ?? 0.5) + delta).clamp(0.0, 1.0);
    _scoresN.value = Map<String, double>.from(_scoresN.value)
      ..[dim] = (next * 10).round() / 10.0;
    widget.onScoresChanged?.call(Map<String, double>.from(_scoresN.value));
    // Discrete a11y action (not drag-rate): rebuild so the Semantics
    // label/value follow the new score.
    setState(() {});
  }

  void _focusNextSpoke() {
    _focusedSpokeN.value = (_focusedSpoke + 1) % _dimensions.length;
    setState(() {});
  }

  /// All six spokes, spoken. The painted labels are invisible to a screen
  /// reader because CustomPainter emits no semantics nodes, so the whole
  /// summary has to live here.
  String _semanticsLabel() {
    final parts = <String>[];
    for (var i = 0; i < _dimensions.length; i++) {
      final dim = _dimensions[i];
      final marker = i == _focusedSpoke ? ' (adjusting)' : '';
      parts.add('$dim ${((_scoresN.value[dim] ?? 0.5) * 10).round()} out of 10$marker');
    }
    return 'Wellness check-in wheel. ${parts.join(', ')}.';
  }

  void _handlePanUpdate(DragUpdateDetails details, Size size) {
    _updateScoreFromOffset(details.localPosition, size);
  }

  void _handleTapDown(TapDownDetails details, Size size) {
    _updateScoreFromOffset(details.localPosition, size);
  }

  void _updateScoreFromOffset(Offset localPosition, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final dx = localPosition.dx - center.dx;
    final dy = localPosition.dy - center.dy;

    final distance = math.sqrt(dx * dx + dy * dy);
    final maxRadius = (size.width / 2) - 40.0;
    if (maxRadius <= 0) return;

    double angle = math.atan2(dy, dx);
    double adjustedAngle = angle + math.pi / 2;
    if (adjustedAngle < 0) {
      adjustedAngle += 2 * math.pi;
    }

    final sectionAngle = (2 * math.pi) / 6;
    final index = (((adjustedAngle + (sectionAngle / 2)) % (2 * math.pi)) / sectionAngle).floor() % 6;

    final double rawScore = (distance / maxRadius).clamp(0.0, 1.0);
    final double roundedScore = (rawScore * 10).round() / 10.0;

    final dim = _dimensions[index];
    // Same bucket, same spoke: nothing changed — don't repaint the canvas
    // or notify the parent for a drag event that moved no value.
    if (_scoresN.value[dim] == roundedScore && _focusedSpoke == index) {
      return;
    }
    _scoresN.value = Map<String, double>.from(_scoresN.value)
      ..[dim] = roundedScore;
    // Keep the screen-reader focus on the spoke the user just touched, so
    // increase/decrease operate on what they can see selected.
    _focusedSpokeN.value = index;

    if (widget.onScoresChanged != null) {
      widget.onScoresChanged!(Map<String, double>.from(_scoresN.value));
    }
  }

  @override
  Widget build(BuildContext context) {
    final focusedDim = _dimensions[_focusedSpoke];
    final focusedValue = ((_scoresN.value[focusedDim] ?? 0.5) * 10).round();
    return Semantics(
      container: true,
      label: _semanticsLabel(),
      slider: true,
      value: '$focusedValue out of 10',
      increasedValue: '${(focusedValue + 1).clamp(0, 10)} out of 10',
      decreasedValue: '${(focusedValue - 1).clamp(0, 10)} out of 10',
      onIncrease: () => _adjustFocusedSpoke(0.1),
      onDecrease: () => _adjustFocusedSpoke(-0.1),
      // A radial slider has no single linear axis, so left/right move between
      // spokes. There is no Semantics parameter for that, so the focus change
      // is driven by tap (below) and announced in the label instead.
      onTap: () => _focusNextSpoke(),
      child: ExcludeSemantics(
        child: AspectRatio(
          aspectRatio: 1.0,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = Size(constraints.maxWidth, constraints.maxHeight);
              return GestureDetector(
                onPanUpdate: (details) => _handlePanUpdate(details, size),
                // Drags don't setState, so the Semantics label/value go
                // stale mid-drag; refresh them once per gesture, at the end.
                onPanEnd: (_) => setState(() {}),
                onTapDown: (details) => _handleTapDown(details, size),
                // P4: isolates the canvas so a repaint never touches siblings.
                child: RepaintBoundary(
                  child: CustomPaint(
                    size: size,
                    painter: _WheelPainter(
                      repaint: _wheelRepaint,
                      dimensions: _dimensions,
                      scores: _scoresN,
                      gridColor: Theme.of(context).colorScheme.outlineVariant,
                      primaryColor: Theme.of(context).colorScheme.primary,
                      nodeColor: Theme.of(context).colorScheme.surfaceContainer,
                      labelColor: Theme.of(context).colorScheme.onSurface,
                      accentGlow: AppColors.starMindfulness,
                      focusedSpoke: _focusedSpokeN,
                      // The painter ignored MediaQuery.textScaler, so its 10pt
                      // labels stayed 10pt at every accessibility setting.
                      textScaler: MediaQuery.textScalerOf(context),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _WheelPainter extends CustomPainter {
  final List<String> dimensions;

  /// Scores and focused spoke, read live from these listenables in [paint].
  /// The widget passes a merged listenable as `repaint`, so a drag
  /// repaints the wheel without rebuilding the widget tree (P4/x-m5).
  final ValueListenable<Map<String, double>> scores;
  final ValueListenable<int> focusedSpoke;
  final Color gridColor;
  final Color primaryColor;
  final Color nodeColor;
  final Color labelColor;
  final Color accentGlow;
  final TextScaler textScaler;

  // P4 (x-m6): paints reused across paints instead of allocated per node
  // per paint. Shaders are still created per paint — they depend on the
  // canvas size — but the Paint objects themselves are not.
  final Paint _gridPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.0;
  final Paint _fillPaint = Paint()..style = PaintingStyle.fill;
  final Paint _outlinePaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.5
    ..strokeCap = StrokeCap.round;
  final Paint _outerNodePaint = Paint()..style = PaintingStyle.fill;
  final Paint _innerNodePaint = Paint()..style = PaintingStyle.fill;
  final Paint _glowPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.0;

  /// Label painters cached per dimension; re-laid-out only when the style
  /// key (focus, text scaler, colour) changes, not once per paint.
  final Map<String, _CachedWheelLabel> _labelCache = {};

  _WheelPainter({
    required Listenable repaint,
    required this.dimensions,
    required this.scores,
    required this.gridColor,
    required this.primaryColor,
    required this.nodeColor,
    required this.labelColor,
    required this.accentGlow,
    required this.focusedSpoke,
    required this.textScaler,
  }) : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    final scoresValue = scores.value;
    final focused = focusedSpoke.value;
    final center = Offset(size.width / 2, size.height / 2);
    final maxRadius = (size.width / 2) - 40.0;

    _gridPaint.color = gridColor;

    for (int i = 1; i <= 5; i++) {
      canvas.drawCircle(center, maxRadius * (i / 5), _gridPaint);
    }

    final double angleStep = (2 * math.pi) / 6;

    for (int i = 0; i < 6; i++) {
      final double angle = (i * angleStep) - (math.pi / 2);
      final axisEnd = Offset(
        center.dx + maxRadius * math.cos(angle),
        center.dy + maxRadius * math.sin(angle),
      );
      canvas.drawLine(center, axisEnd, _gridPaint);

      final labelRadius = maxRadius + 18.0;
      final labelOffset = Offset(
        center.dx + labelRadius * math.cos(angle),
        center.dy + labelRadius * math.sin(angle),
      );

      _drawText(canvas, dimensions[i], labelOffset, i == focused);
    }

    final path = Path();
    final List<Offset> points = [];

    for (int i = 0; i < 6; i++) {
      final double angle = (i * angleStep) - (math.pi / 2);
      final double score = scoresValue[dimensions[i]] ?? 0.5;
      final double radius = maxRadius * score;

      final point = Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );
      points.add(point);

      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();

    _fillPaint.shader = RadialGradient(
      colors: [
        primaryColor.withValues(alpha: 0.12),
        accentGlow.withValues(alpha: 0.4),
      ],
    ).createShader(Rect.fromCircle(center: center, radius: maxRadius));

    canvas.drawPath(path, _fillPaint);

    _outlinePaint.shader = LinearGradient(
      colors: [
        primaryColor,
        accentGlow,
      ],
    ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    canvas.drawPath(path, _outlinePaint);

    for (int i = 0; i < 6; i++) {
      final Offset point = points[i];

      _outerNodePaint.color = nodeColor;
      canvas.drawCircle(point, 6.0, _outerNodePaint);

      _innerNodePaint.color = primaryColor;
      canvas.drawCircle(point, 4.0, _innerNodePaint);

      _glowPaint.color = primaryColor.withValues(alpha: 0.5);
      canvas.drawCircle(point, 8.0, _glowPaint);
    }
  }

  void _drawText(Canvas canvas, String text, Offset offset, bool isFocused) {
    final color = isFocused ? primaryColor : labelColor;
    final cached = _labelCache[text];
    final TextPainter textPainter;
    if (cached == null ||
        cached.focused != isFocused ||
        cached.scaler != textScaler ||
        cached.color != color) {
      textPainter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: color,
            // 10pt was below the 12sp body floor, so the labels were unreadable
            // even before scaling. The gutter below is sized off this.
            fontSize: 12,
            fontWeight: isFocused ? FontWeight.w800 : FontWeight.bold,
            letterSpacing: 0.5,
          ),
        ),
        textDirection: TextDirection.ltr,
        // Honour the user's accessibility text size. Without this the painted
        // labels stayed 12pt no matter what the system setting said.
        textScaler: textScaler,
      )..layout();
      _labelCache[text] =
          _CachedWheelLabel(textPainter, isFocused, textScaler, color);
    } else {
      textPainter = cached.painter;
    }

    final textOffset = Offset(
      offset.dx - (textPainter.width / 2),
      offset.dy - (textPainter.height / 2),
    );
    textPainter.paint(canvas, textOffset);
  }

  @override
  bool shouldRepaint(covariant _WheelPainter oldDelegate) {
    // Scores and focused spoke are listenable-driven now: a change notifies
    // the painter directly, so they do not belong in this comparison.
    return oldDelegate.dimensions != dimensions ||
        oldDelegate.gridColor != gridColor ||
        oldDelegate.primaryColor != primaryColor ||
        oldDelegate.nodeColor != nodeColor ||
        oldDelegate.labelColor != labelColor ||
        oldDelegate.accentGlow != accentGlow ||
        oldDelegate.textScaler != textScaler;
  }
}

/// A laid-out wheel label plus the style key it was laid out for.
class _CachedWheelLabel {
  final TextPainter painter;
  final bool focused;
  final TextScaler scaler;
  final Color color;

  const _CachedWheelLabel(this.painter, this.focused, this.scaler, this.color);
}
