// test/gguf_download_cancel_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Tests for M16: GGUF model downloads can be cancelled.
//
// Split across two levels on purpose:
//
// - Host tests (`test`, real async zone) prove the cancel itself: they
//   call `GgufModelService.downloadModel` with an `isCancelled` callback
//   against a fake HTTP client that serves chunks only when the test
//   releases them, so no bytes ever leave the machine. The real service
//   cancel path (isCancelled checked per chunk, partial `.tmp` deleted,
//   client closed) is exercised end to end.
// - Widget tests prove the UI wiring only: the Cancel button appears
//   while a download is in flight, and tapping it flips the button to a
//   disabled `Cancelling…`. They deliberately do NOT wait for the
//   download to finish — a widget test runs in a fake-async zone where
//   an awaited real I/O completion can stall (see the same note in
//   test/resource_viewer/pdf_acquirer_test.dart), and `downloadModel`
//   does real async filesystem I/O before it ever reaches the network.
//   Driving the full download from a widget test hung each test for its
//   whole 10-minute timeout; the host test is the proof, the widget
//   tests pin the buttons.
//
// The fake HTTP client is the seam the service already has:
// `package:http` builds its client from `HttpClient()`, which consults
// `HttpOverrides.current` at construction time, so the override is
// installed with `HttpOverrides.runWithHttpOverrides` around the code
// that creates the client. No service change was needed for the tests.

import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:recovery_for_all/core/providers.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/screens/chatbot_screen.dart';
import 'package:recovery_for_all/screens/settings_screen.dart';
import 'package:recovery_for_all/services/gguf_model_service.dart';
import 'package:recovery_for_all/services/heavy_op_guard.dart';
import 'package:recovery_for_all/services/recovery_pet_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'prefs_test_helper.dart';

class _FakePathProviderPlatform extends PathProviderPlatform {
  final String basePath;
  _FakePathProviderPlatform(this.basePath);

  @override
  Future<String?> getApplicationDocumentsPath() async => basePath;
}

/// A [HttpHeaders] that accepts writes and answers nothing.
///
/// `package:http`'s IOClient reads `response.headers` back into a map, so
/// the fake response must answer `forEach`; nothing else is ever touched.
class _FakeHttpHeaders implements HttpHeaders {
  final Map<String, List<String>> _values = {};

  @override
  void forEach(void Function(String name, List<String> values) action) {
    _values.forEach(action);
  }

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    _values[name] =
        value is List ? value.map((v) => '$v').toList() : ['$value'];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// An [HttpClientResponse] whose body is a test-controlled chunk stream.
///
/// Extends [Stream] so `package:http` can consume it as the response body;
/// the service under test reads it with `await for`, exactly as on device.
class _FakeHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  final StreamController<List<int>> _chunks;
  final int totalBytes;

  _FakeHttpClientResponse(this._chunks, {required this.totalBytes});

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) =>
      _chunks.stream.listen(
        onData,
        onError: onError,
        onDone: onDone,
        cancelOnError: cancelOnError,
      );

  @override
  int get statusCode => HttpStatus.ok;

  @override
  int get contentLength => totalBytes;

  @override
  HttpHeaders get headers => _FakeHttpHeaders();

  @override
  bool get isRedirect => false;

  @override
  bool get persistentConnection => false;

  @override
  String get reasonPhrase => 'OK';

  @override
  List<RedirectInfo> get redirects => const [];

  @override
  List<Cookie> get cookies => const [];

  @override
  HttpConnectionInfo? get connectionInfo => null;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// An [HttpClientRequest] that discards the request body and answers with
/// the canned response. IOClient drives it through `addStream` + `close`
/// (`Stream.pipe`), and sets the redirect/content-length properties.
class _FakeHttpClientRequest implements HttpClientRequest {
  final _FakeHttpClientResponse _response;

  _FakeHttpClientRequest(this._response);

  @override
  HttpHeaders get headers => _FakeHttpHeaders();

  @override
  List<Cookie> get cookies => const [];

  @override
  set followRedirects(bool value) {}

  @override
  set maxRedirects(int value) {}

  @override
  set contentLength(int value) {}

  @override
  set persistentConnection(bool value) {}

  @override
  void add(List<int> data) {}

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    // The request body (empty for a model GET) is drained and discarded.
    await for (final _ in stream) {}
  }

  @override
  Future<HttpClientResponse> close() async => _response;

  @override
  void abort([Object? exception, StackTrace? stackTrace]) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClient implements HttpClient {
  final _FakeHttpClientResponse _response;

  _FakeHttpClient(this._response);

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _FakeHttpClientRequest(_response);

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpOverrides extends HttpOverrides {
  final HttpClient _client;
  _FakeHttpOverrides(this._client);

  @override
  HttpClient createHttpClient(SecurityContext? context) => _client;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late RecoveryDatabase db;
  late StreamController<List<int>> chunks;

  setUp(() async {
    setMockPrefsValues({});
    FlutterSecureStoragePlatform.instance = TestFlutterSecureStoragePlatform({});
    tempDir = await Directory.systemTemp.createTemp('gguf_cancel_test');
    PathProviderPlatform.instance = _FakePathProviderPlatform(tempDir.path);
    db = RecoveryDatabase.forTesting(NativeDatabase.memory());
    RecoveryPetService.bindDatabase(db);
    chunks = StreamController<List<int>>();
  });

  tearDown(() async {
    // Never awaited: if the download never subscribed to the chunk stream,
    // the released chunks sit buffered with no listener and `close()` waits
    // for them to be delivered forever. The controller is test-local and
    // dies with the test either way. The temp dir goes through the sync
    // form for the same fake-async reason (see the file header).
    // Some tests close the controller themselves once the download has
    // consumed every chunk; closing twice is a no-op here.
    if (!chunks.isClosed) unawaited(chunks.close());
    await db.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    // X-M2: the widget tests deliberately orphan their download (see the
    // file header — the transfer is left awaiting a chunk the fake never
    // sends, and its completion I/O stalls in the fake-async zone), so it
    // never releases the shared guard slot on its own. Drop the slot here
    // or the next test's download is refused as "already in progress".
    HeavyOpGuard.shared.resetForTesting();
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

  /// The fake download is 3 chunks of [chunkSize]; the test releases them
  /// one at a time around the Cancel tap.
  HttpOverrides fakeDownload({required int chunkSize}) =>
      _FakeHttpOverrides(
        _FakeHttpClient(
          _FakeHttpClientResponse(chunks, totalBytes: chunkSize * 3),
        ),
      );

  File tmpFileFor(String modelId) =>
      File('${tempDir.path}/gguf_models/$modelId.gguf.tmp');
  File finalFileFor(String modelId) =>
      File('${tempDir.path}/gguf_models/$modelId.gguf');

  File tmpFile() => tmpFileFor('gemma3_270m');
  File finalFile() => finalFileFor('gemma3_270m');

  /// A test-only catalog model whose digest is the digest of the bytes the
  /// fake serves, so the accept path of `downloadModel` can be exercised
  /// end to end (QA-A2). Registered via
  /// [GgufModelService.testCatalogOverride]; the pinned catalog digests are
  /// the real Hugging Face files, which no fake can preimage.
  GgufModelInfo qaShaTestModel(String sha256Hex) => GgufModelInfo(
        id: 'qa_sha_test',
        name: 'QA SHA test model',
        description: 'Test-only model for the SHA-256 verification tests.',
        downloadUrl: 'https://example.invalid/qa-sha-test.gguf',
        fileSizeBytes: 3072,
        minTier: DeviceTier.low,
        contextWindow: 1024,
        quantization: 'Q4_K_M',
        sha256Hex: sha256Hex,
      );

  /// Serves [payload] in [chunkSize] chunks and then closes the stream, so
  /// a download started before this call runs to completion.
  Future<void> servePayload(List<int> payload, int chunkSize) async {
    for (var i = 0; i < payload.length; i += chunkSize) {
      final end =
          (i + chunkSize > payload.length) ? payload.length : i + chunkSize;
      chunks.add(payload.sublist(i, end));
    }
    await chunks.close();
  }

  group('GGUF download cancel (M16)', () {
    test('service: downloadModel stops on isCancelled and deletes the partial file',
        () async {
      const chunkSize = 1024;
      await HttpOverrides.runWithHttpOverrides(() async {
        final model = GgufModelService.catalog
            .firstWhere((m) => m.id == 'gemma3_270m');

        // Sanity first: the seam itself answers before the service is
        // involved. A failure here means the fake never intercepted, not
        // that cancel is broken.
        final probe = http.Client();
        final probeResponse = await probe
            .send(http.Request('GET', Uri.parse(model.downloadUrl)))
            .timeout(const Duration(seconds: 10));
        expect(probeResponse.statusCode, HttpStatus.ok);
        expect(probeResponse.contentLength, chunkSize * 3);
        probe.close();

        var cancelled = false;
        final seen = <(int, int)>[];
        final download = GgufModelService().downloadModel(
          model,
          onProgress: (done, total) => seen.add((done, total)),
          isCancelled: () => cancelled,
        );

        // First chunk lands: the download is genuinely in flight (33% of
        // 3 chunks) before anything is cancelled.
        chunks.add(List<int>.filled(chunkSize, 0));
        final end = DateTime.now().add(const Duration(seconds: 10));
        while (seen.isEmpty && DateTime.now().isBefore(end)) {
          await Future.delayed(const Duration(milliseconds: 50));
        }
        expect(seen, isNotEmpty);
        expect(seen.last, (chunkSize, chunkSize * 3));

        // The next chunk is what lets the service notice the flag.
        cancelled = true;
        chunks.add(List<int>.filled(chunkSize, 0));
        final ok = await download.timeout(const Duration(seconds: 30));
        expect(ok, isFalse);
        expect(GgufModelService.lastDownloadError, contains('cancelled'));

        // The partial file is gone and nothing was promoted.
        expect(tmpFile().existsSync(), isFalse);
        expect(finalFile().existsSync(), isFalse);
      }, fakeDownload(chunkSize: chunkSize));
    });

    testWidgets('ChatbotScreen Cancel button appears while downloading and shows Cancelling on tap',
        (tester) async {
      await HttpOverrides.runWithHttpOverrides(() async {
        tester.view.physicalSize = const Size(800, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        await tester.pumpWidget(MaterialApp(home: ChatbotScreen(database: db)));

        // The one-time offline-AI prompt appears once the tier check lands.
        await pumpUntil(
            tester, () => find.text('Download 253 MB').evaluate().isNotEmpty);
        expect(find.text('Download 253 MB'), findsOneWidget);

        await tester.tap(find.text('Download 253 MB'));
        await tester.pump();
        await pumpUntil(tester,
            () => find.text('Cancel download').evaluate().isNotEmpty);
        expect(find.text('Cancel download'), findsOneWidget);

        await tester.tap(find.text('Cancel download'));
        await tester.pump();
        expect(find.text('Cancelling…'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }, fakeDownload(chunkSize: 1024));
    });

    testWidgets('SettingsScreen Cancel button appears while downloading and shows Cancelling on tap',
        (tester) async {
      await HttpOverrides.runWithHttpOverrides(() async {
        // Deeper chat must be enabled for the model list to render.
        final prefs = SharedPreferencesAsync();
        await prefs.setBool('gguf_enabled_v1', true);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [databaseProvider.overrideWithValue(db)],
            child: MaterialApp(home: SettingsScreen(database: db)),
          ),
        );
        // Bounded pump, NOT pumpAndSettle (P16): SettingsScreen mounts
        // AppScreenLoader while the profile read finishes, and its
        // pulse/shimmer repeat forever.
        await pumpUntil(
          tester,
          () => find
              .widgetWithText(ListTile, 'Gemma 3 270M')
              .evaluate()
              .isNotEmpty,
        );

        final gemmaTile = find.widgetWithText(ListTile, 'Gemma 3 270M');
        await tester.ensureVisible(gemmaTile);
        // Loader is gone by now; only the scroll needs frames.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(gemmaTile, findsOneWidget);
        final gemmaDownload = find.descendant(
          of: gemmaTile,
          matching: find.widgetWithIcon(IconButton, Icons.download),
        );
        expect(gemmaDownload, findsOneWidget);
        await tester.tap(gemmaDownload);
        await tester.pump();
        await pumpUntil(tester,
            () => find.text('Cancel download').evaluate().isNotEmpty);
        expect(find.text('Cancel download'), findsOneWidget);

        await tester.ensureVisible(find.text('Cancel download'));
        await tester.pump();
        await tester.tap(find.text('Cancel download'));
        await tester.pump();
        expect(find.text('Cancelling…'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }, fakeDownload(chunkSize: 1024));
    });
  });

  group('GGUF download SHA-256 verification (QA-A2)', () {
    test('service: downloadModel accepts a matching digest and promotes the file',
        () async {
      // Before QA-A2 no test ever completed a download: the only
      // `downloadModel` caller cancelled mid-flight, so the SHA branch at
      // the end of `downloadAndVerifyToTemp` never ran.
      const chunkSize = 1024;
      final payload = List<int>.filled(chunkSize * 3, 0x5A);
      final model = qaShaTestModel(sha256.convert(payload).toString());
      GgufModelService.testCatalogOverride = [model];
      try {
        await HttpOverrides.runWithHttpOverrides(() async {
          final download = GgufModelService().downloadModel(model);
          await servePayload(payload, chunkSize);
          final ok = await download.timeout(const Duration(seconds: 30));
          expect(ok, isTrue);
          expect(GgufModelService.lastDownloadError, isNull);

          // Accepted AND renamed: the tmp is gone, the final file holds
          // exactly the served bytes.
          expect(tmpFileFor(model.id).existsSync(), isFalse);
          final finalF = finalFileFor(model.id);
          expect(finalF.existsSync(), isTrue);
          expect(await finalF.readAsBytes(), payload);
        }, fakeDownload(chunkSize: chunkSize));
      } finally {
        GgufModelService.resetTestCatalogOverride();
      }
    });

    test('service: downloadModel rejects a mismatched digest, deletes the tmp, reports the SHA error',
        () async {
      // The fake serves zeros; the pinned gemma3_270m digest is the real
      // Hugging Face file, so the digests cannot match.
      const chunkSize = 1024;
      await HttpOverrides.runWithHttpOverrides(() async {
        final model = GgufModelService.catalog
            .firstWhere((m) => m.id == 'gemma3_270m');
        final download = GgufModelService().downloadModel(model);
        await servePayload(List<int>.filled(chunkSize * 3, 0), chunkSize);
        final ok = await download.timeout(const Duration(seconds: 30));

        // `downloadModel` reports failure as false (with `lastDownloadError`
        // set) instead of throwing; the throw itself is asserted on
        // `downloadAndVerifyToTemp` below.
        expect(ok, isFalse);
        expect(GgufModelService.lastDownloadError,
            contains('SHA-256 verification failed'));

        // The corrupt tmp is deleted and nothing was promoted.
        expect(tmpFile().existsSync(), isFalse);
        expect(finalFile().existsSync(), isFalse);
      }, fakeDownload(chunkSize: chunkSize));
    });

    test('service: downloadAndVerifyToTemp throws on a mismatched digest',
        () async {
      const chunkSize = 1024;
      await HttpOverrides.runWithHttpOverrides(() async {
        final model = GgufModelService.catalog
            .firstWhere((m) => m.id == 'gemma3_270m');
        final tmp = tmpFile();
        // `downloadAndVerifyToTemp` takes the tmp file as given: the
        // caller owns the destination, so the parent dir must exist
        // (`downloadModel` creates it via `_modelDir`).
        await tmp.parent.create(recursive: true);
        final attempt =
            GgufModelService().downloadAndVerifyToTemp(model, tmp);
        await servePayload(List<int>.filled(chunkSize * 3, 0), chunkSize);
        await expectLater(
          attempt,
          throwsA(isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('SHA-256 verification failed'),
          )),
        );
        expect(tmp.existsSync(), isFalse);
      }, fakeDownload(chunkSize: chunkSize));
    });
  });
}
