import 'package:flutter/material.dart';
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
import '../../../core/widgets/role_scaffold.dart';
import '../widgets/meal_day.dart';

/// Ask the kitchen to pack lunch instead of serving it.
class LunchBoxScreen extends ConsumerWidget {
  const LunchBoxScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MembershipGate(
      title: 'Lunch box',
      builder: (context, m) {
        final editable = editableMealDay();
        final key = dayKey(editable.day);
        final mine = ref.watch(myMealProvider((pgId: m.pgId, day: key, uid: m.uid)));
        final me = ref.watch(myResidentProvider(m)).value;
        return RoleScaffold(
          eyebrow: 'Resident',
          title: 'Lunch box',
          backFallback: Routes.resident,
          children: [
            AsyncView<MealEntry?>(
              value: mine,
              data: (entry) => _LunchBoxForm(
                key: ValueKey('${entry?.lunchBox}${entry?.lunchBoxNote}'),
                pgId: m.pgId,
                dayKey: key,
                day: editable.day,
                entry: entry ??
                    MealEntry(
                      uid: m.uid,
                      name: me?.name ?? 'Resident',
                      roomNumber: me?.roomNumber,
                    ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _LunchBoxForm extends ConsumerStatefulWidget {
  const _LunchBoxForm({
    super.key,
    required this.pgId,
    required this.dayKey,
    required this.day,
    required this.entry,
  });

  final String pgId;
  final String dayKey;
  final DateTime day;
  final MealEntry entry;

  @override
  ConsumerState<_LunchBoxForm> createState() => _LunchBoxFormState();
}

class _LunchBoxFormState extends ConsumerState<_LunchBoxForm> {
  late final _note = TextEditingController(text: widget.entry.lunchBoxNote);
  bool _saving = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save(bool want) async {
    setState(() => _saving = true);
    final day = mealDayName(widget.day).toLowerCase();
    await runAction(
      context,
      () => ref.read(operationsRepositoryProvider).saveMyMeal(
            widget.pgId,
            widget.dayKey,
            widget.entry.copyWith(
              lunchBox: want,
              // A packed lunch still counts as lunch for the kitchen.
              lunch: want ? true : widget.entry.lunch,
              lunchBoxNote: _note.text.trim(),
            ),
          ),
      success: want ? 'Lunch box requested for $day' : 'Lunch box cancelled',
    );
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final requested = widget.entry.lunchBox;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassPanel(
          padding: const EdgeInsets.all(AppSpacing.page),
          tint: requested ? scheme.primary : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  GlassIcon(
                    icon: Icons.takeout_dining_outlined,
                    color: requested ? scheme.primary : scheme.tertiary,
                    size: 56,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          mealDayName(widget.day),
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        AnimatedSwitcher(
                          duration: AppMotion.medium,
                          child: Text(
                            requested ? 'Lunch box requested' : 'No lunch box',
                            key: ValueKey(requested),
                            style: theme.textTheme.headlineSmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg - 4),
              TextField(
                controller: _note,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Note for the kitchen (optional)',
                  hintText: 'Less spicy, no rice',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              FilledButton.icon(
                onPressed: _saving ? null : () => _save(true),
                icon: const Icon(Icons.check_rounded),
                label: Text(requested ? 'Update request' : 'Request a lunch box'),
              ),
              if (requested) ...[
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton(
                  onPressed: _saving ? null : () => _save(false),
                  child: const Text('Cancel lunch box'),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Requests close at 8 PM the night before. Pick it up from the kitchen after breakfast.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}
