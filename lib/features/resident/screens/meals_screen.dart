import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/operations_repository.dart';
import '../../../core/data/people_repository.dart';
import '../../../core/models/operations.dart';
import '../../../core/router/routes.dart';
import '../../../core/session/membership.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/info_banner.dart';
import '../../../core/widgets/module_tile.dart';
import '../../../core/widgets/role_scaffold.dart';
import '../widgets/meal_day.dart';

/// Tell the kitchen which meals you'll eat. You're counted in by default;
/// switch a meal off when you'll be out.
class ResidentMealsScreen extends ConsumerWidget {
  const ResidentMealsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MembershipGate(
      title: 'Meals',
      builder: (context, m) {
        final editable = editableMealDay();
        final key = dayKey(editable.day);
        final mine = ref.watch(myMealProvider((pgId: m.pgId, day: key, uid: m.uid)));
        final today = ref.watch(
          myMealProvider((pgId: m.pgId, day: dayKey(DateTime.now()), uid: m.uid)),
        );
        final me = ref.watch(myResidentProvider(m)).value;

        MealEntry base(MealEntry? e) =>
            e ??
            MealEntry(
              uid: m.uid,
              name: me?.name ?? 'Resident',
              roomNumber: me?.roomNumber,
            );

        Future<void> save(MealEntry e, String message) => runAction(
              context,
              () => ref.read(operationsRepositoryProvider).saveMyMeal(m.pgId, key, e),
              success: message,
            );

        final plan = base(mine.value);
        final todays = base(today.value);

        return RoleScaffold(
          eyebrow: 'Resident',
          title: 'Meals',
          backFallback: Routes.resident,
          children: [
            InfoBanner(
              tone: InfoBannerTone.neutral,
              icon: Icons.schedule_rounded,
              title: editable.isTomorrow
                  ? 'Change tomorrow\'s meals until 8 PM'
                  : 'Tomorrow is locked in',
              message: editable.isTomorrow
                  ? 'The kitchen gets its headcount at 8 PM tonight.'
                  : 'The kitchen already has tomorrow\'s count. You can plan ${dayLabel(editable.day)} now.',
            ),
            SectionLabel(mealDayName(editable.day)),
            AsyncView<MealEntry?>(
              value: mine,
              data: (_) => Column(
                children: [
                  _MealToggle(
                    icon: Icons.free_breakfast_outlined,
                    label: 'Breakfast',
                    time: 'Morning',
                    on: plan.breakfast,
                    onChanged: (v) => save(
                      plan.copyWith(breakfast: v),
                      v ? 'Breakfast is on' : 'Skipping breakfast',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md - 4),
                  _MealToggle(
                    icon: Icons.lunch_dining_outlined,
                    label: 'Lunch',
                    time: plan.lunchBox ? 'Packed lunch box requested' : 'Afternoon',
                    on: plan.lunch,
                    onChanged: (v) => save(
                      plan.copyWith(lunch: v, lunchBox: v ? plan.lunchBox : false),
                      v ? 'Lunch is on' : 'Skipping lunch',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md - 4),
                  _MealToggle(
                    icon: Icons.dinner_dining_outlined,
                    label: 'Dinner',
                    time: 'Night',
                    on: plan.dinner,
                    onChanged: (v) => save(
                      plan.copyWith(dinner: v),
                      v ? 'Dinner is on' : 'Skipping dinner',
                    ),
                  ),
                ],
              ),
            ),
            const SectionLabel('Today'),
            GlassPanel(
              child: Row(
                children: [
                  for (final (label, on) in [
                    ('Breakfast', todays.breakfast),
                    ('Lunch', todays.lunch),
                    ('Dinner', todays.dinner),
                  ])
                    Expanded(
                      child: Column(
                        children: [
                          Icon(
                            on ? Icons.check_circle_rounded : Icons.do_not_disturb_on_outlined,
                            color: on
                                ? Theme.of(context).colorScheme.primary
                                : Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: 4),
                          Text(label, style: Theme.of(context).textTheme.labelLarge),
                          Text(
                            on ? 'Eating' : 'Skipping',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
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

/// A big glass switch for one meal. The whole card is the control.
class _MealToggle extends StatelessWidget {
  const _MealToggle({
    required this.icon,
    required this.label,
    required this.time,
    required this.on,
    required this.onChanged,
  });

  final IconData icon;
  final String label;
  final String time;
  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      toggled: on,
      child: GlassCard(
        onTap: () {
          HapticFeedback.mediumImpact();
          onChanged(!on);
        },
        semanticLabel: '$label, ${on ? 'eating' : 'skipping'}',
        tint: on ? scheme.primary : null,
        tintStrength: 0.08,
        child: Row(
          children: [
            AnimatedSwitcher(
              duration: AppMotion.medium,
              transitionBuilder: (child, anim) =>
                  ScaleTransition(scale: anim, child: child),
              child: GlassIcon(
                key: ValueKey(on),
                icon: icon,
                color: on ? scheme.primary : scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: AppSpacing.md - 2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: theme.textTheme.titleMedium),
                  Text(
                    time,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            ExcludeSemantics(
              child: Switch(value: on, onChanged: onChanged),
            ),
          ],
        ),
      ),
    );
  }
}
