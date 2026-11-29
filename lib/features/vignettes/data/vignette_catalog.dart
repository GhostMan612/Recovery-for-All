// lib/features/vignettes/data/vignette_catalog.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

import '../domain/resilience_check_models.dart';

class VignetteCatalog {
  VignetteCatalog._();

  static const List<RecoveryVignette> all = [
    RecoveryVignette(
      id: 'vig_station_rain',
      title: 'The Rainy Transit Platform',
      sceneSetting: 'EVENING COMMUTE · DUSK',
      situationText:
          'Your bus is delayed twenty minutes in cold rain right across from a place full of old habits. Tiredness presses in.',
      actionLabel: 'Use Grounding & Reroute Check',
      targetDc: 13,
      steadyOutcome:
          'Steady footing wins. You step under the dry bakery awning, drink warm tea, and text a peer until the bus pulls in.',
      compassionatePivotOutcome:
          'The pull felt heavy, so you treated it like weather: you moved to a brightly lit bench, dialed support on speaker, and let the delayed minutes pass safely.',
      pathwayOverlays: {
        '12_step': 'Pause for a quick Step 11 breath and call a fellowship contact.',
        'smart': 'Run a 60-second Cost-Benefit check right on the platform.',
        'harm_reduction': 'Protect tonight with warmth, hydration, and safer transit home.',
        'wellbriety': 'Anchor to balance of mind, body, and community in the rain.',
        'general': 'Focus on getting to your own front door calm and intact.',
      },
    ),
    RecoveryVignette(
      id: 'vig_quiet_kitchen',
      title: 'Midnight Kitchen Light',
      sceneSetting: 'LATE NIGHT · HOME SANCTUARY',
      situationText:
          'Everyone else is asleep. Restless thoughts replay an old regret and bargain for numbness to quiet the noise.',
      actionLabel: 'Test Emotional Regulation',
      targetDc: 14,
      steadyOutcome:
          'You catch the thought early, pour cold water, write three honest lines offline, and let your shoulders drop back toward sleep.',
      compassionatePivotOutcome:
          'Silence amplified the chatter, so you kept the kitchen light on, practiced box breathing for four cycles, and turned on a calm audio loop.',
      pathwayOverlays: {
        '12_step': 'Surrender tomorrow\'s worries; tonight only asks for tonight.',
        'smart': 'Dispute the irrational belief with cold facts from this week.',
        'harm_reduction': 'Lower late-night friction: stay hydrated and rest your body.',
        'wellbriety': 'Remember the Four Directions hold steady even after midnight.',
        'general': 'One calm night protects tomorrow morning.',
      },
    ),
    RecoveryVignette(
      id: 'vig_celebration_door',
      title: 'Arrival at the Party',
      sceneSetting: 'WEEKEND GATHERING · ENTRYWAY',
      situationText:
          'Music spills out the front door. Three people hold unfamiliar cups and wave you straight toward the table.',
      actionLabel: 'Hold Boundary Check',
      targetDc: 15,
      steadyOutcome:
          'Your pre-committed GO-BRAVO line flows naturally. Within two minutes you hold sparkling soda and steer conversation toward music.',
      compassionatePivotOutcome:
          'The noise spiked quickly, so you honored your early signal: grabbed fresh air on the porch, checked your Watch, and left early with zero guilt.',
      pathwayOverlays: {
        '12_step': 'Check your motive at the door and keep your sponsor reachable.',
        'smart': 'Keep your pre-planned exit script at the front of mind.',
        'harm_reduction': 'Stay strictly with your own sealed beverage and ride.',
        'wellbriety': 'Carry quiet dignity; leave any room that threatens harmony.',
        'general': 'Protecting your peace always outranks social politeness.',
      },
    ),
    RecoveryVignette(
      id: 'vig_paws_afternoon',
      title: 'Gray Tuesday Fog',
      sceneSetting: 'AFTERNOON SLUMP · DAY 18',
      situationText:
          'Nothing terrible happened today, yet energy feels flat and colorless. An internal voice whispers: "Why bother if calm feels boring?"',
      actionLabel: 'Navigate PAWS Check',
      targetDc: 12,
      steadyOutcome:
          'You recognize dopamine receptor healing immediately. A brisk ten-minute walk outside brings color and appetite back online.',
      compassionatePivotOutcome:
          'Focus drifted too low for exercise, so you kept expectations tiny: stretched your neck, ate real protein, and rested without judging the fog.',
      pathwayOverlays: {
        '12_step': 'Easy Does It — patience is practicing trust during flat days.',
        'smart': 'Reframe boredom as nervous-system healing rather than defeat.',
        'harm_reduction': 'Steady nutrition and sleep are non-trivial wins today.',
        'wellbriety': 'Healing moves in seasons; winter ground is still alive beneath frost.',
        'general': 'Flat afternoons lift sooner when you feed the body first.',
      },
    ),
  ];

  static String resolvePathwayKey(String? rawActivePaths) {
    final lower = (rawActivePaths ?? '').toLowerCase();
    if (lower.contains('12') ||
        lower.contains('step') ||
        lower.contains('aa') ||
        lower.contains('na')) {
      return '12_step';
    }
    if (lower.contains('smart')) return 'smart';
    if (lower.contains('harm')) return 'harm_reduction';
    if (lower.contains('wellbriety')) return 'wellbriety';
    return 'general';
  }
}
