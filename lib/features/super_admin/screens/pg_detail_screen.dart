import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/pg_repository.dart';
import '../../../core/models/pg.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/module_tile.dart';
import '../../../core/widgets/pg_summary_card.dart';
import '../../../core/widgets/role_scaffold.dart';

/// One PG's metadata and subscription. Change the plan or status here.
class SaPgDetailScreen extends ConsumerWidget {
  const SaPgDetailScreen({super.key, required this.pgId});

  final String pgId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pg = ref.watch(pgProvider(pgId));
    PgListing? listing;
    for (final l in ref.watch(directoryProvider).value ?? const <PgListing>[]) {
      if (l.pgId == pgId) listing = l;
    }
    final theme = Theme.of(context);
    final l = listing;

    return RoleScaffold(
      eyebrow: 'PG',
      title: pg.value?.name ?? 'PG',
      backFallback: Routes.superAdmin,
      children: [
        PgSummaryCard(
          pgId: pgId,
          eyebrow: 'Since ${dateLabel(pg.value?.createdAt ?? DateTime.now())}',
          footer: l == null || l.totalBeds == 0
              ? null
              : HeroFact(
                  icon: Icons.bed_rounded,
                  text: '${l.totalBeds - l.vacantBeds} of ${l.totalBeds} beds filled',
                ),
        ),
        const SectionLabel('Subscription'),
        AsyncView<Pg?>(
          value: pg,
          data: (p) => p == null
              ? const EmptyState(
                  icon: Icons.domain_disabled_outlined,
                  title: 'This PG was deleted',
                  message: 'It no longer exists on the platform.',
                )
              : _SubscriptionEditor(
                  key: ValueKey('${p.plan}${p.status}'),
                  pg: p,
                ),
        ),
        const SectionLabel('At a glance'),
        GlassPanel(
          child: Column(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.admin_panel_settings_outlined),
                title: Text('${pg.value?.adminUids.length ?? 0} admin(s)'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.sell_outlined),
                title: Text(
                  pg.value?.startingRent == null
                      ? 'Rent not set yet'
                      : 'Rent from ${rupees(pg.value!.startingRent!)}',
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.visibility_outlined),
                title: Text(l == null ? 'Not listed in search' : 'Listed in search'),
                subtitle: Text(
                  'Residents, rent and tickets inside this PG are private to it.',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SubscriptionEditor extends ConsumerStatefulWidget {
  const _SubscriptionEditor({super.key, required this.pg});

  final Pg pg;

  @override
  ConsumerState<_SubscriptionEditor> createState() => _SubscriptionEditorState();
}

class _SubscriptionEditorState extends ConsumerState<_SubscriptionEditor> {
  late SubscriptionPlan _plan = widget.pg.plan;
  late SubscriptionStatus _status = widget.pg.status;
  bool _saving = false;

  bool get _dirty => _plan != widget.pg.plan || _status != widget.pg.status;

  Future<void> _save() async {
    if (_status == SubscriptionStatus.cancelled &&
        widget.pg.status != SubscriptionStatus.cancelled) {
      final sure = await confirmAction(
        context,
        title: 'Cancel ${widget.pg.name}?',
        message: 'It disappears from resident search. Its data is kept.',
        confirmLabel: 'Cancel subscription',
        destructive: true,
      );
      if (!sure || !mounted) return;
    }
    setState(() => _saving = true);
    await runAction(
      context,
      () => ref
          .read(pgRepositoryProvider)
          .updateSubscription(widget.pg.id, plan: _plan, status: _status),
      success: 'Subscription updated',
    );
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassPanel(
      padding: const EdgeInsets.all(AppSpacing.page),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Plan', style: theme.textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          SegmentedButton<SubscriptionPlan>(
            segments: [
              for (final p in SubscriptionPlan.values)
                ButtonSegment(value: p, label: Text(p.label)),
            ],
            selected: {_plan},
            onSelectionChanged: (s) => setState(() => _plan = s.first),
          ),
          const SizedBox(height: AppSpacing.md),
          Text('Status', style: theme.textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final s in SubscriptionStatus.values)
                ChoiceChip(
                  label: Text(s.label),
                  selected: _status == s,
                  onSelected: (_) => setState(() => _status = s),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton(
            onPressed: !_dirty || _saving ? null : _save,
            child: _saving
                ? const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : Text(_dirty ? 'Save changes' : 'No changes'),
          ),
        ],
      ),
    );
  }
}
