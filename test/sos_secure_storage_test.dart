// test/sos_secure_storage_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// Coverage for P20 (CF-1): the SOS trio (sponsor phone, custom help
// phone, safety plan) lives in flutter_secure_storage, never plaintext
// SharedPreferences. A legacy prefs entry is migrated into secure
// storage (and deleted) on the next read; the secure copy is
// authoritative when both exist.

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_secure_storage/test/test_flutter_secure_storage_platform.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'prefs_test_helper.dart';

import 'package:recovery_for_all/services/sos_notification_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const storage = FlutterSecureStorage();

  setUp(() async {
    FlutterSecureStoragePlatform.instance =
        TestFlutterSecureStoragePlatform({});
    setMockPrefsValues({});
  });

  Future<void> seedLegacyPrefs({
    String sponsor = '612-555-0100',
    String custom = '612-555-0101',
    String plan = 'Call sponsor first, then breathe.',
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('sos_sponsor_phone', sponsor);
    await prefs.setString('sos_custom_help_phone', custom);
    await prefs.setString('sos_safety_plan', plan);
  }

  Future<bool> prefsHas(String key) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.containsKey(key);
  }

  test('legacy plaintext prefs trio migrates to secure storage', () async {
    await seedLegacyPrefs();

    final settings = await SosNotificationService.getStoredSettings();

    expect(settings.sponsor, '612-555-0100');
    expect(settings.custom, '612-555-0101');
    expect(settings.safetyPlan, 'Call sponsor first, then breathe.');
    expect(settings.enabled, isTrue);
    expect(settings.lockScreenPublic, isTrue);

    // The plaintext copies are gone: no prefs reader can find them again.
    expect(await prefsHas('sos_sponsor_phone'), isFalse);
    expect(await prefsHas('sos_custom_help_phone'), isFalse);
    expect(await prefsHas('sos_safety_plan'), isFalse);

    // The secure copies hold the migrated values.
    expect(await storage.read(key: 'sos_sponsor_phone'), '612-555-0100');
    expect(await storage.read(key: 'sos_custom_help_phone'), '612-555-0101');
    expect(await storage.read(key: 'sos_safety_plan'),
        'Call sponsor first, then breathe.');

    // A second read returns the same values from secure storage.
    final again = await SosNotificationService.getStoredSettings();
    expect(again.sponsor, '612-555-0100');
    expect(again.custom, '612-555-0101');
    expect(again.safetyPlan, 'Call sponsor first, then breathe.');
  });

  test('secure copy wins over a stale legacy prefs copy, which is deleted',
      () async {
    await storage.write(key: 'sos_sponsor_phone', value: '612-555-0200');
    await storage.write(key: 'sos_custom_help_phone', value: '612-555-0201');
    await storage.write(key: 'sos_safety_plan', value: 'Secure plan text.');
    await seedLegacyPrefs();

    final settings = await SosNotificationService.getStoredSettings();

    expect(settings.sponsor, '612-555-0200');
    expect(settings.custom, '612-555-0201');
    expect(settings.safetyPlan, 'Secure plan text.');
    expect(await prefsHas('sos_sponsor_phone'), isFalse);
    expect(await prefsHas('sos_custom_help_phone'), isFalse);
    expect(await prefsHas('sos_safety_plan'), isFalse);
  });

  test('saveSettings writes secure storage and deletes legacy prefs copies',
      () async {
    await seedLegacyPrefs();

    await SosNotificationService.saveSettings(
      sponsor: '612-555-0300',
      custom: '612-555-0301',
      safetyPlan: 'New plan text.',
    );

    expect(await storage.read(key: 'sos_sponsor_phone'), '612-555-0300');
    expect(await storage.read(key: 'sos_custom_help_phone'), '612-555-0301');
    expect(await storage.read(key: 'sos_safety_plan'), 'New plan text.');
    expect(await prefsHas('sos_sponsor_phone'), isFalse);
    expect(await prefsHas('sos_custom_help_phone'), isFalse);
    expect(await prefsHas('sos_safety_plan'), isFalse);

    final settings = await SosNotificationService.getStoredSettings();
    expect(settings.sponsor, '612-555-0300');
    expect(settings.custom, '612-555-0301');
    expect(settings.safetyPlan, 'New plan text.');
  });

  test('saveSettings writes only the contacts it is given', () async {
    await SosNotificationService.saveSettings(safetyPlan: 'Plan only.');

    expect(await storage.read(key: 'sos_safety_plan'), 'Plan only.');
    expect(await storage.read(key: 'sos_sponsor_phone'), isNull);
    expect(await storage.read(key: 'sos_custom_help_phone'), isNull);

    final settings = await SosNotificationService.getStoredSettings();
    expect(settings.sponsor, isNull);
    expect(settings.custom, isNull);
    expect(settings.safetyPlan, 'Plan only.');
  });

  test('defaults with nothing stored', () async {
    final settings = await SosNotificationService.getStoredSettings();

    expect(settings.sponsor, isNull);
    expect(settings.custom, isNull);
    expect(settings.safetyPlan, isEmpty);
    expect(settings.enabled, isTrue);
    expect(settings.lockScreenPublic, isTrue);
  });

  test(
      'P20 x P26: async-store plaintext trio copies (left by the boot migration) are deleted too',
      () async {
    // The P26 boot migration copies every legacy key into the async
    // store, including any surviving plaintext trio entry — but
    // `_readSecureOrMigrate` only ever looks at the legacy store, so
    // without an async pass that copy would linger with no reader.
    final asyncPrefs = SharedPreferencesAsync();
    await asyncPrefs.setString('sos_sponsor_phone', '612-555-0400');
    await asyncPrefs.setString('sos_custom_help_phone', '612-555-0401');
    await asyncPrefs.setString('sos_safety_plan', 'Async plan text.');
    await seedLegacyPrefs();

    await SosNotificationService.deletePlaintextPrefsCopies();

    expect(
      await asyncPrefs.containsKey('sos_sponsor_phone'),
      isFalse,
      reason: 'no plaintext SOS contact may survive in the async store',
    );
    expect(await asyncPrefs.containsKey('sos_custom_help_phone'), isFalse);
    expect(await asyncPrefs.containsKey('sos_safety_plan'), isFalse);
    expect(await prefsHas('sos_sponsor_phone'), isFalse);
    expect(await prefsHas('sos_custom_help_phone'), isFalse);
    expect(await prefsHas('sos_safety_plan'), isFalse);
  });

  testWidgets(
      'getStoredSettings completes with no secure-storage platform (rea5 regression)',
      (tester) async {
    // Regression: an unmocked flutter_secure_storage method channel never
    // settles under FakeAsync — the read Future neither completes nor
    // throws — so a caller awaiting getStoredSettings hung forever with
    // its loader spinning. StoryVignetteScreen hit it via
    // ResilienceModifierService.buildContext ->
    // EncryptedWorksheetService.loadRelapsePlan, and both
    // rea_phase5 "renders cleanly" tests timed out in pumpAndSettle
    // (3/3 runs on the branch, 0/2 on baseline 8288edf). The bounded
    // read in _readSecureOrMigrate must degrade to the prefs fallback
    // instead. This test drops the mock platform installed by setUp and
    // pumps fake time forward the way pumpAndSettle does.
    FlutterSecureStoragePlatform.instance =
        MethodChannelFlutterSecureStorage();

    var done = false;
    ({String? custom, bool enabled, bool lockScreenPublic, String safetyPlan,
            String? sponsor})? result;
    SosNotificationService.getStoredSettings().then((v) {
      result = v;
      done = true;
    });
    // Three sequential bounded reads (5s each) = up to 15s of fake time.
    for (var i = 0; i < 200 && !done; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(done, isTrue);
    expect(result!.sponsor, isNull);
    expect(result!.custom, isNull);
    expect(result!.safetyPlan, isEmpty);
  });
}
