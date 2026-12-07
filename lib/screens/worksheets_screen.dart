// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/providers.dart' show databaseProvider;
import '../data/worksheets_registry.dart';
import '../database/recovery_database.dart';
import '../features/progression/application/recovery_action_coordinator.dart';
import '../features/progression/domain/recovery_action.dart';
import '../services/encrypted_worksheet_service.dart';
import '../services/feedback_service.dart';
import '../services/recovery_pet_service.dart';
import 'literature_library_screen.dart';

/// R2 — guided worksheets for every tool. [id] == null renders the list;
/// otherwise the worksheet editor for that entry.
class WorksheetsScreen extends StatefulWidget {
  final String? id;
  final RecoveryDatabase? database;

  const WorksheetsScreen({super.key, this.id, this.database});

  @override
  State<WorksheetsScreen> createState() => _WorksheetsScreenState();
}

class _WorksheetsScreenState extends State<WorksheetsScreen> {
  static const String _storeKey = 'tool_worksheets_v1';

  /// Cap-and-prune (x-m18): the store is keyed by worksheet id, but each
  /// id's answer list is user text. Keep the 100 most recent answers per
  /// worksheet so a runaway list cannot grow the blob without bound. A
  /// worksheet's list is replaced wholesale per save in practice, so this
  /// never fires on ordinary use.
  static const int _maxAnswersPerWorksheet = 100;

  Map<String, List<String>> _saved = {};
  bool _loaded = false;

  /// M15 — one controller list per worksheet entry, created once and kept
  /// across rebuilds so typed-but-unsaved answers survive rotation, theme
  /// changes and ancestor setState calls. Keyed by entry id; disposed in
  /// [dispose] (and dropped when an entry disappears from the registry).
  final Map<String, List<TextEditingController>> _controllers = {};

  List<TextEditingController> _controllersFor(WorksheetEntry entry) {
    // Drop controllers for entries that no longer exist; never leak them.
    final knownIds = WorksheetsRegistry.all.map((e) => e.id).toSet();
    final staleIds =
        _controllers.keys.where((id) => !knownIds.contains(id)).toList();
    for (final id in staleIds) {
      for (final c in _controllers.remove(id)!) {
        c.dispose();
      }
    }
    final existing = _controllers[entry.id];
    if (existing != null && existing.length == entry.prompts.length) {
      return existing;
    }
    // First open, or the prompt count changed: (re)build from the last
    // saved answers, disposing whatever was cached.
    if (existing != null) {
      for (final c in existing) {
        c.dispose();
      }
    }
    final answers = _saved[entry.id] ??
        List<String>.filled(entry.prompts.length, '');
    final created = [
      for (var i = 0; i < entry.prompts.length; i++)
        TextEditingController(text: answers.length > i ? answers[i] : ''),
    ];
    _controllers[entry.id] = created;
    return created;
  }

  @override
  void dispose() {
    for (final controllers in _controllers.values) {
      for (final c in controllers) {
        c.dispose();
      }
    }
    _controllers.clear();
    super.dispose();
  }

  RecoveryDatabase? _resolveDb() {
    if (widget.database != null) return widget.database;
    try {
      return ProviderScope.containerOf(context, listen: false)
          .read(databaseProvider);
    } catch (_) {
      return null;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final db = _resolveDb();
    Map<String, List<String>> loadedMap = {};
    if (db != null) {
      final rawMap = await EncryptedWorksheetService.loadToolWorksheets(db);
      loadedMap = rawMap.map((k, v) {
        final keys = v.keys.toList()
          ..sort((a, b) => (int.tryParse(a) ?? 0).compareTo(int.tryParse(b) ?? 0));
        return MapEntry(k, [for (final idx in keys) v[idx] ?? '']);
      });
    } else {
      final prefs = SharedPreferencesAsync();
      final raw = await prefs.getString(_storeKey);
      if (raw != null) {
        loadedMap = (jsonDecode(raw) as Map<String, dynamic>).map(
          (k, v) => MapEntry(k, (v as List).map((e) => e.toString()).toList()),
        );
      }
    }
    if (!mounted) return;
    setState(() {
      _saved = loadedMap;
      _loaded = true;
    });
  }

  Future<void> _save(String id, List<String> answers) async {
    _saved[id] = answers;
    final db = _resolveDb();
    int sparks = RecoveryPetService.sparksWorksheet;
    if (db != null) {
      final asMap = _saved.map(
        (k, v) => MapEntry(
          k,
          {for (var i = 0; i < v.length; i++) '$i': v[i]},
        ),
      );
      await EncryptedWorksheetService.saveToolWorksheets(db, asMap);
      final dayKey = DateTime.now().toIso8601String().substring(0, 10);
      final res = await RecoveryActionCoordinator(
        database: db,
        enableQuests: true,
      ).processAction(
        RecoveryAction(
          eventId: 'tool_ws_${id}_$dayKey',
          actionType: RecoveryActionType.journal,
          createdAtUtcMs: DateTime.now().millisecondsSinceEpoch,
          origin: ActionOrigin.localUi,
          proofTier: ProofTier.selfReported,
          redactedMeta: RedactedActionMeta(intentId: 'worksheet_$id'),
        ),
      );
      sparks = res.sparksAwarded;
    } else {
      final prefs = SharedPreferencesAsync();
      final capped = _saved.map(
        (k, v) => MapEntry(
          k,
          v.length > _maxAnswersPerWorksheet
              ? v.sublist(v.length - _maxAnswersPerWorksheet)
              : v,
        ),
      );
      await prefs.setString(_storeKey, jsonEncode(capped));
      await RecoveryPetService.logToolWorksheet(id);
    }
    await FeedbackService.reward();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        content: Text(
          sparks > 0
              ? 'Worksheet encrypted · +$sparks Sparks'
              : 'Worksheet saved privately on-device.',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
        ),
      ),
    );
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final entry =
        widget.id == null ? null : WorksheetsRegistry.byId(widget.id!);
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: Text(entry?.title ?? 'Worksheets'),
      ),
      body: !_loaded
          ? Center(
              child: CircularProgressIndicator(color: Theme.of(context).colorScheme.primary))
          : entry == null
              ? _buildList()
              : _buildEditor(entry),
    );
  }

  Widget _buildList() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Guided worksheets — written while calm, read when it matters. '
          'Saved on-device only.',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13,
              height: 1.45),
        ),
        const SizedBox(height: 12),
        Material(
          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          child: ListTile(
            dense: true,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            leading: Icon(Icons.menu_book_outlined,
                color: Theme.of(context).colorScheme.primary, size: 20),
            title: Text('Literature Library',
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 14,
                    fontWeight: FontWeight.w600)),
            subtitle: Text(
                'Free recovery texts from official sources',
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 11)),
            trailing: Icon(Icons.chevron_right,
                size: 16, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.38)),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (context) => const LiteratureLibraryScreen()),
            ),
          ),
        ),
        const SizedBox(height: 16),
        for (final entry in WorksheetsRegistry.all)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: Theme.of(context).colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(14),
              child: ListTile(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                leading: Icon(
                  _saved.containsKey(entry.id)
                      ? Icons.task_alt
                      : Icons.edit_note_outlined,
                  color: _saved.containsKey(entry.id)
                      ? Theme.of(context).colorScheme.tertiary
                      : Theme.of(context).colorScheme.primary,
                ),
                title: Text(entry.title,
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 15,
                        fontWeight: FontWeight.w600)),
                subtitle: Text(
                  '${entry.tool} · ${entry.description}',
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12),
                ),
                trailing: Icon(Icons.chevron_right,
                    size: 18, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.38)),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) =>
                          WorksheetsScreen(id: entry.id)),
                ).then((_) => _load()),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildEditor(WorksheetEntry entry) {
    // M15: cached per entry — a rebuild must NOT recreate these from _saved
    // or it silently discards whatever the user typed but has not saved yet.
    final controllers = _controllersFor(entry);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(entry.description,
            style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13, height: 1.45)),
        const SizedBox(height: 16),
        for (var i = 0; i < entry.prompts.length; i++) ...[
          Text(entry.prompts[i],
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 13,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          TextField(
            controller: controllers[i],
            maxLines: 4,
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 13),
            decoration: InputDecoration(
              filled: true,
              fillColor: Theme.of(context).colorScheme.surfaceContainer,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: Theme.of(context).colorScheme.primary),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: 4),
        SizedBox(
          width: double.infinity,
          height: 46,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Theme.of(context).colorScheme.onPrimary,
            ),
            onPressed: () {
              _save(entry.id, controllers.map((c) => c.text.trim()).toList());
              Navigator.pop(context);
            },
            child: const Text('Save worksheet',
                style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}
