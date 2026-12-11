import 'package:supabase_flutter/supabase_flutter.dart';

import '../util/lisbon_time.dart';

double? _num(Object? v) => (v as num?)?.toDouble();

/// One row of `v_body_measurements`: what was measured plus the indices the server computes.
class Measurement {
  Measurement({
    required this.id,
    required this.date,
    this.weightKg,
    this.heightCm,
    this.sittingHeightCm,
    this.legLengthCm,
    this.legLengthEffective,
    this.imc,
    this.imcZ,
    this.imcCategoria,
    this.indiceCormico,
    this.indiceEsquelico,
    this.pernaAltura,
    this.alavanca,
    this.maturityOffset,
    this.ageAtPhv,
    this.notes,
  });

  factory Measurement.fromRow(Map<String, dynamic> r) => Measurement(
        id: r['id'] as String,
        date: DateTime.parse(r['date'] as String),
        weightKg: _num(r['weight_kg']),
        heightCm: _num(r['height_cm']),
        sittingHeightCm: _num(r['sitting_height_cm']),
        legLengthCm: _num(r['leg_length_cm']),
        legLengthEffective: _num(r['leg_length_effective']),
        imc: _num(r['imc']),
        imcZ: _num(r['imc_z']),
        imcCategoria: r['imc_categoria'] as String?,
        indiceCormico: _num(r['indice_cormico']),
        indiceEsquelico: _num(r['indice_esquelico']),
        pernaAltura: _num(r['perna_altura']),
        alavanca: _num(r['alavanca']),
        maturityOffset: _num(r['maturity_offset']),
        ageAtPhv: _num(r['age_at_phv']),
        notes: r['notes'] as String?,
      );

  final String id;
  final DateTime date; // calendar date, no time
  final double? weightKg, heightCm, sittingHeightCm, legLengthCm, legLengthEffective;
  final double? imc, imcZ, indiceCormico, indiceEsquelico, pernaAltura, alavanca, maturityOffset, ageAtPhv;
  final String? imcCategoria, notes;
}

/// Refused input, by field: `date`, `weight`, `height`, `sitting`, `leg`, or `form` for the whole form.
class MeasurementInvalid implements Exception {
  const MeasurementInvalid(this.errors);
  final Map<String, String> errors;
  @override
  String toString() => 'MeasurementInvalid($errors)';
}

/// Allowed ranges; the same as the CHECK constraints on `body_measurements`.
const weightRangeKg = (10.0, 200.0);
const heightRangeCm = (80.0, 230.0);
const sittingRangeCm = (40.0, 130.0);
const legRangeCm = (30.0, 130.0);

/// Field errors for a new measurement; empty when it can be sent. [today] is the Lisbon calendar date.
Map<String, String> validateMeasurement({
  required DateTime date,
  double? weightKg,
  double? heightCm,
  double? sittingHeightCm,
  double? legLengthCm,
  required DateTime today,
}) {
  final e = <String, String>{};
  bool out(double v, (double, double) r) => !(v >= r.$1 && v <= r.$2); // NaN is out too
  if (DateTime(date.year, date.month, date.day).isAfter(DateTime(today.year, today.month, today.day))) {
    e['date'] = 'A data não pode ser futura';
  }
  if (weightKg != null && out(weightKg, weightRangeKg)) e['weight'] = 'Peso fora do intervalo';
  if (heightCm != null && out(heightCm, heightRangeCm)) e['height'] = 'Altura fora do intervalo';
  if (sittingHeightCm != null && out(sittingHeightCm, sittingRangeCm)) {
    e['sitting'] = 'Altura sentado fora do intervalo';
  } else if (sittingHeightCm != null && heightCm != null && !e.containsKey('height') && sittingHeightCm >= heightCm) {
    e['sitting'] = 'Tem de ser menor que a altura';
  }
  if (legLengthCm != null && out(legLengthCm, legRangeCm)) {
    e['leg'] = 'Perna fora do intervalo';
  } else if (legLengthCm != null && heightCm != null && !e.containsKey('height') && legLengthCm >= heightCm) {
    e['leg'] = 'Tem de ser menor que a altura';
  }
  if (weightKg == null && heightCm == null && sittingHeightCm == null && legLengthCm == null) {
    e['form'] = 'Indique pelo menos um valor';
  }
  return e;
}

/// "42,5" or "42.5" → 42.5; blank → null; anything else → NaN (refused by [validateMeasurement]).
double? parsePtNumber(String s) {
  final t = s.trim().replaceAll(',', '.');
  if (t.isEmpty) return null;
  return double.tryParse(t) ?? double.nan;
}

String _isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Where measurements come from: Supabase in the app, a fake in tests.
abstract class MeasurementsSource {
  Future<List<Map<String, dynamic>>> history(String athleteId);
  Future<void> insert(Map<String, dynamic> row);
  Future<bool> canEdit(String athleteId);
  Future<String?> alavancaFormula();
}

class SupabaseMeasurementsSource implements MeasurementsSource {
  SupabaseMeasurementsSource(this._sb);
  final SupabaseClient _sb;

  @override
  Future<List<Map<String, dynamic>>> history(String athleteId) async {
    final rows = await _sb.from('v_body_measurements').select().eq('athlete_id', athleteId).order('date');
    return List<Map<String, dynamic>>.from(rows);
  }

  @override
  Future<void> insert(Map<String, dynamic> row) async {
    try {
      await _sb.from('body_measurements').insert(row);
    } on PostgrestException catch (e) {
      if (e.code == '23505') throw const MeasurementInvalid({'date': 'Já existe uma medição nesta data'});
      if (e.code == '42501') throw const MeasurementInvalid({'form': 'Sem permissão para editar este atleta'});
      if (e.code == '23514') throw const MeasurementInvalid({'form': 'Valores fora do intervalo'});
      rethrow;
    }
  }

  /// Same rule as the write policy on `body_measurements`: is_own_group(athlete_group(athlete)).
  @override
  Future<bool> canEdit(String athleteId) async {
    final a = await _sb.from('athletes').select('group_id').eq('id', athleteId).maybeSingle();
    if (a == null) return false;
    return await _sb.rpc('is_own_group', params: {'gid': a['group_id']}) == true;
  }

  @override
  Future<String?> alavancaFormula() async {
    final r = await _sb.from('club_settings').select('alavanca_formula').maybeSingle();
    return r?['alavanca_formula'] as String?;
  }
}

class MeasurementsRepository {
  MeasurementsRepository(this._src, {DateTime Function()? nowUtc}) : _nowUtc = nowUtc ?? (() => DateTime.now().toUtc());
  final MeasurementsSource _src;
  final DateTime Function() _nowUtc;

  /// Today's date in Lisbon (the default date of a new measurement and the latest one allowed).
  DateTime get today => lisbonToday(_nowUtc());

  /// All measurements of [athleteId], oldest first.
  Future<List<Measurement>> history(String athleteId) async {
    final list = (await _src.history(athleteId)).map(Measurement.fromRow).toList()..sort((a, b) => a.date.compareTo(b.date));
    return list;
  }

  /// Validates, then inserts into `body_measurements`. Throws [MeasurementInvalid] when refused.
  Future<void> add(String athleteId,
      {required DateTime date, double? weightKg, double? heightCm, double? sittingHeightCm, double? legLengthCm}) async {
    final errors = validateMeasurement(
        date: date, weightKg: weightKg, heightCm: heightCm, sittingHeightCm: sittingHeightCm, legLengthCm: legLengthCm, today: today);
    if (errors.isNotEmpty) throw MeasurementInvalid(errors);
    await _src.insert({
      'athlete_id': athleteId,
      'date': _isoDate(date),
      'weight_kg': ?weightKg,
      'height_cm': ?heightCm,
      'sitting_height_cm': ?sittingHeightCm,
      'leg_length_cm': ?legLengthCm,
    });
  }

  Future<bool> canEdit(String athleteId) => _src.canEdit(athleteId);
  Future<String?> alavancaFormula() => _src.alavancaFormula();
}
