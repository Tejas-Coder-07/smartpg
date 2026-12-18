import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/operations_repository.dart';
import '../../../core/models/ticket.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback.dart';

/// The one next step for a task: start it, or mark it done. Staff can only
/// move status forward (and reopen by mistake-fix from the detail sheet).
class TaskActions extends ConsumerWidget {
  const TaskActions({super.key, required this.pgId, required this.ticket});

  final String pgId;
  final Ticket ticket;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(operationsRepositoryProvider);
    Future<void> move(TicketStatus s, String message) => runAction(
          context,
          () => repo.setTicketStatus(pgId, ticket.id, s),
          success: message,
        );
    return switch (ticket.status) {
      TicketStatus.pending => FilledButton.tonalIcon(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
          onPressed: () => move(TicketStatus.inProgress, 'Started: ${ticket.title}'),
          icon: const Icon(Icons.play_arrow_rounded),
          label: const Text('Start'),
        ),
      TicketStatus.inProgress => FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
          onPressed: () => move(TicketStatus.resolved, 'Done: ${ticket.title}'),
          icon: const Icon(Icons.check_rounded),
          label: const Text('Mark done'),
        ),
      TicketStatus.resolved => TextButton.icon(
          style: TextButton.styleFrom(minimumSize: const Size(0, 40)),
          onPressed: () => move(TicketStatus.inProgress, 'Reopened: ${ticket.title}'),
          icon: const Icon(Icons.undo_rounded, size: 18),
          label: const Text('Reopen'),
        ),
    };
  }
}

/// Details of a task in a sheet, with the same next-step action.
Future<void> showTaskSheet(BuildContext context, String pgId, Ticket t) {
  return showGlassSheet<void>(
    context,
    title: t.title,
    subtitle: [
      t.categoryLabel,
      if (t.roomNumber != null) 'Room ${t.roomNumber}',
      'reported by ${t.raisedByName}',
    ].join(', '),
    builder: (sheet) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          t.description.isEmpty ? 'No extra details.' : t.description,
          style: Theme.of(sheet).textTheme.bodyLarge,
        ),
        const SizedBox(height: AppSpacing.lg),
        TaskActions(pgId: pgId, ticket: t),
      ],
    ),
  );
}
