import '../../../core/utils/format.dart';

/// Meal plans lock at 8 PM: that's when the kitchen's headcount for the
/// next day is compiled (compileMealCounts in functions/src/index.ts).
const mealCutoffHour = 20;

/// The first day a resident can still change, and whether that's tomorrow.
({DateTime day, bool isTomorrow}) editableMealDay([DateTime? now]) {
  final t = now ?? DateTime.now();
  final today = dateOnly(t);
  final passedCutoff = t.hour >= mealCutoffHour;
  return (
    day: today.add(Duration(days: passedCutoff ? 2 : 1)),
    isTomorrow: !passedCutoff,
  );
}

String mealDayName(DateTime day) {
  final today = dateOnly(DateTime.now());
  final diff = dateOnly(day).difference(today).inDays;
  return switch (diff) {
    0 => 'Today',
    1 => 'Tomorrow',
    _ => dayLabel(day),
  };
}
