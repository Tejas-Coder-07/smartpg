import 'package:flutter/material.dart';

import '../../../core/models/ticket.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/glass.dart';

Color ticketColor(ColorScheme scheme, TicketStatus status) => switch (status) {
      TicketStatus.pending => scheme.tertiary,
      TicketStatus.inProgress => AppColors.teal,
      TicketStatus.resolved => scheme.primary,
    };

/// A ticket as a tappable glass card: category, title, who raised it,
/// status and assignee.
class TicketCard extends StatelessWidget {
  const TicketCard({
    super.key,
    required this.ticket,
    required this.onTap,
    this.showRaisedBy = true,
    this.trailing,
  });

  final Ticket ticket;
  final VoidCallback onTap;
  final bool showRaisedBy;

  /// Optional action row under the card body (staff quick actions).
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = ticketColor(scheme, ticket.status);
    final meta = [
      if (showRaisedBy) ticket.raisedByName,
      if (ticket.roomNumber != null) 'Room ${ticket.roomNumber}',
      whenLabel(ticket.createdAt),
    ].join(', ');
    final action = trailing;

    return GlassCard(
      onTap: onTap,
      semanticLabel: '${ticket.title}, ${ticket.status.label}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GlassIcon(icon: ticket.icon, color: color, size: 42),
              const SizedBox(width: AppSpacing.md - 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ticket.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        decoration: ticket.isOpen
                            ? null
                            : TextDecoration.lineThrough,
                        decorationColor: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      meta,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              StatusChip(label: ticket.status.label, color: color),
            ],
          ),
          if (ticket.assignedToName != null) ...[
            const SizedBox(height: AppSpacing.sm + 2),
            Row(
              children: [
                const SizedBox(width: 54),
                Icon(Icons.engineering_outlined,
                    size: 16, color: scheme.onSurfaceVariant),
                const SizedBox(width: 6),
                Text(
                  'Assigned to ${ticket.assignedToName}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ],
          if (action != null) ...[
            const SizedBox(height: AppSpacing.md - 4),
            action,
          ],
        ],
      ),
    );
  }
}

/// Filter chips for ticket lists, with counts.
class TicketFilterBar extends StatelessWidget {
  const TicketFilterBar({
    super.key,
    required this.tickets,
    required this.selected,
    required this.onChanged,
  });

  final List<Ticket> tickets;

  /// Null means "all".
  final TicketStatus? selected;
  final ValueChanged<TicketStatus?> onChanged;

  @override
  Widget build(BuildContext context) {
    int count(TicketStatus s) => tickets.where((t) => t.status == s).length;
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        ChoiceChip(
          label: Text('All ${tickets.length}'),
          selected: selected == null,
          onSelected: (_) => onChanged(null),
        ),
        for (final s in TicketStatus.values)
          ChoiceChip(
            label: Text('${s.label} ${count(s)}'),
            selected: selected == s,
            onSelected: (_) => onChanged(s),
          ),
      ],
    );
  }
}
