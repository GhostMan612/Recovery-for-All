// lib/features/game/domain/battle_action.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

/// Action type identifiers for tactical trials and coping battles.
/// Preserves existing enum order; appends Phase 4 actions at the end.
enum BattleActionType {
  takeBreath,
  groundingShield,
  meetingRally,
  gratitudeHeal,
  stepStrike,
  playTapeForward,
  haltReset,
  valuesCompass,
  sponsorShield,
  peacefulRetreat,
  quietReflect,
  mindfulScan,
  clarityBreakthrough,
}

/// An immutable action dispatched during a trial or coping encounter.
class BattleAction {
  final BattleActionType type;
  final String name;
  final String description;
  final int focusCost;
  final int minDamage;
  final int maxDamage;
  final bool heals;
  final bool shields;
  final bool isEscape;
  final bool isReflection;
  final int unlockLevel;

  const BattleAction({
    required this.type,
    required this.name,
    required this.description,
    required this.focusCost,
    this.minDamage = 0,
    this.maxDamage = 0,
    this.heals = false,
    this.shields = false,
    this.isEscape = false,
    this.isReflection = false,
    this.unlockLevel = 1,
  });

  static const BattleAction takeBreath = BattleAction(
    type: BattleActionType.takeBreath,
    name: 'Take a Breath',
    description: 'Restore +2 Focus. Free, always available to recenter.',
    focusCost: 0,
  );

  static const BattleAction mindfulScan = BattleAction(
    type: BattleActionType.mindfulScan,
    name: 'Mindful Scan',
    description:
        'Decode this hurdle (-15% incoming pressure, +15% Clarity, unlocks Codex).',
    focusCost: 0,
  );

  static const BattleAction clarityBreakthrough = BattleAction(
    type: BattleActionType.clarityBreakthrough,
    name: 'Clarity Breakthrough',
    description:
        'Unleash 100% Clarity Surge: heavy breakthrough +18 Resolve + Shield.',
    focusCost: 0,
    minDamage: 32,
    maxDamage: 32,
    heals: true,
    shields: true,
  );

  static const BattleAction groundingShield = BattleAction(
    type: BattleActionType.groundingShield,
    name: 'Grounding Shield',
    description: 'Raise inner grounding to absorb most of the incoming impact.',
    focusCost: 1,
    shields: true,
  );

  static const BattleAction meetingRally = BattleAction(
    type: BattleActionType.meetingRally,
    name: 'Meeting Rally',
    description: 'Draw strength from fellowship to dissipate the hurdle.',
    focusCost: 2,
    minDamage: 12,
    maxDamage: 20,
  );

  static const BattleAction gratitudeHeal = BattleAction(
    type: BattleActionType.gratitudeHeal,
    name: 'Gratitude Heal',
    description: 'Restore 15 Resolve through intentional gratitude.',
    focusCost: 2,
    heals: true,
  );

  static const BattleAction stepStrike = BattleAction(
    type: BattleActionType.stepStrike,
    name: 'Step Strike',
    description: 'Focus practiced recovery principles into decisive action.',
    focusCost: 3,
    minDamage: 25,
    maxDamage: 40,
  );

  static const BattleAction playTapeForward = BattleAction(
    type: BattleActionType.playTapeForward,
    name: 'Play Tape Forward',
    description: 'See tomorrow clearly: steady damage + sharp self-awareness.',
    focusCost: 2,
    minDamage: 18,
    maxDamage: 26,
    unlockLevel: 3,
  );

  static const BattleAction haltReset = BattleAction(
    type: BattleActionType.haltReset,
    name: 'HALT Reset',
    description: 'Address Hungry/Angry/Lonely/Tired: heal +12 Resolve & Shield.',
    focusCost: 2,
    heals: true,
    shields: true,
    unlockLevel: 5,
  );

  static const BattleAction valuesCompass = BattleAction(
    type: BattleActionType.valuesCompass,
    name: 'Values Compass',
    description: 'Channel your core values into a high-impact breakthrough.',
    focusCost: 3,
    minDamage: 30,
    maxDamage: 46,
    unlockLevel: 7,
  );

  static const BattleAction sponsorShield = BattleAction(
    type: BattleActionType.sponsorShield,
    name: 'Sponsor Call',
    description: 'Borrow fellowship strength: heavy damage + Shield.',
    focusCost: 2,
    minDamage: 16,
    maxDamage: 24,
    shields: true,
    unlockLevel: 8,
  );

  static const BattleAction peacefulRetreat = BattleAction(
    type: BattleActionType.peacefulRetreat,
    name: 'Peaceful Retreat',
    description: 'Step back safely to preserve energy. No shame in resting.',
    focusCost: 0,
    isEscape: true,
  );

  static const BattleAction quietReflect = BattleAction(
    type: BattleActionType.quietReflect,
    name: 'Quiet Reflection',
    description: 'Mindfully process feelings without tactical confrontation.',
    focusCost: 0,
    isReflection: true,
  );

  static const List<BattleAction> customizablePool = [
    groundingShield,
    meetingRally,
    gratitudeHeal,
    stepStrike,
    playTapeForward,
    haltReset,
    valuesCompass,
    sponsorShield,
  ];

  static const List<String> defaultLoadoutIds = [
    'groundingShield',
    'meetingRally',
    'gratitudeHeal',
    'stepStrike',
  ];

  static const List<BattleAction> standardDeck = [
    takeBreath,
    mindfulScan,
    groundingShield,
    meetingRally,
    gratitudeHeal,
    stepStrike,
    peacefulRetreat,
  ];
}
