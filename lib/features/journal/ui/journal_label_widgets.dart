// lib/features/journal/ui/journal_label_widgets.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter/material.dart';

import 'package:recovery_for_all/features/journal/application/journal_label_service.dart';

/// Human-readable name for a [JournalLabel] ("trauma" -> "Trauma").
extension JournalLabelDisplay on JournalLabel {
  String get displayName => name[0].toUpperCase() + name.substring(1);
}

/// Chip-based multi-select over the [JournalLabel] catalog, for the journal
/// editor (new entries and the edit sheet). Stateless: the caller owns the
/// selected set and persists it via [JournalLabelService.setLabels].
class JournalLabelPicker extends StatelessWidget {
  final Set<JournalLabel> selected;
  final ValueChanged<Set<JournalLabel>> onChanged;

  const JournalLabelPicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final label in JournalLabel.values)
          FilterChip(
            label: Text(
              label.displayName,
              style: TextStyle(
                color: selected.contains(label)
                    ? scheme.onPrimary
                    : scheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
            selected: selected.contains(label),
            onSelected: (value) {
              final next = Set<JournalLabel>.of(selected);
              if (value) {
                next.add(label);
              } else {
                next.remove(label);
              }
              onChanged(next);
            },
            backgroundColor: scheme.surfaceContainer,
            selectedColor: scheme.primary,
          ),
      ],
    );
  }
}

/// Read-only label chips rendered on a journal entry in the list. Each chip
/// carries a stable key (`journal-label-chip-<name>`) so widget tests can
/// assert on a specific entry's labels.
class JournalLabelChips extends StatelessWidget {
  final Set<JournalLabel> labels;

  const JournalLabelChips({
    super.key,
    required this.labels,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final label in labels)
          Container(
            key: ValueKey('journal-label-chip-${label.name}'),
            padding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: scheme.primary, width: 1.0),
            ),
            child: Text(
              label.displayName,
              style: TextStyle(
                color: scheme.primary,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
      ],
    );
  }
}
