import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/ledger_repository.dart';
import '../../../core/data/people_repository.dart';
import '../../../core/data/pg_repository.dart';
import '../../../core/models/ledger_entry.dart';
import '../../../core/models/resident.dart';
import '../../../core/router/routes.dart';
import '../../../core/session/membership.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/module_tile.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/role_scaffold.dart';
import '../widgets/rent_status.dart';

/// What a resident pays, whether this month is settled, how to pay, and
/// every payment the admin has recorded.
class RentScreen extends ConsumerWidget {
  const RentScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MembershipGate(
      title: 'Rent',
      builder: (context, m) {
        final me = ref.watch(myResidentProvider(m));
        final ledger = ref.watch(residentLedgerProvider(m));
        final pg = ref.watch(pgProvider(m.pgId)).value;
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;

        return RoleScaffold(
          eyebrow: 'Resident',
          title: 'Rent',
          backFallback: Routes.resident,
          children: [
            AsyncView<Resident?>(
              value: me,
              loadingHeight: 180,
              data: (r) {
                if (r == null) {
                  return const EmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: 'No rent on record',
                    message: 'Your PG admin sets your rent when they approve you.',
                  );
                }
                final entries = ledger.value ?? const <LedgerEntry>[];
                final status = RentStatus.of(r, entries, DateTime.now());
                final addons = pg?.addons
                        .where((a) => r.addonIds.contains(a.id))
                        .toList() ??
                    const [];
                final color = status.isPaid
                    ? scheme.primary
                    : status.isLate(DateTime.now())
                        ? scheme.error
                        : scheme.tertiary;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    GlassPanel(
                      padding: const EdgeInsets.all(AppSpacing.page),
                      tint: color,
                      tintStrength: 0.08,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  monthLabel(status.month),
                                  style: theme.textTheme.titleMedium,
                                ),
                              ),
                              StatusChip(
                                label: status.isPaid
                                    ? 'Paid'
                                    : status.isPartial
                                        ? 'Part paid'
                                        : status.isLate(DateTime.now())
                                            ? 'Overdue'
                                            : 'Due by the 5th',
                                color: color,
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          CountUp(
                            value: status.isPaid ? status.due : status.remaining,
                            format: rupees,
                            style: theme.textTheme.displaySmall?.copyWith(color: color),
                          ),
                          Text(
                            status.isPaid
                                ? 'Paid in full. Thank you.'
                                : status.isPartial
                                    ? '${rupees(status.paid)} of ${rupees(status.due)} paid'
                                    : 'left to pay this month',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(
                                begin: 0,
                                end: status.due == 0
                                    ? 0
                                    : (status.paid / status.due).clamp(0, 1),
                              ),
                              duration: const Duration(milliseconds: 900),
                              curve: Curves.easeOutCubic,
                              builder: (context, v, _) => LinearProgressIndicator(
                                value: v,
                                minHeight: 10,
                                color: color,
                                backgroundColor: color.withValues(alpha: 0.14),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SectionLabel('Your monthly rent'),
                    GlassPanel(
                      child: Column(
                        children: [
                          _Row(label: 'Base rent', value: rupees(r.baseRent)),
                          for (final a in addons)
                            _Row(label: a.name, value: rupees(a.price)),
                          const Divider(height: AppSpacing.lg),
                          _Row(
                            label: 'Total',
                            value: rupees(r.totalRent),
                            strong: true,
                          ),
                        ],
                      ),
                    ),
                    const SectionLabel('How to pay'),
                    GlassPanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (pg?.upiId != null) ...[
                            Row(
                              children: [
                                const GlassIcon(icon: Icons.qr_code_2_rounded),
                                const SizedBox(width: AppSpacing.md - 4),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('UPI', style: theme.textTheme.labelMedium),
                                      SelectableText(
                                        pg!.upiId!,
                                        style: theme.textTheme.titleMedium,
                                      ),
                                    ],
                                  ),
                                ),
                                FilledButton.tonalIcon(
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size(0, 44),
                                  ),
                                  onPressed: () {
                                    Clipboard.setData(ClipboardData(text: pg.upiId!));
                                    showToast(context, 'UPI ID copied. Paste it in your UPI app.');
                                  },
                                  icon: const Icon(Icons.copy_rounded, size: 18),
                                  label: const Text('Copy'),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.md - 4),
                          ],
                          Text(
                            pg?.upiId != null
                                ? 'After paying, tell your admin. Your payment shows up here once they record it.'
                                : 'Pay your admin directly. Your payment shows up here once they record it.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SectionLabel('Payment history'),
                    AsyncView<List<LedgerEntry>>(
                      value: ledger,
                      data: (list) => list.isEmpty
                          ? const EmptyState(
                              icon: Icons.history_rounded,
                              title: 'No payments yet',
                              message: 'Each payment your admin records appears here.',
                            )
                          : GlassList(
                              children: [
                                for (final e in list)
                                  ListTile(
                                    leading: InitialsAvatar(text: '₹'),
                                    title: Text(
                                      e.forMonth == null
                                          ? 'Rent'
                                          : 'Rent for ${monthLabel(DateTime.tryParse('${e.forMonth}-01') ?? e.date)}',
                                    ),
                                    subtitle: Text(
                                      [dateLabel(e.date), if (e.note != null) e.note!].join(', '),
                                    ),
                                    trailing: Text(
                                      rupees(e.amount),
                                      style: theme.textTheme.titleSmall?.copyWith(
                                        color: scheme.primary,
                                      ),
                                    ),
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
      },
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value, this.strong = false});

  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = strong ? theme.textTheme.titleMedium : theme.textTheme.bodyLarge;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(
            value,
            style: style?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
