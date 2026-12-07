// test/fellowship_scanner_seam_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// P28 (x-m20): the MobileScanner seam. FellowshipSyncScreen builds its
// scanner through injectable `scannerControllerBuilder` / `scannerBuilder`
// (mirroring ResourceWebScreen). These tests pump the screen with a fake
// scanner widget, prove the fake — not the real camera widget — renders,
// and drive a scan through the captured onDetect callback without a camera.
//
// The mobile_scanner method channel is mocked to answer stop/start, since
// the screen stops the camera the moment a code is accepted; without the
// mock the real controller's stop() throws MissingPluginException in a
// widget test.

import 'package:drift/drift.dart' hide Column, isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/screens/fellowship_sync_screen.dart';
import 'package:recovery_for_all/services/fellowship_attestation_service.dart';
import 'package:recovery_for_all/services/recovery_pet_service.dart';

import 'prefs_test_helper.dart';

/// Models a keystore that is unavailable (locked/corrupt): every access
/// throws, so the screen never obtains a signing identity and the scan
/// reaches the empty-payload branch. Uses the service's own test seam
/// (`FellowshipAttestationService.keyStore`).
///
/// This is load-bearing, not belt-and-braces: with the real secure-storage
/// platform left unmocked, `_loadAlias` never completes and the stage never
/// leaves `idle` — the scan then hits the 'already complete' branch instead
/// of the identity branch (proven by a probe run: 'Step 1 of 3' never
/// appeared in 30 pumps, and the toast was the 'already complete' text).
/// The accessibility test mocks the platform with an empty map instead,
/// which lets a keypair be minted; that would take the verify-failure
/// branch, not this one.
class _ThrowingKeyStore implements AttestationKeyStore {
  static final _error = MissingPluginException('no keystore in this test');

  @override
  Future<String?> read(String key) async => throw _error;

  @override
  Future<void> write(String key, String value) async => throw _error;

  @override
  Future<void> delete(String key) async => throw _error;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecoveryDatabase db;
  late AttestationKeyStore previousKeyStore;

  setUp(() {
    setMockPrefsValues({});
    previousKeyStore = FellowshipAttestationService.keyStore;
    FellowshipAttestationService.keyStore = _ThrowingKeyStore();
    db = RecoveryDatabase.forTesting(NativeDatabase.memory() as QueryExecutor);
    RecoveryPetService.bindDatabase(db);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('dev.steenbakker.mobile_scanner/scanner/method'),
      (MethodCall call) async => null,
    );
  });

  tearDown(() async {
    FellowshipAttestationService.keyStore = previousKeyStore;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('dev.steenbakker.mobile_scanner/scanner/method'),
      null,
    );
    await db.close();
  });

  Future<void> pumpScreen(
    WidgetTester tester, {
    void Function(BarcodeCapture capture)? onDetectCaptured,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FellowshipSyncScreen(
            database: db,
            scannerBuilder: (controller, onDetect) {
              return _FakeScanner(
                onDetect: (capture) {
                  onDetectCaptured?.call(capture);
                  onDetect(capture);
                },
              );
            },
          ),
        ),
      ),
    );
    await _pumpUntil(
      tester,
      // 'Step 1 of 3' only renders once _beginExchange has run and the
      // stage is `offering` — waiting for the tab label alone returns on
      // the first frame, before the async init has set the stage, and the
      // scan then hits the `idle` branch ('already complete') instead of
      // the empty-payload branch this test is about.
      () => find.textContaining('Step 1 of 3').evaluate().isNotEmpty,
    );
  }

  testWidgets('injected scannerBuilder renders instead of the camera',
      (tester) async {
    await pumpScreen(tester);
    await tester.tap(find.text('Scan Peer'));
    // hitTestable, not mere presence: TabBarView builds the scan page
    // offstage before the tab animation lands, and a presence check
    // returns on the first pump while the button is still untappable.
    await _pumpUntil(
      tester,
      () =>
          find.text('Fake scanner — no camera').hitTestable().evaluate().isNotEmpty,
    );

    expect(find.text('Fake scanner — no camera').hitTestable(),
        findsOneWidget);
    expect(find.byType(MobileScanner), findsNothing);
  });

  testWidgets('a scan through the fake reaches _handleScanned',
      (tester) async {
    BarcodeCapture? seen;
    await pumpScreen(
      tester,
      onDetectCaptured: (capture) => seen = capture,
    );
    await tester.tap(find.text('Scan Peer'));
    await _pumpUntil(
      tester,
      () => find.text('Simulate scan').hitTestable().evaluate().isNotEmpty,
    );

    // In a widget test this device has no signing identity (secure storage
    // is unavailable), so the screen reports that instead of verifying —
    // but only a scan that actually reached _handleScanned produces any
    // toast at all.
    await tester.tap(find.text('Simulate scan'));
    await _pumpUntil(
      tester,
      () =>
          find.textContaining('could not create a signing identity').evaluate().isNotEmpty,
    );

    expect(seen, isNotNull);
    expect(seen!.barcodes.single.rawValue, 'not-a-handshake');
    expect(
      find.textContaining('could not create a signing identity'),
      findsOneWidget,
    );
  });
}

/// Bounded pumps only: FellowshipSyncScreen never settles under
/// pumpAndSettle (the screen reschedules frames — same reason the
/// handshake live-region test uses its own _pumpUntil). The loop gives up
/// after 3 s and lets the caller's expect() report the missing widget.
Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition,
) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (condition()) return;
  }
}

/// Stand-in for the camera view: renders a marker and offers one button
/// that fires `onDetect` with a garbage code, as a real scan would.
class _FakeScanner extends StatelessWidget {
  const _FakeScanner({required this.onDetect});

  final void Function(BarcodeCapture capture) onDetect;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Text('Fake scanner — no camera'),
        TextButton(
          onPressed: () => onDetect(
            BarcodeCapture(
              barcodes: const [Barcode(rawValue: 'not-a-handshake')],
            ),
          ),
          child: const Text('Simulate scan'),
        ),
      ],
    );
  }
}
