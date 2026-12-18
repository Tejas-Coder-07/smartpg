import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/operations_repository.dart';
import '../../../core/data/people_repository.dart';
import '../../../core/models/operations.dart';
import '../../../core/models/ticket.dart';
import '../../../core/router/routes.dart';
import '../../../core/session/membership.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/role_scaffold.dart';
import '../../common/widgets/ticket_card.dart';

/// Every maintenance and cleaning request in the PG: assign, progress,
/// resolve or delete.
class AdminTicketsScreen extends ConsumerStatefulWidget {
  const AdminTicketsScreen({super.key});

  @override
  ConsumerState<AdminTicketsScreen> createState() => _AdminTicketsScreenState();
}

class _AdminTicketsScreenState extends ConsumerState<AdminTicketsScreen> {
  TicketStatus? _filter = TicketStatus.pending;

  @override
  Widget build(BuildContext context) {
    return MembershipGate(
      title: 'Tickets',
      builder: (context, m) {
        final tickets = ref.watch(ticketsProvider(m.pgId));
        final all = tickets.value ?? const <Ticket>[];
        final shown =
            _filter == null ? all : all.where((t) => t.status == _filter).toList();
        return RoleScaffold(
          eyebrow: 'Operations',
          title: 'Tickets',
          backFallback: Routes.pgAdmin,
          children: [
            TicketFilterBar(
              tickets: all,
              selected: _filter,
              onChanged: (s) => setState(() => _filter = s),
            ),
            const SizedBox(height: AppSpacing.md),
            AsyncView<List<Ticket>>(
              value: tickets,
              data: (_) => shown.isEmpty
                  ? EmptyState(
                      icon: Icons.task_alt_rounded,
                      title: _filter == TicketStatus.pending
                          ? 'Nothing open'
                          : 'No tickets here',
                      message: 'Residents raise tickets from their app. They show up here instantly.',
                    )
                  : Column(
                      children: [
                        for (final t in shown)
                          Padding(
                            padding:
                                const EdgeInsets.only(bottom: AppSpacing.md - 4),
                            child: TicketCard(
                              ticket: t,
                              onTap: () => showGlassSheet<void>(
                                context,
                                title: t.title,
                                subtitle:
                                    '${t.categoryLabel}, raised by ${t.raisedByName} ${whenLabel(t.createdAt).toLowerCase()}',
                                builder: (_) =>
                                    _TicketManager(pgId: m.pgId, ticketId: t.id),
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }
}

/// Reads the ticket live so status and assignee changes show immediately.
class _TicketManager extends ConsumerWidget {
  const _TicketManager({required this.pgId, required this.ticketId});

  final String pgId;
  final String ticketId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final tickets = ref.watch(ticketsProvider(pgId)).value ?? const <Ticket>[];
    Ticket? ticket;
    for (final t in tickets) {
      if (t.id == ticketId) ticket = t;
    }
    final staff = ref.watch(staffProvider(pgId)).value ?? const <StaffMember>[];
    final repo = ref.read(operationsRepositoryProvider);
    final t = ticket;
    if (t == null) {
      return const Text('This ticket was deleted.');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (t.description.isNotEmpty) ...[
          Text(t.description, style: theme.textTheme.bodyLarge),
          const SizedBox(height: AppSpacing.lg - 4),
        ],
        Text('Status', style: theme.textTheme.titleSmall),
        const SizedBox(height: AppSpacing.sm),
        SegmentedButton<TicketStatus>(
          segments: [
            for (final s in TicketStatus.values)
              ButtonSegment(value: s, label: Text(s.label)),
          ],
          selected: {t.status},
          onSelectionChanged: (s) => runAction(
            context,
            () => repo.setTicketStatus(pgId, t.id, s.first),
            success: 'Marked ${s.first.label.toLowerCase()}',
          ),
        ),
        const SizedBox(height: AppSpacing.lg - 4),
        Text('Assigned to', style: theme.textTheme.titleSmall),
        const SizedBox(height: AppSpacing.sm),
        if (staff.isEmpty)
          Text(
            'Add staff from the Staff screen to assign tickets.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          )
        else
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              ChoiceChip(
                label: const Text('Nobody'),
                selected: t.assignedTo == null,
                onSelected: (_) => runAction(
                  context,
                  () => repo.assignTicket(pgId, t.id),
                  success: 'Unassigned',
                ),
              ),
              for (final s in staff)
                ChoiceChip(
                  avatar: Icon(
                    Icons.circle,
                    size: 10,
                    color: s.clockedIn
                        ? theme.colorScheme.primary
                        : theme.colorScheme.outline,
                  ),
                  label: Text('${s.name}, ${s.title.toLowerCase()}'),
                  selected: t.assignedTo == s.uid,
                  onSelected: (_) => runAction(
                    context,
                    () => repo.assignTicket(
                      pgId,
                      t.id,
                      staffUid: s.uid,
                      staffName: s.name,
                    ),
                    success: 'Assigned to ${s.name}',
                  ),
                ),
            ],
          ),
        const SizedBox(height: AppSpacing.lg),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: theme.colorScheme.error,
          ),
          onPressed: () async {
            final sure = await confirmAction(
              context,
              title: 'Delete this ticket?',
              message: '${t.raisedByName} will no longer see it.',
              confirmLabel: 'Delete ticket',
              destructive: true,
            );
            if (!sure || !context.mounted) return;
            final ok = await runAction(
              context,
              () => repo.deleteTicket(pgId, t.id),
              success: 'Ticket deleted',
            );
            if (ok && context.mounted) Navigator.of(context).pop();
          },
          icon: const Icon(Icons.delete_outline_rounded),
          label: const Text('Delete ticket'),
        ),
      ],
    );
  }
}
