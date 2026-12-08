// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:convert';
import '../core/dashboard_providers.dart';
import '../database/recovery_database.dart';
import '../features/progression/application/recovery_action_coordinator.dart';
import '../features/progression/domain/recovery_action.dart';
import '../services/journal_crypto_service.dart';
import '../services/recovery_pet_service.dart';
import '../widgets/cosmetic_icon_painter.dart';

class GratitudeEntryScreen extends ConsumerStatefulWidget {
  final RecoveryDatabase database;

  const GratitudeEntryScreen({
    super.key,
    required this.database,
  });

  @override
  ConsumerState<GratitudeEntryScreen> createState() =>
      _GratitudeEntryScreenState();
}

class _GratitudeEntryScreenState extends ConsumerState<GratitudeEntryScreen> {
  int _selectedMood = 3;
  final TextEditingController _wentWellController = TextEditingController();
  final TextEditingController _personController = TextEditingController();
  final TextEditingController _assetController = TextEditingController();
  
  bool _isSaving = false;

  // Mood faces are painted vectors (PetMoodGlyphPainter), never font
  // glyphs: a glyph is a per-device font dependency and renders as tofu on
  // the low-end builds the reduced-motion path exists for (invariant 12).
  // The painter draws only three faces, so adjacent ratings share one —
  // the label still carries the exact mood.
  static const List<({int rating, PetMoodX mood, String label})> _moods = [
    (rating: 1, mood: PetMoodX.sad, label: 'Struggling'),
    (rating: 2, mood: PetMoodX.neutral, label: 'Okay'),
    (rating: 3, mood: PetMoodX.neutral, label: 'Good'),
    (rating: 4, mood: PetMoodX.happy, label: 'Great'),
    (rating: 5, mood: PetMoodX.happy, label: 'Serene'),
  ];

  @override
  void dispose() {
    _wentWellController.dispose();
    _personController.dispose();
    _assetController.dispose();
    super.dispose();
  }

  Future<void> _saveEntry() async {
    if (_wentWellController.text.isEmpty &&
        _personController.text.isEmpty &&
        _assetController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill out at least one field.')),
      );
      return;
    }

    setState(() {
      _isSaving = true;
    });

    // Invariant 8: Sparks are pet state, owned by dashboardDataProvider —
    // read the before-value from the notifier, not a one-shot service read.
    // Synchronous (no await), so there is no dispose window between the tap
    // and the read; the dashboard loads the provider at startup, so the pet
    // is present by the time this screen can open.
    final sparksBefore = ref.read(dashboardDataProvider).pet?.sparks ?? 0;

    try {
      final entryData = {
        'wentWell': _wentWellController.text.trim(),
        'person': _personController.text.trim(),
        'asset': _assetController.text.trim(),
      };

      final String jsonPayload = jsonEncode(entryData);
      final existing = await widget.database.getRecentJournals();
      final key = await JournalCryptoService.loadMasterKey(
        hasExistingEntries: existing.isNotEmpty,
      );
      final encryptedPayload = await JournalCryptoService.encrypt(jsonPayload, key);

      final entry = JournalEntry(
        id: UniqueKey().toString(),
        timestamp: DateTime.now().millisecondsSinceEpoch,
        moodRating: _selectedMood,
        contentEncrypted: encryptedPayload,
        isSyncedToCloud: false,
      );

      await widget.database.addJournalEntry(entry);
      // Route gratitude through the coordinator (M5) so the
      // `daily_gratitude` quest advances instead of only awarding Sparks.
      await RecoveryActionCoordinator(
        database: widget.database,
        enableQuests: true,
      ).processAction(
        RecoveryAction(
          eventId: 'gratitude_${entry.timestamp}',
          actionType: RecoveryActionType.gratitude,
          createdAtUtcMs: DateTime.now().toUtc().millisecondsSinceEpoch,
          origin: ActionOrigin.localUi,
          proofTier: ProofTier.selfReported,
          redactedMeta: const RedactedActionMeta(intentId: 'daily_gratitude'),
        ),
      );
      // The quest already advanced above; re-read the pet through the
      // notifier (refresh first) so the delta comes from the single owner.
      // Guarded by mounted: if the screen was popped mid-save the quest
      // still advanced, only the toast is skipped — as before.
      if (!mounted) return;
      await ref.read(dashboardDataProvider.notifier).refreshPet();
      final sparksDelta =
          (ref.read(dashboardDataProvider).pet?.sparks ?? 0) - sparksBefore;

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(sparksDelta > 0
                ? 'Gratitude saved · +$sparksDelta Sparks'
                : 'Gratitude saved'),
            backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving entry: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        title: Text('Daily Gratitude', style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
        iconTheme: IconThemeData(color: Theme.of(context).colorScheme.onSurface),
        elevation: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'How are you feeling today?',
                style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              // Wrap, not Row+spaceBetween: five fixed-width mood cells
              // overflowed on a 320dp device at the default text scale.
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                runSpacing: 8,
                children: _moods.map((mood) {
                  final isSelected = _selectedMood == mood.rating;
                  return InkWell(
                    onTap: () {
                      setState(() {
                        _selectedMood = mood.rating;
                      });
                    },
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isSelected ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.surfaceContainer,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isSelected ? Theme.of(context).colorScheme.primary : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      child: Column(
                        children: [
                          SizedBox(
                            height: 24,
                            width: 24,
                            child: CustomPaint(
                              painter: PetMoodGlyphPainter(mood: mood.mood),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            mood.label,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              // onPrimary when selected, not Colors.white:
                              // the selected fill is `primary`, a LIGHT tone
                              // in light mode.
                              color: isSelected
                                  ? Theme.of(context).colorScheme.onPrimary
                                  : Theme.of(context).colorScheme.onSurfaceVariant,
                              fontSize: 12,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 32),
              _buildPromptField(
                controller: _wentWellController,
                label: 'What is one thing that went well today?',
                hint: 'A small victory, a good conversation, a moment of peace...',
              ),
              const SizedBox(height: 24),
              _buildPromptField(
                controller: _personController,
                label: 'Who is someone you are grateful for?',
                hint: 'A sponsor, a friend, a family member...',
              ),
              const SizedBox(height: 24),
              _buildPromptField(
                controller: _assetController,
                label: 'What is a personal strength you relied on?',
                hint: 'Patience, courage, honesty, boundary setting...',
              ),
              const SizedBox(height: 40),
              // Growable, not fixed-height: at 2.0x text scale on a 320dp
              // phone 'Save to Private Vault' wraps to two lines, and the
              // old fixed 56dp box RenderParagraph-overflowed. Pinned by
              // test/theme_matrix_test.dart (real screens beyond the
              // dashboard subset).
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _saveEntry,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Theme.of(context).colorScheme.onPrimary,
                    minimumSize: const Size(double.infinity, 56),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: _isSaving
                      ? CircularProgressIndicator(color: Theme.of(context).colorScheme.onSurface)
                      : const Text(
                          'Save to Private Vault',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPromptField({
    required TextEditingController controller,
    required String label,
    required String hint,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          maxLines: 3,
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 14),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 13),
            fillColor: Theme.of(context).colorScheme.surfaceContainer,
            filled: true,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Theme.of(context).colorScheme.primary, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}
