import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'glass.dart';

enum InfoBannerTone { brand, attention, neutral, danger }

/// A tinted glass callout with an icon, a title, a message and an optional
/// action.
class InfoBanner extends StatelessWidget {
  const InfoBanner({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.tone = InfoBannerTone.brand,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final InfoBannerTone tone;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final Color? accent = switch (tone) {
      InfoBannerTone.brand => scheme.primary,
      InfoBannerTone.attention => scheme.tertiary,
      InfoBannerTone.danger => scheme.error,
      InfoBannerTone.neutral => null,
    };
    final label = actionLabel;

    return GlassPanel(
      tint: accent,
      tintStrength: 0.12,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GlassIcon(
                icon: icon,
                size: 38,
                color: accent ?? scheme.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.md - 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 2),
                    Text(title, style: theme.textTheme.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      message,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (label != null && onAction != null) ...[
            const SizedBox(height: AppSpacing.md - 4),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md + 4,
                  ),
                  backgroundColor: accent ?? scheme.primary,
                  foregroundColor: switch (tone) {
                    InfoBannerTone.attention => scheme.onTertiary,
                    InfoBannerTone.danger => scheme.onError,
                    _ => scheme.onPrimary,
                  },
                ),
                onPressed: onAction,
                child: Text(label),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
