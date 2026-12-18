import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/glass.dart';

/// ‹ Oct 2026 › — steps through months. Never goes past the current month.
class MonthSwitcher extends StatelessWidget {
  const MonthSwitcher({
    super.key,
    required this.month,
    required this.onChanged,
  });

  final DateTime month;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = monthStart(DateTime.now());
    final atLatest = !month.isBefore(now);
    return GlassPanel(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      radius: 99,
      child: Row(
        children: [
          IconButton(
            tooltip: 'Previous month',
            onPressed: () => onChanged(DateTime(month.year, month.month - 1)),
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: AppMotion.medium,
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(0, 0.4),
                    end: Offset.zero,
                  ).animate(anim),
                  child: child,
                ),
              ),
              child: Text(
                monthLabel(month),
                key: ValueKey(month),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Next month',
            onPressed: atLatest
                ? null
                : () => onChanged(DateTime(month.year, month.month + 1)),
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }
}

/// One group of bars in [GroupedBarChart].
class BarGroup {
  const BarGroup({required this.label, required this.values});

  final String label;
  final List<double> values;
}

/// Side-by-side bars per group (e.g. rent vs expenses per month) that grow
/// up from the baseline when they first appear.
class GroupedBarChart extends StatelessWidget {
  const GroupedBarChart({
    super.key,
    required this.groups,
    required this.colors,
    this.height = 200,
    this.highlightIndex,
  });

  final List<BarGroup> groups;
  final List<Color> colors;
  final double height;

  /// The group drawn at full strength; others are slightly dimmed.
  final int? highlightIndex;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final still = MediaQuery.disableAnimationsOf(context);
    final maxValue = groups
        .expand((g) => g.values)
        .fold<double>(0, (a, b) => b > a ? b : a);

    return Semantics(
      label: groups
          .map((g) => '${g.label}: ${g.values.map(rupees).join(' and ')}')
          .join('. '),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: still ? 1 : 0, end: 1),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (context, t, _) => SizedBox(
          height: height,
          child: CustomPaint(
            painter: _BarsPainter(
              groups: groups,
              colors: colors,
              maxValue: maxValue == 0 ? 1 : maxValue,
              progress: t,
              highlightIndex: highlightIndex,
              labelStyle: theme.textTheme.labelSmall!.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              gridColor: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
            ),
          ),
        ),
      ),
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter({
    required this.groups,
    required this.colors,
    required this.maxValue,
    required this.progress,
    required this.highlightIndex,
    required this.labelStyle,
    required this.gridColor,
  });

  final List<BarGroup> groups;
  final List<Color> colors;
  final double maxValue;
  final double progress;
  final int? highlightIndex;
  final TextStyle labelStyle;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (groups.isEmpty) return;
    const labelSpace = 22.0;
    final chartHeight = size.height - labelSpace;
    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = chartHeight * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    final groupWidth = size.width / groups.length;
    final barCount = groups.first.values.length;
    final barWidth = (groupWidth * 0.62) / barCount;
    for (var g = 0; g < groups.length; g++) {
      final group = groups[g];
      final dim = highlightIndex != null && highlightIndex != g;
      final left = groupWidth * g + groupWidth * 0.19;
      for (var b = 0; b < group.values.length; b++) {
        final h = chartHeight * (group.values[b] / maxValue) * progress;
        final rect = RRect.fromRectAndCorners(
          Rect.fromLTWH(left + barWidth * b + 1, chartHeight - h,
              barWidth - 2, h),
          topLeft: const Radius.circular(6),
          topRight: const Radius.circular(6),
        );
        final color = colors[b % colors.length];
        canvas.drawRRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                color.withValues(alpha: dim ? 0.45 : 1),
                color.withValues(alpha: dim ? 0.20 : 0.55),
              ],
            ).createShader(rect.outerRect),
        );
      }
      final tp = TextPainter(
        text: TextSpan(text: group.label, style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: groupWidth);
      tp.paint(
        canvas,
        Offset(groupWidth * g + (groupWidth - tp.width) / 2, chartHeight + 6),
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.progress != progress ||
      old.groups != groups ||
      old.highlightIndex != highlightIndex;
}

/// A labelled horizontal bar: category name, amount, and its share.
class ShareBar extends StatelessWidget {
  const ShareBar({
    super.key,
    required this.label,
    required this.value,
    required this.fraction,
    required this.color,
  });

  final String label;
  final String value;
  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
              Text(
                value,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: fraction.clamp(0, 1)),
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => LinearProgressIndicator(
                value: v,
                minHeight: 8,
                color: color,
                backgroundColor: color.withValues(alpha: 0.12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A legend dot + label.
class LegendDot extends StatelessWidget {
  const LegendDot({super.key, required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.labelMedium),
      ],
    );
  }
}
