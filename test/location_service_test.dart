// test/location_service_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// P28 (x-m20): the Geolocator seam. The production implementation delegates
// to the static Geolocator API, which cannot run in a unit test, so these
// tests drive the fake through the denied/granted flows the screens branch
// on, and prove the production implementation's pure delegation
// (distanceBetween) matches Geolocator exactly.

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:recovery_for_all/services/location_service.dart';

/// Configurable fake for [LocationService]: permission state and fix are
/// set by the test; a null fix means "no fix available" (denied, or GPS
/// with no lock yet) and `getCurrentPosition` throws, as the real plugin
/// does when it cannot produce a fix.
class FakeLocationService implements LocationService {
  FakeLocationService({
    this.permission = LocationPermission.denied,
    this.requestResult = LocationPermission.denied,
    this.position,
    this.serviceEnabled = true,
  });

  LocationPermission permission;
  LocationPermission requestResult;
  Position? position;
  bool serviceEnabled;

  int checkPermissionCalls = 0;
  int requestPermissionCalls = 0;
  int getCurrentPositionCalls = 0;
  int openAppSettingsCalls = 0;

  @override
  Future<bool> isLocationServiceEnabled() async => serviceEnabled;

  @override
  Future<LocationPermission> checkPermission() async {
    checkPermissionCalls++;
    return permission;
  }

  @override
  Future<LocationPermission> requestPermission() async {
    requestPermissionCalls++;
    permission = requestResult;
    return requestResult;
  }

  @override
  Future<void> openAppSettings() async {
    openAppSettingsCalls++;
  }

  @override
  Future<Position?> getLastKnownPosition() async => position;

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    getCurrentPositionCalls++;
    final fix = position;
    if (fix == null) throw StateError('no fix available');
    return fix;
  }

  @override
  double distanceBetween(
    double startLatitude,
    double startLongitude,
    double endLatitude,
    double endLongitude,
  ) =>
      Geolocator.distanceBetween(
        startLatitude,
        startLongitude,
        endLatitude,
        endLongitude,
      );
}

Position _fix(double lat, double lng) => Position(
      latitude: lat,
      longitude: lng,
      timestamp: DateTime.utc(2026, 12, 6, 12),
      accuracy: 10,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );

void main() {
  group('FakeLocationService — denied', () {
    test('denied permission stays denied and yields no fix', () async {
      final fake = FakeLocationService();
      expect(await fake.checkPermission(), LocationPermission.denied);
      expect(await fake.requestPermission(), LocationPermission.denied);
      expect(fake.checkPermissionCalls, 1);
      expect(fake.requestPermissionCalls, 1);
      expect(fake.getCurrentPositionCalls, 0);
      await expectLater(fake.getCurrentPosition(), throwsStateError);
    });

    test('deniedForever is reported, never re-prompted by the fake', () async {
      final fake = FakeLocationService(
        requestResult: LocationPermission.deniedForever,
      );
      expect(await fake.checkPermission(), LocationPermission.denied);
      expect(await fake.requestPermission(), LocationPermission.deniedForever);
      expect(await fake.checkPermission(), LocationPermission.deniedForever);
    });

    test('location services off is distinct from permission denied', () async {
      final fake = FakeLocationService(serviceEnabled: false);
      expect(await fake.isLocationServiceEnabled(), isFalse);
      expect(await fake.checkPermission(), LocationPermission.denied);
    });
  });

  group('FakeLocationService — granted', () {
    test('granted permission returns the configured fix', () async {
      final fix = _fix(44.9778, -93.2650);
      final fake = FakeLocationService(
        permission: LocationPermission.whileInUse,
        position: fix,
      );
      expect(await fake.checkPermission(), LocationPermission.whileInUse);
      expect(fake.requestPermissionCalls, 0);
      final pos = await fake.getCurrentPosition(
        locationSettings:
            const LocationSettings(accuracy: LocationAccuracy.medium),
      );
      expect(pos.latitude, 44.9778);
      expect(pos.longitude, -93.2650);
      expect(await fake.getLastKnownPosition(), same(fix));
    });

    test('request upgrades denied to granted', () async {
      final fake = FakeLocationService(
        requestResult: LocationPermission.whileInUse,
        position: _fix(44.9778, -93.2650),
      );
      expect(await fake.checkPermission(), LocationPermission.denied);
      expect(await fake.requestPermission(), LocationPermission.whileInUse);
      expect((await fake.getCurrentPosition()).latitude, 44.9778);
    });
  });

  group('distanceBetween — pure delegation', () {
    test('fake and Geolocator agree, and one degree is ~111 km', () {
      const service = GeolocatorLocationService();
      final viaService = service.distanceBetween(0, 0, 0, 1);
      expect(viaService, Geolocator.distanceBetween(0, 0, 0, 1));
      expect(viaService, greaterThan(100000));
      expect(viaService, lessThan(112000));
    });
  });
}
