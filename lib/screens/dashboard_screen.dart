// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart' as ll;
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart';

import '../core/icon_registry.dart';
import '../core/privacy/privacy_capability.dart';
import '../core/dashboard_providers.dart';
import '../core/meeting_radius_logic.dart';
import '../core/motion/app_motion.dart';
import '../core/theme/app_colors.dart';
import '../database/recovery_database.dart';
import '../widgets/app_primitives.dart';
import '../widgets/themed_background.dart';
import '../features/progression/application/recovery_action_coordinator.dart';
import '../features/progression/domain/recovery_action.dart';
import 'craving_urge_screen.dart';
import 'harm_reduction_screen.dart';
import 'relapse_plan_screen.dart';
import 'worksheets_screen.dart';
import '../widgets/sos_hub_sheet.dart';
import '../services/community_feed_service.dart';
import '../services/companion_guide_service.dart';
import '../services/location_service.dart';
import '../services/meeting_finder_service.dart';
import '../services/isolate_work.dart';
import '../services/feedback_service.dart';
import '../services/recovery_pet_service.dart';
import '../services/constellation_service.dart';
import '../services/sponsor_link_service.dart';
import '../services/sos_notification_service.dart';
import '../services/step_counter_service.dart';
import '../services/tutorial_chatbot_service.dart';
import 'avatar_dresser_screen.dart';
import 'chatbot_screen.dart';
import 'community_resources_screen.dart';
import 'community_feed_screen.dart';
import 'constellation_screen.dart';
import 'constellation_canvas_3d.dart';
import 'coping_tool_screen.dart';
import 'daily_reflection_screen.dart';
import 'gratitude_entry_screen.dart';
import 'grounding_screen.dart';
import 'journal_screen.dart';
import 'meeting_map_screen.dart';
import 'native_resources_screen.dart';
import 'literature_library_screen.dart';
import 'pet_home_screen.dart';
import 'settings_screen.dart';
import 'fellowship_sync_screen.dart';
import 'seventh_tradition_screen.dart';
import '../services/raid_service.dart';
import '../widgets/raid_boss_card.dart';
import '../widgets/skill_tree_modal.dart';
import 'sober_housing_locator.dart';
import 'sobriety_counter_screen.dart';
import 'steps_viewer_screen.dart';
import 'daily_motivation_screen.dart';
import 'wellbriety_circles_screen.dart';
import 'weekly_goals_screen.dart';
import 'wellness_check_in_screen.dart';
import '../widgets/walk_tracking_dialog.dart';
import '../widgets/tutorial_chatbot_dialog.dart';
import '../widgets/step_counter_card.dart';
import '../widgets/next_meeting_card.dart';
import '../widgets/dashboard_cards.dart';
import '../widgets/dashboard_sections.dart';
import '../widgets/companion_guide_overlay.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  final RecoveryDatabase database;
  final bool isFirstLaunch;

  /// Injectable location seam (P28, x-m20). Defaults to the real
  /// geolocator; tests inject a fake to drive denied/granted flows.
  final LocationService locationService;

  const DashboardScreen({
    super.key,
    required this.database,
    this.isFirstLaunch = false,
    this.locationService = const GeolocatorLocationService(),
  });

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  // Constellation crown — the user's path, visible on open.
  List<ConstellationNode3D>? _skyNodes;

  // Ephemeral interaction state only. Everything persisted (card order, hidden
  // sets, radius preference, pledge, sky name) now lives in a notifier — see
  // lib/core/dashboard_providers.dart (Phase 7).
  bool _editingPath = false;
  bool _editingLibrary = false;

  final MeetingFinderService _meetingFinder = MeetingFinderService();

  /// Meeting spotlight future, created once in initState (Track 4 minor:
  /// `FutureBuilder` in build re-created it — a fresh file read + JSON parse
  /// of the cached directory — on every dashboard rebuild). Re-created only
  /// on explicit events via [_refreshMeetings]; rebuilds never re-fire it.
  late Future<List<RecoveryMeeting>> _meetingsFuture;

  // P24 (x-m12): memoized dashboard sort. `sortMeetings` (haversine +
  // `nextOccurrence` per meeting) used to run inline in the FutureBuilder
  // builder on EVERY dashboard rebuild. It now runs once per input change
  // on a background isolate; the builder serves the last sorted order
  // (stale-while-recompute) until the new order lands. The sorted order
  // itself is identical — same comparator, same inputs — refreshed at most
  // one minute after a mid-minute score crossing (see `_sortCacheKey`).
  List<RecoveryMeeting>? _sortedDisplay;
  String? _sortKey;
  bool _sortInFlight = false;

  /// Content key for the memoized dashboard sort: the meeting set (ids +
  /// schedule + coordinates, which are everything the sort reads), the fix,
  /// and the current minute bucket. A score crossing mid-minute is picked
  /// up at the next minute boundary at the latest — the bounded tradeoff
  /// for not re-spawning an isolate on every rebuild.
  static String _sortCacheKey(
    List<RecoveryMeeting> meetings,
    ll.LatLng userLoc,
    DateTime now,
  ) {
    final content = Object.hashAll([
      for (final m in meetings)
        Object.hash(m.id, m.day, m.minutes, m.latitude, m.longitude),
    ]);
    return '$content|${userLoc.latitude}|${userLoc.longitude}|${now.millisecondsSinceEpoch ~/ 60000}';
  }

  // Written by build() from `ref.watch(...)` subscriptions. Event handlers
  // outside build (hide badge, restore, radius toggle) read these; build()
  // itself must use the local captures so the subscription is registered.
  late DashboardLayout _layout;
  late MeetingRadiusState _radius;

  @override
  void initState() {
    super.initState();
    _tutorialChatbot = TutorialChatbotService.instance;
    // dashboardDataProvider loads profile + pet + raid on first read.
    ref.read(dashboardDataProvider);
    _meetingsFuture = _meetingFinder.cachedMeetings();
    _loadSky();
    unawaited(_primeLocationForRadius());
    if (widget.isFirstLaunch) {
      // A post-frame callback from initState fires BEFORE the Drift read that
      // produces the pet completes, so `_openTutorialChatbot` saw pet == null
      // and returned — the first-run tutorial never opened for anyone. build()
      // below watches the same provider and re-watches it on the loading frame,
      // so listen here instead and gate on the pet actually existing.
      _showFirstRunTutorial = true;
    }
  }

  /// Re-reads the cached meeting directory. The only refresh points are the
  /// spotlight Retry button and returning from the meeting map, where the
  /// cache itself may have been refreshed. Rebuilds alone never re-fire it.
  void _refreshMeetings() {
    setState(() => _meetingsFuture = _meetingFinder.cachedMeetings());
  }

  /// Acquires one location fix on dashboard load so the radius filter can run.
///
/// The "within 2 mi" meeting card is a shipped feature with a long-press
/// control, and it could not work on a fresh install: nothing acquired a
/// fix at startup, so `meetingRadiusProvider.lat` stayed
/// null, `hasFix` was false, and the card listed the whole state forever — with
/// no label explaining why. A tester filed precisely that.
///
/// One attempt per dashboard mount, deliberately not per rebuild: this is a
/// permission prompt and a GPS fix, and re-requesting it from `build()` would
/// hammer both.
///
/// Failure is expected and must be silent here — permission denial returns the
/// Twin Cities fallback, and the card then says "no location yet", which is the
/// honest state. The card's own label is the user-facing surface for this.
/// Asks the platform for a real fix, or null when it cannot provide one.
///
/// Returns null — never the Twin Cities fallback — because this feeds the
/// radius filter. Persisting the fallback as the user's location would make
/// every radius query measure from Minneapolis regardless of where the user
/// actually is, and the card would then confidently report "within 2 mi"
/// about the wrong city. Returning null is the only way to tell "denied"
/// from "genuinely in Minneapolis".
Future<(double, double)?> _tryAcquireFix() async {
  try {
    var permission = await widget.locationService.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await widget.locationService.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return null;
    }
    final pos = await widget.locationService.getCurrentPosition(
      locationSettings:
          const LocationSettings(accuracy: LocationAccuracy.medium),
    ).timeout(const Duration(seconds: 8));
    return (pos.latitude, pos.longitude);
  } catch (_) {
    return null;
  }
}

Future<void> _primeLocationForRadius() async {
  final radius = ref.read(meetingRadiusProvider);
  if (radius.lat != null &&
      radius.lng != null &&
      isLocationUsableForRadius(radius.cachedAtMs)) {
    return; // already have a usable fix; do not wake the GPS
  }
  final fix = await _tryAcquireFix();
  if (fix == null || !mounted) return;
  await ref
      .read(meetingRadiusProvider.notifier)
      .setFix(fix.$1, fix.$2, DateTime.now().millisecondsSinceEpoch);
}

bool _showFirstRunTutorial = false;
  bool _tutorialShown = false;

  /// Set when the first-run chatbot dialog is dismissed (any path). The
  /// companion-guide overlay waits for it — see [_guideOverlayReady].
  bool _chatbotTutorialDismissed = false;

  List<ToolCard> _ordered(
      List<ToolCard> cards, List<String> order, Set<String> hidden) {
    return _layout.ordered(cards, (c) => c.label, order, hidden);
  }

  Future<void> _loadSky() async {
    try {
      final points = await widget.database.getConstellationPoints();
      final sorted = [...points]
        ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
      final prefs = SharedPreferencesAsync();
      if (await prefs.getString('constellation_sky_name_v1') case final name?) {
        await ref.read(skyNameProvider.notifier).setName(name);
      }
      if (!mounted) return;
      setState(() {
        _skyNodes = sorted
            .map((p) => ConstellationNode3D(
                  id: p.id,
                  title: p.title,
                  category: p.category,
                  timestamp: DateTime.fromMillisecondsSinceEpoch(p.timestamp),
                  x: (p.positionX - 0.5) * 0.8,
                  y: (p.positionY - 0.5) * 0.6,
                  z: ((p.title.hashCode % 100) / 100 - 0.5) * 0.2,
                ))
            .toList();
      });
    } catch (_) {
      // The crown is decorative; never block the dashboard for it.
    }
  }

  /// Pathway → fellowship families for meeting tailoring across all 9 pathways.
  Set<String>? _allowedFellowships() {
    final paths = ref.read(dashboardDataProvider).paths;
    final set = <String>{};
    if (paths.contains('12-Step (AA/NA)')) set.addAll({'AA', 'NA'});
    if (paths.contains('Recovery Dharma')) set.add('Dharma');
    if (paths.contains('Wellbriety')) set.add('Wellbriety');
    if (paths.contains('SMART Recovery')) set.add('SMART');
    if (paths.contains('Celebrate Recovery')) {
      set.addAll({'Celebrate Recovery', 'CR'});
    }
    if (paths.contains('LifeRing (Secular)')) set.add('LifeRing');
    if (paths.contains('Women for Sobriety')) {
      set.addAll({'WFS', 'Women for Sobriety'});
    }
    if (paths.contains('Secular/Agnostic')) {
      set.addAll({'Secular', 'LifeRing', 'SMART'});
    }
    return set.isEmpty ? null : set;
  }

  Future<void> _refreshPet() async {
    await ref.read(dashboardDataProvider.notifier).refreshPet();
  }

  // ------------------------------------------------------------------
  // Pet check-in
  // ------------------------------------------------------------------

  Future<String?> showPetCheckInSheet(BuildContext context) async {
    return showModalBottomSheet<String>(
      showDragHandle: true,
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('How are you feeling?',
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 20)),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _moodButton(context, 'Great', Icons.sentiment_very_satisfied, Colors.green),
                  _moodButton(context, 'Okay', Icons.sentiment_neutral, Colors.amber),
                  _moodButton(context, 'Struggling', Icons.sentiment_very_dissatisfied, Colors.red),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }

  Widget _moodButton(BuildContext context, String label, IconData icon, Color color) {
    return Column(
      children: [
        IconButton(
          tooltip: label,
          icon: Icon(icon, color: color, size: 40),
          onPressed: () => Navigator.pop(context, label),
        ),
        Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7))),
      ],
    );
  }

  Future<void> _handleCheckIn() async {
    final moodLabel = await showPetCheckInSheet(context);
    if (moodLabel == null) return;

    final mood = switch (moodLabel) {
      'Great' => PetMoodX.happy,
      'Struggling' => PetMoodX.sad,
      _ => PetMoodX.neutral,
    };
    // Read the delta from the notifier, not from the service. The old version
    // called ensureHatched() twice and subtracted the two raw reads — ignoring
    // the value _refreshPet() had just loaded into the provider, so a
    // concurrent reward between the read and the write produced a wrong
    // "+N Sparks" in the snackbar.
    final sparksBefore = ref.read(dashboardDataProvider).pet?.sparks ?? 0;
    await RecoveryPetService.logCheckIn(mood: mood);
    await _refreshPet();
    final sparksAfter = ref.read(dashboardDataProvider).pet?.sparks ?? sparksBefore;
    final sparksDelta = sparksAfter - sparksBefore;

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          moodLabel == 'Struggling'
              ? 'Thank you for telling us. Your companion is resting beside you.'
              : sparksDelta > 0
                  ? 'Checked in · +$sparksDelta Sparks'
                  : 'Checked in',
        ),
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
      ),
    );
    if (moodLabel == 'Struggling') {
      _showSosSheet();
    }
  }

Future<void> _handleWalk() async {
    // Request activity recognition permission before starting walk
    final status = await Permission.activityRecognition.request();
    if (!status.isGranted) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
          content: const Text(
            'Activity recognition permission is required to track walks. Please enable it in settings.',
          ),
        ),
      );
      return;
    }

    // Start walk tracking
    await StepCounterService.instance.startWalkTracking();

    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => WalkTrackingDialog(
        onStop: () async {
          await StepCounterService.instance.stopWalkTracking();
        },
        onFinish: () async {
          final verified = await StepCounterService.instance.stopWalkTracking();
          if (!verified) {
            if (!mounted) return false;
            if (!context.mounted) return false;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
                content: const Text(
                  'Walk not verified — need at least 500 steps in 30 minutes. '
                  'Your companion understands, no Sparks this time.',
                ),
                action: SnackBarAction(
                  label: 'Override',
                  textColor: Theme.of(context).colorScheme.primary,
                  onPressed: () async {
                    await StepCounterService.instance.manuallyVerifyWalk();
                    // The accessibility path, not the verified one. This used to
                    // call `_completeWalk()`, which routes to
                    // `logWalk(requireVerification: false)` — full walk-exempt
                    // 15 Sparks AND one of the two daily walk slots, for a user
                    // the pedometer could not verify. `logWalkManualFallback`
                    // exists precisely for this and had no caller at all.
                    await _completeWalk(isManual: true);
                  },
                ),
              ),
            );
            return false;
          }
          await _completeWalk();
          return true;
        },
      ),
    );

    if (confirmed == null) {
      await StepCounterService.instance.stopWalkTracking();
    }
    if (confirmed == true) {
      // Walk completed and verified
    }
  }

  Future<void> _completeWalk({bool isManual = false}) async {
    final before = ref.read(dashboardDataProvider).pet?.sparks ?? 0;
    if (isManual) {
      await RecoveryPetService.logWalkManualFallback();
    } else {
      await RecoveryPetService.logWalk(requireVerification: false);
    }
    await ConstellationService.addWalkStar(widget.database);
    await _refreshPet();
    await _loadSky();
    if (!mounted) return;
    final after = ref.read(dashboardDataProvider).pet?.sparks ?? before;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        content: Text(
          after > before
              ? isManual
                  ? 'Walk logged · +${after - before} Sparks (manual)'
                  : 'Walk verified · +${after - before} Sparks'
              : 'Walk appreciated · daily Sparks cap reached, see you tomorrow',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
        ),
      ),
    );
  }

  void _openDresser() {
    final pet = ref.read(dashboardDataProvider).pet;
    if (pet == null) return;
    Navigator.push(
      context,
      AppMotion.pageRoute(
        context,
        builder: (context) => AvatarDresserScreen(
          initialPet: pet,
          onChanged: (updated) {
            unawaited(ref.read(dashboardDataProvider.notifier).setPet(updated));
          },
        ),
      ),
    );
  }

  // ------------------------------------------------------------------
  // Daily pledge
  // ------------------------------------------------------------------

  Future<void> _confirmPledge() async {
    await ref.read(dailyPledgeProvider.notifier).markPledged();
    final dayKey = DateTime.now().toIso8601String().substring(0, 10);
    await RecoveryActionCoordinator(
      database: widget.database,
      enableQuests: true,
    ).processAction(
      RecoveryAction(
        eventId: 'daily_pledge_$dayKey',
        actionType: RecoveryActionType.checkIn,
        createdAtUtcMs: DateTime.now().millisecondsSinceEpoch,
        origin: ActionOrigin.localUi,
        proofTier: ProofTier.selfReported,
        redactedMeta: const RedactedActionMeta(intentId: 'daily_pledge'),
      ),
    );
    await _refreshPet();
    await _loadSky();
    await FeedbackService.selection();
  }

  // ------------------------------------------------------------------
  // Toolbox
  // ------------------------------------------------------------------

  List<ToolCard> _buildToolCards() {
    Widget screenFor(String tool) {
      switch (tool) {
        case 'Encrypted Journal':
          return JournalScreen(database: widget.database);
        case 'Daily Reflections':
          return DailyReflectionScreen(database: widget.database);
        case 'Urge Surfing Timer':
          return CravingUrgeScreen(database: widget.database);
        case 'Meditation Timer':
          return const GroundingScreen();
        case 'Cost-Benefit Analysis':
          return WorksheetsScreen(id: 'cba', database: widget.database);
        case 'Urge Coping Tools':
          return CopingToolScreen(database: widget.database);
        case 'Medicine Wheel':
          return ConstellationScreen(database: widget.database);
        case 'Wellness Check-In':
          return WellnessCheckInScreen(database: widget.database);
        case 'Relapse Safety Plan':
          return RelapsePlanScreen(database: widget.database);
        case 'Harm Reduction & PAWS':
          return const HarmReductionScreen();
        case 'Worksheets & CBT':
          return WorksheetsScreen(database: widget.database);
        default:
          // P29a (CF-2): the old default silently returned the Journal for
          // any unknown tool name — a stale/renamed value persisted in
          // `profile.selectedValues` opened the wrong tool with no signal.
          // Unknown names now get an explicit "tool unavailable" screen,
          // and the name is logged so a renamed tool is visible instead
          // of silently misrouted.
          debugPrint('[dashboard] unknown tool requested: $tool');
          return _UnknownToolScreen(tool: tool);
      }
    }

    final cards = <ToolCard>[];

    // Universal tools (blueprint §2.3): Journal, Gratitude, Counters,
    // Meeting Finder, SOS.
    cards.add(ToolCard(
      label: 'Private Journal',
      subtitle: 'PIN-protected reflections',
      icon: Icons.lock_outline,
      onTap: () => _push(JournalScreen(database: widget.database)),
    ));
    cards.add(ToolCard(
      label: 'Gratitude',
      subtitle: 'Three good things',
      icon: Icons.volunteer_activism_outlined,
      onTap: () => _push(GratitudeEntryScreen(database: widget.database)),
    ));
    cards.add(ToolCard(
      label: 'Counters',
      subtitle: 'Your Day One clock',
      icon: Icons.timelapse,
      onTap: () => _push(SobrietyCounterScreen(database: widget.database)),
    ));
    cards.add(ToolCard(
      label: 'Meeting Finder',
      subtitle: 'Rooms near and virtual',
      icon: Icons.map_outlined,
      onTap: _openMeetings,
    ));
    // Step counter — shows daily steps, requests pedometer permission
    cards.add(ToolCard(
      label: 'Step Counter',
      subtitle: 'Track daily movement',
      icon: Icons.directions_walk,
      onTap: () {
        showModalBottomSheet<void>(
          showDragHandle: true,
          context: context,
          useSafeArea: true,
          backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
          isScrollControlled: true,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          builder: (context) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Daily Steps',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Track movement. Verify walks. Earn Sparks.',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 14),
                  ),
                  const SizedBox(height: 16),
                  StepCounterCard(),
                ],
              ),
            ),
          ),
        );
      },
    ));

    for (final tool in ref.watch(dashboardDataProvider).tools) {
      if (tool == 'Encrypted Journal' || tool == 'Meeting Finder' || tool == 'Wellness Check-In') continue;
      cards.add(ToolCard(
        label: tool,
        subtitle: '',
        icon: IconRegistry.toolIcon(tool),
        onTap: () => _push(screenFor(tool)),
      ));
    }

    // Culturally specific pathway content, shown when selected onboarding.
    if (ref.watch(dashboardDataProvider).paths.contains('Wellbriety')) {
      cards.add(ToolCard(
        label: 'Wellbriety Circles',
        subtitle: 'White Bison gatherings',
        icon: Icons.circle_outlined,
        onTap: () => _push(const WellbrietyCirclesScreen()),
      ));
    }

    cards.add(ToolCard(
      label: 'Wellness Check-In',
      subtitle: 'Six-dimension wheel',
      icon: Icons.donut_large_outlined,
      onTap: () => _push(WellnessCheckInScreen(database: widget.database)),
    ));
    cards.add(ToolCard(
      label: 'Weekly Goals',
      subtitle: 'Small promises kept',
      icon: Icons.flag_outlined,
      onTap: () => _push(WeeklyGoalsScreen(database: widget.database)),
    ));
    cards.add(ToolCard(
      label: 'The Twelve Steps',
      subtitle: 'A reader, any path',
      icon: Icons.menu_book_outlined,
      onTap: () => _push(StepsViewerScreen(database: widget.database)),
    ));
    cards.add(ToolCard(
      label: 'Daily Motivation',
      subtitle: 'One reflection at a time',
      icon: Icons.wb_twilight_outlined,
      onTap: () => _push(const DailyMotivationScreen()),
    ));
    // Phase 9 slice C: the Companion card was removed from the Path toolbox.
    // Companion is a first-class destination now, so keeping the card would
    // mean two routes to the same screen. A stale saved order still naming
    // "Companion Home" is dropped safely by DashboardLayout.ordered.
    cards.add(ToolCard(
      label: 'Recovery Circle',
      subtitle: 'Share shapes, not numbers',
      icon: Icons.forum_outlined,
      onTap: () => _push(CommunityFeedScreen(database: widget.database)),
    ));
    cards.add(ToolCard(
      label: 'Recovery Coach',
      subtitle: 'Offline guidance, always here',
      icon: Icons.support_agent,
      onTap: () => _push(ChatbotScreen(database: widget.database)),
    ));
    return cards;
  }

  void _openMeetings() {
    // Navigate instantly. MeetingMapScreen resolves its own location and
    // loads the directory behind its staged loading view ("Finding you…" /
    // "Fetching meetings…"), so there is nothing to wait for here. The old
    // version awaited a GPS fix (up to 8 s) plus a full directory fetch
    // first, so the tap sat dead for ~5 s and then the screen suddenly
    // switched. The empty seed means the screen takes its normal loading
    // path; its seeded fast path still exists for callers that actually
    // have a position and meetings (see the Atlas cancellation test).
    // Going through _push also gives the instant haptic tick and the
    // 600 ms double-tap guard. Refresh the cached spotlight meetings on
    // return: the map is where the directory cache itself gets refreshed,
    // and the spotlight future is otherwise created once in initState.
    unawaited(_push(MeetingMapScreen(initialMeetings: const [], database: widget.database))
        .then((_) {
      if (mounted) _refreshMeetings();
    }));
  }

  /// Route push with tap acknowledgment + double-tap guard: a haptic tick
  /// fires instantly (the tap *felt* heard), and repeat taps inside 600 ms
  /// are swallowed so impatient taps never stack duplicate screens.
  DateTime _lastPushAt = DateTime.fromMillisecondsSinceEpoch(0);
  Future<void> _push(Widget screen) {
    final now = DateTime.now();
    if (now.difference(_lastPushAt) < const Duration(milliseconds: 600)) {
      return Future.value();
    }
    _lastPushAt = now;
    FeedbackService.selection();
    return Navigator.push(
            context, AppMotion.pageRoute(context, builder: (context) => screen))
        .then((_) {});
  }

  // ------------------------------------------------------------------
  // SOS safety layer
  // ------------------------------------------------------------------

  /// Optional Firestore SOS event for explicitly authorized users.
  /// This is server-side storage only: there is no sponsor inbox or remote
  /// delivery acknowledgment. The local lifeline and phone calls never wait.
  ///
  /// Phase 10: this used to fire when the SOS *sheet opened*, so anyone who
  /// peeked at their options and closed it sent their sponsor a false alarm.
  /// It now fires on real activation only - calling 988, or starting the
  /// persistent SOS lifeline. Deliberately NOT fired by "Nearest Meetings" or
  /// "Crisis Resources", which are browsing, not asking for help.
  Future<void> _writeCareAlert() async {
    if (!PrivacyCapabilityService.canShareCareAlertSync()) return;
    final sponsor = await SponsorLinkService.registeredSponsor();
    if (sponsor == null || !CommunityFeedService.isRemoteAvailable()) return;
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return;
      // Revalidate after asynchronous sponsor lookup and immediately before
      // the write; revocation must block any newly initiated upload.
      if (!PrivacyCapabilityService.canShareCareAlertSync()) return;
      final activatedAt = DateTime.now().toUtc().millisecondsSinceEpoch;
      await FirebaseFirestore.instance
          .collection('care_alerts')
          .doc(uid)
          .collection('alerts')
          .doc('alert_$activatedAt')
          .set({
        'createdAt': activatedAt,
        'triggeredAt': activatedAt,
        'type': 'sos_triggered',
      });
    } catch (_) {
      // Best-effort optional server record only. SOS calling works regardless.
    }
  }

  void _showSosSheet() {
    unawaited(SosNotificationService.ensureNotificationPermission());
    SosHubSheet.show(
      context,
      database: widget.database,
      onActivateCareAlert: () => unawaited(_writeCareAlert()),
    );
  }

  // ------------------------------------------------------------------
  // Build — shell IA (dashboard-ia.md), four destinations
  // ------------------------------------------------------------------

  /// Selected destination. Phase 9 slice A: still only Path and Library have
  /// bodies; the enum carries all four so the bar and back handling are
  /// complete now and each destination lands as an independent slice.
  DashboardDestination _selected =
      DashboardDestination.backTarget;

  /// Lets the shell ask the persistent Profile tab to re-read persisted
  /// settings when the user navigates to it. Required because the Profile body
  /// lives in an IndexedStack and is therefore never rebuilt.
  final GlobalKey<SettingsScreenState> _profileKey =
      GlobalKey<SettingsScreenState>();

  /// Lets the shell collapse the companion-guide tutorial panel from the
  /// Android-back handler (same pattern as [_profileKey]): back while the
  /// panel is expanded collapses it instead of leaving the tab.
  final GlobalKey<CompanionGuideOverlayState> _guideOverlayKey =
      GlobalKey<CompanionGuideOverlayState>();

  /// Kept for the ordering calls that index into [_layout] lists; the shell
  /// itself no longer uses an int.
  int get _selectedIndex => _selected.index;

  /// Wide-layout breakpoint (P10): at or above this width the shell uses a
  /// [NavigationRail] instead of the phone [NavigationBar], and the Path /
  /// Library tab bodies are capped at [_wideContentMaxWidth]. Same value as
  /// the Meeting Finder side-by-side breakpoint (P11).
  static const double _wideBreakpoint = 600;

  /// Maximum width of the Path / Library tab bodies on wide layouts, so a
  /// tablet or desktop window does not stretch one column full-bleed. Below
  /// the breakpoint the screen is narrower than this anyway, so the cap is
  /// a no-op on phones.
  static const double _wideContentMaxWidth = 720;

  late final TutorialChatbotService _tutorialChatbot;

  /// The persistent companion guide mounts only once the first-run chatbot
  /// tutorial is out of the way: on a first launch the dialog owns the
  /// user's attention, and the overlay bubble must not prompt alongside it.
  /// Returning users never see the dialog (`isFirstLaunch` is false), so
  /// the overlay mounts immediately for them.
  bool get _guideOverlayReady =>
      !widget.isFirstLaunch || _chatbotTutorialDismissed;

  void _openTutorialChatbot(RecoveryPet? pet) {
    // Read once, from the value the caller already has. `ref.watch` here was
    // being called from an event handler, where the subscription is torn down
    // on the next dashboard build anyway.
    final target = pet ?? ref.read(dashboardDataProvider).pet;
    if (target == null) return;
    // The companion-guide overlay is the persistent guide; it must not
    // prompt alongside this first-run dialog. The showDialog future
    // completes on EVERY dismissal path (close button, barrier tap, system
    // back), so the overlay mounts only after the dialog is gone.
    unawaited(
      showDialog(
        context: context,
        barrierDismissible: true,
        builder: (dialogContext) => TutorialChatbotDialog(
          pet: target,
          chatbotService: _tutorialChatbot,
          // Wired 2026-09-28. The dialog's close button calls `onClose`, and the
          // only call site never passed it, so the first-run tutorial's X was a
          // dead control: barrier-dismissible and system-back were the only ways
          // out of the very first screen a new user meets.
          onClose: () => Navigator.of(dialogContext).pop(),
        ),
      ).then((_) {
        if (mounted) setState(() => _chatbotTutorialDismissed = true);
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(dashboardDataProvider);
    // Subscribe to the two notifiers whose state the dashboard renders. They
    // used to be `ref.read` getters, which registered no subscription, so
    // hide/restore, drag-reorder and the radius filter all wrote state and
    // repainted nothing.
    _layout = ref.watch(dashboardLayoutProvider);
    _radius = ref.watch(meetingRadiusProvider);

    if (_showFirstRunTutorial && !_tutorialShown && !data.loading && data.pet != null) {
      _tutorialShown = true;
      _showFirstRunTutorial = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openTutorialChatbot(data.pet);
      });
    }

    if (data.loading) {
      return const Scaffold(
        body: AppScreenLoader(
          message: 'Opening your path…',
          subtitle: 'Decrypting local vault & awakening companion',
          skeletonCount: 3,
        ),
      );
    }

    // P10 (adaptive navigation): at or above [_wideBreakpoint] the shell
    // trades the phone NavigationBar for a leading NavigationRail; the
    // Scaffold itself becomes the Row's expanded child, so the AppBar spans
    // the content width only.
    final isWide = MediaQuery.sizeOf(context).width >= _wideBreakpoint;

    final scaffold = Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        // BUG FIXED Sep 30, 2026 — found on a real device, twice.
        //
        // This read `'Welcome, $ref.watch(dashboardDataProvider).username'`.
        // Dart interpolates only the identifier `ref`; `.watch(...)` and
        // `.username` were LITERAL TEXT, so the app bar rendered
        //   "Welcome, " + ref.toString() + ".watch(dashboardDataProvider).username"
        // which is why it displayed "Welcome, DashboardScree…" — `ref` is the
        // enclosing widget. The braces were missing, so the provider was never
        // consulted and the title could never reflect the loaded profile.
        //
        // Why nothing caught it, and why it is worth writing down:
        //  - `flutter analyze` is CLEAN. It is valid Dart, just not the string
        //    anyone meant. The analyzer cannot see a wrong string.
        //  - The colour and invariant gates never read strings.
        //  - No widget test asserted the app bar title.
        //  - It is the most visible text in the app, and it shipped to two
        //    devices and a clean install before a human looked at a screenshot.
        title: Text(
          'Welcome, ${ref.watch(dashboardDataProvider).username}',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
        ),
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'Tutorial Guide',
            icon: Icon(Icons.help_outline, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7)),
            onPressed: () => _openTutorialChatbot(data.pet),
          ),
          IconButton(
            tooltip: 'Settings',
            icon: Icon(Icons.settings_outlined, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7)),
            onPressed: () {
              setState(() => _selected = DashboardDestination.profile);
              _profileKey.currentState?.refreshState();
            },
          ),
        ],
      ),
      // Slice A: an IndexedStack keeps every destination ALIVE, so a tab
      // switch no longer destroys and rebuilds the off-screen body. That is
      // what preserves scroll offset and per-tab edit mode, and it is the
      // precondition for parking a stateful screen (Settings) on a tab.
      //
      // P5: each destination is wrapped in TickerMode (see below), so a
      // live Lottie aura or animated painter stops ticking while
      // off-screen. The tree is not built twice (children are lazy) and no
      // state is re-fetched; the only cost paid is the alive off-screen
      // state, which is what preserves scroll offset and per-tab edit mode.
      body: Stack(
        children: [
          PopScope(
            // At the back target there is nothing to pop, so let Android exit the
            // app as it does today rather than swallowing the gesture.
            canPop: false,
            onPopInvokedWithResult: (didPop, _) {
              if (didPop) return;
              // An expanded tutorial panel consumes the back gesture by
              // collapsing, before the shell navigates or exits.
              if (_guideOverlayKey.currentState?.collapsePanel() ?? false) {
                return;
              }
              if (_selected != DashboardDestination.backTarget) {
                setState(() => _selected = DashboardDestination.backTarget);
              } else {
                // Back at the default destination: hand the gesture back to the
                // platform so Android exits, matching the pre-Phase-9 behavior.
                SystemNavigator.pop();
              }
            },
            child: IndexedStack(
              index: _selectedIndex,
              children: [
                // P5: gate off-screen tickers. Without this, the companion
                // tab's Lottie auras / GameSpriteStage tickers, the Path
                // tab's Ken Burns loop and the constellation twinkle loop
                // all keep ticking while another tab is selected.
                // TickerMode stops the tickers; the IndexedStack still
                // keeps the state alive.
                for (var i = 0; i < DashboardDestination.values.length; i++)
                  TickerMode(
                    enabled: _selectedIndex == i,
                    child: _bodyFor(DashboardDestination.values[i]),
                  ),
              ],
            ),
          ),
          // Shell-level, above the IndexedStack, so the bubble floats across
          // tabs — the tutorials reference routes app-wide, not just Path.
          // The overlay renders SizedBox.shrink until a tutorial is eligible,
          // and its root Stack is hit-test transparent outside the bubble,
          // so it cannot swallow taps aimed at the tab bodies. The SOS FAB
          // stays above it (Scaffold slot), and the expanded panel covers
          // only the body, never the AppBar or navigation bar.
          if (_guideOverlayReady)
            Positioned.fill(
              child: CompanionGuideOverlay(
                key: _guideOverlayKey,
                guideService: CompanionGuideService.instance,
              ),
            ),
        ],
      ),
      bottomNavigationBar: isWide
          ? null
          : NavigationBar(
              backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
              indicatorColor:
                  Theme.of(context).colorScheme.primary.withValues(alpha: 0.22),
              selectedIndex: _selectedIndex,
              onDestinationSelected: _onDestinationSelected,
        destinations: [
          for (final destination in DashboardDestination.values)
            NavigationDestination(
              icon: Icon(destination.icon,
                  color: Theme.of(context).colorScheme.onSurface
                      .withValues(alpha: 0.7)),
              selectedIcon: Icon(destination.selectedIcon,
                  color: Theme.of(context).colorScheme.onSurface),
              label: destination.label,
            ),
        ],
      ),
      floatingActionButton: LayoutBuilder(
        builder: (context, constraints) {
          final isSmallScreen = constraints.maxWidth < 360;
          return FloatingActionButton.extended(
            onPressed: _showSosSheet,
            backgroundColor: Theme.of(context).colorScheme.error,
            // onSurface on an error fill: the SOS button is the single most
            // important control in the app and was failing contrast in both
            // brightness modes depending on palette.
            foregroundColor: Theme.of(context).colorScheme.onError,
            tooltip: 'SOS Help \u2014 call 988 or your support circle',
            icon: Icon(Icons.sos),
            label: Text(
              isSmallScreen ? 'SOS' : 'SOS Help',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            extendedPadding: EdgeInsets.symmetric(
              horizontal: isSmallScreen ? 16 : 24,
              vertical: 12,
            ),
          );
        },
      ),
    );

    // P10: wide layouts put the rail beside the shell instead of a bar
    // under it; the Scaffold keeps its AppBar and SOS FAB, spanning only
    // the content width.
    if (!isWide) return scaffold;
    return Row(
      children: [
        _buildNavigationRail(),
        Expanded(child: scaffold),
      ],
    );
  }

  /// P10: the wide-layout navigation. Same destinations, selection and
  /// side effects as the phone NavigationBar (see [_onDestinationSelected]);
  /// only the presentation differs.
  Widget _buildNavigationRail() {
    final colorScheme = Theme.of(context).colorScheme;
    return NavigationRail(
      backgroundColor: colorScheme.surfaceContainer,
      indicatorColor: colorScheme.primary.withValues(alpha: 0.22),
      selectedIndex: _selectedIndex,
      onDestinationSelected: _onDestinationSelected,
      labelType: NavigationRailLabelType.all,
      destinations: [
        for (final destination in DashboardDestination.values)
          NavigationRailDestination(
            icon: Icon(destination.icon,
                color: colorScheme.onSurface.withValues(alpha: 0.7)),
            selectedIcon: Icon(destination.selectedIcon,
                color: colorScheme.onSurface),
            label: Text(destination.label),
          ),
      ],
    );
  }

  /// Shared tab-selection side effects for the NavigationBar and the
  /// NavigationRail.
  void _onDestinationSelected(int i) {
    final next = DashboardDestination.values[i];
    setState(() => _selected = next);
    // A persistent tab is never rebuilt, so it cannot refresh itself.
    if (next == DashboardDestination.profile) {
      _profileKey.currentState?.refreshState();
    }
    // The Companion tab no longer holds its own pet snapshot, but a
    // refresh costs one Drift read and guarantees the tab reflects
    // anything that changed while it was off-screen.
    if (next == DashboardDestination.companion) {
      unawaited(ref.read(dashboardDataProvider.notifier).refreshPet());
    }
  }

  /// P10: caps a tab body at [_wideContentMaxWidth] on wide layouts so a
  /// tablet / desktop window does not stretch one column full-bleed. Below
  /// the breakpoint the screen is narrower than the cap, so this is a
  /// no-op on phones.
  Widget _capWideBody(Widget child) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _wideContentMaxWidth),
        child: child,
      ),
    );
  }

  /// Maps a destination to its body. All four have real bodies as of the
  /// Phase 9 slices, so no destination renders a placeholder.
  Widget _bodyFor(DashboardDestination destination) {
    switch (destination) {
      case DashboardDestination.path:
        return _buildPathTab();
      case DashboardDestination.library:
        return _buildLibraryTab();
      case DashboardDestination.profile:
        return SettingsScreen(key: _profileKey, database: widget.database);
      case DashboardDestination.companion:
        return PetHomeScreen(database: widget.database);
    }
  }

  Widget _buildPathTab() {
    final pet = ref.watch(dashboardDataProvider).pet;
    final ordered = _ordered(_buildToolCards(), _layout.toolOrder, _layout.hiddenTools);
    return ThemedBackground(
      atmosphere: BackgroundAtmosphere.subtle,
      enableKenBurns: false,
      scrimOpacity: 0.85,
      safeArea: false,
      child: SafeArea(
        child: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: _capWideBody(Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SkyCrown(
              nodes: _skyNodes ?? const [],
              skyName: ref.watch(skyNameProvider) ?? 'Your Constellation',
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ConstellationScreen(database: widget.database),
                  ),
                );
                if (mounted) await _loadSky();
              },
            ),
            const SizedBox(height: 12),
            PledgeCard(
              pledged: ref.watch(dailyPledgeProvider),
              onPledge: _confirmPledge,
            ),
            const SizedBox(height: 16),
            if (ref.watch(dashboardDataProvider).paths.isNotEmpty) ...[
              PathChips(paths: ref.watch(dashboardDataProvider).paths),
              const SizedBox(height: 16),
            ],
            if (pet != null)
              CompanionSection(
                pet: pet,
                onTap: () => showModalBottomSheet(
                  showDragHandle: true,
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Colors.transparent,
                  builder: (_) => SkillTreeModal(database: widget.database),
                ),
                onCheckIn: _handleCheckIn,
                onWalk: _handleWalk,
                onOpen: _openDresser,
              ),
            const SizedBox(height: 16),
            // R27: Predictive Next-Meeting Widget — live or next today from cache.
            // Slice 3: the waiting/error/empty presentation now lives in
            // MeetingSpotlight instead of collapsing into a bare card.
            FutureBuilder<List<RecoveryMeeting>>(
              future: _meetingsFuture,
              builder: (context, snapshot) {
                final meetings = snapshot.data ?? const <RecoveryMeeting>[];
                var filtered = meetings;
                final allowed = _allowedFellowships();
                if (allowed != null && allowed.isNotEmpty && meetings.isNotEmpty) {
                  final tail = meetings
                      .where((m) => allowed.contains(m.fellowship))
                      .toList();
                  if (tail.isNotEmpty) filtered = tail;
                }
                var display = filtered;
                // Always produce a label. The radius filter used to be applied
                // only when a location fix was BOTH present and less than 24h
                // old, and when it was skipped `tierLabel` stayed null — so the
                // card quietly listed every meeting in the state with nothing on
                // screen to say the filter had not run. That is the bug a tester
                // filed as "shows statewide meetings instead of local 2-mile".
                //
                // Now the filter decision and the explanation are the same
                // branch, so "why am I seeing statewide" is always answerable.
                final hasFix = _radius.lat != null && _radius.lng != null;
                final usable = hasFix &&
                    isLocationUsableForRadius(_radius.cachedAtMs);
                final userLoc =
                    hasFix ? ll.LatLng(_radius.lat!, _radius.lng!) : null;
                final tiered = applyRadiusTiers(
                  filtered,
                  userLoc,
                  radiusMiles: _radius.radiusMiles,
                  enforceRadius: _radius.enforce,
                );
                final tierLabel = tiered.tierLabel;
                // Only re-sort by distance when we actually have somewhere to
                // sort from; sorting a statewide list by distance-from-nothing
                // is meaningless, and `sortMeetings` needs a real `LatLng`.
                if (usable && userLoc != null) {
                  // P24 (x-m12): sort off the main isolate, memoized per
                  // input set — not per build. While a fresh sort is in
                  // flight the previous sorted order is served; on the
                  // very first pass the tiered order is served for one
                  // frame, then the identical sorted order replaces it.
                  final now = DateTime.now();
                  final key = _sortCacheKey(tiered.meetings, userLoc, now);
                  if (_sortKey == key && _sortedDisplay != null) {
                    display = _sortedDisplay!;
                  } else {
                    display = _sortedDisplay ?? tiered.meetings;
                    if (!_sortInFlight) {
                      _sortInFlight = true;
                      final meetingsJson = [
                        for (final m in tiered.meetings) m.toJson(),
                      ];
                      final lat = userLoc.latitude;
                      final lng = userLoc.longitude;
                      final nowMs = now.millisecondsSinceEpoch;
                      unawaited(sortMeetingsOnIsolate(
                        meetingsJson,
                        lat,
                        lng,
                        nowMs,
                      ).then((sortedJson) {
                        if (!mounted) return;
                        setState(() {
                          _sortedDisplay = [
                            for (final j in sortedJson)
                              RecoveryMeeting.fromJson(j),
                          ];
                          _sortKey = key;
                          _sortInFlight = false;
                        });
                      }, onError: (_) {
                        // Keep serving the previous order; the next rebuild
                        // with a changed key retries. Never break the card.
                        _sortInFlight = false;
                      }));
                    }
                  }
                } else {
                  display = tiered.meetings;
                }
                final pick = display.isEmpty
                    ? null
                    : NextMeetingCard.pickNext(display, DateTime.now());
                return GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onLongPress: () => _toggleRadiusFilter(),
                  child: MeetingSpotlight(
                    snapshot: snapshot,
                    pick: pick,
                    tierLabel: tierLabel,
                    // The hint is most valuable exactly when the filter is NOT
                    // doing what the user expects — otherwise it is noise on a
                    // card that is already correct.
                    showRadiusHint: !_radius.enforce ||
                        (tierLabel?.startsWith('Statewide') ?? false),
                    onOpenMap: pick == null ? null : _openMeetingMap,
                    onFindMeetings: _openMeetingMap,
                    // Retry used to be `() => setState(() {})`, which only
                    // rebuilt the FutureBuilder with the SAME (usually null) fix.
                    // Acquisition happens exactly once, in initState, so a user
                    // whose first attempt lost the 8s GPS race - or whose
                    // permission dialog was still open when initState ran - was
                    // pinned to "Statewide - no location yet" for the life of the
                    // app, behind a Retry button that provably did nothing. Re-run
                    // the acquisition instead; the `ref.watch` above rebuilds the
                    // card as soon as the fix lands.
                    onRetry: () {
                      unawaited(_primeLocationForRadius());
                      _refreshMeetings();
                    },
                  ),
                );
              },
            ),
            const SizedBox(height: 20),
            if (ref.watch(dashboardDataProvider).raid != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: RaidBossCard(
                  raid: ref.watch(dashboardDataProvider).raid!,
                  onStrike: () => _showRaidStrikeSheet(context),
                ),
              ),
            ToolGrid(
              title: 'Your Toolbox',
              editing: _editingPath,
              hidden: _layout.hiddenTools,
              onToggleEditing: () =>
                  setState(() => _editingPath = !_editingPath),
              onRestore: _restoreHiddenTool,
              children: [
                for (var i = 0; i < ordered.length; i++)
                  _buildDraggableToolCard(ordered, i, isLibrary: false),
              ],
            ),
            const SizedBox(height: 20),
            SupportLinkRow(
              icon: Icons.qr_code_scanner,
              title: 'Fellowship Handshake',
              subtitle: 'QR connect • +50 XP • offline, private',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => FellowshipSyncScreen(
                    database: widget.database,
                    // The dashboard's pet state is a one-shot snapshot in a plain
                    // `Notifier`, and the shell is an `IndexedStack`, so
                    // returning from this screen rebuilds nothing. Without this
                    // the +50 XP was written to the database and the XP bar kept
                    // showing the old value until a process restart — which is
                    // precisely what a tester reported as "it doesn't do
                    // anything, even after doing the handshake".
                    onSynced: () =>
                        ref.read(dashboardDataProvider.notifier).refreshPet(),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SupportLinkRow(
              icon: Icons.volunteer_activism_outlined,
              title: '7th Tradition',
              subtitle: 'Voluntary support — keeps Recovery for All free',
              tint: AppColors.pink,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const SeventhTraditionScreen(),
                ),
              ),
            ),
            const SizedBox(height: 90),
          ],
        )),
      ),
    ),
    );
  }

  Widget _buildLibraryTab() {
    final ordered = _ordered(_buildLibraryCards(), _layout.libraryOrder, _layout.hiddenLibrary);
    return ThemedBackground(
      atmosphere: BackgroundAtmosphere.subtle,
      enableKenBurns: false,
      scrimOpacity: 0.85,
      safeArea: false,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: _capWideBody(Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ToolGrid(
                title: 'Library',
                subtitle:
                    'Literature, housing, and community \u2014 always one tap away.',
                editing: _editingLibrary,
                hidden: _layout.hiddenLibrary,
                onToggleEditing: () =>
                    setState(() => _editingLibrary = !_editingLibrary),
                onRestore: _restoreHiddenLibraryItem,
                children: [
                  for (var i = 0; i < ordered.length; i++)
                    _buildDraggableToolCard(ordered, i, isLibrary: true),
                ],
              ),
              const SizedBox(height: 90),
            ],
          )),
        ),
      ),
    );
  }

  void _restoreHiddenTool(String id) {
    final l = _layout;
    ref
        .read(dashboardLayoutProvider.notifier)
        .saveToolOrder(
          l.toolOrder,
          Set<String>.from(l.hiddenTools)..remove(id),
        );
  }

  void _restoreHiddenLibraryItem(String id) {
    final l = _layout;
    ref
        .read(dashboardLayoutProvider.notifier)
        .saveLibraryOrder(
          l.libraryOrder,
          Set<String>.from(l.hiddenLibrary)..remove(id),
        );
  }

  /// Long-press on the meeting card toggles radius filtering and confirms it,
  /// so the toggle is never silent.
  Future<void> _toggleRadiusFilter() async {
    final next = !ref.read(meetingRadiusProvider).enforce;
    await ref.read(meetingRadiusProvider.notifier).setEnforce(next);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        content: Text(
          'Meeting radius filtering: ${next ? 'ON' : 'OFF'}',
          style: TextStyle(color: Theme.of(context).colorScheme.primary),
        ),
      ),
    );
  }

  void _openMeetingMap() {
    // Instant navigation, same fix as _openMeetings. This route also used
    // to bypass _push entirely, so it had neither the haptic tick nor the
    // double-tap guard. Refresh the cached spotlight meetings on return,
    // as in _openMeetings above.
    unawaited(_push(MeetingMapScreen(initialMeetings: const [], database: widget.database))
        .then((_) {
      if (mounted) _refreshMeetings();
    }));
  }

  /// Resource cards live in Library, never in the Path toolbox.
  Widget _buildDraggableToolCard(List<ToolCard> ordered, int index,
      {required bool isLibrary}) {
    final card = ordered[index];
    final editing = isLibrary ? _editingLibrary : _editingPath;
    if (!editing) return card;
    final isProtected = isLibrary
        ? card.label == 'Crisis Lines'
        : card.label == 'Meeting Finder';
    return DragTarget<String>(
      onWillAcceptWithDetails: (d) => d.data != card.label,
      onAcceptWithDetails: (details) {
        final from = ordered.indexWhere((c) => c.label == details.data);
        if (from == -1) return;
        final reordered = List<ToolCard>.from(ordered);
        final moved = reordered.removeAt(from);
        reordered.insert(index, moved);
        final labels = reordered.map((c) => c.label).toList();
        final notifier = ref.read(dashboardLayoutProvider.notifier);
        if (isLibrary) {
          unawaited(notifier.saveLibraryOrder(labels, _layout.hiddenLibrary));
        } else {
          unawaited(notifier.saveToolOrder(labels, _layout.hiddenTools));
        }
        setState(() {});
      },
      builder: (context, candidate, rejected) {
        final isTarget = candidate.isNotEmpty;
        return LongPressDraggable<String>(
          data: card.label,
          feedback: Opacity(
              opacity: 0.85,
              child: SizedBox(width: 160, height: 110, child: card)),
          childWhenDragging: Opacity(opacity: 0.3, child: card),
          child: Stack(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                decoration: isTarget
                    ? BoxDecoration(
                        border: Border.all(color: Theme.of(context).colorScheme.primary, width: 2),
                        borderRadius: BorderRadius.circular(16),
                      )
                    : null,
                child: card,
              ),
              if (!isProtected)
                Positioned(
                  top: 6,
                  right: 6,
                  child: Semantics(
                    button: true,
                    label: 'Hide ${card.label}',
                    child: Tooltip(
                      message: 'Hide ${card.label}',
                      child: InkWell(
                        // 48x48 minimum target. The visual circle stays
                        // 22x22, but the tappable area is now the Material
                        // minimum, and it stays inside the 1.35-ratio cell
                        // because the icon is centred inside the 48 box.
                        customBorder: const CircleBorder(),
                        onTap: () {
                          final l = _layout;
                          final notifier =
                              ref.read(dashboardLayoutProvider.notifier);
                          if (isLibrary) {
                            unawaited(notifier.saveLibraryOrder(
                              l.libraryOrder,
                              (Set<String>.from(l.hiddenLibrary)
                                    ..add(card.label)),
                            ));
                          } else {
                            unawaited(notifier.saveToolOrder(
                              l.toolOrder,
                              (Set<String>.from(l.hiddenTools)
                                    ..add(card.label)),
                            ));
                          }
                        },
                        child: const SizedBox(
                          width: 48,
                          height: 48,
                          child: Center(child: _HideBadge()),
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned(
                bottom: 6,
                right: 6,
                child: ExcludeSemantics(
                  child: Icon(Icons.drag_handle,
                      size: 16,
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: 0.38)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  List<ToolCard> _buildLibraryCards() => [
        ToolCard(
          label: 'Literature Library',
          subtitle: 'Books and pamphlets, free',
          icon: Icons.menu_book_outlined,
          onTap: () => _push(const LiteratureLibraryScreen()),
        ),
        ToolCard(
          label: 'Community Support',
          subtitle: 'RCOs and online rooms',
          icon: Icons.volunteer_activism,
          onTap: () => _push(const CommunityResourcesScreen()),
        ),
        ToolCard(
          label: 'Native Resources',
          subtitle: 'MN culturally specific care',
          icon: Icons.spa_outlined,
          onTap: () => _push(const NativeResourcesScreen()),
        ),
        ToolCard(
          label: 'Sober Housing',
          subtitle: 'Structured homes directory',
          icon: Icons.home_work_outlined,
          onTap: () => _push(const SoberHousingLocatorScreen()),
        ),
        ToolCard(
          label: 'Relapse Safety Plan',
          subtitle: 'Encrypted triggers & plan',
          icon: Icons.health_and_safety_outlined,
          onTap: () => _push(RelapsePlanScreen(database: widget.database)),
        ),
        ToolCard(
          label: 'Harm Reduction & PAWS',
          subtitle: 'Naloxone, detox safety & glossary',
          icon: Icons.medical_services_outlined,
          onTap: () => _push(const HarmReductionScreen()),
        ),
        ToolCard(
          label: 'Worksheets & CBT',
          subtitle: 'ABCDE, CBA & relapse tools',
          icon: Icons.assignment_outlined,
          onTap: () => _push(WorksheetsScreen(database: widget.database)),
        ),
        ToolCard(
          label: 'Crisis Lines',
          subtitle: '988, SAMHSA, Trevor — 24/7',
          icon: Icons.emergency_outlined,
          onTap: _showSosSheet,
        ),
      ];

  Future<void> _showRaidStrikeSheet(BuildContext context) async {
    final scheme = Theme.of(context).colorScheme;
    await showModalBottomSheet<void>(
      showDragHandle: true,
      context: context,
      useSafeArea: true,
      backgroundColor: scheme.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Strike the Collective Raid',
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Every real recovery practice deals automatic XP damage to the raid boss.',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(sheetCtx);
                    _push(WellnessCheckInScreen(database: widget.database));
                  },
                  icon: const Icon(Icons.favorite_outline, size: 18),
                  label: const Text('Check In (+15 DMG)'),
                ),
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(sheetCtx);
                    _push(CravingUrgeScreen(database: widget.database));
                  },
                  icon: const Icon(Icons.waves, size: 18),
                  label: const Text('Urge Surf (+15 DMG)'),
                ),
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(sheetCtx);
                    _push(DailyReflectionScreen(database: widget.database));
                  },
                  icon: const Icon(Icons.menu_book_outlined, size: 18),
                  label: const Text('Journal (+25 DMG)'),
                ),
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(sheetCtx);
                    _push(const GroundingScreen());
                  },
                  icon: const Icon(Icons.air, size: 18),
                  label: const Text('Grounding (+15 DMG)'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (mounted) {
      await ref.read(dashboardDataProvider.notifier).refreshPet();
      final latestRaid = await RaidService.getActiveRaid(widget.database);
      if (mounted && latestRaid != null) {
        unawaited(ref.read(dashboardDataProvider.notifier).setRaid(latestRaid));
      }
      await _loadSky();
    }
  }
}

/// Shown when a toolbox card names a tool `screenFor` does not know
/// (P29a, CF-2). A stale/renamed value persisted in
/// `profile.selectedValues` used to open the Journal with no signal; this
/// screen says plainly that the tool is unavailable and names it, so the
/// user is never silently misrouted. The AppBar back button returns to
/// the dashboard.
class _UnknownToolScreen extends StatelessWidget {
  final String tool;

  const _UnknownToolScreen({required this.tool});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        title: const Text('Tool unavailable'),
        backgroundColor: scheme.surfaceContainer,
        elevation: 0,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.help_outline,
                size: 48,
                color: scheme.primary,
              ),
              const SizedBox(height: 24),
              Text(
                'Tool unavailable',
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'The tool "$tool" is not available in this version. '
                'It may have been renamed — try updating your selected '
                'tools in onboarding, or pick another tool.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The visual badge inside the 48dp hide target.
///
/// Extracted so the (now larger) tap target can be a plain `SizedBox`, which
/// keeps the drag-feedback size independent of the hit area.
class _HideBadge extends StatelessWidget {
  const _HideBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Theme.of(context)
            .colorScheme
            .onSurface
            .withValues(alpha: 0.54),
        shape: BoxShape.circle,
      ),
      child: Icon(Icons.visibility_off,
          size: 14, color: Theme.of(context).colorScheme.onSurface),
    );
  }
}
