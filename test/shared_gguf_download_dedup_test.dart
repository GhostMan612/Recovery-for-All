// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// test/shared_gguf_download_dedup_test.dart
//
// Download dedup by model id (REA steal #7, PocketPal AI, MIT) —
// widget level: with the shared folder holding a verified Qwen copy
// and nothing in the legacy set, the Settings catalog list shows
// Qwen as available (check icon, no download button) while Gemma and
// SmolLM2 still show theirs. The SAF channel is mocked; no bytes
// leave the machine.
//
// The unit half (index lookup + scan mapping) lives in
// test/shared_gguf_download_dedup_unit_test.dart, kept separate so it
// runs without compiling the app graph.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:recovery_for_all/core/providers.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/screens/settings_screen.dart';
import 'package:recovery_for_all/services/recovery_pet_service.dart';
import 'package:recovery_for_all/services/shared_gguf_store_service.dart';
import 'prefs_test_helper.dart';

class _FakePathProviderPlatform extends PathProviderPlatform {
  final String basePath;
  _FakePathProviderPlatform(this.basePath);

  @override
  Future<String?> getApplicationDocumentsPath() async => basePath;
}

/// Minimal valid GGUF v3 header: magic, version, 0 tensors, 0 KV pairs.
/// Parses with no name — the caller falls back to the index name.
Uint8List _minimalGgufHeader() {
  final out = BytesBuilder();
  out.add([0x47, 0x47, 0x55, 0x46]); // GGUF
  final version = ByteData(4)..setUint32(0, 3, Endian.little);
  out.add(version.buffer.asUint8List());
  final zero64 = ByteData(8)..setUint64(0, 0, Endian.little);
  out.add(zero64.buffer.asUint8List()); // tensor count
  out.add(zero64.buffer.asUint8List()); // KV count
  return out.takeBytes();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SettingsScreen download dedup (widget)', () {
    const channel = MethodChannel('com.recoveryforall/shared_gguf_store');
    const treeUri =
        'content://com.android.externalstorage.documents/tree/primary%3ADocuments';
    const folderUri = '$treeUri/document/primary%3ADocuments%2F.Sovereign_GGUFs';
    const qwenUri = '$folderUri/Qwen3.5-0.8B-Q4_K_M.gguf';
    const qwenSha =
        'bd258782e35f7f458f8aced1adc053e6e92e89bc735ba3be89d38a06121dc517';

    final qwenIndexJson = jsonEncode({
      'version': 1,
      'updated_at': '2026-12-06T12:00:00Z',
      'updated_by': 'com.recoveryforall',
      'models': [
        {
          'file': 'Qwen3.5-0.8B-Q4_K_M.gguf',
          'name': 'Qwen3.5 0.8B',
          'sha256': qwenSha,
          'params_b': 0.8,
          'quant': 'Q4_K_M',
          'bytes': 530 * 1024 * 1024,
          'verified_at': '2026-12-06T12:00:00Z',
        },
      ],
    });

    late Directory tempDir;
    late RecoveryDatabase db;

    setUp(() async {
      setMockPrefsValues({
        'gguf_enabled_v1': true,
        SharedGgufStoreService.keyTreeUri: treeUri,
        SharedGgufStoreService.keySetup: true,
      });
      FlutterSecureStoragePlatform.instance =
          TestFlutterSecureStoragePlatform({});
      tempDir = await Directory.systemTemp.createTemp('gguf_dedup_test');
      PathProviderPlatform.instance = _FakePathProviderPlatform(tempDir.path);
      db = RecoveryDatabase.forTesting(NativeDatabase.memory());
      RecoveryPetService.bindDatabase(db);
      SharedGgufStoreService().resetForTest();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        switch (call.method) {
          case 'checkGrant':
            return true;
          case 'ensureStoreFolder':
            return {
              'treeUri': treeUri,
              'folderUri': folderUri,
              'parentName': 'Documents',
            };
          case 'listStoreFiles':
            return [
              {
                'name': 'Qwen3.5-0.8B-Q4_K_M.gguf',
                'uri': qwenUri,
                'sizeBytes': 530 * 1024 * 1024,
                'lastModified': 0,
              },
              {
                'name': 'models.json',
                'uri': '$folderUri/models.json',
                'sizeBytes': 10,
                'lastModified': 0,
              },
            ];
          case 'readHeaderBytes':
            return _minimalGgufHeader();
          case 'readTextFile':
            return qwenIndexJson;
          default:
            return null;
        }
      });
    });

    tearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      SharedGgufStoreService().resetForTest();
      await db.close();
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    Future<void> pumpUntil(
      WidgetTester tester,
      bool Function() condition, {
      Duration timeout = const Duration(seconds: 10),
    }) async {
      final end = DateTime.now().add(timeout);
      while (DateTime.now().isBefore(end)) {
        await tester.pump(const Duration(milliseconds: 100));
        if (condition()) return;
      }
      await tester.pump(const Duration(milliseconds: 100));
    }

    testWidgets(
        'shared Qwen copy suppresses its catalog download button; '
        'Gemma and SmolLM2 still show theirs', (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(home: SettingsScreen(database: db)),
        ),
      );
      // Bounded pump, NOT pumpAndSettle: SettingsScreen mounts
      // AppScreenLoader while the profile read finishes, and its
      // pulse/shimmer repeat forever. Wait until the shared scan has
      // landed: Qwen then has TWO ListTiles (catalog card + shared
      // folder row).
      await pumpUntil(
        tester,
        () => find
            .widgetWithText(ListTile, 'Qwen3.5 0.8B')
            .evaluate()
            .length ==
            2,
      );
      expect(
        find.widgetWithText(ListTile, 'Qwen3.5 0.8B'),
        findsNWidgets(2),
      );

      // No download button anywhere for Qwen — neither its catalog card
      // nor its shared-folder row offers one.
      expect(
        find.descendant(
          of: find.widgetWithText(ListTile, 'Qwen3.5 0.8B'),
          matching: find.widgetWithIcon(IconButton, Icons.download),
        ),
        findsNothing,
      );
      // The catalog card shows Qwen as available (check icon).
      expect(
        find.descendant(
          of: find.widgetWithText(ListTile, 'Qwen3.5 0.8B'),
          matching: find.byIcon(Icons.check_circle),
        ),
        findsWidgets,
      );

      // Models present in neither location still show their download card.
      // D14: an absent catalog model ALSO gets a "Models not yet
      // downloaded" row (same name, its own download button), so the
      // finder matches the catalog card plus the missing row — one tile
      // for the suggested model (its missing row is titled
      // "Suggested: ..."), two for the other. Every matching tile must
      // offer exactly one download button.
      for (final name in ['Gemma 3 270M', 'SmolLM2 1.7B']) {
        final tiles = find.widgetWithText(ListTile, name);
        expect(tiles, findsWidgets);
        final downloads = find.descendant(
          of: tiles,
          matching: find.widgetWithIcon(IconButton, Icons.download),
        );
        expect(
          downloads.evaluate().length,
          tiles.evaluate().length,
          reason: 'every $name card offers a download button',
        );
      }
      expect(tester.takeException(), isNull);
    });
  });
}
