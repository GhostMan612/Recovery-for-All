// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

// lib/features/coach/domain/coach_prompt_state.dart
//
// RP-01. Everweave drives interactive prompts from a typed `processorState`
// document. RFA already has typed coach actions; this adds a structured prompt
// STATE alongside them so a reply can offer several native choices instead of
// one free-form text wall. It never touches the safety pipeline: a crisis reply
// maps to `plain`, and the chat screen returns before rendering any card.

import 'package:flutter/foundation.dart';

import '../../../services/recovery_coach_service.dart'
    show CoachActionType, CoachIntent;

/// What kind of native card a coach reply should render.
///
/// Only `cravingCheckIn`, `journalPrompt` and `choiceSet` are emitted today.
/// The other values are reserved for skills already present in the app and are
/// deliberately fail-closed until a scripted reply actually produces them.
enum CoachPromptKind {
  plain,
  cravingCheckIn,
  urgeSurfing,
  trialRoll,
  journalPrompt,
  choiceSet,
}

/// A single typed choice on a coach prompt card.
@immutable
class CoachPromptOption {
  final String id;
  final String label;
  final CoachActionType action;

  const CoachPromptOption({
    required this.id,
    required this.label,
    required this.action,
  });
}

/// Immutable, presentational prompt state carried by [CoachReply].
@immutable
class CoachPromptState {
  final CoachPromptKind kind;
  final String title;
  final String body;
  final List<CoachPromptOption> options;

  const CoachPromptState._({
    required this.kind,
    required this.title,
    required this.body,
    this.options = const <CoachPromptOption>[],
  });

  /// The default: renders nothing beyond the existing transcript.
  static const CoachPromptState none = CoachPromptState._(
    kind: CoachPromptKind.plain,
    title: '',
    body: '',
  );

  bool get isPlain => kind == CoachPromptKind.plain;

  /// Hydrates specialized prompt cards for deep skill guidance topics
  /// (e.g. `urge_surf`, `relapse_plan`, `trial_prep`). Fails closed to [none]
  /// if any crisis keyword appears or the context is unrecognized.
  static CoachPromptState forSkillContext(String topic) {
    final normalized = topic.trim().toLowerCase();
    if (normalized.contains('crisis') ||
        normalized.contains('suicide') ||
        normalized.contains('overdose') ||
        normalized.contains('harm')) {
      return none;
    }
    if (normalized.contains('urge') || normalized.contains('crav')) {
      return const CoachPromptState._(
        kind: CoachPromptKind.urgeSurfing,
        title: 'Ride the 15-minute urge wave',
        body: 'Notice where the sensation sits in your body without fighting it. '
            'Open the wave timer or review your encrypted playbook.',
        options: <CoachPromptOption>[
          CoachPromptOption(
            id: 'skill_urge_timer',
            label: 'Start Urge Surf',
            action: CoachActionType.openCravingSurf,
          ),
          CoachPromptOption(
            id: 'skill_relapse_plan',
            label: 'Safety Plan',
            action: CoachActionType.openRelapsePlan,
          ),
        ],
      );
    }
    if (normalized.contains('trial') ||
        normalized.contains('scenario') ||
        normalized.contains('resilience') ||
        normalized.contains('play the tape')) {
      return const CoachPromptState._(
        kind: CoachPromptKind.trialRoll,
        title: 'Practice a steady response',
        body: 'Preparation gives you real-world leverage before a hard hour hits. '
            'Review CBT tools or enter your safety playbook.',
        options: <CoachPromptOption>[
          CoachPromptOption(
            id: 'skill_worksheets',
            label: 'CBT Tools',
            action: CoachActionType.openWorksheets,
          ),
          CoachPromptOption(
            id: 'skill_meetings',
            label: 'Find a Meeting',
            action: CoachActionType.openMeetings,
          ),
        ],
      );
    }
    return none;
  }

  /// Maps a scripted intent to a prompt state. Unknown and crisis intents fall
  /// back to [none] rather than inventing a card — a crisis reply must never
  /// be buried under-structured choices.
  static CoachPromptState forIntent(CoachIntent intent) {
    switch (intent) {
      case CoachIntent.urge:
        return const CoachPromptState._(
          kind: CoachPromptKind.cravingCheckIn,
          title: 'Urge check-in',
          body: 'Name it, breathe, and choose one small next step. You do not '
              'have to act on an urge.',
          options: <CoachPromptOption>[
            CoachPromptOption(
              id: 'urge_surf',
              label: 'Open Urge Surf',
              action: CoachActionType.openCravingSurf,
            ),
            CoachPromptOption(
              id: 'ground',
              label: 'Log grounding',
              action: CoachActionType.logGrounding,
            ),
          ],
        );
      case CoachIntent.checkIn:
        return const CoachPromptState._(
          kind: CoachPromptKind.choiceSet,
          title: 'Check-in',
          body: 'A short, honest check-in is enough. No perfect answers.',
          options: <CoachPromptOption>[
            CoachPromptOption(
              id: 'start_check_in',
              label: 'Start check-in',
              action: CoachActionType.suggestCheckIn,
            ),
          ],
        );
      case CoachIntent.walk:
        return const CoachPromptState._(
          kind: CoachPromptKind.choiceSet,
          title: 'Movement',
          body: 'Small movement counts. Log it when you are ready — no step '
              'counter required.',
          options: <CoachPromptOption>[
            CoachPromptOption(
              id: 'log_walk',
              label: 'Log a walk',
              action: CoachActionType.suggestWalk,
            ),
          ],
        );
      case CoachIntent.gratitude:
        return const CoachPromptState._(
          kind: CoachPromptKind.journalPrompt,
          title: 'One gratitude',
          body: 'Write one specific person, moment, or quiet win worth keeping '
              'offline on this device.',
        );
      case CoachIntent.crisis:
      case CoachIntent.appHelpPet:
      case CoachIntent.appHelpSos:
      case CoachIntent.appHelpDresser:
      case CoachIntent.greeting:
      case CoachIntent.unknown:
        return none;
    }
  }
}
