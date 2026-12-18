import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/app_mode.dart';
import '../../../core/demo/demo_backend.dart';
import '../../../core/providers.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/phone_format.dart';
import '../auth_errors.dart';
import '../widgets/auth_layout.dart';

class PhoneEntryScreen extends ConsumerStatefulWidget {
  const PhoneEntryScreen({super.key});

  @override
  ConsumerState<PhoneEntryScreen> createState() => _PhoneEntryScreenState();
}

class _PhoneEntryScreenState extends ConsumerState<PhoneEntryScreen> {
  final _phoneController = TextEditingController();
  bool _sending = false;
  String? _error;

  /// Demo mode: whose account to open.
  DemoPersona _persona = DemoPersona.tenant;

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    final validation = PhoneFormat.validate(_phoneController.text);
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }
    FocusScope.of(context).unfocus();

    final phone = PhoneFormat.toE164(_phoneController.text);

    // Demo mode: no SMS code — sign straight in. The router sees the new
    // session and opens the home screen for that person's role.
    if (kDemoMode) {
      ref
          .read(sessionProvider)
          .signInDemo(phoneNumber: phone, persona: _persona);
      return;
    }

    setState(() {
      _sending = true;
      _error = null;
    });

    try {
      await ref.read(authServiceProvider).sendOtp(
            phoneNumber: phone,
            onCodeSent: (verificationId) {
              if (!mounted) return;
              setState(() => _sending = false);
              // push (not go) so the system back button returns here to fix
              // a mistyped number. The query params are URI-encoded — a raw
              // "+91…" used to arrive on the OTP screen as " 91…".
              context.push(
                Routes.otpFor(
                  phoneNumber: phone,
                  verificationId: verificationId,
                ),
              );
            },
            // Android instant verification: the session listener sees the
            // new user and the router moves on; nothing to do here.
            onAutoVerified: (_) {},
            onError: (e) {
              if (!mounted) return;
              setState(() {
                _sending = false;
                _error = friendlyAuthError(e);
              });
            },
          );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = friendlyAuthError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return AuthLayout(
      headline: 'Your PG,\nwithout the paperwork.',
      subhead: 'Rent, rooms, meals and maintenance — all in one place.',
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Sign in', style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.xs),
            Text(
              kDemoMode
                  ? 'Enter your mobile number to continue.'
                  : 'We\'ll text a 6-digit code to your mobile number.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            TextField(
              controller: _phoneController,
              enabled: !_sending,
              autofocus: true,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.telephoneNumberNational],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(10),
              ],
              style: theme.textTheme.titleMedium?.copyWith(letterSpacing: 1.2),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              onSubmitted: (_) => _sendOtp(),
              decoration: InputDecoration(
                labelText: 'Mobile number',
                hintText: '98765 43210',
                errorText: _error,
                errorMaxLines: 3,
                prefixIconConstraints: const BoxConstraints(),
                prefixIcon: Padding(
                  padding: const EdgeInsets.only(
                    left: AppSpacing.md,
                    right: AppSpacing.md - 4,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        PhoneFormat.countryCode,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md - 4),
                      Container(
                        width: 1,
                        height: 24,
                        color: scheme.outlineVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (kDemoMode) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                'Sign in as',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final persona in DemoPersona.values)
                    ChoiceChip(
                      label: Text(persona.label),
                      selected: _persona == persona,
                      onSelected: (_) => setState(() => _persona = persona),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: Text(
                  _persona.blurb,
                  key: ValueKey(_persona),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            FilledButton(
              onPressed: _sending ? null : _sendOtp,
              child: _sending
                  ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  : Text(kDemoMode ? 'Continue' : 'Send code'),
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  size: 16,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Residents, staff and PG owners all sign in here. You\'ll '
                    'see the screens for your role once you\'re in.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
