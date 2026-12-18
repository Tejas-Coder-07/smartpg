import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/operations_repository.dart';
import '../../../core/models/operations.dart';
import '../../../core/router/routes.dart';
import '../../../core/session/membership.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/role_scaffold.dart';
import '../../common/widgets/notice_card.dart';

/// Post to every resident's and staff member's notice board.
class AdminNoticesScreen extends ConsumerWidget {
  const AdminNoticesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MembershipGate(
      title: 'Notices',
      builder: (context, m) {
        final notices = ref.watch(noticesProvider(m.pgId));
        void post() => showGlassSheet<void>(
              context,
              title: 'Post a notice',
              subtitle: 'Everyone in your PG sees it on their home screen.',
              builder: (_) => _NoticeForm(pgId: m.pgId),
            );
        return RoleScaffold(
          eyebrow: 'Operations',
          title: 'Notices',
          backFallback: Routes.pgAdmin,
          floatingActionButton: FloatingActionButton.extended(
            onPressed: post,
            icon: const Icon(Icons.campaign_outlined),
            label: const Text('Post notice'),
          ),
          children: [
            AsyncView<List<Notice>>(
              value: notices,
              data: (list) => list.isEmpty
                  ? EmptyState(
                      icon: Icons.campaign_outlined,
                      title: 'The board is empty',
                      message: 'Water cuts, rent dates, house rules: post them here.',
                      actionLabel: 'Post a notice',
                      onAction: post,
                    )
                  : Column(
                      children: [
                        for (final n in list)
                          Padding(
                            padding: const EdgeInsets.only(bottom: AppSpacing.md - 4),
                            child: NoticeCard(
                              notice: n,
                              onTap: () => _manage(context, ref, m.pgId, n),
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

  Future<void> _manage(BuildContext context, WidgetRef ref, String pgId, Notice n) {
    final repo = ref.read(operationsRepositoryProvider);
    return showGlassSheet<void>(
      context,
      title: n.title,
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (n.body.isNotEmpty) ...[
            Text(n.body, style: Theme.of(sheet).textTheme.bodyLarge),
            const SizedBox(height: AppSpacing.lg),
          ],
          FilledButton.tonalIcon(
            onPressed: () async {
              final ok = await runAction(
                sheet,
                () => repo.setNoticePinned(pgId, n.id, !n.pinned),
                success: n.pinned ? 'Unpinned' : 'Pinned to the top',
              );
              if (ok && sheet.mounted) Navigator.of(sheet).pop();
            },
            icon: Icon(n.pinned ? Icons.push_pin_outlined : Icons.push_pin_rounded),
            label: Text(n.pinned ? 'Unpin' : 'Pin to the top'),
          ),
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Theme.of(sheet).colorScheme.error,
            ),
            onPressed: () async {
              final sure = await confirmAction(
                sheet,
                title: 'Delete this notice?',
                message: 'It disappears from everyone\'s board.',
                confirmLabel: 'Delete notice',
                destructive: true,
              );
              if (!sure || !sheet.mounted) return;
              final ok = await runAction(
                sheet,
                () => repo.deleteNotice(pgId, n.id),
                success: 'Notice deleted',
              );
              if (ok && sheet.mounted) Navigator.of(sheet).pop();
            },
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('Delete notice'),
          ),
        ],
      ),
    );
  }
}

class _NoticeForm extends ConsumerStatefulWidget {
  const _NoticeForm({required this.pgId});

  final String pgId;

  @override
  ConsumerState<_NoticeForm> createState() => _NoticeFormState();
}

class _NoticeFormState extends ConsumerState<_NoticeForm> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _body = TextEditingController();
  bool _pinned = false;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _post() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final ok = await runAction(
      context,
      () => ref.read(operationsRepositoryProvider).postNotice(
            widget.pgId,
            title: _title.text,
            body: _body.text,
            pinned: _pinned,
          ),
      success: 'Notice posted',
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _title,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Headline',
              hintText: 'No water 10 AM to 1 PM on Sunday',
            ),
            validator: (v) => (v ?? '').trim().isEmpty ? 'Add a headline' : null,
          ),
          const SizedBox(height: AppSpacing.md),
          TextFormField(
            controller: _body,
            textCapitalization: TextCapitalization.sentences,
            minLines: 3,
            maxLines: 8,
            decoration: const InputDecoration(labelText: 'Details (optional)'),
          ),
          const SizedBox(height: AppSpacing.sm),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _pinned,
            onChanged: (v) => setState(() => _pinned = v),
            title: const Text('Pin to the top'),
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton(
            onPressed: _saving ? null : _post,
            child: _saving
                ? const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : const Text('Post notice'),
          ),
        ],
      ),
    );
  }
}
