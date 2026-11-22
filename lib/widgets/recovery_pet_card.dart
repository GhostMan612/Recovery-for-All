// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// lib/widgets/recovery_pet_card.dart

import 'package:flutter/material.dart';

import '../services/recovery_pet_service.dart';
import 'avatar_visual_layer.dart';
import 'cosmetic_icon_painter.dart';

class RecoveryPetCard extends StatelessWidget {
  final RecoveryPet pet;
  final VoidCallback? onCheckIn;
  final VoidCallback? onWalk;
  final VoidCallback? onOpen;

  const RecoveryPetCard({
    super.key,
    required this.pet,
    this.onCheckIn,
    this.onWalk,
    this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    // Nap-and-welcome tone: absence is never punished, return is celebrated.
    final hoursAway =
        (DateTime.now().millisecondsSinceEpoch - pet.lastFedAt) / 3600000.0;
    final statusLine = pet.isResting
        ? (hoursAway >= 30
            ? 'Napping · glad you are back'
            : 'Resting · I am here when you are')
        : pet.mood.label;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainer.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
            boxShadow: [
              BoxShadow(
                color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AvatarVisualLayer(pet: pet, size: 64, compact: true, showAura: true),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          pet.name,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        // The mood FACE is a painted glyph next to the words. It
                        // was a `Text` containing a system emoji, which is a
                        // font dependency on the one card that must always
                        // render. The label stays in the tree for screen
                        // readers, so nothing is announced less than before.
                        Row(
                          children: [
                            SizedBox(
                              height: 14,
                              width: 14,
                              child: CustomPaint(
                                painter: PetMoodGlyphPainter(
                                  mood: pet.mood,
                                  resting: pet.isResting,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                statusLine,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                                  fontSize: 13,
                                ),
                              ),
                            ),
],
                          ),
                        ],
                      ),
                    ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Semantics(
                      // '\u2726' is announced as a codepoint, not a number.
                      label: '${pet.sparks} Sparks',
                      child: ExcludeSemantics(
                        child: Text(
                          '\u2726 ${pet.sparks}',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.primary,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _StatBar(label: 'Energy', value: pet.energy / 100.0, color: Theme.of(context).colorScheme.tertiary),
              const SizedBox(height: 8),
              _StatBar(label: 'Bond', value: pet.bond / 100.0, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: onCheckIn,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.primary,
                        side: BorderSide(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.5)),
                      ),
                      child: const Text('Check in'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: onWalk,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        foregroundColor: Theme.of(context).colorScheme.onPrimary,
                      ),
                      child: const Text('Walk'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatBar extends StatelessWidget {
  final String label;
  final double value;
  final Color color;

  const _StatBar({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
            Text(
              '${(value * 100).round()}%',
              style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 12),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: value.clamp(0.0, 1.0),
            minHeight: 6,
            backgroundColor: Theme.of(context).colorScheme.outlineVariant,
            color: color,
          ),
        ),
      ],
    );
  }
}
