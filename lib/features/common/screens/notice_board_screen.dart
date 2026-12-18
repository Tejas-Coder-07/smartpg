import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/operations_repository.dart';
import '../../../core/models/app_role.dart';
import '../../../core/models/operations.dart';
import '../../../core/providers.dart';
import '../../../core/router/routes.dart';
import '../../../core/session/membership.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/role_scaffold.dart';
import '../widgets/notice_card.dart';

/// Read-only notice board for residents.
class NoticeBoardScreen extends ConsumerWidget {
  const NoticeBoardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(sessionProvider).role;
    return MembershipGate(
      title: 'Notices',
      builder: (context, m) {
        final notices = ref.watch(noticesProvider(m.pgId));
        return RoleScaffold(
          eyebrow: role.label,
          title: 'Notices',
          backFallback: Routes.homeFor(role),
          children: [
            AsyncView<List<Notice>>(
              value: notices,
              data: (list) => list.isEmpty
                  ? const EmptyState(
                      icon: Icons.campaign_outlined,
                      title: 'No notices',
                      message: 'Announcements from your PG appear here.',
                    )
                  : Column(
                      children: [
                        for (final n in list)
                          Padding(
                            padding: const EdgeInsets.only(bottom: AppSpacing.md - 4),
                            child: NoticeCard(
                              notice: n,
                              onTap: () => showGlassSheet<void>(
                                context,
                                title: n.title,
                                subtitle: 'Posted ${whenLabel(n.createdAt).toLowerCase()}',
                                builder: (sheet) => Text(
                                  n.body.isEmpty ? 'No further details.' : n.body,
                                  style: Theme.of(sheet).textTheme.bodyLarge,
                                ),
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
