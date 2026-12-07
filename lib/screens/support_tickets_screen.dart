// lib/screens/support_tickets_screen.dart
// ============================================================
// As Above, So Below. As Within, So Without.
// The Future Dictates the Past and the Past is Always Present.
// ============================================================
//
// Support tickets inbox (RP-05b, D3 — wired, not deleted).
//
// Tickets are device-local only: notes are AES-GCM encrypted with the
// journal master key and there is no remote status column, no remote writer,
// and no network call anywhere on this path (C5). The detail sheet offers
// only the transitions `TicketFsm.canTransition` allows for the current
// status — the chain itself is never hardcoded in the UI.

import 'package:flutter/material.dart';

import '../database/recovery_database.dart';
import '../features/tickets/application/ticket_service.dart';
import '../features/tickets/domain/ticket_fsm.dart';

/// Fixed category list for new tickets. `TicketService.create` takes a free
/// `String`, and the existing RP-05b tests use only `safety` and `meeting`,
/// so these five values are this screen's choice, not a domain enum.
const List<(String, String)> ticketCategories = <(String, String)>[
  ('safety', 'Safety'),
  ('meeting', 'Meeting'),
  ('app', 'App help'),
  ('fellowship', 'Fellowship'),
  ('other', 'Other'),
];

String ticketCategoryLabel(String value) {
  for (final (id, label) in ticketCategories) {
    if (id == value) return label;
  }
  return value;
}

String ticketStatusLabel(TicketStatus status) {
  return switch (status) {
    TicketStatus.faq => 'FAQ',
    TicketStatus.queued => 'Queued',
    TicketStatus.inProgress => 'In progress',
    TicketStatus.waitingForYou => 'Waiting for you',
    TicketStatus.unconfirmedDone => 'Done — unconfirmed',
    TicketStatus.done => 'Done',
    TicketStatus.canceled => 'Canceled',
  };
}

TicketStatus _parseStatus(String value) => TicketStatus.values.firstWhere(
      (s) => s.name == value,
      orElse: () => TicketStatus.faq,
    );

String _formatDate(int ms) {
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${d.month}/${d.day}/${d.year}';
}

class SupportTicketsScreen extends StatefulWidget {
  final RecoveryDatabase database;

  const SupportTicketsScreen({super.key, required this.database});

  @override
  State<SupportTicketsScreen> createState() => _SupportTicketsScreenState();
}

class _SupportTicketsScreenState extends State<SupportTicketsScreen> {
  Future<List<SupportTicket>>? _ticketsFuture;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    setState(() {
      _ticketsFuture = TicketService.list(widget.database);
    });
  }

  Future<void> _openDetail(SupportTicket ticket) async {
    await showModalBottomSheet<void>(
      showDragHandle: true,
      context: context,
      isScrollControlled: true,
      builder: (context) => _TicketDetailSheet(
        database: widget.database,
        ticketId: ticket.id,
        onChanged: _refresh,
      ),
    );
    if (mounted) _refresh();
  }

  Future<void> _openCreate() async {
    final created = await showModalBottomSheet<bool>(
      showDragHandle: true,
      context: context,
      isScrollControlled: true,
      builder: (context) => _TicketCreateSheet(database: widget.database),
    );
    if (created == true && mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Support tickets'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreate,
        icon: const Icon(Icons.add),
        label: const Text('New ticket'),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              'Tickets are stored only on this device. Notes are encrypted, '
              'and nothing here is sent anywhere.',
              style: TextStyle(
                color: colorScheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<SupportTicket>>(
              future: _ticketsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'Could not load tickets. Try again.',
                        style: TextStyle(color: colorScheme.error),
                      ),
                    ),
                  );
                }
                final tickets = snapshot.data ?? const <SupportTicket>[];
                if (tickets.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'No tickets yet. Tap “New ticket” to start one.',
                      ),
                    ),
                  );
                }
                return ListView.builder(
                  itemCount: tickets.length,
                  itemBuilder: (context, index) {
                    final ticket = tickets[index];
                    final status = _parseStatus(ticket.status);
                    return ListTile(
                      title: Text(ticketCategoryLabel(ticket.category)),
                      subtitle: Text(
                        '${ticketStatusLabel(status)} · ${_formatDate(ticket.updatedAtMs)}'
                        '${ticket.reopenCount > 0 ? ' · Reopened ${ticket.reopenCount}x' : ''}',
                      ),
                      trailing: Icon(
                        Icons.chevron_right,
                        color: colorScheme.outline,
                      ),
                      onTap: () => _openDetail(ticket),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _TicketDetailSheet extends StatefulWidget {
  final RecoveryDatabase database;
  final String ticketId;
  final VoidCallback onChanged;

  const _TicketDetailSheet({
    required this.database,
    required this.ticketId,
    required this.onChanged,
  });

  @override
  State<_TicketDetailSheet> createState() => _TicketDetailSheetState();
}

class _TicketDetailSheetState extends State<_TicketDetailSheet> {
  Future<SupportTicket?>? _ticketFuture;
  Future<String>? _noteFuture;
  bool _isWorking = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() {
      _ticketFuture = TicketService.byId(widget.database, widget.ticketId);
      _noteFuture = _ticketFuture!.then((ticket) {
        if (ticket == null) return '';
        return TicketService.decryptNote(ticket);
      });
    });
  }

  Future<void> _transition(TicketStatus to) async {
    if (_isWorking) return;
    setState(() => _isWorking = true);
    try {
      await TicketService.transition(
        db: widget.database,
        id: widget.ticketId,
        to: to,
        nowMs: DateTime.now().millisecondsSinceEpoch,
      );
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
    if (!mounted) return;
    widget.onChanged();
    _reload();
  }

  Future<void> _reopen() async {
    if (_isWorking) return;
    setState(() => _isWorking = true);
    try {
      await TicketService.reopen(
        db: widget.database,
        id: widget.ticketId,
        nowMs: DateTime.now().millisecondsSinceEpoch,
      );
    } finally {
      if (mounted) setState(() => _isWorking = false);
    }
    if (!mounted) return;
    widget.onChanged();
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: FutureBuilder<SupportTicket?>(
          future: _ticketFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const SizedBox(
                height: 160,
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final ticket = snapshot.data;
            if (ticket == null) {
              return const SizedBox(
                height: 160,
                child: Center(child: Text('Ticket not found.')),
              );
            }
            final status = _parseStatus(ticket.status);
            final nextSteps = TicketStatus.values
                .where((to) => TicketFsm.canTransition(status, to))
                .toList(growable: false);
            final canReopen = TicketFsm.canReopen(status);
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  ticketCategoryLabel(ticket.category),
                  style: TextStyle(
                    color: colorScheme.onSurface,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Status: ${ticketStatusLabel(status)}',
                  style: TextStyle(color: colorScheme.onSurfaceVariant),
                ),
                Text(
                  'Created ${_formatDate(ticket.createdAtMs)}'
                  '${ticket.reopenCount > 0 ? ' · Reopened ${ticket.reopenCount}x' : ''}',
                  style: TextStyle(color: colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 12),
                FutureBuilder<String>(
                  future: _noteFuture,
                  builder: (context, noteSnapshot) {
                    if (noteSnapshot.connectionState ==
                        ConnectionState.waiting) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: CircularProgressIndicator(),
                      );
                    }
                    if (noteSnapshot.hasError ||
                        (noteSnapshot.data ?? '').isEmpty) {
                      return Text(
                        noteSnapshot.hasError
                            ? 'Could not decrypt this note on this device.'
                            : 'No note attached.',
                        style: TextStyle(
                          color: colorScheme.onSurfaceVariant,
                          fontStyle: FontStyle.italic,
                        ),
                      );
                    }
                    return Text(
                      noteSnapshot.data!,
                      style: TextStyle(color: colorScheme.onSurface),
                    );
                  },
                ),
                const SizedBox(height: 16),
                if (nextSteps.isEmpty && !canReopen)
                  Text(
                    'No further steps for this ticket.',
                    style: TextStyle(color: colorScheme.onSurfaceVariant),
                  ),
                for (final next in nextSteps) ...[
                  const SizedBox(height: 8),
                  ElevatedButton(
                    onPressed:
                        _isWorking ? null : () => _transition(next),
                    child: Text('Move to ${ticketStatusLabel(next)}'),
                  ),
                ],
                if (canReopen) ...[
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: _isWorking ? null : _reopen,
                    child: const Text('Reopen ticket'),
                  ),
                ],
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Close'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _TicketCreateSheet extends StatefulWidget {
  final RecoveryDatabase database;

  const _TicketCreateSheet({required this.database});

  @override
  State<_TicketCreateSheet> createState() => _TicketCreateSheetState();
}

class _TicketCreateSheetState extends State<_TicketCreateSheet> {
  final _noteController = TextEditingController();
  String _category = ticketCategories.first.$1;
  bool _isSaving = false;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    try {
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      await TicketService.create(
        db: widget.database,
        // Repo convention for Drift row ids: a type prefix plus the creation
        // millisecond timestamp (cf. `coach_…`, `meeting_…`, `manual_…`).
        id: 'ticket_$nowMs',
        category: _category,
        note: _noteController.text.trim(),
        nowMs: nowMs,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not create ticket: $e')),
      );
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final noteLength = _noteController.text.length;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'New support ticket',
              style: TextStyle(
                color: colorScheme.onSurface,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Stored only on this device. Nothing here is sent anywhere.',
              style: TextStyle(
                color: colorScheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              // `value` is deprecated; `initialValue` + a category key
              // rebuilds the field with the newly selected value.
              key: ValueKey(_category),
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Category'),
              items: ticketCategories
                  .map(
                    (c) => DropdownMenuItem<String>(
                      value: c.$1,
                      child: Text(c.$2),
                    ),
                  )
                  .toList(growable: false),
              onChanged: (value) {
                if (value != null) setState(() => _category = value);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _noteController,
              maxLines: 4,
              maxLength: TicketService.maxNoteLength,
              // The counter below is the visible one; suppress the built-in.
              buildCounter: (
                _, {
                required int currentLength,
                required bool isFocused,
                int? maxLength,
              }) =>
                  null,
              decoration: const InputDecoration(
                labelText: 'What do you need help with?',
                hintText: 'A short note — 280 characters at most.',
              ),
              onChanged: (_) => setState(() {}),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                '$noteLength / ${TicketService.maxNoteLength}',
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: _isSaving ? null : _create,
              child: const Text('Create ticket'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    );
  }
}
