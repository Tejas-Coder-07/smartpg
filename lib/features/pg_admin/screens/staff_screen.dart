import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/functions_api.dart';
import '../../../core/data/people_repository.dart';
import '../../../core/models/operations.dart';
import '../../../core/router/routes.dart';
import '../../../core/session/membership.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/phone_format.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/role_scaffold.dart';

const _titles = ['Cook', 'Housekeeping', 'Security', 'Maintenance', 'Manager'];

/// The people who keep the PG running, and who's on shift right now.
class StaffScreen extends ConsumerWidget {
  const StaffScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MembershipGate(
      title: 'Staff',
      builder: (context, m) {
        final staff = ref.watch(staffProvider(m.pgId));
        final list = staff.value ?? const <StaffMember>[];
        final onShift = list.where((s) => s.clockedIn).length;
        void add() => showGlassSheet<void>(
              context,
              title: 'Add staff',
              subtitle: 'They sign in with this number and see only their shift and tasks.',
              builder: (_) => _AddStaffForm(pgId: m.pgId),
            );

        return RoleScaffold(
          eyebrow: 'People',
          title: 'Staff',
          backFallback: Routes.pgAdmin,
          floatingActionButton: FloatingActionButton.extended(
            onPressed: add,
            icon: const Icon(Icons.person_add_alt_rounded),
            label: const Text('Add staff'),
          ),
          children: [
            StatRow(
              children: [
                StatTile(
                  label: 'Staff',
                  value: staff.hasValue ? list.length.toDouble() : null,
                  icon: Icons.badge_outlined,
                ),
                StatTile(
                  label: 'On shift now',
                  value: staff.hasValue ? onShift.toDouble() : null,
                  icon: Icons.schedule_rounded,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            AsyncView<List<StaffMember>>(
              value: staff,
              data: (_) => list.isEmpty
                  ? EmptyState(
                      icon: Icons.badge_outlined,
                      title: 'No staff yet',
                      message: 'Add your cook, cleaners and security so you can assign tickets.',
                      actionLabel: 'Add staff',
                      onAction: add,
                    )
                  : GlassList(
                      children: [
                        for (final s in list)
                          ListTile(
                            onTap: () => _open(context, ref, m.pgId, s),
                            leading: _ShiftAvatar(member: s),
                            title: Text(s.name),
                            subtitle: Text(
                              s.clockedIn
                                  ? '${s.title}, on shift since ${timeLabel(s.lastClockAt ?? DateTime.now())}'
                                  : s.lastClockAt == null
                                      ? '${s.title}, hasn\'t clocked in yet'
                                      : '${s.title}, off since ${whenLabel(s.lastClockAt!).toLowerCase()}',
                            ),
                            trailing: const Icon(Icons.chevron_right_rounded),
                          ),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _open(BuildContext context, WidgetRef ref, String pgId, StaffMember s) {
    return showGlassSheet<void>(
      context,
      title: s.name,
      subtitle: s.title,
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.phone_outlined),
            title: Text(PhoneFormat.pretty(s.phone)),
            trailing: IconButton(
              tooltip: 'Copy number',
              onPressed: () {
                Clipboard.setData(ClipboardData(text: s.phone));
                showToast(sheet, 'Number copied');
              },
              icon: const Icon(Icons.copy_rounded),
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              s.clockedIn ? Icons.play_circle_outline : Icons.pause_circle_outline,
            ),
            title: Text(s.clockedIn ? 'On shift' : 'Off shift'),
          ),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Theme.of(sheet).colorScheme.error,
            ),
            onPressed: () async {
              final sure = await confirmAction(
                sheet,
                title: 'Remove ${s.name}?',
                message:
                    'They lose access to this PG. Their open tickets go back to unassigned.',
                confirmLabel: 'Remove',
                destructive: true,
              );
              if (!sure || !sheet.mounted) return;
              final ok = await runAction(
                sheet,
                () => ref
                    .read(functionsApiProvider)
                    .removeStaffMember(pgId: pgId, staffUid: s.uid),
                success: '${s.name} removed',
              );
              if (ok && sheet.mounted) Navigator.of(sheet).pop();
            },
            icon: const Icon(Icons.person_remove_alt_1_outlined),
            label: const Text('Remove from staff'),
          ),
        ],
      ),
    );
  }
}

class _ShiftAvatar extends StatelessWidget {
  const _ShiftAvatar({required this.member});

  final StaffMember member;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        InitialsAvatar(text: initials(member.name)),
        Positioned(
          right: -1,
          bottom: -1,
          child: AnimatedContainer(
            duration: AppMotion.medium,
            width: 13,
            height: 13,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: member.clockedIn ? AppColors.brandBright : scheme.outline,
              border: Border.all(color: scheme.surface, width: 2),
              boxShadow: member.clockedIn
                  ? [const BoxShadow(color: AppColors.brandBright, blurRadius: 6)]
                  : null,
            ),
          ),
        ),
      ],
    );
  }
}

class _AddStaffForm extends ConsumerStatefulWidget {
  const _AddStaffForm({required this.pgId});

  final String pgId;

  @override
  ConsumerState<_AddStaffForm> createState() => _AddStaffFormState();
}

class _AddStaffFormState extends ConsumerState<_AddStaffForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  String _title = _titles.first;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final ok = await runAction(
      context,
      () => ref.read(functionsApiProvider).addStaffMember(
            pgId: widget.pgId,
            phone: PhoneFormat.toE164(_phone.text),
            name: _name.text.trim(),
            title: _title,
          ),
      success: '${_name.text.trim()} added. They can sign in now.',
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _name,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Name'),
            validator: (v) => (v ?? '').trim().isEmpty ? 'Enter their name' : null,
          ),
          const SizedBox(height: AppSpacing.md),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
            decoration: const InputDecoration(
              labelText: 'Mobile number',
              prefixText: '+91 ',
            ),
            validator: (v) => PhoneFormat.validate(v ?? ''),
          ),
          const SizedBox(height: AppSpacing.md),
          Text('Role', style: theme.textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final t in _titles)
                ChoiceChip(
                  label: Text(t),
                  selected: _title == t,
                  onSelected: (_) => setState(() => _title = t),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : const Text('Add staff member'),
          ),
        ],
      ),
    );
  }
}
