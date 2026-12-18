import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/operations_repository.dart';
import '../../../core/models/operations.dart';
import '../../../core/router/routes.dart';
import '../../../core/session/membership.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/role_scaffold.dart';
import '../../common/widgets/amenity_card.dart';

/// Shared things residents check before walking over. The admin adds or
/// removes them and can free one someone forgot to release.
class AdminAmenitiesScreen extends ConsumerWidget {
  const AdminAmenitiesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MembershipGate(
      title: 'Amenities',
      builder: (context, m) {
        final amenities = ref.watch(amenitiesProvider(m.pgId));
        final repo = ref.read(operationsRepositoryProvider);
        void add() => showGlassSheet<void>(
              context,
              title: 'Add an amenity',
              builder: (_) => _AmenityForm(pgId: m.pgId),
            );
        return RoleScaffold(
          eyebrow: 'Operations',
          title: 'Amenities',
          backFallback: Routes.pgAdmin,
          floatingActionButton: FloatingActionButton.extended(
            onPressed: add,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add amenity'),
          ),
          children: [
            AsyncView<List<Amenity>>(
              value: amenities,
              data: (list) => list.isEmpty
                  ? EmptyState(
                      icon: Icons.local_laundry_service_outlined,
                      title: 'No amenities yet',
                      message: 'Add the washing machine, iron or TV room so residents can see if it\'s free.',
                      actionLabel: 'Add amenity',
                      onAction: add,
                    )
                  : Column(
                      children: [
                        for (final a in list)
                          Padding(
                            padding: const EdgeInsets.only(bottom: AppSpacing.md - 4),
                            child: AmenityCard(
                              amenity: a,
                              action: Row(
                                children: [
                                  if (a.inUse)
                                    Expanded(
                                      child: OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          minimumSize: const Size(0, 44),
                                        ),
                                        onPressed: () => runAction(
                                          context,
                                          () => repo.setAmenityUse(m.pgId, a.id, uid: null),
                                          success: '${a.name} marked free',
                                        ),
                                        child: const Text('Mark as free'),
                                      ),
                                    )
                                  else
                                    const Spacer(),
                                  const SizedBox(width: AppSpacing.sm),
                                  IconButton(
                                    tooltip: 'Remove ${a.name}',
                                    onPressed: () async {
                                      final sure = await confirmAction(
                                        context,
                                        title: 'Remove ${a.name}?',
                                        message: 'Residents will no longer see it.',
                                        confirmLabel: 'Remove',
                                        destructive: true,
                                      );
                                      if (!sure || !context.mounted) return;
                                      await runAction(
                                        context,
                                        () => repo.deleteAmenity(m.pgId, a.id),
                                        success: '${a.name} removed',
                                      );
                                    },
                                    icon: const Icon(Icons.delete_outline_rounded),
                                  ),
                                ],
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

class _AmenityForm extends ConsumerStatefulWidget {
  const _AmenityForm({required this.pgId});

  final String pgId;

  @override
  ConsumerState<_AmenityForm> createState() => _AmenityFormState();
}

class _AmenityFormState extends ConsumerState<_AmenityForm> {
  final _name = TextEditingController(text: amenityKinds['washer']!.$1);
  String _kind = 'washer';
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      showToast(context, 'Give it a name.', error: true);
      return;
    }
    setState(() => _saving = true);
    final ok = await runAction(
      context,
      () => ref
          .read(operationsRepositoryProvider)
          .addAmenity(widget.pgId, name: _name.text, kind: _kind),
      success: '${_name.text.trim()} added',
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final k in amenityKinds.entries)
              ChoiceChip(
                avatar: Icon(k.value.$2, size: 18),
                label: Text(k.value.$1),
                selected: _kind == k.key,
                onSelected: (_) => setState(() {
                  _kind = k.key;
                  if (k.key != 'other') _name.text = k.value.$1;
                }),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: _name,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Name',
            hintText: 'Washing machine, 2nd floor',
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              : const Text('Add amenity'),
        ),
      ],
    );
  }
}
