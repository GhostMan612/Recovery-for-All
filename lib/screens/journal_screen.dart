// lib/screens/journal_screen.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// REA steal #8 — debounced autosave journal UX, adapted from Quitter
// (brandonp2412/Quitter, MIT License, Copyright (c) 2025 Quitter,
// lib/journal_page.dart, checked at commit
// d0311b1be8032b9eb7f669f6867c410d1cb5ca92).
// Only the UX transfers: the 250 ms debounce on entry change,
// date-keyed entries, and the dates-with-entries calendar. Quitter
// stores entries as plaintext in SharedPreferences; that storage is
// NOT copied — Recovery entries stay AES-GCM encrypted in Drift via
// JournalCryptoService (see _autosaveDraft).
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:local_auth/local_auth.dart';
import '../core/dashboard_providers.dart';
import '../database/recovery_database.dart';
import '../core/theme/app_colors.dart';
import '../services/journal_crypto_service.dart';
import '../services/recovery_pet_service.dart';
import '../services/journal_presentation_formatter.dart';
import '../services/narrative_export_service.dart';
import '../widgets/app_primitives.dart';
import '../widgets/chronicle_share_card.dart';
import '../features/journal/application/journal_label_service.dart';
import '../features/journal/ui/journal_label_widgets.dart';
import '../features/progression/application/recovery_action_coordinator.dart';
import '../features/progression/domain/recovery_action.dart';
import '../features/sync/application/outbox_producer.dart';

class JournalScreen extends ConsumerStatefulWidget {
  final RecoveryDatabase database;

  const JournalScreen({
    super.key,
    required this.database,
  });

  @override
  ConsumerState<JournalScreen> createState() => _JournalScreenState();
}

enum _JournalGate { loading, setupPin, confirmPin, unlock, open, error }

const int kPinDigits = JournalCryptoService.pinLength;

class _JournalScreenState extends ConsumerState<JournalScreen> with WidgetsBindingObserver {
  final TextEditingController _contentController = TextEditingController();
  // U8: the write pane owns its focus node so tap-outside dismissal
  // unfocuses only this field. FocusScope.of(context).unfocus() here
  // would unfocus the whole scope — including a modal edit sheet open
  // above the journal — and that scope-wide focus change delays the
  // entry list's decrypt pass after an edit save (journal_labels test).
  final FocusNode _contentFocusNode = FocusNode();
  int _selectedMood = 3;
  _JournalGate _gate = _JournalGate.loading;
  final TextEditingController _pinController = TextEditingController();

  Uint8List? _masterKey;
  String _firstEntryPin = '';
  bool _pinError = false;
  bool _resettingBiometric = false;
  bool _isSaving = false;

  /// REA steal #8 (Quitter `journal_page.dart`): the write pane autosaves
  /// on a 250 ms debounce instead of waiting for the Send button. The
  /// first pause inserts one encrypted draft row ([_autosavedEntry]);
  /// later pauses update that same row in place, so typing never spams
  /// the list and never double-awards Sparks — the manual Send only
  /// finalizes the draft ([_finalizeAutosavedEntry]).
  Timer? _saveDebounce;

  /// The draft row the debounced autosave owns, or null before the first
  /// pause / after the draft is finalized. Kept (not just the id) so an
  /// update can `copyWith` the row and never wipe `labelsEncrypted`.
  JournalEntry? _autosavedEntry;

  /// Plaintext the draft row currently holds. Guards the debounce so a
  /// pause with unchanged text never re-encrypts.
  String _autosavedText = '';

  /// True while an autosave encrypt/write is in flight; drives the
  /// "Saving…" status line in the write pane.
  bool _isAutosaving = false;

  /// When the draft was last autosaved; drives the "Autosaved h:mm a"
  /// status line. Null when no draft is live.
  DateTime? _lastAutosaveAt;

  /// Month the dates-with-entries calendar currently shows.
  DateTime _displayedMonth = DateTime.now();

  /// Whether the calendar month grid is expanded. Default collapsed:
  /// the full grid is ~230 px tall, which would push the entry list
  /// below the fold in a small viewport (and under the write pane in
  /// the 800x600 widget tests). Collapsed, only the compact header row
  /// shows — month, entry-days count, and the expand toggle.
  bool _calendarExpanded = false;

  /// Calendar day filter (date-only) or null for all dates. Tapping a
  /// calendar day toggles it; the list shows only that day's entries.
  DateTime? _selectedDateFilter;

  /// Labels picked in the write pane for the next entry. Cleared on save.
  final Set<JournalLabel> _selectedLabels = <JournalLabel>{};

  /// Active list filter (`null` = All). Filtering is in-memory against
  /// [_labelsByEntry], so switching labels never re-decrypts.
  JournalLabel? _labelFilter;

  /// Decrypted labels per entry id, loaded in one pass per list emission
  /// (see [_scheduleLabelsRefresh]). Empty until the first load lands.
  Map<String, Set<JournalLabel>> _labelsByEntry =
      <String, Set<JournalLabel>>{};

  /// Cached decrypt future per entry id (P13, X-M13). The list builder used
  /// to call [_decryptContent] inline, so every rebuild re-ran AES-GCM
  /// decryption per visible row on the main isolate and flashed a spinner
  /// per row. Mirror of the `_lapsesByCounter` pattern in
  /// `sobriety_counter_screen.dart`: one future per id, created once via
  /// [putIfAbsent] and handed to [_EntryText]. The key carries the
  /// ciphertext as well as the id, so an edit — same id, new ciphertext —
  /// can never read back the stale future: the new ciphertext is simply a
  /// new key that decrypts exactly once. Cleared on re-lock and on PIN
  /// reset (see [_relock], [_forgotPin]), so a cached future never
  /// outlives the session. Bounded by the recent-journals cap (100 rows);
  /// a superseded key is orphaned, never re-read.
  final Map<String, Future<String>> _decryptedByEntryId = {};

  /// Signature of the last emission labels were loaded for
  /// (`id=labelsEncrypted` per entry). Guards the post-frame reload so a
  /// rebuild alone never re-decrypts.
  String _labelsSignature = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _contentController.addListener(_onEntryChanged);
    JournalCryptoService.sessionUnlockedNotifier.addListener(_onSessionUnlockChanged);
    _bootstrap();
  }

  @override
  void dispose() {
    // REA steal #8: mirror Quitter's dispose — cancel the pending
    // debounce, flush any un-saved keystrokes, then drop the listener.
    _saveDebounce?.cancel();
    if (_contentController.text.trim().isNotEmpty && _masterKey != null) {
      unawaited(_autosaveDraft());
    }
    _contentController.removeListener(_onEntryChanged);
    WidgetsBinding.instance.removeObserver(this);
    JournalCryptoService.sessionUnlockedNotifier.removeListener(_onSessionUnlockChanged);
    _contentController.dispose();
    _contentFocusNode.dispose();
    _pinController.dispose();
    super.dispose();
  }

  void _onSessionUnlockChanged() {
    if (!JournalCryptoService.isSessionUnlocked && _gate == _JournalGate.open && mounted) {
      _relock();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.inactive) {
      JournalCryptoService.lockSession();
      if (mounted) {
        _relock();
      }
    }
  }

  Future<void> _bootstrap() async {
    final entries = await widget.database.getRecentJournals();
    final hasHistory = entries.isNotEmpty;
    final status = await JournalCryptoService.checkPinStatus(
      hasExistingEntries: hasHistory,
    );
    if (!mounted) return;
    if (status == JournalPinStatus.configured && JournalCryptoService.isSessionUnlocked) {
      await _openSession();
      return;
    }
    setState(() {
      _gate = switch (status) {
        JournalPinStatus.unconfigured => _JournalGate.setupPin,
        JournalPinStatus.unconfiguredWithHistory => _JournalGate.setupPin,
        JournalPinStatus.configured => _JournalGate.unlock,
        JournalPinStatus.corruptedOrInaccessible => _JournalGate.error,
      };
      _pinError = false;
      _pinController.clear();
    });
  }

  Future<void> _submitPin(String pin) async {
    if (pin.length != JournalCryptoService.pinLength) {
      setState(() => _pinError = true);
      _pinController.clear();
      return;
    }
    switch (_gate) {
      case _JournalGate.setupPin:
        final entries = await widget.database.getRecentJournals();
        final status = await JournalCryptoService.checkPinStatus(
          hasExistingEntries: entries.isNotEmpty,
        );
        if (!mounted) return;
        if (status == JournalPinStatus.corruptedOrInaccessible ||
            status == JournalPinStatus.configured) {
          await _bootstrap();
          return;
        }
        setState(() {
          _firstEntryPin = pin;
          _gate = _JournalGate.confirmPin;
          _pinError = false;
          _pinController.clear();
        });
        return;
      case _JournalGate.confirmPin:
        if (pin != _firstEntryPin) {
          setState(() {
            _firstEntryPin = '';
            _gate = _JournalGate.setupPin;
            _pinError = true;
            _pinController.clear();
          });
          return;
        }
        await JournalCryptoService.setPin(pin);
        JournalCryptoService.unlockSession();
        await _openSession();
        // First unlock after upgrade: wrap the master key under the
        // PIN-derived key (T5). Best-effort — a failed migration defers
        // to the next unlock and the journal still opens on the raw copy.
        await _migrateMasterKeyToPinWrap(pin);
        return;
      case _JournalGate.unlock:
        final ok = await JournalCryptoService.verifyPin(pin);
        if (!mounted) return;
        if (!ok) {
          setState(() {
            _pinError = true;
            _pinController.clear();
          });
          return;
        }
        JournalCryptoService.unlockSession();
        await _openSession();
        // First unlock after upgrade: wrap the master key under the
        // PIN-derived key (T5). Best-effort — a failed migration defers
        // to the next unlock and the journal still opens on the raw copy.
        await _migrateMasterKeyToPinWrap(pin);
        return;
      case _JournalGate.error:
        await _bootstrap();
        return;
      default:
        break;
    }
  }

  Future<void> _forgotPin() async {
    if (_resettingBiometric) return;
    setState(() => _resettingBiometric = true);
    try {
      final auth = LocalAuthentication();
      final ok = await auth.authenticate(
        localizedReason: 'Confirm it is you to reset your journal PIN',
        biometricOnly: false,
      );
      if (!ok) return;
      await JournalCryptoService.clearPin();
      JournalCryptoService.lockSession();
      if (!mounted) return;
      setState(() {
        _gate = _JournalGate.setupPin;
        _firstEntryPin = '';
        _pinError = false;
        _pinController.clear();
        // PIN reset is a re-lock: drop cached plaintext with the session.
        _decryptedByEntryId.clear();
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Biometric reset unavailable on this device')),
      );
    } finally {
      if (mounted) setState(() => _resettingBiometric = false);
    }
  }

  /// Best-effort PIN-wrap migration (T5): wraps the legacy raw master key
  /// under the PIN-derived key on the first unlock after upgrade.
  /// Idempotent; a failure (or an already-wrapped key) never blocks the
  /// journal from opening — the next unlock retries.
  Future<void> _migrateMasterKeyToPinWrap(String pin) async {
    try {
      await JournalCryptoService.migrateMasterKeyToPinWrap(pin: pin);
    } catch (_) {
      debugPrint(
          'Journal PIN-wrap migration deferred; will retry on next unlock.');
    }
  }

  Future<void> _openSession() async {
    try {
      final entries = await widget.database.getRecentJournals();
      // requireUnlocked turns the PIN gate into a real decryption gate at
      // the service layer: a wrapped master key without a cached session
      // wrapping key throws here instead of silently falling back to the
      // raw copy (T5).
      final key = await JournalCryptoService.loadMasterKey(
        hasExistingEntries: entries.isNotEmpty,
        requireUnlocked: true,
      );
      if (!mounted) return;
      if (!JournalCryptoService.isSessionUnlocked) {
        _relock();
        return;
      }
      // T3: migrate any legacy plaintext / ENC_ rows to ENC2_ now that the
      // key is verified. Idempotent; best-effort so a migration error
      // never blocks opening the journal (the next unlock retries, and
      // unmigrated rows fail closed in the list until then).
      try {
        await JournalCryptoService.upgradeHistoricalEntries(
          widget.database,
          key,
        );
      } catch (_) {
        debugPrint(
            'Journal legacy-row migration deferred; will retry on next unlock.');
      }
      setState(() {
        _masterKey = key;
        _gate = _JournalGate.open;
        _pinError = false;
        _pinController.clear();
      });
    } on MasterKeyInaccessibleException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Secure storage key error: ${e.message}')),
      );
    }
  }

  void _relock() {
    JournalCryptoService.lockSession();
    // REA steal #8: a re-lock drops the autosave draft with the session —
    // the pending debounce is cancelled, and the draft link is cleared so
    // a later unlock never updates a row from the locked session.
    _saveDebounce?.cancel();
    setState(() {
      _masterKey = null;
      _gate = _JournalGate.unlock;
      _contentController.clear();
      _pinController.clear();
      _selectedLabels.clear();
      _labelFilter = null;
      _labelsByEntry = <String, Set<JournalLabel>>{};
      _labelsSignature = '';
      _autosavedEntry = null;
      _autosavedText = '';
      _lastAutosaveAt = null;
      _selectedDateFilter = null;
      // Decrypted plaintext must not linger in memory past the lock.
      _decryptedByEntryId.clear();
    });
  }

  Future<void> _saveEntry() async {
    if (_isSaving) return;
    final text = _contentController.text.trim();
    if (text.isEmpty || _masterKey == null) return;

    // REA steal #8: a pending debounce belongs to the text just typed,
    // not to a second entry — cancel it, then finalize the autosaved
    // draft instead of inserting a duplicate row.
    _saveDebounce?.cancel();
    if (_autosavedEntry != null) {
      await _finalizeAutosavedEntry(text);
      return;
    }

    setState(() => _isSaving = true);
    try {
      final encryptedReflection =
          await JournalCryptoService.encrypt(text, _masterKey!);

      // Entry id: stable and content-independent (T5). The old id derived
      // from `text.hashCode`, so two different reflections could collide
      // and the same text re-saved within a minute overwrote the first
      // entry. Milliseconds + a secure random suffix cannot collide in
      // practice and never depends on the content.
      final entryId = 'journal_${DateTime.now().millisecondsSinceEpoch}_'
          '${Random.secure().nextInt(1 << 32).toRadixString(16).padLeft(8, '0')}';

      final entry = JournalEntry(
        id: entryId,
        timestamp: DateTime.now().millisecondsSinceEpoch,
        moodRating: _selectedMood,
        contentEncrypted: encryptedReflection,
        isSyncedToCloud: false,
      );

      await widget.database
          .into(widget.database.journalEntries)
          .insertOnConflictUpdate(entry);

      // Labels ride the existing crypto path: same master key as the entry
      // content, AES-GCM ciphertext in labelsEncrypted, never plaintext.
      // Written only when the picker has a selection; an unlabelled entry
      // keeps a null column.
      final key = _masterKey;
      if (key != null && _selectedLabels.isNotEmpty) {
        await JournalLabelService.setLabels(
          widget.database,
          entryId,
          _selectedLabels,
          overrideKey: key,
        );
      }

      // M6: enqueue the journal delta in the encrypted outbox (best
      // effort — an outbox failure must never fail the save). The
      // session key rides along so the append does not re-read (or
      // mint) a key behind the screen's back.
      await OutboxProducer.enqueueJournalEntry(
        db: widget.database,
        entry: entry,
        masterKey: key,
      );

      await _finishSave(text);
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  /// REA steal #8 (Quitter `journal_page.dart` `_onEntryChanged`): every
  /// keystroke re-arms a 250 ms debounce; when it fires, [_autosaveDraft]
  /// persists the draft. Empty text cancels the pending save (Quitter
  /// deletes the day's entry; Recovery has no journal-delete API, so an
  /// emptied field leaves the last autosaved draft in place and retyping
  /// updates that same row). No per-keystroke `setState` — the status
  /// line updates when the save lands, not while typing.
  void _onEntryChanged() {
    if (_contentController.text.trim().isEmpty) {
      _saveDebounce?.cancel();
      return;
    }
    if (_masterKey == null) return;
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 250), _autosaveDraft);
  }

  /// REA steal #8 (Quitter `journal_page.dart` `_saveEntry`): the debounced
  /// write. Storage is deliberately NOT Quitter's — no SharedPreferences,
  /// no plaintext: the draft is AES-GCM encrypted with the session master
  /// key and written to the same Drift `journalEntries` table the manual
  /// save uses. The first pause inserts the draft; later pauses update
  /// that row in place (same id, new ciphertext/mood), so the list shows
  /// the in-progress reflection without duplicate rows. No rewards here:
  /// Sparks/XP are awarded exactly once, by [_finishSave], when the user
  /// sends the entry.
  Future<void> _autosaveDraft() async {
    final key = _masterKey;
    final text = _contentController.text.trim();
    if (key == null || text.isEmpty) return;
    if (text == _autosavedText && _autosavedEntry != null) return;
    if (_isSaving || _isAutosaving) {
      // A save is in flight (e.g. the manual Send): re-arm so the latest
      // text still lands once it finishes instead of being dropped.
      _saveDebounce?.cancel();
      _saveDebounce = Timer(const Duration(milliseconds: 250), _autosaveDraft);
      return;
    }
    setState(() => _isAutosaving = true);
    try {
      final encrypted = await JournalCryptoService.encrypt(text, key);
      // The user may have kept typing while encrypting: persist only what
      // is currently typed. No `mounted` early-return here — this write
      // is also the dispose flush, which runs after the last frame.
      final currentText = _contentController.text.trim();
      if (currentText.isEmpty) return;
      if (currentText != text) {
        _saveDebounce?.cancel();
        _saveDebounce =
            Timer(const Duration(milliseconds: 250), _autosaveDraft);
        return;
      }
      final draft = _autosavedEntry;
      if (draft == null) {
        final now = DateTime.now();
        final entryId = 'journal_${now.millisecondsSinceEpoch}_'
            '${Random.secure().nextInt(1 << 32).toRadixString(16).padLeft(8, '0')}';
        final entry = JournalEntry(
          id: entryId,
          timestamp: now.millisecondsSinceEpoch,
          moodRating: _selectedMood,
          contentEncrypted: encrypted,
          isSyncedToCloud: false,
        );
        await widget.database
            .into(widget.database.journalEntries)
            .insertOnConflictUpdate(entry);
        // Link the draft row immediately: if the label/outbox writes
        // below throw, the next pause still updates this row instead
        // of inserting a duplicate.
        _autosavedEntry = entry;
        if (_selectedLabels.isNotEmpty) {
          await JournalLabelService.setLabels(
            widget.database,
            entryId,
            _selectedLabels,
            overrideKey: key,
          );
        }
        await OutboxProducer.enqueueJournalEntry(
          db: widget.database,
          entry: entry,
          masterKey: key,
        );
      } else {
        final updated = draft.copyWith(
          contentEncrypted: encrypted,
          moodRating: _selectedMood,
        );
        await widget.database.updateJournalEntry(updated);
        _autosavedEntry = updated;
        if (_selectedLabels.isNotEmpty) {
          await JournalLabelService.setLabels(
            widget.database,
            draft.id,
            _selectedLabels,
            overrideKey: key,
          );
        }
        await OutboxProducer.enqueueJournalEntry(
          db: widget.database,
          entry: updated,
          masterKey: key,
        );
      }
      _autosavedText = currentText;
      _lastAutosaveAt = DateTime.now();
    } finally {
      if (mounted) setState(() => _isAutosaving = false);
    }
  }

  /// Finalizes a draft the debounced autosave already inserted: persists
  /// the latest text/mood/labels to that same row (the user may have typed
  /// past the last debounce fire), then awards the entry exactly once via
  /// [_finishSave]. Never inserts a second row for the same reflection.
  Future<void> _finalizeAutosavedEntry(String text) async {
    final draft = _autosavedEntry;
    final key = _masterKey;
    if (draft == null || key == null) return;
    setState(() => _isSaving = true);
    try {
      final encrypted = await JournalCryptoService.encrypt(text, key);
      final updated = draft.copyWith(
        contentEncrypted: encrypted,
        moodRating: _selectedMood,
      );
      await widget.database.updateJournalEntry(updated);
      if (_selectedLabels.isNotEmpty) {
        await JournalLabelService.setLabels(
          widget.database,
          draft.id,
          _selectedLabels,
          overrideKey: key,
        );
      }
      await OutboxProducer.enqueueJournalEntry(
        db: widget.database,
        entry: updated,
        masterKey: key,
      );
      _autosavedEntry = updated;
      _autosavedText = text;
      await _finishSave(text);
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  /// Shared tail of [_saveEntry] and [_finalizeAutosavedEntry]: awards the
  /// journal action once, clears the write pane, and shows the saved
  /// snackbar. The event id is intentionally intent-bound (text hash +
  /// minute bucket) so a retried save of the same reflection cannot
  /// double-award Sparks. Pinned by
  /// test/category_platform_e2e_journey_test.dart Path A2; the hash is
  /// a reward-dedup key here, never a database id.
  Future<void> _finishSave(String text) async {
    final intentHash = (text.hashCode & 0x7FFFFFFF).toRadixString(16);
    final minuteBucket = DateTime.now().millisecondsSinceEpoch ~/ 60000;
    final eventId = 'action_reward_journal_${intentHash}_$minuteBucket';
    final coordinator = RecoveryActionCoordinator(
      database: widget.database,
      enableQuests: true,
    );
    final action = RecoveryAction(
      eventId: eventId,
      actionType: RecoveryActionType.journal,
      createdAtUtcMs: DateTime.now().toUtc().millisecondsSinceEpoch,
      origin: ActionOrigin.localUi,
    );
    final result = await coordinator.processAction(action);
    if (!mounted) return;
    _contentController.clear();
    setState(() {
      _selectedMood = 3;
      _selectedLabels.clear();
      _autosavedEntry = null;
      _autosavedText = '';
      _lastAutosaveAt = null;
    });

    if (mounted) {
      final sparks = result.sparksAwarded;
      final xp = result.xpAwarded;
      final levelSuffix = result.leveledUp ? ' \u2022 LEVEL UP!' : '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(sparks > 0
              ? 'Reflection securely encrypted and saved \u00b7 +$sparks Sparks \u00b7 +$xp XP$levelSuffix${result.raidSuffix}'
              : 'Reflection securely encrypted and saved'),
        ),
      );
    }
  }

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Future<String> _decryptContent(String ciphertext) async {
    final key = _masterKey;
    if (key == null || !JournalCryptoService.isSessionUnlocked) {
      final legacy = JournalCryptoService.decryptLegacy(ciphertext);
      if (legacy != null) {
        return JournalPresentationFormatter.format(legacy);
      }
      return '[Locked \u2014 unlock the journal to read this entry]';
    }
    final plain = await JournalCryptoService.decrypt(ciphertext, key);
    if (!JournalCryptoService.isSessionUnlocked) {
      return '[Locked \u2014 unlock the journal to read this entry]';
    }
    if (plain != null) {
      return JournalPresentationFormatter.format(plain);
    }
    return '[Encrypted entry could not be opened with this key]';
  }

  /// Cached decrypt future for one entry (P13). The first build for an id
  /// starts the decrypt; every later rebuild reuses the same future, so a
  /// rebuild never re-decrypts and never re-flashes the spinner. Keyed on
  /// id + ciphertext: an edited entry re-decrypts exactly once under its
  /// new ciphertext instead of serving the stale plaintext.
  Future<String> _decryptedFor(JournalEntry entry) =>
      _decryptedByEntryId.putIfAbsent(
          '${entry.id}|${entry.contentEncrypted}',
          () => _decryptContent(entry.contentEncrypted));

  /// One-pass label load for the current list emission. Called from the
  /// list builder via [_scheduleLabelsRefresh]; the signature guard means a
  /// rebuild alone never re-decrypts, and a filter change never decrypts
  /// at all (it reads [_labelsByEntry] in memory).
  void _scheduleLabelsRefresh(List<JournalEntry> entries) {
    final signature = entries
        .map((e) => '${e.id}=${e.labelsEncrypted}')
        .join('|');
    if (signature == _labelsSignature) return;
    _labelsSignature = signature;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshLabels();
    });
  }

  Future<void> _refreshLabels() async {
    final key = _masterKey;
    if (key == null) return;
    final labels = await JournalLabelService.labelsForAll(
      widget.database,
      overrideKey: key,
    );
    if (!mounted) return;
    setState(() => _labelsByEntry = labels);
  }

  /// Opens the edit sheet for an entry. Decrypts the raw (unformatted)
  /// content so saving stores back exactly what was typed, and seeds the
  /// label picker from the labels already loaded for the list.
  Future<void> _showEditEntrySheet(JournalEntry entry) async {
    final key = _masterKey;
    if (key == null) return;
    final plain = await JournalCryptoService.decrypt(entry.contentEncrypted, key);
    if (!mounted) return;
    if (plain == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('This entry could not be opened with the current key.')),
      );
      return;
    }
    await showModalBottomSheet<void>(
      showDragHandle: true,
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _JournalEntryEditSheet(
        database: widget.database,
        masterKey: key,
        entry: entry,
        initialText: plain,
        initialLabels:
            _labelsByEntry[entry.id] ?? const <JournalLabel>{},
      ),
    );
    // No cache invalidation needed here: [_decryptedFor] keys on id +
    // ciphertext, so an edited entry's new ciphertext decrypts exactly
    // once on the next list emission, and an unedited entry keeps its
    // cached future.
  }

  Future<void> _showChronicleGenerator(BuildContext context) async {
    final navigator = Navigator.of(context, rootNavigator: true);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (c) => PopScope(
        canPop: true,
        child: Center(
          child: AppCard(
            padding: const EdgeInsets.all(20),
            child: const AppLoadingState(
              compact: true,
              message: 'Weaving your weekly reflection…',
            ),
          ),
        ),
      ),
    );

    try {
      final text = await NarrativeExportService.generateWeeklyChronicle(widget.database);
      // Invariant 8: pet state has one owner, dashboardDataProvider.
      // Refresh through the notifier first so the chronicle still always
      // has a pet (refreshPet ensureHatches inside the notifier), then read
      // it back from the notifier — never a one-shot service read.
      await ref.read(dashboardDataProvider.notifier).refreshPet();
      if (!mounted) return;
      final pet = ref.read(dashboardDataProvider).pet;
      if (pet == null) return;
      navigator.pop();
      if (!context.mounted) return;
      _showChronicleSheet(context, text, pet);
    } catch (e) {
      if (!mounted) return;
      navigator.pop();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Generation failed: $e')),
      );
    }
  }

  void _showChronicleSheet(BuildContext context, String text, RecoveryPet pet) {
    showModalBottomSheet(
      showDragHandle: true,
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        bool isSaving = false;

        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheetState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 24.0,
                right: 24.0,
                top: 24.0,
                bottom: MediaQuery.of(context).viewInsets.bottom + 24.0,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Weekly Reflection',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  ChronicleShareCard(chronicleText: text, pet: pet),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      icon: isSaving
                          ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Theme.of(context).colorScheme.surface))
                          : Icon(Icons.bookmark, color: Theme.of(context).colorScheme.surface),
                      label: Text(
                        isSaving ? 'Saving...' : 'Save to Journal',
                        style: TextStyle(color: Theme.of(context).colorScheme.surface, fontWeight: FontWeight.bold),
                      ),
                      onPressed: isSaving
                          ? null
                          : () async {
                              setSheetState(() => isSaving = true);
                              await NarrativeExportService.saveToJournal(widget.database, text);

                              if (context.mounted) {
                                Navigator.pop(context);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Chronicle securely encrypted and saved.')),
                                );
                              }
                            },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_gate != _JournalGate.open) {
      final (title, hint, buttonLabel) = switch (_gate) {
        _JournalGate.loading => (
            'Journal Privacy Wall',
            'Checking your vault\u2026',
            '\u2026'
          ),
        _JournalGate.setupPin => (
            'Choose Your Journal PIN',
            'Pick a $kPinDigits-digit PIN to seal your sanctuary. '
                'You will enter it each time you return.',
            'Continue'
          ),
        _JournalGate.confirmPin => (
            'Confirm Your PIN',
            'Enter the same $kPinDigits digits once more.',
            'Seal My Journal'
          ),
        _JournalGate.unlock => (
            'Journal Privacy Wall',
            _pinError
                ? 'That PIN did not match. Try again.'
                : 'Enter your $kPinDigits-digit PIN to open your sanctuary.',
            'Unlock Journal'
          ),
        _JournalGate.error => (
            'Secure Vault Inaccessible',
            'Your journal PIN metadata could not be safely read from secure storage. '
                'To protect your privacy, your sanctuary remains sealed.',
            'Retry Vault Check'
          ),
        _JournalGate.open => ('', '', ''),
      };

      return Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainer,
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: _pinError || _gate == _JournalGate.error
                            ? AppColors.moodNeedHelp
                            : Theme.of(context).colorScheme.outlineVariant),
                  ),
                  child: Icon(
                    _gate == _JournalGate.setupPin ||
                            _gate == _JournalGate.confirmPin
                        ? Icons.key
                        : _gate == _JournalGate.error
                            ? Icons.error_outline
                            : Icons.lock_outline,
                    color: _pinError || _gate == _JournalGate.error
                        ? AppColors.moodNeedHelp
                        : Theme.of(context).colorScheme.primary,
                    size: 48,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  title,
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 20,
                      fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  hint,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13),
                ),
                const SizedBox(height: 24),
                if (_gate != _JournalGate.loading && _gate != _JournalGate.error)
                  SizedBox(
                    width: 200,
                    child: TextField(
                      controller: _pinController,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      maxLength: kPinDigits,
                      autofocus: true,
                      textAlign: TextAlign.center,
                      // U8: Done submits like the button below; tapping
                      // outside dismisses the keyboard.
                      textInputAction: TextInputAction.done,
                      onTapOutside: (_) => FocusScope.of(context).unfocus(),
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 20,
                          letterSpacing: 8),
                      decoration: InputDecoration(
                        counterText: "",
                        enabledBorder: UnderlineInputBorder(
                            borderSide:
                                BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
                        focusedBorder: UnderlineInputBorder(
                            borderSide:
                                BorderSide(color: Theme.of(context).colorScheme.primary)),
                      ),
                      onSubmitted: _submitPin,
                    ),
                  ),
                const SizedBox(height: 24),
                if (_gate == _JournalGate.setupPin ||
                    _gate == _JournalGate.confirmPin ||
                    _gate == _JournalGate.unlock ||
                    _gate == _JournalGate.error)
                  ElevatedButton(
                    onPressed: _gate == _JournalGate.error
                        ? _bootstrap
                        : () => _submitPin(_pinController.text),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
                      foregroundColor: Theme.of(context).colorScheme.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side:
                            BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
                      ),
                    ),
                    child: Text(buttonLabel),
                  ),
                if (_gate == _JournalGate.unlock || _gate == _JournalGate.error)
                  TextButton(
                    onPressed: _resettingBiometric ? null : _forgotPin,
                    child: Text(
                      _resettingBiometric ? 'Checking\u2026' : 'Forgot PIN / Biometric Reset',
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.primary, fontSize: 13),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    // P25 (x-m14): Ctrl+S / Ctrl+Enter saves the entry from anywhere on the
    // unlocked journal screen. The Focus node carries the shortcuts; the
    // write-pane TextField keeps focus (and typing) when tapped.
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyS, control: true):
            _saveEntry,
        const SingleActivator(LogicalKeyboardKey.enter, control: true):
            _saveEntry,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        title: const Text('My Private Sanctuary'),
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(Icons.auto_awesome, color: Theme.of(context).colorScheme.primary),
            tooltip: 'Generate Weekly Chronicle',
            onPressed: () => _showChronicleGenerator(context),
          ),
          IconButton(
            icon: const Icon(Icons.lock, color: AppColors.moodNeedHelp),
            tooltip: 'Lock Journal',
            onPressed: _relock,
          ),
        ],
      ),
      body: Column(
        children: [
          _buildLabelFilterRow(),
          Expanded(
            child: StreamBuilder<List<JournalEntry>>(
              stream: widget.database.watchRecentJournals(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const AppLoadingState(
                    message: 'Unlocking encrypted entries…',
                  );
                }

                final List<JournalEntry> entries = snapshot.data ?? [];
                _scheduleLabelsRefresh(entries);

                // REA steal #8 (Quitter `_datesWithEntries`): the dates
                // that have entries, derived from the streamed rows'
                // timestamps — no new storage, no new query. The stream
                // is the recent-100 cap, so dates older than that carry
                // no dot until the cap grows.
                final Set<DateTime> datesWithEntries = <DateTime>{};
                for (final entry in entries) {
                  final day =
                      DateTime.fromMillisecondsSinceEpoch(entry.timestamp);
                  datesWithEntries.add(DateTime(day.year, day.month, day.day));
                }

                // In-memory filters against the one-pass label map and
                // the calendar day: switching either costs no decryption.
                // Before the first label load lands, a label-filtered
                // view is transiently empty.
                final DateTime? dateFilter = _selectedDateFilter;
                final List<JournalEntry> visibleEntries = entries.where((e) {
                  if (dateFilter != null) {
                    final day =
                        DateTime.fromMillisecondsSinceEpoch(e.timestamp);
                    if (!_isSameDay(day, dateFilter)) return false;
                  }
                  if (_labelFilter != null) {
                    return _labelsByEntry[e.id]?.contains(_labelFilter) ??
                        false;
                  }
                  return true;
                }).toList();

                final Widget listBody;
                if (entries.isEmpty) {
                  listBody = const AppEmptyState(
                    icon: Icons.menu_book_outlined,
                    title: 'No reflections logged yet',
                    message: 'Speak your mind freely \u2014 nothing leaves this device.',
                  );
                } else if (visibleEntries.isEmpty) {
                  listBody = AppEmptyState(
                    icon: dateFilter != null
                        ? Icons.event_busy_outlined
                        : Icons.label_off_outlined,
                    title: dateFilter != null
                        ? 'No reflections on this date'
                        : 'No reflections with this label',
                    message: dateFilter != null
                        ? 'Try another date or tap it again to clear the filter.'
                        : 'Try another label or clear the filter.',
                  );
                } else {
                  listBody = ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: visibleEntries.length,
                  itemBuilder: (context, index) {
                    final entry = visibleEntries[index];
                    final date = DateTime.fromMillisecondsSinceEpoch(entry.timestamp);
                    final formattedDate = DateFormat('MMMM d, yyyy - h:mm a').format(date);
                    final entryLabels =
                        _labelsByEntry[entry.id] ?? const <JournalLabel>{};

                    return Card(
                      color: Theme.of(context).colorScheme.surfaceContainer,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
                      ),
                      margin: const EdgeInsets.only(bottom: 12),
                      child: InkWell(
                        onTap: () => _showEditEntrySheet(entry),
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: Text(
                                      formattedDate,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 11),
                                    ),
                                  ),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _buildMoodBadge(entry.moodRating),
                                      const SizedBox(width: 4),
                                      IconButton(
                                        icon: Icon(
                                          Icons.edit_outlined,
                                          size: 18,
                                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                                        ),
                                        tooltip: 'Edit reflection',
                                        visualDensity: VisualDensity.compact,
                                        constraints: const BoxConstraints(),
                                        padding: const EdgeInsets.all(4),
                                        onPressed: () => _showEditEntrySheet(entry),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              _EntryText(
                                future: _decryptedFor(entry),
                              ),
                              if (entryLabels.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                JournalLabelChips(labels: entryLabels),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
                }

                return Column(
                  children: [
                    _buildMonthCalendar(datesWithEntries),
                    Expanded(child: listBody),
                  ],
                );
              },
            ),
          ),
          _buildWritePane(),
        ],
          ),
        ),
      ),
    );
  }

  /// Horizontal All + 6-label filter above the list. Single-select:
  /// tapping the active chip clears back to All.
  Widget _buildLabelFilterRow() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _filterChip(null, 'All'),
            for (final label in JournalLabel.values)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: _filterChip(label, label.displayName),
              ),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(JournalLabel? label, String text) {
    final scheme = Theme.of(context).colorScheme;
    final isSelected = _labelFilter == label;
    return ChoiceChip(
      label: Text(
        text,
        style: TextStyle(
          color: isSelected ? scheme.onPrimary : scheme.onSurfaceVariant,
          fontSize: 12,
        ),
      ),
      selected: isSelected,
      onSelected: (_) {
        setState(() => _labelFilter = isSelected ? null : label);
      },
      backgroundColor: scheme.surfaceContainer,
      selectedColor: scheme.primary,
    );
  }

  /// REA steal #8 (Quitter `journal_page.dart` calendar): a compact
  /// month grid whose dates-with-entries carry a dot. Dates come from
  /// the streamed rows ([datesWithEntries]); tapping a day filters the
  /// list to that date, tapping it again clears the filter. Plain
  /// day cells (not chips) so the label-filter finders in the widget
  /// tests never collide with them. The grid is collapsed by default
  /// (see [_calendarExpanded]) — only the header row shows until the
  /// user expands it, so the entry list keeps its viewport.
  Widget _buildMonthCalendar(Set<DateTime> datesWithEntries) {
    final scheme = Theme.of(context).colorScheme;
    final month = DateTime(_displayedMonth.year, _displayedMonth.month);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    // Sunday-first grid: DateTime.weekday is Mon=1..Sun=7.
    final firstOffset = DateTime(month.year, month.month, 1).weekday % 7;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final daysWithEntriesThisMonth = datesWithEntries
        .where((d) => d.year == month.year && d.month == month.month)
        .length;

    final List<Widget> weekRows = <Widget>[];
    if (_calendarExpanded) {
      var day = 1 - firstOffset;
      while (day <= daysInMonth) {
        final List<Widget> cells = <Widget>[];
        for (var i = 0; i < 7; i++, day++) {
          if (day < 1 || day > daysInMonth) {
            cells.add(const Expanded(child: SizedBox()));
          } else {
            final date = DateTime(month.year, month.month, day);
            cells.add(_buildCalendarDay(
              date: date,
              hasEntry: datesWithEntries.contains(date),
              isToday: _isSameDay(date, today),
              isSelected: _selectedDateFilter != null &&
                  _isSameDay(date, _selectedDateFilter!),
            ));
          }
        }
        weekRows.add(Row(children: cells));
      }
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              IconButton(
                icon: Icon(_calendarExpanded
                    ? Icons.expand_less
                    : Icons.expand_more),
                tooltip:
                    _calendarExpanded ? 'Hide calendar' : 'Show calendar',
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.all(4),
                constraints: const BoxConstraints(),
                onPressed: () {
                  setState(() {
                    _calendarExpanded = !_calendarExpanded;
                  });
                },
              ),
              IconButton(
                icon: const Icon(Icons.chevron_left),
                tooltip: 'Previous month',
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.all(4),
                constraints: const BoxConstraints(),
                onPressed: () {
                  setState(() {
                    _displayedMonth =
                        DateTime(month.year, month.month - 1);
                  });
                },
              ),
              Text(
                DateFormat('MMMM yyyy').format(month),
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                tooltip: 'Next month',
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.all(4),
                constraints: const BoxConstraints(),
                onPressed: () {
                  setState(() {
                    _displayedMonth =
                        DateTime(month.year, month.month + 1);
                  });
                },
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  daysWithEntriesThisMonth == 0
                      ? 'No entries this month'
                      : '$daysWithEntriesThisMonth '
                          '${daysWithEntriesThisMonth == 1 ? 'day' : 'days'} '
                          'with entries',
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.outline,
                      ),
                ),
              ),
            ],
          ),
          if (_calendarExpanded) ...[
            Row(
              children: <Widget>[
                for (final letter in const <String>[
                  'S',
                  'M',
                  'T',
                  'W',
                  'T',
                  'F',
                  'S',
                ])
                  Expanded(
                    child: Center(
                      child: Text(
                        letter,
                        style:
                            Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: scheme.outline,
                                  fontWeight: FontWeight.w600,
                                ),
                      ),
                    ),
                  ),
              ],
            ),
            ...weekRows,
          ],
        ],
      ),
    );
  }

  Widget _buildCalendarDay({
    required DateTime date,
    required bool hasEntry,
    required bool isToday,
    required bool isSelected,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final label = DateFormat('MMMM d, yyyy').format(date);
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () {
          setState(() {
            _selectedDateFilter =
                isSelected ? null : DateTime(date.year, date.month, date.day);
          });
        },
        child: Tooltip(
          message: isSelected ? 'Clear date filter' : 'Show entries for $label',
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 4),
            decoration: BoxDecoration(
              color: isSelected ? scheme.primary : null,
              borderRadius: BorderRadius.circular(8),
              border: !isSelected && isToday
                  ? Border.all(color: scheme.outline)
                  : null,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${date.day}',
                  style: TextStyle(
                    color: isSelected
                        ? scheme.onPrimary
                        : scheme.onSurface,
                    fontSize: 13,
                    fontWeight: isToday || isSelected
                        ? FontWeight.w600
                        : FontWeight.normal,
                  ),
                ),
                const SizedBox(height: 2),
                if (hasEntry)
                  Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isSelected ? scheme.onPrimary : scheme.primary,
                    ),
                  )
                else
                  const SizedBox(width: 5, height: 5),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMoodBadge(int rating) {
    String label = 'Okay';
    Color color = Theme.of(context).colorScheme.onSurfaceVariant;

    switch (rating) {
      case 5:
        label = 'Great';
        color = Theme.of(context).colorScheme.tertiary;
        break;
      case 4:
        label = 'Good';
        color = AppColors.moodGood;
        break;
      case 2:
        label = 'Struggling';
        color = AppColors.moodStruggling;
        break;
      case 1:
        label = 'Need Help';
        color = AppColors.moodNeedHelp;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color, width: 1.0),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildWritePane() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainer,
        border: Border(top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(5, (index) {
              final rating = index + 1;
              final bool isSelected = _selectedMood == rating;
              Color color = Theme.of(context).colorScheme.onSurfaceVariant;
              IconData icon = Icons.sentiment_neutral;

              if (rating == 5) {
                color = Theme.of(context).colorScheme.tertiary;
                icon = Icons.sentiment_very_satisfied;
              } else if (rating == 4) {
                color = AppColors.moodGood;
                icon = Icons.sentiment_satisfied;
              } else if (rating == 3) {
                color = Theme.of(context).colorScheme.onSurfaceVariant;
                icon = Icons.sentiment_neutral;
              } else if (rating == 2) {
                color = AppColors.moodStruggling;
                icon = Icons.sentiment_dissatisfied;
              } else if (rating == 1) {
                color = AppColors.moodNeedHelp;
                icon = Icons.sentiment_very_dissatisfied;
              }

              return IconButton(
                tooltip: 'Mood $rating of 5',
                isSelected: isSelected,
                icon: Icon(icon, size: 28),
                color: isSelected ? color : Theme.of(context).colorScheme.outline,
                onPressed: () {
                  setState(() {
                    _selectedMood = rating;
                  });
                },
              );
            }),
          ),
          const SizedBox(height: 12),
          JournalLabelPicker(
            selected: _selectedLabels,
            onChanged: (next) {
              setState(() {
                _selectedLabels
                  ..clear()
                  ..addAll(next);
              });
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _contentController,
                  focusNode: _contentFocusNode,
                  maxLines: null,
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 14),
                  // U8: a multi-line field takes newlines; tapping outside
                  // the field dismisses the keyboard (tapping the field
                  // itself keeps focus, per the P25 note above).
                  textInputAction: TextInputAction.newline,
                  onTapOutside: (_) => _contentFocusNode.unfocus(),
                  decoration: InputDecoration(
                    hintText: 'Enter your thoughts, triggers, or victories...',
                    hintStyle: TextStyle(color: Theme.of(context).colorScheme.outline),
                    border: InputBorder.none,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Save reflection',
                icon: _isSaving
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      )
                    : Icon(Icons.send_rounded,
                        color: Theme.of(context).colorScheme.primary),
                onPressed: _isSaving ? null : _saveEntry,
              ),
            ],
          ),
          // REA steal #8: the autosave status. "Saving…" while the
          // debounced write is in flight, "Autosaved h:mm a" once the
          // draft lands. Hidden when no draft is live.
          if (_isAutosaving ||
              (_autosavedEntry != null && _lastAutosaveAt != null))
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _isAutosaving
                      ? 'Saving…'
                      : 'Autosaved ${DateFormat('h:mm a').format(_lastAutosaveAt!)}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _EntryText extends StatelessWidget {
  final Future<String> future;

  const _EntryText({required this.future});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                  strokeWidth: 2, color: Theme.of(context).colorScheme.outlineVariant),
            ),
          );
        }
        // P25 (x-m13): decrypted journal text is selectable on desktop/web.
        // Scoped to this already-unlocked journal screen — SelectionArea is
        // local-only selection, no exfiltration path.
        return SelectionArea(
          child: Text(
            snapshot.data ?? '[Encrypted entry could not be opened]',
            style:
                TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 14, height: 1.4),
          ),
        );
      },
    );
  }
}

/// Edit sheet for an existing journal entry. Text and mood are saved back
/// re-encrypted with the session master key; labels go through
/// [JournalLabelService.setLabels] so they stay AES-GCM ciphertext.
/// Editing never re-runs the reward coordinator: no Sparks/XP on edit.
class _JournalEntryEditSheet extends StatefulWidget {
  final RecoveryDatabase database;
  final Uint8List masterKey;
  final JournalEntry entry;
  final String initialText;
  final Set<JournalLabel> initialLabels;

  const _JournalEntryEditSheet({
    required this.database,
    required this.masterKey,
    required this.entry,
    required this.initialText,
    required this.initialLabels,
  });

  @override
  State<_JournalEntryEditSheet> createState() => _JournalEntryEditSheetState();
}

class _JournalEntryEditSheetState extends State<_JournalEntryEditSheet> {
  late final TextEditingController _controller;
  late int _mood;
  late Set<JournalLabel> _labels;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
    _mood = widget.entry.moodRating;
    _labels = Set<JournalLabel>.of(widget.initialLabels);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _isSaving) return;
    setState(() => _isSaving = true);
    try {
      final encrypted =
          await JournalCryptoService.encrypt(text, widget.masterKey);
      final updated = widget.entry.copyWith(
        contentEncrypted: encrypted,
        moodRating: _mood,
      );
      await widget.database.updateJournalEntry(updated);
      await JournalLabelService.setLabels(
        widget.database,
        widget.entry.id,
        _labels,
        overrideKey: widget.masterKey,
      );
      // M6: enqueue the edited entry as a new delta for the same
      // entity id (best effort — the edit is already saved).
      await OutboxProducer.enqueueJournalEntry(
        db: widget.database,
        entry: updated,
        masterKey: widget.masterKey,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Reflection updated')),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Widget _moodButton(int rating, IconData icon, Color color) {
    final isSelected = _mood == rating;
    return IconButton(
      tooltip: 'Mood $rating of 5',
      isSelected: isSelected,
      icon: Icon(icon, size: 26),
      color: isSelected ? color : Theme.of(context).colorScheme.outline,
      onPressed: () {
        setState(() => _mood = rating);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // P25 (x-m14): Ctrl+S / Ctrl+Enter saves the edited entry. The sheet's
    // TextField provides focus when the user is typing.
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): _save,
        const SingleActivator(LogicalKeyboardKey.enter, control: true): _save,
      },
      child: SingleChildScrollView(
      key: const ValueKey('journal-edit-sheet'),
      child: Padding(
        padding: EdgeInsets.only(
          left: 24.0,
          right: 24.0,
          top: 24.0,
          bottom: MediaQuery.of(context).viewInsets.bottom + 24.0,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Edit reflection',
              style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 18,
                  fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _moodButton(1, Icons.sentiment_very_dissatisfied,
                    AppColors.moodNeedHelp),
                _moodButton(
                    2, Icons.sentiment_dissatisfied, AppColors.moodStruggling),
                _moodButton(3, Icons.sentiment_neutral,
                    scheme.onSurfaceVariant),
                _moodButton(
                    4, Icons.sentiment_satisfied, AppColors.moodGood),
                _moodButton(5, Icons.sentiment_very_satisfied,
                    scheme.tertiary),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              minLines: 3,
              maxLines: 6,
              style: TextStyle(color: scheme.onSurface, fontSize: 14),
              // U8: a multi-line field takes newlines; tapping outside the
              // sheet field dismisses the keyboard.
              textInputAction: TextInputAction.newline,
              onTapOutside: (_) => FocusScope.of(context).unfocus(),
              decoration: InputDecoration(
                hintText: 'Enter your thoughts, triggers, or victories...',
                hintStyle: TextStyle(color: scheme.outline),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: scheme.outlineVariant),
                ),
              ),
            ),
            const SizedBox(height: 12),
            JournalLabelPicker(
              selected: _labels,
              onChanged: (next) => setState(() => _labels = next),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _isSaving ? null : _save,
                child: Text(_isSaving ? 'Saving…' : 'Save changes'),
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}
