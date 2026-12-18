import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/ledger_repository.dart';
import '../../../core/models/ledger_entry.dart';
import '../../../core/router/routes.dart';
import '../../../core/session/membership.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/module_tile.dart';
import '../../../core/widgets/role_scaffold.dart';
import '../../common/widgets/charts.dart';
import '../widgets/ledger_entry_sheet.dart';

enum _Show { all, rent, expenses }

/// One book for the month: rent in, expenses out, and the difference.
class LedgerScreen extends ConsumerStatefulWidget {
  const LedgerScreen({super.key});

  @override
  ConsumerState<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends ConsumerState<LedgerScreen> {
  DateTime _month = monthStart(DateTime.now());
  _Show _show = _Show.all;

  @override
  Widget build(BuildContext context) {
    return MembershipGate(
      title: 'Ledger',
      builder: (context, m) {
        final range = (
          pgId: m.pgId,
          from: _month,
          to: DateTime(_month.year, _month.month + 1),
        );
        final entries = ref.watch(ledgerRangeProvider(range));
        final list = entries.value ?? const <LedgerEntry>[];
        final totals = MonthTotals.of(_month, list);
        final scheme = Theme.of(context).colorScheme;
        final shown = switch (_show) {
          _Show.all => list,
          _Show.rent => list.where((e) => e.isRent).toList(),
          _Show.expenses => list.where((e) => !e.isRent).toList(),
        };

        return RoleScaffold(
          eyebrow: 'Money',
          title: 'Ledger',
          backFallback: Routes.pgAdmin,
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => showLedgerEntrySheet(
              context,
              pgId: m.pgId,
              adminUid: m.uid,
            ),
            icon: const Icon(Icons.add_rounded),
            label: const Text('New entry'),
          ),
          children: [
            MonthSwitcher(
              month: _month,
              onChanged: (v) => setState(() => _month = v),
            ),
            const SizedBox(height: AppSpacing.md),
            StatRow(
              children: [
                StatTile(
                  label: 'Rent in',
                  value: entries.hasValue ? totals.rent : null,
                  format: rupees,
                  icon: Icons.south_west_rounded,
                ),
                StatTile(
                  label: 'Expenses',
                  value: entries.hasValue ? totals.expenses : null,
                  format: rupees,
                  icon: Icons.north_east_rounded,
                  color: scheme.tertiary,
                ),
                StatTile(
                  label: 'Net',
                  value: entries.hasValue ? totals.profit : null,
                  format: rupees,
                  icon: Icons.balance_rounded,
                  color: totals.profit < 0 ? scheme.error : null,
                ),
              ],
            ),
            const SectionLabel('Entries'),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                for (final s in _Show.values)
                  ChoiceChip(
                    label: Text(switch (s) {
                      _Show.all => 'Everything',
                      _Show.rent => 'Rent',
                      _Show.expenses => 'Expenses',
                    }),
                    selected: _show == s,
                    onSelected: (_) => setState(() => _show = s),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md - 4),
            AsyncView<List<LedgerEntry>>(
              value: entries,
              data: (_) => shown.isEmpty
                  ? EmptyState(
                      icon: Icons.menu_book_outlined,
                      title: 'Nothing recorded for ${monthLabel(_month)}',
                      message:
                          'Record rent as residents pay and expenses as you spend.',
                      actionLabel: 'New entry',
                      onAction: () => showLedgerEntrySheet(
                        context,
                        pgId: m.pgId,
                        adminUid: m.uid,
                      ),
                    )
                  : GlassList(
                      children: [
                        for (final e in shown)
                          _EntryRow(
                            entry: e,
                            onTap: () => _openEntry(context, m.pgId, e),
                          ),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _openEntry(BuildContext context, String pgId, LedgerEntry e) {
    return showGlassSheet<void>(
      context,
      title: rupees(e.amount),
      subtitle: e.isRent
          ? 'Rent from ${e.residentName ?? 'a resident'}'
          : '${categoryLabel(e.category)} expense',
      builder: (sheet) {
        final theme = Theme.of(sheet);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event_outlined),
              title: const Text('Date'),
              subtitle: Text(dateLabel(e.date)),
            ),
            if (e.forMonth != null)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_month_outlined),
                title: const Text('For the month of'),
                subtitle: Text(
                  monthLabel(DateTime.tryParse('${e.forMonth}-01') ?? e.date),
                ),
              ),
            if (e.note != null)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.notes_rounded),
                title: const Text('Note'),
                subtitle: Text(e.note!),
              ),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.colorScheme.error,
              ),
              onPressed: () async {
                final sure = await confirmAction(
                  sheet,
                  title: 'Delete this entry?',
                  message:
                      'It will no longer count toward ${monthLabel(e.date)}\'s totals.',
                  confirmLabel: 'Delete entry',
                  destructive: true,
                );
                if (!sure || !sheet.mounted) return;
                final ok = await runAction(
                  sheet,
                  () => ref.read(ledgerRepositoryProvider).delete(pgId, e.id),
                  success: 'Entry deleted',
                );
                if (ok && sheet.mounted) Navigator.of(sheet).pop();
              },
              icon: const Icon(Icons.delete_outline_rounded),
              label: const Text('Delete entry'),
            ),
          ],
        );
      },
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({required this.entry, required this.onTap});

  final LedgerEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = entry.isRent ? scheme.primary : scheme.tertiary;
    return ListTile(
      onTap: onTap,
      leading: InitialsAvatar(
        text: entry.isRent ? initials(entry.residentName ?? 'R') : '₹',
        color: color,
      ),
      title: Text(
        entry.isRent
            ? entry.residentName ?? 'Rent'
            : categoryLabel(entry.category),
      ),
      subtitle: Text(
        [dayLabel(entry.date), if (entry.note != null) entry.note!].join(', '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Text(
        '${entry.isRent ? '+' : '−'}${rupees(entry.amount)}',
        style: theme.textTheme.titleSmall?.copyWith(
          color: color,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
