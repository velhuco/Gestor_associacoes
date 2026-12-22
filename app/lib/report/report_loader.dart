import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/athletes_repository.dart';
import '../data/attendance_repository.dart';
import '../data/measurements_repository.dart';
import '../data/tests_repository.dart';
import '../util/lisbon_time.dart';
import '../util/pt_format.dart';
import '../util/test_value.dart';
import 'athlete_report.dart';

enum ReportPeriod {
  season('Época'),
  last12Months('Últimos 12 meses');

  const ReportPeriod(this.label);
  final String label;
}

/// The athlete's public row and the FTP escalão. Never `athlete_private`, never `get_medical_notes`.
abstract class ReportSource {
  /// `first_name, last_name, date_of_birth, groups(name)` of the athlete; null when not found.
  Future<Map<String, dynamic>?> athlete(String id);

  /// `escalao_for(dob, ref_year)`.
  Future<String?> escalao(DateTime dob, int refYear);
}

class SupabaseReportSource implements ReportSource {
  SupabaseReportSource(this._sb);
  final SupabaseClient _sb;

  @override
  Future<Map<String, dynamic>?> athlete(String id) =>
      _sb.from('athletes').select('first_name, last_name, date_of_birth, groups(name)').eq('id', id).maybeSingle();

  @override
  Future<String?> escalao(DateTime dob, int refYear) async =>
      await _sb.rpc('escalao_for', params: {'dob': dbDate(dob), 'ref_year': refYear}) as String?;
}

/// What the report is made from, fetched once; the period and "Só biometria" are applied by [composeReport].
/// Holds only what the report may show: the athlete's private columns are dropped as soon as they arrive.
class ReportInputs {
  const ReportInputs({
    required this.firstName,
    required this.lastName,
    required this.measurements,
    required this.tests,
    required this.attendance,
    this.dateOfBirth,
    this.groupName,
    this.escalao,
  });
  final String firstName, lastName;
  final DateTime? dateOfBirth;
  final String? groupName, escalao;
  final List<Measurement> measurements; // oldest first
  final List<TestHistory> tests;
  final AttendanceHistory attendance;
}

class AthleteNotFound implements Exception {
  const AthleteNotFound();
  @override
  String toString() => 'Atleta não encontrado.';
}

/// Fetches the report inputs from the existing repositories.
class ReportLoader {
  ReportLoader({
    required this.report,
    required AthletesSource athletes,
    required MeasurementsSource measurements,
    required TestsSource tests,
    DateTime Function()? nowUtc,
  })  : // Only attendance() is used from these: it reads `attendance`, not `athlete_private` or medical notes.
        _athletes = AthletesRepository(athletes),
        _measurements = MeasurementsRepository(measurements),
        _tests = TestsRepository(tests),
        _nowUtc = nowUtc ?? (() => DateTime.now().toUtc());

  factory ReportLoader.supabase(SupabaseClient c) => ReportLoader(
        report: SupabaseReportSource(c),
        athletes: SupabaseAthletesSource(c),
        measurements: SupabaseMeasurementsSource(c),
        tests: SupabaseTestsSource(c),
      );

  /// The athlete's public row and escalão.
  final ReportSource report;
  final AthletesRepository _athletes;
  final MeasurementsRepository _measurements;
  final TestsRepository _tests;
  final DateTime Function() _nowUtc;

  /// Today in Lisbon.
  DateTime get today => lisbonToday(_nowUtc());

  Future<ReportInputs> fetch(String athleteId) async {
    final fRow = report.athlete(athleteId),
        fMeasurements = _measurements.history(athleteId),
        fTests = _tests.testHistory(athleteId),
        fAttendance = _athletes.attendance(athleteId);
    await Future.wait([fRow, fMeasurements, fTests, fAttendance]);
    final row = await fRow;
    if (row == null) throw const AthleteNotFound();
    final dobText = row['date_of_birth'] as String?;
    final dob = dobText == null ? null : DateTime.parse(dobText);
    return ReportInputs(
      firstName: row['first_name'] as String,
      lastName: row['last_name'] as String,
      dateOfBirth: dob,
      groupName: (row['groups'] as Map?)?['name'] as String?,
      escalao: dob == null ? null : await report.escalao(dob, today.year),
      measurements: await fMeasurements,
      tests: await fTests,
      attendance: await fAttendance,
    );
  }
}

/// First day included in [period], ending [today] (inclusive). Época = the Lisbon calendar year, as the
/// group age rules count it; the last 12 months start the day after the same date a year earlier.
DateTime periodStart(ReportPeriod period, DateTime today) => switch (period) {
      ReportPeriod.season => DateTime(today.year, 1, 1),
      ReportPeriod.last12Months => DateTime(today.year - 1, today.month, today.day + 1),
    };

String periodLabel(ReportPeriod period, DateTime today) => switch (period) {
      ReportPeriod.season => 'Época ${today.year}',
      ReportPeriod.last12Months => 'Últimos 12 meses (${ptDate(periodStart(period, today))} a ${ptDate(today)})',
    };

ReportValue? _latest(List<Measurement> ms, double? Function(Measurement) f) {
  for (final m in ms.reversed) {
    final v = f(m);
    if (v != null) return ReportValue(v, m.date);
  }
  return null;
}

/// Builds the report data for [period] (tests and attendance only; measurements are always the latest).
AthleteReportData composeReport(
  ReportInputs i, {
  required String clubName,
  required DateTime today,
  required ReportPeriod period,
  required bool biometricsOnly,
  ReportKind kind = ReportKind.simple,
}) {
  final day = DateTime(today.year, today.month, today.day);
  final from = periodStart(period, day);
  bool inPeriod(DateTime d) {
    final x = DateTime(d.year, d.month, d.day);
    return !x.isBefore(from) && !x.isAfter(day);
  }

  final performance = kind == ReportKind.performance;
  // The performance report has the full history of each test, whatever the period.
  bool testInPeriod(DateTime d) => performance || inPeriod(d);

  final ms = i.measurements;
  ReportMeasurements? measurements;
  if (ms.isNotEmpty) {
    final imcAt = ms.reversed.where((m) => m.imc != null).firstOrNull;
    measurements = ReportMeasurements(
      date: ms.last.date,
      weightKg: _latest(ms, (m) => m.weightKg),
      heightCm: _latest(ms, (m) => m.heightCm),
      imc: imcAt == null ? null : ReportValue(imcAt.imc!, imcAt.date),
      imcCategoria: imcAt?.imcCategoria,
      indiceCormico: _latest(ms, (m) => m.indiceCormico),
      indiceEsquelico: _latest(ms, (m) => m.indiceEsquelico),
      alavanca: _latest(ms, (m) => m.alavanca),
      maturityOffset: _latest(ms, (m) => m.maturityOffset),
      ageAtPhv: _latest(ms, (m) => m.ageAtPhv),
    );
  }

  final tests = <ReportTestBest>[];
  ReportAttendance? attendance;
  if (!biometricsOnly) {
    for (final h in i.tests) {
      final rs = h.results.where((r) => testInPeriod(r.date)).toList()..sort((a, b) => a.date.compareTo(b.date));
      if (rs.isEmpty) continue;
      var top = rs.first;
      for (final r in rs) {
        if (h.test.better == BetterDir.lower ? r.value < top.value : r.value > top.value) top = r;
      }
      final values = [for (final r in rs) r.value]..sort();
      tests.add(ReportTestBest(
        name: h.test.name,
        best: h.test.format(top.value),
        date: top.date,
        results: rs.length,
        latestDate: rs.last.date,
        points: [for (final r in rs) ReportValue(r.value, r.date)],
        pointLabels: [for (final r in rs) h.test.format(r.value)],
        latest: h.test.format(rs.last.value),
        lowest: h.test.format(values.first),
        highest: h.test.format(values.last),
      ));
    }
    final marks = i.attendance.entries.where((e) => inPeriod(e.day)).toList();
    int n(AttendanceStatus s) => marks.where((e) => e.status == s).length;
    attendance = performance ? null : ReportAttendance(
      present: n(AttendanceStatus.present),
      absent: n(AttendanceStatus.absent),
      excused: n(AttendanceStatus.excused),
      race: n(AttendanceStatus.race),
    );
  }

  final dob = i.dateOfBirth;
  bool minor = true; // unknown birth date: warn anyway
  if (dob != null) {
    final birthday = DateTime(day.year, dob.month, dob.day);
    final age = day.year - dob.year - (day.isBefore(birthday) ? 1 : 0);
    minor = age < 18;
  }

  return AthleteReportData(
    clubName: clubName,
    generatedOn: day,
    firstName: i.firstName,
    lastName: i.lastName,
    birthYear: dob?.year,
    groupName: i.groupName,
    escalao: i.escalao,
    periodLabel: performance ? 'Histórico completo' : periodLabel(period, day),
    biometricsOnly: biometricsOnly,
    minor: minor,
    kind: kind,
    measurements: measurements,
    tests: tests,
    attendance: attendance,
  );
}
