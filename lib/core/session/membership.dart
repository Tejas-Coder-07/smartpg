import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';
import '../widgets/info_banner.dart';
import '../widgets/role_scaffold.dart';

/// Who is signed in and which PG they're acting in.
typedef Membership = ({String pgId, String uid});

Membership? membershipOf(WidgetRef ref) {
  final session = ref.watch(sessionProvider);
  final pgId = session.primaryPgId;
  final uid = session.uid;
  if (pgId == null || uid == null) return null;
  return (pgId: pgId, uid: uid);
}

/// Builds [builder] with the user's PG membership, or a screen explaining
/// that the account isn't linked to a PG yet.
class MembershipGate extends ConsumerWidget {
  const MembershipGate({
    super.key,
    required this.title,
    required this.builder,
  });

  final String title;
  final Widget Function(BuildContext context, Membership m) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = membershipOf(ref);
    if (m != null) return builder(context, m);
    return RoleScaffold(
      title: title,
      children: const [
        InfoBanner(
          tone: InfoBannerTone.attention,
          icon: Icons.link_off_rounded,
          title: 'Not linked to a PG yet',
          message:
              'Once your PG adds you, open the account menu and tap "Refresh my access".',
        ),
      ],
    );
  }
}
