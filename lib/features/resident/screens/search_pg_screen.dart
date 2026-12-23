import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/people_repository.dart';
import '../../../core/data/pg_repository.dart';
import '../../../core/models/app_role.dart';
import '../../../core/models/pg.dart';
import '../../../core/models/user_profile.dart';
import '../../../core/providers.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/phone_format.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/glass.dart';
import '../../../core/widgets/module_tile.dart';
import '../../../core/widgets/role_scaffold.dart';

/// Landing screen for a signed-in user with no role claim yet (a brand-new
/// resident), and where existing residents go to join another PG (PRD
/// Section 4B): search the public directory, request a bed, wait for the
/// admin's approval.
class SearchPgScreen extends ConsumerStatefulWidget {
  const SearchPgScreen({super.key});

  @override
  ConsumerState<SearchPgScreen> createState() => _SearchPgScreenState();
}

class _SearchPgScreenState extends ConsumerState<SearchPgScreen> {
  String _query = '';
  bool _checking = false;

  /// A resident's role claim is set by a Cloud Function when they're
  /// approved, but the app keeps using its cached ID token for up to an
  /// hour. Without this, a just-approved resident stayed stuck here.
  Future<void> _checkApproval() async {
    setState(() => _checking = true);
    var role = AppRole.unknown;
    final ok = await runAction(context, () async {
      role = await ref.read(sessionProvider).refreshClaims();
    });
    if (!mounted) return;
    setState(() => _checking = false);
    // A new role makes the router move us to the right home on its own.
    if (ok && role == AppRole.unknown) {
      showToast(context, 'Not approved yet. Your PG admin will review your request.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final uid = session.uid;
    final isResident = session.role == AppRole.resident;
    final profile = uid == null ? null : ref.watch(userProfileProvider(uid)).value;
    final pending = profile?.pendingJoin;
    final directory = ref.watch(directoryProvider);
    final theme = Theme.of(context);

    return RoleScaffold(
      eyebrow: isResident ? 'Resident' : 'Welcome',
      title: isResident ? 'Join another PG' : 'Find your PG',
      backFallback: isResident ? Routes.resident : null,
      topSearch: TextField(
        onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
        textInputAction: TextInputAction.search,
        decoration: const InputDecoration(
          isDense: true,
          prefixIcon: Icon(Icons.search_rounded, size: 20),
          hintText: 'PG name or area',
          hintStyle: TextStyle(fontSize: 13),
          contentPadding: EdgeInsets.symmetric(vertical: 10),
        ),
      ),
      children: [
        Text(
          isResident
              ? 'Moving, or adding a second place? Joining works the same way as the first time.'
              : 'You\'re signed in. Find your PG, ask for a bed, and you\'re in once the admin approves.',
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        _Progress(
          phone: session.phoneNumber,
          pending: pending,
        ),
        if (pending != null) ...[
          const SizedBox(height: AppSpacing.md),
          _PendingCard(
            pending: pending,
            checking: _checking,
            onCheck: _checkApproval,
            onCancel: () async {
              final sure = await confirmAction(
                context,
                title: 'Withdraw your request?',
                message: '${pending.pgName} will no longer see it. You can ask again any time.',
                confirmLabel: 'Withdraw',
                destructive: true,
              );
              if (!sure || !context.mounted || uid == null) return;
              await runAction(
                context,
                () => ref
                    .read(peopleRepositoryProvider)
                    .cancelRequest(pgId: pending.pgId, uid: uid),
                success: 'Request withdrawn',
              );
            },
          ),
        ] else ...[
          AsyncView<List<PgListing>>(
            value: directory,
            data: (all) {
              final shown = all
                  .where((p) =>
                      _query.isEmpty ||
                      p.name.toLowerCase().contains(_query) ||
                      p.address.toLowerCase().contains(_query))
                  .toList();
              if (shown.isEmpty) {
                return EmptyState(
                  icon: Icons.travel_explore_rounded,
                  title: all.isEmpty ? 'No PGs listed yet' : 'No PG matches "$_query"',
                  message: all.isEmpty
                      ? 'PGs appear here once they\'re set up on SmartPG.'
                      : 'Check the spelling, or search by area instead.',
                );
              }
              return Column(
                children: [
                  for (final p in shown)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.md - 4),
                      child: _ListingCard(
                        listing: p,
                        onTap: () => _request(context, p, profile),
                      ),
                    ),
                ],
              );
            },
          ),
          if (!isResident) ...[
            const SizedBox(height: AppSpacing.md),
            Center(
              child: TextButton.icon(
                onPressed: _checking ? null : _checkApproval,
                icon: const Icon(Icons.verified_outlined),
                label: const Text('Your admin added you directly? Check now'),
              ),
            ),
          ],
        ],
      ],
    );
  }

  Future<void> _request(BuildContext context, PgListing p, UserProfile? profile) {
    return showGlassSheet<void>(
      context,
      title: p.name,
      subtitle: p.address,
      builder: (_) => _JoinForm(listing: p, profile: profile),
    );
  }
}

/// Signed in → request sent → approved, as three connected steps.
class _Progress extends StatelessWidget {
  const _Progress({required this.phone, required this.pending});

  final String? phone;
  final PendingJoin? pending;

  @override
  Widget build(BuildContext context) {
    final sent = pending != null;
    return GlassPanel(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.lg, AppSpacing.md, AppSpacing.sm),
      child: Column(
        children: [
          _Step(
            state: _StepState.done,
            title: 'Signed in',
            detail: phone == null ? 'Your account is ready.' : 'As ${PhoneFormat.pretty(phone!)}',
          ),
          _Step(
            state: sent ? _StepState.done : _StepState.current,
            title: sent ? 'Request sent to ${pending!.pgName}' : 'Request a bed',
            detail: sent
                ? 'Sent ${whenLabel(pending!.requestedAt).toLowerCase()}.'
                : 'Search for your PG below and tap it.',
          ),
          _Step(
            state: sent ? _StepState.current : _StepState.upcoming,
            title: 'Get approved',
            detail: 'Once your admin approves you, your resident home opens here.',
            isLast: true,
          ),
        ],
      ),
    );
  }
}

class _PendingCard extends StatelessWidget {
  const _PendingCard({
    required this.pending,
    required this.checking,
    required this.onCheck,
    required this.onCancel,
  });

  final PendingJoin pending;
  final bool checking;
  final VoidCallback onCheck;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: checking ? null : onCheck,
          icon: checking
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                )
              : const Icon(Icons.verified_outlined),
          label: const Text('I\'ve been approved, check now'),
        ),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton(
          onPressed: onCancel,
          child: const Text('Withdraw request'),
        ),
      ],
    );
  }
}

class _ListingCard extends StatelessWidget {
  const _ListingCard({required this.listing, required this.onTap});

  final PgListing listing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final from = listing.startingRent;
    final full = listing.totalBeds > 0 && listing.vacantBeds == 0;
    return GlassCard(
      onTap: onTap,
      semanticLabel: listing.name,
      child: Row(
        children: [
          const GlassIcon(icon: Icons.apartment_rounded, size: 52),
          const SizedBox(width: AppSpacing.md - 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(listing.name, style: theme.textTheme.titleMedium),
                if (listing.address.isNotEmpty)
                  Text(
                    listing.address,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: 4,
                  children: [
                    if (from != null)
                      CountPill(text: 'From ${rupees(from)}', color: scheme.primary),
                    CountPill(
                      text: full
                          ? 'Full right now'
                          : listing.totalBeds == 0
                              ? 'Setting up'
                              : '${listing.vacantBeds} bed${listing.vacantBeds == 1 ? '' : 's'} free',
                      color: full ? scheme.onSurfaceVariant : scheme.tertiary,
                    ),
                  ],
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
        ],
      ),
    );
  }
}

class _JoinForm extends ConsumerStatefulWidget {
  const _JoinForm({required this.listing, required this.profile});

  final PgListing listing;
  final UserProfile? profile;

  @override
  ConsumerState<_JoinForm> createState() => _JoinFormState();
}

class _JoinFormState extends ConsumerState<_JoinForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.profile?.name);
  final _note = TextEditingController();
  late String? _sharing = _offered.isEmpty ? null : _offered.first;
  bool _saving = false;

  List<String> get _offered => sharingTypes
      .where((s) => (widget.listing.rentBySharing[s] ?? 0) > 0)
      .toList();

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_form.currentState!.validate()) return;
    final session = ref.read(sessionProvider);
    final uid = session.uid;
    if (uid == null) return;
    setState(() => _saving = true);
    final ok = await runAction(
      context,
      () => ref.read(peopleRepositoryProvider).requestToJoin(
            pgId: widget.listing.pgId,
            pgName: widget.listing.name,
            uid: uid,
            name: _name.text,
            phone: session.phoneNumber ?? '',
            sharingType: _sharing ?? 'double',
            note: _note.text,
          ),
      success: 'Request sent to ${widget.listing.name}',
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = widget.listing;
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_offered.isNotEmpty) ...[
            Text('Rent per month', style: theme.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.sm),
            RadioGroup<String>(
              groupValue: _sharing,
              onChanged: (v) => setState(() => _sharing = v),
              child: Column(
                children: [
                  for (final s in _offered)
                    RadioListTile<String>(
                      contentPadding: EdgeInsets.zero,
                      value: s,
                      title: Text(sharingLabel(s)),
                      secondary: Text(
                        rupees(l.rentBySharing[s]!),
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (l.addonNames.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Add-ons available: ${l.addonNames.join(', ')}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          TextFormField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Your full name'),
            validator: (v) => (v ?? '').trim().isEmpty ? 'Enter your name' : null,
          ),
          const SizedBox(height: AppSpacing.md),
          TextFormField(
            controller: _note,
            textCapitalization: TextCapitalization.sentences,
            maxLines: 2,
            minLines: 1,
            decoration: const InputDecoration(
              labelText: 'Message to the admin (optional)',
              hintText: 'Moving in on the 1st, working nearby',
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          FilledButton(
            onPressed: _saving ? null : _send,
            child: _saving
                ? const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : const Text('Ask for a bed'),
          ),
        ],
      ),
    );
  }
}

enum _StepState { done, current, upcoming }

class _Step extends StatelessWidget {
  const _Step({
    required this.state,
    required this.title,
    required this.detail,
    this.isLast = false,
  });

  final _StepState state;
  final String title;
  final String detail;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final Widget marker = switch (state) {
      _StepState.done => CircleAvatar(
          radius: 13,
          backgroundColor: scheme.primary,
          child: Icon(Icons.check_rounded, size: 16, color: scheme.onPrimary),
        ),
      _StepState.current => Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: scheme.tertiary, width: 2.5),
            boxShadow: [
              BoxShadow(
                color: scheme.tertiary.withValues(alpha: 0.4),
                blurRadius: 10,
              ),
            ],
          ),
          child: Center(
            child: Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: scheme.tertiary,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      _StepState.upcoming => Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: scheme.outlineVariant, width: 2),
          ),
        ),
    };

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              marker,
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    color: state == _StepState.done
                        ? scheme.primary.withValues(alpha: 0.4)
                        : scheme.outlineVariant,
                  ),
                ),
            ],
          ),
          const SizedBox(width: AppSpacing.md - 2),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 2, bottom: AppSpacing.md + 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: state == _StepState.upcoming
                          ? scheme.onSurfaceVariant
                          : scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    detail,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
