// lib/services/location_service.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:geolocator/geolocator.dart';

/// Injectable seam over the `geolocator` plugin's static API (P28, x-m20).
///
/// `Geolocator` is a static-only API, so a screen that calls it directly
/// cannot be tested with a denied/granted permission flow — every call
/// needs a real device or a platform-channel mock. Screens take a
/// [LocationService] (defaulting to [GeolocatorLocationService]) and tests
/// inject a fake. No behaviour change on device: the production
/// implementation delegates every call, argument for argument.
///
/// `distanceBetween` is pure math and stays directly callable through the
/// seam for the same reason; the one pre-existing direct call
/// (`native_resources_grid.dart`, also pure) is left alone.
abstract interface class LocationService {
  Future<bool> isLocationServiceEnabled();

  Future<LocationPermission> checkPermission();

  Future<LocationPermission> requestPermission();

  Future<void> openAppSettings();

  Future<Position?> getLastKnownPosition();

  Future<Position> getCurrentPosition({LocationSettings? locationSettings});

  double distanceBetween(
    double startLatitude,
    double startLongitude,
    double endLatitude,
    double endLongitude,
  );
}

/// Production implementation: delegates every call to [Geolocator].
class GeolocatorLocationService implements LocationService {
  const GeolocatorLocationService();

  @override
  Future<bool> isLocationServiceEnabled() =>
      Geolocator.isLocationServiceEnabled();

  @override
  Future<LocationPermission> checkPermission() =>
      Geolocator.checkPermission();

  @override
  Future<LocationPermission> requestPermission() =>
      Geolocator.requestPermission();

  @override
  Future<void> openAppSettings() => Geolocator.openAppSettings();

  @override
  Future<Position?> getLastKnownPosition() =>
      Geolocator.getLastKnownPosition();

  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) =>
      Geolocator.getCurrentPosition(locationSettings: locationSettings);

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
