// lib/services/sos_notification_service.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../core/resources/external_launch_helper.dart';

class SosNotificationService {
  /// One shared floor for a STORED SOS contact number (P-RT-6 / RT-C2).
  ///
  /// A stored sponsor / helpline number must carry at least
  /// [minPhoneDigits] digits: anything shorter is not a dialable contact
  /// (a 3-digit value such as `123` is a typo, not a number), and the SOS
  /// tile would otherwise offer a dead dial. Empty is valid — both
  /// writers treat the number as optional.
  ///
  /// This floor is deliberately NOT the dial-edge floor. The tel: launch
  /// guard in `ExternalLaunchHelper.validationError` still accepts
  /// >= 3 characters, because it guards any dial attempt — including
  /// emergency short codes such as 911 — while this validator guards
  /// what gets STORED as a contact. Do not "reconcile" the two by
  /// lowering this one: a stored `911` would pass the dial guard and
  /// still be a useless sponsor number.
  static const int minPhoneDigits = 7;

  /// The single error string both writers show for a too-short number.
  static const String invalidPhoneMessage = 'Enter a valid phone number';

  /// The digits of [value], ignoring formatting, spaces, and any stray
  /// non-digit characters (a pasted `abc` contributes zero digits).
  static String digitsOf(String value) =>
      value.replaceAll(RegExp(r'\D'), '');

  /// Returns null when [value] is empty (optional) or carries at least
  /// [minPhoneDigits] digits, else [invalidPhoneMessage]. Shared by the
  /// Settings SOS save and the onboarding sponsor-phone step so the two
  /// writers can never disagree again.
  static String? validatePhoneNumber(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    if (digitsOf(value).length < minPhoneDigits) {
      return invalidPhoneMessage;
    }
    return null;
  }

  /// Convenience for non-form callers.
  static bool isValidPhoneNumber(String? value) =>
      validatePhoneNumber(value) == null;

  /// The input filter shared by both writers: only dialable characters
  /// can be typed or pasted. Alphabetic input never reaches the
  /// validator from the UI; the validator still rejects it (zero digits)
  /// for any programmatic caller.
  static final FilteringTextInputFormatter phoneInputFormatter =
      FilteringTextInputFormatter.allow(RegExp(r'[0-9+() -]'));
  static final FlutterLocalNotificationsPlugin _notificationsPlugin = FlutterLocalNotificationsPlugin();

  /// SOS contacts, kept in flutter_secure_storage (P20, CF-1). These three
  /// used to live in plaintext SharedPreferences, which left a sponsor
  /// phone, a help-line number, and free-text safety-plan content (triggers,
  /// warning signs, coping actions) in plaintext prefs XML. Same pattern as
  /// the #60 pairing-code move in `SponsorLinkService`: the key strings are
  /// unchanged, only the store moved, and a legacy prefs entry is migrated
  /// into secure storage (and deleted) on the next read. The remaining SOS
  /// prefs keys (`sos_enabled`, `sos_lock_screen_public`,
  /// `sos_notif_permission_requested_v1`) are non-sensitive booleans and
  /// stay in SharedPreferences.
  static const String secureSponsor = 'sos_sponsor_phone';
  static const String secureCustom = 'sos_custom_help_phone';
  static const String secureSafetyPlan = 'sos_safety_plan';
  static const String prefEnabled = 'sos_enabled';
  static const String prefLockScreenPublic = 'sos_lock_screen_public';
  static const String prefNotifPermissionRequested = 'sos_notif_permission_requested_v1';

  static const FlutterSecureStorage _secure = FlutterSecureStorage();

  /// Bound on every secure-storage call. A platform call is an unbounded
  /// await: with no platform implementation registered (widget tests that
  /// never install the secure-storage mock) the read/write Future never
  /// settles at all under FakeAsync — it does not even throw — so any
  /// screen awaiting [getStoredSettings] hung forever with its loader
  /// spinning (StoryVignetteScreen via `loadRelapsePlan`, rea_phase5). A
  /// dead keychain on device would do the same. 5s is far above a normal
  /// keychain round-trip (ms); on expiry the read degrades to the prefs
  /// fallback and the write is treated as failed, never as hung.
  static const Duration _secureTimeout = Duration(seconds: 5);

  /// Bounded best-effort secure write for [saveSettings]: one dead key
  /// must not abort the other writes or the Drift write the caller makes
  /// next (the Drift profile copy is canonical). Failures are logged.
  static Future<void> _writeSecure(String key, String? value) async {
    if (value == null) return;
    try {
      await _secure.write(key: key, value: value).timeout(_secureTimeout);
    } catch (e) {
      debugPrint('[sos] secure SOS write failed ($key): $e');
    }
  }

  static Future<void> initialize() async {
    // A DRAWABLE name, not a mipmap reference. The plugin resolves this with
    // getIdentifier(name, "drawable", packageName), so "@mipmap/ic_launcher"
    // always resolved to 0 and threw `invalid_icon` -- the SOS lifeline had
    // never initialised and the boot-time catch hid it as a log line.
    // See res/drawable/ic_stat_sos.xml for the full account.
    const androidSettings = AndroidInitializationSettings('ic_stat_sos');
    const iosSettings = DarwinInitializationSettings();
    const initSettings = InitializationSettings(android: androidSettings, iOS: iosSettings);
    await _notificationsPlugin.initialize(settings: initSettings);
  }

  /// Android 13+ gates every shown/scheduled notification behind a runtime
  /// POST_NOTIFICATIONS grant. One-shot, persisted, and only ever invoked
  /// from a user gesture (first SOS sheet open) — never at boot, so the
  /// permission dialog never interrupts startup. Returns null when the
  /// platform API is unavailable.
  static Future<bool?> ensureNotificationPermission() async {
    try {
      final prefs = SharedPreferencesAsync();
      if (await prefs.getBool(prefNotifPermissionRequested) ?? false) return true;
      final android = _notificationsPlugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      final granted = await android?.requestNotificationsPermission();
      await prefs.setBool(prefNotifPermissionRequested, true);
      return granted;
    } catch (_) {
      return null;
    }
  }

  /// Reads one SOS contact from secure storage, migrating a legacy
  /// plaintext prefs entry of the same name on first sight (and deleting
  /// the prefs copy). The secure copy is authoritative when both exist:
  /// the legacy entry is still deleted so no plaintext copy remains. A
  /// failed secure write never deletes the legacy entry — losing both
  /// copies would silently unlink the contact — and the legacy value is
  /// returned so the caller still works.
  static Future<String?> _readSecureOrMigrate(String key) async {
    String? secureValue;
    try {
      // Bounded: on expiry the read degrades to null and the prefs
      // fallback below runs (see _secureTimeout).
      secureValue = await _secure.read(key: key).timeout(
        _secureTimeout,
        onTimeout: () => null,
      );
    } catch (e) {
      debugPrint('[sos] secure SOS read failed: $e');
    }
    String? legacyValue;
    try {
      final prefs = await SharedPreferences.getInstance();
      legacyValue = prefs.getString(key);
      if (legacyValue != null) {
        if (secureValue == null) {
          try {
            // Bounded too: a timeout throws, the catch below keeps the
            // legacy entry (deleting it before the write lands would lose
            // the contact) and returns the legacy value.
            await _secure
                .write(key: key, value: legacyValue)
                .timeout(_secureTimeout);
            await prefs.remove(key);
            return legacyValue;
          } catch (e) {
            debugPrint('[sos] SOS migration to secure storage failed: $e');
            return legacyValue;
          }
        }
        await prefs.remove(key);
      }
    } catch (_) {}
    return secureValue ?? legacyValue;
  }

  /// Deletes any plaintext prefs copies of the SOS trio, from BOTH prefs
  /// stores. Called on every save so a stale plaintext entry can never
  /// survive alongside the secure copy — and called from `main()` right
  /// after the P26 legacy->async migration, because that copy carries
  /// every legacy key into the async store too, including any surviving
  /// plaintext trio entry. `_readSecureOrMigrate` only ever looks at the
  /// legacy store, so without the async pass here the migrated copy
  /// would linger unread and undeleted.
  static Future<void> deletePlaintextPrefsCopies() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(secureSponsor);
      await prefs.remove(secureCustom);
      await prefs.remove(secureSafetyPlan);
    } catch (_) {}
    try {
      final asyncPrefs = SharedPreferencesAsync();
      await asyncPrefs.remove(secureSponsor);
      await asyncPrefs.remove(secureCustom);
      await asyncPrefs.remove(secureSafetyPlan);
    } catch (_) {}
  }

  /// Persists the SOS contacts to secure storage. Only non-null arguments
  /// are written, so a caller updating one contact (e.g. the relapse-plan
  /// sync writing only the safety plan) cannot blank the other two.
  static Future<void> saveSettings({
    String? sponsor,
    String? custom,
    String? safetyPlan,
  }) async {
    if (sponsor != null) await _writeSecure(secureSponsor, sponsor);
    if (custom != null) await _writeSecure(secureCustom, custom);
    if (safetyPlan != null) await _writeSecure(secureSafetyPlan, safetyPlan);
    await deletePlaintextPrefsCopies();
  }

  /// Reads the SOS settings: the contact trio from secure storage (with
  /// one-time migration of any legacy plaintext prefs entry) and the
  /// non-sensitive toggles from SharedPreferences. The contact values are
  /// returned raw: `null` means never written, `''` means explicitly
  /// cleared — the settings screen's one-time Drift reconciliation needs
  /// that distinction (a cleared number must not resurrect the stale
  /// onboarding value held in the profile).
  static Future<({String? custom, bool enabled, bool lockScreenPublic, String safetyPlan, String? sponsor})> getStoredSettings() async {
    final prefs = SharedPreferencesAsync();
    final sponsor = await _readSecureOrMigrate(secureSponsor);
    final custom = await _readSecureOrMigrate(secureCustom);
    final safetyPlan = await _readSecureOrMigrate(secureSafetyPlan);
    return (
      custom: custom,
      enabled: await prefs.getBool(prefEnabled) ?? true,
      lockScreenPublic: await prefs.getBool(prefLockScreenPublic) ?? true,
      safetyPlan: safetyPlan ?? '',
      sponsor: sponsor,
    );
  }

  static Future<void> startPersistentSos({
    String? sponsorPhone,
    String? customHelpPhone,
    String safetyPlan = '',
  }) async {
    // Lock-screen visibility follows the stored flag, read here with the
    // same key and default (public) as getStoredSettings — the flag's read
    // path and default are unchanged. Public shows the SOS content on the
    // lock screen; secret reveals no part of it on a secure lock screen
    // (NotificationVisibility, flutter_local_notifications 22.3.0).
    final prefs = SharedPreferencesAsync();
    final lockScreenPublic =
        await prefs.getBool(prefLockScreenPublic) ?? true;
    final androidDetails = AndroidNotificationDetails(
      'sos_persistent',
      'SOS Persistent Help',
      channelDescription: 'Always-on SOS lifeline',
      importance: Importance.high,
      priority: Priority.high,
      ongoing: true,
      autoCancel: false,
      visibility: lockScreenPublic
          ? NotificationVisibility.public
          : NotificationVisibility.secret,
    );
    final details = NotificationDetails(android: androidDetails);
    
    await _notificationsPlugin.show(
      id: 988001,
      title: 'SOS Recovery Lifeline',
      body: 'Tap for immediate support options.',
      notificationDetails: details,
    );
  }

  static Future<bool> launchTel(String number) {
    return ExternalLaunchHelper.dialNumber(null, number);
  }

  static Future<bool> launchSms(String number, {String? body}) {
    return ExternalLaunchHelper.sendSms(null, number, body: body);
  }
}
