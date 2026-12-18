import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/ledger_repository.dart';
import '../../../core/data/operations_repository.dart';
import '../../../core/data/people_repository.dart';
import '../../../core/data/pg_repository.dart';
import '../../../core/data/room_repository.dart';
import '../../../core/models/resident.dart';
import '../../../core/router/routes.dart';
import '../../../core/session/membership.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/info_banner.dart';
import '../../../core/widgets/module_tile.dart';
import '../../../core/widgets/pg_summary_card.dart';
import '../../../core/widgets/role_scaffold.dart';

/// PG Admin home: the PG at a glance, what needs attention, and every
/// module one tap away.
class PgAdminDashboardScreen extends ConsumerWidget {
  const PgAdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MembershipGate(
      title: greetingFor(DateTime.now()),
      builder: (context, m) => _Dashboard(pgId: m.pgId),
    );
  }
}

class _Dashboard extends ConsumerWidget {
  const _Dashboard({required this.pgId});

  final String pgId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final from = monthStart(now);
    final to = DateTime(from.year, from.month + 1);

    final pg = ref.watch(pgProvider(pgId)).value;
    final rooms = ref.watch(roomsProvider(pgId));
    final residents = ref.watch(residentsProvider(pgId)).value;
    final tickets = ref.watch(ticketsProvider(pgId)).value;
    final ledger =
        ref.watch(ledgerRangeProvider((pgId: pgId, from: from, to: to))).value;

    final pending =
        residents?.where((r) => r.status == ResidentStatus.pending).length;
    final openTickets = tickets?.where((t) => t.isOpen).length;
    final collected = ledger == null
        ? null
        : MonthTotals.of(from, ledger).rent;
    final roomList = rooms.value;
    final beds = roomList?.fold<int>(0, (n, r) => n + r.beds.length);
    final filled = roomList?.fold<int>(0, (n, r) => n + r.occupiedBedCount);
    final needsRooms = roomList != null && roomList.isEmpty;
    final needsRent = pg != null && pg.startingRent == null;

    void open(String route) => context.push(route);

    return RoleScaffold(
      eyebrow: 'PG Admin',
      title: greetingFor(now),
      children: [
        PgSummaryCard(
          pgId: pgId,
          onTap: () => open(Routes.pgOnboarding),
          footer: beds == null || beds == 0
              ? null
              : Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.xs,
                  children: [
                    HeroFact(
                      icon: Icons.bed_rounded,
                      text: '$filled of $beds beds filled',
                    ),
                    if (collected != null)
                      HeroFact(
                        icon: Icons.south_west_rounded,
                        text: '${rupees(collected)} in ${monthLabel(from)}',
                      ),
                  ],
                ),
        ),
        if (needsRooms || needsRent)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: InfoBanner(
              tone: InfoBannerTone.attention,
              icon: Icons.construction_rounded,
              title: 'Finish setting up your PG',
              message: needsRooms
                  ? 'Add your rooms, beds and rent so residents can find and join you.'
                  : 'Set rent for each sharing type so new residents see a price.',
              actionLabel: 'Continue setup',
              onAction: () => open(Routes.pgOnboarding),
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        StatRow(
          children: [
            StatTile(
              label: 'Join requests',
              value: pending?.toDouble(),
              icon: Icons.how_to_reg_rounded,
              color: (pending ?? 0) > 0
                  ? Theme.of(context).colorScheme.tertiary
                  : null,
              onTap: () => open(Routes.pgRequests),
            ),
            StatTile(
              label: 'Open tickets',
              value: openTickets?.toDouble(),
              icon: Icons.build_circle_outlined,
              onTap: () => open(Routes.pgTickets),
            ),
            StatTile(
              label: 'Vacant beds',
              value: beds == null ? null : (beds - (filled ?? 0)).toDouble(),
              icon: Icons.bed_outlined,
              onTap: () => open(Routes.pgRooms),
            ),
          ],
        ),
        const SectionLabel('Property'),
        ModuleGrid(
          children: [
            ModuleTile(
              icon: Icons.tune_rounded,
              title: 'Property setup',
              description: 'PG details, rent per sharing type and add-ons.',
              onTap: () => open(Routes.pgOnboarding),
            ),
            ModuleTile(
              icon: Icons.bed_outlined,
              title: 'Rooms & vacancy',
              description: 'Live view of which beds are free.',
              badge: beds == null || beds == filled
                  ? null
                  : '${beds - (filled ?? 0)} free',
              onTap: () => open(Routes.pgRooms),
            ),
          ],
        ),
        const SectionLabel('Money'),
        ModuleGrid(
          children: [
            ModuleTile(
              icon: Icons.account_balance_wallet_outlined,
              title: 'Ledger',
              description: 'Rent collected and expenses, in one book.',
              onTap: () => open(Routes.pgLedger),
            ),
            ModuleTile(
              icon: Icons.insights_outlined,
              title: 'Monthly profit',
              description: '(Rent + add-ons) − expenses, every month.',
              onTap: () => open(Routes.pgProfit),
            ),
          ],
        ),
        const SectionLabel('People'),
        ModuleGrid(
          children: [
            ModuleTile(
              icon: Icons.how_to_reg_outlined,
              title: 'Join requests',
              description: 'Approve residents who asked for a bed.',
              badge: (pending ?? 0) > 0 ? '$pending waiting' : null,
              onTap: () => open(Routes.pgRequests),
            ),
            ModuleTile(
              icon: Icons.groups_2_outlined,
              title: 'Residents',
              description: 'Who lives where, their rent, and move-outs.',
              onTap: () => open(Routes.pgResidents),
            ),
            ModuleTile(
              icon: Icons.badge_outlined,
              title: 'Staff',
              description: 'Add staff and see who\'s clocked in.',
              onTap: () => open(Routes.pgStaff),
            ),
          ],
        ),
        const SectionLabel('Operations'),
        ModuleGrid(
          children: [
            ModuleTile(
              icon: Icons.build_circle_outlined,
              title: 'Tickets',
              description: 'Maintenance and cleaning requests.',
              badge: (openTickets ?? 0) > 0 ? '$openTickets open' : null,
              onTap: () => open(Routes.pgTickets),
            ),
            ModuleTile(
              icon: Icons.restaurant_outlined,
              title: 'Meal counts',
              description: 'Tomorrow\'s headcount for the kitchen.',
              onTap: () => open(Routes.pgMeals),
            ),
            ModuleTile(
              icon: Icons.campaign_outlined,
              title: 'Notices',
              description: 'Post to every resident\'s notice board.',
              onTap: () => open(Routes.pgNotices),
            ),
            ModuleTile(
              icon: Icons.local_laundry_service_outlined,
              title: 'Amenities',
              description: 'Washing machines and shared things.',
              onTap: () => open(Routes.pgAmenities),
            ),
            ModuleTile(
              icon: Icons.door_front_door_outlined,
              title: 'Entry & exit',
              description: 'Who stepped out and when they returned.',
              onTap: () => open(Routes.pgEntryExit),
            ),
          ],
        ),
      ],
    );
  }
}
