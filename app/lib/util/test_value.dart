// Test values typed by coaches, parsed exactly like SQL public.parse_test_value
// (supabase/migrations/20261210000600_performance.sql), and formatted back for display.

/// The `test_unit` enum.
enum TestUnit {
  time('time'),
  distance('distance'),
  reps('reps'),
  points('points'),
  cm('cm'), // added by the club import (20261211000300)
  percent('percent');

  const TestUnit(this.db);
  final String db;

  static TestUnit fromDb(String v) => values.firstWhere((u) => u.db == v);
}

/// The `better_dir` enum: whether a lower or a higher value is the better result.
enum BetterDir {
  lower('lower'),
  higher('higher');

  const BetterDir(this.db);
  final String db;

  static BetterDir fromDb(String v) => values.firstWhere((b) => b.db == v);
}

final _number = RegExp(r'^-?\d+(\.\d+)?$');
final _time = RegExp(r'^\d+(:\d{1,2}){0,2}(\.\d+)?$');
final _edgeSpaces = RegExp(r'^ +| +$'); // SQL trim() removes spaces only

/// Seconds for [TestUnit.time] ("1:05.3", "1:05,3", "65.3", "1:02:03"; seconds or minutes ≥ 60 rejected),
/// otherwise a plain number with either decimal separator. Null for anything SQL would reject.
double? parseTestValue(String input, TestUnit unit) {
  final s = input.replaceAll(',', '.').replaceAll(_edgeSpaces, '');
  if (unit != TestUnit.time) return _number.hasMatch(s) ? double.parse(s) : null;
  if (!_time.hasMatch(s)) return null;
  final dot = s.indexOf('.');
  final whole = dot < 0 ? s : s.substring(0, dot);
  final fraction = dot < 0 ? '' : s.substring(dot); // ".3"
  final parts = [for (final p in whole.split(':')) int.tryParse(p)];
  if (parts.contains(null)) return null;
  final n = parts.length;
  if (n >= 2 && parts[n - 1]! >= 60) return null;
  if (n == 3 && parts[1]! >= 60) return null;
  final seconds = switch (n) {
    1 => parts[0]!,
    2 => parts[0]! * 60 + parts[1]!,
    _ => parts[0]! * 3600 + parts[1]! * 60 + parts[2]!,
  };
  // Built from the decimal text so 1:05,3 is exactly the double 65.3.
  return double.parse('$seconds$fraction');
}

String _pad2(int n) => n.toString().padLeft(2, '0');

/// [TestUnit.time]: "m:ss,d" ("h:mm:ss,d" from one hour; ",d" left out for whole seconds).
/// Other units: a pt decimal with up to two places ("12,5", "25").
String formatTestValue(num value, TestUnit unit) {
  if (unit != TestUnit.time) {
    var t = value.toDouble().toStringAsFixed(2);
    t = t.replaceFirst(RegExp(r'\.?0+$'), '');
    if (t == '-0') t = '0';
    return t.replaceAll('.', ',');
  }
  final negative = value < 0;
  final tenths = (value.abs() * 10).round();
  final h = tenths ~/ 36000, m = (tenths ~/ 600) % 60, s = (tenths ~/ 10) % 60, d = tenths % 10;
  final clock = h > 0 ? '$h:${_pad2(m)}:${_pad2(s)}' : '$m:${_pad2(s)}';
  return '${negative ? '-' : ''}$clock${d == 0 ? '' : ',$d'}';
}

/// Short unit label shown next to a value ("" for time, whose format already says it).
String unitSuffix(TestUnit unit) => switch (unit) {
      TestUnit.time => '',
      TestUnit.distance => ' m',
      TestUnit.reps => ' rep.',
      TestUnit.points => ' pts',
      TestUnit.cm => ' cm',
      TestUnit.percent => ' %',
    };

/// The hint shown when a value does not parse.
String formatHint(TestUnit unit) => unit == TestUnit.time ? 'Formato: m:ss,d' : 'Formato: número (ex.: 12,5)';
