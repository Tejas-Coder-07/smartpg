import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/room_repository.dart';
import '../../../core/models/pg.dart';
import '../../../core/models/room.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/glass.dart';

/// Add a room, or edit/delete one when [room] is given.
Future<void> showRoomSheet(
  BuildContext context, {
  required String pgId,
  required Pg? pg,
  Room? room,
}) {
  return showGlassSheet<void>(
    context,
    title: room == null ? 'Add a room' : 'Room ${room.roomNumber}',
    subtitle: room == null
        ? 'Beds are created to match the sharing type.'
        : '${room.occupiedBedCount} of ${room.beds.length} beds filled',
    builder: (context) => _RoomForm(pgId: pgId, pg: pg, room: room),
  );
}

class _RoomForm extends ConsumerStatefulWidget {
  const _RoomForm({required this.pgId, required this.pg, this.room});

  final String pgId;
  final Pg? pg;
  final Room? room;

  @override
  ConsumerState<_RoomForm> createState() => _RoomFormState();
}

class _RoomFormState extends ConsumerState<_RoomForm> {
  final _form = GlobalKey<FormState>();
  late final _number = TextEditingController(text: widget.room?.roomNumber);
  late final _floor =
      TextEditingController(text: '${widget.room?.floor ?? 0}');
  late String _sharing = widget.room?.sharingType ?? 'double';
  late final _rent = TextEditingController(
    text: _rentFor(widget.room?.sharingType ?? 'double', widget.room),
  );
  bool _saving = false;

  String _rentFor(String sharing, Room? room) {
    if (room != null && room.sharingType == sharing) {
      return room.baseRent.round().toString();
    }
    final r = widget.pg?.rentBySharing[sharing];
    return r == null || r == 0 ? '' : r.round().toString();
  }

  @override
  void dispose() {
    _number.dispose();
    _floor.dispose();
    _rent.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final repo = ref.read(roomRepositoryProvider);
    final rent = double.parse(_rent.text);
    final floor = int.tryParse(_floor.text) ?? 0;
    final room = widget.room;
    final ok = await runAction(
      context,
      () => room == null
          ? repo.addRoom(
              widget.pgId,
              roomNumber: _number.text,
              sharingType: _sharing,
              baseRent: rent,
              floor: floor,
            )
          : repo.updateRoom(
              widget.pgId,
              room,
              roomNumber: _number.text,
              sharingType: _sharing,
              baseRent: rent,
              floor: floor,
            ),
      success: room == null
          ? 'Room ${_number.text.trim()} added'
          : 'Room ${_number.text.trim()} saved',
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final room = widget.room!;
    final sure = await confirmAction(
      context,
      title: 'Delete room ${room.roomNumber}?',
      message: 'Its beds disappear from the vacancy view. This can\'t be undone.',
      confirmLabel: 'Delete room',
      destructive: true,
    );
    if (!sure || !mounted) return;
    final ok = await runAction(
      context,
      () => ref.read(roomRepositoryProvider).deleteRoom(widget.pgId, room),
      success: 'Room ${room.roomNumber} deleted',
    );
    if (ok && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final room = widget.room;
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (room != null) ...[
            _BedStrip(room: room),
            const SizedBox(height: AppSpacing.lg),
          ],
          Row(
            children: [
              Expanded(
                flex: 3,
                child: TextFormField(
                  controller: _number,
                  autofocus: room == null,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Room number',
                    hintText: '101',
                  ),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? 'Enter a room number' : null,
                ),
              ),
              const SizedBox(width: AppSpacing.md - 4),
              Expanded(
                flex: 2,
                child: TextFormField(
                  controller: _floor,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(labelText: 'Floor'),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text('Sharing', style: theme.textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final s in sharingTypes)
                ChoiceChip(
                  label: Text(
                    '${sharingLabel(s)} (${bedsFor(s)} bed${bedsFor(s) > 1 ? 's' : ''})',
                  ),
                  selected: _sharing == s,
                  onSelected: (_) => setState(() {
                    _sharing = s;
                    final suggested = _rentFor(s, room);
                    if (suggested.isNotEmpty) _rent.text = suggested;
                  }),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          TextFormField(
            controller: _rent,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'Rent per bed, per month',
              prefixText: '₹ ',
            ),
            validator: (v) => (double.tryParse(v ?? '') ?? 0) <= 0
                ? 'Enter the monthly rent'
                : null,
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : Text(room == null ? 'Add room' : 'Save room'),
          ),
          if (room != null) ...[
            const SizedBox(height: AppSpacing.sm),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: theme.colorScheme.error,
              ),
              onPressed: _saving ? null : _delete,
              icon: const Icon(Icons.delete_outline_rounded),
              label: const Text('Delete room'),
            ),
          ],
        ],
      ),
    );
  }
}

/// The room's beds with who's in each.
class _BedStrip extends StatelessWidget {
  const _BedStrip({required this.room});

  final Room room;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final bed in room.beds)
          GlassPanel(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            radius: AppRadii.md,
            tint: bed.isVacant ? null : scheme.primary,
            shadow: false,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  bed.isVacant ? Icons.bed_outlined : Icons.bed_rounded,
                  size: 18,
                  color: bed.isVacant ? scheme.onSurfaceVariant : scheme.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  'Bed ${bed.bedId}: ${bed.isVacant ? 'free' : bed.residentName ?? 'occupied'}',
                  style: theme.textTheme.labelLarge,
                ),
              ],
            ),
          ),
      ],
    );
  }
}
