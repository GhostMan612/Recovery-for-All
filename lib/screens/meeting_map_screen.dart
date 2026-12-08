// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_marker_cluster/flutter_map_marker_cluster.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/resources/external_launch_helper.dart';
import '../core/theme/app_colors.dart';
import '../core/meeting_radius_logic.dart';
import '../core/dashboard_providers.dart' show meetingRadiusProvider;
import '../core/privacy/privacy_capability.dart';
import '../database/recovery_database.dart';
import '../services/meeting_finder_service.dart';
import '../services/location_service.dart';
import '../services/map_tile_cache.dart';
import '../services/weather_service.dart';
import '../services/journal_crypto_service.dart';
import '../widgets/app_primitives.dart';
import '../widgets/footprint_trail.dart';
import '../features/navigator/application/meeting_journey_planner.dart';
import '../features/navigator/data/meeting_destination_adapter.dart';
import '../features/navigator/ui/widgets/journey_sheet.dart';
import '../features/navigator/data/atlas_dtos.dart';
import '../features/navigator/ui/widgets/journey_weather_card.dart';
import '../features/progression/application/recovery_action_coordinator.dart';
import '../features/progression/domain/recovery_action.dart';
import '../features/progression/domain/reward_policy.dart';
import '../features/navigator/ui/meeting_search_delegate.dart';
import '../features/navigator/domain/street_route.dart';
import '../features/navigator/application/street_route_provider.dart';
import '../features/navigator/ui/widgets/street_route_preview_sheet.dart';
import 'settings_screen.dart';

/// Meeting finder — keyless OSM map (flutter_map) with Sovereign-grade
/// controls: layer switcher (dark/light/satellite/topo), radius slider,
/// city filter, live/upcoming color tiers, compass + re-center, and a
/// live weather chip (Open-Meteo, keyless).
///
/// ConsumerStatefulWidget so the radius slider can publish to
/// [meetingRadiusProvider]; the dashboard's "In progress now" card reads the
/// same value. While this was a local field, the two surfaces could not agree
/// and the card quietly showed statewide meetings during a 2-mile search.
class MeetingMapScreen extends ConsumerStatefulWidget {
  final List<RecoveryMeeting> initialMeetings;
  final RecoveryDatabase? database;
  final StreetRouteProvider? streetRouteProvider;
  final MeetingJourneyPlanner? journeyPlanner;
  final (double, double)? initialUserPosition;

  /// Injectable location seam (P28, x-m20). Defaults to the real
  /// geolocator; tests inject a fake to drive denied/granted flows.
  final LocationService locationService;

  const MeetingMapScreen({
    super.key,
    required this.initialMeetings,
    this.database,
    this.streetRouteProvider,
    this.journeyPlanner,
    this.initialUserPosition,
    this.locationService = const GeolocatorLocationService(),
  });

  @override
  ConsumerState<MeetingMapScreen> createState() => _MeetingMapScreenState();
}

// ---- layer definitions (Sovereign Mantle pattern: independent toggles) ----

class _MapLayer {
  final String id;
  final String label;
  final String urlTemplate;
  final List<String> subdomains;
  const _MapLayer(this.id, this.label, this.urlTemplate,
      {this.subdomains = const []});
}

class _MeetingMapScreenState extends ConsumerState<MeetingMapScreen> {
  final MapController _mapController = MapController();

  /// Resolved device position as (lat, lng); null until a fix lands.
  /// (Plain record — Position's many required fields aren't needed.)
  (double, double)? _currentPosition;
  bool _isLoading = true;
  String _loadStage = 'Finding you…';
  bool _showMapView = false;

  /// Wide layout (P11): at or above this width the meeting list and the map
  /// sit side-by-side instead of toggling. Same value as the dashboard's
  /// adaptive-navigation breakpoint (P10).
  static const double _wideBreakpoint = 600;

  /// Width of the meeting-list rail in the wide side-by-side layout.
  static const double _listRailWidth = 360;

  /// Whether the wide side-by-side layout applies for [context].
  bool _isWideLayout(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= _wideBreakpoint;

  /// The map is visible when the user toggled to it, or always on wide
  /// layouts, where it sits beside the list. Weather only loads for a
  /// visible map, so this (not `_showMapView` alone) gates it.
  bool _isMapVisible(BuildContext context) =>
      _showMapView || _isWideLayout(context);
  JourneyOption? _selectedJourneyOption;
  StreetRoute? _selectedStreetRoute;
  late StreetRouteProvider _streetRouteProvider =
      widget.streetRouteProvider ?? const OfflineStreetRouteProvider();
  late final MeetingJourneyPlanner _journeyPlanner =
      widget.journeyPlanner ?? MeetingJourneyPlanner();
  String? _activeJourneyRequestId;
  JourneyCancellationToken? _activeCancellationToken;
  RecoveryMeeting? _selectedMeeting;
  (double, double)? _manualOrigin;

  // Filters. Seeded from the shared provider in initState so the map opens
  // showing the radius the dashboard is already using.
  late double _radiusMi = MeetingRadiusPrefs.defaultRadiusMiles;
  String _cityFilter = 'All';
  bool _showAllTime = false;
  List<RecoveryMeeting> _base = [];
  String? _loadError;

  // Layers — Sovereign Mantle pattern: independent toggles, stackable.
  // First active layer = base; subsequent = overlays rendered on top.
  final Set<String> _activeLayers = {'osm'}; // Default to OSM instead of dark

  static const List<_MapLayer> _availableLayers = [
    // Esri Canvas (keyless, no API key required) - replaces Carto
    _MapLayer('dark', 'Dark',
        'https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Dark_Gray_Base/MapServer/tile/{z}/{y}/{x}'),
    _MapLayer('light', 'Light',
        'https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Light_Gray_Base/MapServer/tile/{z}/{y}/{x}'),
    _MapLayer('sat', 'Satellite',
        'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}'),
    _MapLayer('topo', 'Topo', 'https://a.tile.opentopomap.org/{z}/{x}/{y}.png',
        subdomains: ['a', 'b', 'c']),
    _MapLayer('osm', 'OSM', 'https://a.tile.openstreetmap.org/{z}/{x}/{y}.png',
        subdomains: ['a', 'b', 'c']),
  ];

  String? _weatherChip;
  // Vector icon for the weather chip, from WeatherService.weatherIcon.
  // The chip label is text only; the condition is drawn as an Icon, never
  // a system glyph (invariant 12).
  IconData? _weatherIcon;
  String _locationDebug = '';
  /// Fail-soft-once budget (T2): `deniedForever` may only open app settings
  /// once per denial. Every recenter re-runs [_resolveLocation], and without
  /// this the OS settings page re-opened on every tap after a permanent
  /// denial. Reset when the permission state leaves `deniedForever`, so a
  /// NEW permanent denial still gets its one prompt.
  bool _deniedForeverPromptShown = false;
  bool _downloading = false;
  List<Marker> _cachedMarkers = [];
  List<Marker> _userMarkers = [];
  List<Marker> _meetingMarkers = [];

  static const double _maxRadiusMi = MeetingRadiusPrefs.maxRadiusMiles;
  static const double _miToKm = 1.60934;

  @override
  void initState() {
    super.initState();
    // Adopt the persisted radius. Safe in initState: Riverpod's ref is
    // available there, and setRadiusMiles only guards against a no-op write.
    _radiusMi = ref.read(meetingRadiusProvider).radiusMiles;
    _initialize();
  }

  @override
  void dispose() {
    _cancelActiveJourney();
    _mapController.dispose();
    super.dispose();
  }

  void _cancelActiveJourney() {
    _activeCancellationToken?.cancel();
    _activeCancellationToken = null;
    _activeJourneyRequestId = null;
  }

  // ------------------------------------------------------------------
  // Init + location
  // ------------------------------------------------------------------

  Future<void> _initialize() async {
    if (widget.initialUserPosition != null) {
      _currentPosition = widget.initialUserPosition;
      if (widget.initialMeetings.isNotEmpty) {
        _base = List.of(widget.initialMeetings);
        _isLoading = false;
        return;
      }
    }
    if (widget.streetRouteProvider != null) {
      _streetRouteProvider = widget.streetRouteProvider!;
    } else {
      _streetRouteProvider = await DevRoutingConfig.resolveProvider();
    }
    // Staged loading: the screen must always *feel* alive — each stage
    // shows for at least 400 ms so it never flashes by unreadably.
    await _stage('Finding you…');
    final pos = await _resolveLocation();
    // Store the fix so _me (user pin, distances, recenter) comes alive.
    _currentPosition = pos;
    if (mounted) setState(() {});
    await _stage('Fetching meetings…');
    final (lat, lng) = pos ?? const (44.9778, -93.2650);
    await _load(lat, lng);
    await _stage('Rendering map');
  }

  /// Shows [label] as the load stage, holding it on screen >= 400 ms.
  Future<void> _stage(String label) async {
    final sw = Stopwatch()..start();
    if (mounted) setState(() => _loadStage = label);
    final floor = const Duration(milliseconds: 400) - sw.elapsed;
    if (floor > Duration.zero) await Future<void>.delayed(floor);
  }

  Future<(double, double)?> _resolveLocation({bool forceFresh = false}) async {
    try {
      // Location SERVICES off (GPS toggle) is not a permission problem —
      // surface it distinctly instead of a generic failure.
      final serviceOn = await widget.locationService.isLocationServiceEnabled();
      if (!serviceOn) {
        if (mounted) {
          setState(() =>
              _locationDebug = 'Location services OFF — enable GPS and retry');
        }
        return null;
      }

      var permission = await widget.locationService.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await widget.locationService.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        // Only the OS app-settings page can undo this one — and only ONCE
        // per denial. Recenter re-runs this resolver, so an unguarded call
        // re-opened settings on every tap after a permanent denial. After
        // the one prompt the debug line below is the only trace.
        if (!_deniedForeverPromptShown) {
          _deniedForeverPromptShown = true;
          await widget.locationService.openAppSettings();
        }
      } else {
        // A later grant (or a fresh non-forever denial) resets the
        // once-per-denial budget, so a NEW permanent denial still gets its
        // one prompt.
        _deniedForeverPromptShown = false;
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted) {
          setState(() => _locationDebug = 'Permission: $permission');
        }
        return null;
      }

      // Fast path: last-known position (instant if GPS was used recently).
      // Skipped on explicit recenter — the user asked for a FRESH fix.
      if (!forceFresh) {
        final last = await widget.locationService.getLastKnownPosition();
        if (last != null &&
            DateTime.now().millisecondsSinceEpoch -
                    last.timestamp.millisecondsSinceEpoch <
                5 * 60 * 1000) {
          if (mounted) {
            setState(() => _locationDebug =
                'Last known: ${last.latitude.toStringAsFixed(4)}, ${last.longitude.toStringAsFixed(4)}');
          }
          unawaited(cacheLocation(last.latitude, last.longitude));
          return (last.latitude, last.longitude);
        }
      }

      // Cold GPS fix — generous timeout for first lock.
      final pos = await widget.locationService.getCurrentPosition(
        locationSettings:
            const LocationSettings(accuracy: LocationAccuracy.medium),
      ).timeout(const Duration(seconds: 20));
      if (mounted) {
        setState(() => _locationDebug =
            'GPS: ${pos.latitude.toStringAsFixed(4)}, ${pos.longitude.toStringAsFixed(4)}');
      }
      unawaited(cacheLocation(pos.latitude, pos.longitude));
      return (pos.latitude, pos.longitude);
    } catch (e) {
      // Fresh fix failed (cold GPS, timeout, etc). A STALE fix still
      // beats dropping the user in Minneapolis — cascade before giving up.
      try {
        final last = await widget.locationService.getLastKnownPosition();
        if (last != null) {
          final ageMin =
              DateTime.now().difference(last.timestamp).inMinutes;
          if (mounted) {
            setState(() => _locationDebug =
                'Stale fix (${ageMin}m old): ${last.latitude.toStringAsFixed(4)}, ${last.longitude.toStringAsFixed(4)} — tap for details');
          }
          unawaited(cacheLocation(last.latitude, last.longitude));
          return (last.latitude, last.longitude);
        }
      } catch (_) {}
      if (mounted) {
        setState(() => _locationDebug = 'GPS FAILED: $e — tap for details');
      }
        return null;
    }
  }

  Future<void> _load(double lat, double lng) async {
    // Read the layout before the first await: context must not be used
    // across the async gap below (use_build_context_synchronously).
    final mapVisible = _isMapVisible(context);
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      _base = await _fetch(lat, lng);
    } catch (e) {
      _loadError = 'Could not load directory — cached/sample data shown.';
    }
    if (mounted) setState(() => _isLoading = false);
    _rebuildMarkers();
    if (mapVisible) _loadWeather();
  }

  Future<List<RecoveryMeeting>> _fetch(double lat, double lng) async {
    return MeetingFinderService().findNearbyMeetings(
      lat,
      lng,
      radiusKm: _radiusMi * _miToKm, // Use current radius filter
      upcomingOnly: !_showAllTime,
    );
  }

  // ------------------------------------------------------------------
  // Derived data
  // ------------------------------------------------------------------

  (double, double)? get _me => _currentPosition;

  double _distanceMi(RecoveryMeeting m, (double, double) me) {
    if (!m.hasLocation) return double.infinity;
    return MeetingFinderService()
            .distanceKm(me.$1, me.$2, m.latitude, m.longitude) /
        _miToKm;
  }

  String? _cityOf(RecoveryMeeting m) {
    if (m.address.startsWith('Online')) return 'Online';
    final parts = m.address.split(',').map((e) => e.trim()).toList();
    for (final part in parts) {
      if (part.endsWith(', MN') || part == 'MN') {
        final idx = parts.indexOf(part);
        if (idx > 0) return parts[idx - 1];
      }
    }
    final mn = parts.where((p) => p.contains('MN')).toList();
    if (mn.isNotEmpty) {
      final i = parts.indexOf(mn.first);
      if (i > 0) return parts[i - 1];
    }
    return null;
  }

  List<String> get _cityOptions {
    final counts = <String, int>{};
    for (final m in _base) {
      final city = _cityOf(m);
      if (city != null && city.isNotEmpty) counts[city] = (counts[city] ?? 0) + 1;
    }
    final cities = counts.keys.toList()..sort();
    return ['All', ...cities];
  }

  List<RecoveryMeeting> get _visible {
    final me = _me;
    final selected = _selectedMeeting;
    return _base.where((m) {
      if (selected != null && m.id == selected.id) return true;
      final city = _cityOf(m) ?? 'Unknown';
      if (_cityFilter != 'All' && city != _cityFilter) return false;
      if (m.hasLocation && me != null) return _distanceMi(m, me) <= _radiusMi;
      return true;
    }).toList();
  }

  // ------------------------------------------------------------------
  // Weather
  // ------------------------------------------------------------------

  Future<void> _loadWeather() async {
    final consent = ref.read(privacyCapabilityProvider).isGranted(PrivacyCapability.remoteWeather);
    if (!consent) {
      if (mounted) {
        setState(() {
          _weatherChip = 'Weather off';
          _weatherIcon = null;
        });
      }
      return;
    }
    try {
      final me = _me;
      final lat = me?.$1 ?? 44.9778;
      final lng = me?.$2 ?? -93.2650;
      final result = await WeatherService.fetchWeather(lat: lat, lng: lng);
      if (!mounted) return;
      if (result.isAvailable) {
        setState(() {
          _weatherChip = '${result.temperatureF?.round()}°F';
          _weatherIcon = result.weatherIcon;
        });
      } else if (result.isDisabled) {
        setState(() {
          _weatherChip = 'Weather off';
          _weatherIcon = null;
        });
      } else {
        setState(() {
          _weatherChip = 'Weather unavailable';
          _weatherIcon = null;
        });
      }
    } catch (_) {}
  }

  Future<void> _promptEnableWeather() async {
    final enable = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        title: Text(
          'Enable Weather Updates',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          '${PrivacyCapability.remoteWeather.disclosure.description}\n\n'
          'Transmitted: ${PrivacyCapability.remoteWeather.disclosure.transmittedData}\n'
          'Recipient: ${PrivacyCapability.remoteWeather.disclosure.recipient}',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 13,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancel',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              final ok = await ref.read(privacyCapabilityProvider.notifier).setConsent(
                    PrivacyCapability.remoteWeather,
                    ConsentState.granted,
                  );
              if (ctx.mounted) Navigator.pop(ctx, ok);
            },
            child: const Text('Enable Weather'),
          ),
        ],
      ),
    );
    if (enable == true) {
      await _loadWeather();
    }
  }

  Future<bool> _promptEnableTiles() async {
    final enable = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        title: Text(
          'Enable Online Map Tiles',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          '${PrivacyCapability.onlineTiles.disclosure.description}\n\n'
          'Transmitted: ${PrivacyCapability.onlineTiles.disclosure.transmittedData}\n'
          'Recipient: ${PrivacyCapability.onlineTiles.disclosure.recipient}',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 13,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancel',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              final ok = await ref.read(privacyCapabilityProvider.notifier).setConsent(
                    PrivacyCapability.onlineTiles,
                    ConsentState.granted,
                  );
              if (ctx.mounted) Navigator.pop(ctx, ok);
            },
            child: const Text('Enable Tiles'),
          ),
        ],
      ),
    );
    return enable ?? false;
  }

  // ------------------------------------------------------------------
  // Map controls
  // ------------------------------------------------------------------

  Future<void> _recenter() async {
    // Explicit recenter = fresh GPS fix, never the stale cache.
    final pos = await _resolveLocation(forceFresh: true);
    if (!mounted) return;
    if (pos != null) {
      setState(() {
        _currentPosition = pos;
        _manualOrigin = null;
      });
      _rebuildMarkers(); // user pin + distances recompute
      _mapController.move(ll.LatLng(pos.$1, pos.$2), 14);
    }
  }

  void _resetNorth() {
    try {
      _mapController.rotate(0);
    } catch (_) {}
  }

  ll.LatLng get _mapCenter => _me != null
      ? ll.LatLng(_me!.$1, _me!.$2)
      : _firstPinOrTwinCities();

  ll.LatLng _firstPinOrTwinCities() {
    for (final m in _visible) {
      if (m.hasLocation) return ll.LatLng(m.latitude, m.longitude);
    }
    return const ll.LatLng(44.9778, -93.2650);
  }

  // ------------------------------------------------------------------
  // Directions + attendance
  // ------------------------------------------------------------------

  Future<void> _promptManualOrigin(RecoveryMeeting meeting) async {
    const hubs = [
      ('Minneapolis Alano Club', 44.9606, -93.2778),
      ('Nicollet Mall & 7th St', 44.9765, -93.2725),
      ('Saint Paul Union Depot', 44.9482, -93.0863),
      ('Uptown Transit Station', 44.9484, -93.2982),
    ];

    final picked = await showDialog<(double, double)>(
      context: context,
      builder: (dialogCtx) => SimpleDialog(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        title: Text(
          'Choose Starting Point',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.bold,
          ),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            child: Text(
              'Select a transit hub to plan routes without device GPS:',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 13,
              ),
            ),
          ),
          for (final hub in hubs)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogCtx, (hub.$2, hub.$3)),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Icon(Icons.place_outlined, color: Theme.of(context).colorScheme.primary, size: 20),
                    const SizedBox(width: 12),
                    Text(
                      hub.$1,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );

    if (picked != null && mounted) {
      setState(() => _manualOrigin = picked);
      await _openDirections(meeting);
    }
  }

  Future<bool> _ensureRemoteRoutingConsent() async {
    final consent = ref.read(privacyCapabilityProvider).isGranted(PrivacyCapability.remoteRouting);
    if (consent) return true;

    final proceed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        title: Text(
          'Online Street Routing',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          '${PrivacyCapability.remoteRouting.disclosure.description}\n\n'
          'Transmitted: ${PrivacyCapability.remoteRouting.disclosure.transmittedData}\n'
          'Recipient: ${PrivacyCapability.remoteRouting.disclosure.recipient}',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 13,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancel',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              final ok = await ref.read(privacyCapabilityProvider.notifier).setConsent(
                    PrivacyCapability.remoteRouting,
                    ConsentState.granted,
                  );
              if (ctx.mounted) Navigator.pop(ctx, ok);
            },
            child: const Text('Allow & Calculate'),
          ),
        ],
      ),
    );
    return proceed == true;
  }

  Future<bool> _ensureExternalNavigationConsent() async {
    final consent = ref.read(privacyCapabilityProvider).isGranted(PrivacyCapability.externalNavigation);
    if (consent) return true;

final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
          title: Text(
            'External Navigation',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Text(
            '${PrivacyCapability.externalNavigation.disclosure.description}\n\n'
            'Transmitted: ${PrivacyCapability.externalNavigation.disclosure.transmittedData}\n'
            'Recipient: ${PrivacyCapability.externalNavigation.disclosure.recipient}',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(
                'Cancel',
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                final ok = await ref.read(privacyCapabilityProvider.notifier).setConsent(
                      PrivacyCapability.externalNavigation,
                      ConsentState.granted,
                    );
                if (ctx.mounted) Navigator.pop(ctx, ok);
              },
              child: const Text('Allow & Open'),
            ),
          ],
        ),
      );
      return proceed == true;
  }

  Future<({PlannedMeetingJourneyResult planResult, JourneyWeatherData? weatherData})>
  _prepareDirections(
    RecoveryMeeting meeting, {
    required JourneyPlanningMode planningMode,
    required String requestId,
    required JourneyCancellationToken cancellationToken,
  }) async {
    Future<JourneyWeatherData?> loadWeather() async {
      if (!meeting.hasLocation ||
          !ref.read(privacyCapabilityProvider).isGranted(PrivacyCapability.remoteWeather)) {
        return null;
      }
      try {
        final weatherResult = await WeatherService.fetchWeather(
          lat: meeting.latitude,
          lng: meeting.longitude,
        ).timeout(const Duration(seconds: 4));
        if (weatherResult.isAvailable) {
          return JourneyWeatherData(
            temperatureFahrenheit: weatherResult.temperatureF,
            conditionSummary: weatherResult.summary ?? 'Forecast available',
            source: 'Open-Meteo',
            fetchedAt: DateTime.now(),
            isStale: false,
          );
        }
      } catch (_) {}
      return null;
    }

    Future<bool> checkStale() async {
      try {
        return await MeetingFinderService().isCacheStale();
      } catch (_) {
        return false;
      }
    }

    final weatherFuture = loadWeather();
    final staleFuture = checkStale();

    final isStale = await staleFuture;
    final destination = MeetingDestinationAdapter.fromRecoveryMeeting(
      meeting,
      freshness: isStale ? 'stale' : 'fresh',
    );
    // An explicit manual starting point selected by the user overrides GPS
    // (critical when device GPS is out-of-coverage or >1.5 km from any stop).
    final originLat = _manualOrigin?.$1 ?? _currentPosition?.$1;
    final originLon = _manualOrigin?.$2 ?? _currentPosition?.$2;

    final planResult = await _journeyPlanner.planJourneyForMeeting(
      destination: destination,
      originLat: originLat,
      originLon: originLon,
      planningMode: planningMode,
      requestId: requestId,
      cancellationToken: cancellationToken,
    );
    final weatherData = cancellationToken.isCanceled ? null : await weatherFuture;
    return (planResult: planResult, weatherData: weatherData);
  }

  Future<void> _openDirections(
    RecoveryMeeting meeting, {
    JourneyPlanningMode planningMode = JourneyPlanningMode.arriveBeforeMeeting,
  }) async {
    if (!mounted) return;
    _cancelActiveJourney();

    final requestId = _journeyPlanner.allocateRequestId(meeting.id);
    final token = JourneyCancellationToken();
    _activeJourneyRequestId = requestId;
    _activeCancellationToken = token;

    var planCompleted = false;
    var cancelDispatched = false;
    void cancelIfInFlight() {
      if (cancelDispatched || planCompleted) return;
      cancelDispatched = true;
      token.cancel();
      if (_activeJourneyRequestId == requestId) {
        _activeJourneyRequestId = null;
        _activeCancellationToken = null;
      }
    }

    final directionsFuture = _prepareDirections(
      meeting,
      planningMode: planningMode,
      requestId: requestId,
      cancellationToken: token,
    ).whenComplete(() {
      planCompleted = true;
      if (_activeJourneyRequestId == requestId) {
        _activeJourneyRequestId = null;
        _activeCancellationToken = null;
      }
    });

    try {
      await showModalBottomSheet<void>(
        showDragHandle: true,
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (sheetCtx) => FutureBuilder<
          ({PlannedMeetingJourneyResult planResult, JourneyWeatherData? weatherData})
        >(
          future: directionsFuture,
          builder: (_, snapshot) {
            if (snapshot.connectionState != ConnectionState.done ||
                !snapshot.hasData) {
              final colorScheme = Theme.of(sheetCtx).colorScheme;
              final textTheme = Theme.of(sheetCtx).textTheme;
              return SafeArea(
                child: Container(
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainer,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                  ),
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                meeting.name,
                                style: textTheme.titleMedium?.copyWith(
                                  color: colorScheme.onSurface,
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            IconButton(
                              icon: Icon(
                                Icons.close,
                                color: colorScheme.onSurfaceVariant,
                              ),
                              tooltip: 'Close',
                              onPressed: () {
                                cancelIfInFlight();
                                Navigator.pop(sheetCtx);
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (snapshot.hasError)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            child: Text(
                              'Unable to prepare transit directions right now.',
                              style: textTheme.bodyMedium?.copyWith(
                                color: colorScheme.error,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          )
                        else
                          const AppLoadingState(
                            message: 'Planning transit route…',
                          ),
                        if (meeting.hasLocation) ...[
                          const SizedBox(height: 12),
                          ElevatedButton.icon(
                            onPressed: () async {
                              cancelIfInFlight();
                              Navigator.pop(sheetCtx);
                              await _launchExternalDirections(
                                meeting,
                                travelMode: 'walking',
                              );
                            },
                            icon: const Icon(Icons.directions),
                            label: const Text(
                              'Open External Directions (Google Maps)',
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              );
            }

            final data = snapshot.data!;
            return SafeArea(
              child: JourneySheet(
                planResult: data.planResult,
                weather: data.weatherData,
                selectedJourneyId: _selectedJourneyOption?.journeyId,
                onTogglePlanningMode: (newMode) {
                  Navigator.pop(sheetCtx);
                  _openDirections(meeting, planningMode: newMode);
                },
                onSelectOption: (option) {
                  Navigator.pop(sheetCtx);
                  if (!mounted) return;
                  setState(() {
                    _selectedJourneyOption = option;
                    _selectedStreetRoute = null;
                    _selectedMeeting = meeting;
                    _showMapView = true;
                  });
                  if (meeting.hasLocation) {
                    _mapController.move(
                      ll.LatLng(meeting.latitude, meeting.longitude),
                      13.0,
                    );
                  }
                },
                onSelectManualOrigin: () {
                  Navigator.pop(sheetCtx);
                  _promptManualOrigin(meeting);
                },
                onOpenFeedSettings: widget.database == null
                    ? null
                    : () {
                        Navigator.pop(sheetCtx);
                        if (!mounted) return;
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => SettingsScreen(database: widget.database!),
                          ),
                        );
                      },
                onLaunchExternalDirections: () async {
                  Navigator.pop(sheetCtx);
                  await _launchExternalDirections(meeting, travelMode: 'walking');
                },
                onLaunchModeDirections: (mode) async {
                  Navigator.pop(sheetCtx);
                  if (mode == 'walking' || mode == 'driving') {
                    await _requestStreetRoute(
                      meeting,
                      mode: mode == 'walking'
                          ? StreetRouteMode.walking
                          : StreetRouteMode.driving,
                    );
                  } else {
                    await _launchExternalDirections(meeting, travelMode: mode);
                  }
                },
              ),
            );
          },
        ),
      );
    } finally {
      cancelIfInFlight();
    }
  }

  Future<void> _requestStreetRoute(
    RecoveryMeeting meeting, {
    required StreetRouteMode mode,
  }) async {
    // An explicit manual starting point selected by the user overrides GPS
    // (critical when device GPS is out-of-coverage or >1.5 km from any stop).
    final originLat = _manualOrigin?.$1 ?? _currentPosition?.$1;
    final originLon = _manualOrigin?.$2 ?? _currentPosition?.$2;

    if (originLat == null || originLon == null) {
      await _promptManualOrigin(meeting);
      return;
    }

    if (!meeting.hasLocation) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
          content: const Text('This meeting does not have physical location coordinates.'),
        ),
      );
      return;
    }

    if (_streetRouteProvider.isRemote) {
      final consentOk = await _ensureRemoteRoutingConsent();
      if (!consentOk) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
              content: const Text('Online street routing was not authorized.'),
            ),
          );
        }
        return;
      }
    }

    final result = await _streetRouteProvider.calculateRoute(
      mode: mode,
      originLat: originLat,
      originLon: originLon,
      destinationLat: meeting.latitude,
      destinationLon: meeting.longitude,
    );

    if (!mounted) return;

    if (result.isSuccess && result.route != null) {
      setState(() {
        _selectedStreetRoute = result.route;
        _selectedJourneyOption = null;
        _selectedMeeting = meeting;
        _showMapView = true;
      });

      _mapController.move(ll.LatLng(meeting.latitude, meeting.longitude), 14.0);
      await _showStreetRouteSheet(result.route!, meeting);
    } else {
      final reason = result.errorMessage ?? 'Street routing engine is currently unavailable.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
          content: Text(
            reason,
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          ),
          action: SnackBarAction(
            label: 'Google Maps',
            textColor: Theme.of(context).colorScheme.primary,
            onPressed: () => _launchExternalDirections(
              meeting,
              travelMode: mode == StreetRouteMode.walking ? 'walking' : 'driving',
            ),
          ),
          duration: const Duration(seconds: 6),
        ),
      );
    }
  }

  Future<void> _showStreetRouteSheet(StreetRoute route, RecoveryMeeting meeting) async {
    await showModalBottomSheet<void>(
      showDragHandle: true,
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => SafeArea(
        child: StreetRoutePreviewSheet(
          route: route,
          onShowOnMap: () => Navigator.pop(sheetCtx),
          onOpenExternalNavigation: () async {
            Navigator.pop(sheetCtx);
            await _launchExternalDirections(
              meeting,
              travelMode: route.mode == StreetRouteMode.walking ? 'walking' : 'driving',
            );
          },
        ),
      ),
    );
  }

  Future<void> _openSearch() async {
    final selected = await showSearch<RecoveryMeeting?>(
      context: context,
      delegate: MeetingSearchDelegate(
        meetings: _base,
        userLocation: _currentPosition,
      ),
    );

    if (selected != null && mounted) {
      await _selectAndFocusMeeting(selected);
    }
  }

  Future<void> _selectAndFocusMeeting(RecoveryMeeting meeting) async {
    setState(() {
      _selectedMeeting = meeting;
      _showMapView = true;
      final meetingCity = _cityOf(meeting);
      if (_cityFilter != 'All' && meetingCity != null && meetingCity != _cityFilter) {
        _cityFilter = 'All';
      }
    });

    _rebuildMarkers();

    if (meeting.hasLocation) {
      _mapController.move(ll.LatLng(meeting.latitude, meeting.longitude), 15.0);
      await _openDirections(meeting);
    } else {
      _showMeetingDetails(meeting);
    }
  }

  Future<void> _launchExternalDirections(
    RecoveryMeeting meeting, {
    String travelMode = 'walking',
  }) async {
    final consentOk = await _ensureExternalNavigationConsent();
    if (!consentOk || !mounted) return;

    final Uri uri;
    if (meeting.hasLocation) {
      final lat = meeting.latitude;
      final lon = meeting.longitude;
      uri = Uri.parse(
          'https://www.google.com/maps/dir/?api=1&destination=$lat,$lon&travelmode=$travelMode');
    } else {
      final query = Uri.encodeComponent(meeting.address);
      uri = Uri.parse('https://www.google.com/maps/search/?api=1&query=$query');
    }
    await ExternalLaunchHelper.openUri(
      context,
      uri,
      label: 'external directions',
    );
  }

  Future<void> _joinOnlineMeeting(String url) async {
    await ExternalLaunchHelper.openUrl(
      context,
      url,
      label: 'online meeting link',
    );
  }

  Future<void> _logAttended(RecoveryMeeting meeting) async {
    final now = DateTime.now();

    // Time-window validation: must be within ±30 minutes of scheduled start time
    if (meeting.isDated) {
      final nextOcc = MeetingFinderService.nextOccurrence(meeting, now);
      if (nextOcc == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
            content: const Text(
              'Unable to determine meeting schedule. Please try again later.',
            ),
          ),
        );
        return;
      }
      final diff = now.difference(nextOcc).abs();
      if (diff > const Duration(minutes: 30)) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
            content: const Text(
              'You can only check in within 30 minutes of the meeting\'s scheduled time.',
            ),
          ),
        );
        return;
      }
    }

    // Geo-verification: must be within 150m of meeting location + mock detection
    if (meeting.hasLocation) {
      try {
        final pos = await widget.locationService.getCurrentPosition(
          locationSettings:
              const LocationSettings(accuracy: LocationAccuracy.high),
        ).timeout(const Duration(seconds: 15));

        // Mock location detection (geolocator 14+)
        if (pos.isMocked) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
              content: const Text(
                'Mock location detected. Please disable location spoofing.',
              ),
            ),
          );
          return;
        }

        const double maxDistanceMeters = 150.0;
        final distanceM = widget.locationService.distanceBetween(
          pos.latitude,
          pos.longitude,
          meeting.latitude,
          meeting.longitude,
        );
        if (distanceM > maxDistanceMeters) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
              content: const Text(
                'You\'re a bit too far from this meeting to check in (within 150m required).',
              ),
            ),
          );
          return;
        }
      } catch (_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
            content: const Text(
              'Unable to verify location. Please enable GPS and try again.',
            ),
          ),
        );
        return;
      }
    }

    if (!mounted) return;

    // Rule R3 Reflection Sheet — quick-tag chips + optional text
    final reflectionData = await _showReflectionSheet(meeting);
    if (reflectionData == null) return;

    final db = widget.database;
    if (db != null) {
      final rawContent =
          '[Meeting] ${meeting.name}: ${reflectionData.tag}${reflectionData.text.isNotEmpty ? ' — ${reflectionData.text}' : ''}';
      try {
        final existing = await db.getRecentJournals();
        final key = await JournalCryptoService.loadMasterKey(
          hasExistingEntries: existing.isNotEmpty,
        );
        final encryptedContent = await JournalCryptoService.encrypt(rawContent, key);
        await db.addJournalEntry(JournalEntry(
          id: 'meeting_${DateTime.now().millisecondsSinceEpoch}',
          timestamp: DateTime.now().millisecondsSinceEpoch,
          moodRating: 4,
          contentEncrypted: encryptedContent,
          isSyncedToCloud: false,
        ));
      } catch (e) {
        debugPrint('[MeetingMap] Optional journal logging skipped due to encryption error: $e');
      }

      final coordinator = RecoveryActionCoordinator(
        database: db,
        enableQuests: true,
      );
      final dayKey = now.toIso8601String().substring(0, 10);
      final safeId = meeting.id.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
      final eventId = 'meeting_${safeId}_$dayKey';
      final action = RecoveryAction(
        eventId: eventId,
        actionType: RecoveryActionType.meetingSelfReport,
        createdAtUtcMs: DateTime.now().toUtc().millisecondsSinceEpoch,
        origin: ActionOrigin.localUi,
        redactedMeta: RedactedActionMeta(intentId: meeting.name),
      );
      final result = await coordinator.processAction(action);

      if (!mounted) return;
      final alreadyDone = result.outcome == RewardOutcome.alreadyApplied;
      final sparks = result.sparksAwarded;
      final xp = result.xpAwarded;
      final levelSuffix = result.leveledUp ? ' • LEVEL UP!' : '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
          content: Text(
            alreadyDone
                ? 'Reflection saved (attendance for this meeting already logged today)'
                : sparks > 0
                    ? 'Reflection saved · +$sparks Sparks · +$xp XP$levelSuffix${result.raidSuffix}'
                    : 'Reflection saved · +$xp XP$levelSuffix${result.raidSuffix}',
          ),
        ),
      );
    }
  }

  /// Rule R3: Quick-tag reflection sheet for meeting attendance
  Future<_ReflectionData?> _showReflectionSheet(RecoveryMeeting meeting) async {
    const tags = [
      'Listened & Supported',
      'Shared my truth',
      'Connected with a peer/sponsor',
      'Needed a safe space',
    ];
    String? selectedTag;
    final textController = TextEditingController();

    return showModalBottomSheet<_ReflectionData>(
      showDragHandle: true,
      context: context,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => Padding(
          padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Meeting Reflection',
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 18,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text(
                  'How did "${meeting.name}" feel today? Pick one, then add a note if you want.',
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13, height: 1.4)),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final tag in tags)
                    FilterChip(
                      label: Text(tag,
                          style: TextStyle(
                              fontSize: 13,
                              // onPrimary when selected, not Colors.white:
                              // the selected fill is `primary`, which is a
                              // LIGHT tone in light mode. The unselected
                              // branch keeps onSurfaceVariant over
                              // surfaceContainer, which is already correct.
                              color: selectedTag == tag
                                  ? Theme.of(context).colorScheme.onPrimary
                                  : Theme.of(context).colorScheme.onSurfaceVariant)),
                      selected: selectedTag == tag,
                      selectedColor: Theme.of(context).colorScheme.primary,
                      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
                      // Same reasoning: the checkmark sits on `primary`.
                      checkmarkColor: Theme.of(context).colorScheme.onPrimary,
                      onSelected: (on) {
                        setSheet(() => selectedTag = on ? tag : null);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: textController,
                maxLines: 2,
                style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 14),
                decoration: InputDecoration(
                  hintText: 'One takeaway from today… (optional)',
                  hintStyle: TextStyle(color: Theme.of(context).colorScheme.outline),
                  filled: true,
                  fillColor: Theme.of(context).colorScheme.surfaceContainer,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Theme.of(context).colorScheme.primary),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Theme.of(context).colorScheme.onPrimary,
                      disabledBackgroundColor: Theme.of(context).colorScheme.outlineVariant,
                      disabledForegroundColor: Theme.of(context).colorScheme.outline),
                  onPressed: selectedTag == null
                      ? null
                      : () => Navigator.pop(
                          sheetContext,
                          _ReflectionData(
                              tag: selectedTag!, text: textController.text.trim())),
                  child: const Text('Confirm Attendance (+20 XP · +8✦)',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showMeetingDetails(RecoveryMeeting meeting) {
    if (_selectedMeeting != null && _selectedMeeting!.id != meeting.id) {
      setState(() {
        _selectedJourneyOption = null;
        _selectedStreetRoute = null;
        _selectedMeeting = meeting;
      });
    }
    final now = DateTime.now();
    final live = MeetingFinderService.isInProgress(meeting, now);
    final label = MeetingFinderService.upcomingLabel(meeting, now);
    showModalBottomSheet<void>(
      showDragHandle: true,
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(meeting.name,
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 18,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text('${live ? 'LIVE NOW · ' : ''}$label · ${meeting.type}',
                  style: TextStyle(
                      color: live ? Theme.of(context).colorScheme.tertiary : Theme.of(context).colorScheme.primary,
                      fontSize: 13,
                      fontWeight: live ? FontWeight.bold : FontWeight.w500)),
              const SizedBox(height: 8),
              Text(meeting.address,
                  style:
                      TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
              const SizedBox(height: 16),
              if (widget.database != null) ...[
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.tertiary,
                        foregroundColor: Theme.of(context).colorScheme.onTertiary),
                    icon: const Icon(Icons.how_to_reg_outlined),
                    label: const Text('I attended — reflect'),
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      _logAttended(meeting);
                    },
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (meeting.conferenceUrl != null &&
                  meeting.conferenceUrl!.trim().isNotEmpty) ...[
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.brandZoom,
                        // White is CORRECT here, and this comment exists so a
                        // future sweep does not "fix" it. `brandZoom` (#0B5CFF)
                        // is a deep, brightness-independent brand colour: white
                        // on it is ~5.4:1, which passes WCAG AA, and because the
                        // fill never changes with brightness a scheme role
                        // would be a regression rather than a fix.
                        //
                        // Contrast this with the two `pink`/`dangerSoft` call
                        // sites, which DO need `AppColors.onDomainAccent`.
                        foregroundColor: Colors.white),
                    icon: const Icon(Icons.videocam_outlined),
                    label: Text(
                      meeting.conferenceUrl!.toLowerCase().contains('zoom')
                          ? 'Join on Zoom'
                          : 'Join Online Meeting',
                    ),
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      _joinOnlineMeeting(meeting.conferenceUrl!);
                    },
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (meeting.seventhTraditionUrl != null &&
                  meeting.seventhTraditionUrl!.isNotEmpty) ...[
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.pink,
                      side: BorderSide(
                          color: AppColors.pink.withValues(alpha: 0.5)),
                    ),
                    icon: const Icon(Icons.volunteer_activism_outlined),
                    label: const Text('Pass the Basket (7th Tradition)'),
                    onPressed: () {
                      Navigator.pop(sheetContext);
                      _launchExternal(
                          context, meeting.seventhTraditionUrl!, '7th Tradition');
                    },
                  ),
                ),
                const SizedBox(height: 10),
              ],
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.directions_outlined),
                  label: const Text('Get Directions'),
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    _openDirections(meeting);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------
  // LAYERS sheet — base maps + overlays ONLY. No filters here.
  // ------------------------------------------------------------------

  void _openLayers() {
    showModalBottomSheet<void>(
      showDragHandle: true,
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Map Layers',
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 18,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(
                    'Toggle multiple layers — they stack on top of each other.',
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final layer in _availableLayers)
                      FilterChip(
                        label: Text(layer.label,
                            style: TextStyle(
                                fontSize: 13,
                                // onPrimary, not Colors.white — the selected
                                // fill is `primary`, a light tone in light
                                // mode. See the tag FilterChip above.
                                color: _activeLayers.contains(layer.id)
                                    ? Theme.of(context).colorScheme.onPrimary
                                    : Theme.of(context).colorScheme.onSurfaceVariant)),
                        selected: _activeLayers.contains(layer.id),
                        selectedColor: Theme.of(context).colorScheme.primary,
                        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
                        checkmarkColor: Theme.of(context).colorScheme.onPrimary,
                        onSelected: (on) {
                          setSheet(() {
                            if (on) {
                              _activeLayers.add(layer.id);
                            } else if (_activeLayers.length > 1) {
                              _activeLayers.remove(layer.id);
                            }
                          });
                          setState(() {});
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------
  // FILTERS sheet — radius + city + time. NO layers here.
  // ------------------------------------------------------------------

  void _openFilters() {
    showModalBottomSheet<void>(
      showDragHandle: true,
      context: context,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Filter Meetings',
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 18,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 14),
                Text('Radius · ${_radiusMi.round()} mi',
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w600)),
                Slider(
                  value: _radiusMi,
                  min: MeetingRadiusPrefs.minRadiusMiles,
                  max: _maxRadiusMi,
                  divisions: 49,
                  label: '${_radiusMi.round()} mi',
                  onChanged: (v) => setSheet(() => _radiusMi = v),
                  // Commit on release: writing SharedPreferences on every
                  // drag frame is wasted I/O, and the dashboard only needs the
                  // settled value.
                  onChangeEnd: (v) {
                    setState(() => _radiusMi = v);
                    unawaited(ref.read(meetingRadiusProvider.notifier).setRadiusMiles(v));
                  },
                ),
                const SizedBox(height: 8),
                Text('City / Area',
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final city in _cityOptions)
                      ChoiceChip(
                        label: Text(city,
                            style: TextStyle(
                                fontSize: 12,
                                // onPrimary, not Colors.white — see the two
                                // FilterChips above for the reasoning.
                                color: _cityFilter == city
                                    ? Theme.of(context).colorScheme.onPrimary
                                    : Theme.of(context).colorScheme.onSurfaceVariant)),
                        selected: _cityFilter == city,
                        selectedColor: Theme.of(context).colorScheme.primary,
                        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
                        checkmarkColor: Theme.of(context).colorScheme.onPrimary,
                        onSelected: (_) {
                          setSheet(() => _cityFilter = city);
                          setState(() => _cityFilter = city);
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text('Show every meeting (all week)',
                      style:
                          TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 14)),
                  subtitle: Text('Off = live now + next 7 days only',
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                  value: _showAllTime,
                  activeThumbColor: Theme.of(context).colorScheme.primary,
                  onChanged: (v) async {
                    setSheet(() => _showAllTime = v);
                    setState(() => _showAllTime = v);
                    final pos = await _resolveLocation();
                    final (lat, lng) = pos ?? const (44.9778, -93.2650);
                    await _load(lat, lng);
                  },
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------
  // Offline pack (P3)
  // ------------------------------------------------------------------

  Future<void> _startPrefetch() async {
    if (!ref.read(privacyCapabilityProvider).isGranted(PrivacyCapability.onlineTiles)) {
      final allowed = await _promptEnableTiles();
      if (!allowed || !mounted) return;
    }
    if (_downloading) return;
    final me = _me;
    final lat = me?.$1 ?? 44.9778;
    final lng = me?.$2 ?? -93.2650;
    setState(() => _downloading = true);
    var cancelled = false;
    var total = 0;
    var done = 0;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialog) => AlertDialog(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
          title: Text('Downloading offline pack',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 16)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                  'Securing map tiles for ${_radiusMi.round()} mi around you.',
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 13,
                      height: 1.4)),
              const SizedBox(height: 16),
              LinearProgressIndicator(
                value: total == 0 ? null : done / total,
                backgroundColor: Theme.of(context).colorScheme.track,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 8),
              Text('$done / $total tiles',
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                cancelled = true;
                Navigator.pop(dialogContext);
              },
              child: Text('Cancel',
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ),
          ],
        ),
      ),
    );

    final layerId = _activeLayers.first;
    final secured = await TilePrefetch.prefetchPack(
      layer: layerId,
      lat: lat,
      lng: lng,
      radiusKm: _radiusMi * 1.60934,
      zooms: const [11, 12, 13, 14, 15],
      onProgress: (d, t) {
        done = d;
        total = t;
      },
      isCancelled: () => cancelled || !mounted,
    );

    if (mounted) Navigator.of(context, rootNavigator: true).pop();
    setState(() => _downloading = false);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        content: Text(cancelled
            ? 'Pack paused · $secured tiles secured'
            : 'Pack complete · $secured tiles offline'),
      ),
    );
  }

  // ------------------------------------------------------------------
  // Urgency color tiers
  // ------------------------------------------------------------------

  // Pin fill. `primary`/`tertiary` are scheme roles, but `pinOnline`/`pinSoon`
  // are brightness-independent domain tokens, so one icon colour cannot serve
  // all four. See [_pinIconColor].
  Color _pinColor(RecoveryMeeting m) {
    final now = DateTime.now();
    if (MeetingFinderService.isInProgress(m, now)) return Theme.of(context).colorScheme.tertiary;
    if (m.type.contains('Online')) return AppColors.pinOnline;
    final next = MeetingFinderService.nextOccurrence(m, now);
    if (next != null) {
      if (next.difference(now).inHours < 24) return AppColors.pinSoon;
    }
    return Theme.of(context).colorScheme.primary;
  }

  /// Readable icon colour for a marker drawn on [_pinColor].
  ///
  /// This used to be a flat `colorScheme.onSurface`, which is near-white in
  /// dark mode — so in dark mode the meeting glyph vanished into a light
  /// tertiary or primary pin, on the map surface where it matters most.
  ///
  /// Relative luminance decides it rather than a hardcoded pair of constants,
  /// because the pin can be a scheme role (flips with brightness) OR a
  /// fixed domain token (does not). Deriving from the actual fill means a
  /// future palette change cannot silently reintroduce the invisible glyph.
  Color _pinIconColor(Color pin) =>
      pin.computeLuminance() > 0.45 ? Colors.black : Colors.white;

  // ------------------------------------------------------------------
  // Markers
  // ------------------------------------------------------------------

  void _rebuildMarkers() {
    _cachedMarkers.clear();
    _userMarkers.clear();
    _meetingMarkers.clear();
    final markers = <Marker>[];
    final me = _me;
    if (me != null) {
      markers.add(Marker(
        key: const ValueKey('user_pin'),
        point: ll.LatLng(me.$1, me.$2),
        width: 24,
        height: 24,
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
            border: Border.all(color: Theme.of(context).colorScheme.primary, width: 2),
          ),
          child: Icon(Icons.person_pin_circle,
              size: 14, color: Theme.of(context).colorScheme.onPrimary),
        ),
      ));
    }
    final now = DateTime.now();
    for (final m in _visible) {
      if (!m.hasLocation) continue;
      final color = _pinColor(m);
      final live = MeetingFinderService.isInProgress(m, now);
      final isSelected = m.id == _selectedMeeting?.id;
      markers.add(Marker(
        point: ll.LatLng(m.latitude, m.longitude),
        width: isSelected ? 40 : 32,
        height: isSelected ? 40 : 32,
        child: GestureDetector(
          onTap: () => _showMeetingDetails(m),
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
              border: Border.all(
                  color: isSelected
                      ? Theme.of(context).colorScheme.primary
                      : (live ? Colors.white : Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7)),
                  width: isSelected ? 3.0 : (live ? 2.2 : 1.4)),
            ),
            child: Icon(
                m.type.contains('Online') ? Icons.videocam : Icons.groups_2,
                size: isSelected ? 20 : 15,
                color: _pinIconColor(color)),
          ),
        ),
      ));
    }
    _cachedMarkers = markers;
    // Split into user pin + meeting pins for cluster layer.
    _userMarkers = markers
        .where((m) => m.key == const ValueKey('user_pin'))
        .toList();
    _meetingMarkers = markers
        .where((m) => m.key != const ValueKey('user_pin'))
        .toList();
  }

  // ------------------------------------------------------------------
  // Build — stacked tile layers from active set
  // ------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final visible = _visible;
    final liveCount =
        visible.where((m) => MeetingFinderService.isInProgress(m, now)).length;

    // P25 (x-m14): Ctrl+K opens meeting search from anywhere on the map
    // screen. The Focus node carries the shortcut; the map itself is not
    // focusable, so autofocus is what makes the binding reachable.
    // P11: at or above [_wideBreakpoint] the list rail and the map sit
    // side-by-side; below it the toggle switches between them.
    final isWide = _isWideLayout(context);

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyK, control: true):
            _openSearch,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        iconTheme: IconThemeData(color: Theme.of(context).colorScheme.onSurface),
        title: const Text('Meeting Finder'),
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Search meetings',
            icon: Icon(
                Icons.search,
                color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7)),
            onPressed: _openSearch,
          ),
          // P11: no toggle on wide layouts — the list and the map are both
          // visible, so there is nothing to switch between.
          if (!isWide)
            IconButton(
              tooltip: _showMapView ? 'Show list' : 'Show map',
              icon: Icon(
                  _showMapView ? Icons.view_list_outlined : Icons.map_outlined,
                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7)),
              onPressed: () {
                setState(() => _showMapView = !_showMapView);
                if (_showMapView) _loadWeather();
              },
            ),
        ],
      ),
        body: _isLoading
            ? _buildLoading()
            : isWide
                ? Row(
                    children: [
                      SizedBox(
                        width: _listRailWidth,
                        child: _buildList(now, visible),
                      ),
                      const VerticalDivider(width: 1),
                      Expanded(child: _buildMap(liveCount, visible)),
                    ],
                  )
                : _showMapView
                    ? _buildMap(liveCount, visible)
                    : _buildList(now, visible),
        ),
      ),
    );
  }

  /// Staged loading view: stage label + thin progress bar + skeleton rows.
  /// The point is *perceived* responsiveness — the user should never
  /// wonder whether the tap registered.
  Widget _buildLoading() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Footprints walking to the meeting: the tap already landed the
          // user here, so the wait should feel like going somewhere, not
          // like nothing happened.
          const FootprintTrail(),
          const SizedBox(height: 16),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: Text(
              _loadStage,
              key: ValueKey(_loadStage),
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 16),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: 220,
            child: LinearProgressIndicator(
              minHeight: 3,
              backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(height: 28),
          for (var i = 0; i < 3; i++)
            Opacity(
              opacity: 0.55 - i * 0.15,
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 6),
                width: 260,
                height: 44,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMap(int liveCount, List<RecoveryMeeting> visible) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final polyLines = <Polyline>[];
    final routeMarkers = <Marker>[];

    if (_selectedStreetRoute != null && _selectedStreetRoute!.isVerifiedGeometry) {
      final streetPoints = _selectedStreetRoute!.geometry
          .map((p) => ll.LatLng(p.$1, p.$2))
          .toList();
      if (streetPoints.length >= 2) {
        final isWalking = _selectedStreetRoute!.mode == StreetRouteMode.walking;
        polyLines.add(Polyline(
          points: streetPoints,
          strokeWidth: 4.5,
          color: isWalking ? colorScheme.secondary : colorScheme.primary,
          pattern: isWalking
              ? StrokePattern.dashed(segments: const [8, 4])
              : const StrokePattern.solid(),
        ));
      }

      routeMarkers.add(Marker(
        key: const ValueKey('street_route_origin_marker'),
        point: ll.LatLng(_selectedStreetRoute!.originLat, _selectedStreetRoute!.originLon),
        width: 32,
        height: 32,
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colorScheme.secondary,
            border: Border.all(color: colorScheme.onSecondary, width: 2),
          ),
          child: Icon(
            Icons.my_location,
            size: 16,
            color: colorScheme.onSecondary,
          ),
        ),
      ));

      routeMarkers.add(Marker(
        key: const ValueKey('street_route_destination_marker'),
        point: ll.LatLng(_selectedStreetRoute!.destinationLat, _selectedStreetRoute!.destinationLon),
        width: 34,
        height: 34,
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colorScheme.primary,
            border: Border.all(color: colorScheme.onPrimary, width: 2),
          ),
          child: Icon(
            Icons.place,
            size: 18,
            color: colorScheme.onPrimary,
          ),
        ),
      ));
    }

    if (_selectedJourneyOption != null) {
      for (final leg in _selectedJourneyOption!.legs) {
        if (leg.fromLat != null && leg.fromLon != null && leg.toLat != null && leg.toLon != null) {
          final pts = [
            ll.LatLng(leg.fromLat!, leg.fromLon!),
            ll.LatLng(leg.toLat!, leg.toLon!),
          ];
          if (leg.isTransit) {
            polyLines.add(Polyline(
              points: pts,
              strokeWidth: 4.5,
              color: colorScheme.primary,
            ));
            routeMarkers.add(Marker(
              point: pts.first,
              width: 28,
              height: 28,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: colorScheme.primary,
                  border: Border.all(color: colorScheme.onPrimary, width: 1.5),
                ),
                child: Icon(
                  leg.mode == 'rail' ? Icons.directions_railway : Icons.directions_bus,
                  size: 16,
                  color: colorScheme.onPrimary,
                ),
              ),
            ));
          }
          // MANDATE: When leg is NOT transit (e.g. walking leg), do NOT draw a polyline!
          // Straight-line paths through buildings and terrain are strictly excluded.
          // Origin and destination markers are displayed instead.
        }
      }

      // Display origin marker at route start
      final firstLeg = _selectedJourneyOption!.legs.firstOrNull;
      if (firstLeg?.fromLat != null && firstLeg?.fromLon != null) {
        routeMarkers.add(Marker(
          key: const ValueKey('route_origin_marker'),
          point: ll.LatLng(firstLeg!.fromLat!, firstLeg.fromLon!),
          width: 32,
          height: 32,
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colorScheme.secondary,
              border: Border.all(color: colorScheme.onSecondary, width: 2),
            ),
            child: Icon(
              Icons.my_location,
              size: 16,
              color: colorScheme.onSecondary,
            ),
          ),
        ));
      }

      // Display destination marker at meeting location
      if (_selectedMeeting != null && _selectedMeeting!.hasLocation) {
        routeMarkers.add(Marker(
          key: const ValueKey('route_destination_marker'),
          point: ll.LatLng(_selectedMeeting!.latitude, _selectedMeeting!.longitude),
          width: 34,
          height: 34,
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colorScheme.primary,
              border: Border.all(color: colorScheme.onPrimary, width: 2),
            ),
            child: Icon(
              Icons.place,
              size: 18,
              color: colorScheme.onPrimary,
            ),
          ),
        ));
      }
    }

    return Stack(
      children: [
        Positioned.fill(
          child: FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _mapCenter,
              initialZoom: _me != null ? 12.0 : 9.0,
              // flutter_map's default is `InteractiveFlag.all`, which
              // INCLUDES a two-finger twist gesture. On a phone that gesture
              // competes with pinch-zoom, so a zoom that drifts even slightly
              // sideways snaps the map into a rotation nobody asked for — the
              // exact complaint from the closed-test testers. Strip rotate,
              // plus the desktop ctrl+drag path, which is a separate flag.
              // Panning and zooming are untouched: one-finger drag and
              // two-finger pinch both still work as users expect.
              interactionOptions: InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                cursorKeyboardRotationOptions:
                    CursorKeyboardRotationOptions.disabled(),
              ),
            ),
            children: [
              for (final (index, layer) in _availableLayers.indexed)
                if (_activeLayers.contains(layer.id))
                  TileLayer(
                    urlTemplate: layer.urlTemplate,
                    subdomains: layer.subdomains.isEmpty
                        ? const ['a']
                        : layer.subdomains,
                    userAgentPackageName: 'com.recoveryforall',
                    keepBuffer: index == 0 ? 2 : 1,
                    tileProvider: CachedTileProvider(layer: layer.id),
                  ),
              if (polyLines.isNotEmpty)
                PolylineLayer(polylines: polyLines),
              if (routeMarkers.isNotEmpty)
                MarkerLayer(markers: routeMarkers),
              MarkerLayer(
                markers: _userMarkers,
              ),
              MarkerClusterLayerWidget(
                options: MarkerClusterLayerOptions(
                  maxClusterRadius: 45,
                  size: const Size(40, 40),
                  maxZoom: 15,
                  markers: _meetingMarkers,
                  builder: (context, clusterMarkers) => Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Theme.of(context).colorScheme.primary,
                      border: Border.all(color: Theme.of(context).colorScheme.onPrimary, width: 2),
                    ),
                    child: Center(
                      child: Text('${clusterMarkers.length}',
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.onPrimary,
                              fontWeight: FontWeight.bold,
                              fontSize: 13)),
                    ),
                  ),
                  onClusterTap: (cluster) => _mapController.move(
                      cluster.bounds.center,
                      _mapController.camera.zoom + 2),
                ),
              ),
              const RichAttributionWidget(
                attributions: [
                  TextSourceAttribution('© OpenStreetMap contributors'),
                ],
              ),
            ],
          ),
        ),
        if (_weatherChip != null)
          Positioned(
            left: 12,
            top: 12,
            child: _MapChip(
              label: _weatherChip!,
              icon: _weatherIcon,
              onTap: _weatherChip == 'Weather off' ? _promptEnableWeather : null,
            ),
          ),
        Positioned(
          left: 12,
          top: _weatherChip != null ? 52 : 12,
          child: _MapChip(
            label: '$liveCount live · ${visible.length} shown',
            color: liveCount > 0 ? Theme.of(context).colorScheme.tertiary : null,
          ),
        ),
        if (!ref.watch(privacyCapabilityProvider).isGranted(PrivacyCapability.onlineTiles))
          Positioned(
            left: 12,
            top: _weatherChip != null ? 92 : 52,
            child: _MapChip(
              label: 'Online tiles off (tap to enable)',
              onTap: _promptEnableTiles,
            ),
          ),
        // Pin legend (U12): the four pin fills + the user pin, exactly as
        // _pinColor/_rebuildMarkers render them. Hidden while the route
        // detail card is up — the card occupies the same bottom strip.
        if (_selectedStreetRoute == null)
          const Positioned(
            left: 12,
            bottom: 12,
            child: MapPinLegend(),
          ),
        if (_selectedStreetRoute != null && _selectedMeeting != null)
          Positioned(
            left: 12,
            right: 12,
            bottom: 16,
            child: Material(
              elevation: 4,
              color: colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _selectedStreetRoute!.mode == StreetRouteMode.walking
                              ? Icons.directions_walk
                              : Icons.directions_car,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _selectedMeeting!.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: colorScheme.onSurface,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                              Text(
                                '${_selectedStreetRoute!.mode.displayName} route preview • ${_selectedStreetRoute!.durationMinutes} min • ${_selectedStreetRoute!.distanceMiles.toStringAsFixed(1)} mi (${_selectedStreetRoute!.totalDistanceMeters} m)',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: colorScheme.onSurfaceVariant,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.list_alt, color: colorScheme.primary),
                          tooltip: 'View maneuvers',
                          onPressed: () => _showStreetRouteSheet(_selectedStreetRoute!, _selectedMeeting!),
                        ),
                        IconButton(
                          icon: Icon(Icons.close, color: colorScheme.onSurfaceVariant),
                          tooltip: 'Dismiss route preview',
                          onPressed: () {
                            setState(() {
                              _selectedStreetRoute = null;
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          ),
                          icon: const Icon(Icons.directions_walk, size: 16),
                          label: const Text('Walk', style: TextStyle(fontSize: 12)),
                          onPressed: () => _requestStreetRoute(_selectedMeeting!, mode: StreetRouteMode.walking),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          ),
                          icon: const Icon(Icons.directions_transit, size: 16),
                          label: const Text('Transit', style: TextStyle(fontSize: 12)),
                          onPressed: () => _launchExternalDirections(_selectedMeeting!, travelMode: 'transit'),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          ),
                          icon: const Icon(Icons.directions_car, size: 16),
                          label: const Text('Drive', style: TextStyle(fontSize: 12)),
                          onPressed: () => _requestStreetRoute(_selectedMeeting!, mode: StreetRouteMode.driving),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (_selectedJourneyOption != null && _selectedMeeting != null)
          Positioned(
            left: 12,
            right: 12,
            bottom: 16,
            child: Material(
              elevation: 4,
              color: colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _selectedJourneyOption!.isDirectWalk ? Icons.place_outlined : Icons.directions_transit,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _selectedMeeting!.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: colorScheme.onSurface,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                              Text(
                                _selectedJourneyOption!.isDirectWalk
                                    ? 'Estimated straight-line distance: ${(_selectedJourneyOption!.walkMeters / 1000).toStringAsFixed(1)} km (no walking polyline)'
                                    : 'Transit route preview • ${_selectedJourneyOption!.transferCount} transfers • ${(_selectedJourneyOption!.walkMeters / 1000).toStringAsFixed(1)} km walk',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: colorScheme.onSurfaceVariant,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.info_outline, color: colorScheme.primary),
                          tooltip: 'View details',
                          onPressed: () => _openDirections(_selectedMeeting!),
                        ),
                        IconButton(
                          icon: Icon(Icons.close, color: colorScheme.onSurfaceVariant),
                          tooltip: 'Dismiss route preview',
                          onPressed: () {
                            setState(() {
                              _selectedJourneyOption = null;
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          ),
                          icon: const Icon(Icons.directions_walk, size: 16),
                          label: const Text('Walk', style: TextStyle(fontSize: 12)),
                          onPressed: () => _requestStreetRoute(_selectedMeeting!, mode: StreetRouteMode.walking),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          ),
                          icon: const Icon(Icons.directions_transit, size: 16),
                          label: const Text('Transit', style: TextStyle(fontSize: 12)),
                          onPressed: () => _launchExternalDirections(_selectedMeeting!, travelMode: 'transit'),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          ),
                          icon: const Icon(Icons.directions_car, size: 16),
                          label: const Text('Drive', style: TextStyle(fontSize: 12)),
                          onPressed: () => _requestStreetRoute(_selectedMeeting!, mode: StreetRouteMode.driving),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (_locationDebug.isNotEmpty)
          Positioned(
            left: 12,
            bottom: ((_selectedJourneyOption != null || _selectedStreetRoute != null) && _selectedMeeting != null) ? 80 : 12,
            child: _MapChip(
              label: _locationDebug,
              onTap: () => showDialog<void>(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
                  title: Text('Location diagnostics',
                      style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 16)),
                  content: SingleChildScrollView(
                    child: Text(_locationDebug,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      child: Text('Close',
                          style: TextStyle(color: Theme.of(context).colorScheme.primary)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Positioned(
          right: 12,
          top: 12,
          child: Column(
            children: [
              _MapButton(
                  icon: Icons.explore_outlined,
                  tooltip: 'Reset north',
                  onTap: _resetNorth),
              const SizedBox(height: 8),
              _MapButton(
                  icon: Icons.my_location,
                  tooltip: 'Center on me',
                  onTap: _recenter),
              const SizedBox(height: 8),
              _MapButton(
                  icon: Icons.layers_outlined,
                  tooltip: 'Layers',
                  onTap: _openLayers),
              const SizedBox(height: 8),
              _MapButton(
                  icon: Icons.filter_list_outlined,
                  tooltip: 'Filter meetings',
                  onTap: _openFilters),
              const SizedBox(height: 8),
              _MapButton(
                  icon: _downloading
                      ? Icons.downloading
                      : Icons.download_outlined,
                  tooltip: _downloading
                      ? 'Offline pack, downloading'
                      : 'Offline pack',
                  // Was `() {}` while downloading, so the control announced
                  // as available and silently did nothing. null disables it.
                  onTap: _downloading ? null : () => _startPrefetch()),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildList(DateTime now, List<RecoveryMeeting> visible) {
    if (_loadError != null) {
      return AppErrorState(
        icon: Icons.cloud_off,
        title: 'Could not load the meeting directory',
        message: _loadError,
        onRetry: _me != null ? () => _load(_me!.$1, _me!.$2) : null,
      );
    }
    if (visible.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.event_busy, size: 48, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 14),
            Text(
              _showAllTime
                  ? 'No meetings match these filters.'
                  : 'No meetings in the next 7 days.\nOpen filters to show every meeting.',
              textAlign: TextAlign.center,
              style:
                  TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13),
            ),
            const SizedBox(height: 12),
            Text('Tap the tune icon above to adjust filters',
                style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 12)),
          ],
        ),
      );
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Row(
            children: [
              _MapChip(
                  label:
                      '${visible.length} meetings · ${_radiusMi.round()} mi${_cityFilter != 'All' ? ' · $_cityFilter' : ''}'),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: visible.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final meeting = visible[index];
              final live = MeetingFinderService.isInProgress(meeting, now);
              final label = MeetingFinderService.upcomingLabel(meeting, now);
              final color = _pinColor(meeting);
              return Material(
                color: Theme.of(context).colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(14),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  leading: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        live
                            ? Icons.circle
                            : meeting.type.contains('Online')
                                ? Icons.videocam_outlined
                                : Icons.groups_2,
                        color: color,
                        size: live ? 14 : 24,
                      ),
                      if (live)
                        Text('LIVE',
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.tertiary,
                                fontSize: 12,
                                fontWeight: FontWeight.bold)),
                    ],
                  ),
                  title: Text(meeting.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 15,
                          fontWeight: FontWeight.w600)),
                  subtitle: Text(
                      '$label · ${meeting.type}\n${meeting.address}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                          height: 1.35)),
                  isThreeLine: true,
                  trailing: Icon(Icons.chevron_right,
                      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.38)),
                  onTap: () => _showMeetingDetails(meeting),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Launches a URL in an external browser.
Future<void> _launchExternal(BuildContext context, String url, String label) async {
  await ExternalLaunchHelper.openUrl(context, url, label: label);
}

/// Data returned from the Rule R3 reflection sheet.
class _ReflectionData {
  final String tag;
  final String text;
  const _ReflectionData({required this.tag, required this.text});
}

class _MapChip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color? color;
  final VoidCallback? onTap;
  const _MapChip({required this.label, this.icon, this.color, this.onTap});

  @override
  Widget build(BuildContext context) {
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width - 120),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color ?? Theme.of(context).colorScheme.outlineVariant),
      ),
      child: icon == null
          ? Text(label,
              maxLines: onTap != null ? 2 : 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 11))
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 14, color: Theme.of(context).colorScheme.onSurface),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(label,
                      maxLines: onTap != null ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 11)),
                ),
              ],
            ),
    );
    if (onTap == null) return chip;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: chip,
      ),
    );
  }
}

class _MapButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  const _MapButton(
      {required this.icon, required this.tooltip, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.9),
      borderRadius: BorderRadius.circular(12),
      child: Semantics(
        button: true,
        enabled: onTap != null,
        label: tooltip,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Tooltip(
            message: tooltip,
            // 10px padding around a 20px icon is a 40x40 target; five of these
            // stack on the map edge, so they need the 48dp minimum.
            child: Container(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              padding: const EdgeInsets.all(14),
              child: Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
            ),
          ),
        ),
      ),
    );
  }
}

/// Legend for the map pins in [_buildMap]. (U12)
///
/// One row per pin type the screen actually renders — the four fills from
/// `_pinColor` (live / online / starting soon / default) plus the user pin
/// from `_rebuildMarkers`. No category is invented here: a new pin type must
/// add a row here too, and a removed one must drop its row. The swatches
/// reuse the real fills (and, for the glyph, the same luminance rule as
/// `_pinIconColor`), so a palette change cannot silently desync the legend
/// from the pins.
class MapPinLegend extends StatelessWidget {
  const MapPinLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      key: const Key('map_pin_legend'),
      elevation: 2,
      color: scheme.surfaceContainer,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _PinLegendRow(
                fill: scheme.tertiary,
                icon: Icons.groups_2,
                label: 'Live now'),
            const SizedBox(height: 6),
            _PinLegendRow(
                fill: AppColors.pinOnline,
                icon: Icons.videocam,
                label: 'Online'),
            const SizedBox(height: 6),
            _PinLegendRow(
                fill: AppColors.pinSoon,
                icon: Icons.groups_2,
                label: 'Starting soon'),
            const SizedBox(height: 6),
            _PinLegendRow(
                fill: scheme.primary,
                icon: Icons.groups_2,
                label: 'Meeting'),
            const SizedBox(height: 6),
            _PinLegendRow.userPin(color: scheme.primary),
          ],
        ),
      ),
    );
  }
}

/// One legend row: a 20dp pin swatch + label.
///
/// The user-pin row replicates the `_rebuildMarkers` user pin (translucent
/// fill, solid border, `person_pin_circle` glyph) instead of a plain fill,
/// so it reads as the same pin rather than a fifth meeting colour.
class _PinLegendRow extends StatelessWidget {
  final Color fill;
  final IconData icon;
  final String label;
  final bool isUserPin;

  const _PinLegendRow({
    required this.fill,
    required this.icon,
    required this.label,
  }) : isUserPin = false;

  const _PinLegendRow.userPin({required Color color})
      : fill = color,
        icon = Icons.person_pin_circle,
        label = 'You',
        isUserPin = true;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Same rule as `_pinIconColor`: relative luminance decides the glyph,
    // because the fill can be a scheme role (flips with brightness) or a
    // fixed domain token (does not).
    final iconColor = isUserPin
        ? scheme.onPrimary
        : (fill.computeLuminance() > 0.45 ? Colors.black : Colors.white);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 20,
          height: 20,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color:
                isUserPin ? fill.withValues(alpha: 0.3) : fill,
            border: Border.all(
                color: fill, width: isUserPin ? 2 : 1.4),
          ),
          child: Icon(icon, size: 12, color: iconColor),
        ),
        const SizedBox(width: 8),
        Text(label,
            style: TextStyle(
                color: scheme.onSurface, fontSize: 12)),
      ],
    );
  }
}
