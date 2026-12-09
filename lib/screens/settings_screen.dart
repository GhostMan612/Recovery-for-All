// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:app_settings/app_settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/dashboard_providers.dart';
import '../core/motion/app_motion.dart';
import '../core/privacy/privacy_capability.dart';
import '../core/providers.dart';
import '../core/resources/external_launch_helper.dart';
import '../core/theme/app_colors.dart';
import '../widgets/app_primitives.dart';
import '../widgets/themed_background.dart';
import '../database/recovery_database.dart';
import '../services/ambient_audio_service.dart';
import '../services/community_feed_service.dart';
import '../services/companion_guide_service.dart';
import '../services/feedback_service.dart';
import '../services/gguf_fit.dart';
import '../services/gguf_inference_service.dart';
import '../services/gguf_model_service.dart';
import '../services/model_downloader.dart';
import '../services/shared_gguf_models.dart';
import '../services/shared_gguf_store_service.dart';
import '../services/gentle_reminder_service.dart';
import '../services/journal_crypto_service.dart';
import '../services/resource_link_health.dart';
import '../services/meeting_finder_service.dart';
import '../features/navigator/data/atlas_dtos.dart';
import '../features/navigator/data/navigator_repository.dart';
import '../services/data_export_service.dart';
import '../services/sponsor_link_service.dart';
import 'onboarding_screen.dart';
import 'seventh_tradition_screen.dart';
import '../services/sos_notification_service.dart';
import 'sponsor_mode_screen.dart';
import 'support_tickets_screen.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  final RecoveryDatabase database;

  const SettingsScreen({super.key, required this.database});

  /// Public so the dashboard shell can hold a GlobalKey and call
  /// `refreshState()` when this screen is selected as a persistent tab.
  @override
  SettingsScreenState createState() => SettingsScreenState();
}

class SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _sponsorController = TextEditingController();
  final _customHelpController = TextEditingController();
  final _safetyPlanController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _isLoading = true;
  List<String> _meetingSources = [];
  bool _refreshingMeetings = false;
  String? _lastMeetingRefresh;
  bool _isModerator = false;
  bool _reminderEnabled = false;
  int _reminderMinutes = 8 * 60;
  bool _biometricEnabled = false;
  bool _soundEnabled = true;
  bool _hapticsEnabled = true;
  bool _ambientPlaying = false;
  bool _ggufSupported = false;
  bool _ggufEnabled = false;
  String? _ggufSelectedModel;
  Set<String> _ggufDownloaded = {};
  bool _ggufDownloading = false;
  double _ggufProgress = 0;
  // M16: set by the Cancel button (and by dispose) and read by
  // [GgufModelService.downloadModel] before each chunk, so a tap stops the
  // transfer and the service deletes the partial `.tmp` file. (The shared
  // store routes through the same helper; see [_downloadGgufModel].)
  bool _ggufDownloadCancelled = false;

  // Shared GGUF store (spec §10): folder state, last scan, suggestion.
  bool _sharedSetup = false;
  bool _sharedGrantLost = false;
  String? _sharedParentName;
  List<SharedModelInfo> _sharedModels = [];
  GgufSuggestion? _sharedSuggestion;
  // D14: catalog models missing from the shared folder (absent, or
  // present with the wrong size/hash), with fit info + download buttons.
  List<SharedMissingModel> _sharedMissing = [];
  bool _sharedScanning = false;
  bool _sharedMigrating = false;
  bool _migrationPromptedThisSession = false;
  final TextEditingController _sponsorAliasController = TextEditingController();
  final TextEditingController _sponsorCodeController = TextEditingController();
  SponsorIdentity? _registeredSponsor;

  final MeetingFinderService _meetingFinder = MeetingFinderService();
  final NavigatorRepository _navigatorRepo = NavigatorRepository();
  AtlasStaticNetworkStatus? _transitFeedStatus;
  AtlasOfflineStatus? _transitOfflineStatus;
  bool _refreshingTransitFeed = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
    _loadMeetingSources();
    _loadTransitFeedStatus();
  }

  /// Re-reads persisted state.
  ///
  /// Phase 9: this screen became a persistent tab inside an `IndexedStack`, so
  /// it is constructed once and never rebuilt. Loading only in `initState`
  /// meant every toggle showed whatever was true when the app launched, and
  /// `_biometricEnabled` could contradict what `SplashScreen` actually
  /// enforces (it reads Drift directly, not from here). The shell calls this
  /// when the Profile destination is selected, so arriving at the tab always
  /// shows current state.
  ///
  /// U5: every loader `initState` runs must be re-run here. `_loadProfile`
  /// covers the profile + GGUF state and `_loadTransitFeedStatus` the transit
  /// feed; `_loadMeetingSources` was the one missing, so a feed added or
  /// removed elsewhere (or a directory refresh) never showed until relaunch.
  void refreshState() {
    if (!mounted) return;
    _loadProfile();
    _loadMeetingSources();
    _loadTransitFeedStatus();
  }

  @override
  void dispose() {
    // M16: leaving the screen stops an in-flight download instead of
    // letting a 350 MB–2.7 GB transfer run on with nowhere to report to.
    _ggufDownloadCancelled = true;
    if (_ambientPlaying) AmbientAudioService.stop();
    _sponsorController.dispose();
    _customHelpController.dispose();
    _safetyPlanController.dispose();
    _sponsorAliasController.dispose();
    _sponsorCodeController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    final profile = await widget.database.getProfile('active_user_profile');
    final moderator = await CommunityFeedService.isModerator();
    final reminderEnabled = await GentleReminderService.getEnabled();
    final reminderMinutes = await GentleReminderService.getMinutesOfDay();
    final sound = await FeedbackService.soundEnabled();
    final haptics = await FeedbackService.hapticsEnabled();
    // P20: SOS contacts live in secure storage; the Drift `profiles`
    // copy is canonical going forward and is preferred on read once the
    // one-time reconciliation below has run. The secure copy is the
    // fallback — and the migration source — because Settings previously
    // wrote prefs-only: for anyone who edited SOS contacts in Settings,
    // the profile still holds the stale onboarding value while secure
    // holds the latest edit (or an explicit clear, ''), so preferring
    // the profile unconditionally would resurrect a removed or replaced
    // number. Effective value: the secure value when one was ever
    // written (null = never set), else the profile copy. Whenever the
    // effective value differs from the profile copy it is backfilled
    // into the profile, so the two copies agree from here on and the
    // save path below (which writes both) keeps them in sync.
    final sos = await SosNotificationService.getStoredSettings();
    final sponsorPhone = sos.sponsor ?? profile?.sponsorPhone ?? '';
    final customHelp = sos.custom ?? profile?.customHelpPhone ?? '';
    final safetyPlan = sos.safetyPlan;
    if (sponsorPhone != (profile?.sponsorPhone ?? '')) {
      await widget.database.setProfileSosPhones(
        'active_user_profile',
        sponsorPhone: sponsorPhone,
      );
    }
    if (customHelp != (profile?.customHelpPhone ?? '')) {
      await widget.database.setProfileSosPhones(
        'active_user_profile',
        customHelpPhone: customHelp,
      );
    }
    if (mounted) {
      _sponsorController.text = sponsorPhone;
      _customHelpController.text = customHelp;
      _safetyPlanController.text = safetyPlan;
      setState(() {
        _isLoading = false;
        _isModerator = moderator;
        _reminderEnabled = reminderEnabled;
        _reminderMinutes = reminderMinutes;
        _biometricEnabled = profile?.biometricLockEnabled ?? false;
        _soundEnabled = sound;
        _hapticsEnabled = haptics;
      });
    }
    final sponsor = await SponsorLinkService.registeredSponsor();
    if (mounted) setState(() => _registeredSponsor = sponsor);
    await _loadGgufState();
  }

  /// Model ids available anywhere, keyed once per model id: the legacy
  /// downloaded set ∪ the catalog ids present in the last shared-folder
  /// scan. A shared copy suppresses the catalog download card for the
  /// same id (PocketPal dedup rule — see
  /// [SharedGgufStoreService.modelIdsInScan]): the kept download is the
  /// card, the stub never renders.
  Set<String> get _ggufAvailable => {
        ..._ggufDownloaded,
        ...SharedGgufStoreService.modelIdsInScan(_sharedModels),
      };

  Future<void> _loadGgufState() async {
    final service = GgufModelService();
    await service.detectDeviceTier();
    final supported = service.isSupported;
    final enabled = await service.isEnabled();
    final selected = await service.getSelectedModelId();
    final downloaded = await service.getDownloadedModels();
    if (!mounted) return;
    setState(() {
      _ggufSupported = supported;
      _ggufEnabled = enabled && supported;
      _ggufSelectedModel = selected;
      _ggufDownloaded = downloaded;
    });
    await _loadSharedState();
  }

  /// Shared-folder state for the model screen (spec §10): setup, grant,
  /// last scan, suggestion. A scanner failure (no channel on this
  /// platform, I/O) leaves the legacy model list working and the shared
  /// section shows its not-available state.
  Future<void> _loadSharedState({bool promptMigration = true}) async {
    final store = SharedGgufStoreService();
    final setup = await store.isSetup();
    var grantLost = await store.isGrantLost();
    List<SharedModelInfo> models = [];
    GgufSuggestion? suggestion;
    List<SharedMissingModel> missing = [];
    String? parentName;
    if (setup && !grantLost) {
      try {
        final folder = await store.getFolderInfo();
        parentName = folder.parentName;
        models = await store.scan();
        suggestion = await store.suggest();
        missing = await store.missingCatalogModels();
      } on SharedGgufGrantLost {
        grantLost = true;
      } on SharedGgufUnavailable {
        // Non-Android platform: no SAF channel; the shared section stays
        // in its not-set-up state.
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _sharedSetup = setup;
      _sharedGrantLost = grantLost;
      _sharedParentName = parentName;
      _sharedModels = models;
      _sharedSuggestion = suggestion;
      _sharedMissing = missing;
    });
    if (promptMigration && setup && !grantLost) {
      _promptMigrationIfNeeded();
    }
  }

  /// First-run flow (spec §10): system folder picker → grant → create /
  /// adopt `.Sovereign_GGUFs`. Also the "Change folder" and grant-loss
  /// reconnect path.
  Future<void> _setupSharedFolder() async {
    final store = SharedGgufStoreService();
    try {
      final folder = await store.pickAndSetupFolder();
      if (folder == null) return; // user cancelled the picker
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Shared folder set: ${folder.parentName}/.Sovereign_GGUFs',
          ),
        ),
      );
      await _loadSharedState();
    } on SharedGgufUnavailable {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('The shared model folder is only available on Android.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not set up the shared folder: $e')),
      );
    }
  }

  Future<void> _rescanShared() async {
    setState(() => _sharedScanning = true);
    try {
      // D12: Rescan rebuilds `models.json` from the folder scan, so a
      // lost index entry is metadata, never a lost model.
      try {
        await SharedGgufStoreService().rebuildIndexFromScan();
      } catch (_) {
        // A failed rebuild still reloads whatever state is readable
        // below (a lost grant surfaces the reconnect prompt there).
      }
      await _loadSharedState(promptMigration: false);
    } finally {
      if (mounted) setState(() => _sharedScanning = false);
    }
  }

  /// One-time migration prompt (spec §9): move legacy app-private models
  /// into the shared folder. Per-model choice; "Not now" asks again only
  /// on the next app update, and dismissing the dialog asks again next
  /// time the screen loads. Shown at most once per screen lifetime.
  Future<void> _promptMigrationIfNeeded() async {
    if (_migrationPromptedThisSession) return;
    _migrationPromptedThisSession = true;
    final store = SharedGgufStoreService();
    if (!await store.shouldPromptMigration()) return;
    final pending = await store.pendingMigrationFiles();
    if (pending.isEmpty || !mounted) return;
    final rows = <({File file, String sizeLabel})>[];
    for (final file in pending) {
      final mb = await file.length() / (1024 * 1024);
      rows.add((file: file, sizeLabel: '${mb.round()} MB'));
    }
    final selected = rows.map((r) => r.file.path).toSet();
    if (!mounted) return;
    final move = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor:
              Theme.of(context).colorScheme.surfaceContainer,
          title: Text(
            'Move models to the shared folder?',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your Sovereign apps share one model folder, so each '
                  'model is downloaded once. These models are still in '
                  'this app\'s private folder — moving them copies each '
                  'file, verifies it, then deletes the original.',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                for (final row in rows)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      row.file.uri.pathSegments.last,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface,
                        fontSize: 13,
                      ),
                    ),
                    subtitle: Text(
                      row.sizeLabel,
                      style: TextStyle(
                        color:
                            Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                    value: selected.contains(row.file.path),
                    onChanged: (value) {
                      setDialogState(() {
                        if (value == true) {
                          selected.add(row.file.path);
                        } else {
                          selected.remove(row.file.path);
                        }
                      });
                    },
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(
                'Not now',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Move selected'),
            ),
          ],
        ),
      ),
    );
    if (move == true) {
      await _migrateFiles(
        rows
            .where((r) => selected.contains(r.file.path))
            .map((r) => r.file)
            .toList(),
      );
    } else if (move == false) {
      await store.declineMigration();
    }
    // Dismissed (null): ask again next time the screen loads.
  }

  Future<void> _migrateFiles(List<File> files) async {
    if (files.isEmpty) return;
    setState(() => _sharedMigrating = true);
    final store = SharedGgufStoreService();
    var moved = 0;
    for (final file in files) {
      if (await store.migrateLegacyFile(file)) moved++;
    }
    if (!mounted) return;
    setState(() => _sharedMigrating = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          moved == files.length
              ? 'Moved $moved model${moved == 1 ? '' : 's'} to the shared folder.'
              : 'Moved $moved of ${files.length} models. The rest stay in the app folder.',
        ),
      ),
    );
    await _loadSharedState(promptMigration: false);
  }

  /// Loads a scanned shared model for chat (spec §8, §11). A file whose
  /// hash is unknown to this app's catalog loads only after an explicit
  /// confirmation naming the file and its hash.
  Future<void> _loadSharedModel(SharedModelInfo model) async {
    final catalogKnown = model.sha256 != null &&
        GgufModelService.catalog
            .any((c) => c.sha256Hex == model.sha256);
    var confirmed = true;
    if (!catalogKnown && model.sha256 != null) {
      confirmed = await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              backgroundColor:
                  Theme.of(context).colorScheme.surfaceContainer,
              title: Text(
                'Load an unverified model?',
                style:
                    TextStyle(color: Theme.of(context).colorScheme.onSurface),
              ),
              content: Text(
                'This file is not in this app\'s model catalog:\n\n'
                '${model.file}\nSHA-256: ${model.sha256}\n\n'
                'It was found in the shared folder but no Sovereign app '
                'has recorded this hash. Load it only if you trust where '
                'it came from.',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      color:
                          Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('Load anyway'),
                ),
              ],
            ),
          ) ??
          false;
    }
    if (!confirmed) return;
    final ok = await GgufInferenceService.loadSharedModel(
      model,
      userConfirmedUnknownHash: !catalogKnown,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? '${model.name ?? model.file} loaded for deeper chat.'
              : 'Could not load ${model.file} — verification failed.',
        ),
      ),
    );
  }

  Future<void> _toggleGguf(bool value) async {
    final service = GgufModelService();
    await service.setEnabled(value);
    // R24: toggling in Settings clears persistent chat dismissal
    if (value) {
      final prefs = SharedPreferencesAsync();
      await prefs.remove('gguf_download_dismissed_v1');
    }
    if (!mounted) return;
    setState(() => _ggufEnabled = value);
  }

  Future<void> _downloadGgufModel(GgufModelInfo model) async {
    final service = GgufModelService();
    setState(() {
      _ggufDownloading = true;
      _ggufProgress = 0;
      _ggufDownloadCancelled = false;
    });
    // Routes through the shared store: into `.Sovereign_GGUFs` when set
    // up, legacy app-private only when never set up, and a lost grant
    // refuses instead of silently downloading privately. The download
    // runs through the runtime-keyed downloader (REA steal #26, AI
    // Edge Gallery, Apache-2.0), so the "cancelled" report below is
    // gated on the runtime actually supporting cancel.
    final downloader = modelDownloaderFor(ModelRuntime.gguf);
    final ok = await downloader.download(
      model.id,
      onStatusUpdated: (status) {
        if (status.state != ModelDownloadState.inProgress) return;
        if (mounted) setState(() => _ggufProgress = status.progress);
      },
      isCancelled: () => _ggufDownloadCancelled,
    );
    if (!mounted) return;
    setState(() => _ggufDownloading = false);
    if (ok) {
      await service.setSelectedModelId(model.id);
      // Clear chat dismissal so offline AI prompt respects new download
      final prefs = SharedPreferencesAsync();
      await prefs.remove('gguf_download_dismissed_v1');
      if (!mounted) return;
      setState(() {
        _ggufSelectedModel = model.id;
        _ggufDownloaded.add(model.id);
      });
      // A download into the shared folder changes the scan, the
      // suggestion, and the D14 missing list — reload them.
      await _loadSharedState(promptMigration: false);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(ok
              ? '${model.name} ready for offline use.'
              : downloader.supportsCancel && _ggufDownloadCancelled
                  ? 'Download cancelled.'
                  : 'Download failed: ${GgufModelService.lastDownloadError ?? 'unknown error'}')),
    );
  }

  /// D13: deletes a downloaded model. When the model lives in the
  /// shared `.Sovereign_GGUFs` folder, the delete goes through the
  /// guarded `deleteSharedModel`: a live lease blocks with a prompt
  /// naming the file and the leasing package, and an only-copy file
  /// needs a second confirmation naming the file. The legacy
  /// app-private copy (if any) is deleted too, and the shared state
  /// reloads so the scan, suggestion, and missing list stay truthful.
  Future<void> _deleteGgufModel(GgufModelInfo model) async {
    // The shared file for this catalog model, from the last scan: the
    // SHA-256 match, or the `<id>.gguf` name of a migrated legacy file.
    String? sharedFile;
    for (final scanned in _sharedModels) {
      if (scanned.sha256 != null &&
          model.sha256Hex != null &&
          scanned.sha256 == model.sha256Hex) {
        sharedFile = scanned.file;
        break;
      }
    }
    if (sharedFile == null) {
      for (final scanned in _sharedModels) {
        if (scanned.file == '${model.id}.gguf') {
          sharedFile = scanned.file;
          break;
        }
      }
    }
    if (sharedFile != null && _sharedSetup && !_sharedGrantLost) {
      final file = sharedFile;
      try {
        final attempt =
            await SharedGgufStoreService().deleteSharedModel(file);
        if (attempt.result == SharedDeleteResult.blockedByLease) {
          // Live lease: prompt naming the file and the leasing app;
          // retry with confirmation only on an explicit "Delete anyway".
          if (!mounted) return;
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              backgroundColor:
                  Theme.of(context).colorScheme.surfaceContainer,
              title: Text('Delete $file anyway?',
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface)),
              content: Text(
                'Another Sovereign app (${attempt.leasingPackage ?? 'unknown'}) '
                'opened $file recently, so it may still be using it. '
                'Deleting it will break that app until it downloads the '
                'model again.',
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant)),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: Text('Cancel',
                      style: TextStyle(
                          color: Theme.of(context)
                              .colorScheme
                              .onSurfaceVariant)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor:
                          Theme.of(context).colorScheme.error),
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: Text('Delete anyway',
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.onError)),
                ),
              ],
            ),
          );
          if (confirmed != true) return;
          final retry = await SharedGgufStoreService()
              .deleteSharedModel(file, userConfirmed: true);
          if (retry.result != SharedDeleteResult.deleted &&
              retry.result != SharedDeleteResult.notFound) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Could not delete $file.')),
            );
            return;
          }
        } else if (attempt.result == SharedDeleteResult.needsConfirmation) {
          // Only copy of a catalog entry: confirm naming the file.
          if (!mounted) return;
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              backgroundColor:
                  Theme.of(context).colorScheme.surfaceContainer,
              title: Text('Delete the only copy of $file?',
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface)),
              content: Text(
                'This is the only copy of ${model.name} in the shared '
                'folder. You will need to download it again to use it.',
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant)),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: Text('Cancel',
                      style: TextStyle(
                          color: Theme.of(context)
                              .colorScheme
                              .onSurfaceVariant)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor:
                          Theme.of(context).colorScheme.error),
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: Text('Delete',
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.onError)),
                ),
              ],
            ),
          );
          if (confirmed != true) return;
          final retry = await SharedGgufStoreService()
              .deleteSharedModel(file, userConfirmed: true);
          if (retry.result != SharedDeleteResult.deleted &&
              retry.result != SharedDeleteResult.notFound) {
            if (!mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Could not delete $file.')),
            );
            return;
          }
        } else if (attempt.result == SharedDeleteResult.failed) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not delete $file.')),
          );
          return;
        }
      } on SharedGgufGrantLost {
        // The grant went away mid-delete: leave everything as it is
        // and let the reconnect prompt handle it.
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text(
                  'Shared folder disconnected — reconnect to delete the shared copy.')),
        );
        return;
      }
    }
    await GgufModelService().deleteModel(model.id);
    final downloaded = await GgufModelService().getDownloadedModels();
    if (!mounted) return;
    setState(() => _ggufDownloaded = downloaded);
    await _loadSharedState(promptMigration: false);
  }

  /// M16: stop an in-flight model download. The service checks its
  /// `isCancelled` callback before writing each chunk and deletes the
  /// partial `.tmp` file, so setting this flag is enough — the failure
  /// branch above then reports the cancellation through the normal path.
  void _cancelGgufDownload() {
    if (!_ggufDownloading || _ggufDownloadCancelled) return;
    setState(() => _ggufDownloadCancelled = true);
  }

  Future<void> _toggleReminder(bool value) async {
    final granted =
        await GentleReminderService.setSchedule(
      enabled: value,
      minutesOfDay: _reminderMinutes,
    );
    if (!mounted) return;
    setState(() => _reminderEnabled = granted ? value : false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        content: Text(
          granted
              ? (value
                  ? 'Daily invitation set for ${GentleReminderService.formatMinutes(_reminderMinutes)}'
                  : 'Reminder turned off')
              : 'Notification permission was denied',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
        ),
      ),
    );
  }

  Future<void> _pickReminderTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _reminderMinutes ~/ 60, minute: _reminderMinutes % 60),
    );
    if (picked == null) return;
    final minutes = picked.hour * 60 + picked.minute;
    if (!mounted) return;
    setState(() => _reminderMinutes = minutes);
    if (_reminderEnabled) {
      await GentleReminderService.setSchedule(enabled: true, minutesOfDay: minutes);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        content: Text(
          'Invitation set for ${GentleReminderService.formatMinutes(minutes)}',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
        ),
      ),
    );
  }

  Future<void> _toggleBiometric(bool want) async {
    // Targeted single-column update. saveProfile() replaces every column from a
    // snapshot read above, so a concurrent write (onboarding finishing
    // selectedGoals, or the SOS service persisting sponsorPhone) was silently
    // reverted by toggling one boolean..
    const profileId = 'active_user_profile';
    if (!want) {
      await widget.database.setProfileBiometricLock(profileId, false);
      if (!mounted) return;
      setState(() => _biometricEnabled = false);
      return;
    }

    // Confirm the device can actually do it before saving the flag.
    try {
      final auth = LocalAuthentication();
      final ok = await auth.authenticate(
        localizedReason: 'Confirm to enable biometric unlock',
        biometricOnly: true,
      );
      if (!ok) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Not confirmed — lock stays off')),
        );
        return;
      }
      await widget.database.setProfileBiometricLock(profileId, true);
      if (!mounted) return;
      setState(() => _biometricEnabled = true);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('No biometrics enrolled on this device')),
      );
    }
  }

  Future<void> _verifyResourceLinks() async {
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Check external resource links?'),
        content: const Text(
          'This contacts third-party recovery websites to check whether '
          'their pages respond. Those websites can see your network address '
          'and request metadata. No journal content is included.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Check links'),
          ),
        ],
      ),
    );
    if (approved != true || !mounted) return;

    final urls = ResourceLinkHealth.allRegistryUrls();
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Checking ${urls.length} links…')));
    final service = ResourceLinkHealth.instance;
    final (checked, broken) = await service.verifyAll(urls, null);
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(broken == 0
            ? 'All $checked links are alive.'
            : '$broken of $checked links look down — affected entries are '
                'dimmed in the Library and Community screens (details '
                'still readable).')));
  }

  Future<void> _resetDashboardLayout() async {
    // Go through the notifier. Removing the four keys directly left
    // dashboardLayoutProvider — a non-autoDispose Notifier — alive holding the
    // old order, so the next saveToolOrder re-persisted the order the user had
    // just reset, and nothing repainted until a full process restart (which is
    // what "reopen to see" was really asking for). It also duplicated the four
    // key literals, exactly the partial-rename desync verify_invariants.py
    // exists to catch.
    await ref.read(dashboardLayoutProvider.notifier).resetAll();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dashboard layout reset.')));
  }

  Future<void> _changeJournalPin() async {
    final scheme = Theme.of(context).colorScheme;
    final current = await _promptPinText('Enter your current journal PIN');
    if (current == null || !mounted) return;
    final ok = await JournalCryptoService.verifyPin(current);
    if (!ok) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('That PIN did not match — nothing changed'),
          backgroundColor: scheme.error));
      return;
    }
    if (!mounted) return;
    final next =
        await _promptPinText('Choose your new ${JournalCryptoService.pinLength}-digit PIN');
    if (next == null || !mounted) return;
    final confirm =
        await _promptPinText('Confirm the new PIN');
    if (confirm == null || !mounted) return;
    if (confirm != next) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('The two new PINs did not match — nothing changed'),
          backgroundColor: scheme.error));
      return;
    }
    try {
      await JournalCryptoService.setPin(next);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Journal PIN updated')));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('PIN must be exactly 6 digits'),
          backgroundColor: scheme.error));
    }
  }

  Future<String?> _promptPinText(String title) {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        title: Text(title,
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 16)),
        content: TextField(
          controller: controller,
          autofocus: true,
          obscureText: true,
          keyboardType: TextInputType.number,
          maxLength: JournalCryptoService.pinLength,
          textAlign: TextAlign.center,
          // U8: Done submits like the Continue button; tapping outside
          // dismisses the keyboard without submitting.
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => Navigator.of(dialogContext).pop(controller.text),
          onTapOutside: (_) => FocusScope.of(dialogContext).unfocus(),
          style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface, fontSize: 20, letterSpacing: 8),
          decoration: const InputDecoration(counterText: ''),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child:
                Text('Cancel', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
          TextButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text),
            child: Text('Continue',
                style: TextStyle(color: Theme.of(context).colorScheme.primary)),
          ),
        ],
      ),
    );
  }

  Future<void> _linkSponsor() async {
    final identity = await SponsorLinkService.registerSponsor(
      _sponsorAliasController.text,
      _sponsorCodeController.text,
    );
    if (!mounted) return;
    if (identity == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Invalid pairing code — check with your sponsor.')),
      );
      return;
    }
    setState(() => _registeredSponsor = identity);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        content: Text(
          'Linked to ${identity.alias} — sign-offs are now verifiable.',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
        ),
      ),
    );
  }

  Future<void> _loadMeetingSources() async {
    final sources = await _meetingFinder.getSources();
    final last = await _meetingFinder.lastRefreshed();
    if (!mounted) return;
    setState(() {
      _meetingSources = sources;
      _lastMeetingRefresh = last == null
          ? null
          : MaterialLocalizations.of(context).formatFullDate(last);
    });
  }

  Future<void> _refreshMeetingDirectory() async {
    final isAllowed = ref.read(privacyCapabilityProvider).isGranted(PrivacyCapability.directoryRefresh);
    if (!isAllowed) {
      final consented = await _promptCapability(PrivacyCapability.directoryRefresh);
      if (!consented || !mounted) return;
    }
    setState(() => _refreshingMeetings = true);
    var count = 0;
    var failed = false;
    try {
      // A directory refresh is a download, not a nearby search: it sends no
      // location. Location is only sent (rounded to 3 decimals) when the
      // user asks for nearby meetings via the meeting map.
      final meetings = await _meetingFinder.refresh();
      count = meetings.length;
    } catch (_) {
      failed = true;
    }
    if (!mounted) return;
    setState(() => _refreshingMeetings = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        content: Text(
          failed
              ? 'Refresh failed — the cached directory still works offline.'
              : 'Directory refreshed · $count meetings cached for offline use',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
        ),
      ),
    );
    _loadMeetingSources();
  }

  Future<void> _loadTransitFeedStatus() async {
    final feed = await _navigatorRepo.loadStaticNetwork(fromCacheOnly: true);
    final offline = await _navigatorRepo.getOfflineStatus();
    if (!mounted) return;
    setState(() {
      _transitFeedStatus = feed;
      _transitOfflineStatus = offline;
    });
  }

  Future<void> _refreshTransitSchedule() async {
    final isAllowed = ref.read(privacyCapabilityProvider).isGranted(
      PrivacyCapability.transitFeedRefresh,
    );
    if (!isAllowed) {
      final consented = await _promptCapability(
        PrivacyCapability.transitFeedRefresh,
      );
      if (!consented || !mounted) return;
    }
    setState(() => _refreshingTransitFeed = true);
    String message;
    try {
      final status = await _navigatorRepo.refreshStaticFeed(userConsented: true);
      final stopsLabel =
          status.stopCount > 0 ? ' · ${status.stopCount} stops' : '';
      message = status.state == 'expired'
          ? 'Transit schedule refreshed, but its validity window is expired$stopsLabel.'
          : 'Metro Transit schedule updated (${status.source ?? status.state}$stopsLabel)';
    } on AtlasException catch (e) {
      message = e.message;
    } catch (_) {
      message = 'Transit schedule refresh failed — bundled schedule unchanged.';
    }
    if (!mounted) return;
    setState(() => _refreshingTransitFeed = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        content: Text(
          message,
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
        ),
      ),
    );
    await _loadTransitFeedStatus();
  }

  String _transitScheduleSummary() {
    final feed = _transitFeedStatus;
    final offline = _transitOfflineStatus;
    if (feed != null && feed.expiresAt != null) {
      final exp = MaterialLocalizations.of(context).formatFullDate(
        DateTime.fromMillisecondsSinceEpoch(feed.expiresAt!).toLocal(),
      );
      final stops = feed.stopCount > 0 ? ' · ${feed.stopCount} stops' : '';
      return 'Status: ${feed.state}$stops · Valid through $exp';
    }
    if (offline?.notes != null && offline!.notes!.isNotEmpty) {
      return offline.notes!;
    }
    return 'Uses bundled Metro Transit static schedule until refreshed.';
  }

  Future<bool> _promptCapability(PrivacyCapability cap) async {
    final disclosure = PrivacyCapabilityState.disclosures[cap];
    if (disclosure == null) return false;
    final res = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        title: Text(
          disclosure.title,
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                disclosure.description,
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              Text(
                'Data sent: ${disclosure.transmittedData}',
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Recipient: ${disclosure.recipient}',
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Offline fallback: ${disclosure.fallback}',
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await ref.read(privacyCapabilityProvider.notifier).setConsent(cap, ConsentState.denied);
              if (dialogCtx.mounted) Navigator.of(dialogCtx).pop(false);
            },
            child: Text(
              'Deny',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              final ok = await ref.read(privacyCapabilityProvider.notifier).setConsent(cap, ConsentState.granted);
              if (dialogCtx.mounted) Navigator.of(dialogCtx).pop(ok);
            },
            child: const Text('Allow'),
          ),
        ],
      ),
    );
    return res ?? false;
  }

  Future<void> _addSource() async {
    final controller = TextEditingController();
    final url = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        title: Text('Add Meeting Feed', style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.url,
          // U8: Done submits like the Add button; tapping outside dismisses
          // the keyboard without submitting.
          textInputAction: TextInputAction.done,
          onSubmitted: (_) =>
              Navigator.pop(dialogContext, controller.text.trim()),
          onTapOutside: (_) => FocusScope.of(dialogContext).unfocus(),
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          decoration: InputDecoration(
            hintText: 'https://yourarea.org/meetings.json',
            hintStyle: TextStyle(color: Theme.of(context).colorScheme.outline),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('Cancel', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
          ElevatedButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: Text('Add', style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
          ),
        ],
      ),
    );
    if (url == null || url.isEmpty) return;
    if (!MeetingFinderService.isSecureFeedUrl(url)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(
          'Feed URL must use HTTPS without embedded credentials or fragments.',
        )),
      );
      return;
    }
    final updated = [..._meetingSources, url];
    await _meetingFinder.setSources(updated);
    if (!mounted) return;
    setState(() => _meetingSources = updated);
  }

  Future<void> _removeSource(String url) async {
    // Confirm first: removing a feed stops its meetings refreshing, and
    // the URL would have to be re-typed by hand to get it back.
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        title: Text('Remove this feed?',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
        content: Text(
          'Meetings from ${_shortenUrl(url)} will stop refreshing.',
          style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text('Cancel',
                style: TextStyle(
                    color:
                        Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text('Remove',
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onError)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final updated = [..._meetingSources]..remove(url);
    await _meetingFinder.setSources(updated);
    if (!mounted) return;
    setState(() => _meetingSources = updated);
  }

  String _shortenUrl(String url) {
    final withoutScheme = url.replaceFirst(RegExp(r'^https?://'), '');
    return withoutScheme.length > 60
        ? '${withoutScheme.substring(0, 60)}…'
        : withoutScheme;
  }

  InputDecoration _fieldDecoration({required String label, required String hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
      hintStyle: TextStyle(color: Theme.of(context).colorScheme.outline),
      filled: true,
      fillColor: Theme.of(context).colorScheme.surfaceContainer,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Theme.of(context).colorScheme.primary),
      ),
    );
  }

  Widget _buildPhoneField({
    required TextEditingController controller,
    required String label,
    required String hint,
    // U8: focus order for the SOS form — sponsor phone → backup phone →
    // safety plan, so Next walks the form instead of stranding focus.
    TextInputAction textInputAction = TextInputAction.next,
  }) {
    return TextFormField(
      controller: controller,
      style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
      keyboardType: TextInputType.phone,
      textInputAction: textInputAction,
      onTapOutside: (_) => FocusScope.of(context).unfocus(),
      inputFormatters: [
        SosNotificationService.phoneInputFormatter,
      ],
      decoration: _fieldDecoration(label: label, hint: hint).copyWith(
        prefixIcon: Icon(Icons.phone, color: Theme.of(context).colorScheme.outline),
      ),
      // P-RT-6: the shared SOS phone rule — same floor and same error
      // string as the onboarding writer.
      validator: SosNotificationService.validatePhoneNumber,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: AppScreenLoader(
          message: 'Loading settings…',
          skeletonCount: 3,
        ),
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: Text('Settings', style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        elevation: 0,
      ),
      body: ThemedBackground(
        atmosphere: BackgroundAtmosphere.subtle,
        enableKenBurns: false,
        scrimOpacity: 0.88,
        safeArea: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AppSectionHeader(
                title: 'System Permissions',
              ),
              ListTile(
                title: Text('Battery Optimization', style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
                subtitle: Text('Disable for reliable background SOS', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                trailing: Icon(Icons.open_in_new, color: Theme.of(context).colorScheme.primary),
                onTap: () async {
                  await AppSettings.openAppSettings(type: AppSettingsType.batteryOptimization);
                },
              ),
              ListTile(
                title: Text('General App Settings', style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
                trailing: Icon(Icons.settings, color: Theme.of(context).colorScheme.primary),
                onTap: () async {
                  await AppSettings.openAppSettings();
                },
              ),
              const SizedBox(height: 24),
              const AppSectionHeader(
                title: 'Appearance',
              ),
              Text(
                'Theme mode — saved to theme_mode_v1',
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 12),
              ),
              const SizedBox(height: 10),
              // Phase 11: the theme engine has supported System/Light/Dark
              // since Phase 2, and `setMode` persists to theme_mode_v1, but
              // nothing in the UI ever called it — so the key was written once
              // at install and never again. This is the control that finally
              // exposes what the app already does.
              Builder(builder: (context) {
                final mode = ref.watch(themeProvider).mode;
                Widget seg(AppThemeMode m, String label, IconData icon) {
                  final selected = mode == m;
                  return ChoiceChip(
                    avatar: ExcludeSemantics(
                      child: Icon(icon,
                          size: 16,
                          color: selected
                              ? Theme.of(context).colorScheme.onPrimary
                              : Theme.of(context).colorScheme.onSurfaceVariant),
                    ),
                    label: Text(label,
                        style: TextStyle(
                            color: selected
                                ? Theme.of(context).colorScheme.onPrimary
                                : Theme.of(context).colorScheme.onSurfaceVariant,
                            fontSize: 13)),
                    selected: selected,
                    selectedColor: Theme.of(context).colorScheme.primary,
                    backgroundColor:
                        Theme.of(context).colorScheme.surfaceContainer,
                    onSelected: (sel) {
                      if (sel) {
                        ref.read(themeProvider.notifier).setMode(m);
                      }
                    },
                  );
                }

                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    seg(AppThemeMode.system, 'System', Icons.brightness_auto),
                    seg(AppThemeMode.light, 'Light', Icons.light_mode),
                    seg(AppThemeMode.dark, 'Dark', Icons.dark_mode),
                  ],
                );
              }),
              const SizedBox(height: 18),
              Text(
                'Color palette — saved to theme_preference_v1',
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 12),
              ),
              const SizedBox(height: 10),
              Builder(builder: (context) {
                final pref = ref.watch(themeProvider);
                final current = pref.palette;
                final activeBrightness =
                    pref.resolve(MediaQuery.platformBrightnessOf(context));

                Widget paletteCard(
                  AppTheme t,
                  String label,
                  String caption,
                ) {
                  final preview = AppColors.schemeFor(
                    AppColors.paletteFor(t),
                    activeBrightness,
                  );
                  final selected = current == t;
                  final scheme = Theme.of(context).colorScheme;
                  return Semantics(
                    button: true,
                    selected: selected,
                    label: '$label palette, $caption',
                    excludeSemantics: true,
                    onTap: () =>
                        ref.read(themeProvider.notifier).setPalette(t),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () =>
                          ref.read(themeProvider.notifier).setPalette(t),
                      child: AnimatedContainer(
                        duration: AppMotion.duration(context, AppMotion.fast),
                        width: 148,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: selected
                              ? scheme.primary.withValues(alpha: 0.14)
                              : scheme.surfaceContainer.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: selected
                                ? scheme.primary
                                : scheme.outlineVariant,
                            width: selected ? 1.8 : 1.0,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              height: 36,
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: preview.surface,
                                borderRadius: BorderRadius.circular(9),
                                border: Border.all(
                                  color: preview.outlineVariant,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: preview.surfaceContainer,
                                        borderRadius: BorderRadius.circular(5),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Container(
                                    width: 12,
                                    height: 12,
                                    decoration: BoxDecoration(
                                      color: preview.primary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      color: preview.tertiary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: scheme.onSurface,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                if (selected)
                                  Icon(
                                    Icons.check_circle,
                                    size: 16,
                                    color: scheme.primary,
                                  ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              caption,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }

                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    paletteCard(
                      AppTheme.midnightSlate,
                      'Midnight Slate',
                      'Night sky & cyan',
                    ),
                    paletteCard(
                      AppTheme.deepForest,
                      'Deep Forest',
                      'Evergreen & jade',
                    ),
                    paletteCard(
                      AppTheme.oledPitch,
                      'OLED Pitch',
                      'True dark battery',
                    ),
                  ],
                );
              }),
              const SizedBox(height: 14),
              ValueListenableBuilder<bool>(
                valueListenable: AppMotion.userReduceMotion,
                builder: (context, reduced, _) => SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Reduce motion',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  subtitle: Text(
                    'Keep backgrounds & loaders still and transitions instant',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                  value: reduced,
                  activeThumbColor: Theme.of(context).colorScheme.primary,
                  onChanged: (value) => AppMotion.setUserReduceMotion(value),
                ),
              ),
              // Companion guide: the floating pet bubble that walks through
              // the next tutorial step. Same ValueListenableBuilder shape as
              // Reduce motion above, so the toggle reflects live state.
              ValueListenableBuilder<bool>(
                valueListenable: CompanionGuideService.instance.enabled,
                builder: (context, guideEnabled, _) => SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Companion guide',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                  subtitle: Text(
                    'Your pet shows the next tutorial step as a floating bubble',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                  value: guideEnabled,
                  activeThumbColor: Theme.of(context).colorScheme.primary,
                  onChanged: (value) =>
                      CompanionGuideService.instance.setEnabled(value),
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Guide progress',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                subtitle: Text(
                  'Start the tutorials over from the welcome step',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
                trailing: TextButton(
                  onPressed: () async {
                    await CompanionGuideService.instance.resetAllProgress();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Guide progress reset — welcome step is next'),
                      ),
                    );
                  },
                  child: const Text('Reset'),
                ),
              ),
              const SizedBox(height: 24),
              ListTile(
                title: Text('Community moderator role',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
                subtitle: Text(
                  _isModerator
                      ? 'Granted by a server-issued claim on this account.'
                      : 'No moderator claim on this account. Role is never stored on device.',
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                // IconButton, not a TextButton (P17 golden): the 'Refresh
                // role' text button consumed the entire tile width at 2.0x
                // text scale under the Ahem test font and tripped
                // ListTile's trailing-width assertion. Same action, same
                // accessible label via the tooltip, fixed 48px trailing at
                // any scale.
                trailing: IconButton(
                  icon: const Icon(Icons.refresh),
                  tooltip: 'Refresh role',
                  onPressed: () async {
                    final granted = await CommunityFeedService.isModerator();
                    if (!mounted) return;
                    setState(() => _isModerator = granted);
                  },
                ),
              ),
              const SizedBox(height: 24),
              const AppSectionHeader(
                title: 'Gentle Reminder',
              ),
              Text(
                'One invitational nudge a day. No streaks, no guilt — '
                'just an open door at a time you choose.',
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12),
              ),
              SwitchListTile(
                title: Text('Daily invitation',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
                subtitle: Text(GentleReminderService.formatMinutes(_reminderMinutes),
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                value: _reminderEnabled,
                activeThumbColor: Theme.of(context).colorScheme.primary,
                onChanged: _toggleReminder,
              ),
              ListTile(
                enabled: _reminderEnabled,
                leading:
                    Icon(Icons.schedule, color: Theme.of(context).colorScheme.primary),
                title: Text('Invitation time',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
                trailing: Text(
                  GentleReminderService.formatMinutes(_reminderMinutes),
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
                onTap: _reminderEnabled ? _pickReminderTime : null,
              ),
              const SizedBox(height: 24),
              SwitchListTile(
                title: Text('Biometric app lock',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
                subtitle: Text(
                    'Require fingerprint/face when opening the app',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                value: _biometricEnabled,
                activeThumbColor: Theme.of(context).colorScheme.primary,
                onChanged: _toggleBiometric,
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.key, color: Theme.of(context).colorScheme.primary),
                title:
                    Text('Journal PIN',
                        style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
                subtitle: Text(
                    'Change the privacy wall on your private journal',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                onTap: _changeJournalPin,
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.fact_check_outlined,
                    color: Theme.of(context).colorScheme.primary),
                title: Text('Verify resource links now',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
                subtitle: Text(
                    'Check every literature & community link for link rot',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                onTap: _verifyResourceLinks,
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.dashboard_customize_outlined,
                    color: Theme.of(context).colorScheme.primary),
                title: Text('Reset dashboard layout',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
                subtitle: Text(
                    'Restore tile order and show hidden tiles',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                onTap: _resetDashboardLayout,
              ),
              const SizedBox(height: 24),
              const AppSectionHeader(
                title: 'My Sponsor',
              ),
              if (_registeredSponsor != null) ...[
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.verified_outlined,
                      color: Theme.of(context).colorScheme.tertiary),
                  title: Text(_registeredSponsor!.alias,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w600)),
                  subtitle: Text('Pairing ${_registeredSponsor!.pairingCode}',
                      style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                ),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Theme.of(context).colorScheme.primary,
                          side: BorderSide(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.5)),
                        ),
                        icon: const Icon(Icons.workspace_premium_outlined, size: 18),
                        label: const Text('Sponsor Mode'),
                        onPressed: () => Navigator.push(
                          context,
                          AppMotion.pageRoute(
                              context,
                              builder: (context) => const SponsorModeScreen()),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.dangerSoft,
                          side: BorderSide(color: AppColors.dangerSoft.withValues(alpha: 0.4)),
                        ),
                        icon: const Icon(Icons.link_off, size: 18),
                        label: const Text('Unlink'),
                        onPressed: () async {
                          await SponsorLinkService.unregisterSponsor();
                          if (!mounted) return;
                          setState(() => _registeredSponsor = null);
                        },
                      ),
                    ),
                  ],
                ),
              ] else ...[
                Text(
                  'Enter the pairing code from your sponsor\'s app '
                  '(Sponsor Mode). Enables verified 12-step sign-offs.',
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _sponsorAliasController,
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
                  decoration: _fieldDecoration(label: 'Sponsor alias', hint: 'e.g. Mike D.'),
                  // U8: alias → code is the focus order; tapping outside
                  // dismisses the keyboard.
                  textInputAction: TextInputAction.next,
                  onTapOutside: (_) => FocusScope.of(context).unfocus(),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _sponsorCodeController,
                  textCapitalization: TextCapitalization.characters,
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurface, letterSpacing: 1.5),
                  decoration: _fieldDecoration(label: 'Pairing code', hint: 'ABCD12EF-QX'),
                  // U8: last field in the pair — Done links like the button.
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _linkSponsor(),
                  onTapOutside: (_) => FocusScope.of(context).unfocus(),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.link, size: 18),
                        label: const Text('Link sponsor'),
                        onPressed: _linkSponsor,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Theme.of(context).colorScheme.tertiary,
                          side: BorderSide(color: Theme.of(context).colorScheme.tertiary.withValues(alpha: 0.5)),
                        ),
                        icon: const Icon(Icons.workspace_premium_outlined, size: 18),
                        label: const Text('I am a sponsor'),
                        onPressed: () => Navigator.push(
                          context,
                          AppMotion.pageRoute(
                              context,
                              builder: (context) => const SponsorModeScreen()),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 24),
              Text('Feedback', style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 18, fontWeight: FontWeight.bold)),
              SwitchListTile(
                title: Text('Sound effects',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
                subtitle: Text(
                    'Reward chimes for Sparks, milestones, and stars',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                value: _soundEnabled,
                activeThumbColor: Theme.of(context).colorScheme.primary,
                onChanged: (value) async {
                  await FeedbackService.setSound(value);
                  if (!mounted) return;
                  setState(() => _soundEnabled = value);
                },
              ),
              SwitchListTile(
                title: Text('Haptics',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
                subtitle: Text(
                    'Vibration feedback on rewards and key actions',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                value: _hapticsEnabled,
                activeThumbColor: Theme.of(context).colorScheme.primary,
                onChanged: (value) async {
                  await FeedbackService.setHaptics(value);
                  if (!mounted) return;
                  setState(() => _hapticsEnabled = value);
                  if (value) await FeedbackService.selection();
                },
              ),
              SwitchListTile(
                title: Text('Calm ambience',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
                subtitle: Text(
                    'Bundled quiet loop · starts only when you switch it on',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                value: _ambientPlaying,
                activeThumbColor: Theme.of(context).colorScheme.primary,
                onChanged: (value) async {
                  final ok = await AmbientAudioService.setEnabled(value);
                  if (mounted) setState(() => _ambientPlaying = ok);
                },
              ),
              const SizedBox(height: 24),
              if (_ggufSupported) ...[
                const AppSectionHeader(
                  title: 'Deeper Chat (Optional)',
                ),
                Text(
                  'Download a small AI model for richer coach replies. '
                  'Runs entirely on your device. Your scripted coach remains '
                  'the default and safety features never change.',
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text('Enable deeper chat',
                      style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
                  value: _ggufEnabled,
                  activeThumbColor: Theme.of(context).colorScheme.primary,
                  onChanged: _toggleGguf,
                ),
                if (_ggufEnabled)
                  for (final model in GgufModelService.catalog)
                    if (model.minTier.index <= GgufModelService().deviceTier.index)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          _ggufAvailable.contains(model.id)
                              ? Icons.check_circle
                              : Icons.download_outlined,
                          color: _ggufAvailable.contains(model.id)
                              ? Theme.of(context).colorScheme.tertiary
                              : Theme.of(context).colorScheme.primary,
                          size: 22,
                        ),
                        title: Text(model.name,
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurface, fontSize: 14)),
                        subtitle: Text(
                            '${model.description}\n${model.fileSizeMb} · ${model.quantization}',
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurfaceVariant,
                                fontSize: 11,
                                height: 1.3)),
                        trailing: _ggufDownloading && _ggufSelectedModel == model.id
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2))
                            : _ggufDownloaded.contains(model.id)
                                ? IconButton(
                                    tooltip: 'Delete model',
                                    icon: Icon(Icons.delete_outline,
                                        color: Theme.of(context).colorScheme.error, size: 20),
                                    onPressed: () async {
                                      // Confirm first: deleting a model
                                      // removes a 350 MB–2.7 GB download
                                      // that can only come back via a
                                      // full re-download on metered data.
                                      final confirmed = await showDialog<bool>(
                                        context: context,
                                        builder: (dialogContext) => AlertDialog(
                                          backgroundColor: Theme.of(context)
                                              .colorScheme
                                              .surfaceContainer,
                                          title: Text(
                                              'Delete ${model.name}?',
                                              style: TextStyle(
                                                  color: Theme.of(context)
                                                      .colorScheme
                                                      .onSurface)),
                                          content: Text(
                                            'This deletes the downloaded model file (${model.fileSizeMb}). You will need to download it again to use it.',
                                            style: TextStyle(
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .onSurfaceVariant),
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () => Navigator.pop(
                                                  dialogContext, false),
                                              child: Text('Cancel',
                                                  style: TextStyle(
                                                      color: Theme.of(context)
                                                          .colorScheme
                                                          .onSurfaceVariant)),
                                            ),
                                            ElevatedButton(
                                              style: ElevatedButton.styleFrom(
                                                  backgroundColor:
                                                      Theme.of(context)
                                                          .colorScheme
                                                          .error),
                                              onPressed: () => Navigator.pop(
                                                  dialogContext, true),
                                              child: Text('Delete',
                                                  style: TextStyle(
                                                      color: Theme.of(context)
                                                          .colorScheme
                                                          .onError)),
                                            ),
                                          ],
                                        ),
                                      );
                                      if (confirmed != true) return;
                                      await _deleteGgufModel(model);
                                    },
                                  )
                                // Available in the shared folder only:
                                // no download button (the kept download
                                // suppresses the stub — PocketPal dedup
                                // rule) and no delete button either: the
                                // shared copy lives in a folder other
                                // Sovereign apps share, so deleting it is
                                // a separate decision, not this card's.
                                : _ggufAvailable.contains(model.id)
                                    ? null
                                    : IconButton(
                                    tooltip: 'Download model',
                                    icon: Icon(Icons.download,
                                        color: Theme.of(context).colorScheme.primary, size: 20),
                                    onPressed: () => _downloadGgufModel(model),
                                  ),
                        onTap: () {
                          if (_ggufAvailable.contains(model.id)) {
                            GgufModelService().setSelectedModelId(model.id);
                            setState(() => _ggufSelectedModel = model.id);
                          }
                        },
                      ),
                // Shared model folder (spec §10): one `.Sovereign_GGUFs`
                // folder, picked once, shared by every Sovereign app.
                if (_ggufEnabled) ...[
                  const SizedBox(height: 16),
                  const AppSectionHeader(
                    title: 'Shared model folder',
                  ),
                  Text(
                    'Your Sovereign apps share one model folder, so you '
                    'download each model once. In the picker, choose '
                    'Documents — the shared folder is '
                    'Documents/.Sovereign_GGUFs.',
                    style: TextStyle(
                        color:
                            Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  if (!_sharedSetup) ...[
                    FilledButton.icon(
                      onPressed: _setupSharedFolder,
                      icon: const Icon(Icons.folder_open, size: 18),
                      label: const Text('Set up shared folder'),
                    ),
                  ] else ...[
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        _sharedGrantLost
                            ? Icons.folder_off_outlined
                            : Icons.folder_shared_outlined,
                        color: _sharedGrantLost
                            ? Theme.of(context).colorScheme.error
                            : Theme.of(context).colorScheme.primary,
                        size: 22,
                      ),
                      title: Text(
                        '${_sharedParentName ?? 'Documents'}/.Sovereign_GGUFs',
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontSize: 14),
                      ),
                      subtitle: Text(
                        _sharedGrantLost
                            ? 'Folder disconnected — reconnect to use shared models.'
                            : '${_sharedModels.length} model${_sharedModels.length == 1 ? '' : 's'} found',
                        style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                            fontSize: 11,
                            height: 1.3),
                      ),
                    ),
                    Row(
                      children: [
                        TextButton.icon(
                          onPressed: _setupSharedFolder,
                          icon: const Icon(Icons.folder_open, size: 18),
                          label: Text(
                              _sharedGrantLost ? 'Reconnect folder' : 'Change folder'),
                        ),
                        TextButton.icon(
                          onPressed:
                              _sharedScanning ? null : _rescanShared,
                          icon: const Icon(Icons.refresh, size: 18),
                          label: Text(
                              _sharedScanning ? 'Scanning…' : 'Rescan'),
                        ),
                      ],
                    ),
                    if (_sharedSuggestion != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        _sharedSuggestion!.hasModel
                            ? 'Suggested: ${_sharedSuggestion!.name} — '
                                '${_sharedSuggestion!.reason} '
                                'About ${_sharedSuggestion!.estimatedRamGb.toStringAsFixed(1)} GB RAM.'
                            : _sharedSuggestion!.reason,
                        style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                            fontSize: 12),
                      ),
                    ],
                    // D14 missing models: catalog models not in the shared
                    // folder (absent, or wrong size/hash) with fit info
                    // and a download button each. The suggester's
                    // recommendation is highlighted when it is missing.
                    // Downloads use the existing D6 flow — never without
                    // a tap — and the free-space gate blocks with the
                    // needed/available space named.
                    if (_sharedMissing.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      const AppSectionHeader(
                        title: 'Models not yet downloaded',
                      ),
                      for (final missing in _sharedMissing)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            Icons.download,
                            color: missing.isRecommended
                                ? Theme.of(context).colorScheme.primary
                                : Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                            size: 22,
                          ),
                          title: Text(
                            missing.isRecommended
                                ? 'Suggested: ${missing.model.name}'
                                : missing.model.name,
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurface,
                                fontSize: 14),
                          ),
                          subtitle: Text(
                            '${missing.model.fileSizeMb} · about '
                            '${missing.estimatedRamGb.toStringAsFixed(1)} GB RAM'
                            '${missing.fitsDevice ? '' : ' · does not fit this device'}'
                            '${missing.reason == SharedMissingReason.absent ? '' : missing.reason == SharedMissingReason.wrongSize ? ' · size mismatch — re-download' : ' · hash mismatch — re-download'}',
                            style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                                fontSize: 11,
                                height: 1.3),
                          ),
                          trailing: IconButton(
                            tooltip: 'Download model',
                            icon: Icon(Icons.download,
                                color: Theme.of(context).colorScheme.primary,
                                size: 20),
                            onPressed: _ggufDownloading
                                ? null
                                : () => _downloadGgufModel(missing.model),
                          ),
                        ),
                    ],
                    if (_sharedMigrating)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: LinearProgressIndicator(),
                      ),
                    for (final shared in _sharedModels)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          !shared.recognized
                              ? Icons.warning_amber_outlined
                              : shared.verified
                                  ? Icons.check_circle
                                  : Icons.help_outline,
                          color: !shared.recognized
                              ? Theme.of(context).colorScheme.error
                              : shared.verified
                                  ? Theme.of(context).colorScheme.tertiary
                                  : Theme.of(context).colorScheme.primary,
                          size: 22,
                        ),
                        title: Text(
                          shared.name ?? shared.file,
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontSize: 14),
                        ),
                        subtitle: Text(
                          !shared.recognized
                              ? 'Unrecognized file — never loaded or suggested.'
                              : '${shared.sizeLabel} · ${shared.quant ?? 'unknown quant'} · '
                                  '${shared.verified ? 'verified' : 'hash unknown'}'
                                  '${shared.paramsB != null ? ' · ${shared.paramsB!.toStringAsFixed(1)}B params' : ''}',
                          style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                              fontSize: 11,
                              height: 1.3),
                        ),
                        trailing: shared.recognized
                            ? IconButton(
                                icon: Icon(
                                  Icons.chat_bubble_outline,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .primary,
                                  size: 20,
                                ),
                                tooltip: 'Load for chat',
                                onPressed: () => _loadSharedModel(shared),
                              )
                            : null,
                        onTap: () {
                          final catalogId = GgufModelService.catalog
                              .where((c) => c.sha256Hex == shared.sha256)
                              .map((c) => c.id)
                              .firstOrNull;
                          if (catalogId != null) {
                            GgufModelService().setSelectedModelId(catalogId);
                            setState(() => _ggufSelectedModel = catalogId);
                          }
                        },
                      ),
                  ],
                ],
                if (_ggufDownloading)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        LinearProgressIndicator(
                          value: _ggufProgress,
                          backgroundColor: Theme.of(context).colorScheme.outlineVariant,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(height: 4),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: _ggufDownloadCancelled ? null : _cancelGgufDownload,
                            icon: const Icon(Icons.close, size: 18),
                            label: Text(_ggufDownloadCancelled ? 'Cancelling…' : 'Cancel download'),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 24),
              ],
              const SizedBox(height: 24),
              const AppSectionHeader(
                title: 'Export Data',
              ),
              Text(
                'Share your recovery data with a therapist, counselor, or healthcare provider.',
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.primary,
                        side: BorderSide(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.5)),
                      ),
                      icon: const Icon(Icons.table_view, size: 18),
                      label: const Text('Export CSV'),
                      onPressed: () async {
                        try {
                          await DataExportService(widget.database).shareCsv();
                        } catch (e) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(e is StateError
                                  ? 'Unlock your journal before exporting CSV.'
                                  : 'Export unavailable. Check secure storage and retry.')));
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.primary,
                        side: BorderSide(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.5)),
                      ),
                      icon: const Icon(Icons.description_outlined, size: 18),
                      label: const Text('Summary'),
                      onPressed: () async {
                        try {
                          await DataExportService(widget.database).shareSummary();
                        } catch (e) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Summary export unavailable. Please retry.')));
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              const AppSectionHeader(
                title: 'SOS Contacts',
              ),
              _buildPhoneField(
                controller: _sponsorController,
                label: 'Sponsor Phone',
                hint: 'e.g. 555-0123',
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: () {
                  if (_sponsorController.text.isNotEmpty) {
                    SosNotificationService.launchTel(_sponsorController.text);
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
                  foregroundColor: Theme.of(context).colorScheme.primary,
                ),
                icon: const Icon(Icons.phone_in_talk),
                label: const Text('Test Call Sponsor'),
              ),
              const SizedBox(height: 24),
              const AppSectionHeader(
                title: 'Meeting Directory',
              ),
              Text(
                'Open feeds following the Meeting Guide spec (AA intergroups, BMLT for NA). '
                'Downloaded meetings are cached and work fully offline.',
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12),
              ),
              const SizedBox(height: 8),
              if (_lastMeetingRefresh != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('Last refreshed: $_lastMeetingRefresh',
                      style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 11)),
                ),
              ..._meetingSources.map(
                (url) => ListTile(
                  dense: true,
                  leading: Icon(Icons.rss_feed, color: Theme.of(context).colorScheme.primary, size: 20),
                  title: Text(_shortenUrl(url),
                      style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 12)),
                  trailing: IconButton(
                    tooltip: 'Remove feed',
                    icon: Icon(Icons.delete_outline,
                        color: Theme.of(context).colorScheme.error, size: 20),
                    onPressed: () => _removeSource(url),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.primary,
                        side: BorderSide(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.5)),
                      ),
                      icon: const Icon(Icons.add_link, size: 18),
                      label: const Text('Add Feed'),
                      onPressed: _addSource,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      icon: _refreshingMeetings
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Theme.of(context).colorScheme.onPrimary))
                          : const Icon(Icons.refresh, size: 18),
                      label: const Text('Refresh'),
                      onPressed:
                          _refreshingMeetings ? null : _refreshMeetingDirectory,
                    ),
                  ),
                ],
              ),
              if (_meetingFinder.lastRefreshErrors.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'Last sync warning: ${_meetingFinder.lastRefreshErrors.values.first}',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontSize: 11,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => ExternalLaunchHelper.openUrl(
                  context,
                  'https://github.com/code4recovery/spec',
                ),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                  child: Row(
                    children: [
                      ExcludeSemantics(
                        child: Icon(Icons.menu_book_outlined,
                            size: 16,
                            color: Theme.of(context).colorScheme.onSurfaceVariant),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Feed format spec (Code for Recovery) — works with AA intergroups and BMLT',
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                              fontSize: 12),
                        ),
                      ),
                      ExcludeSemantics(
                        child: Icon(Icons.open_in_new,
                            size: 14,
                            color: Theme.of(context).colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              const AppSectionHeader(
                title: 'Transit Schedule Feed',
              ),
              Text(
                _transitScheduleSummary(),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 8),
              ElevatedButton.icon(
                icon: _refreshingTransitFeed
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Theme.of(context).colorScheme.onPrimary,
                        ),
                      )
                    : const Icon(Icons.sync_outlined, size: 18),
                label: const Text('Refresh Transit Schedule'),
                onPressed: _refreshingTransitFeed ? null : _refreshTransitSchedule,
              ),
              const SizedBox(height: 24),

              // 7th Tradition & Support
              const AppSectionHeader(
                title: '7th Tradition & Support',
              ),
              Text(
                'Every fellowship is self-supporting. Links open in your browser — '
                'Recovery for All does not process payments or collect financial data.',
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12),
              ),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.pink.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.volunteer_activism_outlined,
                      color: AppColors.pink, size: 22),
                ),
                title: Text('7th Tradition & Support',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 15, fontWeight: FontWeight.w600)),
                subtitle: Text(
                  'Fellowship donations, literature stores, and app upkeep',
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                trailing: Icon(Icons.chevron_right, color: Theme.of(context).colorScheme.outline),
                onTap: () => Navigator.push(
                  context,
                  AppMotion.pageRoute(
                      context,
                      builder: (context) => const SeventhTraditionScreen()),
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.support_agent_outlined,
                      color: Theme.of(context).colorScheme.onPrimaryContainer, size: 22),
                ),
                title: Text('Support tickets',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 15, fontWeight: FontWeight.w600)),
                subtitle: Text(
                  'Ask for help — stored only on this device, never sent anywhere',
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                trailing: Icon(Icons.chevron_right, color: Theme.of(context).colorScheme.outline),
                onTap: () => Navigator.push(
                  context,
                  AppMotion.pageRoute(
                      context,
                      builder: (context) =>
                          SupportTicketsScreen(database: widget.database)),
                ),
              ),
              const SizedBox(height: 24),
              const AppSectionHeader(
                title: 'Network & Privacy',
              ),
              Text(
                'Choose which external services may connect. Unknown or denied consent never authorizes network traffic. Offline recovery tools, SOS, and local data always work without an internet connection.',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 12),
              ...PrivacyCapability.values.map((cap) {
                final state = ref.watch(privacyCapabilityProvider);
                final isGranted = state.isGranted(cap);
                final disclosure = PrivacyCapabilityState.disclosures[cap]!;
                return SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    disclosure.title,
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
                  ),
                  subtitle: Text(
                    '${disclosure.description}\nTransmits: ${disclosure.transmittedData} to ${disclosure.recipient}',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontSize: 11,
                    ),
                  ),
                  value: isGranted,
                  activeThumbColor: Theme.of(context).colorScheme.primary,
                  onChanged: (enabled) async {
                    if (enabled) {
                      await _promptCapability(cap);
                    } else {
                      await ref
                          .read(privacyCapabilityProvider.notifier)
                          .setConsent(cap, ConsentState.denied);
                    }
                  },
                );
              }),
              const SizedBox(height: 24),
              const AppSectionHeader(
                title: 'SOS Quick Contacts & Safety Plan',
              ),
              Text(
                'Saved locally for 1-tap crisis calling & optional persistent notification.',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 10),
              _buildPhoneField(
                controller: _sponsorController,
                label: 'Sponsor / Peer Phone',
                hint: 'e.g. 612-555-0199',
              ),
              const SizedBox(height: 10),
              _buildPhoneField(
                controller: _customHelpController,
                label: 'Backup Helpline / Clinic Phone',
                hint: 'e.g. Case manager or local crisis line',
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _safetyPlanController,
                maxLines: 2,
                style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
                // U8: last field in the SOS form — Enter adds a line (the
                // field is two lines tall); tapping outside dismisses the
                // keyboard.
                textInputAction: TextInputAction.newline,
                onTapOutside: (_) => FocusScope.of(context).unfocus(),
                decoration: _fieldDecoration(
                  label: 'Quick SOS Reminder',
                  hint: 'First thing to read when cravings or panic peak',
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.save_outlined, size: 18),
                  label: const Text('Save SOS Contacts'),
                  onPressed: () async {
                    if (!(_formKey.currentState?.validate() ?? true)) {
                      return;
                    }
                    final messenger = ScaffoldMessenger.of(context);
                    final scheme = Theme.of(context).colorScheme;
                    final sp = _sponsorController.text.trim();
                    final cu = _customHelpController.text.trim();
                    final pl = _safetyPlanController.text.trim();
                    // P20: contacts go to secure storage, never plaintext
                    // prefs. The Drift profile is written too, so it stays
                    // the canonical copy (see _loadProfile).
                    await SosNotificationService.saveSettings(
                      sponsor: sp,
                      custom: cu,
                      safetyPlan: pl,
                    );
                    await widget.database.setProfileSosPhones(
                      'active_user_profile',
                      sponsorPhone: sp,
                      customHelpPhone: cu,
                    );
                    await SosNotificationService.ensureNotificationPermission();
                    await SosNotificationService.startPersistentSos();
                    if (!mounted) return;
                    messenger.showSnackBar(
                      SnackBar(
                        backgroundColor: scheme.surfaceContainer,
                        content: Text(
                          'SOS contacts saved for offline access.',
                          style: TextStyle(color: scheme.onSurface),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),
              // U11: replay entry for onboarding — the flow had no way back
              // in once the splash had routed past it.
              const AppSectionHeader(
                title: 'Setup',
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.replay_outlined, color: Theme.of(context).colorScheme.primary),
                title: Text('Replay onboarding',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 15, fontWeight: FontWeight.w600)),
                subtitle: Text('Walk through setup again — your answers update your profile',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                trailing: Icon(Icons.chevron_right, color: Theme.of(context).colorScheme.outline),
                onTap: () => Navigator.push(
                  context,
                  AppMotion.pageRoute(
                    context,
                    builder: (_) => OnboardingScreen(
                      database: widget.database,
                      // A replay is a round trip, not a first run: finishing
                      // pops back to Settings instead of routing to the
                      // dashboard (the splash owns the first-run route).
                      onOnboardingComplete: () {
                        if (mounted) Navigator.of(context).pop();
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const AppSectionHeader(
                title: 'Legal',
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.privacy_tip_outlined, color: Theme.of(context).colorScheme.primary),
                title: Text('Privacy Policy',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 15, fontWeight: FontWeight.w600)),
                subtitle: Text('Offline-first, no analytics, no tracking',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                trailing: Icon(Icons.chevron_right, color: Theme.of(context).colorScheme.outline),
                onTap: () => ExternalLaunchHelper.openUrl(context, 'https://github.com/GhostMan612/Recovery-for-All/blob/main/PRIVACY_POLICY.md'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.description_outlined, color: Theme.of(context).colorScheme.primary),
                title: Text('Terms of Service',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 15, fontWeight: FontWeight.w600)),
                subtitle: Text('EULA — not medical advice',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                trailing: Icon(Icons.chevron_right, color: Theme.of(context).colorScheme.outline),
                onTap: () => ExternalLaunchHelper.openUrl(context, 'https://github.com/GhostMan612/Recovery-for-All/blob/main/TERMS.md'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.article_outlined, color: Theme.of(context).colorScheme.primary),
                title: Text('Open Source Licenses',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 15, fontWeight: FontWeight.w600)),
                subtitle: Text('Flutter, Drift, SQLCipher, llama.cpp, etc.',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                trailing: Icon(Icons.chevron_right, color: Theme.of(context).colorScheme.outline),
                onTap: () => showLicensePage(context: context, applicationName: 'Recovery for All', applicationVersion: '1.0.0+1', applicationLegalese: '© 2024–2026 Recovery for All — Proprietary. Third-party licenses as listed.'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.security_outlined, color: Theme.of(context).colorScheme.primary),
                title: Text('Security Policy',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 15, fontWeight: FontWeight.w600)),
                subtitle: Text('Report vulnerabilities privately',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                trailing: Icon(Icons.chevron_right, color: Theme.of(context).colorScheme.outline),
                onTap: () => ExternalLaunchHelper.openUrl(context, 'https://github.com/GhostMan612/Recovery-for-All/blob/main/SECURITY.md'),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}
