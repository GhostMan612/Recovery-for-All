// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// test/meeting_map_denied_forever_test.dart
//
// T2 (map half): a permanent location denial (`deniedForever`) opens app
// settings at most once per denial. Recenter re-runs the resolver, so an
// unguarded call re-opened settings on every tap after a permanent denial.
// The screen is pumped with a seeded position + meetings so init never
// resolves location (and never touches the network); the two recenters are
// what exercise the resolver.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:recovery_for_all/core/privacy/privacy_capability.dart';
import 'package:recovery_for_all/screens/meeting_map_screen.dart';
import 'package:recovery_for_all/services/location_service.dart';
import 'package:recovery_for_all/services/map_tile_cache.dart';
import 'package:recovery_for_all/services/meeting_finder_service.dart';

import 'prefs_test_helper.dart';

/// A 1x1 transparent PNG, served for every tile request so the map never
/// touches the network.
final Uint8List _onePxPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

/// Location is permanently denied, forever. Counts settings prompts.
class _DeniedForeverLocationService implements LocationService {
  int openAppSettingsCalls = 0;

  @override
  Future<bool> isLocationServiceEnabled() async => true;

  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.deniedForever;

  @override
  Future<LocationPermission> requestPermission() async =>
      LocationPermission.deniedForever;

  @override
  Future<void> openAppSettings() async {
    openAppSettingsCalls++;
  }

  @override
  Future<Position?> getLastKnownPosition() async => null;

  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) =>
      throw UnimplementedError('deniedForever never reaches a fix');

  @override
  double distanceBetween(
    double startLatitude,
    double startLongitude,
    double endLatitude,
    double endLongitude,
  ) => 0;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUp(() async {
    setMockPrefsValues({});
    PrivacyCapabilityService.resetForTesting();
    await PrivacyCapabilityService.setConsent(
      PrivacyCapability.onlineTiles,
      ConsentState.granted,
    );
    tempDir = await Directory.systemTemp.createTemp('map_denied_forever');
    MapTileCache.cacheDirForTesting = tempDir;
    MapTileCache.clientForTesting = MockClient((request) async {
      return http.Response.bytes(_onePxPng, 200);
    });
  });

  tearDown(() {
    MapTileCache.clientForTesting = null;
    MapTileCache.cacheDirForTesting = null;
    PrivacyCapabilityService.resetForTesting();
  });

  testWidgets('deniedForever opens app settings once across recenters', (
    tester,
  ) async {
    final fake = _DeniedForeverLocationService();
    final meetings = MeetingFinderService.sampleDirectory(44.9778, -93.2650);
    expect(
      meetings,
      isNotEmpty,
      reason: 'the screen needs seeded meetings to skip its init fetch',
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: MeetingMapScreen(
            initialMeetings: meetings,
            initialUserPosition: (44.9778, -93.2650),
            locationService: fake,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Init with a seeded position never resolves location.
    expect(
      fake.openAppSettingsCalls,
      0,
      reason: 'a seeded position must not prompt for settings on load',
    );

    // First recenter: the one prompt this denial gets.
    await tester.tap(find.byTooltip('Center on me'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(fake.openAppSettingsCalls, 1);

    // Second recenter: the prompt must NOT repeat.
    await tester.tap(find.byTooltip('Center on me'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      fake.openAppSettingsCalls,
      1,
      reason:
          'a permanent denial gets one settings prompt per denial — '
          'recentering must fail soft after that',
    );
    expect(tester.takeException(), isNull);
  });
}
