import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_atletas/util/lisbon_time.dart';
import 'package:gestor_atletas/util/pt_format.dart';

void main() {
  group('lisbonToday', () {
    test('summer: 23:30 UTC is already the next day in Lisbon', () {
      expect(lisbonToday(DateTime.utc(2027, 7, 6, 23, 30)), DateTime(2027, 7, 7));
    });
    test('winter: 23:30 UTC is the same day in Lisbon', () {
      expect(lisbonToday(DateTime.utc(2027, 1, 5, 23, 30)), DateTime(2027, 1, 5));
    });
    test('summer time starts at 01:00 UTC on the last Sunday of March', () {
      expect(lisbonOffset(DateTime.utc(2027, 3, 28, 0, 59)), Duration.zero);
      expect(lisbonOffset(DateTime.utc(2027, 3, 28, 1, 0)), const Duration(hours: 1));
    });
    test('summer time ends at 01:00 UTC on the last Sunday of October', () {
      expect(lisbonOffset(DateTime.utc(2027, 10, 31, 0, 59)), const Duration(hours: 1));
      expect(lisbonOffset(DateTime.utc(2027, 10, 31, 1, 0)), Duration.zero);
    });
  });
  group('pt format', () {
    test('ptDate', () => expect(ptDate(DateTime(2026, 12, 11)), '11/12/2026'));
    test('ptTime in Lisbon from UTC', () => expect(ptTime(DateTime.utc(2027, 7, 6, 18, 20)), '19:20'));
    test('ptTime pads', () => expect(ptTime(DateTime.utc(2027, 1, 5, 8, 5)), '08:05'));
  });
}
