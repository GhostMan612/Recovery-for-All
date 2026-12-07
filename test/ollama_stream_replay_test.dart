// test/ollama_stream_replay_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================
//
// Q4 replay fixtures for `OllamaService.chatStream` (B-M5).
//
// The recorded stream lives in `test/fixtures/ollama_chat_stream.ndjson`
// (NDJSON shape, multi-byte UTF-8 line, blank keep-alive line, non-JSON
// line, empty-content line). It is replayed through the existing
// fake-client pattern: `package:http` builds its client from
// `HttpClient()`, which consults `HttpOverrides.current` at construction
// time, so the override is installed with
// `HttpOverrides.runWithHttpOverrides` around the code that creates the
// client — the same seam `test/gguf_download_cancel_test.dart` uses. No
// live model is ever in the loop, and no socket is ever bound.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:recovery_for_all/core/privacy/privacy_capability.dart';
import 'package:recovery_for_all/services/ollama_service.dart';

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
/// The test releases chunks one at a time, so chunk boundaries — including
/// a split inside a multi-byte UTF-8 sequence — are under test control.
class _FakeHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  final StreamController<List<int>> _chunks;
  @override
  final int statusCode;
  final int totalBytes;

  _FakeHttpClientResponse(
    this._chunks, {
    this.statusCode = HttpStatus.ok,
    required this.totalBytes,
  });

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
  int get contentLength => totalBytes;

  @override
  HttpHeaders get headers => _FakeHttpHeaders();

  @override
  bool get isRedirect => false;

  @override
  bool get persistentConnection => false;

  @override
  String get reasonPhrase => statusCode == HttpStatus.ok ? 'OK' : 'Error';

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
/// the canned response. IOClient drives it through `addStream` + `close`.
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

  late StreamController<List<int>> chunks;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    PrivacyCapabilityService.resetForTesting();
    await PrivacyCapabilityService.setConsent(
      PrivacyCapability.ollamaBridge,
      ConsentState.granted,
    );
    chunks = StreamController<List<int>>();
  });

  tearDown(() {
    // Never awaited: if the stream never subscribed, buffered chunks sit
    // with no listener and `close()` waits forever. The controller is
    // test-local and dies with the test either way.
    unawaited(chunks.close());
    PrivacyCapabilityService.resetForTesting();
  });

  /// The recorded NDJSON fixture, as raw bytes.
  Future<List<int>> fixtureBytes() async =>
      File('test/fixtures/ollama_chat_stream.ndjson').readAsBytes();

  /// The content deltas the fixture must replay to, in order — one stream
  /// event per NDJSON line (chatStream yields each delta as it arrives).
  const expectedDeltas = [
    "Hi, I'm here. ",
    "Let's take it one day at a time — café ☕.",
    "You don't have to do this alone.",
    "Call your sponsor if the urge grows.",
  ];

  OllamaService service() =>
      OllamaService(baseUrl: 'http://127.0.0.1:11434');

  group('Ollama chatStream replay (Q4)', () {
    test('recorded NDJSON replays to the ordered content deltas', () async {
      final bytes = await fixtureBytes();
      final overrides = _FakeHttpOverrides(
        _FakeHttpClient(
          _FakeHttpClientResponse(chunks, totalBytes: bytes.length),
        ),
      );
      final future = HttpOverrides.runWithHttpOverrides(
        () async => service()
            .chatStream([
              {'role': 'user', 'content': 'I feel like using again.'}
            ])
            .toList(),
        overrides,
      );
      // One chunk per line: the parser must reassemble the stream.
      var start = 0;
      for (var i = 0; i < bytes.length; i++) {
        if (bytes[i] == 0x0A) {
          chunks.add(bytes.sublist(start, i + 1));
          start = i + 1;
        }
      }
      if (start < bytes.length) chunks.add(bytes.sublist(start));
      await chunks.close();

      expect(await future, expectedDeltas);
    });

    test('split multi-byte UTF-8 across chunks decodes intact', () async {
      final bytes = await fixtureBytes();
      // Find the ☕ (U+2615, UTF-8 E2 98 95) and split between its first
      // and second byte: a decoder that treats each chunk as a complete
      // string mangles it into U+FFFD; `utf8.decoder` must not.
      final coffee = utf8.encode('☕');
      var splitAt = -1;
      for (var i = 0; i + 2 < bytes.length; i++) {
        if (bytes[i] == coffee[0] &&
            bytes[i + 1] == coffee[1] &&
            bytes[i + 2] == coffee[2]) {
          splitAt = i + 1;
          break;
        }
      }
      expect(splitAt, greaterThan(0),
          reason: 'fixture must contain a multi-byte char to split');

      final overrides = _FakeHttpOverrides(
        _FakeHttpClient(
          _FakeHttpClientResponse(chunks, totalBytes: bytes.length),
        ),
      );
      final future = HttpOverrides.runWithHttpOverrides(
        () async => service()
            .chatStream([
              {'role': 'user', 'content': 'I feel like using again.'}
            ])
            .toList(),
        overrides,
      );
      chunks.add(bytes.sublist(0, 7));
      chunks.add(bytes.sublist(7, splitAt));
      chunks.add(bytes.sublist(splitAt, splitAt + 5));
      chunks.add(bytes.sublist(splitAt + 5));
      await chunks.close();

      expect(await future, expectedDeltas);
    });

    test('keep-alive blank line and non-JSON line are skipped, not fatal',
        () async {
      final bytes = await fixtureBytes();
      // Sanity: the fixture really contains both edge shapes, so this
      // test pins the parser rather than a fixture that never exercises it.
      final text = utf8.decode(bytes);
      expect(text, contains('\n\n'),
          reason: 'fixture must contain a blank keep-alive line');
      expect(text, contains('not json at all'),
          reason: 'fixture must contain a non-JSON line');

      final overrides = _FakeHttpOverrides(
        _FakeHttpClient(
          _FakeHttpClientResponse(chunks, totalBytes: bytes.length),
        ),
      );

      // Capture debugPrint: the malformed line must be a LOGGED skip, not
      // a silent swallow (Q4 replaced the bare `catch (_){}`).
      final logged = <String>[];
      final previousDebugPrint = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) {
        if (message != null) logged.add(message);
      };
      try {
        final future = HttpOverrides.runWithHttpOverrides(
          () async => service()
              .chatStream([
                {'role': 'user', 'content': 'I feel like using again.'}
              ])
              .toList(),
          overrides,
        );
        chunks.add(bytes);
        await chunks.close();
        expect(await future, expectedDeltas);
      } finally {
        debugPrint = previousDebugPrint;
      }
      expect(
        logged.any((m) => m.contains('skipping malformed stream line')),
        isTrue,
        reason: 'the non-JSON line must be logged, not swallowed silently',
      );
    });

    test('clean mid-stream disconnect yields the tokens received so far',
        () async {
      final bytes = await fixtureBytes();
      final firstNewline = bytes.indexOf(0x0A);
      expect(firstNewline, greaterThan(0));

      final overrides = _FakeHttpOverrides(
        _FakeHttpClient(
          _FakeHttpClientResponse(chunks, totalBytes: bytes.length),
        ),
      );
      final future = HttpOverrides.runWithHttpOverrides(
        () async => service()
            .chatStream([
              {'role': 'user', 'content': 'I feel like using again.'}
            ])
            .toList(),
        overrides,
      );
      // First line only, then the stream ends cleanly: a truncated
      // stream completes with the partial content, it does not hang.
      chunks.add(bytes.sublist(0, firstNewline + 1));
      await chunks.close();

      expect(await future, ["Hi, I'm here. "]);
    });

    test('error mid-stream disconnect surfaces after the prior tokens',
        () async {
      final bytes = await fixtureBytes();
      final firstNewline = bytes.indexOf(0x0A);
      expect(firstNewline, greaterThan(0));

      final overrides = _FakeHttpOverrides(
        _FakeHttpClient(
          _FakeHttpClientResponse(chunks, totalBytes: bytes.length),
        ),
      );
      final seen = <String>[];
      Object? caught;
      final done = HttpOverrides.runWithHttpOverrides(
        () async {
          try {
            await for (final token in service().chatStream([
              {'role': 'user', 'content': 'I feel like using again.'}
            ])) {
              seen.add(token);
            }
          } catch (e) {
            caught = e;
          }
        },
        overrides,
      );
      chunks.add(bytes.sublist(0, firstNewline + 1));
      chunks.addError(StateError('connection reset by peer'));
      await chunks.close();
      await done;

      expect(seen, ["Hi, I'm here. "]);
      expect(caught, isNotNull,
          reason: 'a severed stream must surface, not end silently');
    });

    test('non-200 status throws instead of parsing an error body', () async {
      final overrides = _FakeHttpOverrides(
        _FakeHttpClient(
          _FakeHttpClientResponse(
            chunks,
            statusCode: HttpStatus.internalServerError,
            totalBytes: 0,
          ),
        ),
      );
      // No `await chunks.close()` here: the 500 throws before the body
      // stream is ever subscribed, and closing an unlistened
      // single-subscription controller never completes. tearDown drops
      // the controller unawaited.
      await HttpOverrides.runWithHttpOverrides(
        () async {
          await expectLater(
            service()
                .chatStream([
                  {'role': 'user', 'content': 'I feel like using again.'}
                ])
                .toList(),
            throwsA(isA<StateError>()),
          );
        },
        overrides,
      );
    });
  });
}
