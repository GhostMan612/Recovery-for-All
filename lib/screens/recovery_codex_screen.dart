// lib/screens/recovery_codex_screen.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter/material.dart';

import '../features/game/application/recovery_codex_service.dart';
import '../features/game/domain/codex_models.dart';
import '../services/feedback_service.dart';
import '../widgets/app_primitives.dart';

/// Offline Recovery Logbook & Neurobiology Codex unlocked by Mindful Scan
/// in Trials or study taps here. Zero network calls.
class RecoveryCodexScreen extends StatefulWidget {
  final List<CodexEntry>? initialEntries;
  final Set<String>? initialScannedIds;

  const RecoveryCodexScreen({
    super.key,
    this.initialEntries,
    this.initialScannedIds,
  });

  @override
  State<RecoveryCodexScreen> createState() => _RecoveryCodexScreenState();
}

class _RecoveryCodexScreenState extends State<RecoveryCodexScreen> {
  List<CodexEntry> _entries = const [];
  Set<String> _scannedIds = <String>{};
  bool _loading = true;
  String? _selectedCategory;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.initialEntries != null) {
      setState(() {
        _entries = widget.initialEntries!;
        _scannedIds = Set<String>.from(widget.initialScannedIds ?? const {});
        _loading = false;
      });
      return;
    }
    try {
      final entries = await RecoveryCodexService.loadEntries();
      final scanned = await RecoveryCodexService.getScannedIds();
      if (!mounted) return;
      setState(() {
        _entries = entries;
        _scannedIds = scanned;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _markStudied(CodexEntry entry) async {
    final added = await RecoveryCodexService.markScanned(entry.id);
    if (!mounted) return;
    if (added) {
      await FeedbackService.codexScan();
      if (!mounted) return;
      setState(() {
        _scannedIds = {..._scannedIds, entry.id};
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final categories = _entries.map((e) => e.category).toSet().toList()..sort();
    final filtered = _selectedCategory == null
        ? _entries
        : _entries.where((e) => e.category == _selectedCategory).toList();

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        backgroundColor: scheme.surfaceContainer,
        iconTheme: IconThemeData(color: scheme.onSurface),
        title: Text(
          'Recovery Codex (${_scannedIds.length}/${_entries.length})',
          style: TextStyle(color: scheme.onSurface),
        ),
      ),
      body: _loading
          ? const AppScreenLoader(
              message: 'Opening offline logbook…',
              skeletonCount: 3,
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              children: [
                if (categories.isNotEmpty)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('All'),
                        selected: _selectedCategory == null,
                        onSelected: (_) =>
                            setState(() => _selectedCategory = null),
                      ),
                      for (final cat in categories)
                        ChoiceChip(
                          label: Text(cat),
                          selected: _selectedCategory == cat,
                          onSelected: (_) =>
                              setState(() => _selectedCategory = cat),
                        ),
                    ],
                  ),
                const SizedBox(height: 12),
                for (final entry in filtered)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _CodexEntryCard(
                      entry: entry,
                      unlocked: _scannedIds.contains(entry.id),
                      onStudy: () => _markStudied(entry),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _CodexEntryCard extends StatelessWidget {
  final CodexEntry entry;
  final bool unlocked;
  final VoidCallback onStudy;

  const _CodexEntryCard({
    required this.entry,
    required this.unlocked,
    required this.onStudy,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      // P25 (x-m13): codex entries are selectable on desktop/web. The
      // "Log Study Scan" button inside still receives taps — SelectionArea
      // only claims selection gestures.
      child: SelectionArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                unlocked ? Icons.visibility_outlined : Icons.radar_outlined,
                size: 18,
                color: unlocked ? scheme.tertiary : scheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  entry.title,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            entry.category,
            style: TextStyle(
              color: scheme.primary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            entry.whatHappensInBrain,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Counter: ${entry.tacticalCounter}',
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            entry.compassionateReminder,
            style: TextStyle(
              color: scheme.tertiary,
              fontSize: 12,
              fontStyle: FontStyle.italic,
            ),
          ),
          if (!unlocked) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onStudy,
                icon: const Icon(Icons.check, size: 16),
                label: const Text('Log Study Scan'),
              ),
            ),
          ],
        ],
      ),
      ),
    );
  }
}
