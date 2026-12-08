// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// test/nav_focus_routing_test.dart
//
// Navigation / focus / routing cluster (recon3 U5 + U8 + U11 + U15):
//
//   * U5 — Settings `refreshState()` re-reads the meeting sources it used
//     to skip, and the dashboard shell exits on a confirming second back
//     press (the double-back half lives in
//     test/dashboard_navigation_test.dart, next to the shell harness).
//   * U8 — keyboard dismissal (tap-outside-to-unfocus) + `textInputAction`
//     + focus order on the journal and Settings text fields.
//   * U11 — the Settings "Replay onboarding" entry, the onboarding
//     PopScope exit guard, and the replay round trip back to Settings.
//   * U15 — one migrated `AppMotion.pageRoute` call site per screen
//     (dashboard's lives in test/dashboard_navigation_test.dart, next to
//     `pumpShell`; Settings + chatbot live here). The assertion is on the
//     route's runtime type: `pageRoute` returns a `PageRouteBuilder`,
//     `MaterialPageRoute` does not, so a future revert to the raw route
//     goes red instead of failing silently.
//
// Bounded pumps only, never `pumpAndSettle`: several of these screens run
// repeating animations or a 1 Hz ticker.

import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:recovery_for_all/core/motion/app_motion.dart';
import 'package:recovery_for_all/core/providers.dart';
import 'package:recovery_for_all/core/theme/app_colors.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/screens/chatbot_screen.dart';
import 'package:recovery_for_all/screens/craving_urge_screen.dart';
import 'package:recovery_for_all/screens/journal_screen.dart';
import 'package:recovery_for_all/screens/onboarding_screen.dart';
import 'package:recovery_for_all/screens/settings_screen.dart';
import 'package:recovery_for_all/screens/seventh_tradition_screen.dart';
import 'package:recovery_for_all/services/coach_tflite_intent_service.dart';
import 'package:recovery_for_all/services/journal_crypto_service.dart';
import 'package:recovery_for_all/services/meeting_finder_service.dart';
import 'package:recovery_for_all/services/recovery_pet_service.dart';
import 'package:recovery_for_all/widgets/coach_prompt_card.dart';
import 'prefs_test_helper.dart';

/// Bounded pump loop: pumps until [condition] holds, never `pumpAndSettle`
/// (a focused text field's blinking cursor reschedules frames forever).
Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  int maxPumps = 60,
}) async {
  for (var i = 0; i < maxPumps; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (condition()) return;
  }
  expect(condition(), isTrue);
}

/// Unmounts the pumped tree before the database closes: several screens
/// hold Drift watch streams, and closing the database while a stream is
/// still subscribed hangs the close (see test/journal_labels_wiring_test.dart).
Future<void> _unmountTree(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

/// The route pushed by [screenFinder] must be the motion-aware one:
/// `AppMotion.pageRoute` returns a `PageRouteBuilder`, while the raw
/// `MaterialPageRoute` these call sites used to build is a different type.
void _expectPageRoute(WidgetTester tester, Finder screenFinder) {
  final route = ModalRoute.of(tester.element(screenFinder));
  expect(route, isA<PageRouteBuilder>(),
      reason: 'U15: the route must come from AppMotion.pageRoute, not '
          'MaterialPageRoute');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('U8 keyboard dismissal — journal', () {
    late RecoveryDatabase db;

    setUp(() async {
      FlutterSecureStoragePlatform.instance =
          TestFlutterSecureStoragePlatform({});
      setMockPrefsValues({});
      JournalCryptoService.lockSession();
      db = RecoveryDatabase.forTesting(NativeDatabase.memory());
      // Unlocks the PIN gate so the write pane renders.
      await JournalCryptoService.setPin('123456');
    });

    tearDown(() async {
      JournalCryptoService.lockSession();
      await db.close();
    });

    testWidgets('write pane: tap outside dismisses the keyboard',
        (tester) async {
      try {
        await tester.pumpWidget(
          MaterialApp(home: JournalScreen(database: db)),
        );
        await _pumpUntil(
            tester, () => find.byType(TextField).evaluate().isNotEmpty);
        final field = find.byType(TextField);
        expect(field, findsOneWidget);
        expect(tester.widget<TextField>(field).textInputAction,
            TextInputAction.newline,
            reason: 'a multi-line field takes newlines');

        await tester.tap(field);
        await tester.pump();
        expect(tester.testTextInput.isVisible, isTrue,
            reason: 'tapping the field must show the keyboard');

        // The AppBar title is outside the field: the tap must unfocus it.
        await tester.tap(find.text('My Private Sanctuary'));
        await tester.pump();
        expect(tester.testTextInput.isVisible, isFalse,
            reason: 'tapping outside the field must dismiss the keyboard');
      } finally {
        await _unmountTree(tester);
      }
    });
  });

  group('U8 keyboard dismissal + focus order — settings', () {
    late RecoveryDatabase db;

    setUp(() async {
      FlutterSecureStoragePlatform.instance =
          TestFlutterSecureStoragePlatform({});
      setMockPrefsValues({});
      db = RecoveryDatabase.forTesting(NativeDatabase.memory());
      RecoveryPetService.bindDatabase(db);
    });

    tearDown(() async {
      await db.close();
    });

    Future<void> pumpSettings(WidgetTester tester,
        {GlobalKey<SettingsScreenState>? key}) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: AppColors.themeDataFor(
                const ThemePreference(), Brightness.light),
            home: SettingsScreen(key: key, database: db),
          ),
        ),
      );
      await _pumpUntil(tester,
          () => find.text('System Permissions').evaluate().isNotEmpty);
      await tester.pump(const Duration(milliseconds: 100));
    }

    testWidgets('sponsor pair: Next moves focus alias -> code; tap outside '
        'hides the keyboard', (tester) async {
      try {
        await pumpSettings(tester);
        final fields = find.byType(TextField);
        // Tree order: alias, code, Sponsor Phone, Sponsor / Peer Phone,
        // Backup Helpline, safety plan — three phone fields, not two: the
        // SOS Contacts section has its own Sponsor Phone field above the
        // SOS Quick Contacts pair.
        expect(fields, findsNWidgets(6));

        final alias = fields.first;
        final code = fields.at(1);
        expect(tester.widget<TextField>(alias).textInputAction,
            TextInputAction.next,
            reason: 'alias is not the last field — Next must move on');
        expect(tester.widget<TextField>(code).textInputAction,
            TextInputAction.done,
            reason: 'code is the last field in the pair');

        await tester.ensureVisible(alias);
        await tester.tap(alias);
        await tester.pump();
        expect(tester.testTextInput.isVisible, isTrue,
            reason: 'tapping the field must show the keyboard');

        // Tab walks the focus order alias -> code.
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(
          tester
              .widget<EditableText>(find.byType(EditableText).at(1))
              .focusNode
              .hasFocus,
          isTrue,
          reason: 'Tab from the alias field must land on the code field');

        await tester.tap(find.text('Settings'));
        await tester.pump();
        expect(tester.testTextInput.isVisible, isFalse,
            reason: 'tapping outside the field must dismiss the keyboard');
      } finally {
        await _unmountTree(tester);
      }
    });

    testWidgets('SOS form: phone fields take Next, safety plan takes newline',
        (tester) async {
      try {
        await pumpSettings(tester);
        final formFields = find.byType(TextFormField);
        // Tree order: Sponsor Phone, Sponsor / Peer Phone, Backup Helpline,
        // safety plan.
        expect(formFields, findsNWidgets(4));
        // TextFormField does not expose textInputAction itself; read it off
        // the TextField it builds.
        TextInputAction? actionOf(int index) {
          final inner = find.descendant(
            of: find.byType(TextFormField).at(index),
            matching: find.byType(TextField),
          );
          return tester.widget<TextField>(inner).textInputAction;
        }

        expect(actionOf(0), TextInputAction.next);
        expect(actionOf(1), TextInputAction.next);
        expect(actionOf(2), TextInputAction.next);
        expect(actionOf(3), TextInputAction.newline,
            reason: 'the two-line reminder takes newlines, not Done');
      } finally {
        await _unmountTree(tester);
      }
    });

    testWidgets('U5 refreshState re-reads meeting sources', (tester) async {
      try {
        final key = GlobalKey<SettingsScreenState>();
        await pumpSettings(tester, key: key);
        expect(find.text('example.org/meetings.json'), findsNothing,
            reason: 'no feed is configured yet');

        // A feed added AFTER the screen mounted: only a refresh re-reads it.
        await MeetingFinderService()
            .setSources(['https://example.org/meetings.json']);
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('example.org/meetings.json'), findsNothing,
            reason: 'the mounted screen must not re-read on its own');

        key.currentState!.refreshState();
        await _pumpUntil(tester,
            () => find.text('example.org/meetings.json').evaluate().isNotEmpty);
        expect(find.text('example.org/meetings.json'), findsOneWidget,
            reason: 'refreshState() must re-run _loadMeetingSources');
      } finally {
        await _unmountTree(tester);
      }
    });

    testWidgets('U11 Replay onboarding entry opens the flow',
        (tester) async {
      try {
        await pumpSettings(tester);
        final entry = find.text('Replay onboarding');
        await tester.ensureVisible(entry);
        await tester.tap(entry);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(OnboardingScreen), findsOneWidget);
        expect(find.text('Step 1 of 7'), findsOneWidget);
        _expectPageRoute(tester, find.byType(OnboardingScreen));
      } finally {
        await _unmountTree(tester);
      }
    });

    testWidgets('U11 replay to completion returns to Settings and keeps '
        'the biometric lock', (tester) async {
      try {
        // A profile with the lock on: the replay must carry it forward,
        // not silently switch it off (see _finalizeOnboarding).
        await db.saveProfile(Profile(
          id: 'active_user_profile',
          createdAt: 0,
          biometricLockEnabled: true,
          selectedGoals: '[]',
          activePaths: '[]',
          selectedValues: '[]',
        ));
        await pumpSettings(tester);
        final entry = find.text('Replay onboarding');
        await tester.ensureVisible(entry);
        await tester.tap(entry);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Step 1 of 7'), findsOneWidget);

        Future<void> tapNextTo(String stepText) async {
          await tester.tap(find.text('Next'));
          await _pumpUntil(
              tester, () => find.text(stepText).evaluate().isNotEmpty);
          // Let the page slide finish before tapping into its content.
          for (var i = 0; i < 3; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }

        // Steps 0-3 have no gate: four advances reach the values step.
        await tapNextTo('Step 2 of 7');
        await tapNextTo('Step 3 of 7');
        await tapNextTo('Step 4 of 7');
        await tapNextTo('Step 5 of 7');

        // The values step needs 3 picks before Next works.
        for (final value in ['Honesty', 'Courage', 'Humility']) {
          final chip = find.text(value);
          await tester.ensureVisible(chip);
          await tester.tap(chip);
          await tester.pump();
        }
        await tapNextTo('Step 6 of 7'); // -> step 5 (phone)
        // The phone is optional: an empty number advances.
        await tapNextTo('Step 7 of 7'); // -> step 6 (avatar)
        await tester.tap(find.text('Initialize Platform'));
        // Finalize must have STARTED: the overlay text proves the tap
        // reached _nextStep on the last step (if this fails, the tap
        // missed or the walk never reached the last step).
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Constructing Your Path…'), findsOneWidget,
            reason: 'tapping Initialize Platform must start finalize');
        // Finalize runs async db work, then the replay callback pops back
        // to Settings. If finalize throws, its catch shows an error
        // SnackBar instead — surface that text rather than waiting out
        // the whole window silently.
        String? finalizeError;
        for (var i = 0; i < 200; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          if (find.text('Replay onboarding').evaluate().isNotEmpty) break;
          final err = find.textContaining('Error initializing platform');
          if (err.evaluate().isNotEmpty) {
            finalizeError = tester.widget<Text>(err.first).data;
            break;
          }
        }
        expect(finalizeError, isNull,
            reason: 'finalize threw: $finalizeError');
        expect(find.text('Replay onboarding'), findsOneWidget);
        // The pop's reverse animation still has the onboarding route in
        // the tree for ~250ms after Settings becomes visible, so wait for
        // the route to actually leave before asserting it is gone.
        await _pumpUntil(tester,
            () => find.byType(OnboardingScreen).evaluate().isEmpty);
        expect(find.byType(OnboardingScreen), findsNothing,
            reason: 'finishing a replay must pop back to Settings');
        expect(find.text('Replay onboarding'), findsOneWidget);
        final profile =
            await db.getProfile('active_user_profile');
        expect(profile, isNotNull);
        expect(profile!.biometricLockEnabled, isTrue,
            reason: 'the replay must not switch the biometric lock off');
      } finally {
        await _unmountTree(tester);
      }
    });

    testWidgets('U15 7th Tradition tile opens via AppMotion.pageRoute',
        (tester) async {
      try {
        await pumpSettings(tester);
        // The section header carries the same text; scope to the tile.
        final tile = find.widgetWithText(
            ListTile, '7th Tradition & Support');
        expect(tile, findsOneWidget);
        await tester.ensureVisible(tile);
        await tester.tap(tile);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(SeventhTraditionScreen), findsOneWidget);
        _expectPageRoute(tester, find.byType(SeventhTraditionScreen));
        await tester.binding.handlePopRoute();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.widgetWithText(ListTile, '7th Tradition & Support'),
            findsOneWidget);
      } finally {
        await _unmountTree(tester);
      }
    });
  });

  group('U11 onboarding exit guard', () {
    late RecoveryDatabase db;

    setUp(() async {
      FlutterSecureStoragePlatform.instance =
          TestFlutterSecureStoragePlatform({});
      setMockPrefsValues({});
      db = RecoveryDatabase.forTesting(NativeDatabase.memory());
      RecoveryPetService.bindDatabase(db);
    });

    tearDown(() async {
      await db.close();
    });

    Future<void> pumpHost(WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: AppColors.themeDataFor(
                const ThemePreference(), Brightness.light),
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      AppMotion.pageRoute(
                        context,
                        builder: (_) => OnboardingScreen(
                          database: db,
                          onOnboardingComplete: () {},
                        ),
                      ),
                    ),
                    child: const Text('Open onboarding'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Open onboarding'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Step 1 of 7'), findsOneWidget);
    }

    testWidgets('back on step 0 asks before leaving; Leave exits',
        (tester) async {
      try {
        await pumpHost(tester);

        await tester.binding.handlePopRoute();
        await tester.pump();
        expect(find.text('Leave setup?'), findsOneWidget,
            reason: 'back on step 0 must confirm — the answers are '
                'in-memory only until finalize');

        await tester.tap(find.text('Stay'));
        await tester.pump();
        expect(find.text('Leave setup?'), findsNothing);
        expect(find.text('Step 1 of 7'), findsOneWidget,
            reason: 'Stay must keep the user in the flow');

        await tester.binding.handlePopRoute();
        await tester.pump();
        await tester.tap(find.text('Leave'));
        // Leave pops the dialog first (its reverse animation), and only
        // then pops the flow itself — wait for the host to reappear
        // rather than a single fixed pump.
        await _pumpUntil(tester,
            () => find.text('Open onboarding').evaluate().isNotEmpty);
        // The host text shows as soon as the pop starts, while the flow
        // is still animating out — wait for the route to actually leave.
        await _pumpUntil(tester,
            () => find.byType(OnboardingScreen).evaluate().isEmpty);
        expect(find.byType(OnboardingScreen), findsNothing);
        expect(find.text('Open onboarding'), findsOneWidget,
            reason: 'Leave must pop the flow back to the host');
      } finally {
        await _unmountTree(tester);
      }
    });

    testWidgets('back past step 0 steps back without asking',
        (tester) async {
      try {
        await pumpHost(tester);

        await tester.tap(find.text('Next'));
        await _pumpUntil(
            tester, () => find.text('Step 2 of 7').evaluate().isNotEmpty);
        for (var i = 0; i < 3; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }

        await tester.binding.handlePopRoute();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('Leave setup?'), findsNothing,
            reason: 'mid-flow back steps back, it does not offer to leave');
        expect(find.text('Step 1 of 7'), findsOneWidget);
      } finally {
        await _unmountTree(tester);
      }
    });
  });

  group('U15 pageRoute call site — chatbot', () {
    late RecoveryDatabase db;

    setUp(() async {
      setMockPrefsValues({'gguf_download_dismissed_v1': true});
      FlutterSecureStoragePlatform.instance =
          TestFlutterSecureStoragePlatform({});
      const storage = FlutterSecureStorage();
      await storage.write(
          key: 'journal_master_key_v1',
          value: base64Encode(
              Uint8List.fromList(List<int>.generate(32, (i) => i * 2 + 1))));
      db = RecoveryDatabase.forTesting(NativeDatabase.memory());
      RecoveryPetService.bindDatabase(db);
    });

    tearDown(() async {
      await db.close();
    });

    testWidgets('walk action card opens the urge screen via pageRoute',
        (tester) async {
      try {
        tester.view.physicalSize = const Size(800, 1600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        // When the TFLite asset loads the reply is model-driven; when it
        // does not, the keyword fallback returns the same walk reply.
        await CoachTfliteIntentService.loadModel();

        await tester.pumpWidget(MaterialApp(home: ChatbotScreen(database: db)));
        await tester.pump(const Duration(milliseconds: 100));

        const walkText = "let's go for a walk outside";
        await tester.enterText(find.byType(TextField), walkText);
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(find.byTooltip('Send message'));

        final cardAction = find.descendant(
          of: find.byType(CoachPromptCard),
          matching: find.text('Log a walk'),
        );
        await _pumpUntil(tester, () => cardAction.evaluate().isNotEmpty);
        await tester.ensureVisible(cardAction);
        await tester.tap(cardAction);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.byType(CravingUrgeScreen), findsOneWidget,
            reason: 'the suggestWalk action must open the urge screen');
        _expectPageRoute(tester, find.byType(CravingUrgeScreen));
      } finally {
        await _unmountTree(tester);
      }
    });
  });
}
