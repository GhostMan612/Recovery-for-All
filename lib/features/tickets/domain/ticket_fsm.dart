// lib/features/tickets/domain/ticket_fsm.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================

/// Local-only support ticket states (RP-05b).
///
/// The full Everweave chain is preserved, including the deliberately awkward
/// `unconfirmedDone` state: completion is never claimed until the person says
/// so. `canceled` is terminal except for an explicit reopen.
enum TicketStatus {
  faq,
  queued,
  inProgress,
  waitingForYou,
  unconfirmedDone,
  done,
  canceled,
}

/// The fixed category list for new tickets (RP-05b, D3). The service
/// stores the wire value (`name`) as a free String — the column predates
/// the enum and must keep round-tripping rows written before it — but
/// the picker offers exactly these values, so no new category can be
/// invented by the UI. The screen used to own this list as a
/// `(String, String)` constant; the domain owns it now.
enum TicketCategory {
  safety('Safety'),
  meeting('Meeting'),
  app('App help'),
  fellowship('Fellowship'),
  other('Other');

  const TicketCategory(this.label);

  /// Display label for the picker and list rows.
  final String label;

  /// Tolerant parse for stored rows: null for a value no current
  /// category owns, so the UI can fall back to the raw stored string
  /// instead of relabelling an unknown value as `other`.
  static TicketCategory? tryParse(String value) {
    for (final category in TicketCategory.values) {
      if (category.name == value) return category;
    }
    return null;
  }
}

class TicketFsm {
  const TicketFsm._();

  /// Forward chain. `canceled` is intentionally excluded: it is a branch, not
  /// the next link.
  static const List<TicketStatus> forwardChain = <TicketStatus>[
    TicketStatus.faq,
    TicketStatus.queued,
    TicketStatus.inProgress,
    TicketStatus.waitingForYou,
    TicketStatus.unconfirmedDone,
    TicketStatus.done,
  ];

  static const Map<TicketStatus, Set<TicketStatus>> _allowed =
      <TicketStatus, Set<TicketStatus>>{
    TicketStatus.faq: <TicketStatus>{TicketStatus.queued},
    TicketStatus.queued: <TicketStatus>{
      TicketStatus.inProgress,
      TicketStatus.canceled,
    },
    TicketStatus.inProgress: <TicketStatus>{
      TicketStatus.waitingForYou,
      TicketStatus.canceled,
    },
    TicketStatus.waitingForYou: <TicketStatus>{
      TicketStatus.unconfirmedDone,
      TicketStatus.canceled,
    },
    TicketStatus.unconfirmedDone: <TicketStatus>{
      TicketStatus.done,
      TicketStatus.waitingForYou,
      TicketStatus.canceled,
    },
    TicketStatus.done: <TicketStatus>{},
    TicketStatus.canceled: <TicketStatus>{},
  };

  static bool canTransition(TicketStatus from, TicketStatus to) =>
      _allowed[from]?.contains(to) ?? false;

  /// Applies a transition, returning `null` when it is not legal. Keeping the
  /// reducer total (never throwing on user input) matters because the ticket
  /// sheet can be tapped in any order.
  static TicketStatus? transition(TicketStatus from, TicketStatus to) =>
      canTransition(from, to) ? to : null;

  static bool canReopen(TicketStatus from) =>
      from == TicketStatus.done || from == TicketStatus.canceled;

  /// Reopen always returns to `queued`, so a reopened ticket re-enters the same
  /// auditable chain instead of jumping ahead to `inProgress`.
  static TicketStatus? reopen(TicketStatus from) =>
      canReopen(from) ? TicketStatus.queued : null;

  static int nextIndex(TicketStatus status) {
    final i = forwardChain.indexOf(status);
    return i < 0 ? -1 : i + 1;
  }
}
