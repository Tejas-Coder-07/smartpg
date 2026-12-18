import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/pg_repository.dart';
import '../../../core/models/pg.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/info_banner.dart';
import '../../../core/widgets/module_tile.dart';
import '../../../core/widgets/role_scaffold.dart';
import '../widgets/pg_row.dart';

/// Platform owner's view: every PG's metadata and subscription, nothing
/// inside a PG. The Super Admin has no read access to any PG's residents or
/// ledger subcollections; that boundary is enforced in firestore.rules, not
/// left out of the UI as an afterthought (PRD Section 3: "No access to
/// private tenant data").
class SuperAdminDashboardScreen extends ConsumerWidget {
  const SuperAdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pgs = ref.watch(allPgsProvider);
    final list = pgs.value;
    double? count(bool Function(Pg) where) =>
        list?.where(where).length.toDouble();
    final scheme = Theme.of(context).colorScheme;
    void open(String route) => context.push(route);

    return RoleScaffold(
      eyebrow: 'Super Admin',
      title: greetingFor(DateTime.now()),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => open(Routes.saProvision),
        icon: const Icon(Icons.add_business_outlined),
        label: const Text('Provision a PG'),
      ),
      children: [
        StatRow(
          children: [
            StatTile(
              label: 'PGs',
              value: count((_) => true),
              icon: Icons.apartment_rounded,
              onTap: () => open(Routes.saMetrics),
            ),
            StatTile(
              label: 'Active',
              value: count((p) => p.status == SubscriptionStatus.active),
              icon: Icons.verified_outlined,
              onTap: () => open(Routes.saSubscriptions),
            ),
            StatTile(
              label: 'On trial',
              value: count((p) => p.status == SubscriptionStatus.trial),
              icon: Icons.hourglass_top_rounded,
              color: scheme.tertiary,
              onTap: () => open(Routes.saSubscriptions),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        const InfoBanner(
          icon: Icons.shield_outlined,
          title: 'Tenant data stays private',
          message:
              'You see each PG\'s name and subscription only. Residents, rent and tickets are blocked by security rules, not just hidden.',
        ),
        const SectionLabel('Platform'),
        ModuleGrid(
          children: [
            ModuleTile(
              icon: Icons.add_business_outlined,
              title: 'Provision a PG',
              description: 'Create a PG and hand it to its first admin.',
              onTap: () => open(Routes.saProvision),
            ),
            ModuleTile(
              icon: Icons.receipt_long_outlined,
              title: 'Subscriptions',
              description: 'Plans, renewals and overdue PGs.',
              badge: (count((p) => p.status == SubscriptionStatus.pastDue) ?? 0) > 0
                  ? '${count((p) => p.status == SubscriptionStatus.pastDue)!.round()} overdue'
                  : null,
              onTap: () => open(Routes.saSubscriptions),
            ),
            ModuleTile(
              icon: Icons.query_stats_rounded,
              title: 'Platform metrics',
              description: 'Growth and occupancy across all PGs.',
              onTap: () => open(Routes.saMetrics),
            ),
          ],
        ),
        const SectionLabel('All PGs'),
        AsyncView<List<Pg>>(
          value: pgs,
          data: (all) => all.isEmpty
              ? EmptyState(
                  icon: Icons.apartment_outlined,
                  title: 'No PGs yet',
                  message: 'PGs you provision appear here.',
                  actionLabel: 'Provision a PG',
                  onAction: () => open(Routes.saProvision),
                )
              : GlassList(
                  children: [
                    for (final pg in all)
                      PgRow(pg: pg, onTap: () => open(Routes.saPg(pg.id))),
                  ],
                ),
        ),
      ],
    );
  }
}
