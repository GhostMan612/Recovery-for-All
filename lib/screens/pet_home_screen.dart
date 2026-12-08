// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/dashboard_providers.dart';
import '../database/recovery_database.dart';
import '../services/feedback_service.dart';
import '../services/pet_cosmetic_catalog.dart';
import '../features/progression/application/metaprogression_service.dart';
import '../features/quests/application/quest_progressor.dart';
import '../features/quests/data/quest_catalog.dart';
import '../features/quests/domain/quest_growth.dart';
import '../features/quests/domain/quest_instance.dart';
import '../features/quests/domain/quest_streak.dart';
import '../features/quests/ui/quest_tree.dart';
import '../services/recovery_pet_service.dart';
import '../widgets/app_primitives.dart';
import '../widgets/avatar_painter.dart';
import '../widgets/avatar_visual_layer.dart';
import '../widgets/cosmetic_icon_painter.dart';
import '../widgets/recovery_pet_card.dart';
import '../widgets/themed_background.dart';
import 'avatar_dresser_screen.dart';
import 'memory_wall_screen.dart';
import 'pet_trials_screen.dart';
import 'story_vignette_screen.dart';

/// Full companion view: stats, equipped cosmetics, and the care activity log.
///
/// Phase 9 slice C: this became the Companion destination, a persistent tab.
/// It is a `ConsumerWidget` on purpose. It previously kept its own
/// `RecoveryPet? _pet` and called `RecoveryPetService.ensureHatched()`
/// independently of `dashboardDataProvider`, which holds a second snapshot of
/// the same row. Two live copies meant a check-in on the Path tab would not
/// appear here. Reading the notifier makes the dashboard the single owner.
class PetHomeScreen extends ConsumerStatefulWidget {
  final RecoveryDatabase database;

  const PetHomeScreen({super.key, required this.database});

  @override
  ConsumerState<PetHomeScreen> createState() => _PetHomeScreenState();
}

class _PetHomeScreenState extends ConsumerState<PetHomeScreen> {
  /// Phase 9 slice C: the dashboard notifier is the single owner of the pet.
  /// This screen previously held its own `RecoveryPet? _pet` and called
  /// `ensureHatched()` independently, so a check-in on the Path tab did not
  /// appear here. Reading the notifier makes the duplicate impossible.
  RecoveryPet? get _pet => ref.watch(dashboardDataProvider).pet;

  /// Futures created once in initState (Track 4 minor: all three
  /// `FutureBuilder`s below created a fresh future — a prefs/Drift read each
  /// — on every build, and the metaprogression one re-fired on every stream
  /// event too, being nested inside a `StreamBuilder`). Re-created only on
  /// explicit events: returning from a sub-screen via [_load], or a quest
  /// action via [_refreshQuests]. Rebuilds never re-fire them.
  late Future<({String id, String title, bool done})> _todayQuestFuture;
  late Future<MetaprogressionSnapshot> _metaprogressionFuture;
  late Future<List<QuestInstance>> _activeQuestsFuture;

  /// Quest streak backing the growth-tree card below the pet stats. Same
  /// lifetime rules as the other cached futures: created once in
  /// initState, re-created only on explicit refresh events.
  late Future<QuestStreak> _streakFuture;

  /// One `QuestProgressor` for the screen's lifetime (Track 4 minor: a new
  /// one was allocated per build at the quests `FutureBuilder`, and again on
  /// every quest-button tap). It holds only the database and a stateless
  /// coordinator, so sharing one instance changes no behaviour.
  late final QuestProgressor _questProgressor;

  void _setPet(RecoveryPet pet) {
    if (!mounted) return;
    unawaited(ref.read(dashboardDataProvider.notifier).setPet(pet));
  }

  static const Map<String, String> _eventLabels = {
    'check_in': 'Daily check-in',
    'journal': 'Journal entry',
    'gratitude': 'Gratitude',
    'grounding': 'Grounding practice',
    'walk': 'Took a walk',
    'reward': 'Care action',
    // The fellowship handshake wrote a `fellowship_sync` event from day one and
    // it matched nothing here, so it surfaced as the catch-all "Care action" —
    // a peer connection presented as a generic care tap. `xp_fellowship_sync`
    // is the spelling XpEngineService now writes; both are listed because the
    // older event is already in existing users' databases.
    'fellowship_sync': 'Fellowship handshake',
    'xp_fellowship_sync': 'Fellowship handshake',
  };

  @override
  void initState() {
    super.initState();
    // The dashboard notifier loads the pet on first watch, so there is no
    // second `ensureHatched()` call here any more.
    _questProgressor = QuestProgressor(database: widget.database);
    _todayQuestFuture = RecoveryPetService.todayQuest();
    _metaprogressionFuture =
        MetaprogressionService.loadSnapshot(widget.database);
    _activeQuestsFuture = _questProgressor.getActiveQuests();
    _streakFuture = _questProgressor.getQuestStreak();
    _maybeShowCardTip();
  }

  /// Re-creates the cached futures after an explicit refresh event (returning
  /// from a sub-screen, where quests/metaprogression may have changed).
  void _refreshCachedFutures() {
    if (!mounted) return;
    setState(() {
      _todayQuestFuture = RecoveryPetService.todayQuest();
      _metaprogressionFuture =
          MetaprogressionService.loadSnapshot(widget.database);
      _activeQuestsFuture = _questProgressor.getActiveQuests();
      _streakFuture = _questProgressor.getQuestStreak();
    });
  }

  /// Re-creates only the quests future, after a quest action on this screen
  /// (complete-via-alternative / skip) changed which quest is active. The
  /// streak future refreshes with it: completing a quest advances the
  /// streak day, which is what the growth-tree card shows.
  void _refreshQuests() {
    if (!mounted) return;
    setState(() {
      _activeQuestsFuture = _questProgressor.getActiveQuests();
      _streakFuture = _questProgressor.getQuestStreak();
    });
  }

  /// One-shot coach-mark (checklist §12.1).
  Future<void> _maybeShowCardTip() async {
    final prefs = SharedPreferencesAsync();
    if (await prefs.getBool('seen_pet_card_tip') ?? false) return;
    await prefs.setBool('seen_pet_card_tip', true);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        duration: Duration(seconds: 4),
        content: Text(
            'Care actions earn Sparks · walks and meetings always pay in '
            'full · your companion rests, never starves.')));
  }

  Future<void> _load() async {
    if (!mounted) return;
    await ref.read(dashboardDataProvider.notifier).refreshPet();
    _refreshCachedFutures();
  }

  Future<void> _adoptSpecies(PetSpecies species) async {
    final before = _pet?.sparks ?? 0;
    final updated = await RecoveryPetService.adoptSpecies(species.id);
    if (!mounted) return;
    FeedbackService.petHatch();
    _setPet(updated);
    final spent = before - updated.sparks;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        content: Text(
          spent > 0
              ? 'Welcome, ${updated.name} the ${species.label} · −$spent Sparks'
              : 'Welcome, ${updated.name} the ${species.label}',
        ),
      ),
    );
  }

  void _openDresser() async {
    final pet = _pet;
    if (pet == null) return;
    final updated = await Navigator.push<RecoveryPet>(
      context,
      MaterialPageRoute(
        builder: (context) => AvatarDresserScreen(initialPet: pet),
      ),
    );
    if (updated != null) {
      _setPet(updated);
    } else {
      _load();
    }
  }

  /// Share pet card as image via share_plus (alias-only, C1–C5 compliant).
  Future<void> _sharePetCard(RecoveryPet pet) async {
    final key = GlobalKey();
    if (!mounted) return;
    
    final overlayEntry = OverlayEntry(
      builder: (context) => Positioned(
        top: 0,
        left: 0,
        child: RepaintBoundary(
          key: key,
          child: Material(
            color: Colors.transparent,
            child: RecoveryPetCard(
              pet: pet,
              onCheckIn: null,
              onWalk: null,
              onOpen: null,
            ),
          ),
        ),
      ),
    );
    
    Overlay.of(context).insert(overlayEntry);
    await Future.delayed(const Duration(milliseconds: 100));
    
    try {
      final renderObject = key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (renderObject == null) throw Exception('Could not find render object');
      
      final image = await renderObject.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) throw Exception('Failed to capture image');
      
      final tempDir = await getTemporaryDirectory();
      final file = File(p.join(tempDir.path, 'pet_card_${DateTime.now().millisecondsSinceEpoch}.png'));
      // P8 (x-m19): flush so the PNG bytes reach disk before share_plus
      // reads the file — without it a share started immediately after
      // the write could read a partial file.
      await file.writeAsBytes(byteData.buffer.asUint8List(), flush: true);
      
      // Use SharePlus instance (not deprecated Share.shareXFiles)
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          text: 'Meet ${pet.name}! ✦${pet.sparks} Sparks · ${pet.bond}% Bond · ${pet.mood.label}',
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to share: $e'), backgroundColor: Theme.of(context).colorScheme.surfaceContainer),
        );
      }
    } finally {
      overlayEntry.remove();
    }
  }

  /// Memory-wall copy (P2.3): the pet_events ledger retold in the
  /// companion's voice. Read-only — nothing new persisted.
  String _memoryLine(PetEventRow e) {
    final t = e.eventType;
    if (t.startsWith('milestone_')) {
      return 'Kin remembers your ${t.substring(10)} chip.';
    }
    if (t.startsWith('signoff_step')) {
      return 'Kin remembers step ${t.substring(12)} signed off.';
    }
    if (t.startsWith('worksheet_step')) {
      return 'Kin remembers step ${t.substring(14)} worked through.';
    }
    if (t.startsWith('worksheet_')) {
      return 'Kin remembers a worksheet faced honestly.';
    }
    switch (t) {
      case 'battle_win':
        return 'Kin remembers a Trial won.';
      case 'battle_learned':
        return 'Kin remembers learning something the hard way.';
      case 'goal_complete':
        return 'Kin remembers a weekly goal finished.';
      case 'star':
        return 'Kin remembers a star added to your sky.';
      case 'meeting':
        return 'Kin remembers a room you walked into.';
      case 'walk':
        return 'Kin remembers moving together.';
      case 'wellness':
        return 'Kin remembers the wellness wheel checked.';
    }
    return _eventLabels[t] ?? 'Kin remembers a moment of care.';
  }

  Widget _statBar(String label, double fraction, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
            Text('${(fraction * 100).round()}',
                style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.bold)),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: fraction.clamp(0.0, 1.0),
            minHeight: 6,
            backgroundColor: Theme.of(context).colorScheme.outlineVariant,
            color: color,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final pet = _pet;
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
        iconTheme: IconThemeData(color: Theme.of(context).colorScheme.onSurface),
        title: Text('Companion', style: TextStyle(color: Theme.of(context).colorScheme.onSurface)),
        actions: [
          IconButton(
            tooltip: 'View Memory Wall',
            icon: Icon(Icons.auto_awesome_outlined, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7)),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => MemoryWallScreen(database: widget.database),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Share Pet Card',
            icon: Icon(Icons.share_outlined, color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7)),
            onPressed: pet == null ? null : () => _sharePetCard(pet),
          ),
        ],
      ),
      body: pet == null
          ? const AppScreenLoader(
              message: 'Waking your companion…',
              skeletonCount: 2,
            )
          : ThemedBackground(
              atmosphere: BackgroundAtmosphere.subtle,
              enableKenBurns: false,
              scrimOpacity: 0.86,
              safeArea: false,
              child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Center(
                  child: Column(
                    children: [
                      AvatarVisualLayer(pet: pet, size: 160, showAura: true),
                      const SizedBox(height: 12),
                      Text(pet.name,
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontSize: 24,
                              fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      // Painted mood face beside the words, never a font glyph.
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            height: 14,
                            width: 14,
                            child: CustomPaint(
                              painter: PetMoodGlyphPainter(
                                mood: pet.mood,
                                resting: pet.isResting,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            pet.isResting
                                ? 'Resting · here when you are'
                                : pet.mood.label,
                            style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurfaceVariant,
                                fontSize: 13),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      _statBar('Energy', pet.energy / 100.0, Theme.of(context).colorScheme.tertiary),
                      const SizedBox(height: 10),
                      _statBar('Bond', pet.bond / 100.0, Theme.of(context).colorScheme.primary),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.auto_awesome,
                              size: 18, color: Theme.of(context).colorScheme.primary),
                          const SizedBox(width: 6),
                          Text('${pet.sparks} Sparks',
                              style: TextStyle(
                                  color: Theme.of(context).colorScheme.primary,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Theme.of(context).colorScheme.onPrimary,
                    ),
                    onPressed: _openDresser,
                    icon: const Icon(Icons.checkroom_outlined),
                    label: const Text('Open Dresser',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
                      foregroundColor: Theme.of(context).colorScheme.primary,
                      side: BorderSide(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.4)),
                    ),
                    icon: const Icon(Icons.shield_outlined),
                    label: const Text('Trials of the Path',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (context) => const PetTrialsScreen()),
                    ).then((_) => _load()),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.auto_stories_outlined),
                    label: const Text('Interactive Resilience Vignettes'),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const StoryVignetteScreen(),
                      ),
                    ).then((_) => _load()),
                  ),
                ),
                const SizedBox(height: 20),
                // Growth tree (REA clean-room): the quest streak as a
                // deterministic tree that grows with the run. A quest
                // visual, not an SOS surface.
                FutureBuilder<QuestStreak>(
                  future: _streakFuture,
                  builder: (context, snapshot) {
                    final streak = snapshot.data;
                    if (streak == null) return const SizedBox.shrink();
                    return QuestGrowthCard(
                      streakDays: streak.currentStreak(),
                      seed: QuestGrowth.seedForPet(
                        petId: pet.id,
                        createdAtMs: pet.createdAt,
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                // Daily gentle quest (P3.1): an invitation, never a chore.
                FutureBuilder<({String id, String title, bool done})>(
                  future: _todayQuestFuture,
                  builder: (context, snapshot) {
                    final quest = snapshot.data;
                    if (quest == null) return const SizedBox.shrink();
                    return Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surfaceContainer.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.25)),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            quest.done
                                ? Icons.check_circle_outline
                                : Icons.wb_twilight_outlined,
                            color: quest.done
                                ? Theme.of(context).colorScheme.tertiary
                                : Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  // The ternary this replaced was
                                  // `quest.done ? quest.title : quest.title` —
                                  // identical branches, a leftover from a
                                  // locked/unlocked title feature that no
                                  // longer exists. Simplifying it is the point:
                                  // a branch that cannot differ is a branch
                                  // nobody reviews.
                                  quest.title,
                                  style: TextStyle(
                                      // onSurface, not Colors.white: the quest
                                      // card is `surfaceContainer` at 70%,
                                      // near-white in light mode.
                                      color: quest.done
                                          ? Theme.of(context)
                                              .colorScheme
                                              .onSurfaceVariant
                                          : Theme.of(context).colorScheme.onSurface,
                                      fontSize: 13,
                                      decoration: quest.done
                                          ? TextDecoration.lineThrough
                                          : null),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  quest.done
                                      ? 'Done for today — that is all it asked.'
                                      : 'Today\'s gentle invitation · +10 Sparks',
                                  style: TextStyle(
                                      color: quest.done
                                          ? Theme.of(context).colorScheme.onSurfaceVariant
                                          : Theme.of(context).colorScheme.primary,
                                      fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 20),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Species',
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 16,
                          fontWeight: FontWeight.w600)),
                ),
                const SizedBox(height: 4),
                Text(
                  'Adopting a new style keeps every stat, spark, and memory.',
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 128,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: PetSpeciesCatalog.all.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, index) {
                      final species = PetSpeciesCatalog.all[index];
                      final active = pet.speciesId == species.id;
                      final status =
                          RecoveryPetService.speciesStatus(pet, species.id);
                      final affordable = status == OutfitUnlockStatus.available;
                      // Spelled out rather than the '✦' codepoint, and
                      // 'Bond 3000%' is corrected: the field is already a
                      // percentage, so multiplying by 100 was wrong.
                      final costLabel = active
                          ? 'Active'
                          : status == OutfitUnlockStatus.alreadyOwned
                              ? 'Adopt · free'
                              : status == OutfitUnlockStatus.available
                                  ? 'Adopt · ${species.unlockSparks} Sparks'
                                  : status == OutfitUnlockStatus.bondTooLow
                                      ? 'Needs ${(species.unlockBond * 100).round()}% bond'
                                      : '${species.unlockSparks} Sparks needed';
                      return Semantics(
                        // The unlock cost was a bare '✦' codepoint and the
                        // locked/active state was conveyed only by onTap being
                        // null, which announces as a live button that does
                        // nothing.
                        button: true,
                        enabled: affordable,
                        label: '${species.label}. $costLabel',
                        // excludeSemantics without this re-announces the two
                        // Texts below, so TalkBack read the card twice. Safe
                        // here because the only interactive descendant is the
                        // InkWell, whose onTap is repeated below. (Do NOT do
                        // this to CompanionSection — it holds real buttons.)
                        excludeSemantics: true,
                        onTap: affordable ? () => _adoptSpecies(species) : null,
                        child: InkWell(
                          onTap: affordable ? () => _adoptSpecies(species) : null,
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            width: 132,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surfaceContainer,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                              color: active ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.outlineVariant,
                              width: active ? 2 : 1,
                            ),
                          ),
                          // mainAxisSize.min + Flexible on the unbounded-text child. This Column
                            // lives in a hard SizedBox(height: 128); at 2.0x
                            // text scale 'Needs 75% bond' wrapped to two lines
                            // and the sum was ~196px, so RenderFlex overflowed
                            // every time — invisible at 1.0x, which is why the
                            // 3x2x4x3 scale matrix stayed green (L14).
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Flexible(
                                  child: ExcludeSemantics(
                                    // Vector portrait, not `species.emoji`.
                                    //
                                    // A tester filed this explicitly: the
                                    // companion avatars need custom art, not
                                    // emoji glyphs. The composite avatar was
                                    // already painted by `AvatarPainter`, but
                                    // the picker showed a system emoji — which
                                    // looks different on every device, carries
                                    // no species silhouette, and is exactly what
                                    // a low-end or reduce-motion build is least
                                    // able to render.
                                    //
                                    // `SpeciesPortraitPainter` reuses
                                    // AvatarPainter's own species palettes and
                                    // shapes, so a thumbnail cannot drift from
                                    // the creature the user actually gets.
                                    child: CustomPaint(
                                      painter:
                                          SpeciesPortraitPainter(speciesId: species.id),
                                      size: const Size(44, 44),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(species.label,
                                    textAlign: TextAlign.center,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        color: Theme.of(context).colorScheme.onSurface,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600)),
                                const SizedBox(height: 4),
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      costLabel,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: active
                                            ? Theme.of(context).colorScheme.primary
                                            : affordable
                                                ? Theme.of(context).colorScheme.tertiary
                                                : Theme.of(context).colorScheme.onSurfaceVariant,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 20),
                _buildMetaprogressionSection(pet),
                const SizedBox(height: 20),
                Align(
                alignment: Alignment.centerLeft,
                child: Text('Wearing Today',
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 16,
                          fontWeight: FontWeight.w600)),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final category in CosmeticCategory.values)
                      if (pet.equippedSlots[category.name] != null)
                        Builder(builder: (context) {
                          final item = PetCosmeticCatalog.byId(
                              pet.equippedSlots[category.name]!);
                          if (item == null) return const SizedBox.shrink();
                          return Container(
                            padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surfaceContainer.withValues(alpha: 0.7),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
                            ),
                            // The icon carries the item's identity and the text
                            // carries its name: previously the name was prefixed
                            // with a system emoji from the catalogue, so this row
                            // depended on a font the device may not have.
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  height: 16,
                                  width: 16,
                                  child: CustomPaint(
                                    painter: CosmeticIconPainter(
                                      itemId: item.id,
                                      item: item,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(item.label,
                                    style: TextStyle(
                                        color: Theme.of(context).colorScheme.onSurface,
                                        fontSize: 12)),
                              ],
                            ),
                          );
                        }),
                  ],
                ),
                const SizedBox(height: 20),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Kin remembers',
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 16,
                          fontWeight: FontWeight.w600)),
                ),
                const SizedBox(height: 8),
                StreamBuilder<List<PetEventRow>>(
                  stream: widget.database
                      .watchPetEvents(RecoveryPetService.defaultPetId),
                  builder: (context, snapshot) {
                    final events = (snapshot.data ?? const <PetEventRow>[])
                        .take(50)
                        .toList();
                    if (events.isEmpty) {
                      return Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surfaceContainer.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'Check in, journal, ground, or take a walk — '
                          'memories will gather here.',
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13),
                        ),
                      );
                    }
                    return Column(
                      children: [
                        for (final event in events)
                          Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surfaceContainer.withValues(alpha: 0.7),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(_memoryLine(event),
                                      style: TextStyle(
                                          color: Theme.of(context).colorScheme.onSurface,
                                          fontSize: 13)),
                                ),
                                if (event.sparksDelta > 0)
                                  Text('+${event.sparksDelta} ✦',
                                      style: TextStyle(
                                          color: Theme.of(context).colorScheme.primary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold)),
                              ],
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 24),
              ],
            ),
            ),
    );
  }

  Widget _buildMetaprogressionSection(RecoveryPet pet) {
    final scheme = Theme.of(context).colorScheme;
    final rank = MetaprogressionService.rankForLevel(pet.pathLevelComputed);
    final affinity = MetaprogressionService.affinityForSpecies(pet.speciesId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Mastery Rank + Species Affinity
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: scheme.surfaceContainer.withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.auto_awesome, color: scheme.primary, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${rank.title} · Lv ${pet.pathLevelComputed}',
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => _showRenamePetDialog(pet),
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Rename'),
                  ),
                ],
              ),
              Text(
                rank.subtitle,
                style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Row(
                  children: [
                    Icon(Icons.shield_moon_outlined,
                        color: scheme.tertiary, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Species Passive: ${affinity.title}',
                            style: TextStyle(
                              color: scheme.onSurface,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            affinity.bonusText,
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        // Non-punitive Weekly Progress Arc + Earned Recovery Relics
        StreamBuilder<MetaprogressionStateRow?>(
          stream: widget.database.watchMetaprogressionState(),
          builder: (context, _) {
            return FutureBuilder<MetaprogressionSnapshot>(
              future: _metaprogressionFuture,
              builder: (context, snapAsync) {
                final snap = snapAsync.data;
                if (snap == null) return const SizedBox.shrink();
                final arc = snap.weeklyArc;
                final unlocked = snap.unlockedRelicIds.toSet();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainer.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Weekly Progress Arc',
                                style: TextStyle(
                                  color: scheme.onSurface,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                '${arc.actionCount} / ${WeeklyArcProgress.goldTarget} actions',
                                style: TextStyle(
                                  color: scheme.primary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          LinearProgressIndicator(
                            value: (arc.actionCount / WeeklyArcProgress.goldTarget)
                                .clamp(0.0, 1.0),
                            minHeight: 7,
                            borderRadius: BorderRadius.circular(4),
                            backgroundColor: scheme.outlineVariant,
                            color: scheme.tertiary,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Every Monday starts gently — zero broken streaks. '
                            'Milestones at 3, 5, and 7 practices (${arc.activeDays.length} active days this week).',
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Recovery Relics (${unlocked.length}/${MetaprogressionService.allRelics.length})',
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final relic in MetaprogressionService.allRelics)
                          Builder(builder: (context) {
                            final earned = unlocked.contains(relic.id);
                            return Container(
                              width: 156,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: earned
                                    ? scheme.surfaceContainer
                                    : scheme.surface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: earned
                                      ? scheme.primary.withValues(alpha: 0.45)
                                      : scheme.outlineVariant,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        relic.icon,
                                        size: 16,
                                        color: earned
                                            ? scheme.primary
                                            : scheme.outline,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          relic.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: earned
                                                ? scheme.onSurface
                                                : scheme.outline,
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    earned ? relic.bonusSummary : relic.criteria,
                                    style: TextStyle(
                                      color: scheme.onSurfaceVariant,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                      ],
                    ),
                  ],
                );
              },
            );
          },
        ),
        const SizedBox(height: 16),
        FutureBuilder<List<QuestInstance>>(
          future: _activeQuestsFuture,
          builder: (context, snapshot) {
            final quests = snapshot.data ?? const <QuestInstance>[];
            if (quests.isEmpty) return const SizedBox.shrink();
            final quest = quests.first;
            final def = QuestCatalog.getDefinition(quest.definitionId);
            final title = def?.title ?? 'Daily Practice';
            final intent = def?.intent ?? 'Take one steady step today.';
            final isDone = quest.isCompleted;
            final isSkipped = quest.isSkipped;
            return Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: scheme.surfaceContainer.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isDone
                      ? scheme.tertiary.withValues(alpha: 0.5)
                      : scheme.outlineVariant,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        isDone ? Icons.flag : Icons.flag_outlined,
                        size: 18,
                        color: isDone ? scheme.tertiary : scheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Daily Quest: $title',
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        isDone
                            ? 'Complete'
                            : isSkipped
                                ? 'Skipped'
                                : '${quest.currentProgress}/${quest.targetCount}',
                        style: TextStyle(
                          color: isDone ? scheme.tertiary : scheme.primary,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    intent,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                  if (!isDone && !isSkipped) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (def != null &&
                            def.alternativeAccommodations.isNotEmpty)
                          OutlinedButton.icon(
                            onPressed: () async {
                              await _questProgressor
                                  .completeViaAlternative(quest.instanceId);
                              if (mounted) _refreshQuests();
                            },
                            icon: const Icon(Icons.spa_outlined, size: 16),
                            label: Text(
                              'Gentle Alt: ${def.alternativeAccommodations.first}',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        TextButton(
                          onPressed: () async {
                            await _questProgressor
                                .skipQuest(quest.instanceId);
                            if (mounted) _refreshQuests();
                          },
                          child: const Text('Rest today (no penalty)'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  Future<void> _showRenamePetDialog(RecoveryPet pet) async {
    final controller = TextEditingController(text: pet.name);
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename Companion'),
        content: TextField(
          controller: controller,
          maxLength: 24,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Companion name',
            hintText: 'e.g. Kin, Ember, Beacon',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (newName == null || newName.trim().isEmpty) return;
    await RecoveryPetService.renamePet(newName);
    if (mounted) setState(() {});
  }
}
