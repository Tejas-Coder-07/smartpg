import 'package:flutter/material.dart';

import '../../../core/models/pg.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/feedback.dart';

Color subscriptionColor(ColorScheme scheme, SubscriptionStatus s) => switch (s) {
      SubscriptionStatus.trial => scheme.tertiary,
      SubscriptionStatus.active => scheme.primary,
      SubscriptionStatus.pastDue => scheme.error,
      SubscriptionStatus.cancelled => scheme.onSurfaceVariant,
    };

/// A PG in the platform list: initial, name, address, since, status.
class PgRow extends StatelessWidget {
  const PgRow({super.key, required this.pg, required this.onTap});

  final Pg pg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      onTap: onTap,
      leading: InitialsAvatar(text: initials(pg.name)),
      title: Text(pg.name),
      subtitle: Text(
        [
          if (pg.address.isNotEmpty) pg.address,
          'since ${dateLabel(pg.createdAt)}',
        ].join(', '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: StatusChip(
        label: pg.status.label,
        color: subscriptionColor(scheme, pg.status),
      ),
    );
  }
}
