// lib/services/encrypted_worksheet_service.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import '../database/recovery_database.dart';
import '../features/playbook/domain/tactical_playbook.dart';
import 'journal_crypto_service.dart';
import 'sos_notification_service.dart';

/// Encrypted container for 12-Step progress, worksheets, sponsor sign-offs,
/// and prepared share bundles stored in SQLCipher [EncryptedWorksheets].
class StepsVaultData {
  final Set<int> completedSteps;
  final Map<String, List<String>> worksheets;
  final Set<int> signoffs;
  final Map<int, String> bundles;

  const StepsVaultData({
    this.completedSteps = const {},
    this.worksheets = const {},
    this.signoffs = const {},
    this.bundles = const {},
  });

  Map<String, dynamic> toJson() => {
        'completedSteps': completedSteps.toList(),
        'worksheets': worksheets,
        'signoffs': signoffs.toList(),
        'bundles': bundles.map((k, v) => MapEntry(k.toString(), v)),
      };

  factory StepsVaultData.fromJson(Map<String, dynamic> json) {
    final completed = (json['completedSteps'] as List? ?? const [])
        .map((e) => (e as num).toInt())
        .toSet();
    final rawWs = json['worksheets'] as Map<String, dynamic>? ?? const {};
    final worksheets = rawWs.map(
      (k, v) => MapEntry(
        k,
        (v as List).map((item) => item.toString()).toList(),
      ),
    );
    final signoffs = (json['signoffs'] as List? ?? const [])
        .map((e) => (e as num).toInt())
        .toSet();
    final rawBundles = json['bundles'] as Map<String, dynamic>? ?? const {};
    final bundles = <int, String>{};
    for (final entry in rawBundles.entries) {
      final stepNum = int.tryParse(entry.key);
      if (stepNum != null) {
        bundles[stepNum] = entry.value.toString();
      }
    }
    return StepsVaultData(
      completedSteps: completed,
      worksheets: worksheets,
      signoffs: signoffs,
      bundles: bundles,
    );
  }
}

/// Encrypted Relapse Prevention & Safety Plan (chemical dependency clinical model).
class RelapseSafetyPlan {
  final List<String> highRiskTriggers;
  final List<String> earlyWarningSigns;
  final List<String> copingActions;
  final List<String> safePlaces;
  final String emergencyNote;
  final int updatedAtMs;

  const RelapseSafetyPlan({
    this.highRiskTriggers = const [],
    this.earlyWarningSigns = const [],
    this.copingActions = const [],
    this.safePlaces = const [],
    this.emergencyNote = '',
    this.updatedAtMs = 0,
  });

  bool get hasAnyContent =>
      highRiskTriggers.isNotEmpty ||
      earlyWarningSigns.isNotEmpty ||
      copingActions.isNotEmpty ||
      safePlaces.isNotEmpty ||
      emergencyNote.trim().isNotEmpty;

  Map<String, dynamic> toJson() => {
        'highRiskTriggers': highRiskTriggers,
        'earlyWarningSigns': earlyWarningSigns,
        'copingActions': copingActions,
        'safePlaces': safePlaces,
        'emergencyNote': emergencyNote,
        'updatedAtMs': updatedAtMs,
      };

  factory RelapseSafetyPlan.fromJson(Map<String, dynamic> json) {
    List<String> strList(String key) =>
        (json[key] as List? ?? const []).map((e) => e.toString()).toList();
    return RelapseSafetyPlan(
      highRiskTriggers: strList('highRiskTriggers'),
      earlyWarningSigns: strList('earlyWarningSigns'),
      copingActions: strList('copingActions'),
      safePlaces: strList('safePlaces'),
      emergencyNote: (json['emergencyNote'] as String?) ?? '',
      updatedAtMs: (json['updatedAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Encrypts sensitive recovery worksheets, 12-Step inventories, and
/// relapse prevention plans in SQLCipher [EncryptedWorksheets] using AES-256-GCM
/// via [JournalCryptoService], transparently migrating and purging legacy
/// plaintext [SharedPreferences] keys (SR-B).
class EncryptedWorksheetService {
  EncryptedWorksheetService._();

  static const String stepsRecordId = 'steps_vault_v1';
  static const String toolsRecordId = 'cbt_tool_worksheets_v1';
  static const String relapsePlanRecordId = 'relapse_safety_plan_v1';
  static const String tacticalPlaybooksRecordId = 'tactical_playbooks_v1';

  static const String _legacyStepsCompleted = 'steps_completed_v1';
  static const String _legacyStepsWorksheets = 'steps_worksheets_v1';
  static const String _legacyStepsSignoffs = 'steps_signoffs_v1';
  static const String _legacyStepsBundles = 'step_bundles_v1';
  static const String _legacyToolWorksheets = 'tool_worksheets_v1';

  static Future<String?> _decryptPayload(
    RecoveryDatabase db,
    String ciphertext, {
    Uint8List? overrideKey,
  }) async {
    final existingRows = await db.getAllEncryptedWorksheets();
    final key = overrideKey ??
        await JournalCryptoService.loadMasterKey(
          hasExistingEntries: existingRows.isNotEmpty,
        );
    return JournalCryptoService.decrypt(ciphertext, key);
  }

  static Future<String> _encryptPayload(
    RecoveryDatabase db,
    String plaintext, {
    Uint8List? overrideKey,
  }) async {
    final existingRows = await db.getAllEncryptedWorksheets();
    final key = overrideKey ??
        await JournalCryptoService.loadMasterKey(
          hasExistingEntries: existingRows.isNotEmpty,
        );
    return JournalCryptoService.encrypt(plaintext, key);
  }

  /// Loads 12-Step data from SQLCipher, migrating legacy plaintext
  /// [SharedPreferences] keys once and deleting those plaintext entries.
  static Future<StepsVaultData> loadStepsData(
    RecoveryDatabase? db, {
    Uint8List? overrideKey,
  }) async {
    if (db != null) {
      final row = await db.getEncryptedWorksheet(stepsRecordId);
      if (row != null) {
        final plain = await _decryptPayload(
          db,
          row.payloadEncrypted,
          overrideKey: overrideKey,
        );
        if (plain != null && plain.isNotEmpty) {
          return StepsVaultData.fromJson(
            jsonDecode(plain) as Map<String, dynamic>,
          );
        }
      }
    }

    // Migrate from legacy plaintext SharedPreferences if present.
    try {
      final prefs = SharedPreferencesAsync();
      final rawCompleted = await prefs.getString(_legacyStepsCompleted);
      final rawWs = await prefs.getString(_legacyStepsWorksheets);
      final rawSo = await prefs.getString(_legacyStepsSignoffs);
      final rawBundles = await prefs.getString(_legacyStepsBundles);

      final hasLegacy = rawCompleted != null ||
          rawWs != null ||
          rawSo != null ||
          rawBundles != null;

      if (!hasLegacy) return const StepsVaultData();

      final completed = rawCompleted == null
          ? <int>{}
          : (jsonDecode(rawCompleted) as List)
              .map((e) => (e as num).toInt())
              .toSet();
      final worksheets = rawWs == null
          ? <String, List<String>>{}
          : (jsonDecode(rawWs) as Map<String, dynamic>).map(
              (k, v) => MapEntry(
                k,
                (v as List).map((item) => item.toString()).toList(),
              ),
            );
      final signoffs = rawSo == null
          ? <int>{}
          : (jsonDecode(rawSo) as List)
              .map((e) => (e as num).toInt())
              .toSet();
      final bundles = rawBundles == null
          ? <int, String>{}
          : (jsonDecode(rawBundles) as Map<String, dynamic>).map(
              (k, v) => MapEntry(int.parse(k), v.toString()),
            );

      final migrated = StepsVaultData(
        completedSteps: completed,
        worksheets: worksheets,
        signoffs: signoffs,
        bundles: bundles,
      );

      if (db != null) {
        await saveStepsData(db, migrated, overrideKey: overrideKey);
        await prefs.remove(_legacyStepsCompleted);
        await prefs.remove(_legacyStepsWorksheets);
        await prefs.remove(_legacyStepsSignoffs);
        await prefs.remove(_legacyStepsBundles);
      }
      return migrated;
    } catch (_) {
      return const StepsVaultData();
    }
  }

  static Future<void> saveStepsData(
    RecoveryDatabase? db,
    StepsVaultData data, {
    Uint8List? overrideKey,
  }) async {
    if (db == null) return;
    final encrypted = await _encryptPayload(
      db,
      jsonEncode(data.toJson()),
      overrideKey: overrideKey,
    );
    await db.upsertEncryptedWorksheet(EncryptedWorksheetRow(
      id: stepsRecordId,
      category: '12_step',
      completed: data.completedSteps.length >= 12,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
      payloadEncrypted: encrypted,
      signOffJson: jsonEncode(data.signoffs.toList()),
    ));
  }

  /// Loads SMART/CBT worksheets from SQLCipher, migrating plaintext legacy prefs
  /// (`tool_worksheets_v1`) once and purging it from SharedPreferences.
  static Future<Map<String, Map<String, String>>> loadToolWorksheets(
    RecoveryDatabase? db, {
    Uint8List? overrideKey,
  }) async {
    if (db != null) {
      final row = await db.getEncryptedWorksheet(toolsRecordId);
      if (row != null) {
        final plain = await _decryptPayload(
          db,
          row.payloadEncrypted,
          overrideKey: overrideKey,
        );
        if (plain != null && plain.isNotEmpty) {
          final decoded = jsonDecode(plain) as Map<String, dynamic>;
          return decoded.map(
            (k, v) => MapEntry(
              k,
              Map<String, String>.from(v as Map<String, dynamic>),
            ),
          );
        }
      }
    }

    try {
      final prefs = SharedPreferencesAsync();
      final raw = await prefs.getString(_legacyToolWorksheets);
      if (raw == null) return {};
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final migrated = decoded.map(
        (k, v) => MapEntry(
          k,
          Map<String, String>.from(v as Map<String, dynamic>),
        ),
      );
      if (db != null) {
        await saveToolWorksheets(db, migrated, overrideKey: overrideKey);
        await prefs.remove(_legacyToolWorksheets);
      }
      return migrated;
    } catch (_) {
      return {};
    }
  }

  static Future<void> saveToolWorksheets(
    RecoveryDatabase? db,
    Map<String, Map<String, String>> worksheets, {
    Uint8List? overrideKey,
  }) async {
    if (db == null) return;
    final encrypted = await _encryptPayload(
      db,
      jsonEncode(worksheets),
      overrideKey: overrideKey,
    );
    await db.upsertEncryptedWorksheet(EncryptedWorksheetRow(
      id: toolsRecordId,
      category: 'smart_cbt',
      completed: worksheets.isNotEmpty,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
      payloadEncrypted: encrypted,
      signOffJson: null,
    ));
  }

  /// Loads the structured Relapse Prevention & Safety Plan, falling back
  /// to any legacy plain summary in secure storage
  /// ([SosNotificationService.secureSafetyPlan]).
  static Future<RelapseSafetyPlan> loadRelapsePlan(
    RecoveryDatabase db, {
    Uint8List? overrideKey,
  }) async {
    final row = await db.getEncryptedWorksheet(relapsePlanRecordId);
    if (row != null) {
      final plain = await _decryptPayload(
        db,
        row.payloadEncrypted,
        overrideKey: overrideKey,
      );
      if (plain != null && plain.isNotEmpty) {
        return RelapseSafetyPlan.fromJson(
          jsonDecode(plain) as Map<String, dynamic>,
        );
      }
    }
    try {
      // P20: the legacy plain summary now lives in secure storage; the
      // read also migrates any surviving plaintext prefs entry.
      final settings = await SosNotificationService.getStoredSettings();
      final legacyNote = settings.safetyPlan;
      if (legacyNote.trim().isNotEmpty) {
        return RelapseSafetyPlan(emergencyNote: legacyNote.trim());
      }
    } catch (_) {}
    return const RelapseSafetyPlan();
  }

  static Future<void> saveRelapsePlan(
    RecoveryDatabase db,
    RelapseSafetyPlan plan, {
    Uint8List? overrideKey,
  }) async {
    final stamped = RelapseSafetyPlan(
      highRiskTriggers: plan.highRiskTriggers,
      earlyWarningSigns: plan.earlyWarningSigns,
      copingActions: plan.copingActions,
      safePlaces: plan.safePlaces,
      emergencyNote: plan.emergencyNote,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
    final encrypted = await _encryptPayload(
      db,
      jsonEncode(stamped.toJson()),
      overrideKey: overrideKey,
    );
    await db.upsertEncryptedWorksheet(EncryptedWorksheetRow(
      id: relapsePlanRecordId,
      category: 'relapse_plan',
      completed: stamped.hasAnyContent,
      updatedAtMs: stamped.updatedAtMs,
      payloadEncrypted: encrypted,
      signOffJson: null,
    ));

    // Keep SOS lock-screen quick-view in sync when an emergency note exists.
    // P20: the quick-view note lives in secure storage, never plaintext prefs.
    try {
      if (stamped.emergencyNote.trim().isNotEmpty) {
        await SosNotificationService.saveSettings(
          safetyPlan: stamped.emergencyNote.trim(),
        );
      } else if (stamped.copingActions.isNotEmpty) {
        await SosNotificationService.saveSettings(
          safetyPlan: stamped.copingActions.take(3).join(' · '),
        );
      }
    } catch (_) {}
  }

  /// Loads AES-256-GCM encrypted Tactical Event Playbooks from SQLCipher
  /// [EncryptedWorksheets]. Never stores playbook text in plaintext prefs.
  static Future<List<TacticalPlaybook>> loadTacticalPlaybooks(
    RecoveryDatabase db, {
    Uint8List? overrideKey,
  }) async {
    final row = await db.getEncryptedWorksheet(tacticalPlaybooksRecordId);
    if (row == null) return const [];
    final plain = await _decryptPayload(
      db,
      row.payloadEncrypted,
      overrideKey: overrideKey,
    );
    if (plain == null || plain.isEmpty) return const [];
    try {
      final list = jsonDecode(plain) as List<dynamic>;
      return list
          .map((e) => TacticalPlaybook.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// Saves encrypted Tactical Event Playbooks into SQLCipher
  /// [EncryptedWorksheets].
  static Future<void> saveTacticalPlaybooks(
    RecoveryDatabase db,
    List<TacticalPlaybook> playbooks, {
    Uint8List? overrideKey,
  }) async {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final stamped = playbooks
        .map((p) => p.updatedAtMs == 0 ? p.copyWith(updatedAtMs: nowMs) : p)
        .toList();
    final encrypted = await _encryptPayload(
      db,
      jsonEncode(stamped.map((p) => p.toJson()).toList()),
      overrideKey: overrideKey,
    );
    await db.upsertEncryptedWorksheet(EncryptedWorksheetRow(
      id: tacticalPlaybooksRecordId,
      category: 'tactical_playbook',
      completed: stamped.isNotEmpty,
      updatedAtMs: nowMs,
      payloadEncrypted: encrypted,
      signOffJson: null,
    ));
  }
}
