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
import '../../../core/widgets/module_tile.dart';
import '../../../core/widgets/role_scaffold.dart';
import '../../common/widgets/log_list.dart';

/// One big button: "I'm heading out" or "I'm back", and your history.
class ResidentEntryExitScreen extends ConsumerStatefulWidget {
  const ResidentEntryExitScreen({super.key});

  @override
  ConsumerState<ResidentEntryExitScreen> createState() =>
      _ResidentEntryExitScreenState();
}

class _ResidentEntryExitScreenState
    extends ConsumerState<ResidentEntryExitScreen> {
  final _note = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _log(Membership m, Direction direction) async {
    setState(() => _saving = true);
    HapticFeedback.mediumImpact();
    final me = ref.read(myResidentProvider(m)).value;
    final ok = await runAction(
      context,
      () => ref.read(operationsRepositoryProvider).logMovement(
            m.pgId,
            uid: m.uid,
            name: me?.name ?? 'Resident',
            roomNumber: me?.roomNumber,
            direction: direction,
            note: _note.text,
          ),
      success: direction == Direction.out ? 'Logged: you\'re out. Stay safe.' : 'Welcome back',
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) _note.clear();
  }

  @override
  Widget build(BuildContext context) {
    return MembershipGate(
      title: 'Entry & exit',
      builder: (context, m) {
        final logs = ref.watch(myLogsProvider(m));
        // Kept alive so each log carries the resident's name and room.
        ref.watch(myResidentProvider(m));
        final list = logs.value ?? const <EntryExitLog>[];
        final out = list.isNotEmpty && list.first.direction == Direction.out;
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        final color = out ? scheme.primary : scheme.tertiary;

        return RoleScaffold(
          eyebrow: 'Resident',
          title: 'Entry & exit',
          backFallback: Routes.resident,
          children: [
            GlassPanel(
              padding: const EdgeInsets.all(AppSpacing.page),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AnimatedSwitcher(
                    duration: AppMotion.medium,
                    child: Text(
                      logs.isLoading
                          ? 'Checking…'
                          : out
                              ? 'You\'re out since ${whenLabel(list.first.at).toLowerCase()}'
                              : 'You\'re in',
                      key: ValueKey(out),
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: _note,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: out ? 'Note (optional)' : 'Where to? (optional)',
                      hintText: out ? '' : 'Office, back by 10 PM',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _BigButton(
                    color: color,
                    icon: out ? Icons.home_rounded : Icons.directions_walk_rounded,
                    label: out ? 'I\'m back' : 'I\'m heading out',
                    busy: _saving || logs.isLoading,
                    onPressed: () => _log(m, out ? Direction.back : Direction.out),
                  ),
                ],
              ),
            ),
            const SectionLabel('Your history'),
            AsyncView<List<EntryExitLog>>(
              value: logs,
              data: (l) => l.isEmpty
                  ? const EmptyState(
                      icon: Icons.history_rounded,
                      title: 'Nothing logged yet',
                      message: 'Your trips out and back appear here.',
                    )
                  : LogList(logs: l.take(40).toList(), showNames: false),
            ),
          ],
        );
      },
    );
  }
}

/// A tall, glowing button that lifts when pressed.
class _BigButton extends StatefulWidget {
  const _BigButton({
    required this.color,
    required this.icon,
    required this.label,
    required this.busy,
    required this.onPressed,
  });

  final Color color;
  final IconData icon;
  final String label;
  final bool busy;
  final VoidCallback onPressed;

  @override
  State<_BigButton> createState() => _BigButtonState();
}

class _BigButtonState extends State<_BigButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      enabled: !widget.busy,
      label: widget.label,
      child: GestureDetector(
        onTapDown: widget.busy ? null : (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: widget.busy ? null : (_) => setState(() => _down = false),
        onTap: widget.busy ? null : widget.onPressed,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          height: 84,
          transform: Matrix4.translationValues(0, _down ? 3 : 0, 0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.lg),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.lerp(widget.color, Colors.white, 0.12)!,
                widget.color,
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: widget.color.withValues(alpha: _down ? 0.25 : 0.45),
                blurRadius: _down ? 10 : 24,
                offset: Offset(0, _down ? 4 : 12),
                spreadRadius: -6,
              ),
            ],
          ),
          child: Center(
            child: AnimatedSwitcher(
              duration: AppMotion.medium,
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: ScaleTransition(scale: anim, child: child),
              ),
              child: widget.busy
                  ? const SizedBox.square(
                      key: ValueKey('busy'),
                      dimension: 26,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : Row(
                      key: ValueKey(widget.label),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(widget.icon, color: Colors.white, size: 28),
                        const SizedBox(width: AppSpacing.sm + 2),
                        Text(
                          widget.label,
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
