// lib/screens/custom_workbook_screen.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/resources/resource_router.dart';
import '../services/workbook_import_validation.dart';
import 'resource_viewer/resource_pdf_screen.dart';


/// Copies [src] to [destPath] atomically: copy to `<dest>.tmp`, then rename.
///
/// A crash mid-copy leaves only a partial `.tmp` — a previous good import
/// at [destPath] is never truncated. Follows the GGUF download / PDF-acquire
/// / meeting-cache pattern (`.tmp` + rename). Public (not private) so tests
/// can drive the crash simulation directly without a FilePicker.
///
/// NOTE: `File.copy` has no `flush` knob — the copy completes through the
/// OS before the rename runs, and the rename is the atomic commit point.
Future<void> copyFileAtomically(File src, String destPath) async {
  final tmp = File('$destPath.tmp');
  await src.copy(tmp.path);
  await tmp.rename(destPath);
}

/// On-device, user-imported workbooks (Option B).
/// Files stay on this device (app documents dir) and are never committed.
/// NA fellowship-approved literature (Step Working Guide, Basic Text) is
/// copyrighted — users must own the file or have permission. We store only
/// what the user picks.
class CustomWorkbookScreen extends StatefulWidget {
  const CustomWorkbookScreen({super.key});

  @override
  State<CustomWorkbookScreen> createState() => _CustomWorkbookScreenState();
}

class _CustomWorkbookScreenState extends State<CustomWorkbookScreen> {
  static const String _keyWorkbooks = 'custom_workbooks_v1';

  /// Cap-and-prune (x-m18): the whole workbook list is one prefs JSON blob
  /// and it grows with every import. Keep the 100 newest; evicted entries'
  /// files are deleted best-effort so they do not orphan on disk.
  static const int _maxWorkbooks = 100;

  List<Map<String, dynamic>> _workbooks = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = SharedPreferencesAsync();
    final raw = await prefs.getString(_keyWorkbooks);
    List<Map<String, dynamic>> list = [];
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw) as List;
        list = decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      } catch (_) {}
    }
    // Prune missing files
    final pruned = <Map<String, dynamic>>[];
    for (final entry in list) {
      final path = entry['path'] as String?;
      if (path != null && await File(path).exists()) {
        pruned.add(entry);
      }
    }
    if (pruned.length != list.length) {
      await prefs.setString(_keyWorkbooks, jsonEncode(pruned));
    }
    if (mounted) setState(() { _workbooks = pruned; _loaded = true; });
  }

  Future<Directory> _workbookDir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, 'custom_workbooks'));
    await dir.create(recursive: true);
    return dir;
  }

  Future<void> _import() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
      );
      if (files.isEmpty) return;
      final picked = files.first;
      final srcPath = picked.path;
      if (srcPath == null) return;
      final srcFile = File(srcPath);
      if (!await srcFile.exists()) return;

      // Validation-before-copy (QA-A6 / RT-C3): the picker dialog's
      // extension filter is only a hint, so the name, the content header,
      // and the size are all checked here, before anything is copied.
      // The copy itself is untouched (X-M8, data-layer lane).
      final pickedName = p.basename(srcPath);
      final rejection = validateWorkbookImport(
        fileName: pickedName,
        fileSizeBytes: await srcFile.length(),
        firstBytes: await srcFile
            .openRead(0, pdfMagicHeader.length)
            .expand((chunk) => chunk)
            .toList(),
      );
      if (rejection != null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(_rejectionMessage(rejection)), backgroundColor: Theme.of(context).colorScheme.surfaceContainer),
          );
        }
        return;
      }
      // Safe: `validateWorkbookImport` returned null, so the sanitizer
      // accepted this name.
      final destName = sanitizeWorkbookFileName(pickedName)!;

      final dir = await _workbookDir();
      final destPath = resolveWorkbookDestPath(dir, destName);
      // P8 (X-M8): atomic import — a kill mid-copy used to leave a
      // truncated PDF overwriting any same-named good import. The copy
      // lands on `<dest>.tmp` and is renamed into place, so the previous
      // good file (if any) stays intact until the new one is complete.
      await copyFileAtomically(srcFile, destPath);

      final entry = {
        'name': p.basename(destPath),
        'path': destPath,
        'importedAt': DateTime.now().millisecondsSinceEpoch,
        'size': await File(destPath).length(),
      };
      final prefs = SharedPreferencesAsync();
      final updated = [..._workbooks, entry];
      final capped = _capWorkbooks(updated);
      await prefs.setString(_keyWorkbooks, jsonEncode(capped));
      if (mounted) setState(() => _workbooks = capped);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Imported $destName'), backgroundColor: Theme.of(context).colorScheme.surfaceContainer),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Import failed: $e'), backgroundColor: Theme.of(context).colorScheme.surfaceContainer),
        );
      }
    }
  }
  String _rejectionMessage(WorkbookImportRejection rejection) {
    switch (rejection) {
      case WorkbookImportRejection.badFileName:
        return 'That file name can\'t be imported — only .pdf files with a plain file name.';
      case WorkbookImportRejection.notPdf:
        return 'That file isn\'t a PDF — only real PDF files can be imported.';
      case WorkbookImportRejection.tooLarge:
        return 'That file is too large to import (max ${maxWorkbookImportBytes ~/ (1024 * 1024)} MB).';
    }
  }

  /// Keeps the newest [_maxWorkbooks] entries (list is in import order).
  /// Evicted entries' files are deleted best-effort.
  List<Map<String, dynamic>> _capWorkbooks(List<Map<String, dynamic>> list) {
    if (list.length <= _maxWorkbooks) return list;
    final evicted = list.sublist(0, list.length - _maxWorkbooks);
    for (final entry in evicted) {
      final path = entry['path'] as String?;
      if (path != null) {
        try {
          File(path).deleteSync();
        } catch (_) {}
      }
    }
    return list.sublist(list.length - _maxWorkbooks);
  }

  Future<void> _delete(Map<String, dynamic> entry) async {
    final path = entry['path'] as String?;
    if (path != null) {
      try { await File(path).delete(); } catch (_) {}
    }
    final prefs = SharedPreferencesAsync();
    final updated = _workbooks.where((e) => e['path'] != path).toList();
    await prefs.setString(_keyWorkbooks, jsonEncode(updated));
    if (mounted) setState(() => _workbooks = updated);
  }

  void _open(Map<String, dynamic> entry) {
    final path = entry['path'] as String?;
    final name = entry['name'] as String? ?? 'Workbook';
    if (path == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (routeContext) => ResourcePdfScreen.local(
          path: path,
          title: name,
          onOpenResource: (request) => ResourceRouter.open(routeContext, request),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        iconTheme: IconThemeData(color: Theme.of(context).colorScheme.onSurface),
        title: Text('My Workbooks', style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
        actions: [
          IconButton(tooltip: 'Import PDF', icon: Icon(Icons.file_upload_outlined, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7)), onPressed: _import),
        ],
      ),
      body: !_loaded
          ? Center(child: CircularProgressIndicator(color: Theme.of(context).colorScheme.primary))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainer.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(14), border: Border.all(color: Theme.of(context).colorScheme.outlineVariant)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [Icon(Icons.privacy_tip_outlined, color: Theme.of(context).colorScheme.primary, size: 18), SizedBox(width: 8), Text('On-device only', style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w600))]),
                    SizedBox(height: 8),
                    Text('Files you import stay on this device and are never uploaded. Only import files you own or have permission to use. Fellowship-approved NA literature (Basic Text, Step Working Guide) is copyrighted — please purchase via NAWS catalog or link to na.org.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12, height: 1.5)),
                  ]),
                ),
                const SizedBox(height: 16),
                SizedBox(width: double.infinity, height: 46, child: ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.primary, foregroundColor: Theme.of(context).colorScheme.onPrimary), onPressed: _import, icon: const Icon(Icons.file_open_outlined), label: const Text('Import Workbook (PDF)', style: TextStyle(fontWeight: FontWeight.bold)))),
                const SizedBox(height: 20),
                if (_workbooks.isEmpty)
                  Container(
                    width: double.infinity, padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainer.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(12)),
                    child: Text('No workbooks yet — tap Import to pick a PDF from your device. Your counselor’s custom packet (like the 12-page guide) will appear here.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
                  )
                else
                  for (final entry in _workbooks)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainer.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(12), border: Border.all(color: Theme.of(context).colorScheme.outlineVariant)),
                      child: Row(children: [
                        Icon(Icons.picture_as_pdf_outlined, color: Theme.of(context).colorScheme.primary),
                        const SizedBox(width: 12),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(entry['name']?.toString() ?? 'Workbook', style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 14, fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                          const SizedBox(height: 2),
                          Text('${((entry['size'] as int? ?? 0) / 1024).round()} KB • ${DateTime.fromMillisecondsSinceEpoch(entry['importedAt'] as int? ?? 0).toLocal().toString().substring(0, 10)}', style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 11)),
                        ])),
                        IconButton(tooltip: 'Open ${entry['name']}', icon: Icon(Icons.open_in_new, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7)), onPressed: () => _open(entry)),
                        IconButton(tooltip: 'Delete ${entry['name']}', icon: Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.38)), onPressed: () => _delete(entry)),
                      ]),
                    ),
              ],
            ),
    );
  }
}
