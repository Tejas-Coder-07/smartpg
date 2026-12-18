import 'package:intl/intl.dart';

/// Rupees the Indian way: ₹1,25,000 — lakh grouping, no paise.
final _rupees = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 0,
);

String rupees(num amount) => _rupees.format(amount);

/// "Oct 2026"
String monthLabel(DateTime month) => DateFormat.yMMM().format(month);

/// "Tue, 27 Oct"
String dayLabel(DateTime day) => DateFormat('EEE, d MMM').format(day);

/// "27 Oct 2026"
String dateLabel(DateTime day) => DateFormat('d MMM yyyy').format(day);

/// "9:05 PM"
String timeLabel(DateTime time) => DateFormat.jm().format(time);

/// "Today, 9:05 PM", "Yesterday, 8:10 AM", or "Tue, 27 Oct, 9:05 PM".
String whenLabel(DateTime time, {DateTime? now}) {
  final today = dateOnly(now ?? DateTime.now());
  final day = dateOnly(time);
  final diff = today.difference(day).inDays;
  final prefix = switch (diff) {
    0 => 'Today',
    1 => 'Yesterday',
    _ => dayLabel(time),
  };
  return '$prefix, ${timeLabel(time)}';
}

DateTime dateOnly(DateTime t) => DateTime(t.year, t.month, t.day);

DateTime monthStart(DateTime t) => DateTime(t.year, t.month);

/// yyyy-MM-dd, the document id used for a day's meal attendance.
String dayKey(DateTime day) => DateFormat('yyyy-MM-dd').format(day);

/// yyyy-MM, used to tag which month a rent payment covers.
String monthKey(DateTime month) => DateFormat('yyyy-MM').format(month);

/// "single" → "Single sharing"
String sharingLabel(String sharingType) => switch (sharingType) {
      'single' => 'Single sharing',
      'double' => 'Double sharing',
      'triple' => 'Triple sharing',
      'quad' => 'Four sharing',
      _ => sharingType,
    };

/// Bed count for each sharing type.
int bedsFor(String sharingType) => switch (sharingType) {
      'single' => 1,
      'double' => 2,
      'triple' => 3,
      'quad' => 4,
      _ => 1,
    };

const sharingTypes = ['single', 'double', 'triple', 'quad'];

/// First letter of each of the first two words, for avatars.
String initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  if (parts.isEmpty) return '?';
  return parts.take(2).map((p) => p.characters.first.toUpperCase()).join();
}

extension on String {
  Iterable<String> get characters => runes.map(String.fromCharCode);
}
