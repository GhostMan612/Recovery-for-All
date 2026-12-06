// test/heavy_op_guard_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Tests for P1 (X-M1) + P2 (X-M2): the single-slot HeavyOpGuard, the GGUF
// download/inference routing through it, and the inference service's
// load/generate guards.
//
// NOT covered here, and why:
//
// - The P1 plan's literal test — "generate() returns non-null after
//   loadModel on a fake model path" — cannot run on host. loadModel
//   resolves the model through GgufModelService.getModelPath, which requires
//   a catalog id whose file SHA-256 matches the pinned digest, and the native
//   llama constructor rejects a fake GGUF file anyway. A non-null generate
//   needs a real model file on a real device, so that assertion is the
//   device-gated Moto G end-to-end (Glenn-side).
//
// - A widget test for the chatbot's load-failure notice was attempted and
//   removed: _sendMessage's lazy-load path does real filesystem IO
//   (model-dir create + file stat in getModelFileModified, then getModelPath)
//   which stalls in a widget test's fake-async zone — the same law the M16
//   note in gguf_download_cancel_test.dart documents for downloadModel.
//   Diagnosed, not assumed: the tap does send the message (the user bubble
//   renders), but the chain never reaches loadModel's debugPrint — no
//   notice, no exception — and neither a 2 s runAsync real-time window nor
//   100 pumps unstick it. Seaming it out would take two test-only hooks in
//   production code for a branch the device end-to-end covers anyway, so
//   the notice is verified on device, not here. The branch condition
//   itself (loadModel returning false for a missing file) IS covered below
//   and by the existing fail-safe contract in gguf_services_test.dart.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:recovery_for_all/services/gguf_inference_service.dart';
import 'package:recovery_for_all/services/gguf_model_service.dart';
import 'package:recovery_for_all/services/heavy_op_guard.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePathProviderPlatform extends PathProviderPlatform {
  final String basePath;
  _FakePathProviderPlatform(this.basePath);

  @override
  Future<String?> getApplicationDocumentsPath() async => basePath;
}

/// Forces direct connections: the local test server must not be routed
/// through any proxy the environment sets. Only the proxy is overridden —
/// unlike the M16 fakes, real loopback HTTP is used so the download runs
/// its genuine socket path.
class _DirectHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    client.findProxy = (uri) => 'DIRECT';
    return client;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'gguf_enabled_v1': true,
      'gguf_selected_model_v1': 'gemma3_270m',
    });
    tempDir = await Directory.systemTemp.createTemp('gguf_guard_test');
    PathProviderPlatform.instance = _FakePathProviderPlatform(tempDir.path);
    await GgufInferenceService.unload();
  });

  tearDown(() async {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  Future<List<FileSystemEntity>> modelDirFiles() async {
    final dir = Directory('${tempDir.path}/gguf_models');
    if (!await dir.exists()) return [];
    return dir.list().toList();
  }

  group('HeavyOpGuard contract', () {
    test('second concurrent caller is rejected with both owners named',
        () async {
      final guard = HeavyOpGuard();
      final started = Completer<void>();
      final release = Completer<void>();
      final first = guard.runExclusive('gguf-download', (_) async {
        started.complete();
        await release.future;
        return 1;
      });
      await started.future;
      expect(guard.isBusy, isTrue);
      expect(guard.currentOwner, 'gguf-download');

      await expectLater(
        guard.runExclusive('gguf-inference', (_) async => 2),
        throwsA(
          isA<HeavyOpBusyException>()
              .having((e) => e.currentOwner, 'currentOwner', 'gguf-download')
              .having(
                (e) => e.attemptedOwner,
                'attemptedOwner',
                'gguf-inference',
              ),
        ),
      );

      release.complete();
      expect(await first, 1);
      expect(guard.isBusy, isFalse);
      expect(guard.currentOwner, isNull);
      // The slot is free again: the next caller runs.
      expect(await guard.runExclusive('gguf-inference', (_) async => 2), 2);
    });

    test('slot is released when the body throws', () async {
      final guard = HeavyOpGuard();
      await expectLater(
        guard.runExclusive('x', (_) async => throw StateError('boom')),
        throwsStateError,
      );
      expect(guard.isBusy, isFalse);
    });

    test('resetForTesting drops a held slot; orphan finally cannot clear '
        'a later claim', () async {
      final guard = HeavyOpGuard();
      final started = Completer<void>();
      final release = Completer<void>();
      final orphan = guard.runExclusive('gguf-download', (_) async {
        started.complete();
        await release.future;
        return 'orphan';
      });
      await started.future;
      expect(guard.isBusy, isTrue);

      guard.resetForTesting();
      expect(guard.isBusy, isFalse);
      expect(await guard.runExclusive('gguf-download', (_) async => 2), 2);

      // The orphan drains after the replacement finished: its identity-
      // checked finally must not disturb the (now free) slot, and the
      // orphan itself still completes normally.
      release.complete();
      expect(await orphan, 'orphan');
      expect(guard.isBusy, isFalse);
    });

    test('cancelCurrent cancels the in-flight token', () async {
      final guard = HeavyOpGuard();
      var sawCancel = false;
      final done = guard.runExclusive('pdf-acquire', (token) async {
        await token.whenCancelled;
        sawCancel = true;
      });
      guard.cancelCurrent();
      await done;
      expect(sawCancel, isTrue);
      expect(guard.isBusy, isFalse);
    });

    test('a cancelled stealable slot can be taken over', () async {
      final guard = HeavyOpGuard();
      final started = Completer<void>();
      final release = Completer<void>();
      final first = guard.runExclusive('pdf-acquire', (_) async {
        started.complete();
        await release.future;
        return 'first';
      }, stealableWhenCancelled: true);
      await started.future;
      guard.cancelCurrent();
      expect(
        await guard.runExclusive('pdf-acquire', (_) async => 'second'),
        'second',
      );
      release.complete();
      expect(await first, 'first');
      expect(guard.isBusy, isFalse);
    });

    test('a cancelled non-stealable slot still rejects', () async {
      final guard = HeavyOpGuard();
      final started = Completer<void>();
      final release = Completer<void>();
      final first = guard.runExclusive('gguf-download', (_) async {
        started.complete();
        await release.future;
        return 'first';
      });
      await started.future;
      guard.cancelCurrent();
      await expectLater(
        guard.runExclusive('gguf-download', (_) async => 'second'),
        throwsA(isA<HeavyOpBusyException>()),
      );
      release.complete();
      expect(await first, 'first');
      expect(guard.isBusy, isFalse);
    });
  });

  group('GGUF download single-slot (X-M2)', () {
    test('two concurrent downloads: second is rejected, one .tmp writer',
        () async {
      final catalogModel = GgufModelService.catalog
          .firstWhere((m) => m.id == 'gemma3_270m');
      // 128 KB chunks, chunked transfer (no Content-Length): dart:io's
      // HttpResponse buffers small writes until close — a 1 KB first
      // chunk never reaches the client while the download is in flight,
      // so no progress callback fires (probe-verified with the SDK's
      // dart binary). 128 KB flushes immediately.
      const chunkSize = 128 * 1024;
      final releaseSecondChunk = Completer<void>();
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) async {
        final response = request.response;
        response.add(List<int>.filled(chunkSize, 0));
        await response.flush();
        await releaseSecondChunk.future;
        response.add(List<int>.filled(chunkSize, 0));
        await response.flush();
        await response.close();
      });
      // Same catalog id + pinned SHA (so the service accepts the call),
      // but the bytes come from the local server, never Hugging Face.
      final localModel = GgufModelInfo(
        id: catalogModel.id,
        name: catalogModel.name,
        description: catalogModel.description,
        downloadUrl:
            'http://127.0.0.1:${server.port}/gemma3_270m.gguf',
        fileSizeBytes: catalogModel.fileSizeBytes,
        minTier: catalogModel.minTier,
        contextWindow: catalogModel.contextWindow,
        quantization: catalogModel.quantization,
        sha256Hex: catalogModel.sha256Hex,
      );

      var cancelled = false;
      final seen = <(int, int)>[];
      await HttpOverrides.runWithHttpOverrides(() async {
        final first = GgufModelService().downloadModel(
          localModel,
          onProgress: (done, total) => seen.add((done, total)),
          isCancelled: () => cancelled,
        );

        // First chunk lands: the download is genuinely in flight before
        // the second call starts.
        final end = DateTime.now().add(const Duration(seconds: 10));
        while (seen.isEmpty && DateTime.now().isBefore(end)) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
        expect(seen, isNotEmpty);

        // Exactly one .tmp writer exists while the first transfer runs.
        final tmpFiles = (await modelDirFiles())
            .where((f) => f.path.endsWith('.gguf.tmp'))
            .toList();
        expect(tmpFiles, hasLength(1));

        final second = await GgufModelService().downloadModel(localModel);
        expect(second, isFalse);
        expect(
          GgufModelService.lastDownloadError,
          contains('already in progress'),
        );
        expect(
          GgufModelService.lastDownloadError,
          contains('gguf-download'),
        );

        // Still one writer: the rejected call never opened the .tmp path.
        final tmpAfter = (await modelDirFiles())
            .where((f) => f.path.endsWith('.gguf.tmp'))
            .toList();
        expect(tmpAfter, hasLength(1));

        cancelled = true;
        releaseSecondChunk.complete();
        expect(await first.timeout(const Duration(seconds: 30)), isFalse);
        expect(GgufModelService.lastDownloadError, contains('cancelled'));
        expect(
          (await modelDirFiles())
              .where((f) => f.path.endsWith('.gguf.tmp'))
              .toList(),
          isEmpty,
        );
      }, _DirectHttpOverrides());
    });
  });

  group('GgufInferenceService load/generate guards (X-M1/X-M2)', () {
    test('generate logs not-loaded distinctly from a generation failure',
        () async {
      final lines = <String>[];
      final previous = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) {
        if (message != null) lines.add(message);
      };
      addTearDown(() => debugPrint = previous);

      expect(
        await GgufInferenceService.generate('User: hi\nAssistant:'),
        isNull,
      );
      expect(lines, contains(contains('no model loaded')));
      expect(lines, isNot(contains(contains('generation failed'))));
    });

    test('concurrent loadModel calls for a missing model share one attempt',
        () async {
      final results = await Future.wait([
        GgufInferenceService.loadModel('definitely_missing'),
        GgufInferenceService.loadModel('definitely_missing'),
      ]);
      expect(results, [false, false]);
      expect(GgufInferenceService.isLoaded, isFalse);
      expect(GgufInferenceService.loadedModelId, isNull);
    });

    test('unload reports success when idle', () async {
      expect(await GgufInferenceService.unload(), isTrue);
      expect(GgufInferenceService.isLoaded, isFalse);
    });
  });
}
