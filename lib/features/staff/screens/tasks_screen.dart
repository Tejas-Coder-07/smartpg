import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/operations_repository.dart';
import '../../../core/models/ticket.dart';
import '../../../core/router/routes.dart';
import '../../../core/session/membership.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/role_scaffold.dart';
import '../../common/widgets/ticket_card.dart';
import '../widgets/task_actions.dart';

/// Every ticket assigned to this staff member, open and done.
class StaffTasksScreen extends ConsumerStatefulWidget {
  const StaffTasksScreen({super.key});

  @override
  ConsumerState<StaffTasksScreen> createState() => _StaffTasksScreenState();
}

class _StaffTasksScreenState extends ConsumerState<StaffTasksScreen> {
  TicketStatus? _filter;

  @override
  Widget build(BuildContext context) {
    return MembershipGate(
      title: 'Tasks',
      builder: (context, m) {
        final tasks = ref.watch(assignedTicketsProvider(m));
        final all = tasks.value ?? const <Ticket>[];
        final shown =
            _filter == null ? all : all.where((t) => t.status == _filter).toList();
        return RoleScaffold(
          eyebrow: 'Staff',
          title: 'Tasks',
          backFallback: Routes.staff,
          children: [
            TicketFilterBar(
              tickets: all,
              selected: _filter,
              onChanged: (s) => setState(() => _filter = s),
            ),
            const SizedBox(height: AppSpacing.md),
            AsyncView<List<Ticket>>(
              value: tasks,
              data: (_) => shown.isEmpty
                  ? const EmptyState(
                      icon: Icons.assignment_turned_in_outlined,
                      title: 'Nothing here',
                      message: 'Tasks your admin assigns to you appear in this list.',
                    )
                  : Column(
                      children: [
                        for (final t in shown)
                          Padding(
                            padding: const EdgeInsets.only(bottom: AppSpacing.md - 4),
                            child: TicketCard(
                              ticket: t,
                              onTap: () => showTaskSheet(context, m.pgId, t),
                              trailing: Align(
                                alignment: Alignment.centerRight,
                                child: TaskActions(pgId: m.pgId, ticket: t),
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
