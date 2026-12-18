import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ambient_background.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/motion.dart';

/// Any path that doesn't match a route ends up here, with a way back,
/// instead of go_router's bare default error page.
class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key, required this.path});

  final String path;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return AmbientBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: GlassPanel(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  radius: AppRadii.xl,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GlassIcon(
                        icon: Icons.signpost_outlined,
                        color: scheme.tertiary,
                        size: 72,
                      ).reveal(0),
                      const SizedBox(height: AppSpacing.lg),
                      Text(
                        'This page doesn\'t exist',
                        style: theme.textTheme.headlineSmall,
                        textAlign: TextAlign.center,
                      ).reveal(1),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'There\'s nothing at $path. It may have moved, or the link was mistyped.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ).reveal(2),
                      const SizedBox(height: AppSpacing.xl),
                      FilledButton.icon(
                        // `/` resolves to the right dashboard for whoever is
                        // signed in, or to sign-in if nobody is.
                        onPressed: () => context.go(Routes.root),
                        icon: const Icon(Icons.home_rounded),
                        label: const Text('Take me home'),
                      ).reveal(3),
                      const SizedBox(height: AppSpacing.sm),
                      TextButton(
                        onPressed: () => context.canPop()
                            ? context.pop()
                            : context.go(Routes.root),
                        child: const Text('Go back'),
                      ),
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
