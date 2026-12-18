import 'package:flutter/material.dart';

import '../../../core/models/operations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/feedback.dart';

/// Entry/exit logs grouped under day headings.
class LogList extends StatelessWidget {
  const LogList({super.key, required this.logs, this.showNames = true});

  final List<EntryExitLog> logs;
  final bool showNames;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final byDay = <DateTime, List<EntryExitLog>>{};
    for (final l in logs) {
      byDay.putIfAbsent(dateOnly(l.at), () => []).add(l);
    }
    final today = dateOnly(DateTime.now());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final day in byDay.entries) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, AppSpacing.md, 4, AppSpacing.sm),
            child: Text(
              day.key == today
                  ? 'Today'
                  : day.key == today.subtract(const Duration(days: 1))
                      ? 'Yesterday'
                      : dayLabel(day.key),
              style: theme.textTheme.titleSmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          GlassList(
            children: [
              for (final l in day.value)
                ListTile(
                  leading: InitialsAvatar(
                    text: l.direction == Direction.out ? '↗' : '↙',
                    color: l.direction == Direction.out
                        ? scheme.tertiary
                        : scheme.primary,
                  ),
                  title: Text(
                    showNames
                        ? '${l.name} ${l.direction == Direction.out ? 'went out' : 'came back'}'
                        : l.direction == Direction.out
                            ? 'Went out'
                            : 'Came back',
                  ),
                  subtitle: Text(
                    [
                      if (showNames && l.roomNumber != null) 'Room ${l.roomNumber}',
                      if (l.note != null) l.note!,
                    ].join(', ').ifEmpty('No note'),
                  ),
                  trailing: Text(
                    timeLabel(l.at),
                    style: theme.textTheme.labelLarge,
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
