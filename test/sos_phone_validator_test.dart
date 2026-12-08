// test/sos_phone_validator_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// P-RT-6 / RT-C2: one shared SOS phone validator. The Settings SOS save
// and the onboarding sponsor-phone step must reject the same numbers
// with the same error and accept the same numbers — a 3-digit or
// alphabetic value is rejected by both, a 7+-digit number is accepted
// by both. The rule lives on SosNotificationService; these tests pin
// both writers to it.

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recovery_for_all/core/motion/app_motion.dart';
import 'package:recovery_for_all/core/providers.dart';
import 'package:recovery_for_all/core/theme/app_colors.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/screens/onboarding_screen.dart';
import 'package:recovery_for_all/screens/settings_screen.dart';
import 'package:recovery_for_all/services/sos_notification_service.dart';

import 'bounded_pump.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SosNotificationService.validatePhoneNumber', () {
    test('empty is valid (the number is optional in both writers)', () {
      expect(SosNotificationService.validatePhoneNumber(null), isNull);
      expect(SosNotificationService.validatePhoneNumber(''), isNull);
      expect(SosNotificationService.validatePhoneNumber('   '), isNull);
    });

    test('rejects a 3-digit value', () {
      expect(
        SosNotificationService.validatePhoneNumber('123'),
        SosNotificationService.invalidPhoneMessage,
      );
      expect(
        SosNotificationService.validatePhoneNumber('612-555'),
        SosNotificationService.invalidPhoneMessage,
      );
    });

    test('rejects an alphabetic value (zero digits)', () {
      expect(
        SosNotificationService.validatePhoneNumber('abc'),
        SosNotificationService.invalidPhoneMessage,
      );
      expect(
        SosNotificationService.validatePhoneNumber('call-me'),
        SosNotificationService.invalidPhoneMessage,
      );
    });

    test('accepts a 7+-digit number, formatted or bare', () {
      expect(
        SosNotificationService.validatePhoneNumber('6125550199'),
        isNull,
      );
      expect(
        SosNotificationService.validatePhoneNumber('612-555-0199'),
        isNull,
      );
      expect(
        SosNotificationService.validatePhoneNumber('+1 (612) 555-0199'),
        isNull,
      );
      expect(
        SosNotificationService.validatePhoneNumber('5550199'),
        isNull,
      );
    });

    test('rejects 911 as a stored contact (emergency short codes still '
        'dial via the launch guard — see the validator doc comment)', () {
      expect(
        SosNotificationService.validatePhoneNumber('911'),
        SosNotificationService.invalidPhoneMessage,
      );
    });
  });

  group('SOS phone writers (P-RT-6)', () {
    late RecoveryDatabase db;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStoragePlatform.instance =
          TestFlutterSecureStoragePlatform({});
      AppMotion.debugReset();
      db = RecoveryDatabase.forTesting(NativeDatabase.memory());
    });

    tearDown(() async {
      AppMotion.debugReset();
      await db.close();
    });

    Future<void> pumpSettings(WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: AppColors.themeDataFor(
              const ThemePreference(),
              Brightness.dark,
            ),
            home: SettingsScreen(database: db),
          ),
        ),
      );
      await pumpUntil(
        tester,
        () => find.text('Midnight Slate').evaluate().isNotEmpty,
      );
    }

    testWidgets('Settings rejects a 3-digit sponsor phone on save',
        (tester) async {
      await pumpSettings(tester);

      // Anchored on the rendered label text (the label persists after
      // text entry; TextFormField exposes no decoration getter).
      final sponsorField = find.ancestor(
        of: find.text('Sponsor / Peer Phone'),
        matching: find.byType(TextFormField),
      );
      await tester.ensureVisible(sponsorField);
      await tester.enterText(sponsorField, '123');
      await tester.pump();

      final saveButton = find.text('Save SOS Contacts');
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pump();

      // The same error the shared validator returns — and no save
      // happened, so the saved-confirmation snackbar never appears.
      // Two copies: Settings binds TWO phone fields to the one
      // _sponsorController ('Sponsor Phone' + 'Sponsor / Peer Phone'),
      // so both flag the same bad value. That duplication predates
      // P-RT-6 and is out of scope here; the validator is what changed.
      expect(
        find.text(SosNotificationService.invalidPhoneMessage),
        findsNWidgets(2),
      );
      expect(find.text('SOS contacts saved for offline access.'),
          findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'onboarding shows the same error for a 3-digit number and '
        'advances once it is 7+ digits', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: AppColors.themeDataFor(
              const ThemePreference(),
              Brightness.dark,
            ),
            home: OnboardingScreen(
              database: db,
              onOnboardingComplete: () {},
            ),
          ),
        ),
      );
      await tester.pump();

      Future<void> tapNextTo(String stepText) async {
        await tester.tap(find.text('Next'));
        await pumpUntil(
          tester,
          () => find.text(stepText).evaluate().isNotEmpty,
        );
        // Let the page slide finish before tapping into its content.
        await pumpFrames(tester);
      }

      // Steps 0-3 have no gate: four advances reach the values step
      // (index 4, 'Step 5 of 7').
      await tapNextTo('Step 2 of 7');
      await tapNextTo('Step 3 of 7');
      await tapNextTo('Step 4 of 7');
      await tapNextTo('Step 5 of 7');
      expect(find.text('Step 5 of 7'), findsOneWidget);

      // The values step needs 3 picks before Next works. The chip Wrap
      // scrolls: later chips sit below the fold until scrolled into view.
      for (final value in ['Honesty', 'Courage', 'Humility']) {
        final chip = find.text(value);
        await tester.ensureVisible(chip);
        await tester.tap(chip);
        await tester.pump();
      }
      await tapNextTo('Step 6 of 7'); // -> step 5 (phone)
      expect(find.text('Step 6 of 7'), findsOneWidget);

      // Anchored on the decoration (stable across text entry), not the
      // rendered hint text, which vanishes once the field has content.
      final phoneField = find.byWidgetPredicate(
        (w) =>
            w is TextField &&
            w.decoration?.hintText == 'For the immediate SOS dialer.',
      );
      await tester.ensureVisible(phoneField);
      await tester.enterText(phoneField, '123');
      await tester.pump();
      await tester.tap(find.text('Next'));
      await tester.pump();

      // Same error string as Settings, and still on the phone step.
      expect(
        find.text(SosNotificationService.invalidPhoneMessage),
        findsOneWidget,
      );
      expect(find.text('Step 6 of 7'), findsOneWidget);

      // A 7+-digit number advances to the last step.
      await tester.enterText(phoneField, '612-555-0199');
      await tester.pump();
      await tapNextTo('Step 7 of 7');
      expect(find.text('Step 7 of 7'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
