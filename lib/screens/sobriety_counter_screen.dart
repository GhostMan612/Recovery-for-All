// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:async';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/recovery_pet_service.dart';
import '../services/constellation_service.dart';
import '../services/journal_crypto_service.dart';

import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../database/recovery_database.dart';
import '../widgets/app_primitives.dart';

/// Live sobriety counters with milestone chips. A reset is never shameful —
/// it is a new day one, kept privately on-device.
class SobrietyCounterScreen extends StatefulWidget {
  final RecoveryDatabase database;

  const SobrietyCounterScreen({super.key, required this.database});

  @override
  State<SobrietyCounterScreen> createState() => _SobrietyCounterScreenState();
}

class _Chip {
  final String label;
  final Duration at;
  const _Chip(this.label, this.at);
}

class _SobrietyCounterScreenState extends State<SobrietyCounterScreen> {
  static const List<_Chip> _chips = [
    _Chip('24 Hours', Duration(hours: 24)),
    _Chip('30 Days', Duration(days: 30)),
    _Chip('60 Days', Duration(days: 60)),
    _Chip('90 Days', Duration(days: 90)),
    _Chip('6 Months', Duration(days: 183)),
    _Chip('1 Year', Duration(days: 365)),
    _Chip('2 Years', Duration(days: 730)),
  ];

  static List<(int, String)> _milestonesForLabel(String label) {
    final lower = label.toLowerCase();
    if (lower.contains('alcohol') || lower.contains('drink')) {
      return const [
        (1, 'Blood sugar & hydration begin stabilizing'),
        (3, 'Peak acute withdrawal window passes for mild cases (seek ER if shakes/confusion occur)'),
        (7, 'REM sleep rebounds; liver enzyme stress begins dropping'),
        (14, 'Stomach lining heals; blood pressure trends steadier'),
        (30, 'Liver fat drops measurably; clearer mood regulation'),
        (90, 'Neural receptor sensitivity & focus recover steadily'),
        (180, 'PAWS waves shorten; sustained energy & memory gains'),
        (365, 'Cardiovascular & hepatic risk dramatically lowered'),
      ];
    }
    if (lower.contains('opioid') || lower.contains('fentanyl') || lower.contains('heroin')) {
      return const [
        (1, 'Acute withdrawal starts easing toward stabilization'),
        (3, 'Autonomic storm peaks and begins tapering'),
        (7, 'Appetite, warmth, and baseline sleep begin returning'),
        (14, 'Physical flu-like aches largely resolve'),
        (30, 'Natural endorphin & pain-gating tone starts rebuilding'),
        (90, 'Stress resilience & dopamine drive noticeably stronger'),
        (180, 'PAWS waves become brief and manageable'),
        (365, 'Full-year stability across reward & nervous systems'),
      ];
    }
    if (lower.contains('stimulant') || lower.contains('meth') || lower.contains('cocaine')) {
      return const [
        (1, 'Heart rate & blood pressure settle out of surge'),
        (3, 'Crash exhaustion eases as restorative sleep deepens'),
        (7, 'Acute agitation decreases; steady nutrition helps recovery'),
        (14, 'Sleep architecture normalizes; cravings come in shorter spikes'),
        (30, 'Dopamine transporter density begins visible recovery'),
        (90, 'Motivation, focus, and pleasure in everyday life rebound'),
        (180, 'Cognitive sharpness & emotional steadiness strengthen'),
        (365, 'Sustained neurochemical repair & cardiovascular protection'),
      ];
    }
    if (lower.contains('nicotine') || lower.contains('vape') || lower.contains('smok')) {
      return const [
        (1, 'Carbon monoxide clears; oxygen capacity improves'),
        (3, 'Bronchial tubes relax, taste and smell sharpen'),
        (7, 'Nicotine cleared from bloodstream; cilia reactivate'),
        (14, 'Circulation improves and lung capacity rises up to 30%'),
        (30, 'Cough & sinus congestion ease markedly'),
        (90, 'Lung tissue & immune defenses measurably stronger'),
        (180, 'Stress resilience improves without nicotine spikes'),
        (365, 'Excess coronary heart disease risk cut roughly in half'),
      ];
    }
    if (lower.contains('cannabis') || lower.contains('weed') || lower.contains('thc')) {
      return const [
        (1, 'Alertness clears; stay hydrated if appetite dips'),
        (3, 'Dream recall & REM sleep rebound actively'),
        (7, 'CB1 receptors begin resetting baseline calm'),
        (14, 'Morning clarity improves; irritability eases'),
        (30, 'CB1 receptor density largely restored; working memory sharper'),
        (90, 'Sustained sleep quality and intrinsic motivation'),
        (180, 'Steady emotional baseline across stress cycles'),
        (365, 'One full year of clear-headed daily rhythm'),
      ];
    }
    return const [
      (1, 'First 24 hours: nervous system begins interrupting the cycle'),
      (3, 'Early urgency peaks soften as new routines take hold'),
      (7, 'Sleep and daily structure start stabilizing'),
      (14, 'Urge triggers become more predictable and easier to surf'),
      (30, 'New neural pathways strengthen through daily practice'),
      (90, 'Emotional regulation and stress tolerance deepen'),
      (180, 'Confidence in coping tools endures through hard days'),
      (365, 'Full-year rhythm of steady recovery living'),
    ];
  }

  Timer? _tick;
  // Tick clock: the 1 Hz timer only notifies this notifier, so only the
  // elapsed-time text nodes rebuild — never the whole screen (was M17:
  // `setState(() {})` every second rebuilt the entire list + chips).
  final ValueNotifier<int> _tickMs =
      ValueNotifier<int>(DateTime.now().millisecondsSinceEpoch);
  // Cached per-counter lapse futures: the FutureBuilder in _showDetails used
  // to create a fresh `getCounterLapses` Future on every sheet rebuild,
  // re-firing a Drift query each time. Refresh only on explicit events
  // (a lapse is recorded in _resetCounter).
  final Map<String, Future<List<CounterLapseRow>>> _lapsesByCounter = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final snapshot = await widget.database.watchAllCounters().first;
      await _awardNewMilestones(snapshot);
    });
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) _tickMs.value = DateTime.now().millisecondsSinceEpoch;
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _tickMs.dispose();
    super.dispose();
  }

  /// Cached lapse future for one counter; invalidated in [_resetCounter]
  /// after a lapse is recorded, so the next details sheet re-fetches.
  Future<List<CounterLapseRow>> _lapsesFor(String counterId) =>
      _lapsesByCounter.putIfAbsent(
          counterId, () => widget.database.getCounterLapses(counterId));

  static String _formatElapsed(DateTime start) =>
      _formatElapsedAt(start, DateTime.now());

  static String _formatElapsedAt(DateTime start, DateTime now) {
    final d = now.difference(start);
    if (d.isNegative) return 'Not started';
    final days = d.inDays;
    final hours = d.inHours % 24;
    final minutes = d.inMinutes % 60;
    final seconds = d.inSeconds % 60;
    return '$days days · ${hours}h ${minutes.toString().padLeft(2, '0')}m ${seconds.toString().padLeft(2, '0')}s';
  }

  Future<void> _addCounter() async {
    final controller = TextEditingController();
    final costController = TextEditingController();
    DateTime chosenDate = DateTime.now();
    final label = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialog) => AlertDialog(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
          title: Text('New Counter', style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                autofocus: true,
                style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
                decoration: InputDecoration(
                  hintText: 'e.g. Alcohol, Nicotine, Gaming',
                  hintStyle: TextStyle(color: Theme.of(context).colorScheme.outline),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: costController,
                keyboardType: TextInputType.number,
                style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
                decoration: InputDecoration(
                  hintText: 'Avg daily cost (optional)',
                  hintStyle: TextStyle(color: Theme.of(context).colorScheme.outline),
                  prefixText: r'$ ',
                  prefixStyle: TextStyle(color: Theme.of(context).colorScheme.outline),
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.event_outlined,
                    color: Theme.of(context).colorScheme.primary, size: 20),
                title: Text('Started on',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 13)),
                trailing: Text(
                  '${chosenDate.month}/${chosenDate.day}/${chosenDate.year}',
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 13),
                ),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: dialogContext,
                    initialDate: chosenDate,
                    firstDate: DateTime(2000),
                    lastDate: DateTime.now(),
                  );
                  if (picked != null) setDialog(() => chosenDate = picked);
                },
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
              child: Text('Start', style: TextStyle(color: Theme.of(context).colorScheme.onPrimary)),
            ),
          ],
        ),
      ),
    );
    if (label == null || label.isEmpty) return;
    final dailyCost = double.tryParse(costController.text) ?? 0.0;
    await widget.database.addCounter(
      Counter(
        id: 'counter_${DateTime.now().millisecondsSinceEpoch}',
        label: label,
        startDateTime: chosenDate.millisecondsSinceEpoch,
        isActive: true,
        dailyCost: dailyCost,
      ),
    );
  }

  /// Awards Sparks for milestone chips crossed since last check.
  /// Runs on open — slow crossings get caught the next time the user opens.
  Future<void> _awardNewMilestones(List<Counter> counters) async {
    for (final counter in counters) {
      if (!counter.isActive) continue;
      final prefs = await SharedPreferences.getInstance();
      final key = 'counter_chips_${counter.id}';
      final awarded = (prefs.getStringList(key) ?? <String>[]).toSet();
      final start = DateTime.fromMillisecondsSinceEpoch(counter.startDateTime);
      final elapsed = DateTime.now().difference(start);
      for (final chip in _chips) {
        if (elapsed >= chip.at && !awarded.contains(chip.label)) {
          awarded.add(chip.label);
          await prefs.setStringList(key, awarded.toList());
          await RecoveryPetService.logMilestone(chip.label);
          await ConstellationService.addMilestoneStar(
            widget.database, counter.label, chip.label,
          );
          if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
                content: Text(
                  '${counter.label}: ${chip.label} chip earned — companion celebrates!',
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
                ),
              ),
            );
          }
        }
      }
    }
  }

  Future<void> _resetCounter(Counter counter) async {
    final priorStart = DateTime.fromMillisecondsSinceEpoch(counter.startDateTime);
    final priorDays = DateTime.now().difference(priorStart).inDays.clamp(0, 99999);
    final selectedHalts = <String>{};
    final noteCtrl = TextEditingController();
    const halts = ['Hungry', 'Angry', 'Lonely', 'Tired', 'Stress', 'Peer Pressure'];

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialog) => AlertDialog(
          backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
          title: Text(
            'New Day One for "${counter.label}"?',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Nothing you learned in those $priorDays days is erased — your '
                  'previous run is preserved in Journey History before resetting.',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'What contributed right before? (optional)',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final h in halts)
                      FilterChip(
                        label: Text(h, style: const TextStyle(fontSize: 11)),
                        selected: selectedHalts.contains(h),
                        onSelected: (sel) => setDialog(() {
                          if (sel) {
                            selectedHalts.add(h);
                          } else {
                            selectedHalts.remove(h);
                          }
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  maxLines: 2,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 13,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Private lesson for next time (encrypted)',
                    hintText: 'What will help earlier next time?',
                    hintStyle: TextStyle(
                      color: Theme.of(context).colorScheme.outline,
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(
                'Keep going',
                style: TextStyle(color: Theme.of(context).colorScheme.primary),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(
                'Save & Start Day One',
                style: TextStyle(color: Theme.of(context).colorScheme.onError),
              ),
            ),
          ],
        ),
      ),
    );
    final note = noteCtrl.text.trim();
    noteCtrl.dispose();

    if (confirmed == true) {
      String encryptedNote = '';
      if (note.isNotEmpty) {
        try {
          final existing = await widget.database.getRecentJournals();
          final key = await JournalCryptoService.loadMasterKey(
            hasExistingEntries: existing.isNotEmpty,
          );
          encryptedNote = await JournalCryptoService.encrypt(note, key);
        } catch (_) {}
      }
      final now = DateTime.now();
      await widget.database.addCounterLapse(CounterLapseRow(
        id: 'lapse_${now.millisecondsSinceEpoch}',
        counterId: counter.id,
        label: counter.label,
        priorStartMs: counter.startDateTime,
        lapseMs: now.millisecondsSinceEpoch,
        priorDays: priorDays,
        haltFlagsJson: jsonEncode(selectedHalts.toList()),
        noteEncrypted: encryptedNote,
      ));
      // A new lapse was recorded: drop the cached future so the next
      // details sheet re-fetches instead of showing the stale list.
      _lapsesByCounter.remove(counter.id);
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('counter_chips_${counter.id}');
      } catch (_) {}
      await widget.database.updateCounterAnniversary(counter.id, now);
    }
  }

  void _showDetails(Counter counter) {
    final start = DateTime.fromMillisecondsSinceEpoch(counter.startDateTime);
    final elapsed = DateTime.now().difference(start);
    final milestones = _milestonesForLabel(counter.label);
    showModalBottomSheet<void>(
      showDragHandle: true,
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(counter.label,
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 20,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text('Began: ${start.toLocal().toString().split(' ').first}',
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13)),
              Text('Now: ${_formatElapsed(start)}',
                  style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 14)),
              if (counter.dailyCost > 0) ...[
                const SizedBox(height: 4),
                Text(
                    'Saved: \$${(elapsed.inDays * counter.dailyCost).toStringAsFixed(2)}',
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.tertiary,
                        fontSize: 15,
                        fontWeight: FontWeight.bold)),
              ],
              const SizedBox(height: 14),
              Text('Your Body & Brain Are Healing',
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 14,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              ...milestones.map((milestone) {
                final reached = elapsed.inDays >= milestone.$1;
                // Reached vs unreached was an icon plus a colour, so a screen
                // reader read a flat list with no state at all.
                return Semantics(
                  label: '${milestone.$1} day milestone, ${milestone.$2}, '
                      '${reached ? 'reached' : 'not yet reached'}',
                  // UI/UX 6: the row below repeats the day count and the
                  // milestone text, so without this the label is read twice.
                  excludeSemantics: true,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        ExcludeSemantics(
                          child: Icon(
                            reached ? Icons.check_circle : Icons.radio_button_off,
                            size: 14,
                            color: reached ? Theme.of(context).colorScheme.tertiary : Theme.of(context).colorScheme.outline,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${milestone.$1}d • ${milestone.$2}',
                            style: TextStyle(
                              color: reached
                                  ? Theme.of(context).colorScheme.onSurface
                                  : Theme.of(context).colorScheme.onSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 12),
              FutureBuilder<List<CounterLapseRow>>(
                future: _lapsesFor(counter.id),
                builder: (context, lapseSnap) {
                  final lapses = lapseSnap.data ?? const <CounterLapseRow>[];
                  if (lapses.isEmpty) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Preserved Milestones (${lapses.length} prior chapter${lapses.length == 1 ? '' : 's'})',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        for (final l in lapses.take(3))
                          Text(
                            '• ${l.priorDays} days carried forward (${DateTime.fromMillisecondsSinceEpoch(l.lapseMs).toLocal().toString().split(' ').first})',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.dangerSoft,
                    side: BorderSide(color: Theme.of(context).colorScheme.error.withValues(alpha: 0.5)),
                  ),
                  icon: const Icon(Icons.restart_alt),
                  label: const Text('Start a New Day One'),
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    _resetCounter(counter);
                  },
                ),
              ),
            ],
          ),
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
        title: Text('Counters', style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
      ),
      // Extended FAB, hand-rolled: FloatingActionButton.extended pins its
      // height to 48dp, so at 2.0x text on a 320dp phone its label wraps to
      // two lines inside the fixed height (17px bottom overflow in the
      // test font). This button has no fixed height — it grows to fit the
      // wrapped label instead, keeping the same look at 1.0x.
      floatingActionButton: Material(
        color: Theme.of(context).colorScheme.primary,
        borderRadius: BorderRadius.circular(16),
        elevation: 6,
        child: InkWell(
          onTap: _addCounter,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add,
                    color: Theme.of(context).colorScheme.onPrimary),
                const SizedBox(width: 8),
                Flexible(
                  child: Text('New Counter',
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.onPrimary)),
                ),
              ],
            ),
          ),
        ),
      ),
      body: StreamBuilder<List<Counter>>(
        stream: widget.database.watchAllCounters(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const AppLoadingState(
              message: 'Loading your counters…',
            );
          }

          final counters =
              (snapshot.data ?? const <Counter>[]).where((c) => c.isActive).toList()
                ..sort((a, b) => a.startDateTime.compareTo(b.startDateTime));
          if (counters.isEmpty) {
            // Scrollable, not just centred: at 2.0x text on a 320dp phone
            // the icon + two texts grow past the 512dp body (17px bottom
            // overflow in the test font — the empty state is the first frame
            // the StreamBuilder paints, before the counters stream emits,
            // so the overflow is recorded even though the card replaces it
            // a pump later). A scroll view lets it grow instead of erroring.
            return Center(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.timelapse, size: 56, color: Theme.of(context).colorScheme.outline),
                    const SizedBox(height: 16),
                    Text(
                      'No counters yet.',
                      style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 18),
                    ),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 40),
                      child: Text(
                        'Start one below. Every minute counts, and only you see them.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: counters.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final counter = counters[index];
              final start = DateTime.fromMillisecondsSinceEpoch(counter.startDateTime);
              final elapsed = DateTime.now().difference(start);
              return Material(
                color: Theme.of(context).colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  onTap: () => _showDetails(counter),
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(counter.label,
                                  style: TextStyle(
                                      color: Theme.of(context).colorScheme.onSurface,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w600)),
                            ),
                            Icon(Icons.chevron_right, color: Theme.of(context).colorScheme.outline),
                          ],
                        ),
                        const SizedBox(height: 6),
                        // Only this text node rebuilds on the 1 Hz tick.
                        ValueListenableBuilder<int>(
                          valueListenable: _tickMs,
                          builder: (context, tickMs, _) => Text(
                              _formatElapsedAt(
                                  start,
                                  DateTime.fromMillisecondsSinceEpoch(tickMs)),
                              style: TextStyle(
                                  color: Theme.of(context).colorScheme.primary,
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  fontFeatures: const [FontFeature.tabularFigures()])),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final chip in _chips)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: elapsed >= chip.at
                                      ? Theme.of(context).colorScheme.tertiary.withValues(alpha: 0.18)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: elapsed >= chip.at
                                        ? Theme.of(context).colorScheme.tertiary
                                        : Theme.of(context).colorScheme.outlineVariant,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (elapsed >= chip.at) ...[
                                      Icon(Icons.verified,
                                          size: 12, color: Theme.of(context).colorScheme.tertiary),
                                      const SizedBox(width: 4),
                                    ],
                                    Text(chip.label,
                                        style: TextStyle(
                                            color: elapsed >= chip.at
                                                ? Theme.of(context).colorScheme.tertiary
                                                : Theme.of(context).colorScheme.outline,
                                            fontSize: 12)),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
