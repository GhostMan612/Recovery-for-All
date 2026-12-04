// test/gguf_download_cancel_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Widget tests for M16: GGUF model downloads can be cancelled from the
// download UI in both screens, and leaving a screen cancels too. The
// download itself is driven against a fake HTTP client that serves chunks
// only when the test releases them, so no bytes ever leave the machine:
// the real service cancel path (isCancelled checked per chunk, partial
// `.tmp` deleted, client closed) is exercised end to end without a
// network round-trip. `package:http` builds its client from `HttpClient()`,
// which consults `HttpOverrides.current` at construction time, so the
// override must be installed in the zone the download runs in —
// `HttpOverrides.runWithHttpOverrides` around the test body, not the
// process-wide `global` setter (the global setter did not take effect
// inside the flutter_test zone: the download hung on a real connect and
// each test burned its whole 10-minute timeout). The fake below is the
// seam the service already has — no service change was needed for the
// test either.

import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:recovery_for_all/core/providers.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/screens/chatbot_screen.dart';
import 'package:recovery_for_all/screens/settings_screen.dart';
import 'package:recovery_for_all/services/recovery_pet_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
    SharedPreferences.setMockInitialValues({});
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
    // dies with the test either way.
    unawaited(chunks.close());
    await db.close();
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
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

  File tmpFile() =>
      File('${tempDir.path}/gguf_models/gemma3_270m.gguf.tmp');
  File finalFile() => File('${tempDir.path}/gguf_models/gemma3_270m.gguf');

  group('GGUF download cancel (M16)', () {
    testWidgets('ChatbotScreen Cancel stops the download and deletes the partial file',
        (tester) async {
      await HttpOverrides.runWithHttpOverrides(() async {
        tester.view.physicalSize = const Size(800, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        const chunkSize = 1024;

        await tester.pumpWidget(MaterialApp(home: ChatbotScreen(database: db)));

        // The one-time offline-AI prompt appears once the tier check lands.
        await pumpUntil(
            tester, () => find.text('Download 253 MB').evaluate().isNotEmpty);
        expect(find.text('Download 253 MB'), findsOneWidget);

        await tester.tap(find.text('Download 253 MB'));
        await tester.pump();

        // First chunk lands: the download is genuinely in flight (33% of
        // 3 chunks) and offers Cancel. The progress update needs its own
        // pump cycle after the chunk is released — asserting it on the
        // same pump that shows Cancel races the download future.
        chunks.add(List<int>.filled(chunkSize, 0));
        await pumpUntil(tester,
            () => find.text('33% — keep app open').evaluate().isNotEmpty);
        expect(find.text('Cancel download'), findsOneWidget);
        expect(find.text('33% — keep app open'), findsOneWidget);
        expect(find.byType(LinearProgressIndicator), findsOneWidget);

        await tester.tap(find.text('Cancel download'));
        await tester.pump();
        expect(find.text('Cancelling…'), findsOneWidget);

        // The next chunk is what lets the service notice the flag.
        chunks.add(List<int>.filled(chunkSize, 0));
        await pumpUntil(tester,
            () => find.text('Download cancelled').evaluate().isNotEmpty);

        expect(find.text('Cancel download'), findsNothing);
        expect(find.text('Download cancelled'), findsOneWidget);
        expect(find.byType(LinearProgressIndicator), findsNothing);
        expect(tester.takeException(), isNull);

        // The partial file is gone and nothing was promoted.
        expect(tmpFile().existsSync(), isFalse);
        expect(finalFile().existsSync(), isFalse);
      }, fakeDownload(chunkSize: 1024));
    });

    testWidgets('SettingsScreen Cancel stops the download and reports it',
        (tester) async {
      await HttpOverrides.runWithHttpOverrides(() async {
        const chunkSize = 1024;

        // Deeper chat must be enabled for the model list to render.
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('gguf_enabled_v1', true);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [databaseProvider.overrideWithValue(db)],
            child: MaterialApp(home: SettingsScreen(database: db)),
          ),
        );
        await tester.pumpAndSettle();

        final gemmaTile = find.widgetWithText(ListTile, 'Gemma 3 270M');
        await tester.ensureVisible(gemmaTile);
        await tester.pumpAndSettle();
        expect(gemmaTile, findsOneWidget);
        final gemmaDownload = find.descendant(
          of: gemmaTile,
          matching: find.widgetWithIcon(IconButton, Icons.download),
        );
        expect(gemmaDownload, findsOneWidget);
        await tester.tap(gemmaDownload);
        await tester.pump();

        // First chunk lands: the download is in flight and offers Cancel.
        chunks.add(List<int>.filled(chunkSize, 0));
        await pumpUntil(tester,
            () => find.text('Cancel download').evaluate().isNotEmpty);
        expect(find.text('Cancel download'), findsOneWidget);

        await tester.ensureVisible(find.text('Cancel download'));
        await tester.pump();
        await tester.tap(find.text('Cancel download'));
        await tester.pump();
        expect(find.text('Cancelling…'), findsOneWidget);

        // The next chunk is what lets the service notice the flag.
        chunks.add(List<int>.filled(chunkSize, 0));
        await pumpUntil(tester,
            () => find.text('Download cancelled.').evaluate().isNotEmpty);

        expect(find.text('Cancel download'), findsNothing);
        expect(find.text('Download cancelled.'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // The partial file is gone and nothing was promoted.
        expect(tmpFile().existsSync(), isFalse);
        expect(finalFile().existsSync(), isFalse);
      }, fakeDownload(chunkSize: 1024));
    });
  });
}
