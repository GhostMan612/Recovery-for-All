// lib/main.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences/util/legacy_to_async_migration_util.dart';

import 'core/app_navigator.dart';
import 'core/frame_telemetry.dart';
import 'core/motion/app_motion.dart';
import 'core/privacy/privacy_capability.dart';
import 'core/providers.dart';
import 'core/theme/app_colors.dart';
import 'database/recovery_database.dart';
import 'features/sync/application/sync_outbox_coordinator.dart';
import 'screens/splash_screen.dart';
import 'services/community_feed_service.dart';
import 'services/gentle_reminder_service.dart';
import 'services/hardware_tier_service.dart';
import 'services/sos_notification_service.dart';
import 'services/recovery_pet_service.dart';
import 'services/step_counter_service.dart';
import 'services/journal_crypto_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 0. One-time prefs migration (P26): the legacy sync API stores keys
  // under the `flutter.` prefix while SharedPreferencesAsync stores them
  // bare, so a bare API swap would orphan every stored setting. Copy once,
  // gated by the marker below in the async store; safe to re-run, and a
  // failure here must never block boot (every reader falls back to empty).
  try {
    await _migratePrefsToAsync().timeout(const Duration(seconds: 8));
  } catch (e) {
    debugPrint('[boot] prefs migration skipped: $e');
  }

  // P6 (X-M6): bounded image-cache budget. Flutter's default is 100 MiB;
  // the app decodes full-screen 768x1376 JPEG backdrops plus map tiles, so
  // an unbounded cache grows until the low-end device reclaims it mid-frame.
  // 50 MiB is the single cap for the app — if another lane sets this too,
  // the coordinator reconciles to one value at rebase (see P21).
  PaintingBinding.instance.imageCache.maximumSizeBytes = 50 * 1024 * 1024;

  // P6 (X-M6): frame telemetry is the precondition for measuring every
  // other perf fix. Debug/profile only; release builds pay nothing.
  if (kDebugMode || kProfileMode) {
    FrameTelemetry.instance.attach();
  }

  JournalCryptoService.initLifecycleObserver();
  await HardwareTierService.initialize();
  await AppMotion.initialize();
  await PrivacyCapabilityService.initialize();

  // 0. Firebase (Recovery Circle cloud sync) — activates only when
  // android/app/google-services.json exists; local-only otherwise.
  // Timeout-guarded: a hung platform channel must never stall app boot.
  //
  // WO-P0-PRIVACY-DURABILITY: Decouple Firebase SDK initialization from user-authorized
  // anonymous sign-in. Session authorization defaults to denied on every fresh process.
  // Old persisted consent never automatically authorizes outbound network activity.
  CommunityFeedService.initPrivacyListener();

  try {
    await Firebase.initializeApp().timeout(const Duration(seconds: 8));
    final cloudAllowed = await PrivacyCapabilityService.isGranted(PrivacyCapability.cloudSync);
    if (cloudAllowed) {
      await FirebaseAuth.instance.signInAnonymously().timeout(const Duration(seconds: 8));
      // Auth is a prerequisite, not a confirmed active Firestore feed. The
      // stream listener marks remoteReady only after its first valid snapshot.
      CommunityFeedService.remoteReady = false;
      debugPrint('[boot] firebase: authenticated (Circle feed connecting on demand)');
    } else {
      CommunityFeedService.remoteReady = false;
      debugPrint('[boot] firebase: initialized (cloud sync not consented — local-first mode)');
    }
  } catch (e) {
    CommunityFeedService.remoteReady = false;
    debugPrint('[boot] firebase: local-only mode ($e)');
  }

  // 1. Initialize the modern notification bridge — never block boot
  try {
    await SosNotificationService.initialize().timeout(const Duration(seconds: 4));
  } catch (e) {
    debugPrint('[boot] sos init skipped: $e');
  }
  try {
    await GentleReminderService.initialize().timeout(const Duration(seconds: 4));
  } catch (e) {
    debugPrint('[boot] gentle init skipped: $e');
  }
  unawaited(GentleReminderService.rescheduleIfEnabled().timeout(const Duration(seconds: 4)).catchError((e) => debugPrint('[boot] reschedule skipped: $e')));
  debugPrint('[boot] notifications: ready');
  
  // 2. Safely retrieve user preferences and restore SOS state if active
  try {
    final sosSettings = await SosNotificationService.getStoredSettings().timeout(const Duration(seconds: 4));
    if (sosSettings.enabled) {
      await SosNotificationService.startPersistentSos(
        sponsorPhone: sosSettings.sponsor,
        customHelpPhone: sosSettings.custom,
        safetyPlan: sosSettings.safetyPlan,
      ).timeout(const Duration(seconds: 4));
    }
  } catch (e) {
    debugPrint('[boot] sos restore skipped: $e');
  }

  // 3. Initialize step counter for walk verification — never request permission at boot
  try {
    await StepCounterService.instance.initialize().timeout(const Duration(seconds: 4));
    debugPrint('[boot] step counter: ready');
  } catch (e) {
    debugPrint('[boot] step counter init skipped: $e');
  }

  // 4. Mount the local-first database
  final database = RecoveryDatabase();
  RecoveryPetService.bindDatabase(database);
  SyncOutboxCoordinator.instance.attach(database);

  runApp(
    ProviderScope(
      // One database instance for the whole app. Without this override
      // `databaseProvider` lazily builds a SECOND RecoveryDatabase, which is a
      // second SQLCipher connection to the same encrypted file (lock
      // contention, and a second key read). Anything that watches a provider
      // must resolve to the instance the screens already use.
      overrides: [databaseProvider.overrideWithValue(database)],
      child: RecoveryCompanionApp(database: database),
    ),
  );
}

/// Marker in the async store recording that the one-time legacy prefs
/// migration has run. Pinned by invariant 3: renaming it re-runs the copy
/// and overwrites newer async values with stale legacy ones, so the literal
/// must never change. (The pet dual-write mirror is NOT part of the copy's
/// consumers — `_savePet` still writes the legacy store.)
const String prefsAsyncMigrationCompletedKey =
    'prefs_async_migration_completed_v1';

/// Copies every legacy prefs value into the SharedPreferencesAsync store,
/// once. The legacy instance here exists solely to feed this migration;
/// the only other `getInstance()` calls in `lib/` are the pet dual-write
/// fallback (deliberate Drift fallback, P26) and the SOS trio's
/// legacy-store reads in `SosNotificationService` (`_readSecureOrMigrate`
/// + `deletePlaintextPrefsCopies`, P20 — those must target the legacy
/// store, because that is where the plaintext entries live).
Future<void> _migratePrefsToAsync() async {
  final legacy = await SharedPreferences.getInstance();
  await migrateLegacySharedPreferencesToSharedPreferencesAsyncIfNecessary(
    legacySharedPreferencesInstance: legacy,
    sharedPreferencesAsyncOptions: const SharedPreferencesOptions(),
    migrationCompletedKey: prefsAsyncMigrationCompletedKey,
  );
  // P20 x P26: the copy above carries every legacy key into the async
  // store, including any surviving plaintext SOS trio entry. The trio
  // lives in secure storage now, so drop the async copies — otherwise a
  // plaintext contact would survive the migration with no reader and no
  // deleter. (The legacy copies are migrated to secure storage by
  // `SosNotificationService._readSecureOrMigrate` on first read.)
  await SosNotificationService.deletePlaintextPrefsCopies();
}

class RecoveryCompanionApp extends ConsumerStatefulWidget {
  final RecoveryDatabase database;

  const RecoveryCompanionApp({
    super.key,
    required this.database,
  });

  @override
  ConsumerState<RecoveryCompanionApp> createState() =>
      _RecoveryCompanionAppState();
}

/// T2: the outbox coordinator owns a consent-callback registration and an
/// [AppLifecycleListener]; the app widget is the only teardown hook in
/// production (engine detach / hot restart tear the tree down), so dispose
/// the singleton here. Without this, `attach()` is a no-op after a hot
/// restart (`_attached` stays true) and the coordinator keeps flushing to
/// the pre-restart database while its stale consent callback stays
/// registered. On a real process kill nothing runs — the OS reclaims the
/// process — so this is about restarts and tests, not shutdown cleanup.
class _RecoveryCompanionAppState extends ConsumerState<RecoveryCompanionApp> {
  @override
  void dispose() {
    SyncOutboxCoordinator.instance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pref = ref.watch(themeProvider);
    final platform = MediaQuery.platformBrightnessOf(context);
    final brightness = pref.resolve(platform);
    return ValueListenableBuilder<bool>(
      valueListenable: AppMotion.userReduceMotion,
      builder: (context, _, _) => MaterialApp(
        navigatorKey: appNavigatorKey,
        title: 'Private Recovery Coach',
        debugShowCheckedModeBanner: false,
        theme: AppColors.themeDataFor(pref, Brightness.light),
        darkTheme: AppColors.themeDataFor(pref, Brightness.dark),
        themeMode: pref.mode == AppThemeMode.system
            ? ThemeMode.system
            : (brightness == Brightness.dark ? ThemeMode.dark : ThemeMode.light),
        // P6: debug-only frame-telemetry overlay above the navigator.
        // The builder runs inside MaterialApp's theme, so the overlay can
        // read the color scheme. Release builds get the child untouched.
        builder: (context, child) => kDebugMode
            ? Stack(
                children: [
                  child ?? const SizedBox.shrink(),
                  const FrameTelemetryOverlay(),
                ],
              )
            : child ?? const SizedBox.shrink(),
        home: SplashScreen(database: widget.database),
      ),
    );
  }
}
