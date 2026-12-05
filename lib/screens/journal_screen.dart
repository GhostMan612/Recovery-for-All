// lib/screens/journal_screen.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter/material.dart';
import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:local_auth/local_auth.dart';
import '../database/recovery_database.dart';
import '../core/theme/app_colors.dart';
import '../services/journal_crypto_service.dart';
import '../services/journal_presentation_formatter.dart';
import '../services/narrative_export_service.dart';
import '../services/recovery_pet_service.dart';
import '../widgets/app_primitives.dart';
import '../widgets/chronicle_share_card.dart';
import '../features/progression/application/recovery_action_coordinator.dart';
import '../features/progression/domain/recovery_action.dart';

class JournalScreen extends StatefulWidget {
  final RecoveryDatabase database;

  const JournalScreen({
    super.key,
    required this.database,
  });

  @override
  State<JournalScreen> createState() => _JournalScreenState();
}

enum _JournalGate { loading, setupPin, confirmPin, unlock, open, error }

const int kPinDigits = JournalCryptoService.pinLength;

class _JournalScreenState extends State<JournalScreen> with WidgetsBindingObserver {
  final TextEditingController _contentController = TextEditingController();
  int _selectedMood = 3;
  _JournalGate _gate = _JournalGate.loading;
  final TextEditingController _pinController = TextEditingController();

  Uint8List? _masterKey;
  String _firstEntryPin = '';
  bool _pinError = false;
  bool _resettingBiometric = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    JournalCryptoService.sessionUnlockedNotifier.addListener(_onSessionUnlockChanged);
    _bootstrap();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    JournalCryptoService.sessionUnlockedNotifier.removeListener(_onSessionUnlockChanged);
    _contentController.dispose();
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

  Future<void> _openSession() async {
    try {
      final entries = await widget.database.getRecentJournals();
      final key = await JournalCryptoService.loadMasterKey(
        hasExistingEntries: entries.isNotEmpty,
      );
      if (!mounted) return;
      if (!JournalCryptoService.isSessionUnlocked) {
        _relock();
        return;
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
    setState(() {
      _masterKey = null;
      _gate = _JournalGate.unlock;
      _contentController.clear();
      _pinController.clear();
    });
  }

  Future<void> _saveEntry() async {
    if (_isSaving) return;
    final text = _contentController.text.trim();
    if (text.isEmpty || _masterKey == null) return;

    setState(() => _isSaving = true);
    try {
      final encryptedReflection =
          await JournalCryptoService.encrypt(text, _masterKey!);

      final intentHash = (text.hashCode & 0x7FFFFFFF).toRadixString(16);
      final minuteBucket = DateTime.now().millisecondsSinceEpoch ~/ 60000;
      final entryId = 'journal_${intentHash}_$minuteBucket';
      final eventId = 'action_reward_$entryId';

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
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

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
      final pet = await RecoveryPetService.ensureHatched();

      if (!mounted) return;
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

    return Scaffold(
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

                if (entries.isEmpty) {
                  return const AppEmptyState(
                    icon: Icons.menu_book_outlined,
                    title: 'No reflections logged yet',
                    message: 'Speak your mind freely \u2014 nothing leaves this device.',
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: entries.length,
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    final date = DateTime.fromMillisecondsSinceEpoch(entry.timestamp);
                    final formattedDate = DateFormat('MMMM d, yyyy - h:mm a').format(date);

                    return Card(
                      color: Theme.of(context).colorScheme.surfaceContainer,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
                      ),
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  formattedDate,
                                  style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 11),
                                ),
                                _buildMoodBadge(entry.moodRating),
                              ],
                            ),
                            const SizedBox(height: 12),
                            _EntryText(
                              future:
                                  _decryptContent(entry.contentEncrypted),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          _buildWritePane(),
        ],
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
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _contentController,
                  maxLines: null,
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 14),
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
        return Text(
          snapshot.data ?? '[Encrypted entry could not be opened]',
          style:
              TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 14, height: 1.4),
        );
      },
    );
  }
}
