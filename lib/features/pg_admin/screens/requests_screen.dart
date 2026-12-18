import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/functions_api.dart';
import '../../../core/data/people_repository.dart';
import '../../../core/data/pg_repository.dart';
import '../../../core/data/room_repository.dart';
import '../../../core/models/pg.dart';
import '../../../core/models/resident.dart';
import '../../../core/models/room.dart';
import '../../../core/router/routes.dart';
import '../../../core/session/membership.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/phone_format.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/role_scaffold.dart';

/// People who asked for a bed. Approving puts them in a specific bed and
/// opens their resident home; declining removes the request.
class JoinRequestsScreen extends ConsumerWidget {
  const JoinRequestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MembershipGate(
      title: 'Join requests',
      builder: (context, m) {
        final residents = ref.watch(residentsProvider(m.pgId));
        return RoleScaffold(
          eyebrow: 'People',
          title: 'Join requests',
          backFallback: Routes.pgAdmin,
          children: [
            AsyncView<List<Resident>>(
              value: residents,
              data: (all) {
                final pending = all
                    .where((r) => r.status == ResidentStatus.pending)
                    .toList()
                  ..sort((a, b) => a.requestedAt.compareTo(b.requestedAt));
                if (pending.isEmpty) {
                  return const EmptyState(
                    icon: Icons.mark_email_read_outlined,
                    title: 'No requests waiting',
                    message:
                        'When someone finds your PG and asks for a bed, they\'ll appear here.',
                  );
                }
                return Column(
                  children: [
                    for (final r in pending)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.md - 4),
                        child: _RequestCard(pgId: m.pgId, request: r),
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

class _RequestCard extends ConsumerWidget {
  const _RequestCard({required this.pgId, required this.request});

  final String pgId;
  final Resident request;

  Future<void> _reject(BuildContext context, WidgetRef ref) async {
    final sure = await confirmAction(
      context,
      title: 'Decline ${request.name}?',
      message: 'Their request is removed. They can ask again later.',
      confirmLabel: 'Decline',
      destructive: true,
    );
    if (!sure || !context.mounted) return;
    await runAction(
      context,
      () => ref
          .read(functionsApiProvider)
          .rejectResident(pgId: pgId, residentUid: request.uid),
      success: 'Request from ${request.name} declined',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return GlassPanel(
      padding: const EdgeInsets.all(AppSpacing.md),
      tint: scheme.tertiary,
      tintStrength: 0.06,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              InitialsAvatar(text: initials(request.name), size: 48),
              const SizedBox(width: AppSpacing.md - 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(request.name, style: theme.textTheme.titleMedium),
                    Text(
                      'Wants ${sharingLabel(request.sharingType).toLowerCase()}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                whenLabel(request.requestedAt).split(',').first,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          if (request.note != null) ...[
            const SizedBox(height: AppSpacing.md - 4),
            Text('"${request.note}"', style: theme.textTheme.bodyMedium),
          ],
          const SizedBox(height: AppSpacing.sm),
          if (request.phone.isNotEmpty)
            InkWell(
              borderRadius: BorderRadius.circular(AppRadii.sm),
              onTap: () {
                Clipboard.setData(ClipboardData(text: request.phone));
                showToast(context, 'Number copied');
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Icon(Icons.phone_outlined, size: 18, color: scheme.primary),
                    const SizedBox(width: 6),
                    Text(
                      PhoneFormat.pretty(request.phone),
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: scheme.primary,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(Icons.copy_rounded, size: 14, color: scheme.primary),
                  ],
                ),
              ),
            ),
          const SizedBox(height: AppSpacing.md - 4),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: () => _reject(context, ref),
                  child: const Text('Decline'),
                ),
              ),
              const SizedBox(width: AppSpacing.md - 4),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: () => showGlassSheet<void>(
                    context,
                    title: 'Approve ${request.name}',
                    subtitle: 'Choose their bed and add-ons. Rent locks in now.',
                    builder: (_) => _ApproveForm(pgId: pgId, request: request),
                  ),
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Approve'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ApproveForm extends ConsumerStatefulWidget {
  const _ApproveForm({required this.pgId, required this.request});

  final String pgId;
  final Resident request;

  @override
  ConsumerState<_ApproveForm> createState() => _ApproveFormState();
}

class _ApproveFormState extends ConsumerState<_ApproveForm> {
  String? _roomId;
  String? _bedId;
  final Set<String> _addons = {};
  bool _saving = false;

  Future<void> _approve() async {
    final roomId = _roomId;
    final bedId = _bedId;
    if (roomId == null || bedId == null) {
      showToast(context, 'Choose a room and a bed.', error: true);
      return;
    }
    setState(() => _saving = true);
    final ok = await runAction(
      context,
      () => ref.read(functionsApiProvider).approveResident(
            pgId: widget.pgId,
            residentUid: widget.request.uid,
            roomId: roomId,
            bedId: bedId,
            addonIds: _addons.toList(),
          ),
      success: '${widget.request.name} is in. Their home opens on next refresh.',
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rooms = ref.watch(roomsProvider(widget.pgId)).value ?? const <Room>[];
    final pg = ref.watch(pgProvider(widget.pgId)).value;
    final addons = pg?.addons ?? const <Addon>[];
    final open = rooms.where((r) => r.vacantBedCount > 0).toList()
      // Rooms matching what they asked for come first.
      ..sort((a, b) {
        final wantA = a.sharingType == widget.request.sharingType ? 0 : 1;
        final wantB = b.sharingType == widget.request.sharingType ? 0 : 1;
        return wantA != wantB ? wantA - wantB : Room.compare(a, b);
      });
    Room? room;
    for (final r in open) {
      if (r.id == _roomId) room = r;
    }
    final addonTotal = addons
        .where((a) => _addons.contains(a.id))
        .fold<double>(0, (s, a) => s + a.price);
    final selectedRoom = room;

    if (open.isEmpty) {
      return const EmptyState(
        icon: Icons.no_meeting_room_outlined,
        title: 'Every bed is taken',
        message: 'Add a room or move someone out to make space.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Room', style: theme.textTheme.titleSmall),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final r in open)
              ChoiceChip(
                label: Text(
                  '${r.roomNumber}, ${sharingLabel(r.sharingType).split(' ').first.toLowerCase()}',
                ),
                selected: _roomId == r.id,
                onSelected: (_) => setState(() {
                  _roomId = r.id;
                  _bedId = r.firstVacantBed?.bedId;
                }),
              ),
          ],
        ),
        AnimatedSize(
          duration: AppMotion.medium,
          curve: AppMotion.enter,
          child: selectedRoom == null
              ? const SizedBox(width: double.infinity)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: AppSpacing.md),
                    Text('Bed', style: theme.textTheme.titleSmall),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      children: [
                        for (final b in selectedRoom.beds)
                          ChoiceChip(
                            label: Text(
                              b.isVacant
                                  ? 'Bed ${b.bedId}'
                                  : 'Bed ${b.bedId}: ${b.residentName ?? 'taken'}',
                            ),
                            selected: _bedId == b.bedId,
                            onSelected: b.isVacant
                                ? (_) => setState(() => _bedId = b.bedId)
                                : null,
                          ),
                      ],
                    ),
                  ],
                ),
        ),
        if (addons.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Text('Add-ons', style: theme.textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final a in addons)
                FilterChip(
                  label: Text('${a.name}, ${rupees(a.price)}'),
                  selected: _addons.contains(a.id),
                  onSelected: (on) => setState(() {
                    on ? _addons.add(a.id) : _addons.remove(a.id);
                  }),
                ),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        GlassPanel(
          tint: theme.colorScheme.primary,
          shadow: false,
          child: Row(
            children: [
              Expanded(
                child: Text('Monthly rent', style: theme.textTheme.titleSmall),
              ),
              Text(
                selectedRoom == null
                    ? 'Pick a room'
                    : rupees(selectedRoom.baseRent + addonTotal),
                style: theme.textTheme.titleLarge?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        FilledButton(
          onPressed: _saving ? null : _approve,
          child: _saving
              ? const SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              : const Text('Approve and assign bed'),
        ),
      ],
    );
  }
}
