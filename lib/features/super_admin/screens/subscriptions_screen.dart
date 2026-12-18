import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/pg_repository.dart';
import '../../../core/models/pg.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/role_scaffold.dart';
import '../widgets/pg_row.dart';

/// Every PG by subscription status: who's paying, who's trialling, who's
/// overdue.
class SubscriptionsScreen extends ConsumerStatefulWidget {
  const SubscriptionsScreen({super.key});

  @override
  ConsumerState<SubscriptionsScreen> createState() => _SubscriptionsScreenState();
}

class _SubscriptionsScreenState extends ConsumerState<SubscriptionsScreen> {
  SubscriptionStatus? _filter;

  @override
  Widget build(BuildContext context) {
    final pgs = ref.watch(allPgsProvider);
    final all = pgs.value ?? const <Pg>[];
    final shown = _filter == null ? all : all.where((p) => p.status == _filter).toList();
    int count(SubscriptionStatus s) => all.where((p) => p.status == s).length;
    final monthly = all.where((p) => p.plan == SubscriptionPlan.monthly).length;

    return RoleScaffold(
      eyebrow: 'Platform',
      title: 'Subscriptions',
      backFallback: Routes.superAdmin,
      children: [
        StatRow(
          children: [
            StatTile(
              label: 'Monthly plans',
              value: pgs.hasValue ? monthly.toDouble() : null,
              icon: Icons.calendar_view_month_rounded,
            ),
            StatTile(
              label: 'Yearly plans',
              value: pgs.hasValue ? (all.length - monthly).toDouble() : null,
              icon: Icons.event_repeat_rounded,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            ChoiceChip(
              label: Text('All ${all.length}'),
              selected: _filter == null,
              onSelected: (_) => setState(() => _filter = null),
            ),
            for (final s in SubscriptionStatus.values)
              ChoiceChip(
                label: Text('${s.label} ${count(s)}'),
                selected: _filter == s,
                onSelected: (_) => setState(() => _filter = s),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        AsyncView<List<Pg>>(
          value: pgs,
          data: (_) => shown.isEmpty
              ? const EmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: 'No PGs here',
                  message: 'No PG has this subscription status right now.',
                )
              : GlassList(
                  children: [
                    for (final pg in shown)
                      PgRow(pg: pg, onTap: () => context.push(Routes.saPg(pg.id))),
                  ],
                ),
        ),
      ],
    );
  }
}
