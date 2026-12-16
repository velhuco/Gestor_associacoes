import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_atletas/util/test_value.dart';

void main() {
  group('parseTestValue: the forms SQL parse_test_value accepts', () {
    test('plan Task 6 Step 1 cases', () {
      expect(parseTestValue('1:05,3', TestUnit.time), 65.3);
      expect(parseTestValue('1:02:03', TestUnit.time), 3723);
      expect(parseTestValue('1:75', TestUnit.time), isNull);
      expect(parseTestValue('1.05.3', TestUnit.time), isNull);
      expect(parseTestValue('12,5', TestUnit.distance), 12.5);
    });

    test('time: m:ss.d, m:ss,d, seconds only, h:mm:ss', () {
      expect(parseTestValue('1:05.3', TestUnit.time), 65.3);
      expect(parseTestValue('65.3', TestUnit.time), 65.3);
      expect(parseTestValue('65,3', TestUnit.time), 65.3);
      expect(parseTestValue('0:40,8', TestUnit.time), 40.8);
      expect(parseTestValue('32:10', TestUnit.time), 1930);
      expect(parseTestValue('1:5', TestUnit.time), 65); // one-digit seconds, as in SQL \d{1,2}
      expect(parseTestValue('1:02:03,5', TestUnit.time), 3723.5);
      expect(parseTestValue('  1:05,3 ', TestUnit.time), 65.3); // surrounding spaces trimmed
    });

    test('time: rejected forms', () {
      for (final bad in ['', ' ', 'abc', '1:60', '1:59:60', '1:60:00', '1:2:3:4', '1:005', ':05', '1:', '-5', '1:05.3.1', '1,05,3', '0:4.', '.5', '1 05']) {
        expect(parseTestValue(bad, TestUnit.time), isNull, reason: '"$bad"');
      }
      expect(parseTestValue('1:59,9', TestUnit.time), 119.9); // 59.9 is still below 60
    });

    test('other units: plain numbers with either decimal separator, sign allowed', () {
      expect(parseTestValue('12.5', TestUnit.distance), 12.5);
      expect(parseTestValue('25', TestUnit.reps), 25);
      expect(parseTestValue('-3,25', TestUnit.points), -3.25);
      for (final bad in ['', '1:05', '1.2.3', '12,', ',5', 'x', '+3', '1 000']) {
        expect(parseTestValue(bad, TestUnit.distance), isNull, reason: '"$bad"');
      }
    });
  });

  group('formatTestValue', () {
    test('time as m:ss,d; whole seconds without the decimal; hours when needed', () {
      expect(formatTestValue(65.3, TestUnit.time), '1:05,3');
      expect(formatTestValue(40.8, TestUnit.time), '0:40,8');
      expect(formatTestValue(1930, TestUnit.time), '32:10');
      expect(formatTestValue(3723, TestUnit.time), '1:02:03');
      expect(formatTestValue(3723.5, TestUnit.time), '1:02:03,5');
      expect(formatTestValue(59.96, TestUnit.time), '1:00'); // rounds to tenths, carrying over
    });

    test('other units as pt decimals', () {
      expect(formatTestValue(12.5, TestUnit.distance), '12,5');
      expect(formatTestValue(25, TestUnit.reps), '25');
      expect(formatTestValue(3.25, TestUnit.points), '3,25');
      expect(formatTestValue(-1.5, TestUnit.points), '-1,5');
    });

    test('round trip: formatting then parsing gives the value back', () {
      for (final v in [0.0, 8.4, 40.8, 65.3, 119.9, 1930.0, 3599.9, 3723.5]) {
        expect(parseTestValue(formatTestValue(v, TestUnit.time), TestUnit.time), v);
      }
    });
  });

  test('TestUnit and BetterDir map to the database enums', () {
    expect(TestUnit.fromDb('distance'), TestUnit.distance);
    expect(TestUnit.time.db, 'time');
    expect(BetterDir.fromDb('higher'), BetterDir.higher);
  });

  test('the import units cm and percent are read, parsed as numbers and labelled', () {
    expect(TestUnit.fromDb('cm'), TestUnit.cm);
    expect(TestUnit.fromDb('percent'), TestUnit.percent);
    expect(parseTestValue('32,5', TestUnit.cm), 32.5);
    expect(parseTestValue('1:05', TestUnit.percent), isNull);
    expect('${formatTestValue(32.5, TestUnit.cm)}${unitSuffix(TestUnit.cm)}', '32,5 cm');
    expect('${formatTestValue(18, TestUnit.percent)}${unitSuffix(TestUnit.percent)}', '18 %');
  });
}
