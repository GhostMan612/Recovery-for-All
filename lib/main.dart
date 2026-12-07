// lib/main.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/app_navigator.dart';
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
  // P21 (x-m1) image decode budget: bound the in-memory image cache so
  // full-res background/atlas decodes cannot grow it without limit on a
  // 4 GB device. Flutter's default is 100 MB / 1000 images; this lane sets
  // a 32 MiB cap. The P6 frame-telemetry lane owns the same cap and may
  // retune the value once device memory profiles exist — the coordinator
  // reconciles the duplicate at rebase.
  PaintingBinding.instance.imageCache.maximumSizeBytes = 32 * 1024 * 1024;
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

class RecoveryCompanionApp extends ConsumerWidget {
  final RecoveryDatabase database;

  const RecoveryCompanionApp({
    super.key,
    required this.database,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
        home: SplashScreen(database: database),
      ),
    );
  }
}
