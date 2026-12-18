import 'package:cloud_firestore/cloud_firestore.dart';

/// Lenient readers for Firestore fields: a missing or mistyped field
/// becomes a sensible default instead of a crash on the whole list.
DateTime? readTime(Object? value) => value is Timestamp ? value.toDate() : null;

double readDouble(Object? value, [double fallback = 0]) =>
    value is num ? value.toDouble() : fallback;

int readInt(Object? value, [int fallback = 0]) =>
    value is num ? value.toInt() : fallback;

String readString(Object? value, [String fallback = '']) =>
    value is String ? value : fallback;

String? readOptString(Object? value) =>
    value is String && value.isNotEmpty ? value : null;

bool readBool(Object? value, [bool fallback = false]) =>
    value is bool ? value : fallback;

List<String> readStrings(Object? value) =>
    value is List ? value.whereType<String>().toList() : const [];

Map<String, dynamic> readMap(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : const {};

T readEnum<T extends Enum>(List<T> values, Object? value, T fallback) {
  if (value is! String) return fallback;
  for (final v in values) {
    if (v.name == value) return v;
  }
  return fallback;
}
