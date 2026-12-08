// test/map_tile_cache_soak_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Q9 bounded-growth soak (C-M4) for the tile cache.
//
// The audit's soak: prefetch past the 150 MB budget, assert total bytes
// stay at or under budget and oldest-first eviction actually fires
// (`map_tile_cache.dart:142,157`). Fetching 150 MB in a test would be
// absurd, so the soak runs the mechanism at a small scale through the
// seam the code already provides: `evictIfNeeded({budget})` takes the
// budget as a parameter (defaulting to the 150 MB constant), and the
// test drives it with a 4-tile budget after prefetching ~35 tiles
// through the real `TilePrefetch.prefetchPack` entry point against a
// `MockClient`.
//
// Two things this file proved while being written:
//   - `evictIfNeeded` read only the production `_cacheDir`, which stays
//     null when `cacheDirForTesting` is set — so under the test seam it
//     returned 0 and evicted nothing. The fix (use the test dir when
//     set) is one line in `map_tile_cache.dart` and changes no
//     production behaviour; this test fails without it.
//   - The prefetch path never evicts on its own below 512 writes
//     (`_scheduleEviction` sweeps every ~8 MB), so the soak calls
//     `evictIfNeeded` directly — the bound it proves is the eviction
//     mechanism's, at whatever budget it is given.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recovery_for_all/core/privacy/privacy_capability.dart';
import 'package:recovery_for_all/services/map_tile_cache.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  // One tile of exactly 1024 bytes. The fetch path does not validate
  // raster magics (the read path does), so a fixed-size payload keeps
  // the budget arithmetic exact.
  final tileBytes = Uint8List.fromList(
    List<int>.generate(1024, (i) => i % 251),
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    PrivacyCapabilityService.resetForTesting();
    await PrivacyCapabilityService.setConsent(
      PrivacyCapability.onlineTiles,
      ConsentState.granted,
    );
    tempDir = await Directory.systemTemp.createTemp('tile_soak_test');
    MapTileCache.cacheDirForTesting = tempDir;
    MapTileCache.clientForTesting = MockClient((request) async {
      return http.Response.bytes(tileBytes, 200);
    });
  });

  tearDown(() {
    MapTileCache.clientForTesting = null;
    MapTileCache.cacheDirForTesting = null;
    PrivacyCapabilityService.resetForTesting();
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  List<File> cachedTiles() {
    final files = <File>[];
    for (final layer in tempDir.listSync()) {
      if (layer is! Directory) continue;
      for (final f in layer.listSync()) {
        if (f is File && f.path.endsWith('.png')) files.add(f);
      }
    }
    return files;
  }

  int cachedBytes() =>
      cachedTiles().fold(0, (sum, f) => sum + f.lengthSync());

  group('Tile-cache bounded growth (C-M4, Q9)', () {
    test('the 150 MB budget constant is what the code claims', () {
      expect(MapTileCache.maxCacheBytes, 150 * 1024 * 1024);
    });

    test('prefetch past a small budget evicts oldest-first until under budget',
        () async {
      // Warmup: the real prefetch entry point, one zoom band around
      // Minneapolis. The tile count is whatever the range math yields;
      // the test measures it instead of assuming it.
      final secured = await TilePrefetch.prefetchPack(
        layer: 'dark',
        lat: 44.98,
        lng: -93.09,
        radiusKm: 100,
        zooms: [10],
      );
      final warmupFiles = cachedTiles();
      expect(secured, warmupFiles.length,
          reason: 'every secured tile must be on disk');
      expect(warmupFiles.length, greaterThan(8),
          reason: 'the soak needs enough tiles for eviction to matter');
      expect(cachedBytes(), warmupFiles.length * 1024);

      // Stagger mtimes so "oldest first" is deterministic: filesystem
      // mtime granularity would otherwise leave ties between tiles
      // written milliseconds apart.
      final base = DateTime.now().subtract(const Duration(hours: 1));
      final ordered = List<File>.from(warmupFiles)
        ..sort((a, b) => a.path.compareTo(b.path));
      for (var i = 0; i < ordered.length; i++) {
        ordered[i].setLastModifiedSync(
          base.add(Duration(seconds: i)),
        );
      }

      // 10x is the soak's repetition count only in spirit here: the
      // workload is one prefetch past the budget, and the bound is
      // asserted after eviction at a 4-tile budget.
      const keepTiles = 4;
      final budget = keepTiles * 1024;
      final removed = await MapTileCache.evictIfNeeded(budget: budget);

      expect(removed, warmupFiles.length - keepTiles,
          reason: 'eviction must remove every tile over the budget');
      expect(cachedBytes(), lessThanOrEqualTo(budget));
      final survivors = cachedTiles();
      expect(survivors, hasLength(keepTiles));
      // Oldest-first: the survivors are the four most recently
      // modified tiles, and the oldest tile is gone.
      final survivorPaths = survivors.map((f) => f.path).toSet();
      for (var i = 0; i < ordered.length - keepTiles; i++) {
        expect(survivorPaths.contains(ordered[i].path), isFalse,
            reason: 'the oldest tiles must be evicted first');
      }
      for (var i = ordered.length - keepTiles; i < ordered.length; i++) {
        expect(survivorPaths.contains(ordered[i].path), isTrue,
            reason: 'the newest tiles must survive eviction');
      }
      // `prefetchPack` waits 12 ms per tile by design (~72 tiles here)
      // and the fetches are sequential file IO, so the 30 s default
      // timeout is too tight under host load. The bound is a harness
      // allowance, not a production behaviour change.
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('eviction is a no-op while the cache fits its budget', () async {
      await TilePrefetch.prefetchPack(
        layer: 'dark',
        lat: 44.98,
        lng: -93.09,
        radiusKm: 100,
        zooms: [10],
      );
      final files = cachedTiles();
      expect(files, isNotEmpty);

      final removed =
          await MapTileCache.evictIfNeeded(budget: files.length * 1024);
      expect(removed, 0);
      expect(cachedTiles(), hasLength(files.length));
      expect(cachedBytes(), files.length * 1024);
      // Same 2-minute allowance as the eviction test: the prefetch
      // above is ~72 sequential tiles with a 12 ms gap each.
    }, timeout: const Timeout(Duration(minutes: 2)));
  });
}
