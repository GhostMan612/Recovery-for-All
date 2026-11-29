// lib/features/game/application/recovery_codex_service.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/codex_models.dart';

class RecoveryCodexService {
  RecoveryCodexService._();

  static const String assetPath = 'assets/game/recovery_codex.json';
  static const String scannedIdsKey = 'codex_scanned_v1';

  static List<CodexEntry>? _cachedEntries;

  static Future<List<CodexEntry>> loadEntries({
    Future<String> Function(String path)? loader,
  }) async {
    if (loader == null && _cachedEntries != null) {
      return _cachedEntries!;
    }
    final raw = loader != null
        ? await loader(assetPath)
        : await rootBundle.loadString(assetPath);
    final decoded = jsonDecode(raw) as List<dynamic>;
    final entries = decoded
        .map((e) => CodexEntry.fromJson(e as Map<String, dynamic>))
        .toList();
    if (loader == null) {
      _cachedEntries = entries;
    }
    return entries;
  }

  static Future<Set<String>> getScannedIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return (prefs.getStringList(scannedIdsKey) ?? const <String>[]).toSet();
    } catch (_) {
      return <String>{};
    }
  }

  static Future<bool> markScanned(String entryId) async {
    if (entryId.trim().isEmpty) return false;
    try {
      final prefs = await SharedPreferences.getInstance();
      final current =
          (prefs.getStringList(scannedIdsKey) ?? const <String>[]).toSet();
      final added = current.add(entryId);
      if (added) {
        await prefs.setStringList(scannedIdsKey, current.toList()..sort());
      }
      return added;
    } catch (_) {
      return false;
    }
  }
}
