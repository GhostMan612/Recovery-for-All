// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';
import '../database/recovery_database.dart';
import '../features/progression/application/recovery_action_coordinator.dart';
import '../features/progression/domain/recovery_action.dart';
import '../services/journal_crypto_service.dart';
import '../services/journal_presentation_formatter.dart';

class DailyReflectionScreen extends StatefulWidget {
  final RecoveryDatabase database;

  const DailyReflectionScreen({
    super.key,
    required this.database,
  });

  @override
  State<DailyReflectionScreen> createState() => _DailyReflectionScreenState();
}

class _DailyReflectionScreenState extends State<DailyReflectionScreen> with WidgetsBindingObserver {
  final TextEditingController _reflectionController = TextEditingController();
  final TextEditingController _pinController = TextEditingController();
  int _selectedMood = 3;
  int _selectedGratitude = -1;
  List<String> _journalEntries = [];
  bool _isLoading = true;
  bool _isJournalLocked = false;
  bool _isVaultInaccessible = false;
  bool _isEnrollmentRequired = false;
  bool _pinError = false;

  final List<String> _moodLabels = ['Terrible', 'Bad', 'Okay', 'Good', 'Great'];
  final List<Color> _moodColors = AppColors.moodScale;

  final List<String> _reflectionPrompts = [
    'Morning Intention: How will I protect my recovery today?',
    'Evening Inventory: Was I resentful, dishonest, afraid, or needing amends today?',
    'HALT Check: Am I Hungry, Angry, Lonely, or Tired right now?',
    'Craving Check: What triggered urges recently & how did I ride them out?',
    'What am I grateful for today?',
    'What challenge did I overcome?',
    'How did I show up for myself today?',
    'How did I support someone else?',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    JournalCryptoService.sessionUnlockedNotifier.addListener(_onSessionUnlockChanged);
    _loadJournalEntries();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    JournalCryptoService.sessionUnlockedNotifier.removeListener(_onSessionUnlockChanged);
    _reflectionController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  void _onSessionUnlockChanged() {
    if (!JournalCryptoService.isSessionUnlocked && mounted) {
      setState(() {
        _isJournalLocked = true;
        _journalEntries = [];
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.inactive) {
      JournalCryptoService.lockSession();
      if (mounted) {
        setState(() {
          _isJournalLocked = true;
          _journalEntries = [];
          _pinController.clear();
        });
      }
    }
  }

  Future<void> _loadJournalEntries() async {
    try {
      final entries = await widget.database.getRecentJournals();
      final hasHistory = entries.isNotEmpty;
      final status = await JournalCryptoService.checkPinStatus(
        hasExistingEntries: hasHistory,
      );

      if (status == JournalPinStatus.corruptedOrInaccessible) {
        if (mounted) {
          setState(() {
            _isJournalLocked = true;
            _isVaultInaccessible = true;
            _isEnrollmentRequired = false;
            _isLoading = false;
            _journalEntries = [];
          });
        }
        return;
      }

      if ((status == JournalPinStatus.configured ||
              status == JournalPinStatus.unconfiguredWithHistory) &&
          !JournalCryptoService.isSessionUnlocked) {
        if (mounted) {
          setState(() {
            _isJournalLocked = true;
            _isVaultInaccessible = false;
            _isEnrollmentRequired = (status == JournalPinStatus.unconfiguredWithHistory);
            _isLoading = false;
            _journalEntries = [];
          });
        }
        return;
      }

      // DECRYPT before display. This list previously rendered
      // `e.contentEncrypted` raw, so users saw ciphertext instead of their own
      // writing. Mirrors journal_screen.dart `_decryptContent`.
      final key = await JournalCryptoService.loadMasterKey(
        hasExistingEntries: hasHistory,
      );
      // Opportunistically and idempotently upgrade any historical plaintext/legacy entries
      // if the master key was successfully verified. Non-destructive: fails closed.
      await JournalCryptoService.upgradeHistoricalEntries(
        widget.database,
        key,
      );
      final refreshed = await widget.database.getRecentJournals();
      // P24 (x-m12): decrypt stays INLINE here, deliberately. The batched
      // isolate decrypt (`decryptEntriesOnIsolate`) never completes under
      // testWidgets — Isolate.run's reply is not delivered while a widget
      // test is awaiting (proven by probe + CI: 5 widget tests hung /
      // timed out on the isolate path, 0 on the inline loop) — and this
      // load is awaited from widget tests. The isolate batch stays
      // available in isolate_work.dart for non-widget callers.
      final readable = <String>[];
      for (final e in refreshed) {
        // Rows were just upgraded above, so pre-ENC2_ rows are ENC2_ by
        // now. A row that failed the upgrade still decodes from the
        // retired ENC_ base64 format; anything else fails closed (T3:
        // unprefixed plaintext never passes through `decrypt`).
        final plain = await JournalCryptoService.decrypt(e.contentEncrypted, key);
        if (plain != null) {
          readable.add(JournalPresentationFormatter.format(plain));
        } else {
          readable.add('[Locked \u2014 unlock the journal to read this entry]');
        }
      }

      if (!mounted) return;
      if ((status == JournalPinStatus.configured ||
              status == JournalPinStatus.unconfiguredWithHistory) &&
          !JournalCryptoService.isSessionUnlocked) {
        setState(() {
          _isJournalLocked = true;
          _isLoading = false;
          _journalEntries = [];
        });
        return;
      }

      setState(() {
        _isJournalLocked = false;
        _isVaultInaccessible = false;
        _isEnrollmentRequired = false;
        _journalEntries = readable;
        _isLoading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _verifyAndUnlockPin(String pin) async {
    if (pin.length != JournalCryptoService.pinLength) {
      setState(() => _pinError = true);
      _pinController.clear();
      return;
    }
    if (_isEnrollmentRequired) {
      try {
        await JournalCryptoService.setPin(pin);
        JournalCryptoService.unlockSession();
        if (mounted) {
          setState(() {
            _isJournalLocked = false;
            _isEnrollmentRequired = false;
            _pinError = false;
            _pinController.clear();
            _isLoading = true;
          });
          await _loadJournalEntries();
        }
      } catch (_) {
        if (mounted) {
          setState(() => _pinError = true);
        }
      }
      return;
    }

    final ok = await JournalCryptoService.verifyPin(pin);
    if (!ok) {
      if (mounted) {
        setState(() {
          _pinError = true;
          _pinController.clear();
        });
      }
      return;
    }
    JournalCryptoService.unlockSession();
    if (mounted) {
      setState(() {
        _isJournalLocked = false;
        _pinError = false;
        _pinController.clear();
        _isLoading = true;
      });
      await _loadJournalEntries();
    }
  }

  Future<void> _saveReflection() async {
    final text = _reflectionController.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please write a reflection')),
      );
      return;
    }

    try {
      final prompt = (_selectedGratitude >= 0 &&
              _selectedGratitude < _reflectionPrompts.length)
          ? _reflectionPrompts[_selectedGratitude]
          : null;
      final formattedText = prompt != null ? '[$prompt]\n$text' : text;
      final entries = await widget.database.getRecentJournals();
      final masterKey = await JournalCryptoService.loadMasterKey(
        hasExistingEntries: entries.isNotEmpty,
      );
      final encryptedContent =
          await JournalCryptoService.encrypt(formattedText, masterKey);

      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final entry = JournalEntry(
        id: nowMs.toString(),
        contentEncrypted: encryptedContent,
        moodRating: (_selectedMood + 1).clamp(1, 5),
        timestamp: nowMs,
        isSyncedToCloud: false,
      );

      await widget.database.addJournalEntry(entry);

      var xpAwarded = 0;
      var sparksAwarded = 0;
      try {
        final reward = await RecoveryActionCoordinator(
          database: widget.database,
          enableQuests: true,
        ).processAction(RecoveryAction(
          eventId: 'daily_reflection_$nowMs',
          actionType: RecoveryActionType.journal,
          createdAtUtcMs: nowMs,
          origin: ActionOrigin.localUi,
          proofTier: ProofTier.selfReported,
          redactedMeta: const RedactedActionMeta(intentId: 'daily_reflection'),
        ));
        xpAwarded = reward.xpAwarded;
        sparksAwarded = reward.sparksAwarded;
      } catch (_) {}

      if (mounted) {
        setState(() {
          _reflectionController.clear();
          _selectedMood = 3;
          _selectedGratitude = -1;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
            content: Wrap(
              spacing: 4,
              children: [
                Text(
                  'Reflection saved to your journal',
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
                ),
                if (xpAwarded > 0)
                  Text(
                    '· +$sparksAwarded Sparks · +$xpAwarded XP',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
        );

        if (!_isJournalLocked) {
          _loadJournalEntries();
        }
      }
    } on MasterKeyInaccessibleException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Encryption key inaccessible. Existing journal data preserved: ${e.message}',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving reflection: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        elevation: 0,
        title: Text(
          'Daily Reflections',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.bold),
        ),
        leading: IconButton(
          tooltip: 'Back',
          icon: Icon(Icons.arrow_back, color: Theme.of(context).colorScheme.onSurface),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'How are you feeling today?',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(5, (index) {
                    final isSelected = _selectedMood == index;
                    // UI/UX 6, ToolCard pattern: the Semantics below repeats
                    // this closure, because excluding the InkWell drops its
                    // tap action. One named closure so the two cannot drift.
                    void selectMood() {
                      setState(() {
                        _selectedMood = index;
                      });
                    }
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Semantics(
                          button: true,
                          selected: isSelected,
                          label: _moodLabels[index],
                          // The cell below repeats the mood label, so without
                          // this the label is read twice.
                          excludeSemantics: true,
                          onTap: selectMood,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: selectMood,
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 56),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? _moodColors[index].withValues(alpha: 0.25)
                                    : Theme.of(context)
                                        .colorScheme
                                        .surfaceContainer,
                                border: Border.all(
                                  color: _moodColors[index],
                                  width: isSelected ? 2 : 1,
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  ExcludeSemantics(
                                    child: Icon(
                                      _moodIconFor(index),
                                      color: _moodColors[index],
                                      size: 22,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _moodLabels[index],
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface,
                                      fontSize: 11,
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(height: 32),
              Text(
                'Choose today\'s reflection',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 40,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: _reflectionPrompts.length,
                  itemBuilder: (context, index) {
                    final isSelected = _selectedGratitude == index;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(
                          _reflectionPrompts[index],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        selected: isSelected,
                        onSelected: (selected) {
                          setState(() {
                            _selectedGratitude = isSelected ? -1 : index;
                          });
                        },
                        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
                        selectedColor: Theme.of(context).colorScheme.primary,
                        labelStyle: TextStyle(
                          color: isSelected
                              ? Theme.of(context).colorScheme.onPrimary
                              : Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Your Reflection',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _reflectionController,
                maxLines: 8,
                style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
                decoration: InputDecoration(
                  hintText: 'Write your thoughts and feelings...',
                  hintStyle: TextStyle(color: Theme.of(context).colorScheme.outline),
                  filled: true,
                  fillColor: Theme.of(context).colorScheme.surfaceContainer,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Theme.of(context).colorScheme.outline),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Theme.of(context).colorScheme.outline),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Theme.of(context).colorScheme.primary, width: 2),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _saveReflection,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Theme.of(context).colorScheme.onPrimary,
                    minimumSize: const Size(double.infinity, 50),
                  ),
                  icon: const Icon(Icons.save_outlined),
                  label: const Text('Save Reflection', style: TextStyle(fontSize: 16)),
                ),
              ),
              const SizedBox(height: 32),
              Text(
                'Recent Reflections',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              _buildRecentReflections(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRecentReflections() {
    if (_isJournalLocked) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _pinError || _isVaultInaccessible ? AppColors.moodNeedHelp : Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
        child: Column(
          children: [
            Icon(
              _isVaultInaccessible ? Icons.error_outline : Icons.lock_outline,
              size: 36,
              color: _pinError || _isVaultInaccessible ? AppColors.moodNeedHelp : Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 12),
            Text(
              _isVaultInaccessible
                  ? 'Vault Storage Inaccessible'
                  : _isEnrollmentRequired
                      ? 'PIN Enrollment Required'
                      : 'Past Reflections Locked',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _isVaultInaccessible
                  ? 'Secure storage could not verify your PIN metadata. Past reflections remain sealed to protect your privacy.'
                  : _isEnrollmentRequired
                      ? 'Your journal contains historical reflections. Choose a 6-digit PIN to secure and access your entries.'
                      : _pinError
                          ? 'Incorrect PIN. Please try again.'
                          : 'Enter your 6-digit Journal PIN to view recent reflections.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _pinError || _isVaultInaccessible ? AppColors.moodNeedHelp : Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 16),
            if (!_isVaultInaccessible) ...[
              SizedBox(
                width: 180,
                child: TextField(
                  controller: _pinController,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  maxLength: JournalCryptoService.pinLength,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 18,
                    letterSpacing: 6,
                  ),
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: '\u2022\u2022\u2022\u2022\u2022\u2022',
                    hintStyle: TextStyle(
                      color: Theme.of(context).colorScheme.outline,
                      letterSpacing: 6,
                    ),
                    enabledBorder: UnderlineInputBorder(
                      borderSide: BorderSide(
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                    ),
                    focusedBorder: UnderlineInputBorder(
                      borderSide: BorderSide(
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                  onSubmitted: _verifyAndUnlockPin,
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => _verifyAndUnlockPin(_pinController.text),
                icon: const Icon(Icons.key, size: 18),
                label: Text(_isEnrollmentRequired ? 'Set PIN & Access Reflections' : 'Unlock Past Reflections'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                  foregroundColor: Theme.of(context).colorScheme.primary,
                ),
              ),
            ] else ...[
              ElevatedButton.icon(
                onPressed: _loadJournalEntries,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Retry Vault Check'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                  foregroundColor: Theme.of(context).colorScheme.primary,
                ),
              ),
            ],
          ],
        ),
      );
    }

    if (_isLoading) {
      return Center(child: CircularProgressIndicator(color: Theme.of(context).colorScheme.primary));
    }

    if (_journalEntries.isEmpty) {
      return Center(
        child: Text(
          'No reflections yet. Start by writing your first one!',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: _journalEntries.length,
      itemBuilder: (context, index) {
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainer,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Theme.of(context).colorScheme.outline),
          ),
          child: Text(
            _journalEntries[index],
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 13,
            ),
          ),
        );
      },
    );
  }

  IconData _moodIconFor(int index) {
    const icons = [
      Icons.sentiment_very_dissatisfied,
      Icons.sentiment_dissatisfied,
      Icons.sentiment_neutral,
      Icons.sentiment_satisfied,
      Icons.sentiment_very_satisfied,
    ];
    return icons[index.clamp(0, icons.length - 1)];
  }
}
