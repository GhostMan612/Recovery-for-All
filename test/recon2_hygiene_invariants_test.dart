// test/recon2_hygiene_invariants_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Recon2 hygiene / invariants cluster (T2 + T6): the outbox coordinator
// dispose path, the SOS care-alert callback at every SosHubSheet.show
// call site, and the invariant-8 pet reads routed through
// dashboardDataProvider. See the recon3 adversarial re-audit findings
// (T2-wiring, T6-tests/gates).
//
// Bounded pumps only — never bare `pumpAndSettle`: several of these screens
// mount TextFields (blinking cursors) or a 1 Hz ticker, which reschedule
// frames forever. See `bounded_pump.dart`.

import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:recovery_for_all/core/dashboard_providers.dart';
import 'package:recovery_for_all/core/privacy/privacy_capability.dart';
import 'package:recovery_for_all/core/providers.dart';
import 'package:recovery_for_all/core/theme/app_colors.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/features/sync/application/sync_outbox_coordinator.dart';
import 'package:recovery_for_all/main.dart';
import 'package:recovery_for_all/screens/avatar_dresser_screen.dart';
import 'package:recovery_for_all/screens/chatbot_screen.dart';
import 'package:recovery_for_all/screens/community_feed_screen.dart';
import 'package:recovery_for_all/screens/craving_urge_screen.dart';
import 'package:recovery_for_all/screens/dashboard_screen.dart';
import 'package:recovery_for_all/screens/gratitude_entry_screen.dart';
import 'package:recovery_for_all/screens/tactical_playbook_screen.dart';
import 'package:recovery_for_all/services/recovery_pet_service.dart';
import 'package:recovery_for_all/services/sos_notification_service.dart';
import 'package:recovery_for_all/widgets/sos_hub_sheet.dart';

import 'bounded_pump.dart';
import 'prefs_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The 988 tile calls startPersistentSos() (unawaited) before dialing.
  // That reaches FlutterLocalNotificationsPlugin.show(), which first
  // resolves FlutterLocalNotificationsPlatform.instance — a late static
  // that nothing registers under flutter_test, so the call threw
  // LateInitializationError before any method channel was involved (the
  // old MethodChannel mock could never help: the platform lookup fails
  // first). Registering any platform instance makes
  // resolvePlatformSpecificImplementation return null on this host, so
  // show() becomes a no-op. See _NoopNotificationsPlatform.
  setUp(() {
    setMockPrefsValues({});
    FlutterSecureStoragePlatform.instance =
        TestFlutterSecureStoragePlatform({});
    FlutterLocalNotificationsPlatform.instance =
        _NoopNotificationsPlatform();
  });

  group('SyncOutboxCoordinator dispose on app teardown (T2)', () {
    late RecoveryDatabase db;

    setUp(() {
      db = RecoveryDatabase.forTesting(NativeDatabase.memory());
      SyncOutboxCoordinator.instance.attach(db);
    });

    tearDown(() async {
      SyncOutboxCoordinator.instance.dispose();
      await db.close();
    });

    testWidgets('unmounting RecoveryCompanionApp disposes the coordinator',
        (tester) async {
      // The coordinator is attached (setUp, mirroring main()); the app
      // widget owns the only teardown hook, so unmounting it must release
      // the consent callback and the lifecycle listener.
      expect(
        PrivacyCapabilityService.onConsentChangedCallbacks,
        isNotEmpty,
        reason: 'setUp attaches, so the coordinator callback is registered',
      );
      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [databaseProvider.overrideWithValue(db)],
            child: RecoveryCompanionApp(database: db),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(milliseconds: 100));

        expect(PrivacyCapabilityService.onConsentChangedCallbacks, isEmpty);
        expect(
          await SyncOutboxCoordinator.instance.flushNow(
            consentOverride: true,
            authenticatedOverride: true,
            uidOverride: 'uid-1',
            ownerKeyHashOverride: 'x',
          ),
          0,
          reason: 'a disposed coordinator has no database to flush from',
        );
        expect(tester.takeException(), isNull);
      } finally {
        await unmount(tester);
      }
    });
  });

  group('SosHubSheet care-alert callback (T2)', () {
    late RecoveryDatabase db;

    setUp(() {
      db = RecoveryDatabase.forTesting(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    Future<void> openSheet(
      WidgetTester tester, {
      VoidCallback? onActivateCareAlert,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => SosHubSheet.show(
                  context,
                  database: db,
                  onActivateCareAlert: onActivateCareAlert,
                ),
                child: const Text('Open SOS'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open SOS'));
      await waitForSheet(tester);
    }

    testWidgets('tapping 988 invokes onActivateCareAlert', (tester) async {
      var calls = 0;
      try {
        await openSheet(tester, onActivateCareAlert: () => calls++);
        await tester.ensureVisible(
            find.text('Call 988 Suicide & Crisis Lifeline'));
        await tester.tap(find.text('Call 988 Suicide & Crisis Lifeline'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(calls, 1,
            reason: 'the 988 tile is a real activation: the care alert '
                'must be recorded exactly once per tap');
        expect(tester.takeException(), isNull);
      } finally {
        await unmount(tester);
      }
    });

    testWidgets('tapping the sponsor tile invokes onActivateCareAlert',
        (tester) async {
      // Seed the sponsor contact in secure storage so the tile renders.
      FlutterSecureStoragePlatform.instance =
          TestFlutterSecureStoragePlatform({
        SosNotificationService.secureSponsor: '+15551234567',
      });
      var calls = 0;
      try {
        await openSheet(tester, onActivateCareAlert: () => calls++);
        await tester.ensureVisible(find.text('Call Sponsor / Peer Support'));
        await tester.tap(find.text('Call Sponsor / Peer Support'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(calls, 1);
        expect(tester.takeException(), isNull);
      } finally {
        await unmount(tester);
      }
    });

    testWidgets('no callback still opens the sheet and dials', (tester) async {
      try {
        await openSheet(tester);
        await tester.ensureVisible(
            find.text('Call 988 Suicide & Crisis Lifeline'));
        await tester.tap(find.text('Call 988 Suicide & Crisis Lifeline'));
        await tester.pump(const Duration(milliseconds: 100));
        // The parameter stays optional: a caller that has nothing to
        // record must not crash the crisis path.
        expect(tester.takeException(), isNull);
      } finally {
        await unmount(tester);
      }
    });
  });

  group('SOS callback at every call site (T2)', () {
    late RecoveryDatabase db;

    setUp(() {
      db = RecoveryDatabase.forTesting(NativeDatabase.memory());
      RecoveryPetService.bindDatabase(db);
    });

    tearDown(() async {
      await db.close();
    });

    /// The callback the call site passed into the sheet, if any. A site
    /// that shows the sheet without one leaves the care alert unwritten
    /// for every activation from that screen — exactly the T2 gap.
    VoidCallback? sheetCallback(WidgetTester tester) =>
        tester.widget<SosHubSheet>(find.byType(SosHubSheet)).onActivateCareAlert;

    testWidgets('dashboard SOS button passes the care-alert callback',
        (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(400, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      // A real pet row mapped through the real service mapper, so the
      // shell renders against an actual pet rather than a null placeholder
      // (same construction as dashboard_navigation_test.dart).
      final pet = RecoveryPetService.petFromRow(RecoveryPetRow(
        id: 'active_pet',
        name: 'Ash',
        speciesOrStyle: 'wolf',
        energy: 100,
        bond: 10,
        mood: 'content',
        sparks: 5,
        unlockedItems: '[]',
        equippedOutfit: '[]',
        lastFedAt: 0,
        createdAt: 0,
        equippedSlotsJson: '[]',
        pathLevel: 1,
        pathXp: 0,
      ));
      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(db),
              dashboardDataProvider.overrideWith(
                  () => _StaticDashboardDataNotifier(pet)),
            ],
            child: MaterialApp(
              theme: AppColors.themeDataFor(
                  const ThemePreference(), Brightness.light),
              home: DashboardScreen(database: db),
            ),
          ),
        );
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        // The dashboard has no SosTile in its tree (SosTile is a row
        // inside the SOS sheet itself, not a dashboard tile): its SOS
        // entry point is the extended FAB, which calls the same
        // _showSosSheet as the 'Crisis Lines' ToolCard.
        const sosTooltip = 'SOS Help \u2014 call 988 or your support circle';
        await tester.ensureVisible(find.byTooltip(sosTooltip));
        await tester.tap(find.byTooltip(sosTooltip));
        await waitForSheet(tester);
        expect(sheetCallback(tester), isNotNull);
        expect(tester.takeException(), isNull);
      } finally {
        await unmount(tester);
      }
    });

    testWidgets('craving SOS button passes the care-alert callback',
        (tester) async {
      try {
        await tester.pumpWidget(
            MaterialApp(home: CravingUrgeScreen(database: db)));
        await pumpUntil(
          tester,
          () => find.text('Urge Surfing & Craving Log').evaluate().isNotEmpty,
        );
        await tester.tap(find.descendant(
          of: find.byType(AppBar),
          matching: find.text('SOS'),
        ));
        await waitForSheet(tester);
        expect(sheetCallback(tester), isNotNull);
        expect(tester.takeException(), isNull);
      } finally {
        await unmount(tester);
      }
    });

    testWidgets('GO-CHARLIE SOS button passes the care-alert callback',
        (tester) async {
      try {
        await tester.pumpWidget(
            MaterialApp(home: TacticalPlaybookScreen(database: db)));
        await pumpUntil(
          tester,
          () => find.text('Tactical Event Playbook').evaluate().isNotEmpty,
        );
        await tester.tap(find.byTooltip('Live GO-Code View'));
        // Let the AnimatedSwitcher cross-fade finish first: during the
        // transition both the planner and live ListViews are mounted,
        // so scrollUntilVisible (which takes the first Scrollable)
        // throws 'Too many elements'.
        await pumpFrames(tester, frames: 8);
        // The GO-CHARLIE card sits below the fold of the live view's
        // ListView, and a lazy sliver never builds it until it is
        // scrolled into view — a bare pumpUntil times out even though
        // the card is one scroll away.
        await tester.scrollUntilVisible(
          find.text('Trigger SOS / Call Support'),
          200,
        );
        await tester.ensureVisible(find.text('Trigger SOS / Call Support'));
        await tester.tap(find.text('Trigger SOS / Call Support'));
        await waitForSheet(tester);
        expect(sheetCallback(tester), isNotNull);
        expect(tester.takeException(), isNull);
      } finally {
        await unmount(tester);
      }
    });

    testWidgets('crisis door SOS button passes the care-alert callback',
        (tester) async {
      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [databaseProvider.overrideWithValue(db)],
            child: MaterialApp(
              home: CommunityFeedScreen(database: db),
            ),
          ),
        );
        await pumpUntil(
          tester,
          () => find.textContaining('Need help now?').evaluate().isNotEmpty,
        );
        await tester.ensureVisible(find.textContaining('Need help now?'));
        await tester.tap(find.textContaining('Need help now?'));
        await pumpUntil(
          tester,
          () => find.text('Open SOS & my contacts').evaluate().isNotEmpty,
        );
        // The crisis door is still sliding up when its button first
        // enters the tree — tapping on the next frame misses below the
        // fold (same trap waitForSheet documents for the SOS sheet).
        await pumpFrames(tester, frames: 8);
        await tester.ensureVisible(find.text('Open SOS & my contacts'));
        await tester.tap(find.text('Open SOS & my contacts'));
        await waitForSheet(tester);
        expect(sheetCallback(tester), isNotNull);
        expect(tester.takeException(), isNull);
      } finally {
        await unmount(tester);
      }
    });

    testWidgets('chatbot crisis flow passes the care-alert callback',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      // Dismiss the one-time GGUF download prompt (see
      // chatbot_screen_test.dart): with it showing, the screen replaces
      // the message input row with the download card.
      setMockPrefsValues({'gguf_download_dismissed_v1': true});
      const storage = FlutterSecureStorage();
      await storage.write(
          key: 'journal_master_key_v1',
          value: base64Encode(
              Uint8List.fromList(List<int>.generate(32, (i) => i * 2 + 1))));
      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [databaseProvider.overrideWithValue(db)],
            child: MaterialApp(home: ChatbotScreen(database: db)),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));

        // The guardrail branch: a crisis message opens the sheet directly.
        await tester.enterText(find.byType(TextField), 'I feel suicidal');
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(find.byTooltip('Send message'));
        await waitForSheet(tester);
        expect(sheetCallback(tester), isNotNull,
            reason: 'the guardrail auto-show is a SosHubSheet.show call '
                'site like any other');

        // Dismiss the sheet; the guardrail message carries the openSos
        // action, and tapping it must open a sheet that ALSO carries the
        // callback (the _runAction call site). Dismiss with a drag-down,
        // the sheet's own gesture: the sheet has no back button, so
        // tester.pageBack() cannot work here (it looks for a 'Back'
        // tooltip or a CupertinoNavigationBarBackButton, neither of which
        // this screen has), and the sheet route mounts two ModalBarriers,
        // so tapping one by type is ambiguous.
        await tester.fling(
          find.text('SOS Crisis Safety Gate'),
          const Offset(0, 600),
          1000,
        );
        await pumpFrames(tester);
        await tester.ensureVisible(find.text('Open SOS & Helplines'));
        await tester.tap(find.text('Open SOS & Helplines'));
        await waitForSheet(tester);
        expect(sheetCallback(tester), isNotNull);
        expect(tester.takeException(), isNull);
      } finally {
        await unmount(tester);
      }
    });
  });

  group('pet reads through dashboardDataProvider (T6 / invariant 8)', () {
    late RecoveryDatabase db;

    setUp(() {
      db = RecoveryDatabase.forTesting(NativeDatabase.memory());
      RecoveryPetService.bindDatabase(db);
    });

    tearDown(() async {
      await db.close();
    });

    ProviderContainer containerFor(WidgetTester tester, Finder finder) =>
        ProviderScope.containerOf(tester.element(finder));

    testWidgets('gratitude save still shows the Sparks delta from the notifier',
        (tester) async {
      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [databaseProvider.overrideWithValue(db)],
            child: MaterialApp(home: GratitudeEntryScreen(database: db)),
          ),
        );
        // Wait for the notifier to load the pet, so the before-value is
        // real rather than a null-pet zero.
        final container =
            containerFor(tester, find.byType(GratitudeEntryScreen));
        await pumpUntil(
          tester,
          () => container.read(dashboardDataProvider).pet != null,
        );
        final sparksBefore =
            container.read(dashboardDataProvider).pet!.sparks;

        await tester.enterText(find.byType(TextField).first, 'A good walk');
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(find.text('Save to Private Vault'));
        await pumpUntil(
          tester,
          () => find.textContaining('Gratitude saved').evaluate().isNotEmpty,
        );
        expect(find.textContaining('Sparks'), findsOneWidget,
            reason: 'the delta is computed from the notifier pet; a stale '
                'read would show the bare "Gratitude saved" with no delta');
        await pumpUntil(
          tester,
          () =>
              (container.read(dashboardDataProvider).pet?.sparks ?? 0) >
              sparksBefore,
        );
        expect(tester.takeException(), isNull);
      } finally {
        await unmount(tester);
      }
    });

    testWidgets('coach dresser action opens the dresser from the notifier pet',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      setMockPrefsValues({'gguf_download_dismissed_v1': true});
      const storage = FlutterSecureStorage();
      await storage.write(
          key: 'journal_master_key_v1',
          value: base64Encode(
              Uint8List.fromList(List<int>.generate(32, (i) => i * 2 + 1))));
      try {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [databaseProvider.overrideWithValue(db)],
            child: MaterialApp(home: ChatbotScreen(database: db)),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));

        await tester.enterText(
            find.byType(TextField), 'tell me about the medicine wheel');
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(find.byTooltip('Send message'));
        await pumpUntil(
          tester,
          () => find.text('Open companion').evaluate().isNotEmpty,
        );
        await tester.ensureVisible(find.text('Open companion'));
        await tester.tap(find.text('Open companion'));
        await pumpUntil(
          tester,
          () => find.byType(AvatarDresserScreen).evaluate().isNotEmpty,
        );
        expect(find.byType(AvatarDresserScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        await unmount(tester);
      }
    });
  });
}

/// Waits for the SOS sheet title, then lets the entrance animation land:
/// the sheet is still animating in when its title first enters the tree,
/// and a tap on the next frame misses (same trap as the meeting-map sheet
/// in P16 — see sos_cluster_widget_test.dart).
Future<void> waitForSheet(WidgetTester tester) async {
  await pumpUntil(
    tester,
    () => find.text('SOS Crisis Safety Gate').evaluate().isNotEmpty,
  );
  await pumpFrames(tester, frames: 8);
}

/// Unmounts the pumped tree before tearDown closes the DB (same note as
/// sos_cluster_widget_test.dart: several screens hold Drift watch-stream
/// subscriptions, and closing the DB under a mounted stream deadlocks).
Future<void> unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 100));
}

/// Static dashboard-data notifier for the dashboard SOS test: returns a
/// canned pet and never opens the live Drift watch stream (copied from
/// dashboard_navigation_test.dart — the live stream is what made the first
/// version of those tests hang on db.close()).
class _StaticDashboardDataNotifier extends DashboardDataNotifier {
  final RecoveryPet _pet;

  _StaticDashboardDataNotifier(this._pet);

  @override
  DashboardDataState build() =>
      DashboardDataState(pet: _pet, loading: false);

  @override
  Future<void> refreshPet() async {}

  @override
  Future<void> refreshProfile() async {}

  @override
  Future<void> setPet(RecoveryPet pet) async {}

  @override
  Future<void> setRaid(ActiveRaid raid) async {}
}

/// No-op local-notifications platform for the SOS tests.
///
/// SosNotificationService.startPersistentSos() calls
/// FlutterLocalNotificationsPlugin.show(), which resolves
/// FlutterLocalNotificationsPlatform.instance before touching any method
/// channel — and nothing registers an instance under flutter_test, so the
/// 988 tap threw LateInitializationError. Registering this fake makes the
/// resolve return null on the Linux test host (it is not a
/// LinuxFlutterLocalNotificationsPlugin), so show() is a no-op and the
/// lifeline call completes. The show() override is belt-and-braces for a
/// host whose platform branch resolves the base type instead.
class _NoopNotificationsPlatform extends FlutterLocalNotificationsPlatform {
  @override
  Future<void> show({
    required int id,
    String? title,
    String? body,
    String? payload,
  }) async {}
}
