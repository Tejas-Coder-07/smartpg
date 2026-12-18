import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/operations_repository.dart';
import '../../../core/data/people_repository.dart';
import '../../../core/models/operations.dart';
import '../../../core/router/routes.dart';
import '../../../core/session/membership.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/role_scaffold.dart';
import '../../common/widgets/amenity_card.dart';

/// Is the washing machine free? Take it, and free it when you're done.
class ResidentAmenitiesScreen extends ConsumerWidget {
  const ResidentAmenitiesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MembershipGate(
      title: 'Amenities',
      builder: (context, m) {
        final amenities = ref.watch(amenitiesProvider(m.pgId));
        final me = ref.watch(myResidentProvider(m)).value;
        final repo = ref.read(operationsRepositoryProvider);
        return RoleScaffold(
          eyebrow: 'Resident',
          title: 'Amenities',
          backFallback: Routes.resident,
          children: [
            AsyncView<List<Amenity>>(
              value: amenities,
              data: (list) => list.isEmpty
                  ? const EmptyState(
                      icon: Icons.local_laundry_service_outlined,
                      title: 'No amenities listed',
                      message: 'Your PG admin hasn\'t added any shared amenities yet.',
                    )
                  : Column(
                      children: [
                        for (final a in list)
                          Padding(
                            padding: const EdgeInsets.only(bottom: AppSpacing.md - 4),
                            child: AmenityCard(
                              amenity: a,
                              action: _action(context, repo, m, me?.name, a),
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

  Widget? _action(
    BuildContext context,
    OperationsRepository repo,
    Membership m,
    String? myName,
    Amenity a,
  ) {
    final mine = a.usedBy == m.uid;
    final since = a.since;
    final stale = since != null &&
        DateTime.now().difference(since) > const Duration(hours: 3);
    if (!a.inUse) {
      return FilledButton.icon(
        style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
        onPressed: () => runAction(
          context,
          () => repo.setAmenityUse(m.pgId, a.id, uid: m.uid, name: myName ?? 'A resident'),
          success: '${a.name} is yours. Free it when you\'re done.',
        ),
        icon: const Icon(Icons.play_arrow_rounded),
        label: const Text('Start using'),
      );
    }
    if (mine) {
      return FilledButton.tonalIcon(
        style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
        onPressed: () => runAction(
          context,
          () => repo.setAmenityUse(m.pgId, a.id, uid: null),
          success: '${a.name} is free again',
        ),
        icon: const Icon(Icons.check_rounded),
        label: const Text('I\'m done'),
      );
    }
    if (stale) {
      return OutlinedButton(
        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 46)),
        onPressed: () => runAction(
          context,
          () => repo.setAmenityUse(m.pgId, a.id, uid: null),
          success: '${a.name} marked free',
        ),
        child: const Text('Marked for over 3 hours. Mark as free'),
      );
    }
    return null;
  }
}
