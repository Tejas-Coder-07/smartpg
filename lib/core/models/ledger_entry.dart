import 'package:cloud_firestore/cloud_firestore.dart';

import 'read_helpers.dart';

enum LedgerEntryType { rent, expense }

/// Expense categories from PRD Section 5, with display names.
const expenseCategories = {
  'groceries': 'Groceries',
  'cleaning': 'Cleaning',
  'utilities': 'Utilities',
  'maintenance': 'Maintenance',
  'salaries': 'Salaries',
  'worker_advance': 'Worker advance',
  'other': 'Other',
};

String categoryLabel(String category) => switch (category) {
      'monthly_rent' => 'Rent',
      'addon' => 'Add-ons',
      _ => expenseCategories[category] ?? category,
    };

/// Lives at /pgs/{pgId}/ledger/{entryId}. Every rent collection and every
/// expense the Admin logs is one row here — this collection alone is what
/// the profit screen and `monthlyProfitCalc` (functions/src/index.ts) sum
/// to produce the EOM (Rent + Add-ons) − Expenses figure (PRD Section 5).
/// Residents can read entries where they're the payer; only a PG Admin (or
/// a Cloud Function acting with admin privileges) ever writes here.
class LedgerEntry {
  const LedgerEntry({
    required this.id,
    required this.type,
    required this.amount,
    required this.category,
    this.residentUid,
    this.residentName,
    this.forMonth,
    this.note,
    required this.date,
    required this.createdBy,
  });

  final String id;
  final LedgerEntryType type;
  final double amount;
  // For rent: "monthly_rent". For expenses: a key of [expenseCategories].
  final String category;
  final String? residentUid; // set when type == rent
  final String? residentName;

  /// yyyy-MM — which month a rent payment covers.
  final String? forMonth;
  final String? note;
  final DateTime date;
  final String createdBy; // uid of the admin who logged it

  bool get isRent => type == LedgerEntryType.rent;

  factory LedgerEntry.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const {};
    return LedgerEntry(
      id: doc.id,
      type: readEnum(LedgerEntryType.values, data['type'], LedgerEntryType.expense),
      amount: readDouble(data['amount']),
      category: readString(data['category'], 'other'),
      residentUid: readOptString(data['residentUid']),
      residentName: readOptString(data['residentName']),
      forMonth: readOptString(data['forMonth']),
      note: readOptString(data['note']),
      date: readTime(data['date']) ?? DateTime.now(),
      createdBy: readString(data['createdBy']),
    );
  }

  Map<String, dynamic> toMap() => {
        'type': type.name,
        'amount': amount,
        'category': category,
        'residentUid': residentUid,
        'residentName': residentName,
        'forMonth': forMonth,
        'note': note,
        'date': Timestamp.fromDate(date),
        'createdBy': createdBy,
        'createdAt': FieldValue.serverTimestamp(),
      };
}
