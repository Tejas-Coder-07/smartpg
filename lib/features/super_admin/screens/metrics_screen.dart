import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/data/pg_repository.dart';
import '../../../core/models/pg.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/module_tile.dart';
import '../../../core/widgets/role_scaffold.dart';
import '../../common/widgets/charts.dart';
import '../widgets/pg_row.dart';

/// Growth and occupancy across the platform — from PG metadata and the
/// public directory only, never from inside a tenant.
class PlatformMetricsScreen extends ConsumerWidget {
  const PlatformMetricsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pgs = ref.watch(allPgsProvider);
    final directory = ref.watch(directoryProvider).value ?? const <PgListing>[];
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final beds = directory.fold<int>(0, (n, l) => n + l.totalBeds);
    final vacant = directory.fold<int>(0, (n, l) => n + l.vacantBeds);

    return RoleScaffold(
      eyebrow: 'Platform',
      title: 'Platform metrics',
      backFallback: Routes.superAdmin,
      children: [
        StatRow(
          children: [
            StatTile(
              label: 'Beds listed',
              value: beds.toDouble(),
              icon: Icons.bed_outlined,
            ),
            StatTile(
              label: 'Occupancy',
              value: beds == 0 ? null : (beds - vacant) / beds * 100,
              format: (v) => '${v.round()}%',
              icon: Icons.donut_large_rounded,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        AsyncView<List<Pg>>(
          value: pgs,
          loadingHeight: 240,
          data: (all) {
            final now = monthStart(DateTime.now());
            final months = [
              for (var i = 5; i >= 0; i--) DateTime(now.year, now.month - i),
            ];
            final perMonth = [
              for (final m in months)
                all
                    .where((p) =>
                        p.createdAt.year == m.year && p.createdAt.month == m.month)
                    .length
                    .toDouble(),
            ];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GlassPanel(
                  padding: const EdgeInsets.all(AppSpacing.page),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('New PGs per month', style: theme.textTheme.titleLarge),
                      const SizedBox(height: AppSpacing.md),
                      GroupedBarChart(
                        height: 170,
                        colors: [scheme.primary],
                        highlightIndex: 5,
                        groups: [
                          for (var i = 0; i < months.length; i++)
                            BarGroup(
                              label: DateFormat.MMM().format(months[i]),
                              values: [perMonth[i]],
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SectionLabel('By subscription'),
                GlassPanel(
                  padding: const EdgeInsets.all(AppSpacing.page),
                  child: Column(
                    children: [
                      for (final s in SubscriptionStatus.values)
                        ShareBar(
                          label: s.label,
                          value: '${all.where((p) => p.status == s).length}',
                          fraction: all.isEmpty
                              ? 0
                              : all.where((p) => p.status == s).length / all.length,
                          color: subscriptionColor(scheme, s),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}
