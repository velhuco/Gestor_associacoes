import 'lisbon_time.dart';

String _pad2(int n) => n.toString().padLeft(2, '0');

/// dd/mm/aaaa from a date (its own fields; no timezone shift).
String ptDate(DateTime d) => '${_pad2(d.day)}/${_pad2(d.month)}/${d.year}';

/// HH:MM in Lisbon for an instant.
String ptTime(DateTime instant) {
  final l = toLisbon(instant);
  return '${_pad2(l.hour)}:${_pad2(l.minute)}';
}

/// Decimal number with a comma and [digits] fixed places ("42,5"); negatives use the minus sign "−".
String ptDecimal(num v, [int digits = 1]) {
  final s = v.abs().toStringAsFixed(digits).replaceAll('.', ',');
  final zero = !s.contains(RegExp('[1-9]'));
  return v < 0 && !zero ? '−$s' : s;
}

/// Portuguese ordinal for a place ("7.º").
String ptOrdinal(int n) => '$n.º';
