// test/meeting_finder_refresh_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================
//
// Q5 meeting-feed seam + TSML golden fixture (B-M6, C-M2).
//
// The feed lives in `test/fixtures/tsml_sample.json` (AA sheet style +
// BMLT style, `coordinates` as a `"lat,lng"` string, a renamed-key
// variant). It is replayed through `MeetingFinderService.clientForTesting`
// — the injectable `http.Client` seam mirroring
// `MapTileCache.clientForTesting` — with a `MockClient`, driving
// `refresh()` end to end (status → parse → cache-stamp) with consent
// granted. The feed URL is a fictional `example.org` host; no test here
// ever points at a live meeting server.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:recovery_for_all/core/privacy/privacy_capability.dart';
import 'package:recovery_for_all/services/meeting_finder_service.dart';

import 'prefs_test_helper.dart';

class _FakePathProviderPlatform extends PathProviderPlatform {
  final String basePath;
  _FakePathProviderPlatform(this.basePath);

  @override
  Future<String?> getApplicationDocumentsPath() async => basePath;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late PathProviderPlatform originalPathProvider;
  late MeetingFinderService service;

  const feedUrl = 'https://example.org/tsml-sample.json';

  setUp(() async {
    // Seeds BOTH stores: the service reads/writes the cache stamp via
    // SharedPreferencesAsync, and the async in-memory instance is
    // installed once per file — a legacy-only seed would let test 1's
    // stamp leak into test 2, which asserts the stamp stays null after
    // a failed refresh.
    setMockPrefsValues({});
    PrivacyCapabilityService.resetForTesting();
    await PrivacyCapabilityService.setConsent(
      PrivacyCapability.directoryRefresh,
      ConsentState.granted,
    );
    tempDir = await Directory.systemTemp.createTemp('meeting_refresh_test');
    originalPathProvider = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _FakePathProviderPlatform(tempDir.path);
    service = MeetingFinderService();
    await service.setSources([feedUrl]);
  });

  tearDown(() async {
    MeetingFinderService.clientForTesting = null;
    PrivacyCapabilityService.resetForTesting();
    PathProviderPlatform.instance = originalPathProvider;
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  Future<String> fixtureBody() async {
    final file = File('test/fixtures/tsml_sample.json');
    expect(file.existsSync(), isTrue,
        reason: 'missing test/fixtures/tsml_sample.json');
    return file.readAsString();
  }

  group('MeetingFinderService.refresh end-to-end (Q5)', () {
    test('MockClient feed replays status → parse → cache-stamp', () async {
      final body = await fixtureBody();
      var requestCount = 0;
      MeetingFinderService.clientForTesting = MockClient((request) async {
        requestCount++;
        expect(request.url.host, 'example.org',
            reason: 'refresh must never be pointed at a live feed server');
        expect(request.url.toString(), feedUrl);
        return http.Response(
          body,
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final meetings = await service.refresh();

      expect(requestCount, 1);
      expect(meetings, hasLength(4));

      // AA sheet style: flat lat/lng, slug id, types.
      final aa = meetings.firstWhere((m) => m.id == 'monday-night-serenity-101');
      expect(aa.name, 'Monday Night Serenity');
      expect(aa.latitude, closeTo(44.9537, 0.0001));
      expect(aa.longitude, closeTo(-93.09, 0.0001));
      expect(aa.time, contains('Mon'));
      expect(aa.time, contains('6:30 PM'));

      // BMLT style: coordinates as a "lat,lng" string, online via Zoom.
      final bmlt = meetings.firstWhere((m) => m.id == 'riverside-noon-na-202');
      expect(bmlt.latitude, closeTo(44.9778, 0.0001));
      expect(bmlt.longitude, closeTo(-93.2650, 0.0001));
      expect(bmlt.type, startsWith('Online'));
      expect(bmlt.conferenceUrl, contains('zoom.us'));

      // Renamed-key drift probe: `meeting_name` instead of `name`.
      final renamed = meetings.firstWhere(
        (m) => m.id == 'wednesday-dawn-meditation-303',
      );
      expect(renamed.name, 'Wednesday Dawn Meditation');
      expect(renamed.latitude, closeTo(44.9330, 0.0001));

      // Online meeting with null coordinates stays location-less.
      final online = meetings.firstWhere((m) => m.id == 'online-open-share-404');
      expect(online.hasLocation, isFalse);
      expect(online.type, startsWith('Online'));

      // Cache-stamp: the refresh wrote the cache blob and stamped it, so
      // the next cold start reads these meetings back offline.
      final stamp = await service.lastRefreshed();
      expect(stamp, isNotNull);
      expect(
        DateTime.now().difference(stamp!).inSeconds.abs(),
        lessThan(60),
      );
      expect(await service.cachedMeetings(), hasLength(4));
      expect(
        (await service.cachedMeetings())
            .map((m) => m.id)
            .toSet()
            .length,
        4,
      );
    });

    test('non-200 status is recorded and the cached directory survives',
        () async {
      var requestCount = 0;
      MeetingFinderService.clientForTesting = MockClient((request) async {
        requestCount++;
        return http.Response('not found', 404);
      });

      final meetings = await service.refresh();

      expect(requestCount, 1);
      expect(meetings, isEmpty);
      expect(service.lastRefreshErrors[feedUrl], 'HTTP 404');
      expect(await service.lastRefreshed(), isNull,
          reason: 'a failed refresh must not stamp the cache as fresh');
    });

    test('consent denied makes 0 network calls and returns the cache',
        () async {
      await PrivacyCapabilityService.setConsent(
        PrivacyCapability.directoryRefresh,
        ConsentState.denied,
      );
      var requestCount = 0;
      MeetingFinderService.clientForTesting = MockClient((request) async {
        requestCount++;
        return http.Response('{}', 200);
      });

      final meetings = await service.refresh();

      expect(requestCount, 0,
          reason: 'denied consent must never reach the client');
      expect(meetings, isA<List>());
    });
  });

  group('MeetingFinderService.refresh soak (C-M4, Q9)', () {
    test('refresh 10x keeps the cache blob and meeting count flat', () async {
      final body = await fixtureBody();
      var requestCount = 0;
      MeetingFinderService.clientForTesting = MockClient((request) async {
        requestCount++;
        return http.Response(
          body,
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      // Warmup: one refresh, proving the feed parses and the blob is
      // written before the soak counts anything.
      final warmup = await service.refresh();
      expect(warmup, hasLength(4));
      expect(requestCount, 1);
      final blobFile = File('${tempDir.path}/meeting_cache/meetings.json');
      expect(blobFile.existsSync(), isTrue);
      final warmupBlob = await blobFile.readAsString();
      expect(warmupBlob, isNotEmpty);
      expect(await service.cachedMeetings(), hasLength(4));

      // 10x: the same feed, refreshed again and again. A refresh must
      // REPLACE the cache blob, never append to it — the blob bytes and
      // the meeting count stay flat instead of growing per refresh.
      for (var i = 0; i < 10; i++) {
        final meetings = await service.refresh();
        expect(meetings, hasLength(4),
            reason: 'refresh #$i must return the same 4 meetings');
        expect(await blobFile.readAsString(), warmupBlob,
            reason: 'refresh #$i must rewrite the identical blob, not '
                'accumulate duplicates');
        expect(await service.cachedMeetings(), hasLength(4),
            reason: 'refresh #$i must not grow the cached directory');
      }
      expect(requestCount, 11);
      expect(await service.lastRefreshed(), isNotNull);
    });
  });
}
