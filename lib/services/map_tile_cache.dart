// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// lib/services/map_tile_cache.dart
//
// Sovereign TacMap P1 + P3 port:
//  P1 · Cache-first TileProvider — every tile is served from the on-device
//       cache when present; network is the fallback (and fills the cache).
//       This is the public-fallback half of HybridTileInterceptor.
//  P3 · Offline prefetch packs — bulk-download a bounding tile range around
//       a center for a zoom band, with progress + cancel (TilePack port).
//
// OSM usage-policy guard carried over from LandSectorView: prefetch is
// capped and never targets the OSM endpooint aggressively (small zoom band,
// hard tile ceiling, sequential-ish fetching).

import 'dart:async' show unawaited;
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart'
    show SynchronousFuture, debugPrint, visibleForTesting;

import 'package:flutter/painting.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/privacy/privacy_capability.dart';

class MapTileCache {
  MapTileCache._();

  static Directory? _cacheDir;

  static const String _userAgent = 'com.recoveryforall';

  @visibleForTesting
  static http.Client? clientForTesting;

  @visibleForTesting
  static Directory? cacheDirForTesting;

  /// Per-layer URL templates (single host — subdomain rotation is skipped
  /// so the cache key stays stable and prefetch stays polite).
  /// Carto basemaps now require an API key (2024); Esri Canvas is the
  /// keyless replacement for dark/light. Satellite stays Esri World Imagery.
  static const Map<String, String> _templates = {
    'dark':
        'https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Dark_Gray_Base/MapServer/tile/{z}/{y}/{x}',
    'light':
        'https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Light_Gray_Base/MapServer/tile/{z}/{y}/{x}',
    'osm': 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    'sat':
        'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
    'topo': 'https://a.tile.opentopomap.org/{z}/{x}/{y}.png',
  };

  static Future<Directory> _dir(String layer) async {
    if (cacheDirForTesting != null) {
      final layerDir = Directory(p.join(cacheDirForTesting!.path, layer));
      await layerDir.create(recursive: true);
      return layerDir;
    }
    if (_cacheDir != null) {
      final layerDir = Directory(p.join(_cacheDir!.path, layer));
      await layerDir.create(recursive: true);
      return layerDir;
    }
    final base = await getApplicationDocumentsDirectory();
    _cacheDir = Directory(p.join(base.path, 'mapcache'));
    await _cacheDir!.create(recursive: true);
    final layerDir = Directory(p.join(_cacheDir!.path, layer));
    await layerDir.create(recursive: true);
    return layerDir;
  }

  static File _tileFile(Directory layerDir, int z, int x, int y) =>
      File(p.join(layerDir.path, '${z}_${x}_$y.png'));

  static String _urlFor(String layer, int z, int x, int y) {
    final template = _templates[layer] ?? _templates['dark']!;
    return template
        .replaceAll('{z}', z.toString())
        .replaceAll('{x}', x.toString())
        .replaceAll('{y}', y.toString());
  }

  /// Network fetch → cache write. Returns cached file on success.
  /// Enforces onlineTiles privacy capability gate with pre-HTTP re-verification.
  static Future<File?> fetchAndCache(
      String layer, int z, int x, int y) async {
    final allowed =
        await PrivacyCapabilityService.isGranted(PrivacyCapability.onlineTiles);
    if (!allowed) {
      return null;
    }

    final client = clientForTesting ?? http.Client();
    try {
      final layerDir = await _dir(layer);
      final file = _tileFile(layerDir, z, x, y);
      final stillAllowed =
          await PrivacyCapabilityService.isGranted(PrivacyCapability.onlineTiles);
      if (!stillAllowed) {
        return null;
      }
      final res = await client.get(
        Uri.parse(_urlFor(layer, z, x, y)),
        headers: {'User-Agent': _userAgent},
      ).timeout(const Duration(seconds: 12));
      if (res.statusCode != 200 || res.bodyBytes.isEmpty) return null;
      // P8 (X-M8): atomic tile write — a crash mid-write used to leave a
      // corrupt tile at the final path that the cache then served as
      // valid. The bytes land on `<tile>.tmp` (flushed), the written
      // length is verified against the response, and only then is the
      // file renamed into place, so the previous good tile (if any) stays
      // intact until the new one is complete.
      final tmpFile = File('${file.path}.tmp');
      await tmpFile.writeAsBytes(res.bodyBytes, flush: true);
      if (await tmpFile.length() != res.bodyBytes.length) {
        try {
          await tmpFile.delete();
        } catch (_) {}
        return null;
      }
      await tmpFile.rename(file.path);
      _scheduleEviction();
      return file;
    } catch (_) {
      return null;
    } finally {
      if (clientForTesting == null) {
        client.close();
      }
    }
  }

  // ------------------------------------------------------------------
  // Eviction
  // ------------------------------------------------------------------
  //
  // There was none. Every pan wrote new z_x_y.png files and nothing was ever
  // deleted — no LRU, no byte budget, no layer cap — and prefetchPack adds up to
  // 800 more per call. A session of map use across zoom levels accumulated
  // thousands of files until the OS began failing app writes. The header's
  // "storage management" claim was about the directory choice only.

  /// Total cache budget. Tiles are ~10-40 KB, so 150 MB is a few thousand of
  /// them — ample for offline MN packs, bounded enough to be invisible.
  static const int maxCacheBytes = 150 * 1024 * 1024;

  static int _bytesSinceSweep = 0;
  static bool _sweepRunning = false;

  /// Called after each successful write; does a real sweep only every ~8 MB so
  /// the directory walk never runs per tile.
  static void _scheduleEviction() {
    _bytesSinceSweep += 1;
    if (_bytesSinceSweep < 512) return;
    _bytesSinceSweep = 0;
    unawaited(evictIfNeeded());
  }

  /// Deletes least-recently-modified tiles until the cache fits [maxCacheBytes].
  static Future<int> evictIfNeeded({int budget = maxCacheBytes}) async {
    // The test seam is a directory, not a second production path: when
    // `cacheDirForTesting` is set, `_dir` serves from it and `_cacheDir`
    // stays null, so reading `_cacheDir` here made eviction silently
    // return 0 under tests. Production is unchanged (`cacheDirForTesting`
    // is null there, so this is `_cacheDir` as before).
    final dir = cacheDirForTesting ?? _cacheDir;
    if (dir == null || _sweepRunning) return 0;
    _sweepRunning = true;
    try {
      if (!dir.existsSync()) return 0;
      final files = <File>[];
      var total = 0;
      for (final layer in dir.listSync()) {
        if (layer is! Directory) continue;
        for (final f in layer.listSync()) {
          if (f is File && f.path.endsWith('.png')) {
            files.add(f);
            total += f.lengthSync();
          }
        }
      }
      if (total <= budget) return 0;
      // Oldest-modified first: that is the least-recently-*used* proxy we
      // have without touching every read.
      files.sort((a, b) => a.lastModifiedSync().compareTo(b.lastModifiedSync()));
      var freed = 0;
      var removed = 0;
      for (final f in files) {
        if (total <= budget) break;
        final len = f.lengthSync();
        try {
          f.deleteSync();
          total -= len;
          freed += len;
          removed++;
        } catch (_) {
          // Skip anything we cannot remove and keep going.
        }
      }
      debugPrint('[mapcache] evicted $removed tile(s), freed ${freed ~/ 1024} KB');
      return removed;
    } catch (_) {
      return 0;
    } finally {
      _sweepRunning = false;
    }
  }

  /// Read-path validation for cached tile bytes (P8 / X-M8). A tile is
  /// valid when it is non-empty and starts with a known raster magic:
  /// PNG, JPEG (Esri imagery serves JPEG, the rest PNG), WebP, or GIF.
  /// The decoder then proves the rest of the payload — a truncated or
  /// bit-flipped PNG fails its own CRC inside `instantiateImageCodec`,
  /// which is the checksum-equivalent for the payload. Exposed for
  /// tests; the read path in `_CachedTileImageProvider._loadAsync`
  /// applies it before decoding. Known limit: a future tile format
  /// outside these four magics would be rejected on read and refetched
  /// on every load (wasteful, not data loss) — the four cover every
  /// format the configured providers serve today.
  @visibleForTesting
  static bool isValidTileBytes(Uint8List bytes) {
    if (bytes.isEmpty) {
      return false;
    }
    // PNG
    if (_hasPrefixAt(bytes, 0, const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) {
      return true;
    }
    // JPEG
    if (_hasPrefixAt(bytes, 0, const [0xFF, 0xD8, 0xFF])) {
      return true;
    }
    // WebP: RIFF....WEBP
    if (_hasPrefixAt(bytes, 0, const [0x52, 0x49, 0x46, 0x46]) &&
        _hasPrefixAt(bytes, 8, const [0x57, 0x45, 0x42, 0x50])) {
      return true;
    }
    // GIF
    if (_hasPrefixAt(bytes, 0, const [0x47, 0x49, 0x46, 0x38])) {
      return true;
    }
    return false;
  }

  static bool _hasPrefixAt(Uint8List bytes, int offset, List<int> prefix) {
    if (bytes.length < offset + prefix.length) return false;
    for (var i = 0; i < prefix.length; i++) {
      if (bytes[offset + i] != prefix[i]) return false;
    }
    return true;
  }

  static Future<void> prefetchTile(String layer, int z, int x, int y) async {
    final layerDir = await _dir(layer);
    if (_tileFile(layerDir, z, x, y).existsSync()) return;
    await fetchAndCache(layer, z, x, y);
  }
}

/// P1 — cache-first tile source for flutter_map.
class CachedTileProvider extends TileProvider {
  final String layer;

  CachedTileProvider({required this.layer});

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    return _CachedTileImageProvider(
      layer: layer,
      z: coordinates.z.toInt(),
      x: coordinates.x.toInt(),
      y: coordinates.y.toInt(),
    );
  }
}

class _CachedTileImageProvider
    extends ImageProvider<_CachedTileImageProvider> {
  final String layer;
  final int z;
  final int x;
  final int y;

  _CachedTileImageProvider({
    required this.layer,
    required this.z,
    required this.x,
    required this.y,
  });

  @override
  Future<_CachedTileImageProvider> obtainKey(ImageConfiguration configuration) {
    return SynchronousFuture<_CachedTileImageProvider>(this);
  }

  @override
  ImageStreamCompleter loadImage(
      _CachedTileImageProvider key, ImageDecoderCallback decode) {
    return MultiFrameImageStreamCompleter(
      codec: _loadAsync(key),
      scale: 1.0,
    );
  }

  Future<ui.Codec> _loadAsync(_CachedTileImageProvider key) async {
    try {
      final layerDir = await MapTileCache._dir(key.layer);
      final file = MapTileCache._tileFile(layerDir, key.z, key.x, key.y);

      Uint8List bytes;
      if (file.existsSync()) {
        try {
          bytes = await file.readAsBytes();
          // P8 (X-M8): validate cached bytes before decoding. Writes are
          // atomic now (`.tmp` + rename), but a tile written by an older
          // build — or corrupted on disk — must still be rejected rather
          // than served as valid. Anything failing here takes the same
          // delete-and-refetch path as an undecodable tile below.
          if (!MapTileCache.isValidTileBytes(bytes)) {
            throw const FormatException('cached tile failed validation');
          }
          // Validate cached bytes are actually decodable (old Carto HTML cache).
          // P21 (x-m1): tiles are 256 px — decode at that size, never larger.
          return await ui.instantiateImageCodec(
            bytes,
            targetWidth: 256,
            targetHeight: 256,
          );
        } catch (_) {
          try { await file.delete(); } catch (_) {}
          final allowed =
              await PrivacyCapabilityService.isGranted(PrivacyCapability.onlineTiles);
          if (!allowed) return await _transparentCodec();
          final fetched =
              await MapTileCache.fetchAndCache(key.layer, key.z, key.x, key.y);
          if (fetched == null) return await _transparentCodec();
          bytes = await fetched.readAsBytes();
          return await ui.instantiateImageCodec(
            bytes,
            targetWidth: 256,
            targetHeight: 256,
          );
        }
      } else {
        // Tile does not exist on disk. Check consent:
        final allowed =
            await PrivacyCapabilityService.isGranted(PrivacyCapability.onlineTiles);
        if (!allowed) {
          return await _transparentCodec();
        }
        final fetched =
            await MapTileCache.fetchAndCache(key.layer, key.z, key.x, key.y);
        if (fetched == null) {
          return await _transparentCodec();
        }
        bytes = await fetched.readAsBytes();
      }
      return await ui.instantiateImageCodec(
        bytes,
        targetWidth: 256,
        targetHeight: 256,
      );
    } catch (_) {
      return await _transparentCodec();
    }
  }

  Future<ui.Codec> _transparentCodec() async {
    // 1x1 transparent PNG — prevents red error tiles / crashes.
    const base64Png =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+ip1sAAAAASUVORK5CYII=';
    return ui.instantiateImageCodec(base64Decode(base64Png));
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _CachedTileImageProvider &&
          other.layer == layer &&
          other.z == z &&
          other.x == x &&
          other.y == y;

  @override
  int get hashCode => Object.hash(layer, z, x, y);
}

// ---- P3: offline prefetch packs ----

class TilePrefetch {
  TilePrefetch._();

  /// Slippy-tile numbers for a center/radius at a zoom.
  static ({int xMin, int xMax, int yMin, int yMax}) tileRange({
    required double lat,
    required double lng,
    required double radiusKm,
    required int zoom,
  }) {
    final n = 1 << zoom;
    double lngToX(double lng) => (lng + 180) / 360 * n;
    double latToY(double lat) {
      // Clamp to the Mercator limit. Above ~85.05° the argument of log() goes
      // negative, log returns NaN, and NaN.floor() throws
      // UnsupportedError — reachable by panning north, and by any prefetch
      // whose `lat + dLat` crossed 85° (easy at radiusKm ~500 near lat 84).
      // The clamp below could not save it because it was applied AFTER floor.
      const maxLat = 85.05112878;
      final safe = lat.clamp(-maxLat, maxLat);
      final rad = safe * math.pi / 180;
      final v = (1 -
              math.log(math.tan(rad) + 1 / math.cos(rad)) / math.pi) /
          2 *
          n;
      return v.isFinite ? v : 0.0;
    }

    final dLat = radiusKm / 111.32;
    // cos() -> ~0 at the poles, which sent dLng to infinity and blew up the
    // tile range into an enormous loop. Cap the expansion.
    final cosLat = math.cos(lat.clamp(-89.0, 89.0) * math.pi / 180).abs();
    final dLng = (radiusKm / (111.32 * cosLat)).clamp(0.0, 360.0);
    final x0 = lngToX(lng - dLng).floor();
    final x1 = lngToX(lng + dLng).floor();
    final y0 = latToY(lat + dLat).floor();
    final y1 = latToY(lat - dLat).floor();
    return (
      xMin: x0.clamp(0, n - 1),
      xMax: x1.clamp(0, n - 1),
      yMin: y0.clamp(0, n - 1),
      yMax: y1.clamp(0, n - 1),
    );
  }

  /// Test seam over [tileRange] — the NaN/floor crash lived inside it.
  @visibleForTesting
  static ({int xMin, int xMax, int yMin, int yMax}) tileRangeForTest({
    required double lat,
    required double lng,
    required double radiusKm,
    required int zoom,
  }) =>
      tileRange(lat: lat, lng: lng, radiusKm: radiusKm, zoom: zoom);

  /// Downloads the tile pack for [zooms] around a center. Returns the number
  /// of tiles secured. [onProgress] reports (done, total). Cancel by flipping
  /// [isCancelled].
  static Future<int> prefetchPack({
    required String layer,
    required double lat,
    required double lng,
    required double radiusKm,
    required List<int> zooms,
    void Function(int done, int total)? onProgress,
    bool Function()? isCancelled,
    int maxTiles = 800,
  }) async {
    final allowed =
        await PrivacyCapabilityService.isGranted(PrivacyCapability.onlineTiles);
    if (!allowed) {
      debugPrint('[mapcache] Tile prefetch blocked by privacy policy');
      return 0;
    }

    var jobs = <(int, int, int)>[];
    for (final z in zooms) {
      final r = tileRange(lat: lat, lng: lng, radiusKm: radiusKm, zoom: z);
      for (var x = r.xMin; x <= r.xMax; x++) {
        for (var y = r.yMin; y <= r.yMax; y++) {
          jobs.add((z, x, y));
        }
      }
    }
    if (jobs.length > maxTiles) {
      jobs = jobs.sublist(0, maxTiles);
    }

    var done = 0;
    for (final (z, x, y) in jobs) {
      if (isCancelled?.call() ?? false) break;
      await MapTileCache.prefetchTile(layer, z, x, y);
      done++;
      onProgress?.call(done, jobs.length);
      // Tiny politeness gap — OSM-facing endpoints only.
      await Future<void>.delayed(const Duration(milliseconds: 12));
    }
    return done;
  }
}
