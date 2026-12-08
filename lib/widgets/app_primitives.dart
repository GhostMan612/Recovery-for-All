// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// lib/widgets/app_primitives.dart
//
// Phase 4 shared presentation primitives.
//
// Scope rule: a primitive exists here only where the same visual/behavioral
// pattern was already repeated across multiple screens. Every primitive
// consumes semantic theme tokens (ColorScheme + AppSpacing/AppRadii/AppType)
// so it is correct in both light and dark without per-screen overrides.
// Wrappers for widgets Material already styles well are deliberately absent.

import 'package:flutter/material.dart';

import '../core/motion/app_motion.dart';
import '../core/theme/app_colors.dart';
import '../services/hardware_tier_service.dart';
import 'celestial_artwork.dart';
import 'themed_background.dart';

/// Standard raised surface: card padding, radius, hairline border, optional tap.
class AppCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry margin;
  final Color? color;
  final Color? borderColor;
  final double radius;
  final double elevation;

  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding,
    this.margin = EdgeInsets.zero,
    this.color,
    this.borderColor,
    this.radius = AppRadii.lg,
    this.elevation = 0,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shape = BorderRadius.circular(radius);
    final content = Container(
      margin: margin,
      padding: padding ?? const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: color ?? scheme.surfaceContainer,
        borderRadius: shape,
        border: Border.all(
          color: borderColor ?? scheme.outlineVariant,
        ),
      ),
      child: child,
    );
    if (elevation > 0) {
      return Card(
        margin: margin,
        elevation: elevation,
        color: color ?? scheme.surfaceContainer,
        shape: RoundedRectangleBorder(
          borderRadius: shape,
          side: BorderSide(color: borderColor ?? scheme.outlineVariant),
        ),
        child: Padding(
          padding: padding ?? const EdgeInsets.all(AppSpacing.lg),
          child: child,
        ),
      );
    }
    if (onTap == null) return content;
    return Container(
      margin: margin,
      child: Material(
        color: Colors.transparent,
        // InkWell is operable but Flutter does not give it the `button`
        // semantic role, so a screen reader announces a card as a generic
        // clickable rather than a control. Centralising it here fixes every
        // AppCard at once.
        child: Semantics(
          button: true,
          child: InkWell(
            onTap: onTap,
            borderRadius: shape,
            child: content,
          ),
        ),
      ),
    );
  }
}

/// Failure state with an optional retry. Recovery-oriented copy: name what
/// failed, never blame the user, and always offer a way forward when the
/// failure is retryable.
class AppErrorState extends StatelessWidget {
  final String title;
  final String? message;
  final VoidCallback? onRetry;
  final String retryLabel;
  final IconData icon;

  const AppErrorState({
    super.key,
    required this.title,
    this.message,
    this.onRetry,
    this.retryLabel = 'Try again',
    this.icon = Icons.error_outline,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: theme.colorScheme.error),
            const SizedBox(height: AppSpacing.md),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (message case final message?) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (onRetry != null) ...[
              const SizedBox(height: AppSpacing.lg),
              FilledButton.tonalIcon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh, size: 18),
                label: Text(retryLabel),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Network-dependent content that cannot be reached. Deliberately distinct from
/// AppErrorState: locally cached data is still shown around it, so the copy
/// must not imply the user's own data is gone.
class AppOfflineState extends StatelessWidget {
  final String? message;
  final VoidCallback? onRetry;

  const AppOfflineState({super.key, this.message, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_off, size: 18, color: theme.colorScheme.outline),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              message ??
                  'Offline — showing what is saved on this device. Some things need a connection.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              child: const Text('Retry'),
            ),
        ],
      ),
    );
  }
}

/// Screen/section title. Replaces the ad-hoc bold text + SizedBox ladder.
/// Title metrics intentionally match the app's dominant existing convention
/// (18 / w700) so centralizing it does not restyle already-shipped screens.
class AppSectionHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  const AppSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.padding = const EdgeInsets.only(bottom: AppSpacing.md),
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: padding,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontSize: AppType.title,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                if (subtitle case final subtitle?) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Branded calm loader with orbital breathing halo for a screen or section
/// that has no content yet. Preserves a single centered [CircularProgressIndicator]
/// and adapts automatically across palettes, reduced motion, and low-end tiers.
class AppLoadingState extends StatefulWidget {
  final String? message;
  final String? subtitle;
  final bool compact;

  const AppLoadingState({
    super.key,
    this.message,
    this.subtitle,
    this.compact = false,
  });

  @override
  State<AppLoadingState> createState() => _AppLoadingStateState();
}

class _AppLoadingStateState extends State<AppLoadingState>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce =
        AppMotion.reduceMotionOf(context) || HardwareTierService.isLowEnd;
    if (!reduce) {
      if (!_pulse.isAnimating) {
        _pulse.repeat(reverse: true);
      }
    } else {
      _pulse.stop();
      _pulse.value = 0.4;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final haloSize = widget.compact ? 54.0 : 72.0;
    final ringSize = widget.compact ? 26.0 : 32.0;

    return Center(
      child: Padding(
        padding: EdgeInsets.all(
          widget.compact ? AppSpacing.md : AppSpacing.xxl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: haloSize,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  ExcludeSemantics(
                    child: AnimatedBuilder(
                      animation: _pulse,
                      builder: (context, _) => CustomPaint(
                        size: Size.square(haloSize),
                        painter: BreathingHaloPainter(
                          scheme: scheme,
                          phase: _pulse.value,
                        ),
                      ),
                    ),
                  ),
                  SizedBox.square(
                    dimension: ringSize,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: scheme.primary,
                      backgroundColor: scheme.primary.withValues(alpha: 0.14),
                    ),
                  ),
                ],
              ),
            ),
            if (widget.message != null) ...[
              SizedBox(height: widget.compact ? AppSpacing.sm : AppSpacing.md),
              Text(
                widget.message!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (widget.subtitle != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                widget.subtitle!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Calming skeleton block used inside async card placeholders.
class AppShimmerBox extends StatefulWidget {
  final double? width;
  final double height;
  final double radius;

  const AppShimmerBox({
    super.key,
    this.width,
    this.height = 14,
    this.radius = AppRadii.sm,
  });

  @override
  State<AppShimmerBox> createState() => _AppShimmerBoxState();
}

class _AppShimmerBoxState extends State<AppShimmerBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shimmer;

  @override
  void initState() {
    super.initState();
    _shimmer = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce =
        AppMotion.reduceMotionOf(context) || HardwareTierService.isLowEnd;
    if (!reduce) {
      if (!_shimmer.isAnimating) {
        _shimmer.repeat();
      }
    } else {
      _shimmer.stop();
      _shimmer.value = 0.5;
    }
  }

  @override
  void dispose() {
    _shimmer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reduce =
        AppMotion.reduceMotionOf(context) || HardwareTierService.isLowEnd;
    final baseColor =
        Color.lerp(scheme.surfaceContainer, scheme.surfaceContainerHighest, 0.55)!;
    final highlightColor =
        Color.lerp(baseColor, scheme.primary.withValues(alpha: 0.22), 0.45)!;

    if (reduce) {
      return Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: baseColor,
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      );
    }

    return AnimatedBuilder(
      animation: _shimmer,
      builder: (context, _) {
        final slide = (_shimmer.value * 2.0) - 0.5;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            gradient: LinearGradient(
              begin: Alignment(-1.5 + slide * 2, -0.2),
              end: Alignment(-0.3 + slide * 2, 0.2),
              colors: [baseColor, highlightColor, baseColor],
              stops: const [0.0, 0.5, 1.0],
            ),
          ),
        );
      },
    );
  }
}

/// Skeleton placeholder card for async dashboards and directories.
class AppLoadingSkeletonCard extends StatelessWidget {
  final int lines;
  final bool showLeading;

  const AppLoadingSkeletonCard({
    super.key,
    this.lines = 2,
    this.showLeading = true,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showLeading) ...[
            const AppShimmerBox(width: 42, height: 42, radius: AppRadii.md),
            const SizedBox(width: AppSpacing.md),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const AppShimmerBox(height: 15),
                if (lines >= 2) ...[
                  const SizedBox(height: AppSpacing.sm),
                  const FractionallySizedBox(
                    widthFactor: 0.72,
                    child: AppShimmerBox(height: 12),
                  ),
                ],
                if (lines >= 3) ...[
                  const SizedBox(height: AppSpacing.sm),
                  const FractionallySizedBox(
                    widthFactor: 0.48,
                    child: AppShimmerBox(height: 10),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Full-screen atmospheric loading view with compass loader + skeleton cards.
class AppScreenLoader extends StatelessWidget {
  final String message;
  final String? subtitle;
  final int skeletonCount;

  const AppScreenLoader({
    super.key,
    this.message = 'Opening your space…',
    this.subtitle,
    this.skeletonCount = 3,
  });

  @override
  Widget build(BuildContext context) {
    return ThemedBackground(
      atmosphere: BackgroundAtmosphere.subtle,
      enableKenBurns: false,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppLoadingState(message: message, subtitle: subtitle),
                if (skeletonCount > 0) ...[
                  const SizedBox(height: AppSpacing.md),
                  for (var i = 0; i < skeletonCount; i++) ...[
                    AppLoadingSkeletonCard(lines: i == 0 ? 3 : 2),
                    if (i < skeletonCount - 1)
                      const SizedBox(height: AppSpacing.md),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Nothing here yet" state. Never implies the user failed.
class AppEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  const AppEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: 72,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  ExcludeSemantics(
                    child: CustomPaint(
                      size: const Size.square(72),
                      painter: BreathingHaloPainter(
                        scheme: scheme,
                        phase: 0.45,
                      ),
                    ),
                  ),
                  Icon(icon, size: 32, color: scheme.primary),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleSmall?.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (message != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: AppSpacing.lg),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Tappable row: leading icon, title, optional subtitle, trailing affordance.
class AppActionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Color? iconColor;
  final Color? borderColor;
  final Widget? trailing;
  final bool enabled;

  const AppActionTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.iconColor,
    this.borderColor,
    this.trailing,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final active = enabled && onTap != null;
    final fg = active ? scheme.onSurface : scheme.disabled;

    return AppCard(
      onTap: active ? onTap : null,
      borderColor: borderColor,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: (iconColor ?? scheme.primary).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(AppRadii.md),
            ),
            child: Icon(
              icon,
              size: 20,
              color: active ? (iconColor ?? scheme.primary) : scheme.disabled,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: fg,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: active ? scheme.onSurfaceVariant : scheme.disabled,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          if (trailing != null)
            trailing!
          else
            Icon(
              Icons.chevron_right,
              size: 20,
              color: active ? scheme.outline : scheme.disabled,
            ),
        ],
      ),
    );
  }
}
