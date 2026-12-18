import '../../../core/models/ledger_entry.dart';
import '../../../core/models/resident.dart';
import '../../../core/utils/format.dart';

/// How this month's rent stands for one resident, from their ledger rows.
class RentStatus {
  const RentStatus({required this.due, required this.paid, required this.month});

  final double due;
  final double paid;
  final DateTime month;

  double get remaining => (due - paid).clamp(0, double.infinity);
  bool get isPaid => due > 0 && paid >= due;
  bool get isPartial => paid > 0 && paid < due;

  /// Rent is due by the 5th; after that an unpaid month is late.
  bool isLate(DateTime now) => !isPaid && now.day > 5;

  static RentStatus of(Resident resident, List<LedgerEntry> entries, DateTime now) {
    final month = monthStart(now);
    final key = monthKey(month);
    final paid = entries
        .where((e) =>
            e.isRent &&
            (e.forMonth == key ||
                (e.forMonth == null &&
                    e.date.year == month.year &&
                    e.date.month == month.month)))
        .fold<double>(0, (s, e) => s + e.amount);
    return RentStatus(due: resident.totalRent, paid: paid, month: month);
  }
}
