import 'package:flutter/material.dart';

import '../../../core/models/operations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/glass.dart';

/// An amenity and whether it's free, with an optional action button.
class AmenityCard extends StatelessWidget {
  const AmenityCard({
    super.key,
    required this.amenity,
    this.action,
    this.onTap,
  });

  final Amenity amenity;
  final Widget? action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final busy = amenity.inUse;
    final color = busy ? scheme.tertiary : scheme.primary;
    final since = amenity.since;
    final extra = action;

    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            GlassIcon(icon: amenity.icon, color: color),
            const SizedBox(width: AppSpacing.md - 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(amenity.name, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 2),
                  AnimatedSwitcher(
                    duration: AppMotion.medium,
                    child: Text(
                      busy
                          ? '${amenity.usedByName ?? 'Someone'} since ${since == null ? 'just now' : timeLabel(since)}'
                          : 'Free to use',
                      key: ValueKey('${amenity.inUse}${amenity.usedBy}'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            StatusChip(label: busy ? 'In use' : 'Free', color: color),
          ],
        ),
        if (extra != null) ...[
          const SizedBox(height: AppSpacing.md - 4),
          extra,
        ],
      ],
    );
    final tap = onTap;
    if (tap == null) return GlassPanel(child: body);
    return GlassCard(onTap: tap, child: body);
  }
}
