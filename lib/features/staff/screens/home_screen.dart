import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/operations_repository.dart';
import '../../../core/data/people_repository.dart';
import '../../../core/models/operations.dart';
import '../../../core/models/ticket.dart';
import '../../../core/router/routes.dart';
import '../../../core/session/membership.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/module_tile.dart';
import '../../../core/widgets/pg_summary_card.dart';
import '../../../core/widgets/role_scaffold.dart';
import '../../common/widgets/ticket_card.dart';
import '../widgets/task_actions.dart';

/// Clock in/out and a task list, and nothing else (PRD Section 3: Staff get
/// "a stripped-down view: clock in/out and task lists only"). Resist the
/// urge to add more here — the restriction is the feature.
class StaffHomeScreen extends ConsumerWidget {
  const StaffHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MembershipGate(
      title: greetingFor(DateTime.now()),
      builder: (context, m) {
        final me = ref.watch(myStaffProvider(m));
        final tasks = ref.watch(assignedTicketsProvider(m));
        final open = (tasks.value ?? const <Ticket>[]).where((t) => t.isOpen).toList();
        return RoleScaffold(
          eyebrow: 'Staff',
          title: greetingFor(DateTime.now()),
          children: [
            PgSummaryCard(pgId: m.pgId, eyebrow: 'You work at'),
            const SectionLabel('Shift'),
            AsyncView<StaffMember?>(
              value: me,
              data: (s) => s == null
                  ? const EmptyState(
                      icon: Icons.badge_outlined,
                      title: 'You\'re not on the staff list',
                      message: 'Ask your PG admin to add you again.',
                    )
                  : _ClockCard(pgId: m.pgId, member: s),
            ),
            SectionLabel(
              'Today\'s tasks',
              actionLabel: 'All tasks',
              onAction: () => context.push(Routes.staffTasks),
            ),
            AsyncView<List<Ticket>>(
              value: tasks,
              data: (_) => open.isEmpty
                  ? const EmptyState(
                      icon: Icons.task_alt_rounded,
                      title: 'All clear',
                      message: 'Tickets your admin assigns to you show up here.',
                    )
                  : Column(
                      children: [
                        for (final t in open)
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

/// The shift switch: one big tile that flips between on and off shift and
/// shows how long you've been on.
class _ClockCard extends ConsumerStatefulWidget {
  const _ClockCard({required this.pgId, required this.member});

  final String pgId;
  final StaffMember member;

  @override
  ConsumerState<_ClockCard> createState() => _ClockCardState();
}

class _ClockCardState extends ConsumerState<_ClockCard> {
  Timer? _tick;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    // Keeps "on shift for 2h 14m" current.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted && widget.member.clockedIn) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _toggle() async {
    final on = !widget.member.clockedIn;
    HapticFeedback.mediumImpact();
    setState(() => _saving = true);
    await runAction(
      context,
      () => ref
          .read(peopleRepositoryProvider)
          .setClockedIn(widget.pgId, widget.member.uid, on),
      success: on ? 'Clocked in. Have a good shift.' : 'Clocked out. See you next time.',
    );
    if (mounted) setState(() => _saving = false);
  }

  String _duration(DateTime since) {
    final d = DateTime.now().difference(since);
    final h = d.inHours;
    final mins = d.inMinutes % 60;
    return h == 0 ? '${mins}m' : '${h}h ${mins}m';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final on = widget.member.clockedIn;
    final since = widget.member.lastClockAt;
    final color = on ? scheme.primary : scheme.onSurfaceVariant;

    return GlassCard(
      onTap: _saving ? null : _toggle,
      semanticLabel: on ? 'On shift. Tap to clock out.' : 'Off shift. Tap to clock in.',
      tint: on ? scheme.primary : null,
      tintStrength: 0.10,
      padding: const EdgeInsets.all(AppSpacing.page),
      child: Row(
        children: [
          AnimatedContainer(
            duration: AppMotion.slow,
            curve: AppMotion.spring,
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: on ? scheme.primary : Colors.transparent,
              border: Border.all(color: color, width: 2),
              boxShadow: on
                  ? [
                      BoxShadow(
                        color: scheme.primary.withValues(alpha: 0.45),
                        blurRadius: 22,
                        spreadRadius: -2,
                      ),
                    ]
                  : null,
            ),
            child: _saving
                ? Padding(
                    padding: const EdgeInsets.all(20),
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: on ? scheme.onPrimary : scheme.primary,
                    ),
                  )
                : Icon(
                    on ? Icons.stop_rounded : Icons.play_arrow_rounded,
                    size: 32,
                    color: on ? scheme.onPrimary : color,
                  ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedSwitcher(
                  duration: AppMotion.medium,
                  child: Text(
                    on ? 'On shift' : 'Off shift',
                    key: ValueKey(on),
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  on
                      ? since == null
                          ? 'Tap to clock out'
                          : 'For ${_duration(since)}, since ${timeLabel(since)}. Tap to clock out.'
                      : since == null
                          ? 'Tap to clock in when you start.'
                          : 'Last out ${whenLabel(since).toLowerCase()}. Tap to clock in.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
