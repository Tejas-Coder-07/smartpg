import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/functions_api.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/phone_format.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/role_scaffold.dart';

/// Create a PG and hand it to its first admin. The admin signs in with the
/// number given here and lands straight on their PG's setup.
class ProvisionPgScreen extends ConsumerStatefulWidget {
  const ProvisionPgScreen({super.key});

  @override
  ConsumerState<ProvisionPgScreen> createState() => _ProvisionPgScreenState();
}

class _ProvisionPgScreenState extends ConsumerState<ProvisionPgScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    String? pgId;
    final ok = await runAction(
      context,
      () async {
        pgId = await ref.read(functionsApiProvider).provisionPg(
              name: _name.text.trim(),
              address: _address.text.trim(),
              adminPhone: PhoneFormat.toE164(_phone.text),
            );
      },
      success: '${_name.text.trim()} is live on a trial plan',
    );
    if (!mounted) return;
    setState(() => _saving = false);
    final id = pgId;
    if (ok && id != null && id.isNotEmpty) {
      context.pushReplacement(Routes.saPg(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return RoleScaffold(
      eyebrow: 'Platform',
      title: 'Provision a PG',
      backFallback: Routes.superAdmin,
      children: [
        GlassPanel(
          padding: const EdgeInsets.all(AppSpacing.page),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('The PG', style: theme.textTheme.titleLarge),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _name,
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(labelText: 'PG name'),
                  validator: (v) => (v ?? '').trim().isEmpty ? 'Enter the PG\'s name' : null,
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _address,
                  textCapitalization: TextCapitalization.words,
                  minLines: 1,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Address',
                    hintText: 'Street, area, city',
                  ),
                  validator: (v) => (v ?? '').trim().isEmpty ? 'Enter the address' : null,
                ),
                const SizedBox(height: AppSpacing.lg),
                Text('Its first admin', style: theme.textTheme.titleLarge),
                const SizedBox(height: 4),
                Text(
                  'They sign in with this number and can add one co-admin later.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Admin\'s mobile number',
                    prefixText: '+91 ',
                  ),
                  validator: (v) => PhoneFormat.validate(v ?? ''),
                ),
                const SizedBox(height: AppSpacing.lg),
                FilledButton.icon(
                  onPressed: _saving ? null : _submit,
                  icon: _saving
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2.4),
                        )
                      : const Icon(Icons.rocket_launch_outlined),
                  label: const Text('Create PG'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
