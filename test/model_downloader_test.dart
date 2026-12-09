// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// test/model_downloader_test.dart
//
// Tests for the runtime-keyed model downloader (REA steal #26, AI
// Edge Gallery, Apache-2.0): the factory, the GGUF downloader's
// queryStatus / cancel / delete contract, and the LiteRT downloader's
// honest `supportsCancel == false` — a cancel on the bundled coach
// model must never be reported as a cancellation.
//
// No bytes leave the machine: the GGUF download transfer itself is
// covered end to end by test/gguf_download_cancel_test.dart (M16);
// here the transfer is never started.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:recovery_for_all/services/gguf_model_service.dart';
import 'package:recovery_for_all/services/heavy_op_guard.dart';
import 'package:recovery_for_all/services/model_downloader.dart';
import 'package:recovery_for_all/services/shared_gguf_store_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'prefs_test_helper.dart';

class _FakePathProviderPlatform extends PathProviderPlatform {
  final String basePath;
  _FakePathProviderPlatform(this.basePath);

  @override
  Future<String?> getApplicationDocumentsPath() async => basePath;
}

/// Minimal GGUF header: magic + v3 + zero tensors + zero KV pairs.
/// Enough for [GgufHeaderParser.tryParse] to recognise the file; the
/// catalog sha comes from the mocked index, not the header.
Uint8List _minimalGgufHeader() {
  final out = BytesBuilder();
  out.add([0x47, 0x47, 0x55, 0x46]); // GGUF
  final version = ByteData(4)..setUint32(0, 3, Endian.little);
  out.add(version.buffer.asUint8List());
  final zero = ByteData(8)..setUint64(0, 0, Endian.little);
  out.add(zero.buffer.asUint8List()); // tensor_count
  out.add(zero.buffer.asUint8List()); // metadata_kv_count
  return out.toBytes();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('model_downloader_test');
    PathProviderPlatform.instance = _FakePathProviderPlatform(tempDir.path);
  });

  tearDownAll(() async {
    if (tempDir.existsSync()) await tempDir.delete(recursive: true);
  });

  setUp(() {
    setMockPrefsValues({});
    SharedGgufStoreService().resetForTest();
  });

  tearDown(() {
    SharedGgufStoreService().resetForTest();
  });

  group('factory', () {
    test('gguf runtime reports supportsCancel true', () {
      final downloader = modelDownloaderFor(ModelRuntime.gguf);
      expect(downloader.runtime, ModelRuntime.gguf);
      expect(downloader.supportsCancel, isTrue);
    });

    test('liteRt runtime reports supportsCancel false', () {
      final downloader = modelDownloaderFor(ModelRuntime.liteRt);
      expect(downloader.runtime, ModelRuntime.liteRt);
      expect(downloader.supportsCancel, isFalse);
    });
  });

  group('ModelDownloadStatus', () {
    test('inProgress progress is received / total', () {
      const status = ModelDownloadStatus.inProgress(
        receivedBytes: 1,
        totalBytes: 4,
      );
      expect(status.state, ModelDownloadState.inProgress);
      expect(status.progress, 0.25);
    });

    test('progress is 0 when the total is unknown', () {
      const status = ModelDownloadStatus.notDownloaded();
      expect(status.progress, 0);
    });
  });

  group('LiteRtModelDownloader', () {
    final downloader = LiteRtModelDownloader();

    test('queryStatus: bundled coach model is downloaded', () async {
      final status =
          await downloader.queryStatus(LiteRtModelDownloader.coachModelId);
      expect(status.state, ModelDownloadState.downloaded);
    });

    test('queryStatus: unknown id is unavailable', () async {
      final status = await downloader.queryStatus('gemma3_270m');
      expect(status.state, ModelDownloadState.unavailable);
      expect(status.errorMessage, contains('gemma3_270m'));
    });

    test('download: bundled model succeeds at once', () async {
      final seen = <ModelDownloadStatus>[];
      final ok = await downloader.download(
        LiteRtModelDownloader.coachModelId,
        onStatusUpdated: seen.add,
      );
      expect(ok, isTrue);
      expect(seen, hasLength(1));
      expect(seen.single.state, ModelDownloadState.downloaded);
    });

    test('download: unknown id fails as unavailable', () async {
      final seen = <ModelDownloadStatus>[];
      final ok = await downloader.download(
        'gemma3_270m',
        onStatusUpdated: seen.add,
      );
      expect(ok, isFalse);
      expect(seen.single.state, ModelDownloadState.unavailable);
    });

    test('cancel never reports a cancellation', () {
      // The whole point of supportsCancel: there is no download to
      // stop, so this must be false — a caller that reported
      // "cancelled" on a tap alone would be lying.
      expect(downloader.cancel(LiteRtModelDownloader.coachModelId), isFalse);
    });

    test('delete cannot delete a bundled asset', () async {
      expect(
        await downloader.delete(LiteRtModelDownloader.coachModelId),
        isFalse,
      );
    });
  });

  group('GgufModelDownloader', () {
    test('queryStatus: unknown id is unavailable', () async {
      final status =
          await GgufModelDownloader().queryStatus('no_such_model');
      expect(status.state, ModelDownloadState.unavailable);
      expect(status.errorMessage, contains('no_such_model'));
    });

    test('queryStatus: catalog model with nothing on disk is notDownloaded',
        () async {
      final status = await GgufModelDownloader().queryStatus('gemma3_270m');
      expect(status.state, ModelDownloadState.notDownloaded);
    });

    test('download: unknown id fails as unavailable without touching the network',
        () async {
      final seen = <ModelDownloadStatus>[];
      final ok = await GgufModelDownloader().download(
        'no_such_model',
        onStatusUpdated: seen.add,
      );
      expect(ok, isFalse);
      expect(seen.single.state, ModelDownloadState.unavailable);
    });

    test('cancel returns false when nothing is in flight', () {
      expect(GgufModelDownloader().cancel('gemma3_270m'), isFalse);
    });

    test('cancel fires only for a GGUF download slot', () async {
      final guard = HeavyOpGuard();
      final downloader = GgufModelDownloader(guard: guard);

      // Slot held by a GGUF download: the stop signal is delivered.
      final ggufRelease = Completer<void>();
      final ggufHeld = Completer<void>();
      var ggufTokenCancelled = false;
      final ggufRun =
          guard.runExclusive<bool>('gguf-download', (token) async {
        ggufHeld.complete();
        await ggufRelease.future;
        ggufTokenCancelled = token.isCancelled;
        return true;
      });
      await ggufHeld.future;
      expect(downloader.cancel('gemma3_270m'), isTrue);
      ggufRelease.complete();
      expect(await ggufRun, isTrue);
      expect(ggufTokenCancelled, isTrue);

      // Slot held by a PDF fetch: cancel must NOT fire, and the
      // holder's token must be untouched — a blind cancel would stop
      // the PDF fetch and report it as a cancelled download.
      final pdfRelease = Completer<void>();
      final pdfHeld = Completer<void>();
      var pdfTokenCancelled = false;
      final pdfRun = guard.runExclusive<bool>('pdf-acquire', (token) async {
        pdfHeld.complete();
        await pdfRelease.future;
        pdfTokenCancelled = token.isCancelled;
        return true;
      });
      await pdfHeld.future;
      expect(downloader.cancel('gemma3_270m'), isFalse);
      pdfRelease.complete();
      expect(await pdfRun, isTrue);
      expect(pdfTokenCancelled, isFalse);
    });

    test('delete: unknown id deletes nothing', () async {
      expect(await GgufModelDownloader().delete('no_such_model'), isFalse);
    });

    test('delete: app-private copy is removed when the shared folder is not set up',
        () async {
      const modelId = 'qwen35_08b';
      final dir = Directory('${tempDir.path}/gguf_models');
      await dir.create(recursive: true);
      final file = File('${dir.path}/$modelId.gguf');
      await file.writeAsString('fake model bytes');
      final prefs = SharedPreferencesAsync();
      await prefs.setString(
        'gguf_downloaded_v1',
        jsonEncode([modelId]),
      );

      expect(await GgufModelDownloader().delete(modelId), isTrue);
      expect(file.existsSync(), isFalse);
      expect(
        await GgufModelService().getDownloadedModels(),
        isNot(contains(modelId)),
      );
    });
  });

  group('GgufModelDownloader queryStatus via mocked shared folder', () {
    const channel = MethodChannel('com.recoveryforall/shared_gguf_store');
    const treeUri =
        'content://com.android.externalstorage.documents/tree/primary%3ADocuments';
    const folderUri =
        '$treeUri/document/primary%3ADocuments%2F.Sovereign_GGUFs';
    const qwenUri = '$folderUri/Qwen3.5-0.8B-Q4_K_M.gguf';
    const qwenSha =
        'bd258782e35f7f458f8aced1adc053e6e92e89bc735ba3be89d38a06121dc517';
    const qwenSizeBytes = 530 * 1024 * 1024;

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
          'bytes': qwenSizeBytes,
          'verified_at': '2026-12-06T12:00:00Z',
        },
      ],
    });

    setUp(() {
      setMockPrefsValues({
        SharedGgufStoreService.keyTreeUri: treeUri,
        SharedGgufStoreService.keySetup: true,
      });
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
              'folderDocId': 'primary:Documents/.Sovereign_GGUFs',
            };
          case 'listStoreFiles':
            return [
              {
                'name': 'Qwen3.5-0.8B-Q4_K_M.gguf',
                'uri': qwenUri,
                'sizeBytes': qwenSizeBytes,
                'lastModified': 1780000000000,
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
          case 'sha256File':
            return qwenSha;
          default:
            return null;
        }
      });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('queryStatus: scanned shared file is downloaded', () async {
      final status = await GgufModelDownloader().queryStatus('qwen35_08b');
      expect(status.state, ModelDownloadState.downloaded);
    });

    test('queryStatus: catalog model absent from the scan is notDownloaded',
        () async {
      final status = await GgufModelDownloader().queryStatus('gemma3_270m');
      expect(status.state, ModelDownloadState.notDownloaded);
    });
  });
}
