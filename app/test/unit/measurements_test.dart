import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_atletas/data/measurements_repository.dart';

Map<String, dynamic> row(String id, String date, {num? w, num? h, num? s, num? leg, num? imc, String? cat, num? offset}) => {
      'id': id, 'athlete_id': 'a1', 'date': date, 'weight_kg': w, 'height_cm': h, 'sitting_height_cm': s,
      'leg_length_cm': leg, 'leg_length_effective': (h != null && s != null) ? h - s : leg, 'imc': imc, 'imc_z': 0.1,
      'imc_categoria': cat, 'indice_cormico': 52.0, 'indice_esquelico': 92.3, 'perna_altura': 0.48, 'alavanca': 92.3,
      'alavanca_manual': null, 'maturity_offset': offset, 'age_at_phv': 13.1, 'notes': null,
    };

class FakeSource implements MeasurementsSource {
  FakeSource(this.rows);
  final List<Map<String, dynamic>> rows;
  final inserted = <Map<String, dynamic>>[];
  String? askedFor;
  @override
  Future<List<Map<String, dynamic>>> history(String athleteId) async {
    askedFor = athleteId;
    return rows;
  }
  @override
  Future<void> insert(Map<String, dynamic> r) async => inserted.add(r);
  @override
  Future<bool> canEdit(String athleteId) async => true;
  @override
  Future<String?> alavancaFormula() async => 'esquelico';
}

void main() {
  final today = DateTime.utc(2026, 12, 11, 10);
  MeasurementsRepository repo(FakeSource src) => MeasurementsRepository(src, nowUtc: () => today);

  test('history() is oldest first and parses numbers (int or double) and the WHO category', () async {
    final src = FakeSource([
      row('b', '2026-12-01', w: 42.5, h: 152, s: 78.5, imc: 18.4, cat: 'Normal', offset: -1.23),
      row('a', '2026-09-01', w: 40, h: 150, s: 78, imc: 17.8, cat: 'Normal'),
    ]);
    final list = await repo(src).history('a1');
    expect(src.askedFor, 'a1');
    expect(list.map((m) => m.id), ['a', 'b']);
    expect(list.first.weightKg, 40.0);
    expect(list.last.date, DateTime(2026, 12, 1));
    expect(list.last.heightCm, 152.0);
    expect(list.last.maturityOffset, -1.23);
    expect(list.last.imcCategoria, 'Normal');
    expect(list.last.legLengthEffective, closeTo(73.5, 1e-9));
  });

  test('add() inserts body_measurements columns, only the values given', () async {
    final src = FakeSource([]);
    await repo(src).add('a1', date: DateTime(2026, 12, 10), weightKg: 42.5, heightCm: 152, sittingHeightCm: 78.5);
    expect(src.inserted.single, {
      'athlete_id': 'a1', 'date': '2026-12-10', 'weight_kg': 42.5, 'height_cm': 152.0, 'sitting_height_cm': 78.5,
    });
  });

  group('validation (same ranges as the database checks)', () {
    Map<String, String> v({double? w, double? h, double? s, double? leg, DateTime? date}) =>
        validateMeasurement(date: date ?? DateTime(2026, 12, 10), weightKg: w, heightCm: h, sittingHeightCm: s, legLengthCm: leg, today: DateTime(2026, 12, 11));

    test('height 0 or above 230 cm is refused', () {
      expect(v(h: 0)['height'], 'Altura fora do intervalo');
      expect(v(h: 230.1)['height'], 'Altura fora do intervalo');
      expect(v(h: 79.9)['height'], 'Altura fora do intervalo');
      expect(v(h: 80), isEmpty);
      expect(v(h: 230), isEmpty);
    });
    test('weight 10–200 kg, sitting 40–130 cm, leg 30–130 cm', () {
      expect(v(w: 9.9)['weight'], 'Peso fora do intervalo');
      expect(v(w: 200.5)['weight'], 'Peso fora do intervalo');
      expect(v(s: 39)['sitting'], 'Altura sentado fora do intervalo');
      expect(v(leg: 131)['leg'], 'Perna fora do intervalo');
      expect(v(w: 10, s: 40, leg: 130), isEmpty);
    });
    test('sitting height and leg must be below height', () {
      expect(v(h: 100, s: 100)['sitting'], 'Tem de ser menor que a altura');
      expect(v(h: 120, leg: 125)['leg'], 'Tem de ser menor que a altura');
    });
    test('at least one value, and no future date', () {
      expect(v()['form'], 'Indique pelo menos um valor');
      expect(v(w: 40, date: DateTime(2026, 12, 12))['date'], 'A data não pode ser futura');
      expect(v(w: 40, date: DateTime(2026, 12, 11)), isEmpty);
    });
    test('add() refuses invalid input without calling the server', () async {
      final src = FakeSource([]);
      await expectLater(
        repo(src).add('a1', date: DateTime(2026, 12, 10), heightCm: 0),
        throwsA(isA<MeasurementInvalid>().having((e) => e.errors['height'], 'height', 'Altura fora do intervalo')),
      );
      expect(src.inserted, isEmpty);
    });
    test('add() uses the Lisbon date for "today"', () async {
      // 23:30 UTC on 6 July is already 7 July in Lisbon.
      final src = FakeSource([]);
      final r = MeasurementsRepository(src, nowUtc: () => DateTime.utc(2027, 7, 6, 23, 30));
      await r.add('a1', date: DateTime(2027, 7, 7), weightKg: 40);
      expect(src.inserted, hasLength(1));
    });
  });

  test('parsePtNumber accepts comma or point, empty is null, junk is NaN', () {
    expect(parsePtNumber('42,5'), 42.5);
    expect(parsePtNumber(' 152.0 '), 152.0);
    expect(parsePtNumber(''), isNull);
    expect(parsePtNumber('abc')!.isNaN, isTrue);
  });
}
