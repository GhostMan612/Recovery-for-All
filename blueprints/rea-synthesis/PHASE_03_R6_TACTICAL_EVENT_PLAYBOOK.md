# Phase 3 Blueprint — Rainbow Six 60-Second Tactical Event Playbook

**REA Sources:** `D:\rea\tom clancy's rainbow six` (1998) (`.brf` Situation Briefing -> `.pln` Pre-Committed Waypoints & `GO-ALPHA` / `GO-BRAVO` / `GO-CHARLIE` Trigger Contingency Codes, `Constants.txt` extraction safety margins)
**Difficulty:** Medium · **Estimated Files:** 2 created + 3 modified + 1 new test file · **Schema Change:** None (AES-256-GCM in SQLCipher `EncryptedWorksheets`, Drift v16)

---

## 1. Architectural Goal

Red Storm's original *Rainbow Six* solved a real human-factors problem: under sudden stress, complex improvisation fails — calm preparation before entering the room with **pre-committed GO-codes and a clear exit path** wins.

In addiction recovery ("Playing the Tape Forward" + Behavioral Rehearsal), high-risk real-world events (open-bar weddings, Friday paychecks, tense family dinners, lonely weekends) trigger automatic urges if no concrete boundary is pre-decided. This phase builds an offline, **AES-256-GCM encrypted Tactical Event Playbook** with:
1. **Situation Briefing:** Event name + context summary + Pocket Kit checklist (sparkling water, cash limit, safe ride/keys).
2. **Three Pre-Committed GO-Codes:**
   - **GO-ALPHA (Early Signal):** Internal HALT/body cue -> 1-tap `Start 3-Min Urge Surf`.
   - **GO-BRAVO (Social Pressure):** Exact trigger moment -> pre-written 1-sentence **Refusal Script** (no over-explaining).
   - **GO-CHARLIE (Hard Extraction):** Red-line threshold -> pre-committed exit call / **1-Tap SOS Hub**.
3. **Zero Plaintext Leak:** Stored in SQLCipher `EncryptedWorksheets` (`id: 'tactical_playbooks_v1'`, `category: 'tactical_playbook'`) via `EncryptedWorksheetService` — never plaintext `SharedPreferences`!

---

## 2. File Manifest

| Action | Path | Notes |
|---|---|---|
| Create | `lib/features/playbook/domain/tactical_playbook.dart` | Model + JSON + 4 clinical starter templates |
| Edit | `lib/services/encrypted_worksheet_service.dart` | Add `loadTacticalPlaybooks` & `saveTacticalPlaybooks` |
| Create | `lib/screens/tactical_playbook_screen.dart` | Briefing builder + Live GO-Code card (`320dp @ 2.0x` safe) |
| Edit | `lib/screens/relapse_plan_screen.dart` | Add top banner entry button to `TacticalPlaybookScreen` |
| Edit | `lib/widgets/sos_hub_sheet.dart` | Add `Event Playbook` quick-chip in the SOS bottom wrap |
| Create | `test/rea_phase3_tactical_playbook_test.dart` | AES-256-GCM encryption + round-trip + widget overflow tests |

---

## 3. Complete Implementation Specifications

### 3.1 `lib/features/playbook/domain/tactical_playbook.dart`

```dart
// lib/features/playbook/domain/tactical_playbook.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter/foundation.dart';

/// Pre-committed high-risk situation briefing & GO-Code contingency plan
/// adapted from tactical pre-planning architecture into offline SUD care.
@immutable
class TacticalPlaybook {
  final String id;
  final String eventName;
  final String situationBriefing;
  final List<String> pocketKit;
  final String goAlphaSignal;
  final String goAlphaAction;
  final String goBravoTrigger;
  final String goBravoScript;
  final String goCharlieThreshold;
  final String goCharlieExitPlan;
  final bool isPinnedActive;
  final int updatedAtMs;

  const TacticalPlaybook({
    required this.id,
    required this.eventName,
    required this.situationBriefing,
    this.pocketKit = const [],
    required this.goAlphaSignal,
    required this.goAlphaAction,
    required this.goBravoTrigger,
    required this.goBravoScript,
    required this.goCharlieThreshold,
    required this.goCharlieExitPlan,
    this.isPinnedActive = false,
    this.updatedAtMs = 0,
  });

  TacticalPlaybook copyWith({
    String? id,
    String? eventName,
    String? situationBriefing,
    List<String>? pocketKit,
    String? goAlphaSignal,
    String? goAlphaAction,
    String? goBravoTrigger,
    String? goBravoScript,
    String? goCharlieThreshold,
    String? goCharlieExitPlan,
    bool? isPinnedActive,
    int? updatedAtMs,
  }) {
    return TacticalPlaybook(
      id: id ?? this.id,
      eventName: eventName ?? this.eventName,
      situationBriefing: situationBriefing ?? this.situationBriefing,
      pocketKit: pocketKit ?? this.pocketKit,
      goAlphaSignal: goAlphaSignal ?? this.goAlphaSignal,
      goAlphaAction: goAlphaAction ?? this.goAlphaAction,
      goBravoTrigger: goBravoTrigger ?? this.goBravoTrigger,
      goBravoScript: goBravoScript ?? this.goBravoScript,
      goCharlieThreshold: goCharlieThreshold ?? this.goCharlieThreshold,
      goCharlieExitPlan: goCharlieExitPlan ?? this.goCharlieExitPlan,
      isPinnedActive: isPinnedActive ?? this.isPinnedActive,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'eventName': eventName,
        'situationBriefing': situationBriefing,
        'pocketKit': pocketKit,
        'goAlphaSignal': goAlphaSignal,
        'goAlphaAction': goAlphaAction,
        'goBravoTrigger': goBravoTrigger,
        'goBravoScript': goBravoScript,
        'goCharlieThreshold': goCharlieThreshold,
        'goCharlieExitPlan': goCharlieExitPlan,
        'isPinnedActive': isPinnedActive,
        'updatedAtMs': updatedAtMs,
      };

  factory TacticalPlaybook.fromJson(Map<String, dynamic> json) {
    return TacticalPlaybook(
      id: (json['id'] as String?) ?? 'playbook_custom',
      eventName: (json['eventName'] as String?) ?? '',
      situationBriefing: (json['situationBriefing'] as String?) ?? '',
      pocketKit: (json['pocketKit'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      goAlphaSignal: (json['goAlphaSignal'] as String?) ?? '',
      goAlphaAction: (json['goAlphaAction'] as String?) ?? '',
      goBravoTrigger: (json['goBravoTrigger'] as String?) ?? '',
      goBravoScript: (json['goBravoScript'] as String?) ?? '',
      goCharlieThreshold: (json['goCharlieThreshold'] as String?) ?? '',
      goCharlieExitPlan: (json['goCharlieExitPlan'] as String?) ?? '',
      isPinnedActive: json['isPinnedActive'] as bool? ?? false,
      updatedAtMs: (json['updatedAtMs'] as num?)?.toInt() ?? 0,
    );
  }

  /// Four pre-built recovery contingency templates ready in 1 tap.
  static const List<TacticalPlaybook> starterTemplates = [
    TacticalPlaybook(
      id: 'tpl_social_event',
      eventName: 'Celebration / Open Bar Event',
      situationBriefing:
          'Loud social venue where alcohol or substances are handed out freely.',
      pocketKit: [
        'Independent ride / car keys in my pocket',
        'Sparkling water with lime already in hand',
        'Safe support contact on speed-dial',
      ],
      goAlphaSignal: 'Scanning the bar or romanticizing '
          'just one drink.',
      goAlphaAction: 'Step to restroom or fresh air for 3 minutes & Urge Surf.',
      goBravoTrigger: 'Someone insists "Come on, have just one with us."',
      goBravoScript: '"I\'m sticking with soda tonight — great to see you!"',
      goCharlieThreshold: 'Craving stays above 7/10 for 10+ minutes.',
      goCharlieExitPlan:
          'Leave without long goodbyes, drive home or call Sponsor immediately.',
    ),
    TacticalPlaybook(
      id: 'tpl_payday_friday',
      eventName: 'Payday Friday Commute',
      situationBriefing:
          'Direct deposit clears after an exhausting week along an old route.',
      pocketKit: [
        'Groceries ordered / dinner prepped before 4 PM',
        'Excess cash left at home; card lock/transfer ready',
        'Podcast or trusted friend on phone for drive home',
      ],
      goAlphaSignal: 'Feeling resentful that "I earned an escape tonight."',
      goAlphaAction: 'Eat a real meal first (HALT check) and run Urge Surf.',
      goBravoTrigger: 'Mind urges "Just pull over at the old spot for snacks."',
      goBravoScript: '"Take the lit bypass street straight home — no detours."',
      goCharlieThreshold: 'Hands shaking or strong tunnel vision to buy/use.',
      goCharlieExitPlan:
          'Call Sponsor/peer while driving straight to safe meeting or home.',
    ),
    TacticalPlaybook(
      id: 'tpl_family_tension',
      eventName: 'Difficult Family Conversation',
      situationBriefing:
          'Old grievances or blame tend to spike shame and urge to numb out.',
      pocketKit: [
        'Clear time cap (90 minutes max)',
        'Own transportation parked unblocked on street',
        'Reminder card: someone else\'s anger is not my relapse ticket',
      ],
      goAlphaSignal: 'Chest tightness, jaw clenching, or urge to snap back.',
      goAlphaAction: 'Excuse yourself for cold water on wrists + 5 slow breaths.',
      goBravoTrigger: 'Conversation turns circular or personal attacks start.',
      goBravoScript:
          '"I care about us, so I\'m pausing this talk for tonight so we stay respectful."',
      goCharlieThreshold: 'Escalation keeps spiking after two boundary pauses.',
      goCharlieExitPlan: 'Pick up coat, depart calmly, log grounding in car.',
    ),
    TacticalPlaybook(
      id: 'tpl_lonely_weekend',
      eventName: 'Unstructured Lonely Weekend',
      situationBriefing:
          'Long silent evening with zero plans where boredom feels heavy.',
      pocketKit: [
        'Two scheduled anchors (meeting + daytime walk)',
        'Warm food & clean sheets ready early',
        'Phone charged in living room overnight',
      ],
      goAlphaSignal: 'Refreshing old contacts or scrolling aimlessly past 9 PM.',
      goAlphaAction: 'Open Daily Scenarios or Lantern Walk + hot tea reset.',
      goBravoTrigger: 'An acquaintance texts "Bored? Come slide through."',
      goBravoScript:
          '"Thanks for checking in, turning in early tonight — catch you later."',
      goCharlieThreshold: 'Strong isolation spiral lasting over 30 minutes.',
      goCharlieExitPlan:
          'Join an online meeting from Community tab or call Sponsor.',
    ),
  ];
}
```

### 3.2 Edit `lib/services/encrypted_worksheet_service.dart`

1. Import `TacticalPlaybook` at the top of `lib/services/encrypted_worksheet_service.dart`:
   ```dart
   import '../features/playbook/domain/tactical_playbook.dart';
   ```
2. Add constant inside `EncryptedWorksheetService`:
   ```dart
   static const String tacticalPlaybooksRecordId = 'tactical_playbooks_v1';
   ```
3. Add two methods at the bottom of `EncryptedWorksheetService` (before the closing `}`):
   ```dart
   /// Loads AES-256-GCM encrypted Tactical Event Playbooks from SQLCipher
   /// [EncryptedWorksheets]. Never stores playbook text in plaintext prefs.
   static Future<List<TacticalPlaybook>> loadTacticalPlaybooks(
     RecoveryDatabase db, {
     Uint8List? overrideKey,
   }) async {
     final row = await db.getEncryptedWorksheet(tacticalPlaybooksRecordId);
     if (row == null) return const [];
     final plain = await _decryptPayload(
       db,
       row.payloadEncrypted,
       overrideKey: overrideKey,
     );
     if (plain == null || plain.isEmpty) return const [];
     try {
       final list = jsonDecode(plain) as List<dynamic>;
       return list
           .map((e) => TacticalPlaybook.fromJson(e as Map<String, dynamic>))
           .toList();
     } catch (_) {
       return const [];
     }
   }

   /// Saves encrypted Tactical Event Playbooks into SQLCipher
   /// [EncryptedWorksheets].
   static Future<void> saveTacticalPlaybooks(
     RecoveryDatabase db,
     List<TacticalPlaybook> playbooks, {
     Uint8List? overrideKey,
   }) async {
     final nowMs = DateTime.now().millisecondsSinceEpoch;
     final stamped = playbooks
         .map((p) => p.updatedAtMs == 0 ? p.copyWith(updatedAtMs: nowMs) : p)
         .toList();
     final encrypted = await _encryptPayload(
       db,
       jsonEncode(stamped.map((p) => p.toJson()).toList()),
       overrideKey: overrideKey,
     );
     await db.upsertEncryptedWorksheet(EncryptedWorksheetRow(
       id: tacticalPlaybooksRecordId,
       category: 'tactical_playbook',
       completed: stamped.isNotEmpty,
       updatedAtMs: nowMs,
       payloadEncrypted: encrypted,
       signOffJson: null,
     ));
   }
   ```

### 3.3 `lib/screens/tactical_playbook_screen.dart`

```dart
// lib/screens/tactical_playbook_screen.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'package:flutter/material.dart';

import '../core/motion/app_motion.dart';
import '../database/recovery_database.dart';
import '../features/playbook/domain/tactical_playbook.dart';
import '../features/progression/application/recovery_action_coordinator.dart';
import '../features/progression/domain/recovery_action.dart';
import '../services/encrypted_worksheet_service.dart';
import '../services/feedback_service.dart';
import '../widgets/app_primitives.dart';
import '../widgets/sos_hub_sheet.dart';
import 'craving_urge_screen.dart';

/// Encrypted 60-Second High-Risk Situation Playbook with pre-committed
/// GO-ALPHA / GO-BRAVO / GO-CHARLIE contingency triggers.
class TacticalPlaybookScreen extends StatefulWidget {
  final RecoveryDatabase database;

  const TacticalPlaybookScreen({
    super.key,
    required this.database,
  });

  @override
  State<TacticalPlaybookScreen> createState() => _TacticalPlaybookScreenState();
}

class _TacticalPlaybookScreenState extends State<TacticalPlaybookScreen> {
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _briefingCtrl = TextEditingController();
  final TextEditingController _kitCtrl = TextEditingController();
  final TextEditingController _alphaSignalCtrl = TextEditingController();
  final TextEditingController _alphaActionCtrl = TextEditingController();
  final TextEditingController _bravoTriggerCtrl = TextEditingController();
  final TextEditingController _bravoScriptCtrl = TextEditingController();
  final TextEditingController _charlieThresholdCtrl = TextEditingController();
  final TextEditingController _charlieExitCtrl = TextEditingController();

  List<TacticalPlaybook> _saved = const [];
  String _editingId = 'playbook_${DateTime.now().millisecondsSinceEpoch}';
  bool _loading = true;
  bool _saving = false;
  bool _liveBriefingMode = false;

  @override
  void initState() {
    super.initState();
    _loadPlaybooks();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _briefingCtrl.dispose();
    _kitCtrl.dispose();
    _alphaSignalCtrl.dispose();
    _alphaActionCtrl.dispose();
    _bravoTriggerCtrl.dispose();
    _bravoScriptCtrl.dispose();
    _charlieThresholdCtrl.dispose();
    _charlieExitCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPlaybooks() async {
    try {
      final list = await EncryptedWorksheetService.loadTacticalPlaybooks(
        widget.database,
      );
      if (!mounted) return;
      setState(() {
        _saved = list;
        _loading = false;
      });
      if (list.isNotEmpty) {
        _populateFromPlaybook(list.first);
      } else {
        _applyTemplate(TacticalPlaybook.starterTemplates.first);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      _applyTemplate(TacticalPlaybook.starterTemplates.first);
    }
  }

  void _populateFromPlaybook(TacticalPlaybook p) {
    _editingId = p.id;
    _nameCtrl.text = p.eventName;
    _briefingCtrl.text = p.situationBriefing;
    _kitCtrl.text = p.pocketKit.join('\n');
    _alphaSignalCtrl.text = p.goAlphaSignal;
    _alphaActionCtrl.text = p.goAlphaAction;
    _bravoTriggerCtrl.text = p.goBravoTrigger;
    _bravoScriptCtrl.text = p.goBravoScript;
    _charlieThresholdCtrl.text = p.goCharlieThreshold;
    _charlieExitCtrl.text = p.goCharlieExitPlan;
  }

  void _applyTemplate(TacticalPlaybook template) {
    setState(() {
      _editingId = template.id;
      _populateFromPlaybook(template);
    });
  }

  TacticalPlaybook _buildDraft() {
    final kit = _kitCtrl.text
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    return TacticalPlaybook(
      id: _editingId,
      eventName: _nameCtrl.text.trim().isEmpty
          ? 'Custom Event Playbook'
          : _nameCtrl.text.trim(),
      situationBriefing: _briefingCtrl.text.trim(),
      pocketKit: kit,
      goAlphaSignal: _alphaSignalCtrl.text.trim(),
      goAlphaAction: _alphaActionCtrl.text.trim(),
      goBravoTrigger: _bravoTriggerCtrl.text.trim(),
      goBravoScript: _bravoScriptCtrl.text.trim(),
      goCharlieThreshold: _charlieThresholdCtrl.text.trim(),
      goCharlieExitPlan: _charlieExitCtrl.text.trim(),
      isPinnedActive: true,
      updatedAtMs: DateTime.now().millisecondsSinceEpoch,
    );
  }

  Future<void> _savePlaybook() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final draft = _buildDraft();
      final next = [
        draft,
        ..._saved
            .where((p) => p.id != draft.id)
            .map((p) => p.copyWith(isPinnedActive: false)),
      ];
      await EncryptedWorksheetService.saveTacticalPlaybooks(
        widget.database,
        next,
      );

      final todayKey = DateTime.now().toIso8601String().substring(0, 10);
      final reward = await RecoveryActionCoordinator(
        database: widget.database,
        enableQuests: true,
      ).processAction(
        RecoveryAction(
          eventId: 'tactical_playbook_$todayKey',
          actionType: RecoveryActionType.checkIn,
          createdAtUtcMs: DateTime.now().millisecondsSinceEpoch,
          origin: ActionOrigin.localUi,
          proofTier: ProofTier.selfReported,
          redactedMeta: const RedactedActionMeta(intentId: 'tactical_playbook'),
        ),
      );

      if (!mounted) return;
      await FeedbackService.reward();
      if (!mounted) return;
      setState(() {
        _saved = next;
        _saving = false;
        _liveBriefingMode = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
          content: Text(
            reward.xpAwarded > 0
                ? 'Playbook encrypted · +${reward.sparksAwarded} Sparks · +${reward.xpAwarded} XP'
                : 'Playbook encrypted on this device.',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not encrypt playbook: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        backgroundColor: scheme.surfaceContainer,
        iconTheme: IconThemeData(color: scheme.onSurface),
        title: Text(
          'Tactical Event Playbook',
          style: TextStyle(color: scheme.onSurface),
        ),
        actions: [
          IconButton(
            tooltip: _liveBriefingMode ? 'Edit Playbook' : 'Live GO-Code View',
            icon: Icon(
              _liveBriefingMode
                  ? Icons.edit_outlined
                  : Icons.play_circle_outline,
            ),
            onPressed: () {
              setState(() => _liveBriefingMode = !_liveBriefingMode);
            },
          ),
        ],
      ),
      body: _loading
          ? const AppScreenLoader(
              message: 'Decrypting event playbooks…',
              skeletonCount: 2,
            )
          : AnimatedSwitcher(
              duration: AppMotion.duration(context, AppMotion.normal),
              child: _liveBriefingMode
                  ? _buildLiveExecutionView(context)
                  : _buildPlannerView(context),
            ),
    );
  }

  Widget _buildLiveExecutionView(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final draft = _buildDraft();
    return ListView(
      key: const ValueKey('playbook_live'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'ACTIVE BRIEFING',
                style: TextStyle(
                  color: scheme.primary,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                draft.eventName,
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (draft.situationBriefing.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  draft.situationBriefing,
                  style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
                ),
              ],
              if (draft.pocketKit.isNotEmpty) ...[
                const SizedBox(height: 10),
                for (final item in draft.pocketKit)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.check_circle_outline,
                            size: 16, color: scheme.tertiary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            item,
                            style: TextStyle(
                                color: scheme.onSurface, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        _GoCodeActionCard(
          codeLabel: 'GO-ALPHA · EARLY SIGNAL',
          accent: scheme.tertiary,
          signal: draft.goAlphaSignal,
          actionText: draft.goAlphaAction,
          buttonLabel: 'Open 3-Min Urge Surf',
          buttonIcon: Icons.waves,
          onPressed: () {
            Navigator.push(
              context,
              AppMotion.pageRoute(
                context,
                builder: (_) => CravingUrgeScreen(database: widget.database),
              ),
            );
          },
        ),
        const SizedBox(height: 10),
        _GoCodeActionCard(
          codeLabel: 'GO-BRAVO · BOUNDARY SCRIPT',
          accent: scheme.primary,
          signal: draft.goBravoTrigger,
          actionText: draft.goBravoScript,
          buttonLabel: 'Copy / Rehearse Refusal',
          buttonIcon: Icons.record_voice_over_outlined,
          onPressed: () async {
            await FeedbackService.selection();
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                backgroundColor: scheme.surfaceContainer,
                content: Text(
                  'Say cleanly: ${draft.goBravoScript}',
                  style: TextStyle(color: scheme.onSurface),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 10),
        _GoCodeActionCard(
          codeLabel: 'GO-CHARLIE · IMMEDIATE EXTRACTION',
          accent: scheme.error,
          signal: draft.goCharlieThreshold,
          actionText: draft.goCharlieExitPlan,
          buttonLabel: 'Trigger SOS / Call Support',
          buttonIcon: Icons.emergency_outlined,
          onPressed: () {
            SosHubSheet.show(context, database: widget.database);
          },
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: OutlinedButton.icon(
            onPressed: () => setState(() => _liveBriefingMode = false),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit Briefing or Pick Another Template'),
          ),
        ),
      ],
    );
  }

  Widget _buildPlannerView(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      key: const ValueKey('playbook_edit'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        AppCard(
          child: Row(
            children: [
              Icon(Icons.lock_outline, color: scheme.primary, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Pre-decide your exit before stress hits. Playbooks stay SQLCipher + AES-256-GCM encrypted on this device.',
                  style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Quick Templates',
          style: TextStyle(
            color: scheme.onSurface,
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final tpl in TacticalPlaybook.starterTemplates)
              ActionChip(
                label: Text(tpl.eventName, style: const TextStyle(fontSize: 12)),
                onPressed: () => _applyTemplate(tpl),
              ),
          ],
        ),
        const SizedBox(height: 14),
        _PlaybookField(
          label: 'Event Name',
          controller: _nameCtrl,
          maxLines: 1,
        ),
        _PlaybookField(
          label: 'Situation Briefing',
          controller: _briefingCtrl,
          maxLines: 2,
        ),
        _PlaybookField(
          label: 'Pocket Kit (one item per line)',
          controller: _kitCtrl,
          maxLines: 3,
        ),
        _PlaybookField(
          label: 'GO-ALPHA Signal (Early Warning)',
          controller: _alphaSignalCtrl,
          maxLines: 2,
        ),
        _PlaybookField(
          label: 'GO-ALPHA Grounding Action',
          controller: _alphaActionCtrl,
          maxLines: 2,
        ),
        _PlaybookField(
          label: 'GO-BRAVO Trigger (Social Pressure)',
          controller: _bravoTriggerCtrl,
          maxLines: 2,
        ),
        _PlaybookField(
          label: 'GO-BRAVO Word-for-Word Refusal Script',
          controller: _bravoScriptCtrl,
          maxLines: 2,
        ),
        _PlaybookField(
          label: 'GO-CHARLIE Red-Line Threshold',
          controller: _charlieThresholdCtrl,
          maxLines: 2,
        ),
        _PlaybookField(
          label: 'GO-CHARLIE Immediate Exit Plan',
          controller: _charlieExitCtrl,
          maxLines: 2,
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: scheme.primary,
              foregroundColor: scheme.onPrimary,
            ),
            onPressed: _saving ? null : _savePlaybook,
            icon: const Icon(Icons.shield_outlined),
            label: Text(
              _saving
                  ? 'Encrypting Playbook…'
                  : 'Encrypt & Activate Live Briefing',
            ),
          ),
        ),
      ],
    );
  }
}

class _PlaybookField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final int maxLines;

  const _PlaybookField({
    required this.label,
    required this.controller,
    required this.maxLines,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          TextField(
            controller: controller,
            maxLines: maxLines,
            style: TextStyle(color: scheme.onSurface, fontSize: 13),
            decoration: InputDecoration(
              filled: true,
              fillColor: scheme.surfaceContainer,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: scheme.outlineVariant),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: scheme.outlineVariant),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GoCodeActionCard extends StatelessWidget {
  final String codeLabel;
  final Color accent;
  final String signal;
  final String actionText;
  final String buttonLabel;
  final IconData buttonIcon;
  final VoidCallback onPressed;

  const _GoCodeActionCard({
    required this.codeLabel,
    required this.accent,
    required this.signal,
    required this.actionText,
    required this.buttonLabel,
    required this.buttonIcon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            codeLabel,
            style: TextStyle(
              color: accent,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          ),
          if (signal.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Watch for: $signal',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            actionText,
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 48),
                foregroundColor: accent,
                side: BorderSide(color: accent),
              ),
              onPressed: onPressed,
              icon: Icon(buttonIcon, size: 18),
              label: Text(buttonLabel),
            ),
          ),
        ],
      ),
    );
  }
}
```

### 3.4 Wiring into `relapse_plan_screen.dart` & `sos_hub_sheet.dart`

1. In `lib/screens/relapse_plan_screen.dart`:
   - Add import:
     ```dart
     import 'tactical_playbook_screen.dart';
     ```
   - Right after the encryption info `Container` and `const SizedBox(height: 16),` in the `ListView`, insert:
     ```dart
     SizedBox(
       width: double.infinity,
       height: 48,
       child: OutlinedButton.icon(
         icon: const Icon(Icons.assignment_turned_in_outlined),
         label: const Text('60-Second Event Playbook (GO-Codes)'),
         onPressed: () => Navigator.push(
           context,
           MaterialPageRoute(
             builder: (_) => TacticalPlaybookScreen(database: widget.database),
           ),
         ),
       ),
     ),
     const SizedBox(height: 16),
     ```
2. In `lib/widgets/sos_hub_sheet.dart`:
   - Add import:
     ```dart
     import '../screens/tactical_playbook_screen.dart';
     ```
   - Inside the bottom `Wrap` alongside `Safety Plan`, add:
     ```dart
     OutlinedButton.icon(
       onPressed: () {
         Navigator.pop(context);
         Navigator.push(
           context,
           MaterialPageRoute(
             builder: (_) => TacticalPlaybookScreen(database: database),
           ),
         );
       },
       icon: const Icon(Icons.assignment_turned_in_outlined, size: 18),
       label: const Text('Event Playbook'),
     ),
     ```

### 3.5 `test/rea_phase3_tactical_playbook_test.dart`

```dart
// test/rea_phase3_tactical_playbook_test.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:recovery_for_all/database/recovery_database.dart';
import 'package:recovery_for_all/features/playbook/domain/tactical_playbook.dart';
import 'package:recovery_for_all/screens/tactical_playbook_screen.dart';
import 'package:recovery_for_all/services/encrypted_worksheet_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late RecoveryDatabase db;
  late Uint8List key;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    db = RecoveryDatabase.forTesting(NativeDatabase.memory());
    key = Uint8List.fromList(List<int>.generate(32, (i) => (i * 3) % 251));
  });

  tearDown(() async {
    await db.close();
  });

  test('encrypts tactical playbooks in SQLCipher without storing plaintext',
      () async {
    final original = TacticalPlaybook.starterTemplates.first.copyWith(
      id: 'wedding_secret_test',
      eventName: 'Sister Wedding Saturday Night',
      goBravoScript: 'Sparkling water only please!',
    );

    await EncryptedWorksheetService.saveTacticalPlaybooks(
      db,
      [original],
      overrideKey: key,
    );

    final row = await db.getEncryptedWorksheet(
      EncryptedWorksheetService.tacticalPlaybooksRecordId,
    );
    expect(row, isNotNull);
    expect(row!.payloadEncrypted.startsWith('ENC2_'), isTrue);
    expect(row.payloadEncrypted.contains('Sister Wedding'), isFalse);

    final loaded = await EncryptedWorksheetService.loadTacticalPlaybooks(
      db,
      overrideKey: key,
    );
    expect(loaded.length, 1);
    expect(loaded.first.eventName, 'Sister Wedding Saturday Night');
    expect(loaded.first.goBravoScript, 'Sparkling water only please!');
  });

  for (final scale in <double>[1.0, 2.0]) {
    testWidgets('TacticalPlaybookScreen renders without overflow at ${scale}x',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: const Size(320, 640),
              textScaler: TextScaler.linear(scale),
            ),
            child: TacticalPlaybookScreen(database: db),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Tactical Event Playbook'), findsOneWidget);
    });
  }
}
```
