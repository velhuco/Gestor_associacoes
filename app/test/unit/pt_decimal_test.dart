import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_atletas/util/pt_format.dart';

void main() {
  test('comma decimal, fixed digits', () {
    expect(ptDecimal(42.5), '42,5');
    expect(ptDecimal(152), '152,0');
    expect(ptDecimal(0.476, 2), '0,48');
  });
  test('negative uses the minus sign; a value that rounds to zero has none', () {
    expect(ptDecimal(-1.23), '−1,2');
    expect(ptDecimal(-0.04), '0,0');
  });
}
