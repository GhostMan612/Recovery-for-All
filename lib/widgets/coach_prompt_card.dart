// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// lib/widgets/coach_prompt_card.dart
//
// RP-01. Presentational only: typed state in, callback out. No Riverpod, no
// database, no safety decisions. Every colour comes from ColorScheme so the
// card stays legible in both brightnesses. Nested buttons keep their own
// semantics, so this subtree is deliberately NOT wrapped in
// Semantics(excludeSemantics: true) — that would leave the choices unactivatable.

import 'package:flutter/material.dart';

import '../features/coach/domain/coach_prompt_state.dart';
import '../services/recovery_coach_service.dart' show CoachActionType;
import 'app_primitives.dart' show AppCard;

class CoachPromptCard extends StatelessWidget {
  final CoachPromptState state;
  final ValueChanged<CoachActionType> onAction;

  const CoachPromptCard({
    super.key,
    required this.state,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            state.title,
            style: textTheme.titleSmall?.copyWith(color: scheme.onSurface),
          ),
          const SizedBox(height: 6),
          Text(
            state.body,
            style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          if (state.options.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final option in state.options)
                  FilledButton.tonal(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      tapTargetSize: MaterialTapTargetSize.padded,
                    ),
                    onPressed: () => onAction(option.action),
                    child: Text(option.label),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
