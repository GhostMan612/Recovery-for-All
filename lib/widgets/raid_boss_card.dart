// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../core/motion/app_motion.dart';
import '../core/theme/app_colors.dart';

import '../database/recovery_database.dart';
import '../services/raid_service.dart';

class RaidBossCard extends StatefulWidget {
  final ActiveRaid raid;
  final Future<void> Function()? onStrike;
  const RaidBossCard({super.key, required this.raid, this.onStrike});

  @override
  State<RaidBossCard> createState() => _RaidBossCardState();
}

class _RaidBossCardState extends State<RaidBossCard>
    with SingleTickerProviderStateMixin {
  /// Hit-feedback controller: a brief flash + shake when the boss loses HP.
  /// Started from [didUpdateWidget] so a strike that lands through the
  /// dashboard (new [ActiveRaid] with lower HP) animates, and a rebuild
  /// with the same HP does not. Never started under reduce-motion — the HP
  /// bar still updates, the card just does not move. (U10)
  late final AnimationController _hitController;
  int _lastHp = 0;

  @override
  void initState() {
    super.initState();
    _lastHp = widget.raid.currentHp;
    _hitController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
  }

  @override
  void didUpdateWidget(covariant RaidBossCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final now = widget.raid.currentHp;
    // Damage only: a fresh raid at full HP (or a heal, if one ever lands)
    // must not shake the card.
    if (now < _lastHp && !AppMotion.reduceMotionOf(context)) {
      _hitController.forward(from: 0);
    }
    _lastHp = now;
  }

  @override
  void dispose() {
    _hitController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final raid = widget.raid;
    final progress = raid.maxHp == 0 ? 0.0 : (raid.currentHp / raid.maxHp).clamp(0.0, 1.0);
    final isDefeated = raid.currentHp <= 0;
    final remainingMs = raid.endTime - DateTime.now().millisecondsSinceEpoch;
    final hoursLeft = (remainingMs / 3600000).ceil().clamp(0, 999);
    return AnimatedBuilder(
      animation: _hitController,
      builder: (context, child) {
        final t = _hitController.value;
        // Damped 2-cycle shake, ~4dp peak, gone by the end of the flash.
        final shake = t == 0
            ? 0.0
            : math.sin(t * math.pi * 4) * (1 - t) * 4;
        return Transform.translate(
          offset: Offset(shake, 0),
          child: Stack(
            children: [
              child!,
              // Flash overlay only while the hit is playing; at rest the
              // tree is exactly the old card, so a reduce-motion user sees
              // byte-identical layout to before this change.
              if (t > 0 && t < 1)
                Positioned.fill(
                  // Keyed so tests can find the flash itself: the tree
                  // also holds framework `IgnorePointer`s
                  // (`ignoring: false`) at rest, so `find.byType` counts
                  // widgets the card never added.
                  child: IgnorePointer(
                    key: const ValueKey('raidBossHitFlash'),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .error
                            .withValues(alpha: (1 - t) * 0.18),
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isDefeated ? AppColors.raidVictory : Theme.of(context).colorScheme.error.withValues(alpha: 0.5)),
          gradient: LinearGradient(
            colors: isDefeated
                ? [AppColors.raidVictoryDeep.withValues(alpha: 0.35), Theme.of(context).colorScheme.surfaceContainer]
                : [AppColors.raidActiveDeep.withValues(alpha: 0.35), Theme.of(context).colorScheme.surfaceContainer],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Theme.of(context).colorScheme.error.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(12)),
                  child: Icon(isDefeated ? Icons.emoji_events_outlined : Icons.crisis_alert_outlined, color: isDefeated ? AppColors.raidVictory : Theme.of(context).colorScheme.error),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(raid.bossName, style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 16, fontWeight: FontWeight.bold)),
                      Text(isDefeated ? 'Defeated • +${RaidService.victoryXp} XP awarded' : 'Ends in ~$hoursLeft h • Community Raid', style: TextStyle(color: isDefeated ? AppColors.raidVictorySoft : Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 11)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(20)),
                  child: Text('${raid.currentHp}/${raid.maxHp} HP', style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 12, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 10,
                backgroundColor: Theme.of(context).colorScheme.surface,
                valueColor: AlwaysStoppedAnimation<Color>(isDefeated ? AppColors.raidVictory : Theme.of(context).colorScheme.error),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.person_outline, size: 14, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 6),
                // Expanded + ellipsis (P17 golden): the bare Text overflowed
                // the card by 76px at 390px wide under the Ahem test font,
                // and overflows on device too at 2.0x text scale or with a
                // large contribution number. The % HP label stays pinned
                // right; the contribution truncates instead of overflowing.
                Expanded(
                  child: Text(
                    'Your contribution: ${raid.userContribution} DMG',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
                Text('${(progress * 100).round()}% HP', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12, fontWeight: FontWeight.w600)),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: isDefeated ? Theme.of(context).colorScheme.outlineVariant : Theme.of(context).colorScheme.error,
                  // Paired role, not Colors.white: `error` is a light tone in
                  // dark theme and a dark tone in light theme.
                  foregroundColor: isDefeated
                      ? Theme.of(context).colorScheme.onSurfaceVariant
                      : Theme.of(context).colorScheme.onError,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                icon: Icon(isDefeated ? Icons.check_circle_outline : Icons.flash_on_outlined, size: 18),
                label: Text(isDefeated ? 'Victory!' : 'Strike Boss (+${RaidService.strikeDamage} DMG)', style: const TextStyle(fontWeight: FontWeight.bold)),
                onPressed: isDefeated ? null : () async { if (widget.onStrike != null) await widget.onStrike!(); },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
