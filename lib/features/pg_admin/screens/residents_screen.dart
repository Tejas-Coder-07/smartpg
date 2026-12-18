import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/functions_api.dart';
import '../../../core/data/people_repository.dart';
import '../../../core/data/pg_repository.dart';
import '../../../core/models/resident.dart';
import '../../../core/router/routes.dart';
import '../../../core/session/membership.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/phone_format.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/module_tile.dart';
import '../../../core/widgets/role_scaffold.dart';
import '../widgets/ledger_entry_sheet.dart';

/// Everyone living here: where, at what rent, and move-outs.
class ResidentsScreen extends ConsumerStatefulWidget {
  const ResidentsScreen({super.key});

  @override
  ConsumerState<ResidentsScreen> createState() => _ResidentsScreenState();
}

class _ResidentsScreenState extends ConsumerState<ResidentsScreen> {
  String _query = '';
  bool _showPast = false;

  @override
  Widget build(BuildContext context) {
    return MembershipGate(
      title: 'Residents',
      builder: (context, m) {
        final residents = ref.watch(residentsProvider(m.pgId));
        // Kept alive here so the detail sheet can name each add-on.
        ref.watch(pgProvider(m.pgId));
        return RoleScaffold(
          eyebrow: 'People',
          title: 'Residents',
          backFallback: Routes.pgAdmin,
          children: [
            TextField(
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search_rounded),
                hintText: 'Search by name or room',
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AsyncView<List<Resident>>(
              value: residents,
              data: (all) {
                bool matches(Resident r) =>
                    _query.isEmpty ||
                    r.name.toLowerCase().contains(_query) ||
                    (r.roomNumber ?? '').toLowerCase().contains(_query);
                final active = all
                    .where((r) => r.status == ResidentStatus.active && matches(r))
                    .toList();
                final past = all
                    .where((r) => r.status == ResidentStatus.left && matches(r))
                    .toList();
                final monthly = active.fold<double>(0, (s, r) => s + r.totalRent);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    StatRow(
                      children: [
                        StatTile(
                          label: 'Living here',
                          value: active.length.toDouble(),
                          icon: Icons.groups_2_outlined,
                        ),
                        StatTile(
                          label: 'Rent per month',
                          value: monthly,
                          format: rupees,
                          icon: Icons.payments_outlined,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    if (active.isEmpty)
                      EmptyState(
                        icon: Icons.groups_2_outlined,
                        title: _query.isEmpty ? 'No residents yet' : 'No one matches',
                        message: _query.isEmpty
                            ? 'Approve join requests and residents appear here.'
                            : 'Try a different name or room number.',
                      )
                    else
                      GlassList(
                        children: [
                          for (final r in active)
                            ListTile(
                              onTap: () => _open(context, m, r),
                              leading: InitialsAvatar(text: initials(r.name)),
                              title: Text(r.name),
                              subtitle: Text(r.placeLabel ?? 'No bed assigned'),
                              trailing: Text(
                                rupees(r.totalRent),
                                style: Theme.of(context).textTheme.labelLarge,
                              ),
                            ),
                        ],
                      ),
                    if (past.isNotEmpty) ...[
                      SectionLabel(
                        'Moved out',
                        actionLabel: _showPast ? 'Hide' : 'Show ${past.length}',
                        onAction: () => setState(() => _showPast = !_showPast),
                      ),
                      AnimatedSize(
                        duration: AppMotion.medium,
                        curve: AppMotion.enter,
                        alignment: Alignment.topCenter,
                        child: _showPast
                            ? GlassList(
                                children: [
                                  for (final r in past)
                                    ListTile(
                                      leading: InitialsAvatar(
                                        text: initials(r.name),
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant,
                                      ),
                                      title: Text(r.name),
                                      subtitle: Text(PhoneFormat.pretty(r.phone)),
                                    ),
                                ],
                              )
                            : const SizedBox(width: double.infinity),
                      ),
                    ],
                  ],
                );
              },
            ),
          ],
        );
      },
    );
  }

  Future<void> _open(BuildContext context, Membership m, Resident r) {
    final pg = ref.read(pgProvider(m.pgId)).value;
    final addonNames = pg?.addons
            .where((a) => r.addonIds.contains(a.id))
            .map((a) => a.name)
            .join(', ') ??
        '';
    return showGlassSheet<void>(
      context,
      title: r.name,
      subtitle: r.placeLabel,
      builder: (sheet) {
        final theme = Theme.of(sheet);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.phone_outlined),
              title: Text(PhoneFormat.pretty(r.phone)),
              trailing: IconButton(
                tooltip: 'Copy number',
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: r.phone));
                  showToast(sheet, 'Number copied');
                },
                icon: const Icon(Icons.copy_rounded),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.payments_outlined),
              title: Text('${rupees(r.totalRent)} a month'),
              subtitle: Text(
                addonNames.isEmpty
                    ? 'Base rent ${rupees(r.baseRent)}'
                    : 'Base ${rupees(r.baseRent)} plus $addonNames',
              ),
            ),
            if (r.joinedAt != null)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_available_outlined),
                title: Text('Joined ${dateLabel(r.joinedAt!)}'),
              ),
            const SizedBox(height: AppSpacing.md),
            FilledButton.icon(
              onPressed: () {
                Navigator.of(sheet).pop();
                showLedgerEntrySheet(
                  context,
                  pgId: m.pgId,
                  adminUid: m.uid,
                  resident: r,
                );
              },
              icon: const Icon(Icons.south_west_rounded),
              label: const Text('Record rent payment'),
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.colorScheme.error,
              ),
              onPressed: () async {
                final sure = await confirmAction(
                  sheet,
                  title: 'Move ${r.name} out?',
                  message:
                      'Their bed is freed and they lose access to this PG. Their payment history stays in the ledger.',
                  confirmLabel: 'Move out',
                  destructive: true,
                );
                if (!sure || !sheet.mounted) return;
                final ok = await runAction(
                  sheet,
                  () => ref
                      .read(functionsApiProvider)
                      .moveOutResident(pgId: m.pgId, residentUid: r.uid),
                  success: '${r.name} moved out',
                );
                if (ok && sheet.mounted) Navigator.of(sheet).pop();
              },
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Move out'),
            ),
          ],
        );
      },
    );
  }
}
