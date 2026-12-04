// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dashboard_providers.dart';
import '../core/theme/app_colors.dart';
import '../database/recovery_database.dart';
import '../features/progression/application/metaprogression_service.dart';
import '../services/recovery_pet_service.dart';

class _Perk {
  final int level;
  final String title;
  final String subtitle;
  final IconData icon;
  const _Perk(this.level, this.title, this.subtitle, this.icon);
}

class SkillTreeModal extends ConsumerStatefulWidget {
  final RecoveryDatabase database;
  const SkillTreeModal({super.key, required this.database});

  @override
  ConsumerState<SkillTreeModal> createState() => _SkillTreeModalState();
}

class _SkillTreeModalState extends ConsumerState<SkillTreeModal> {
  List<String> _paths = [];
  List<String> _values = [];
  RecoveryPet? _fallbackPet;
  bool _loading = true;

  static const Map<String, Map<int, _Perk>> _perkMap = {
    '12-Step (AA/NA)': {
      2: _Perk(2, 'Fellowship Aura', 'AA/NA • Warm resonance at meetings (+Heal)', Icons.groups_rounded),
      5: _Perk(5, 'Service Shield', 'AA/NA • Deflects urge spikes when helping', Icons.shield_outlined),
      8: _Perk(8, 'Twelvefold Crown', 'AA/NA • Wisdom of the steps', Icons.emoji_events_outlined),
    },
    'SMART Recovery': {
      2: _Perk(2, 'CBT Spark', 'SMART • Reframe trigger (+Trial DMG)', Icons.lightbulb_outline),
      5: _Perk(5, 'CBT Deflector', 'SMART • Tool-based guard', Icons.security_outlined),
      8: _Perk(8, 'Rational Mastery', 'SMART • Master of balance', Icons.psychology_outlined),
    },
    'Recovery Dharma': {
      2: _Perk(2, 'Mindful Glow', 'DHARMA • Breath-anchored calm (+Resolve)', Icons.self_improvement_outlined),
      5: _Perk(5, 'Equanimity Veil', 'DHARMA • Observe urges', Icons.spa_outlined),
      8: _Perk(8, 'Bodhi Light', 'DHARMA • Compassionate clarity', Icons.brightness_7_outlined),
    },
    'Wellbriety': {
      2: _Perk(2, 'Medicine Wheel Bloom', 'Wellbriety • Four-direction balance (+Resolve)', Icons.circle_outlined),
      5: _Perk(5, 'Ancestor Guard', 'Wellbriety • Grounded resilience', Icons.shield_moon_outlined),
      8: _Perk(8, 'White Bison Heart', 'Wellbriety • Sacred strength', Icons.favorite_outline),
    },
    'Celebrate Recovery': {
      2: _Perk(2, 'Grace Circle', 'CR • Fellowship encouragement (+Heal)', Icons.church_outlined),
      5: _Perk(5, 'Principle Steadiness', 'CR • Daily inventory resolve', Icons.verified_outlined),
      8: _Perk(8, 'Serenity Anchor', 'CR • Rooted in grace & truth', Icons.anchor),
    },
    'LifeRing (Secular)': {
      2: _Perk(2, 'Sober Self Spark', 'LifeRing • Empowered rational resolve (+Trial DMG)', Icons.psychology_alt_outlined),
      5: _Perk(5, 'How Was Your Week?', 'LifeRing • Weekly community momentum', Icons.calendar_today_outlined),
      8: _Perk(8, 'Secular Horizon', 'LifeRing • Clarity & self-empowerment', Icons.explore_outlined),
    },
    'Women for Sobriety': {
      2: _Perk(2, 'New Life Affirmation', 'WFS • Emotional & spiritual growth (+Resolve)', Icons.spa_outlined),
      5: _Perk(5, 'Competent & Capable', 'WFS • Affirming healthy self-worth', Icons.favorite_border),
      8: _Perk(8, 'Thirteen Statements', 'WFS • Joyful sober presence', Icons.auto_awesome),
    },
    'Secular/Agnostic': {
      2: _Perk(2, 'Evidence Lens', 'Secular • Clarity focus (+Trial DMG)', Icons.science_outlined),
      5: _Perk(5, 'Logic Bulwark', 'Secular • Rational deflector', Icons.analytics_outlined),
      8: _Perk(8, 'Humanist Beacon', 'Secular • Self-directed path', Icons.explore_outlined),
    },
    'Therapy & CBT': {
      2: _Perk(2, 'Grounding Sigil', 'Therapy • Halt check (+Trial DMG)', Icons.health_and_safety_outlined),
      5: _Perk(5, 'Resilience Frame', 'CBT • Re-story the urge', Icons.view_module_outlined),
      8: _Perk(8, 'Integration Crown', 'Therapy • Whole-self', Icons.hub_outlined),
    },
  };

  static const Map<int, _Perk> _genericPerks = {
    1: _Perk(1, 'First Light', 'Ember Seeker • Path begins (4 Trial slots)', Icons.auto_awesome),
    3: _Perk(3, 'Steady Step', 'Unlocks Play Tape Forward in Trials', Icons.trending_up),
    4: _Perk(4, 'Kin Bond', 'Companion • Trust grows', Icons.pets_outlined),
    5: _Perk(5, 'Lantern Bearer', 'Unlocks HALT Reset & 5th Trial slot', Icons.shield_outlined),
    6: _Perk(6, 'Fellowship Buff', 'QR Handshake • +50 XP', Icons.qr_code_scanner),
    7: _Perk(7, 'Values Compass', 'Unlocks Values Compass in Trials', Icons.explore_outlined),
    8: _Perk(8, 'Sponsor Call', 'Unlocks Sponsor Call in Trials', Icons.phone_in_talk_outlined),
    9: _Perk(9, 'Sovereign Trail', 'Veteran • Path mastery', Icons.military_tech_outlined),
    10: _Perk(10, 'Horizon Keeper', 'Unlocks 6th Trial slot & Luminary rank', Icons.wb_sunny_outlined),
    15: _Perk(15, 'North Star Steward', 'Mastery Rank IV • Steady compass for peers', Icons.stars_outlined),
    20: _Perk(20, 'Constellation Guide', 'Mastery Rank V • Living proof small steps endure', Icons.nights_stay_outlined),
  };

  List<_Perk> _buildPerks() {
    final perks = <int, _Perk>{};
    for (final entry in _genericPerks.entries) {
      perks[entry.key] = entry.value;
    }
    if (_paths.isNotEmpty) {
      // Combine titles when multiple pathways share Lv 2/5/8 milestones.
      for (final milestoneLevel in [2, 5, 8]) {
        final matched = <_Perk>[];
        for (final path in _paths) {
          final p = _perkMap[path]?[milestoneLevel];
          if (p != null) matched.add(p);
        }
        if (matched.length == 1) {
          perks[milestoneLevel] = matched.first;
        } else if (matched.length > 1) {
          perks[milestoneLevel] = _Perk(
            milestoneLevel,
            matched.map((p) => p.title).join(' + '),
            matched.map((p) => p.subtitle).join('\n'),
            matched.first.icon,
          );
        }
      }
    }
    final sorted = perks.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    return sorted.map((e) => e.value).toList();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final profile = await widget.database.getProfile('active_user_profile');
    final petRow = await widget.database.getPet(RecoveryPetService.defaultPetId);
    List<String> paths = [];
    List<String> values = [];
    try {
      if (profile?.activePaths != null && profile!.activePaths.isNotEmpty) {
        final decoded = jsonDecode(profile.activePaths) as List;
        paths = decoded.map((e) => e.toString()).toList();
      }
      if (profile?.personalityJson != null && profile!.personalityJson!.isNotEmpty) {
        final pj = jsonDecode(profile.personalityJson!) as Map<String, dynamic>;
        values = (pj['coreValues'] as List?)?.map((e) => e.toString()).toList() ?? const [];
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _paths = paths;
      _values = values;
      _fallbackPet = petRow != null ? RecoveryPetService.petFromRow(petRow) : null;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final perks = _buildPerks();
    final livePet = ref.watch(dashboardDataProvider).pet ?? _fallbackPet;
    final pet = livePet != null ? RecoveryPetService.evaluateLevel(livePet) : null;
    final level = pet?.pathLevel ?? 1;
    final rank = MetaprogressionService.rankForLevel(level);
    return Container(
      decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 40, height: 4, decoration: BoxDecoration(color: Theme.of(context).colorScheme.outlineVariant, borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
                    child: Icon(Icons.account_tree_outlined, color: Theme.of(context).colorScheme.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Skill Tree · ${rank.title}', style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 18, fontWeight: FontWeight.bold)),
                        Text(
                          [
                            _paths.isEmpty ? 'Your path' : _paths.join(' • '),
                            if (_values.isNotEmpty) 'Values: ${_values.take(3).join(', ')}',
                          ].join('\n'),
                          style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(color: AppColors.pink.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(20)),
                    child: Text('Lv $level', style: const TextStyle(color: AppColors.pink, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (_loading)
                Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator(color: Theme.of(context).colorScheme.primary))
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: perks.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final perk = perks[index];
                      final achieved = level >= perk.level;
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Column(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: achieved ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.18) : Theme.of(context).colorScheme.surfaceContainer,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: achieved ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.outlineVariant),
                                ),
                                child: Icon(perk.icon, size: 18, color: achieved ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.outline),
                              ),
                              if (index != perks.length - 1)
                                Container(width: 2, height: 28, color: achieved ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.35) : Theme.of(context).colorScheme.surfaceContainer),
                            ],
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              decoration: BoxDecoration(
                                color: achieved ? Theme.of(context).colorScheme.surfaceContainer : Theme.of(context).colorScheme.surface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: achieved ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.35) : Theme.of(context).colorScheme.surfaceContainer),
                              ),
                              // The lock state was carried only by a
                              // check_circle / lock_outline icon, so it read
                              // as a decorative glyph. State it.
                              child: Semantics(
                                label: '${perk.title}, level ${perk.level}, '
                                    '${achieved ? 'earned' : 'locked'}',
                                // UI/UX 6: the row below repeats the level,
                                // the title and the subtitle, so without this
                                // the label is read twice.
                                excludeSemantics: true,
                                child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('Lv ${perk.level} • ${perk.title}', style: TextStyle(color: achieved ? Theme.of(context).colorScheme.onSurface : Theme.of(context).colorScheme.outline, fontWeight: FontWeight.bold, fontSize: 13)),
                                        const SizedBox(height: 2),
                                        Text(perk.subtitle, style: TextStyle(color: achieved ? Theme.of(context).colorScheme.onSurfaceVariant : Theme.of(context).colorScheme.disabled, fontSize: 11)),
                                      ],
                                    ),
                                  ),
                                  ExcludeSemantics(child: Icon(achieved ? Icons.check_circle : Icons.lock_outline, color: achieved ? AppColors.pink : Theme.of(context).colorScheme.outlineVariant, size: 18)),
                                ],
                              ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              const SizedBox(height: 12),
              Text('${pet?.pathXp ?? 0} XP total • ${100 - ((pet?.pathXp ?? 0) % 100)} XP to next level', style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 11)),
            ],
          ),
        ),
      ),
    );
  }
}
