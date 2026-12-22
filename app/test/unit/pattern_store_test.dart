import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_atletas/auth/pattern_store.dart';

void main() {
  test('the hash depends on the dots, their order and the salt', () {
    final salt = List.filled(16, 7);
    final h = patternHash([0, 1, 2, 5, 8], salt, iterations: 50);
    expect(h, hasLength(32));
    expect(patternHash([0, 1, 2, 5, 8], salt, iterations: 50), h);
    expect(patternHash([8, 5, 2, 1, 0], salt, iterations: 50), isNot(h));
    expect(patternHash([0, 1, 2, 5, 8], List.filled(16, 8), iterations: 50), isNot(h));
  });

  test('a line over a dot not yet joined adds it, as on Android', () {
    expect(dotBetween(0, 2), 1); // top row
    expect(dotBetween(0, 6), 3); // left column
    expect(dotBetween(0, 8), 4); // diagonal
    expect(dotBetween(2, 6), 4);
    expect(dotBetween(0, 1), isNull); // neighbours
    expect(dotBetween(0, 5), isNull); // knight's move: no dot in between
  });
}
