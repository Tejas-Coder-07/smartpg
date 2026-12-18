import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/operations_repository.dart';
import '../../../core/data/people_repository.dart';
import '../../../core/models/operations.dart';
import '../../../core/models/resident.dart';
import '../../../core/router/routes.dart';
import '../../../core/session/membership.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/module_tile.dart';
import '../../../core/widgets/role_scaffold.dart';

/// The kitchen's headcount. Everyone is counted in unless they've opted
/// out, so the numbers are right even for residents who never open the app.
class MealCountsScreen extends ConsumerStatefulWidget {
  const MealCountsScreen({super.key});

  @override
  ConsumerState<MealCountsScreen> createState() => _MealCountsScreenState();
}

class _MealCountsScreenState extends ConsumerState<MealCountsScreen> {
  bool _tomorrow = true;

  @override
  Widget build(BuildContext context) {
    return MembershipGate(
      title: 'Meal counts',
      builder: (context, m) {
        final today = dateOnly(DateTime.now());
        final day = _tomorrow ? today.add(const Duration(days: 1)) : today;
        final entries = ref.watch(mealDayProvider((pgId: m.pgId, day: dayKey(day))));
        final residents = ref.watch(residentsProvider(m.pgId)).value;
        final active = residents
                ?.where((r) => r.status == ResidentStatus.active)
                .toList() ??
            const <Resident>[];
        final scheme = Theme.of(context).colorScheme;

        return RoleScaffold(
          eyebrow: 'Operations',
          title: 'Meal counts',
          backFallback: Routes.pgAdmin,
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Today')),
                ButtonSegment(value: true, label: Text('Tomorrow')),
              ],
              selected: {_tomorrow},
              onSelectionChanged: (s) => setState(() => _tomorrow = s.first),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, AppSpacing.sm, 4, AppSpacing.md),
              child: Text(
                'Headcount for ${dayLabel(day)}. Residents are counted in unless they skip.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
            ),
            AsyncView<List<MealEntry>>(
              value: entries,
              data: (list) {
                final byUid = {for (final e in list) e.uid: e};
                int eating(bool Function(MealEntry) wants) => active
                    .where((r) => wants(byUid[r.uid] ??
                        MealEntry(uid: r.uid, name: r.name)))
                    .length;
                final optedOut = list
                    .where((e) => !e.breakfast || !e.lunch || !e.dinner)
                    .toList();
                final boxes = list.where((e) => e.lunchBox).toList();

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    StatRow(
                      children: [
                        StatTile(
                          label: 'Breakfast',
                          value: eating((e) => e.breakfast).toDouble(),
                          icon: Icons.free_breakfast_outlined,
                        ),
                        StatTile(
                          label: 'Lunch',
                          value: eating((e) => e.lunch && !e.lunchBox).toDouble(),
                          icon: Icons.lunch_dining_outlined,
                        ),
                        StatTile(
                          label: 'Dinner',
                          value: eating((e) => e.dinner).toDouble(),
                          icon: Icons.dinner_dining_outlined,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md - 4),
                    StatTile(
                      label: 'Packed lunch boxes',
                      value: boxes.length.toDouble(),
                      icon: Icons.takeout_dining_outlined,
                      color: scheme.tertiary,
                    ),
                    if (boxes.isNotEmpty) ...[
                      const SectionLabel('Lunch boxes'),
                      GlassList(
                        children: [
                          for (final e in boxes)
                            ListTile(
                              leading: InitialsAvatar(
                                text: initials(e.name),
                                color: scheme.tertiary,
                              ),
                              title: Text(e.name),
                              subtitle: Text(
                                [
                                  if (e.roomNumber != null) 'Room ${e.roomNumber}',
                                  e.lunchBoxNote ?? 'No note',
                                ].join(', '),
                              ),
                            ),
                        ],
                      ),
                    ],
                    const SectionLabel('Skipping a meal'),
                    if (optedOut.isEmpty)
                      const EmptyState(
                        icon: Icons.restaurant_rounded,
                        title: 'Everyone is eating in',
                        message:
                            'Residents who skip a meal show up here as they update their plans.',
                      )
                    else
                      GlassList(
                        children: [
                          for (final e in optedOut)
                            ListTile(
                              leading: InitialsAvatar(text: initials(e.name)),
                              title: Text(e.name),
                              subtitle: Text(
                                'Skipping ${[
                                  if (!e.breakfast) 'breakfast',
                                  if (!e.lunch) 'lunch',
                                  if (!e.dinner) 'dinner',
                                ].join(', ')}',
                              ),
                            ),
                        ],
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
