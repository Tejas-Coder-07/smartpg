import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/ledger_repository.dart';
import '../../../core/data/operations_repository.dart';
import '../../../core/data/people_repository.dart';
import '../../../core/models/operations.dart';
import '../../../core/router/routes.dart';
import '../../../core/session/membership.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/module_tile.dart';
import '../../../core/widgets/pg_summary_card.dart';
import '../../../core/widgets/role_scaffold.dart';
import '../../common/widgets/notice_card.dart';
import '../widgets/rent_status.dart';

/// Home for a resident whose join request has been approved: where they
/// live, how rent stands, the latest notices, and everything else a tap away.
class ResidentHomeScreen extends ConsumerWidget {
  const ResidentHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MembershipGate(
      title: greetingFor(DateTime.now()),
      builder: (context, m) => _Home(m: m),
    );
  }
}

class _Home extends ConsumerWidget {
  const _Home({required this.m});

  final Membership m;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final me = ref.watch(myResidentProvider(m)).value;
    final ledger = ref.watch(residentLedgerProvider(m)).value;
    final notices = ref.watch(noticesProvider(m.pgId)).value ?? const <Notice>[];
    final rent = me == null || ledger == null ? null : RentStatus.of(me, ledger, now);
    void open(String route) => context.push(route);

    return RoleScaffold(
      eyebrow: 'Resident',
      title: greetingFor(now),
      children: [
        PgSummaryCard(
          pgId: m.pgId,
          eyebrow: 'You live at',
          footer: me?.placeLabel == null
              ? null
              : HeroFact(icon: Icons.bed_rounded, text: me!.placeLabel!),
        ),
        const SizedBox(height: AppSpacing.md),
        _RentCard(status: rent, onTap: () => open(Routes.resRent)),
        if (notices.isNotEmpty) ...[
          SectionLabel(
            'Notice board',
            actionLabel: notices.length > 1 ? 'See all ${notices.length}' : null,
            onAction: () => open(Routes.resNotices),
          ),
          NoticeCard(
            notice: notices.first,
            compact: true,
            onTap: () => open(Routes.resNotices),
          ),
        ],
        const SectionLabel('Everyday'),
        ModuleGrid(
          children: [
            ModuleTile(
              icon: Icons.payments_outlined,
              title: 'Rent',
              description: 'What\'s due, what\'s paid, and how to pay.',
              onTap: () => open(Routes.resRent),
            ),
            ModuleTile(
              icon: Icons.restaurant_menu_rounded,
              title: 'Meals',
              description: 'Tell the kitchen if you\'re eating tomorrow.',
              onTap: () => open(Routes.resMeals),
            ),
            ModuleTile(
              icon: Icons.takeout_dining_outlined,
              title: 'Lunch box',
              description: 'Request a packed lunch for tomorrow.',
              onTap: () => open(Routes.resLunchBox),
            ),
          ],
        ),
        const SectionLabel('Around the PG'),
        ModuleGrid(
          children: [
            ModuleTile(
              icon: Icons.handyman_outlined,
              title: 'Tickets',
              description: 'Report a repair or cleaning issue and track it.',
              onTap: () => open(Routes.resTickets),
            ),
            ModuleTile(
              icon: Icons.local_laundry_service_outlined,
              title: 'Amenities',
              description: 'See if the washing machine is free.',
              onTap: () => open(Routes.resAmenities),
            ),
            ModuleTile(
              icon: Icons.door_front_door_outlined,
              title: 'Entry & exit',
              description: 'Log when you head out or come back.',
              onTap: () => open(Routes.resEntryExit),
            ),
            ModuleTile(
              icon: Icons.campaign_outlined,
              title: 'Notices',
              description: 'Everything your PG has announced.',
              onTap: () => open(Routes.resNotices),
            ),
          ],
        ),
        const SectionLabel('More'),
        ModuleTile(
          icon: Icons.travel_explore_rounded,
          title: 'Join another PG',
          description: 'Moving or adding a second place? Find it here.',
          onTap: () => open(Routes.searchPg),
        ),
      ],
    );
  }
}

class _RentCard extends StatelessWidget {
  const _RentCard({required this.status, required this.onTap});

  final RentStatus? status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final s = status;
    final now = DateTime.now();
    final (String title, String detail, Color color) = s == null
        ? ('Rent', 'Loading…', scheme.onSurfaceVariant)
        : s.due == 0
            ? ('Rent', 'Your rent hasn\'t been set yet.', scheme.onSurfaceVariant)
            : s.isPaid
                ? ('Paid for ${monthLabel(s.month)}', 'Thank you. Nothing due.', scheme.primary)
                : s.isLate(now)
                    ? ('${rupees(s.remaining)} overdue', 'Rent was due on the 5th.', scheme.error)
                    : ('${rupees(s.remaining)} due', 'Due by 5 ${monthLabel(s.month)}.', scheme.tertiary);

    return GlassCard(
      onTap: onTap,
      tint: color,
      tintStrength: 0.08,
      semanticLabel: '$title. $detail',
      child: Row(
        children: [
          GlassIcon(
            icon: s?.isPaid ?? false
                ? Icons.verified_rounded
                : Icons.account_balance_wallet_outlined,
            color: color,
          ),
          const SizedBox(width: AppSpacing.md - 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium?.copyWith(color: color)),
                const SizedBox(height: 2),
                Text(
                  detail,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (s != null && s.due > 0)
            SizedBox.square(
              dimension: 44,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: (s.paid / s.due).clamp(0, 1)),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => CircularProgressIndicator(
                  value: v,
                  strokeWidth: 5,
                  color: color,
                  backgroundColor: color.withValues(alpha: 0.15),
                  strokeCap: StrokeCap.round,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
