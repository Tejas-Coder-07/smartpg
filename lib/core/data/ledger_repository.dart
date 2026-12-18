import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants/firestore_paths.dart';
import '../models/ledger_entry.dart';
import 'pg_repository.dart';

/// Totals for one month of the ledger.
class MonthTotals {
  const MonthTotals({
    required this.month,
    required this.rent,
    required this.expenses,
    required this.byCategory,
  });

  final DateTime month;
  final double rent;
  final double expenses;
  final Map<String, double> byCategory;

  double get profit => rent - expenses;

  static MonthTotals of(DateTime month, Iterable<LedgerEntry> entries) {
    var rent = 0.0;
    var expenses = 0.0;
    final byCategory = <String, double>{};
    for (final e in entries) {
      if (e.isRent) {
        rent += e.amount;
      } else {
        expenses += e.amount;
        byCategory.update(e.category, (v) => v + e.amount,
            ifAbsent: () => e.amount);
      }
    }
    return MonthTotals(
      month: month,
      rent: rent,
      expenses: expenses,
      byCategory: byCategory,
    );
  }
}

class LedgerRepository {
  LedgerRepository(this._db);

  final FirebaseFirestore _db;

  /// Entries dated in [from, to), newest first. Range and order are on the
  /// same field, so no composite index is needed.
  Stream<List<LedgerEntry>> watchRange(String pgId, DateTime from, DateTime to) =>
      _db
          .collection(FirestorePaths.ledger(pgId))
          .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(from))
          .where('date', isLessThan: Timestamp.fromDate(to))
          .orderBy('date', descending: true)
          .snapshots()
          .map((snap) => snap.docs.map(LedgerEntry.fromDoc).toList());

  /// A resident's own rent payments. The `residentUid` filter is required:
  /// firestore.rules only lets a resident read rows where they're the payer.
  Stream<List<LedgerEntry>> watchForResident(String pgId, String uid) => _db
      .collection(FirestorePaths.ledger(pgId))
      .where('residentUid', isEqualTo: uid)
      .snapshots()
      .map((snap) => snap.docs.map(LedgerEntry.fromDoc).toList()
        ..sort((a, b) => b.date.compareTo(a.date)));

  Future<void> add(String pgId, LedgerEntry entry) =>
      _db.collection(FirestorePaths.ledger(pgId)).add(entry.toMap());

  Future<void> delete(String pgId, String entryId) =>
      _db.doc(FirestorePaths.ledgerEntry(pgId, entryId)).delete();
}

final ledgerRepositoryProvider =
    Provider((ref) => LedgerRepository(ref.watch(firestoreProvider)));

typedef LedgerRange = ({String pgId, DateTime from, DateTime to});

final ledgerRangeProvider =
    StreamProvider.autoDispose.family<List<LedgerEntry>, LedgerRange>(
  (ref, r) => ref.watch(ledgerRepositoryProvider).watchRange(r.pgId, r.from, r.to),
);

final residentLedgerProvider = StreamProvider.autoDispose
    .family<List<LedgerEntry>, ({String pgId, String uid})>(
  (ref, k) => ref.watch(ledgerRepositoryProvider).watchForResident(k.pgId, k.uid),
);
