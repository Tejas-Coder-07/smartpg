import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/phone_format.dart';
import '../../../core/widgets/feedback.dart';
import '../auth_errors.dart';
import '../widgets/auth_layout.dart';
import '../widgets/otp_field.dart';

class OtpVerifyScreen extends ConsumerStatefulWidget {
  const OtpVerifyScreen({
    super.key,
    required this.phoneNumber,
    required this.verificationId,
  });

  final String phoneNumber;
  final String verificationId;

  @override
  ConsumerState<OtpVerifyScreen> createState() => _OtpVerifyScreenState();
}

class _OtpVerifyScreenState extends ConsumerState<OtpVerifyScreen> {
  static const _resendCooldown = 30;

  final _codeController = TextEditingController();
  late String _verificationId = widget.verificationId;

  bool _verifying = false;
  bool _resending = false;
  String? _error;

  Timer? _ticker;
  int _secondsLeft = _resendCooldown;

  @override
  void initState() {
    super.initState();
    _startCooldown();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _codeController.dispose();
    super.dispose();
  }

  /// Resets the countdown. Callers outside initState wrap this in setState.
  void _startCooldown() {
    _ticker?.cancel();
    _secondsLeft = _resendCooldown;
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _secondsLeft <= 1) timer.cancel();
      if (!mounted) return;
      setState(() => _secondsLeft = _secondsLeft - 1);
    });
  }

  void _changeNumber() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(Routes.phone);
    }
  }

  Future<void> _verify() async {
    final code = _codeController.text.trim();
    if (code.length < 6) {
      setState(() => _error = 'Enter all 6 digits of the code.');
      return;
    }

    setState(() {
      _verifying = true;
      _error = null;
    });

    try {
      await ref.read(authServiceProvider).verifyOtp(
            verificationId: _verificationId,
            smsCode: code,
          );
      // Success. Don't navigate from here: the session listener resolves
      // the new user's role claim and the router sends them to the right
      // dashboard. (Calling go('/home') here raced that and could bounce a
      // just-signed-in user back to the phone screen.)
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _verifying = false;
        _error = friendlyAuthError(e);
        _codeController.clear();
      });
    }
  }

  Future<void> _resend() async {
    if (widget.phoneNumber.isEmpty) {
      _changeNumber();
      return;
    }
    setState(() {
      _resending = true;
      _error = null;
    });
    try {
      await ref.read(authServiceProvider).sendOtp(
            phoneNumber: widget.phoneNumber,
            onCodeSent: (verificationId) {
              if (!mounted) return;
              setState(() {
                _verificationId = verificationId;
                _resending = false;
                _codeController.clear();
                _startCooldown();
              });
              showToast(context, 'New code sent');
            },
            onAutoVerified: (_) {},
            onError: (e) {
              if (!mounted) return;
              setState(() {
                _resending = false;
                _error = friendlyAuthError(e);
              });
            },
          );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _resending = false;
        _error = friendlyAuthError(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final shownNumber = widget.phoneNumber.isEmpty
        ? 'your phone'
        : PhoneFormat.pretty(widget.phoneNumber);

    return AuthLayout(
      onBack: _verifying ? null : _changeNumber,
      headline: 'Check your\nmessages.',
      subhead: 'We sent a 6-digit code to $shownNumber.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Enter code', style: theme.textTheme.titleLarge),
              ),
              TextButton(
                onPressed: _verifying ? null : _changeNumber,
                child: const Text('Change number'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          OtpField(
            controller: _codeController,
            enabled: !_verifying,
            hasError: _error != null,
            onCompleted: (_) => _verify(),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 160),
            alignment: Alignment.topLeft,
            child: _error == null
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm + 2),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.error_outline_rounded,
                          size: 18,
                          color: scheme.error,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            _error!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.error,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton(
            onPressed: _verifying ? null : _verify,
            child: _verifying
                ? const SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : const Text('Verify and continue'),
          ),
          const SizedBox(height: AppSpacing.md),
          Center(
            child: _secondsLeft > 0
                ? Text(
                    'Didn\'t get it? Resend in 0:${_secondsLeft.toString().padLeft(2, '0')}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  )
                : TextButton.icon(
                    onPressed: _resending || _verifying ? null : _resend,
                    icon: _resending
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Resend code'),
                  ),
          ),
        ],
      ),
    );
  }
}
