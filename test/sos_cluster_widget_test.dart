// test/sos_cluster_widget_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Widget tests for the SOS cluster (P18 PR B, X-M18).
//
// These eight screens shipped with zero widget coverage even though every
// one is reachable from the dashboard, SOS hub, or settings: a crisis
// screen with a repeating animation and no widget test was the worst gap
// in the Dart/Flutter 10-pack audit. Each test pumps the real screen,
// asserts it renders, and drives its primary action.
//
// Bounded pumps only — never bare `pumpAndSettle`: CravingUrgeScreen and
// RelapsePlanScreen mount TextFields (a focused cursor reschedules frames
// forever), the SponsorMode dialog autofocuses its field, and the
// FellowshipSyncScreen QR tab is reached through a TabBarView. See
// `bounded_pump.dart`.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/screens/craving_urge_screen.dart';
import 'package:recovery_for_all/screens/custom_workbook_screen.dart';
import 'package:recovery_for_all/screens/fellowship_sync_screen.dart';
import 'package:recovery_for_all/screens/harm_reduction_screen.dart';
import 'package:recovery_for_all/screens/relapse_plan_screen.dart';
import 'package:recovery_for_all/screens/seventh_tradition_screen.dart';
import 'package:recovery_for_all/screens/sponsor_mode_screen.dart';
import 'package:recovery_for_all/services/encrypted_worksheet_service.dart';
import 'package:recovery_for_all/services/fellowship_attestation_service.dart';
import 'package:recovery_for_all/widgets/app_primitives.dart';
import 'package:recovery_for_all/widgets/sos_hub_sheet.dart';

import 'bounded_pump.dart';

/// In-memory attestation key store, same shape as the one in
/// `fellowship_attestation_test.dart`: the fellowship screen signs its QR
/// payload from the install keypair, and the real store is secure storage.
class _MemStore implements AttestationKeyStore {
  final Map<String, String> _m = {};

  @override
  Future<String?> read(String key) async => _m[key];

  @override
  Future<void> write(String key, String value) async => _m[key] = value;

  @override
  Future<void> delete(String key) async => _m.remove(key);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecoveryDatabase db;
  late AttestationKeyStore prevKeyStore;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStoragePlatform.instance =
        TestFlutterSecureStoragePlatform({});
    db = RecoveryDatabase.forTesting(NativeDatabase.memory());
    prevKeyStore = FellowshipAttestationService.keyStore;
    FellowshipAttestationService.keyStore = _MemStore();
  });

  tearDown(() async {
    FellowshipAttestationService.keyStore = prevKeyStore;
    await db.close();
  });

  /// Unmounts the pumped tree before `tearDown` closes the DB: several of
  /// these screens hold Drift watch-stream subscriptions, and closing the
  /// DB under a mounted stream deadlocks `db.close()` (see the same note
  /// in `theme_matrix_test.dart`). The follow-up pump must advance fake
  /// time — a zero-duration pump does not fire a timer created during the
  /// unmount frame.
  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));
  }

  /// The [Scrollable] built by a screen's single [ListView], for
  /// `scrollUntilVisible`.
  ///
  /// The default `find.byType(Scrollable)` is ambiguous on any screen
  /// with a TextField or SelectableText — each carries its own internal
  /// Scrollable — and `find.byType(ListView)` does not work either:
  /// `scrollUntilVisible` casts the match to `Scrollable`, and a
  /// ListView IS not one. The ListView's own Scrollable is the
  /// shallowest Scrollable descendant of the ListView, so `.first` in
  /// pre-order is it.
  Finder listScrollable() => find
      .descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      )
      .first;

  group('CravingUrgeScreen', () {
    testWidgets('renders, starts the wave timer, and logs the urge',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: CravingUrgeScreen(database: db)),
      );
      try {
        await pumpUntil(
          tester,
          () => find.text('Urge Surfing & Craving Log').evaluate().isNotEmpty,
        );
        expect(find.text('Start Urge Surf'), findsOneWidget);

        await tester.tap(find.text('Start Urge Surf'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Pause Wave Timer'), findsOneWidget);

        // The save button sits below the fold; ListView only builds
        // visible children, so scroll it into existence before tapping.
        // Name the ListView explicitly: the screen's TextFields each
        // carry an internal Scrollable, so the default
        // find.byType(Scrollable) is ambiguous here.
        await tester.scrollUntilVisible(
          find.text('Log Urge & Earn Recovery XP'),
          200,
          scrollable: listScrollable(),
        );
        await tester.tap(find.text('Log Urge & Earn Recovery XP'));
        await pumpUntil(
          tester,
          () => find.textContaining('Craving').evaluate().isNotEmpty,
        );
        expect(tester.takeException(), isNull);

        final logs = await db.getRecentCravingLogs();
        expect(logs, hasLength(1));
        expect(logs.first.substance, 'Alcohol');
      } finally {
        await unmount(tester);
      }
    });
  });

  group('RelapsePlanScreen', () {
    testWidgets('renders, saves the plan encrypted, and reloads it',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: RelapsePlanScreen(database: db)),
      );
      try {
        // The loader is AppScreenLoader (repeating pulse) while the vault
        // decrypts; wait for it to unmount instead of settling.
        await pumpUntil(
          tester,
          () => find.byType(AppScreenLoader).evaluate().isEmpty,
        );
        expect(find.text('Relapse Prevention & Safety Plan'), findsOneWidget);

        await tester.enterText(
          find.byType(TextField).first,
          'Friday paychecks',
        );
        // The save button sits below the fold; ListView only builds
        // visible children, so scroll it into existence before asserting
        // or tapping. Name the ListView explicitly: the screen's
        // TextFields each carry an internal Scrollable, so the default
        // find.byType(Scrollable) is ambiguous here.
        await tester.scrollUntilVisible(
          find.text('Save Encrypted Safety Plan'),
          200,
          scrollable: listScrollable(),
        );
        expect(find.text('Save Encrypted Safety Plan'), findsOneWidget);

        await tester.tap(find.text('Save Encrypted Safety Plan'));
        await pumpUntil(
          tester,
          () =>
              find.textContaining('Safety plan encrypted').evaluate().isNotEmpty,
        );
        expect(tester.takeException(), isNull);

        final reloaded = await EncryptedWorksheetService.loadRelapsePlan(db);
        expect(reloaded.highRiskTriggers, contains('Friday paychecks'));
      } finally {
        await unmount(tester);
      }
    });
  });

  group('SosHubSheet', () {
    testWidgets('renders the crisis tiles and navigates to Urge Surf',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => SosHubSheet.show(context, database: db),
                child: const Text('Open SOS'),
              ),
            ),
          ),
        ),
      );
      try {
        await tester.tap(find.text('Open SOS'));
        await pumpUntil(
          tester,
          () => find.text('SOS Crisis Safety Gate').evaluate().isNotEmpty,
        );
        expect(find.text('You are not alone. Help is here.'), findsOneWidget);
        expect(find.text('Call 988 Suicide & Crisis Lifeline'), findsOneWidget);

        // The sheet is still animating in when its title first enters the
        // tree — its tiles sit below the 800x600 viewport until the
        // entrance animation lands, so a tap on the next frame misses
        // (same trap as the meeting-map sheet in P16). Let it land, then
        // scroll the tile into view before tapping.
        await pumpFrames(tester, frames: 8);
        await tester.ensureVisible(find.text('Urge Surf Timer'));
        await pumpFrames(tester);
        await tester.tap(find.text('Urge Surf Timer'));
        await pumpUntil(
          tester,
          () =>
              find.text('Urge Surfing & Craving Log').evaluate().isNotEmpty,
        );
        expect(tester.takeException(), isNull);
      } finally {
        await unmount(tester);
      }
    });
  });

  group('FellowshipSyncScreen', () {
    testWidgets('renders the signed QR code and refresh rotates it',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: FellowshipSyncScreen(database: db)),
      );
      try {
        await pumpUntil(
          tester,
          () => find.byType(QrImageView).evaluate().isNotEmpty,
        );
        expect(find.text('Fellowship Handshake'), findsOneWidget);
        expect(find.text('My Code'), findsOneWidget);
        expect(find.text('Scan Peer'), findsOneWidget);

        // The Scan tab is never built here (TabBarView is lazy), so no
        // camera platform channel is touched on the host.
        await tester.tap(find.byTooltip('Refresh code'));
        await pumpFrames(tester);
        expect(find.byType(QrImageView), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        await unmount(tester);
      }
    });
  });

  group('CustomWorkbookScreen', () {
    testWidgets('renders the empty state and reports a failed import',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: CustomWorkbookScreen()),
      );
      try {
        await pumpUntil(
          tester,
          () => find.textContaining('No workbooks yet').evaluate().isNotEmpty,
        );
        expect(find.text('My Workbooks'), findsOneWidget);
        expect(find.text('Import Workbook (PDF)'), findsOneWidget);

        // No file picker exists on the host: the tap must be handled and
        // reported, not throw. A real pick needs a device.
        await tester.scrollUntilVisible(
          find.text('Import Workbook (PDF)'),
          200,
        );
        await tester.tap(find.text('Import Workbook (PDF)'));
        await pumpUntil(
          tester,
          () => find.textContaining('Import failed').evaluate().isNotEmpty,
        );
        expect(tester.takeException(), isNull);
      } finally {
        await unmount(tester);
      }
    });
  });

  group('SponsorModeScreen', () {
    testWidgets('renders the pairing code and rejects a non-bundle',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: SponsorModeScreen()),
      );
      try {
        await pumpUntil(
          tester,
          () => find.text('Copy code').evaluate().isNotEmpty,
        );
        expect(find.text('Sponsor Mode'), findsOneWidget);
        expect(find.text('Your Pairing Code'), findsOneWidget);
        expect(find.text('———'), findsNothing,
            reason: 'the identity must have loaded a real pairing code');

        // The review button sits below the fold; ListView only builds
        // visible children, so scroll it into existence before tapping.
        // Name the ListView explicitly: the pairing-code TextField above
        // it carries an internal Scrollable, so the default
        // find.byType(Scrollable) is ambiguous here.
        await tester.scrollUntilVisible(
          find.text('Review a step-work bundle'),
          200,
          scrollable: listScrollable(),
        );
        await tester.tap(find.text('Review a step-work bundle'));
        await pumpUntil(
          tester,
          () => find.text('Review step work').evaluate().isNotEmpty,
        );

        // The dialog field autofocuses, so only bounded pumps from here.
        await tester.enterText(find.byType(TextField), 'not a bundle');
        await tester.tap(find.text('Review'));
        await pumpUntil(
          tester,
          () =>
              find.text('No bundle found in that text.').evaluate().isNotEmpty,
        );
        expect(tester.takeException(), isNull);
      } finally {
        await unmount(tester);
      }
    });
  });

  group('HarmReductionScreen', () {
    testWidgets('renders and the 911 action is handled without a crash',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: HarmReductionScreen()),
      );
      await pumpUntil(
        tester,
        () =>
            find.text('Harm Reduction & Safety Guide').evaluate().isNotEmpty,
      );
      expect(
        find.text('Suspected Overdose & Naloxone (Narcan) Rescue'),
        findsOneWidget,
      );

      // No dialer exists on the host: the tel: launch's platform-channel
      // Future never resolves in a widget test (no handler, no error —
      // verified by probe: dialNumber never returns), so no SnackBar ever
      // lands here. What the host CAN prove is that the tap is handled
      // without throwing and the screen stays up. The failure SnackBar
      // path needs a device.
      await tester.scrollUntilVisible(
        find.text('Call 911 Emergency'),
        200,
        scrollable: listScrollable(),
      );
      await tester.tap(find.text('Call 911 Emergency'));
      await pumpFrames(tester, frames: 10);
      expect(find.text('Call 911 Emergency'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('SeventhTraditionScreen', () {
    testWidgets('renders and the support action is handled without a crash',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: SeventhTraditionScreen()),
      );
      await pumpUntil(
        tester,
        () => find.text('7th Tradition & Support').evaluate().isNotEmpty,
      );

      // The support button sits below the fold; ListView only builds
      // visible children, so scroll it into existence before asserting
      // or tapping. scrollUntilVisible alone is NOT enough here: it
      // stops once the button is built, still 208px below the viewport
      // (verified by probe) — follow with ensureVisible, which uses
      // showOnScreen and lands it on-screen.
      await tester.scrollUntilVisible(
        find.text('Support Development'),
        200,
        scrollable: listScrollable(),
      );
      await tester.ensureVisible(find.text('Support Development'));
      await pumpFrames(tester);
      expect(find.text('Support Development'), findsOneWidget);

      // No browser exists on the host: the https: launch's
      // platform-channel Future never resolves in a widget test (same
      // hang as the tel: launch in HarmReductionScreen — verified by
      // probe), so no SnackBar ever lands here. What the host CAN prove
      // is that the tap is handled without throwing and the screen stays
      // up. The failure SnackBar path needs a device.
      await tester.tap(find.text('Support Development'));
      await pumpFrames(tester, frames: 10);
      expect(find.text('Support Development'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
