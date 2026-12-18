import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/data/ledger_repository.dart';
import '../../../core/models/ledger_entry.dart';
import '../../../core/router/routes.dart';
import '../../../core/session/membership.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/module_tile.dart';
import '../../../core/widgets/role_scaffold.dart';
import '../../common/widgets/charts.dart';

/// The EOM view (PRD Section 5): (rent + add-ons) − expenses for the last
/// six months, and where this month's money went.
class ProfitScreen extends ConsumerStatefulWidget {
  const ProfitScreen({super.key});

  @override
  ConsumerState<ProfitScreen> createState() => _ProfitScreenState();
}

class _ProfitScreenState extends ConsumerState<ProfitScreen> {
  // Fixed for the life of the screen so the provider key stays stable.
  late final DateTime _thisMonth = monthStart(DateTime.now());
  late final DateTime _from = DateTime(_thisMonth.year, _thisMonth.month - 5);
  late final DateTime _to = DateTime(_thisMonth.year, _thisMonth.month + 1);
  int? _selected;

  @override
  Widget build(BuildContext context) {
    return MembershipGate(
      title: 'Monthly profit',
      builder: (context, m) {
        final entries =
            ref.watch(ledgerRangeProvider((pgId: m.pgId, from: _from, to: _to)));
        final scheme = Theme.of(context).colorScheme;
        final theme = Theme.of(context);

        return RoleScaffold(
          eyebrow: 'Money',
          title: 'Monthly profit',
          backFallback: Routes.pgAdmin,
          children: [
            AsyncView<List<LedgerEntry>>(
              value: entries,
              loadingHeight: 260,
              data: (list) {
                final months = [
                  for (var i = 0; i < 6; i++)
                    DateTime(_from.year, _from.month + i),
                ];
                final totals = [
                  for (final mo in months)
                    MonthTotals.of(
                      mo,
                      list.where((e) =>
                          e.date.year == mo.year && e.date.month == mo.month),
                    ),
                ];
                final pick = _selected ?? 5;
                final current = totals[pick];
                final sixMonth = totals.fold<double>(0, (s, t) => s + t.profit);
                final categories = current.byCategory.entries.toList()
                  ..sort((a, b) => b.value.compareTo(a.value));

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    StatRow(
                      children: [
                        StatTile(
                          label: 'Profit, ${DateFormat.MMM().format(current.month)}',
                          value: current.profit,
                          format: rupees,
                          icon: Icons.trending_up_rounded,
                          color: current.profit < 0 ? scheme.error : null,
                        ),
                        StatTile(
                          label: 'Last 6 months',
                          value: sixMonth,
                          format: rupees,
                          icon: Icons.stacked_line_chart_rounded,
                          color: sixMonth < 0 ? scheme.error : null,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    GlassPanel(
                      padding: const EdgeInsets.all(AppSpacing.page),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Six months', style: theme.textTheme.titleLarge),
                          const SizedBox(height: 4),
                          Text(
                            'Tap a month to see its breakdown.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          LayoutBuilder(
                            builder: (context, c) => GestureDetector(
                              onTapUp: (d) => setState(() {
                                _selected = (d.localPosition.dx /
                                        (c.maxWidth / 6))
                                    .floor()
                                    .clamp(0, 5);
                              }),
                              child: GroupedBarChart(
                                highlightIndex: pick,
                                colors: [scheme.primary, scheme.tertiary],
                                groups: [
                                  for (final t in totals)
                                    BarGroup(
                                      label: DateFormat.MMM().format(t.month),
                                      values: [t.rent, t.expenses],
                                    ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Wrap(
                            spacing: AppSpacing.md,
                            children: [
                              LegendDot(color: scheme.primary, label: 'Rent in'),
                              LegendDot(color: scheme.tertiary, label: 'Expenses'),
                            ],
                          ),
                        ],
                      ),
                    ),
                    SectionLabel(
                      monthLabel(current.month),
                      actionLabel: 'Open ledger',
                      onAction: () => context.push(Routes.pgLedger),
                    ),
                    GlassPanel(
                      padding: const EdgeInsets.all(AppSpacing.page),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _Line(label: 'Rent and add-ons', value: current.rent),
                          _Line(label: 'Expenses', value: -current.expenses),
                          const Divider(height: AppSpacing.lg),
                          _Line(
                            label: 'Profit',
                            value: current.profit,
                            strong: true,
                          ),
                          if (categories.isNotEmpty) ...[
                            const SizedBox(height: AppSpacing.lg),
                            Text('Where the money went',
                                style: theme.textTheme.titleSmall),
                            const SizedBox(height: AppSpacing.sm),
                            for (final c in categories)
                              ShareBar(
                                label: categoryLabel(c.key),
                                value: rupees(c.value),
                                fraction: c.value / current.expenses,
                                color: scheme.tertiary,
                              ),
                          ],
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        );
      },
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value, this.strong = false});

  final String label;
  final double value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = strong ? theme.textTheme.titleLarge : theme.textTheme.bodyLarge;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(
            value < 0 ? '−${rupees(-value)}' : rupees(value),
            style: style?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
              color: strong && value < 0 ? theme.colorScheme.error : null,
            ),
          ),
        ],
      ),
    );
  }
}
