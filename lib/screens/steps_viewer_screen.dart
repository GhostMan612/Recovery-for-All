// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/resources/resource_request.dart';
import '../core/resources/resource_router.dart';
import '../database/recovery_database.dart';
import '../features/progression/application/recovery_action_coordinator.dart';
import '../features/progression/domain/recovery_action.dart';
import '../services/encrypted_worksheet_service.dart';
import '../services/recovery_pet_service.dart';
import '../services/sponsor_link_service.dart';

/// The Twelve Steps — reader, guided worksheets, literature links, and
/// sponsor sign-off tracking. Completion feeds pet Sparks and adds a star
/// to the user's constellation.
class StepsViewerScreen extends StatefulWidget {
  final RecoveryDatabase? database;

  const StepsViewerScreen({super.key, this.database});

  @override
  State<StepsViewerScreen> createState() => _StepsViewerScreenState();
}

class _StepData {
  final int number;
  final String title;
  final String text;
  final List<String> worksheetPrompts;
  const _StepData(this.number, this.title, this.text, this.worksheetPrompts);
}

class _StepsViewerScreenState extends State<StepsViewerScreen> {
  static const String _prefsKey = 'steps_completed_v1';
  static const String _worksheetKey = 'steps_worksheets_v1';
  static const String _signoffKey = 'steps_signoffs_v1';

  /// Cap-and-prune (x-m18): the vault keys are fixed-shape (12 steps), but
  /// each step's answer list is user text. Keep the 50 most recent answers
  /// per step so a runaway list cannot grow the blob without bound. The
  /// lists are replaced wholesale per save in practice, so this never fires
  /// on ordinary use.
  static const int _maxAnswersPerStep = 50;

  // The Twelve Steps (Alcoholics Anonymous, 1st ed., public domain).
  static const List<_StepData> _steps = [
    _StepData(1, 'Honesty',
        'We admitted we were powerless over alcohol — that our lives had become unmanageable.',
        ['Where was my life unmanageable?', 'What did powerlessness feel like?', 'What changes when I admit it?']),
    _StepData(2, 'Hope',
        'Came to believe that a Power greater than ourselves could restore us to sanity.',
        ['What does "greater power" mean to me?', 'When have I seen sanity return?', 'What do I hope for?']),
    _StepData(3, 'Faith',
        'Made a decision to turn our will and our lives over to the care of God as we understood Him.',
        ['What am I turning over?', 'What am I afraid to let go of?', 'What does "care" look like day to day?']),
    _StepData(4, 'Courage',
        'Made a searching and fearless moral inventory of ourselves.',
        ['Resentments I am holding:', 'My part in each:', 'My strengths I overlook:']),
    _StepData(5, 'Integrity',
        'Admitted to God, to ourselves, and to another human being the exact nature of our wrongs.',
        ['Who will I share my inventory with?', 'What feels hardest to say out loud?', 'How might I feel after?']),
    _StepData(6, 'Willingness',
        'Were entirely ready to have God remove all these defects of character.',
        ['Which defect am I most ready to release?', 'What has it cost me?', 'What replaces it?']),
    _StepData(7, 'Humility',
        'Humbly asked Him to remove our shortcomings.',
        ['What does humility ask of me?', 'Where does pride still run?', 'A prayer or intention:']),
    _StepData(8, 'Brotherly Love',
        'Made a list of all persons we had harmed, and became willing to make amends to them all.',
        ['Names on my list:', 'The harm in each case:', 'Am I willing — honestly?']),
    _StepData(9, 'Justice',
        'Made direct amends to such people wherever possible, except when to do so would injure them or others.',
        ['Amends I can make directly:', 'Amends I must NOT make (and why):', 'What I will say:']),
    _StepData(10, 'Perseverance',
        'Continued to take personal inventory and when we were wrong promptly admitted it.',
        ['Today\'s inventory:', 'Where was I wrong recently?', 'How did I admit it?']),
    _StepData(11, 'Spirituality',
        'Sought through prayer and meditation to improve our conscious contact with God as we understood Him, praying only for knowledge of His will for us and the power to carry that out.',
        ['My practice:', 'What I am asking for:', 'What I heard / felt:']),
    _StepData(12, 'Service',
        'Having had a spiritual awakening as the result of these steps, we tried to carry this message to alcoholics, and to practice these principles in all our affairs.',
        ['How has my life changed?', 'Who can I carry this message to?', 'Where do I practice principles daily?']),
  ];

  Set<int> _completed = {};
  Map<String, List<String>> _worksheets = {};
  Set<int> _signoffs = {};
  Map<int, String> _bundles = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final vault = await EncryptedWorksheetService.loadStepsData(widget.database);
    if (!mounted) return;
    setState(() {
      _completed = Set<int>.from(vault.completedSteps);
      _worksheets = Map<String, List<String>>.from(vault.worksheets);
      _signoffs = Set<int>.from(vault.signoffs);
      _bundles = Map<int, String>.from(vault.bundles);
    });
  }

  Future<void> _persistVault() async {
    final data = StepsVaultData(
      completedSteps: _completed,
      worksheets: _worksheets,
      signoffs: _signoffs,
      bundles: _bundles,
    );
    if (widget.database != null) {
      await EncryptedWorksheetService.saveStepsData(widget.database, data);
      return;
    }
    final prefs = SharedPreferencesAsync();
    await prefs.setString(_prefsKey, jsonEncode(_completed.toList()));
    final cappedWorksheets = _worksheets.map(
      (k, v) => MapEntry(
        k,
        v.length > _maxAnswersPerStep
            ? v.sublist(v.length - _maxAnswersPerStep)
            : v,
      ),
    );
    await prefs.setString(_worksheetKey, jsonEncode(cappedWorksheets));
    await prefs.setString(_signoffKey, jsonEncode(_signoffs.toList()));
    await prefs.setString(
      'step_bundles_v1',
      jsonEncode(_bundles.map((k, v) => MapEntry(k.toString(), v))),
    );
  }

  Future<void> _toggleWorked(int number) async {
    final wasDone = _completed.contains(number);
    setState(() {
      if (!_completed.add(number)) _completed.remove(number);
    });
    await _persistVault();

    if (!wasDone) {
      final db = widget.database;
      int gainedSparks = RecoveryPetService.sparksStar;
      if (db != null) {
        final step = _steps.firstWhere((s) => s.number == number);
        final angle = number * (3.141592653589793 / 6);
        await db.addConstellationPoint(
          ConstellationPoint(
            id: 'step_$number',
            title: 'Step $number: ${step.title}',
            category: 'step_work',
            timestamp: DateTime.now().millisecondsSinceEpoch,
            positionX: 0.5 + 0.35 * cos(angle),
            positionY: 0.5 + 0.35 * sin(angle),
          ),
        );
        final res = await RecoveryActionCoordinator(
          database: db,
          enableQuests: true,
        ).processAction(
          RecoveryAction(
            eventId: 'step_worked_$number',
            actionType: RecoveryActionType.checkIn,
            createdAtUtcMs: DateTime.now().millisecondsSinceEpoch,
            origin: ActionOrigin.localUi,
            proofTier: ProofTier.selfReported,
            redactedMeta: RedactedActionMeta(intentId: 'step_worked_$number'),
          ),
        );
        gainedSparks = res.sparksAwarded;
      } else {
        await RecoveryPetService.logStar('Step $number — worked');
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
            content: Text(
              gainedSparks > 0
                  ? 'Step $number worked · star added to your constellation · +$gainedSparks Sparks'
                  : 'Step $number worked · milestone recorded',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
            ),
          ),
        );
      }
    }
  }

  Future<List<String>> _worksheetFor(int number) async {
    return _worksheets['$number'] ?? const ['', '', ''];
  }

  Future<void> _saveWorksheet(int number, List<String> answers) async {
    _worksheets['$number'] = answers;
    await _persistVault();
    int gainedSparks = RecoveryPetService.sparksWorksheet;
    final db = widget.database;
    if (db != null) {
      final dayKey = DateTime.now().toIso8601String().substring(0, 10);
      final res = await RecoveryActionCoordinator(
        database: db,
        enableQuests: true,
      ).processAction(
        RecoveryAction(
          eventId: 'step_ws_${number}_$dayKey',
          actionType: RecoveryActionType.journal,
          createdAtUtcMs: DateTime.now().millisecondsSinceEpoch,
          origin: ActionOrigin.localUi,
          proofTier: ProofTier.selfReported,
          redactedMeta: RedactedActionMeta(intentId: 'step_worksheet_$number'),
        ),
      );
      gainedSparks = res.sparksAwarded;
    } else {
      await RecoveryPetService.logWorksheet(number);
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
          content: Text(
            gainedSparks > 0
                ? 'Worksheet encrypted · +$gainedSparks Sparks'
                : 'Worksheet encrypted on-device',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          ),
        ),
      );
    }
  }

  Future<String> _bundleFor(int number) async {
    final step = _steps.firstWhere((s) => s.number == number);
    final answers = await _worksheetFor(number);
    return jsonEncode({
      'v': 1,
      'step': number,
      'title': step.title,
      'text': step.text,
      'answers': answers,
      'ts': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<void> _copyForSponsor(int number) async {
    final bundle = await _bundleFor(number);
    _bundles[number] = bundle;
    await _persistVault();
    final step = _steps.firstWhere((s) => s.number == number);
    final readable = StringBuffer()
      ..writeln('RC-BUNDLE')
      ..writeln('Step $number — ${step.title}')
      ..writeln(step.text)
      ..writeln('');
    final answers = await _worksheetFor(number);
    for (var i = 0; i < step.worksheetPrompts.length; i++) {
      readable.writeln(step.worksheetPrompts[i]);
      readable.writeln(answers.length > i && answers[i].isNotEmpty ? answers[i] : '(in bundle)');
      readable.writeln('');
    }
    readable.writeln(payloadMarker(bundle));
    readable.writeln('RC-END');
    await Clipboard.setData(ClipboardData(text: readable.toString()));

    // Copying a bundle is an explicit, local-only action. The legacy relay
    // has no trusted sponsor delivery or end-to-end encryption, so do not
    // attempt a network write or imply that a sponsor received anything.
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        content: Text(
          'Bundle copied. Send it to your sponsor yourself and redeem their signed code here.',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
        ),
      ),
    );
  }

  static String payloadMarker(String bundle) =>
      '[RC-PAYLOAD]$bundle[/RC-PAYLOAD]';

  Future<void> _redeemSignOff(int number) async {
    final controller = TextEditingController();
    final raw = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        title: Text('Redeem sign-off', style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
                'Paste the RC-SIGNOFF code your sponsor sent back.',
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              maxLines: 4,
              autofocus: true,
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 11),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('Cancel', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.primary),
            onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
            child: Text('Verify', style: TextStyle(color: Theme.of(context).colorScheme.onPrimary)),
          ),
        ],
      ),
    );
    if (raw == null || raw.isEmpty) return;
    final start = raw.indexOf('RC-SIGNOFF');
    final end = raw.indexOf('RC-END');
    final codeBlock = (start >= 0 && end > start)
        ? raw.substring(start + 10, end).trim()
        : raw.trim();
    final confirmation = SignedConfirmation.tryDecode(codeBlock);
    final bundle = _bundles[number];
    if (confirmation == null || bundle == null ||
        confirmation.stepNumber != number) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('That code did not match this step\'s bundle.')),
      );
      return;
    }
    final sponsor = await SponsorLinkService.registeredSponsor();
    final hasKey = sponsor != null && sponsor.publicKeyB64.isNotEmpty;
    final ok = await SponsorLinkService.verifyConfirmation(confirmation, bundle);
    if (!ok) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(hasKey
            // Verify now fails closed when no key is on file, so this branch
            // needs to distinguish "cannot verify" from "did not verify" —
            // otherwise every code-only pairing reads as a forged signature.
            ? 'Signature check failed — ask your sponsor to re-sign.'
            : 'No sponsor public key on file, so this signature cannot be '
                'verified. Ask your sponsor to re-share their key.'),
      ));
      return;
    }
    await SponsorLinkService.recordSignOff(
      stepNumber: number,
      contentHashB64: confirmation.contentHashB64,
      signatureB64: confirmation.signatureB64,
    );
    if (!mounted) return;
    setState(() => _signoffs.add(number));
    await _persistVault();
    final db = widget.database;
    int gainedSparks = RecoveryPetService.sparksSignOff;
    if (db != null) {
      final res = await RecoveryActionCoordinator(
        database: db,
        enableQuests: true,
      ).processAction(
        RecoveryAction(
          eventId: 'step_signoff_$number',
          actionType: RecoveryActionType.meetingPeerAttestation,
          createdAtUtcMs: DateTime.now().millisecondsSinceEpoch,
          origin: ActionOrigin.localUi,
          proofTier: ProofTier.cryptographicallyAttested,
          redactedMeta: RedactedActionMeta(intentId: 'step_signoff_$number'),
        ),
      );
      gainedSparks = res.sparksAwarded;
    } else {
      await RecoveryPetService.logSignOff(number);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        content: Text(
          'Step $number sponsor-verified · +$gainedSparks Sparks',
          style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        iconTheme: IconThemeData(color: Theme.of(context).colorScheme.onSurface),
        title: Text('The Twelve Steps', style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
      ),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _steps.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final step = _steps[index];
          final done = _completed.contains(step.number);
          final signed = _signoffs.contains(step.number);
          return Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainer,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: signed
                    ? Theme.of(context).colorScheme.tertiary.withValues(alpha: 0.6)
                    : done
                        ? Theme.of(context).colorScheme.tertiary.withValues(alpha: 0.35)
                        : Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            child: Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                iconColor: Theme.of(context).colorScheme.primary,
                collapsedIconColor: Theme.of(context).colorScheme.onSurfaceVariant,
                title: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: signed
                            ? Theme.of(context).colorScheme.tertiary
                            : done
                                ? Theme.of(context).colorScheme.tertiary.withValues(alpha: 0.5)
                                : Theme.of(context).colorScheme.primary.withValues(alpha: 0.15),
                      ),
                      child: Text(
                        '${step.number}',
                        style: TextStyle(
                          // onTertiary when the badge is filled, not
                          // Colors.white: the filled fill is
                          // `colorScheme.tertiary`, which is a LIGHT tone in
                          // light mode — white numerals were invisible there.
                          // The unfilled branch keeps `primary` on a 15%-alpha
                          // primary tint, which is already correct.
                          color: done || signed
                              ? Theme.of(context).colorScheme.onTertiary
                              : Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(step.title,
                          style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 16)),
                    ),
                    if (signed)
                      Icon(Icons.verified, size: 18, color: Theme.of(context).colorScheme.tertiary),
                  ],
                ),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    // P25 (x-m13): step prose is selectable on desktop/web.
                    child: SelectionArea(
                      child: Text(
                        step.text,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface, fontSize: 15, height: 1.5)),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Divider(color: Theme.of(context).colorScheme.outlineVariant),
                        Text('Worksheet',
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.primary,
                                fontSize: 13,
                                fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        _WorksheetFields(
                          stepNumber: step.number,
                          prompts: step.worksheetPrompts,
                          loadAnswers: _worksheetFor,
                          onSave: (answers) => _saveWorksheet(step.number, answers),
                        ),
                        Divider(color: Theme.of(context).colorScheme.outlineVariant),
                        Semantics(
                          button: true,
                          label:
                              'Read official AA Step ${step.number} chapter as PDF',
                          excludeSemantics: true,
                          onTap: () => ResourceRouter.open(
                            context,
                            ResourceRequest.aaStep(step.number),
                          ),
                          child: SizedBox(
                            width: double.infinity,
                            child: TextButton.icon(
                              style: TextButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                                alignment: Alignment.centerLeft,
                              ),
                              onPressed: () => ResourceRouter.open(
                                context,
                                ResourceRequest.aaStep(step.number),
                              ),
                              icon: Icon(
                                Icons.picture_as_pdf_outlined,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                              label: Text(
                                'Read Step ${step.number} — AA chapter (PDF)',
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.primary,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: TextButton.icon(
                                onPressed: () => _toggleWorked(step.number),
                                icon: Icon(
                                    done ? Icons.check_box : Icons.check_box_outline_blank,
                                    size: 18,
                                    color: done ? Theme.of(context).colorScheme.tertiary : Theme.of(context).colorScheme.primary),
                                label: Text(done ? 'Worked' : 'Mark worked',
                                    style: TextStyle(
                                        color: done
                                            ? Theme.of(context).colorScheme.tertiary
                                            : Theme.of(context).colorScheme.primary,
                                        fontSize: 13)),
                              ),
                            ),
                            Expanded(
                              child: TextButton.icon(
                                onPressed: () => _copyForSponsor(step.number),
                                icon: Icon(Icons.copy_all_outlined,
                                    size: 16, color: Theme.of(context).colorScheme.onSurfaceVariant),
                                label: Text('Copy bundle',
                                    style: TextStyle(
                                        color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                              ),
                            ),
                          ],
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Padding(
                            padding: const EdgeInsets.only(right: 12, bottom: 10),
                            child: TextButton.icon(
                              onPressed: () => _redeemSignOff(step.number),
                              icon: Icon(
                                signed ? Icons.verified : Icons.verified_outlined,
                                size: 18,
                                color: signed ? Theme.of(context).colorScheme.tertiary : Theme.of(context).colorScheme.onSurfaceVariant,
                              ),
                              label: Text(
                                  signed
                                      ? 'Sponsor verified'
                                      : 'Redeem sign-off',
                                  style: TextStyle(
                                      color: signed
                                          ? Theme.of(context).colorScheme.tertiary
                                          : Theme.of(context).colorScheme.onSurfaceVariant,
                                      fontSize: 13)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _WorksheetFields extends StatefulWidget {
  final int stepNumber;
  final List<String> prompts;
  final Future<List<String>> Function(int) loadAnswers;
  final void Function(List<String>) onSave;

  const _WorksheetFields({
    required this.stepNumber,
    required this.prompts,
    required this.loadAnswers,
    required this.onSave,
  });

  @override
  State<_WorksheetFields> createState() => _WorksheetFieldsState();
}

class _WorksheetFieldsState extends State<_WorksheetFields> {
  final List<TextEditingController> _controllers = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final answers = await widget.loadAnswers(widget.stepNumber);
    if (!mounted) return;
    for (var i = 0; i < widget.prompts.length; i++) {
      _controllers.add(TextEditingController(
          text: answers.length > i ? answers[i] : ''));
    }
    setState(() => _loaded = true);
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    widget.onSave(_controllers.map((c) => c.text.trim()).toList());
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: Center(
            child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2))),
      );
    }
    // P25 (x-m14): Ctrl+S saves the worksheet from any of its fields.
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): _save,
      },
      child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < widget.prompts.length; i++) ...[
          Text(widget.prompts[i],
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 12,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          TextField(
            controller: _controllers[i],
            maxLines: 3,
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 13),
            decoration: InputDecoration(
              filled: true,
              fillColor: Theme.of(context).colorScheme.surface,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: Theme.of(context).colorScheme.primary),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: _save,
            icon: Icon(Icons.save_outlined,
                size: 16, color: Theme.of(context).colorScheme.primary),
            label: Text('Save worksheet',
                style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 13)),
          ),
        ),
      ],
      ),
    );
  }
}
