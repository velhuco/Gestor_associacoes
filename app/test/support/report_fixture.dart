import 'package:gestor_atletas/data/measurements_repository.dart';
import 'package:gestor_atletas/report/report_loader.dart';

import '../fakes/fake_tests_source.dart';
import 'fake_athletes_source.dart';

/// Private values the report must never carry; each is searched for in the generated PDF.
const secretNif = '245678901';
const secretAddress = 'Rua dos Segredos 77';
const secretPostal = '3500-999';
const secretLocality = 'Lugarejo Escondido';
const secretEmail = 'joao.privado@example.pt';
const secretGuardianEmail = 'mae.privada@example.pt';
const secretMedical = 'Asma induzida pelo esforço, inalador';
const secretNotes = 'Nota interna do treinador';
const secretMeasurementNote = 'Medido com febre';
const secretResultNote = 'Fez falsa partida';
const secretPhone = '912000333';
const secrets = [
  secretNif, secretAddress, secretPostal, secretLocality, secretEmail, secretGuardianEmail, secretMedical,
  secretNotes, secretMeasurementNote, secretResultNote, secretPhone,
];

/// [FakeAthletesSource] that counts every read of private data.
class SpyAthletesSource extends FakeAthletesSource {
  SpyAthletesSource({super.rows, super.private, super.medical, super.attendanceRows});
  int privateReads = 0;

  @override
  Future<Map<String, dynamic>?> privateRow(String id) {
    privateReads++;
    return super.privateRow(id);
  }
}

class FakeMeasurementsSource implements MeasurementsSource {
  FakeMeasurementsSource(this.rows);
  final List<Map<String, dynamic>> rows;
  @override
  Future<List<Map<String, dynamic>>> history(String athleteId) async => rows;
  @override
  Future<void> insert(Map<String, dynamic> row) async => throw UnimplementedError();
  @override
  Future<bool> canEdit(String athleteId) async => true;
  @override
  Future<String?> alavancaFormula() async => null;
}

/// A [ReportSource] that, like a careless backend, hands back far more than the report asked for.
class LeakyReportSource implements ReportSource {
  LeakyReportSource(this.row, {this.escalaoName = 'Iniciados'});
  final Map<String, dynamic> row;
  final String? escalaoName;
  final escalaoAsked = <(DateTime, int)>[];

  @override
  Future<Map<String, dynamic>?> athlete(String id) async => row;

  @override
  Future<String?> escalao(DateTime dob, int refYear) async {
    escalaoAsked.add((dob, refYear));
    return escalaoName;
  }
}

Map<String, dynamic> _att(String day, String status, {bool cancelled = false}) => {
      'athlete_id': 'a1',
      'status': status,
      'sessions': {'starts_at': '${day}T17:00:00Z', 'slot_date': day, 'segment': 'natacao', 'cancelled': cancelled, 'groups': {'name': 'Formação Avançada'}},
    };

Map<String, dynamic> _m(String date, {num? w, num? h, num? imc, String? cat, num? cor, num? esq, num? alav, num? phv, num? offset}) => {
      'id': 'm$date', 'date': date, 'weight_kg': w, 'height_cm': h, 'imc': imc, 'imc_categoria': cat, 'indice_cormico': cor,
      'indice_esquelico': esq, 'alavanca': alav, 'age_at_phv': phv, 'maturity_offset': offset, 'notes': secretMeasurementNote,
    };

/// João Conceição (2012, Formação Avançada) with private data, medical notes, measurements, tests and attendance,
/// today being 11/12/2026 in Lisbon.
class ReportFixture {
  ReportFixture() {
    final row = {
      ...athleteRow('a1', 'João', 'Conceição', group: 'g2', dob: '2012-03-04', phone: secretPhone, guardianPhone: secretPhone),
      'notes': secretNotes,
      // Columns a private table would hold; a source must not return them, and if it does they must go nowhere.
      'nif': secretNif, 'address': secretAddress, 'email': secretEmail,
    };
    athletes = SpyAthletesSource(
      rows: [row],
      private: {
        'a1': {'nif': secretNif, 'address': secretAddress, 'postal_code': secretPostal, 'locality': secretLocality, 'email': secretEmail, 'guardian_email': secretGuardianEmail},
      },
      medical: {'a1': secretMedical},
      attendanceRows: [
        // Época 2026: 6 marks, 4 present + 1 race → 83%
        _att('2026-12-01', 'present'), _att('2026-11-20', 'present'), _att('2026-10-02', 'race'),
        _att('2026-06-02', 'present'), _att('2026-03-15', 'absent'), _att('2026-01-10', 'present'),
        _att('2026-11-25', 'absent', cancelled: true), // cancelled session: left out
        // Only in the last 12 months: 2 absences → 5 of 8 = 63%
        _att('2025-12-20', 'absent'), _att('2025-12-15', 'excused'),
        // Outside both periods
        _att('2025-06-01', 'present'),
      ],
    );
    report = LeakyReportSource({
      ...row,
      'groups': {'name': 'Formação Avançada'},
      'guardian_email': secretGuardianEmail, 'medical_notes': secretMedical,
    });
    measurements = FakeMeasurementsSource([
      _m('2026-06-01', w: 40.0, h: 150.0, imc: 17.8, cat: 'Normal', cor: 51.0, esq: 96.1, alav: 92.0, phv: 14.0, offset: -0.4),
      _m('2026-12-01', w: 42.5, h: 152.0, imc: 18.4, cat: 'Normal', cor: 51.6, esq: 93.6, alav: 93.6, phv: 14.1, offset: -1.2),
    ]);
    final swim = testRow('t-swim', '50 m livres', unit: 'time', better: 'lower');
    final run = testRow('t-run', '1000 m', segment: 'corrida', unit: 'time', better: 'lower');
    final jump = testRow('t-jump', 'Salto horizontal', segment: 'outro', unit: 'distance', better: 'higher');
    tests = FakeTestsSource()
      ..results = [
        {...result('t-swim', '2026-11-02', 40.8, swim), 'notes': secretResultNote},
        result('t-swim', '2026-05-02', 41.9, swim),
        result('t-swim', '2025-12-20', 39.5, swim), // best of the last 12 months, before the season
        result('t-run', '2026-10-10', 242.0, run),
        result('t-jump', '2025-03-01', 1.8, jump), // outside both periods
      ]
      ..bests = [
        best('a1', 't-swim', 40.8, 39.5, latestDate: '2026-11-02', bestDate: '2025-12-20'),
        best('a1', 't-run', 242.0, 242.0, latestDate: '2026-10-10', bestDate: '2026-10-10'),
        best('a1', 't-jump', 1.8, 1.8, latestDate: '2025-03-01', bestDate: '2025-03-01'),
      ];
  }

  late final SpyAthletesSource athletes;
  late final LeakyReportSource report;
  late final FakeMeasurementsSource measurements;
  late final FakeTestsSource tests;

  /// 11/12/2026 09:00 in Lisbon.
  static DateTime now() => DateTime.utc(2026, 12, 11, 9);

  ReportLoader loader() =>
      ReportLoader(report: report, athletes: athletes, measurements: measurements, tests: tests, nowUtc: now);
}
