import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/ledger_repository.dart';
import '../../../core/data/people_repository.dart';
import '../../../core/models/ledger_entry.dart';
import '../../../core/models/resident.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/feedback.dart';

/// Record rent received or an expense. Pass [resident] to open on a rent
/// payment for that person.
Future<void> showLedgerEntrySheet(
  BuildContext context, {
  required String pgId,
  required String adminUid,
  Resident? resident,
  LedgerEntryType initialType = LedgerEntryType.rent,
}) {
  return showGlassSheet<void>(
    context,
    title: 'New ledger entry',
    subtitle: 'Everything here feeds the monthly profit.',
    builder: (context) => _EntryForm(
      pgId: pgId,
      adminUid: adminUid,
      resident: resident,
      initialType: resident != null ? LedgerEntryType.rent : initialType,
    ),
  );
}

class _EntryForm extends ConsumerStatefulWidget {
  const _EntryForm({
    required this.pgId,
    required this.adminUid,
    required this.resident,
    required this.initialType,
  });

  final String pgId;
  final String adminUid;
  final Resident? resident;
  final LedgerEntryType initialType;

  @override
  ConsumerState<_EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends ConsumerState<_EntryForm> {
  final _form = GlobalKey<FormState>();
  late LedgerEntryType _type = widget.initialType;
  late Resident? _resident = widget.resident;
  String _category = 'groceries';
  late DateTime _forMonth = monthStart(DateTime.now());
  DateTime _date = DateTime.now();
  late final _amount = TextEditingController(
    text: widget.resident == null || widget.resident!.totalRent == 0
        ? ''
        : widget.resident!.totalRent.round().toString(),
  );
  final _note = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final isRent = _type == LedgerEntryType.rent;
    final who = _resident;
    if (isRent && who == null) {
      showToast(context, 'Choose who paid.', error: true);
      return;
    }
    setState(() => _saving = true);
    final entry = LedgerEntry(
      id: '',
      type: _type,
      amount: double.parse(_amount.text),
      category: isRent ? 'monthly_rent' : _category,
      residentUid: isRent ? who!.uid : null,
      residentName: isRent ? who!.name : null,
      forMonth: isRent ? monthKey(_forMonth) : null,
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      date: _date,
      createdBy: widget.adminUid,
    );
    final ok = await runAction(
      context,
      () => ref.read(ledgerRepositoryProvider).add(widget.pgId, entry),
      success: isRent
          ? '${rupees(entry.amount)} from ${who!.name} recorded'
          : '${rupees(entry.amount)} expense recorded',
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isRent = _type == LedgerEntryType.rent;
    final residents = ref.watch(residentsProvider(widget.pgId));
    final active = residents.value
            ?.where((r) => r.status == ResidentStatus.active)
            .toList() ??
        const <Resident>[];

    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<LedgerEntryType>(
            segments: const [
              ButtonSegment(
                value: LedgerEntryType.rent,
                icon: Icon(Icons.south_west_rounded),
                label: Text('Rent received'),
              ),
              ButtonSegment(
                value: LedgerEntryType.expense,
                icon: Icon(Icons.north_east_rounded),
                label: Text('Expense'),
              ),
            ],
            selected: {_type},
            onSelectionChanged: (s) => setState(() => _type = s.first),
          ),
          const SizedBox(height: AppSpacing.lg - 4),
          AnimatedSize(
            duration: AppMotion.medium,
            curve: AppMotion.enter,
            alignment: Alignment.topCenter,
            child: isRent
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DropdownButtonFormField<String>(
                        initialValue: _resident?.uid,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Paid by'),
                        hint: Text(
                          residents.isLoading
                              ? 'Loading residents…'
                              : active.isEmpty
                                  ? 'No residents yet'
                                  : 'Choose a resident',
                        ),
                        items: [
                          for (final r in active)
                            DropdownMenuItem(
                              value: r.uid,
                              child: Text(
                                r.placeLabel == null
                                    ? r.name
                                    : '${r.name}, ${r.placeLabel}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (uid) => setState(() {
                          _resident = active.firstWhere((r) => r.uid == uid);
                          if (_resident!.totalRent > 0) {
                            _amount.text =
                                _resident!.totalRent.round().toString();
                          }
                        }),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text('For the month of', style: theme.textTheme.titleSmall),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.sm,
                        children: [
                          for (var i = -1; i <= 1; i++)
                            Builder(builder: (context) {
                              final now = monthStart(DateTime.now());
                              final m = DateTime(now.year, now.month + i);
                              return ChoiceChip(
                                label: Text(monthLabel(m)),
                                selected: _forMonth == m,
                                onSelected: (_) => setState(() => _forMonth = m),
                              );
                            }),
                        ],
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Category', style: theme.textTheme.titleSmall),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: [
                          for (final c in expenseCategories.entries)
                            ChoiceChip(
                              label: Text(c.value),
                              selected: _category == c.key,
                              onSelected: (_) =>
                                  setState(() => _category = c.key),
                            ),
                        ],
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextFormField(
            controller: _amount,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: theme.textTheme.titleLarge,
            decoration: const InputDecoration(
              labelText: 'Amount',
              prefixText: '₹ ',
            ),
            validator: (v) =>
                (double.tryParse(v ?? '') ?? 0) <= 0 ? 'Enter an amount' : null,
          ),
          const SizedBox(height: AppSpacing.md),
          TextFormField(
            controller: _note,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: isRent ? 'Note (optional)' : 'What was it for? (optional)',
              hintText: isRent ? 'Paid by UPI' : '20 kg rice, vegetables',
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event_outlined),
            title: const Text('Date'),
            subtitle: Text(dateLabel(_date)),
            trailing: TextButton(
              onPressed: _pickDate,
              child: const Text('Change'),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : Text(isRent ? 'Record payment' : 'Record expense'),
          ),
        ],
      ),
    );
  }
}
