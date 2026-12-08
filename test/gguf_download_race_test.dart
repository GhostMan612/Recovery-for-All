// test/gguf_download_race_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Q7 barrier-forced race tests (C-M1) for the two GGUF download
// contenders.
//
// The audit's shape, Pack 6 §6.1: park two `downloadModel` calls behind
// one `Completer`, release both, assert exactly one succeeds. The
// `HeavyOpGuard` single slot (X-M2, merged as #113) is the guard under
// test: a second download while one is in flight used to open a second
// writer on the same `${model.id}.gguf.tmp` path.
//
// The fake-HTTP harness is copied from `test/gguf_download_cancel_test.dart`
// (same seam: `HttpOverrides` + a chunk-controlled response stream). The
// two files keep their own copies on purpose: the cancel file's fakes are
// private to it, and sharing test fakes across files is how a harness edit
// silently re-scopes two suites at once.
//
// Contender pairs, ranked as the audit ranks them:
//   (1) same model id — both stream into the same `.tmp` path;
//   (2) different models whose declared sizes sum past the 3 GB budget —
//       the pair hazard the budget census (`gguf_services_test.dart`) only
//       proves statically. The live half is the guard refusing the second
//       call; the budget half is proved live in the third test, where the
//       first model is already on disk as a sparse file and the second
//       model's own preflight refuses it.

import 'dart:async';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/services/gguf_model_service.dart';
import 'package:recovery_for_all/services/heavy_op_guard.dart';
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
/// the canned response.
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

  late Directory tempDir;
  late RecoveryDatabase db;
  late StreamController<List<int>> chunks;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStoragePlatform.instance = TestFlutterSecureStoragePlatform({});
    tempDir = await Directory.systemTemp.createTemp('gguf_race_test');
    PathProviderPlatform.instance = _FakePathProviderPlatform(tempDir.path);
    db = RecoveryDatabase.forTesting(NativeDatabase.memory());
    RecoveryPetService.bindDatabase(db);
    chunks = StreamController<List<int>>();
  });

  tearDown(() async {
    if (!chunks.isClosed) unawaited(chunks.close());
    await db.close();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    HeavyOpGuard.shared.resetForTesting();
    GgufModelService.resetTestCatalogOverride();
  });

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

  /// A test-only catalog model whose digest is the digest of the bytes the
  /// fake serves, so the accept path of `downloadModel` can be exercised
  /// end to end. Registered via [GgufModelService.testCatalogOverride].
  GgufModelInfo qaModel(
    String id, {
    required int fileSizeBytes,
    required String sha256Hex,
  }) =>
      GgufModelInfo(
        id: id,
        name: 'QA race test model $id',
        description: 'Test-only model for the GGUF race tests.',
        downloadUrl: 'https://example.invalid/$id.gguf',
        fileSizeBytes: fileSizeBytes,
        minTier: DeviceTier.low,
        contextWindow: 1024,
        quantization: 'Q4_K_M',
        sha256Hex: sha256Hex,
      );

  /// Serves [payload] in [chunkSize] chunks and then closes the stream, so
  /// a download started before this call runs to completion. The close
  /// waits for the winner to subscribe and consume the buffered chunks;
  /// the guard-rejected loser never subscribes, which is the point.
  Future<void> servePayload(List<int> payload, int chunkSize) async {
    for (var i = 0; i < payload.length; i += chunkSize) {
      final end =
          (i + chunkSize > payload.length) ? payload.length : i + chunkSize;
      chunks.add(payload.sublist(i, end));
    }
    await chunks.close();
  }

  /// A sparse file of [bytes] logical size: `length()` reports the full
  /// size while disk usage stays near zero. Same shape as the census
  /// test in `gguf_services_test.dart`.
  Future<File> sparseFile(String path, int bytes) async {
    final f = File(path);
    final handle = await f.open(mode: FileMode.write);
    try {
      await handle.setPosition(bytes - 1);
      await handle.writeFrom(const [0]);
    } finally {
      await handle.close();
    }
    return f;
  }

  group('GGUF download race (C-M1, Q7)', () {
    test('two barrier-released downloads for the SAME model: exactly one wins',
        () async {
      const chunkSize = 1024;
      final payload = List<int>.filled(chunkSize * 3, 0x5A);
      final model = qaModel(
        'qa_race_same',
        fileSizeBytes: chunkSize * 3,
        sha256Hex: sha256.convert(payload).toString(),
      );
      GgufModelService.testCatalogOverride = [model];

      await HttpOverrides.runWithHttpOverrides(() async {
        // The barrier: both contenders are created first, parked on one
        // gate, and released together, so neither can win by being
        // created first. Without the gate the test would prove nothing
        // about simultaneity — the first call would already hold the
        // slot before the second was even constructed.
        final gate = Completer<void>();
        final contenders = List.generate(
          2,
          (_) async {
            await gate.future;
            return GgufModelService().downloadModel(model);
          },
        );
        gate.complete();

        await servePayload(payload, chunkSize);
        final results = await Future.wait(contenders)
            .timeout(const Duration(seconds: 30));

        // Exactly one transfer ran; the other was refused by the guard,
        // not by a checksum failure on a mixed file.
        expect(results.where((ok) => ok), hasLength(1),
            reason: 'exactly one contender may complete the download');
        expect(results.where((ok) => !ok), hasLength(1));
        expect(GgufModelService.lastDownloadError,
            contains('already in progress'));

        // The winner promoted exactly the served bytes; no partial tmp
        // survives from either contender.
        expect(tmpFileFor(model.id).existsSync(), isFalse);
        final finalF = finalFileFor(model.id);
        expect(finalF.existsSync(), isTrue);
        expect(await finalF.readAsBytes(), payload);
      }, fakeDownload(chunkSize: chunkSize));
    });

    test(
        'two barrier-released downloads for DIFFERENT models over the 3 GB budget: exactly one wins',
        () async {
      const chunkSize = 1024;
      final payload = List<int>.filled(chunkSize * 3, 0x5A);
      final digest = sha256.convert(payload).toString();
      // Declared sizes sum past the 3 GB budget (2.5 GB + 1 GB): the pair
      // cannot both proceed, whatever the guard does. The served bytes
      // stay tiny — the budget preflight counts declared size, and the
      // fake stream is only the transport.
      final modelA = qaModel(
        'qa_race_big_a',
        fileSizeBytes: (2.5 * 1024 * 1024 * 1024).toInt(),
        sha256Hex: digest,
      );
      final modelB = qaModel(
        'qa_race_big_b',
        fileSizeBytes: 1024 * 1024 * 1024,
        sha256Hex: digest,
      );
      GgufModelService.testCatalogOverride = [modelA, modelB];

      await HttpOverrides.runWithHttpOverrides(() async {
        final gate = Completer<void>();
        final contenderA = () async {
          await gate.future;
          return GgufModelService().downloadModel(modelA);
        }();
        final contenderB = () async {
          await gate.future;
          return GgufModelService().downloadModel(modelB);
        }();
        gate.complete();

        await servePayload(payload, chunkSize);
        final results = await Future.wait([contenderA, contenderB])
            .timeout(const Duration(seconds: 30));

        expect(results.where((ok) => ok), hasLength(1),
            reason: 'the pair cannot both proceed past the 3 GB budget');
        expect(results.where((ok) => !ok), hasLength(1));
        expect(GgufModelService.lastDownloadError,
            contains('already in progress'));

        // Exactly one model file was promoted, holding the served bytes.
        final promoted = [modelA, modelB]
            .map((m) => finalFileFor(m.id))
            .where((f) => f.existsSync())
            .toList();
        expect(promoted, hasLength(1));
        expect(await promoted.single.readAsBytes(), payload);
      }, fakeDownload(chunkSize: chunkSize));
    });

    test(
        'a second model that would overflow the budget is refused live, with the first model intact',
        () async {
      // The budget half of the pair hazard, live instead of census-only:
      // model A is already on disk (sparse, so its logical size counts
      // against the census without writing gigabytes), and model B's own
      // preflight refuses it — no guard is involved, no download starts.
      const chunkSize = 1024;
      final payload = List<int>.filled(chunkSize * 3, 0x5A);
      final digest = sha256.convert(payload).toString();
      final modelA = qaModel(
        'qa_race_ondisk_a',
        fileSizeBytes: (2.5 * 1024 * 1024 * 1024).toInt(),
        sha256Hex: digest,
      );
      final modelB = qaModel(
        'qa_race_ondisk_b',
        fileSizeBytes: 1024 * 1024 * 1024,
        sha256Hex: digest,
      );
      GgufModelService.testCatalogOverride = [modelA, modelB];

      await HttpOverrides.runWithHttpOverrides(() async {
        final dir = Directory('${tempDir.path}/gguf_models');
        await dir.create(recursive: true);
        final onDisk = await sparseFile(
          '${dir.path}/${modelA.id}.gguf',
          (2.5 * 1024 * 1024 * 1024).toInt(),
        );
        expect(await onDisk.length(), (2.5 * 1024 * 1024 * 1024).toInt());

        final ok = await GgufModelService()
            .downloadModel(modelB)
            .timeout(const Duration(seconds: 30));
        expect(ok, isFalse);
        expect(GgufModelService.lastDownloadError,
            contains('No models were deleted'));

        // The refusal preserved the first model byte for byte.
        expect(await onDisk.exists(), isTrue);
        expect(await onDisk.length(), (2.5 * 1024 * 1024 * 1024).toInt());
        expect(finalFileFor(modelB.id).existsSync(), isFalse);
        expect(tmpFileFor(modelB.id).existsSync(), isFalse);
      }, fakeDownload(chunkSize: chunkSize));
    });
  });
}
