// test/atomic_writes_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// P8 (X-M8, x-m19) atomic-write coverage.
//
// Crash simulations: a partial `.tmp` left behind by a kill mid-write must
// never be promoted — the previous good file stays intact and the `.tmp`
// is ignored (workbook import, tile cache) or overwritten by the next
// write (tile fetch). The tile read path additionally validates cached
// bytes (non-empty + known raster magic + decodable) and deletes +
// refetches anything failing validation.
//
// Run: flutter test test/atomic_writes_test.dart

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:recovery_for_all/core/privacy/privacy_capability.dart';
import 'package:recovery_for_all/screens/custom_workbook_screen.dart';
import 'package:recovery_for_all/services/map_tile_cache.dart';

/// The 1x1 transparent PNG `MapTileCache` itself uses as its fallback tile
/// — a real, decodable PNG for the "good tile" fixtures.
final Uint8List kGoodTileBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+ip1sAAAAASUVORK5CYII=',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('copyFileAtomically (workbook import)', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('atomic_writes_workbook_');
    });

    tearDown(() {
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    });

    test('fresh destination gets the full content and no .tmp remains', () async {
      final src = File('${tempDir.path}/source.pdf')
        ..writeAsBytesSync(List<int>.generate(4096, (i) => i % 256));
      final destPath = '${tempDir.path}/workbook.pdf';

      await copyFileAtomically(src, destPath);

      expect(File(destPath).readAsBytesSync(), equals(src.readAsBytesSync()));
      expect(File('$destPath.tmp').existsSync(), isFalse);
    });

    test('crash mid-copy: partial .tmp ignored, old file intact, next copy heals', () async {
      final destPath = '${tempDir.path}/workbook.pdf';
      final oldContent = utf8.encode('%PDF-1.4 old good workbook');
      File(destPath).writeAsBytesSync(oldContent);
      // A kill mid-copy leaves a partial `.tmp` beside the good file.
      File('$destPath.tmp').writeAsBytesSync(utf8.encode('%PDF-1.4 partial'));

      // The leftover `.tmp` must never be mistaken for the import.
      expect(File(destPath).readAsBytesSync(), equals(oldContent));

      final src = File('${tempDir.path}/source.pdf')
        ..writeAsBytesSync(utf8.encode('%PDF-1.4 new workbook, complete'));
      await copyFileAtomically(src, destPath);

      expect(File(destPath).readAsBytesSync(), equals(src.readAsBytesSync()));
      expect(File('$destPath.tmp').existsSync(), isFalse);
    });

    test('overwrite of an existing destination replaces it, no .tmp remains', () async {
      final destPath = '${tempDir.path}/workbook.pdf';
      File(destPath).writeAsBytesSync(utf8.encode('old'));
      final src = File('${tempDir.path}/source.pdf')
        ..writeAsBytesSync(utf8.encode('new content, longer than old'));

      await copyFileAtomically(src, destPath);

      expect(File(destPath).readAsStringSync(), equals('new content, longer than old'));
      expect(File('$destPath.tmp').existsSync(), isFalse);
    });
  });

  group('MapTileCache.isValidTileBytes', () {
    test('accepts PNG / JPEG / WebP / GIF magics, rejects empty, truncated, HTML', () {
      expect(MapTileCache.isValidTileBytes(kGoodTileBytes), isTrue);
      expect(
        MapTileCache.isValidTileBytes(Uint8List.fromList(const [0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10])),
        isTrue,
        reason: 'Esri imagery serves JPEG',
      );
      expect(
        MapTileCache.isValidTileBytes(Uint8List.fromList(const [
          0x52, 0x49, 0x46, 0x46, 0x00, 0x00, 0x00, 0x00, // RIFF....
          0x57, 0x45, 0x42, 0x50, // WEBP
        ])),
        isTrue,
      );
      expect(
        MapTileCache.isValidTileBytes(Uint8List.fromList(utf8.encode('GIF89a'))),
        isTrue,
      );
      expect(MapTileCache.isValidTileBytes(Uint8List(0)), isFalse, reason: 'empty file');
      expect(
        MapTileCache.isValidTileBytes(kGoodTileBytes.sublist(0, 4)),
        isFalse,
        reason: 'truncated PNG (crash mid-write shape)',
      );
      expect(
        MapTileCache.isValidTileBytes(Uint8List.fromList(utf8.encode('<html>not a tile</html>'))),
        isFalse,
        reason: 'old Carto HTML cache shape',
      );
    });
  });

  group('MapTileCache.fetchAndCache atomic write', () {
    late Directory tempDir;
    var requestCount = 0;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      PrivacyCapabilityService.resetForTesting();
      tempDir = Directory.systemTemp.createTempSync('atomic_writes_tiles_');
      MapTileCache.cacheDirForTesting = tempDir;
      requestCount = 0;
      MapTileCache.clientForTesting = MockClient((request) async {
        requestCount++;
        return http.Response.bytes(kGoodTileBytes, 200);
      });
      await PrivacyCapabilityService.setConsent(
        PrivacyCapability.onlineTiles,
        ConsentState.granted,
      );
    });

    tearDown(() {
      MapTileCache.clientForTesting = null;
      MapTileCache.cacheDirForTesting = null;
      PrivacyCapabilityService.resetForTesting();
      PaintingBinding.instance.imageCache.clear();
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    });

    test('fetch writes the final file with exact bytes and no .tmp remains', () async {
      final file = await MapTileCache.fetchAndCache('osm', 12, 100, 200);

      expect(file, isNotNull);
      expect(file!.readAsBytesSync(), equals(kGoodTileBytes));
      expect(File('${file.path}.tmp').existsSync(), isFalse);
      expect(
        tempDir.listSync(recursive: true).where((f) => f.path.endsWith('.tmp')),
        isEmpty,
      );
    });

    test('crash mid-write: partial .tmp ignored, next fetch heals the tile', () async {
      final layerDir = Directory('${tempDir.path}/osm')..createSync(recursive: true);
      final tileFile = File('${layerDir.path}/12_100_200.png');
      tileFile.writeAsBytesSync(kGoodTileBytes);
      // A kill mid-write leaves a partial `.tmp` beside the good tile.
      File('${tileFile.path}.tmp').writeAsBytesSync(kGoodTileBytes.sublist(0, 10));

      final file = await MapTileCache.fetchAndCache('osm', 12, 100, 200);

      expect(requestCount, equals(1));
      expect(file, isNotNull);
      expect(file!.readAsBytesSync(), equals(kGoodTileBytes));
      expect(File('${tileFile.path}.tmp').existsSync(), isFalse);
    });

    testWidgets('read path serves the good tile and never touches a partial .tmp', (tester) async {
      final layerDir = Directory('${tempDir.path}/osm')..createSync(recursive: true);
      final tileFile = File('${layerDir.path}/10_250_350.png');
      tileFile.writeAsBytesSync(kGoodTileBytes);
      final tmpFile = File('${tileFile.path}.tmp')
        ..writeAsBytesSync(kGoodTileBytes.sublist(0, 10));

      final imageProvider = CachedTileProvider(layer: 'osm')
          .getImage(const TileCoordinates(250, 350, 10), TileLayer());

      ui.Image? image;
      await tester.runAsync(() async {
        final stream = imageProvider.resolve(ImageConfiguration.empty);
        final completer = Completer<ui.Image>();
        late final ImageStreamListener listener;
        listener = ImageStreamListener(
          (info, _) {
            if (!completer.isCompleted) completer.complete(info.image);
            stream.removeListener(listener);
          },
          onError: (Object e, StackTrace? s) {
            if (!completer.isCompleted) completer.completeError(e, s ?? StackTrace.empty);
            stream.removeListener(listener);
          },
        );
        stream.addListener(listener);
        image = await completer.future.timeout(const Duration(seconds: 15));
      });

      expect(requestCount, equals(0), reason: 'valid cached tile must not hit the network');
      expect(image, isNotNull);
      // P21 (main): tiles decode at target 256x256, so the 1x1 test PNG
      // comes back 256 wide/tall — the bytes, not the decoded size, are
      // what this test pins.
      expect(image!.width, equals(256));
      expect(image!.height, equals(256));
      // The partial `.tmp` was never read or consumed.
      expect(tmpFile.existsSync(), isTrue);
      expect(tileFile.readAsBytesSync(), equals(kGoodTileBytes));
    });

    testWidgets('read path deletes a corrupt tile and refetches it', (tester) async {
      final layerDir = Directory('${tempDir.path}/osm')..createSync(recursive: true);
      final tileFile = File('${layerDir.path}/10_251_351.png');
      tileFile.writeAsBytesSync(utf8.encode('<html>not a tile</html>'));
      File('${tileFile.path}.tmp').writeAsBytesSync(kGoodTileBytes.sublist(0, 10));

      final imageProvider = CachedTileProvider(layer: 'osm')
          .getImage(const TileCoordinates(251, 351, 10), TileLayer());

      ui.Image? image;
      await tester.runAsync(() async {
        final stream = imageProvider.resolve(ImageConfiguration.empty);
        final completer = Completer<ui.Image>();
        late final ImageStreamListener listener;
        listener = ImageStreamListener(
          (info, _) {
            if (!completer.isCompleted) completer.complete(info.image);
            stream.removeListener(listener);
          },
          onError: (Object e, StackTrace? s) {
            if (!completer.isCompleted) completer.completeError(e, s ?? StackTrace.empty);
            stream.removeListener(listener);
          },
        );
        stream.addListener(listener);
        image = await completer.future.timeout(const Duration(seconds: 15));
      });

      expect(requestCount, equals(1), reason: 'corrupt cached tile must be refetched once');
      expect(image, isNotNull);
      // P21 (main): decoded at target 256x256 (see note above).
      expect(image!.width, equals(256));
      // The corrupt tile was replaced by the freshly fetched bytes.
      expect(tileFile.readAsBytesSync(), equals(kGoodTileBytes));
      expect(File('${tileFile.path}.tmp').existsSync(), isFalse);
    });
  });
}
