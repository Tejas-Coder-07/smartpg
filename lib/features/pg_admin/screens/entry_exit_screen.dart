import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/operations_repository.dart';
import '../../../core/models/operations.dart';
import '../../../core/router/routes.dart';
import '../../../core/session/membership.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/module_tile.dart';
import '../../../core/widgets/role_scaffold.dart';
import '../../common/widgets/log_list.dart';

/// The append-only entry/exit log: who's out right now, and the history.
class EntryExitLogScreen extends ConsumerWidget {
  const EntryExitLogScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MembershipGate(
      title: 'Entry & exit',
      builder: (context, m) {
        final logs = ref.watch(logsProvider(m.pgId));
        return RoleScaffold(
          eyebrow: 'Operations',
          title: 'Entry & exit',
          backFallback: Routes.pgAdmin,
          children: [
            AsyncView<List<EntryExitLog>>(
              value: logs,
              data: (list) {
                // Latest movement per person decides whether they're out.
                final latest = <String, EntryExitLog>{};
                for (final l in list) {
                  latest.putIfAbsent(l.uid, () => l);
                }
                final out = latest.values
                    .where((l) => l.direction == Direction.out)
                    .toList();
                if (list.isEmpty) {
                  return const EmptyState(
                    icon: Icons.door_front_door_outlined,
                    title: 'No movements yet',
                    message: 'When residents log heading out or coming back, it shows here.',
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    StatTile(
                      label: 'Out right now',
                      value: out.length.toDouble(),
                      icon: Icons.directions_walk_rounded,
                      color: Theme.of(context).colorScheme.tertiary,
                    ),
                    if (out.isNotEmpty) ...[
                      const SectionLabel('Out right now'),
                      GlassList(
                        children: [
                          for (final l in out)
                            ListTile(
                              leading: InitialsAvatar(
                                text: initials(l.name),
                                color: Theme.of(context).colorScheme.tertiary,
                              ),
                              title: Text(l.name),
                              subtitle: Text(
                                [
                                  'Since ${whenLabel(l.at).toLowerCase()}',
                                  if (l.note != null) l.note!,
                                ].join(', '),
                              ),
                            ),
                        ],
                      ),
                    ],
                    const SectionLabel('History'),
                    LogList(logs: list),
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
