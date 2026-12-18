import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/pg_repository.dart';
import '../../../core/data/room_repository.dart';
import '../../../core/models/pg.dart';
import '../../../core/models/room.dart';
import '../../../core/router/routes.dart';
import '../../../core/session/membership.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/role_scaffold.dart';
import '../widgets/room_form_sheet.dart';

enum _RoomFilter { all, vacant, full }

/// Live vacancy: every room as a glass tile with its beds lit or dark.
class RoomsScreen extends ConsumerStatefulWidget {
  const RoomsScreen({super.key});

  @override
  ConsumerState<RoomsScreen> createState() => _RoomsScreenState();
}

class _RoomsScreenState extends ConsumerState<RoomsScreen> {
  _RoomFilter _filter = _RoomFilter.all;

  @override
  Widget build(BuildContext context) {
    return MembershipGate(
      title: 'Rooms & vacancy',
      builder: (context, m) {
        final pg = ref.watch(pgProvider(m.pgId)).value;
        final rooms = ref.watch(roomsProvider(m.pgId));
        final list = rooms.value ?? const <Room>[];
        final beds = list.fold<int>(0, (n, r) => n + r.beds.length);
        final vacant = list.fold<int>(0, (n, r) => n + r.vacantBedCount);
        final shown = switch (_filter) {
          _RoomFilter.all => list,
          _RoomFilter.vacant => list.where((r) => r.vacantBedCount > 0).toList(),
          _RoomFilter.full => list.where((r) => r.vacantBedCount == 0).toList(),
        };

        return RoleScaffold(
          eyebrow: 'Property',
          title: 'Rooms & vacancy',
          backFallback: Routes.pgAdmin,
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => showRoomSheet(context, pgId: m.pgId, pg: pg),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add room'),
          ),
          children: [
            StatRow(
              children: [
                StatTile(
                  label: 'Beds',
                  value: rooms.hasValue ? beds.toDouble() : null,
                  icon: Icons.bed_outlined,
                ),
                StatTile(
                  label: 'Vacant',
                  value: rooms.hasValue ? vacant.toDouble() : null,
                  icon: Icons.door_back_door_outlined,
                  color: vacant > 0 ? Theme.of(context).colorScheme.tertiary : null,
                ),
                StatTile(
                  label: 'Occupancy',
                  value: rooms.hasValue && beds > 0
                      ? (beds - vacant) / beds * 100
                      : null,
                  format: (v) => '${v.round()}%',
                  icon: Icons.donut_large_rounded,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                for (final f in _RoomFilter.values)
                  ChoiceChip(
                    label: Text(switch (f) {
                      _RoomFilter.all => 'All rooms',
                      _RoomFilter.vacant => 'Has a free bed',
                      _RoomFilter.full => 'Full',
                    }),
                    selected: _filter == f,
                    onSelected: (_) => setState(() => _filter = f),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            AsyncView<List<Room>>(
              value: rooms,
              data: (_) => list.isEmpty
                  ? EmptyState(
                      icon: Icons.meeting_room_outlined,
                      title: 'No rooms yet',
                      message: 'Add your rooms and the beds in each to see vacancy here.',
                      actionLabel: 'Add a room',
                      onAction: () => showRoomSheet(context, pgId: m.pgId, pg: pg),
                    )
                  : shown.isEmpty
                      ? const EmptyState(
                          icon: Icons.filter_alt_off_outlined,
                          title: 'Nothing matches',
                          message: 'No rooms fit this filter right now.',
                        )
                      : _RoomGrid(rooms: shown, pgId: m.pgId, pg: pg),
            ),
          ],
        );
      },
    );
  }
}

class _RoomGrid extends StatelessWidget {
  const _RoomGrid({required this.rooms, required this.pgId, required this.pg});

  final List<Room> rooms;
  final String pgId;
  final Pg? pg;

  @override
  Widget build(BuildContext context) {
    const gap = AppSpacing.md - 4;
    return LayoutBuilder(
      builder: (context, c) {
        final columns = c.maxWidth >= 600 ? 3 : 2;
        final width = (c.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final room in rooms)
              SizedBox(
                width: width,
                child: _RoomTile(
                  room: room,
                  onTap: () =>
                      showRoomSheet(context, pgId: pgId, pg: pg, room: room),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _RoomTile extends StatelessWidget {
  const _RoomTile({required this.room, required this.onTap});

  final Room room;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final full = room.vacantBedCount == 0;
    return GlassCard(
      onTap: onTap,
      semanticLabel:
          'Room ${room.roomNumber}, ${room.vacantBedCount} of ${room.beds.length} beds free',
      tint: full ? null : scheme.tertiary,
      tintStrength: 0.06,
      maxTilt: 0.12,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  room.roomNumber,
                  style: theme.textTheme.headlineMedium,
                ),
              ),
              Text(
                room.floor == 0 ? 'Ground' : 'Floor ${room.floor}',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          Text(
            sharingLabel(room.sharingType),
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md - 4),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final bed in room.beds)
                Padding(
                  padding: EdgeInsets.zero,
                  child: Tooltip(
                    message: bed.isVacant
                        ? 'Bed ${bed.bedId}: free'
                        : 'Bed ${bed.bedId}: ${bed.residentName ?? 'occupied'}',
                    child: AnimatedContainer(
                      duration: AppMotion.medium,
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        color: bed.isVacant
                            ? Colors.transparent
                            : scheme.primary.withValues(alpha: 0.85),
                        border: Border.all(
                          color: bed.isVacant
                              ? scheme.tertiary
                              : scheme.primary,
                          width: 1.5,
                        ),
                        boxShadow: bed.isVacant
                            ? null
                            : [
                                BoxShadow(
                                  color: scheme.primary.withValues(alpha: 0.4),
                                  blurRadius: 8,
                                  spreadRadius: -2,
                                ),
                              ],
                      ),
                      child: Icon(
                        Icons.bed_rounded,
                        size: 15,
                        color: bed.isVacant ? scheme.tertiary : scheme.onPrimary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm + 2),
          Text(
            full
                ? 'Full'
                : '${room.vacantBedCount} free, ${rupees(room.baseRent)}',
            style: theme.textTheme.labelLarge?.copyWith(
              color: full ? scheme.onSurfaceVariant : scheme.tertiary,
            ),
          ),
        ],
      ),
    );
  }
}
