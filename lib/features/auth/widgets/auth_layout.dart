import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ambient_background.dart';
import '../../../core/widgets/brand_mark.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/motion.dart';

/// Frame for the sign-in screens: the floating backdrop, the brand mark
/// turning gently in 3D, a large headline, and the form on a pane of glass.
/// Scrolls when the keyboard is up and caps its width on tablets/web.
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.headline,
    required this.subhead,
    required this.child,
    this.onBack,
  });

  final String headline;
  final String subhead;
  final Widget child;

  /// Shows a back arrow above the headline when set.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final insets = MediaQuery.paddingOf(context);
    final glass = GlassStyle.of(context);
    final back = onBack;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: AmbientBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: BackdropGroup(
            child: Center(
              child: SingleChildScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  insets.top + AppSpacing.md,
                  AppSpacing.lg,
                  insets.bottom + AppSpacing.lg,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: 52,
                        child: Row(
                          children: [
                            if (back != null) ...[
                              IconButton(
                                onPressed: back,
                                tooltip: 'Back',
                                style: IconButton.styleFrom(
                                  backgroundColor: glass.fillTop,
                                  side: BorderSide(color: glass.border),
                                  fixedSize: const Size(44, 44),
                                ),
                                icon: const Icon(Icons.arrow_back_rounded),
                              ),
                              const SizedBox(width: AppSpacing.md - 4),
                            ],
                            const BrandMark(size: 40, floating: true),
                          ],
                        ),
                      ).reveal(0),
                      const SizedBox(height: AppSpacing.xl + AppSpacing.sm),
                      Text(headline, style: theme.textTheme.displaySmall).reveal(1),
                      const SizedBox(height: AppSpacing.sm + 2),
                      Text(
                        subhead,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ).reveal(2),
                      const SizedBox(height: AppSpacing.xl),
                      GlassPanel(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        radius: AppRadii.xl,
                        child: child,
                      ).reveal(3),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
