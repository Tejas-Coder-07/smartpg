import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/operations_repository.dart';
import '../../../core/data/people_repository.dart';
import '../../../core/models/ticket.dart';
import '../../../core/router/routes.dart';
import '../../../core/session/membership.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/role_scaffold.dart';
import '../../common/widgets/ticket_card.dart';

/// Report something broken or dirty, then watch it get fixed.
class ResidentTicketsScreen extends ConsumerWidget {
  const ResidentTicketsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MembershipGate(
      title: 'Tickets',
      builder: (context, m) {
        final tickets = ref.watch(myTicketsProvider(m));
        void raise() => showGlassSheet<void>(
              context,
              title: 'Report an issue',
              subtitle: 'Your admin sees it right away and assigns someone.',
              builder: (_) => _RaiseForm(m: m),
            );
        return RoleScaffold(
          eyebrow: 'Resident',
          title: 'Tickets',
          backFallback: Routes.resident,
          floatingActionButton: FloatingActionButton.extended(
            onPressed: raise,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Report an issue'),
          ),
          children: [
            AsyncView<List<Ticket>>(
              value: tickets,
              data: (list) => list.isEmpty
                  ? EmptyState(
                      icon: Icons.handyman_outlined,
                      title: 'Nothing reported',
                      message: 'Leaky tap, flickering light, room needs cleaning? Report it here.',
                      actionLabel: 'Report an issue',
                      onAction: raise,
                    )
                  : Column(
                      children: [
                        for (final t in list)
                          Padding(
                            padding: const EdgeInsets.only(bottom: AppSpacing.md - 4),
                            child: TicketCard(
                              ticket: t,
                              showRaisedBy: false,
                              onTap: () => _details(context, t),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _details(BuildContext context, Ticket t) {
    return showGlassSheet<void>(
      context,
      title: t.title,
      subtitle: '${t.categoryLabel}, reported ${whenLabel(t.createdAt).toLowerCase()}',
      builder: (sheet) {
        final theme = Theme.of(sheet);
        final steps = [
          ('Reported', true),
          (t.assignedToName == null ? 'Waiting to be assigned' : 'Assigned to ${t.assignedToName}', t.assignedTo != null || !t.isOpen),
          ('Being worked on', t.status != TicketStatus.pending),
          (t.resolvedAt == null ? 'Resolved' : 'Resolved ${whenLabel(t.resolvedAt!).toLowerCase()}', !t.isOpen),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (t.description.isNotEmpty) ...[
              Text(t.description, style: theme.textTheme.bodyLarge),
              const SizedBox(height: AppSpacing.lg - 4),
            ],
            for (final (label, done) in steps)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm + 2),
                child: Row(
                  children: [
                    Icon(
                      done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                      color: done ? theme.colorScheme.primary : theme.colorScheme.outline,
                    ),
                    const SizedBox(width: AppSpacing.md - 4),
                    Expanded(
                      child: Text(
                        label,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: done ? null : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _RaiseForm extends ConsumerStatefulWidget {
  const _RaiseForm({required this.m});

  final Membership m;

  @override
  ConsumerState<_RaiseForm> createState() => _RaiseFormState();
}

class _RaiseFormState extends ConsumerState<_RaiseForm> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _details = TextEditingController();
  String _category = 'plumbing';
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _details.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final me = ref.read(myResidentProvider(widget.m)).value;
    final ok = await runAction(
      context,
      () => ref.read(operationsRepositoryProvider).raiseTicket(
            widget.m.pgId,
            uid: widget.m.uid,
            name: me?.name ?? 'Resident',
            roomNumber: me?.roomNumber,
            title: _title.text,
            description: _details.text,
            category: _category,
          ),
      success: 'Reported. You\'ll see updates here.',
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Kept alive so the ticket carries the resident's name and room.
    ref.watch(myResidentProvider(widget.m));
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('What kind of issue?', style: theme.textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final c in ticketCategories.entries)
                ChoiceChip(
                  avatar: Icon(c.value.$2, size: 18),
                  label: Text(c.value.$1),
                  selected: _category == c.key,
                  onSelected: (_) => setState(() => _category = c.key),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          TextFormField(
            controller: _title,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'What\'s wrong?',
              hintText: 'Bathroom tap is leaking',
            ),
            validator: (v) => (v ?? '').trim().isEmpty ? 'Describe the issue in a few words' : null,
          ),
          const SizedBox(height: AppSpacing.md),
          TextFormField(
            controller: _details,
            textCapitalization: TextCapitalization.sentences,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'More details (optional)',
              hintText: 'Since yesterday night, drips constantly',
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton(
            onPressed: _saving ? null : _submit,
            child: _saving
                ? const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : const Text('Report issue'),
          ),
        ],
      ),
    );
  }
}
