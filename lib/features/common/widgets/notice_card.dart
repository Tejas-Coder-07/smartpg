import 'package:flutter/material.dart';

import '../../../core/models/operations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/glass.dart';

/// One notice on the board. Pinned notices carry a turmeric wash.
class NoticeCard extends StatelessWidget {
  const NoticeCard({super.key, required this.notice, this.onTap, this.compact = false});

  final Notice notice;
  final VoidCallback? onTap;

  /// Two lines of body, for previews on the home screen.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (notice.pinned) ...[
              Icon(Icons.push_pin_rounded, size: 16, color: scheme.tertiary),
              const SizedBox(width: 6),
            ],
            Expanded(
              child: Text(notice.title, style: theme.textTheme.titleMedium),
            ),
            Text(
              whenLabel(notice.createdAt).split(',').first,
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        if (notice.body.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xs + 2),
          Text(
            notice.body,
            maxLines: compact ? 2 : null,
            overflow: compact ? TextOverflow.ellipsis : null,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
    final tap = onTap;
    final tint = notice.pinned ? scheme.tertiary : null;
    if (tap == null) {
      return GlassPanel(tint: tint, tintStrength: 0.08, child: body);
    }
    return GlassCard(onTap: tap, tint: tint, tintStrength: 0.08, child: body);
  }
}
