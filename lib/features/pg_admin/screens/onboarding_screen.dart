import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/functions_api.dart';
import '../../../core/data/pg_repository.dart';
import '../../../core/data/room_repository.dart';
import '../../../core/models/pg.dart';
import '../../../core/models/room.dart';
import '../../../core/router/routes.dart';
import '../../../core/session/membership.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/phone_format.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/role_scaffold.dart';
import '../widgets/room_form_sheet.dart';

/// Where a PG Admin sets up their property (PRD Section 4A): details,
/// rooms and beds, rent per sharing type, add-ons. Each step saves on its
/// own, so the admin can stop anywhere and come back.
class PgOnboardingScreen extends ConsumerWidget {
  const PgOnboardingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MembershipGate(
      title: 'Set up your PG',
      builder: (context, m) => _Wizard(pgId: m.pgId),
    );
  }
}

class _Wizard extends ConsumerStatefulWidget {
  const _Wizard({required this.pgId});

  final String pgId;

  @override
  ConsumerState<_Wizard> createState() => _WizardState();
}

class _WizardState extends ConsumerState<_Wizard> {
  int _step = 0;
  int _direction = 1;

  void _go(int step) => setState(() {
        _direction = step >= _step ? 1 : -1;
        _step = step.clamp(0, 3);
      });

  @override
  Widget build(BuildContext context) {
    final pgValue = ref.watch(pgProvider(widget.pgId));
    final rooms = ref.watch(roomsProvider(widget.pgId)).value ?? const <Room>[];
    final pg = pgValue.value;
    final done = [
      pg != null && pg.name.isNotEmpty && pg.address.isNotEmpty,
      rooms.isNotEmpty,
      pg?.startingRent != null,
      (pg?.addons.isNotEmpty ?? false),
    ];

    return RoleScaffold(
      eyebrow: 'Property setup',
      title: 'Set up your PG',
      backFallback: Routes.pgAdmin,
      children: [
        _StepRail(step: _step, done: done, onTap: _go),
        const SizedBox(height: AppSpacing.lg),
        AsyncView<Pg?>(
          value: pgValue,
          loadingHeight: 260,
          data: (pg) => pg == null
              ? const EmptyState(
                  icon: Icons.domain_disabled_outlined,
                  title: 'This PG no longer exists',
                  message: 'Contact SmartPG support.',
                )
              : AnimatedSwitcher(
                  duration: AppMotion.slow,
                  switchInCurve: AppMotion.enter,
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder: (child, anim) {
                    final incoming = child.key == ValueKey(_step);
                    final dx = (incoming ? 0.12 : -0.12) * _direction;
                    return FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween(
                          begin: Offset(dx, 0),
                          end: Offset.zero,
                        ).animate(anim),
                        child: child,
                      ),
                    );
                  },
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.topCenter,
                    children: [...previous, ?current],
                  ),
                  child: KeyedSubtree(
                    key: ValueKey(_step),
                    child: switch (_step) {
                      0 => _DetailsStep(pg: pg, onNext: () => _go(1)),
                      1 => _RoomsStep(pg: pg, rooms: rooms, onNext: () => _go(2)),
                      2 => _RentStep(pg: pg, onNext: () => _go(3)),
                      _ => _AddonsStep(pg: pg),
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

/// Four connected steps; the line fills as steps are completed.
class _StepRail extends StatelessWidget {
  const _StepRail({required this.step, required this.done, required this.onTap});

  final int step;
  final List<bool> done;
  final ValueChanged<int> onTap;

  static const _labels = ['Details', 'Rooms', 'Rent', 'Add-ons'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return GlassPanel(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
      child: Row(
        children: [
          for (var i = 0; i < 4; i++) ...[
            Expanded(
              child: Semantics(
                button: true,
                selected: i == step,
                label: '${_labels[i]}, step ${i + 1} of 4'
                    '${done[i] ? ', done' : ''}',
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadii.md),
                  onTap: () => onTap(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        AnimatedContainer(
                          duration: AppMotion.medium,
                          curve: AppMotion.spring,
                          width: i == step ? 40 : 34,
                          height: i == step ? 40 : 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: done[i]
                                ? scheme.primary
                                : i == step
                                    ? scheme.primary.withValues(alpha: 0.14)
                                    : Colors.transparent,
                            border: Border.all(
                              color: i == step || done[i]
                                  ? scheme.primary
                                  : scheme.outlineVariant,
                              width: 2,
                            ),
                            boxShadow: i == step
                                ? [
                                    BoxShadow(
                                      color: scheme.primary.withValues(alpha: 0.35),
                                      blurRadius: 16,
                                      spreadRadius: -4,
                                    ),
                                  ]
                                : null,
                          ),
                          child: done[i]
                              ? Icon(Icons.check_rounded,
                                  size: 18, color: scheme.onPrimary)
                              : Text(
                                  '${i + 1}',
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    color: i == step
                                        ? scheme.primary
                                        : scheme.onSurfaceVariant,
                                  ),
                                ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _labels[i],
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: i == step
                                ? scheme.onSurface
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({
    required this.title,
    required this.message,
    required this.children,
  });

  final String title;
  final String message;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassPanel(
      padding: const EdgeInsets.all(AppSpacing.page),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: theme.textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text(
            message,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.lg - 4),
          ...children,
        ],
      ),
    );
  }
}

Widget _busyLabel(bool busy, String label) => busy
    ? const SizedBox.square(
        dimension: 22,
        child: CircularProgressIndicator(strokeWidth: 2.5),
      )
    : Text(label);

// ---- Step 1: details ----------------------------------------------------

class _DetailsStep extends ConsumerStatefulWidget {
  const _DetailsStep({required this.pg, required this.onNext});

  final Pg pg;
  final VoidCallback onNext;

  @override
  ConsumerState<_DetailsStep> createState() => _DetailsStepState();
}

class _DetailsStepState extends ConsumerState<_DetailsStep> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.pg.name);
  late final _address = TextEditingController(text: widget.pg.address);
  late final _upi = TextEditingController(text: widget.pg.upiId);
  final _coAdmin = TextEditingController();
  bool _saving = false;
  bool _adding = false;

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _upi.dispose();
    _coAdmin.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final ok = await runAction(
      context,
      () => ref.read(pgRepositoryProvider).updateDetails(
            widget.pg.id,
            name: _name.text,
            address: _address.text,
            upiId: _upi.text,
          ),
      success: 'PG details saved',
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) widget.onNext();
  }

  Future<void> _addCoAdmin() async {
    final error = PhoneFormat.validate(_coAdmin.text);
    if (error != null) {
      showToast(context, error, error: true);
      return;
    }
    setState(() => _adding = true);
    final ok = await runAction(
      context,
      () => ref.read(functionsApiProvider).addCoAdmin(
            pgId: widget.pg.id,
            phone: PhoneFormat.toE164(_coAdmin.text),
          ),
      success: 'Co-admin added. They can sign in with that number now.',
    );
    if (!mounted) return;
    setState(() => _adding = false);
    if (ok) _coAdmin.clear();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canAddAdmin = widget.pg.adminUids.length < 2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StepCard(
          title: 'PG details',
          message: 'This is what residents see when they search for you.',
          children: [
            Form(
              key: _form,
              child: Column(
                children: [
                  TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'PG name'),
                    validator: (v) =>
                        (v ?? '').trim().isEmpty ? 'Enter the PG\'s name' : null,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: _address,
                    textCapitalization: TextCapitalization.words,
                    maxLines: 2,
                    minLines: 1,
                    decoration: const InputDecoration(
                      labelText: 'Address',
                      hintText: 'Street, area, city',
                    ),
                    validator: (v) =>
                        (v ?? '').trim().isEmpty ? 'Enter the address' : null,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: _upi,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'UPI ID for rent (optional)',
                      hintText: 'yourpg@okbank',
                      helperText: 'Shown to residents on their Rent screen.',
                    ),
                    validator: (v) {
                      final t = (v ?? '').trim();
                      if (t.isEmpty) return null;
                      return RegExp(r'^[\w.\-]{2,}@[a-zA-Z]{2,}$').hasMatch(t)
                          ? null
                          : 'That doesn\'t look like a UPI ID';
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _busyLabel(_saving, 'Save and continue'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        _StepCard(
          title: 'Admins',
          message: canAddAdmin
              ? 'A PG can have two admins. Add someone who shares the work.'
              : 'Your PG has two admins, the most allowed.',
          children: [
            Row(
              children: [
                Icon(Icons.admin_panel_settings_outlined,
                    color: theme.colorScheme.primary),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  '${widget.pg.adminUids.length} of 2 admins',
                  style: theme.textTheme.titleSmall,
                ),
              ],
            ),
            if (canAddAdmin) ...[
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _coAdmin,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                decoration: const InputDecoration(
                  labelText: 'Co-admin\'s mobile number',
                  prefixText: '+91 ',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                onPressed: _adding ? null : _addCoAdmin,
                icon: const Icon(Icons.person_add_alt_rounded),
                label: _busyLabel(_adding, 'Add co-admin'),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

// ---- Step 2: rooms ------------------------------------------------------

class _RoomsStep extends StatelessWidget {
  const _RoomsStep({required this.pg, required this.rooms, required this.onNext});

  final Pg pg;
  final List<Room> rooms;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final beds = rooms.fold<int>(0, (n, r) => n + r.beds.length);
    return _StepCard(
      title: 'Rooms & beds',
      message: rooms.isEmpty
          ? 'Add each room and how many people share it.'
          : '${rooms.length} room${rooms.length == 1 ? '' : 's'}, $beds bed${beds == 1 ? '' : 's'}. Tap a room to change it.',
      children: [
        for (final room in rooms)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: GlassIcon(icon: Icons.meeting_room_outlined, size: 40),
            title: Text('Room ${room.roomNumber}'),
            subtitle: Text(
              '${sharingLabel(room.sharingType)}, ${rupees(room.baseRent)} per bed',
            ),
            trailing: const Icon(Icons.edit_outlined, size: 20),
            onTap: () => showRoomSheet(context, pgId: pg.id, pg: pg, room: room),
          ),
        if (rooms.isNotEmpty) const SizedBox(height: AppSpacing.sm),
        OutlinedButton.icon(
          onPressed: () => showRoomSheet(context, pgId: pg.id, pg: pg),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Add a room'),
        ),
        const SizedBox(height: AppSpacing.md - 4),
        FilledButton(
          onPressed: rooms.isEmpty
              ? () => showToast(context, 'Add at least one room first.',
                  error: true)
              : onNext,
          child: const Text('Continue'),
        ),
        if (rooms.isEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Tip: set rent per sharing type in the next step and new rooms '
            'pick it up automatically.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

// ---- Step 3: rent -------------------------------------------------------

class _RentStep extends ConsumerStatefulWidget {
  const _RentStep({required this.pg, required this.onNext});

  final Pg pg;
  final VoidCallback onNext;

  @override
  ConsumerState<_RentStep> createState() => _RentStepState();
}

class _RentStepState extends ConsumerState<_RentStep> {
  late final _controllers = {
    for (final s in sharingTypes)
      s: TextEditingController(
        text: (widget.pg.rentBySharing[s] ?? 0) > 0
            ? widget.pg.rentBySharing[s]!.round().toString()
            : '',
      ),
  };
  bool _applyToRooms = true;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final rents = <String, double>{};
    for (final e in _controllers.entries) {
      final v = double.tryParse(e.value.text) ?? 0;
      if (v > 0) rents[e.key] = v;
    }
    if (rents.isEmpty) {
      showToast(context, 'Enter rent for at least one sharing type.', error: true);
      return;
    }
    setState(() => _saving = true);
    final ok = await runAction(context, () async {
      await ref.read(pgRepositoryProvider).updateRents(widget.pg.id, rents);
      if (_applyToRooms) {
        final rooms = ref.read(roomRepositoryProvider);
        for (final e in rents.entries) {
          await rooms.applyRent(widget.pg.id, e.key, e.value);
        }
      }
    }, success: 'Rent saved');
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) widget.onNext();
  }

  @override
  Widget build(BuildContext context) {
    return _StepCard(
      title: 'Rent by sharing type',
      message: 'Monthly rent per bed. Leave a type blank if you don\'t offer it.',
      children: [
        for (final s in sharingTypes) ...[
          TextField(
            controller: _controllers[s],
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: sharingLabel(s),
              prefixText: '₹ ',
              suffixText: 'per month',
            ),
          ),
          const SizedBox(height: AppSpacing.md - 4),
        ],
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _applyToRooms,
          onChanged: (v) => setState(() => _applyToRooms = v ?? true),
          title: const Text('Update existing rooms too'),
          subtitle: const Text(
            'Current residents keep the rent they joined at.',
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _busyLabel(_saving, 'Save and continue'),
        ),
      ],
    );
  }
}

// ---- Step 4: add-ons ----------------------------------------------------

class _AddonsStep extends ConsumerStatefulWidget {
  const _AddonsStep({required this.pg});

  final Pg pg;

  @override
  ConsumerState<_AddonsStep> createState() => _AddonsStepState();
}

class _AddonsStepState extends ConsumerState<_AddonsStep> {
  final _name = TextEditingController();
  final _price = TextEditingController();
  bool _busy = false;

  static const _suggestions = ['Meals', 'Laundry', 'Wi-Fi', 'AC', 'Parking'];

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _write(List<Addon> addons, String message) async {
    setState(() => _busy = true);
    await runAction(
      context,
      () => ref.read(pgRepositoryProvider).updateAddons(widget.pg.id, addons),
      success: message,
    );
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _add() async {
    final name = _name.text.trim();
    final price = double.tryParse(_price.text) ?? 0;
    if (name.isEmpty || price <= 0) {
      showToast(context, 'Give the add-on a name and a monthly price.', error: true);
      return;
    }
    final addon = Addon(
      id: '${name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_')}_${DateTime.now().millisecondsSinceEpoch % 100000}',
      name: name,
      price: price,
    );
    await _write([...widget.pg.addons, addon], '$name added');
    _name.clear();
    _price.clear();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final addons = widget.pg.addons;
    final unused = _suggestions
        .where((s) => !addons.any((a) => a.name.toLowerCase() == s.toLowerCase()))
        .toList();
    return _StepCard(
      title: 'Add-on packages',
      message: 'Optional extras residents pay for on top of rent.',
      children: [
        for (final a in addons)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: GlassIcon(icon: Icons.add_shopping_cart_rounded, size: 40),
            title: Text(a.name),
            subtitle: Text('${rupees(a.price)} per month'),
            trailing: IconButton(
              tooltip: 'Remove ${a.name}',
              onPressed: _busy
                  ? null
                  : () => _write(
                        addons.where((x) => x.id != a.id).toList(),
                        '${a.name} removed',
                      ),
              icon: const Icon(Icons.remove_circle_outline_rounded),
            ),
          ),
        if (unused.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final s in unused)
                ActionChip(
                  avatar: const Icon(Icons.add_rounded, size: 18),
                  label: Text(s),
                  onPressed: () => setState(() => _name.text = s),
                ),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 3,
              child: TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Add-on'),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              flex: 2,
              child: TextField(
                controller: _price,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Price',
                  prefixText: '₹ ',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md - 4),
        OutlinedButton.icon(
          onPressed: _busy ? null : _add,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Add add-on'),
        ),
        const SizedBox(height: AppSpacing.md - 4),
        FilledButton.icon(
          onPressed: () {
            showToast(context, 'Setup saved. Residents can now find you.');
            context.go(Routes.pgAdmin);
          },
          icon: const Icon(Icons.check_rounded),
          label: const Text('Finish setup'),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Changes here save as you make them.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
