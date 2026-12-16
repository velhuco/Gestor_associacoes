import 'package:supabase_flutter/supabase_flutter.dart';

import '../util/lisbon_time.dart';
import 'attendance_repository.dart';

enum AthleteStatus {
  active('active', 'Ativo'),
  injured('injured', 'Lesionado'),
  inactive('inactive', 'Inativo');

  const AthleteStatus(this.db, this.label);
  final String db, label;

  static AthleteStatus fromDb(String? v) => values.firstWhere((s) => s.db == v, orElse: () => active);
}

class AthleteGroup {
  const AthleteGroup(this.id, this.name);
  final String id, name;
}

/// One row of `v_expiry_alerts`: a licence or medical exam expired or expiring within 30 days.
class ExpiryAlert {
  const ExpiryAlert({required this.athleteId, required this.kind, required this.expiryDate, required this.expired});

  factory ExpiryAlert.fromRow(Map<String, dynamic> r) => ExpiryAlert(
        athleteId: r['athlete_id'] as String,
        kind: r['kind'] as String,
        expiryDate: DateTime.parse(r['expiry_date'] as String),
        expired: r['state'] == 'expired',
      );

  final String athleteId;
  final String kind; // 'licence' | 'medical'
  final DateTime expiryDate;
  final bool expired;

  /// "exame médico expirado", "licença 20 dias".
  String label(DateTime today) {
    final what = kind == 'medical' ? 'exame médico' : 'licença';
    if (expired) return '$what ${kind == 'medical' ? 'expirado' : 'expirada'}';
    final days = DateTime.utc(expiryDate.year, expiryDate.month, expiryDate.day)
        .difference(DateTime.utc(today.year, today.month, today.day))
        .inDays;
    return days == 0 ? '$what expira hoje' : '$what ${days == 1 ? '1 dia' : '$days dias'}';
  }
}

/// `athlete_private`: own group + admin only (in `by_group` mode another group gets no row).
class AthletePrivate {
  const AthletePrivate({this.nif, this.address, this.postalCode, this.locality, this.email, this.guardianEmail});

  factory AthletePrivate.fromRow(Map<String, dynamic> r) => AthletePrivate(
        nif: r['nif'] as String?,
        address: r['address'] as String?,
        postalCode: r['postal_code'] as String?,
        locality: r['locality'] as String?,
        email: r['email'] as String?,
        guardianEmail: r['guardian_email'] as String?,
      );

  final String? nif, address, postalCode, locality, email, guardianEmail;
}

DateTime? _date(Object? v) => v == null ? null : DateTime.parse(v as String);

/// `yyyy-mm-dd` for a date column.
String dbDate(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// dd/mm/aaaa (one- or two-digit day and month) to a date; null when it is not a real date.
DateTime? parsePtDate(String input) {
  final m = RegExp(r'^\s*(\d{1,2})/(\d{1,2})/(\d{4})\s*$').firstMatch(input);
  if (m == null) return null;
  final d = int.parse(m[1]!), mo = int.parse(m[2]!), y = int.parse(m[3]!);
  final dt = DateTime(y, mo, d);
  return dt.year == y && dt.month == mo && dt.day == d ? dt : null;
}

class Athlete {
  Athlete({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.status,
    required this.inSchool,
    required this.isMember,
    required this.updatedAt,
    this.dateOfBirth,
    this.sex,
    this.phone,
    this.groupId,
    this.groupName,
    this.joinDate,
    this.membershipNumber,
    this.ftpLicence,
    this.licenceExpiry,
    this.medicalExamExpiry,
    this.emergencyName,
    this.emergencyPhone,
    this.guardianName,
    this.guardianPhone,
    this.guardianRelationship,
    this.levelSwim,
    this.levelBike,
    this.levelRun,
    this.equipmentNotes,
    this.notes,
    this.private,
    this.alerts = const [],
  });

  factory Athlete.fromRow(Map<String, dynamic> r, {AthletePrivate? private, List<ExpiryAlert> alerts = const []}) => Athlete(
        id: r['id'] as String,
        firstName: r['first_name'] as String,
        lastName: r['last_name'] as String,
        status: AthleteStatus.fromDb(r['status'] as String?),
        inSchool: r['in_school'] != false,
        isMember: r['is_member'] == true,
        updatedAt: DateTime.parse(r['updated_at'] as String),
        dateOfBirth: _date(r['date_of_birth']),
        sex: r['sex'] as String?,
        phone: r['phone'] as String?,
        groupId: r['group_id'] as String?,
        groupName: (r['groups'] as Map?)?['name'] as String?,
        joinDate: _date(r['join_date']),
        membershipNumber: r['membership_number'] as String?,
        ftpLicence: r['ftp_licence'] as String?,
        licenceExpiry: _date(r['licence_expiry']),
        medicalExamExpiry: _date(r['medical_exam_expiry']),
        emergencyName: r['emergency_name'] as String?,
        emergencyPhone: r['emergency_phone'] as String?,
        guardianName: r['guardian_name'] as String?,
        guardianPhone: r['guardian_phone'] as String?,
        guardianRelationship: r['guardian_relationship'] as String?,
        levelSwim: r['level_swim'] as String?,
        levelBike: r['level_bike'] as String?,
        levelRun: r['level_run'] as String?,
        equipmentNotes: r['equipment_notes'] as String?,
        notes: r['notes'] as String?,
        private: private,
        alerts: alerts,
      );

  final String id, firstName, lastName;
  final AthleteStatus status;
  final bool inSchool, isMember;
  final DateTime updatedAt; // the optimistic-lock token for save()
  final DateTime? dateOfBirth, joinDate, licenceExpiry, medicalExamExpiry;
  final String? sex, phone, groupId, groupName, membershipNumber, ftpLicence;
  final String? emergencyName, emergencyPhone, guardianName, guardianPhone, guardianRelationship;
  final String? levelSwim, levelBike, levelRun, equipmentNotes, notes;
  final AthletePrivate? private;
  final List<ExpiryAlert> alerts;

  String get name => '$firstName $lastName';
}

/// Input for a new athlete. A school athlete needs a group, given or proposed from the birth date.
class NewAthlete {
  const NewAthlete({
    required this.firstName,
    required this.lastName,
    this.dateOfBirth,
    this.sex,
    this.phone,
    this.groupId,
    this.inSchool = true,
    this.isMember = false,
    this.ftpLicence,
    this.guardianName,
    this.guardianPhone,
    this.emergencyName,
    this.emergencyPhone,
  });

  final String firstName, lastName;
  final DateTime? dateOfBirth;
  final String? sex, phone, groupId, ftpLicence, guardianName, guardianPhone, emergencyName, emergencyPhone;
  final bool inSchool, isMember;
}

class StaleRecordError implements Exception {
  const StaleRecordError();
  String get message => 'Esta ficha foi alterada por outra pessoa. Recarregue.';
  @override
  String toString() => message;
}

class NoPermissionError implements Exception {
  const NoPermissionError();
  String get message => 'Não tem permissão para alterar esta ficha.';
  @override
  String toString() => message;
}

class AttendanceEntry {
  const AttendanceEntry({required this.day, required this.startsAt, required this.groupName, required this.segment, required this.status});
  final DateTime day; // Lisbon calendar day
  final DateTime startsAt;
  final String groupName;
  final String? segment;
  final AttendanceStatus status;
}

class AttendanceHistory {
  const AttendanceHistory(this.entries);
  final List<AttendanceEntry> entries; // newest first

  int count(AttendanceStatus s) => entries.where((e) => e.status == s).length;

  /// (presente + prova) / every mark; null with no marks.
  double? get rate => entries.isEmpty ? null : (count(AttendanceStatus.present) + count(AttendanceStatus.race)) / entries.length;
}

/// Where athletes come from: Supabase in the app, a fake in tests.
abstract class AthletesSource {
  Future<List<Map<String, dynamic>>> athletes();
  Future<Map<String, dynamic>?> athlete(String id);
  /// The `athlete_private` row; null when RLS hides it (another group in `by_group` mode) or there is none.
  Future<Map<String, dynamic>?> privateRow(String id);
  Future<List<Map<String, dynamic>>> alerts();
  Future<List<AthleteGroup>> groups();
  /// Only through `get_medical_notes`, which logs cross-group reads.
  Future<String?> medicalNotes(String id);
  Future<String> groupMode();
  Future<bool> isAdmin();
  Future<Set<String>> myGroupIds();
  /// Updates the athlete only when `updated_at` still equals [expected]; false when no row changed.
  Future<bool> updateIfUnchanged(String id, Map<String, dynamic> patch, DateTime expected);
  Future<void> upsertPrivate(String id, Map<String, dynamic> patch);
  Future<String> insertAthlete(Map<String, dynamic> row);
  Future<String?> groupForAge(int age);
  /// `attendance` rows of the athlete with the session embedded as `sessions`.
  Future<List<Map<String, dynamic>>> attendance(String athleteId);
}

const privateKeys = {'nif', 'address', 'postal_code', 'locality', 'email', 'guardian_email', 'parish', 'municipality', 'district'};

String foldAccents(String s) {
  const from = 'áàâãäåçéèêëíìîïñóòôõöúùûüýÿ';
  const to = 'aaaaaaceeeeiiiinooooouuuuyy';
  final b = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    final i = from.indexOf(ch);
    b.write(i < 0 ? ch : to[i]);
  }
  return b.toString();
}

/// The list filter, shared by [AthletesRepository.list] and the screen (which filters locally while typing).
bool athleteMatches(Athlete a, {String? groupId, String? query, bool membersOnly = false}) {
  if (groupId != null && a.groupId != groupId) return false;
  if (membersOnly && a.inSchool) return false;
  final words = foldAccents(query ?? '').split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  final hay = foldAccents('${a.name} ${a.ftpLicence ?? ''} ${a.membershipNumber ?? ''}');
  return words.every(hay.contains);
}

class AthletesRepository {
  AthletesRepository(this._src, {DateTime Function()? now}) : _now = now ?? (() => DateTime.now().toUtc());
  final AthletesSource _src;
  final DateTime Function() _now;

  String? _mode;
  bool _admin = false;
  Set<String> _mine = const {};

  String? get groupMode => _mode;
  bool get isAdmin => _admin;
  Set<String> get myGroups => _mine;

  /// Loads the group mode, admin flag and the coach's groups once; canEdit() is false until then.
  Future<void> loadAccess() async {
    if (_mode != null) return;
    final fMode = _src.groupMode(), fAdmin = _src.isAdmin(), fMine = _src.myGroupIds();
    await Future.wait([fMode, fAdmin, fMine]);
    final mode = await fMode, admin = await fAdmin, mine = await fMine;
    _admin = admin;
    _mine = mine;
    _mode = mode;
  }

  /// Mirrors RLS `is_own_group`: `open` → true; `by_group` → admin or one of the coach's groups.
  bool canEdit(Athlete a) {
    if (_mode == null) return false;
    if (_mode == 'open' || _admin) return true;
    return a.groupId != null && _mine.contains(a.groupId);
  }

  /// Groups a new athlete can go into: all of them, except for a coach in `by_group` mode.
  Future<List<AthleteGroup>> groups({bool editableOnly = false}) async {
    await loadAccess();
    final all = await _src.groups();
    if (!editableOnly || _mode == 'open' || _admin) return all;
    return all.where((g) => _mine.contains(g.id)).toList();
  }

  Future<Map<String, List<ExpiryAlert>>> _alerts() async {
    final out = <String, List<ExpiryAlert>>{};
    for (final r in await _src.alerts()) {
      final a = ExpiryAlert.fromRow(r);
      (out[a.athleteId] ??= []).add(a);
    }
    return out;
  }

  /// Athletes sorted by name. [query] matches name, FTP licence and membership number, ignoring accents and case;
  /// every word must match. [membersOnly] lists the club members outside the school (sócios).
  Future<List<Athlete>> list({String? groupId, String? query, bool membersOnly = false}) async {
    await loadAccess();
    final fRows = _src.athletes(), fAlerts = _alerts();
    await Future.wait([fRows, fAlerts]);
    final rows = await fRows, alerts = await fAlerts;
    final out = [
      for (final r in rows)
        if (athleteMatches(Athlete.fromRow(r), groupId: groupId, query: query, membersOnly: membersOnly))
          Athlete.fromRow(r, alerts: alerts[r['id']] ?? const []),
    ];
    out.sort((x, y) => foldAccents(x.name).compareTo(foldAccents(y.name)));
    return out;
  }

  Future<Athlete?> get(String id) async {
    await loadAccess();
    final fRow = _src.athlete(id), fPriv = _src.privateRow(id), fAlerts = _alerts();
    await Future.wait([fRow, fPriv, fAlerts]); // the first failure as is (an Exception), not a ParallelWaitError
    final row = await fRow, priv = await fPriv, byAthlete = await fAlerts;
    if (row == null) return null;
    final alerts = byAthlete[id] ?? const <ExpiryAlert>[];
    final a = Athlete.fromRow(row, alerts: alerts);
    // No row: hidden by RLS (another group in by_group mode), or simply none yet for an athlete this coach may edit.
    final p = priv != null ? AthletePrivate.fromRow(priv) : (canEdit(a) ? const AthletePrivate() : null);
    return Athlete.fromRow(row, private: p, alerts: alerts);
  }

  Future<String?> medicalNotes(String id) => _src.medicalNotes(id);

  /// Saves [patch] (column → value; private columns go to `athlete_private`) if nobody changed the record since
  /// [expectedUpdatedAt]. Throws [StaleRecordError] when they did and [NoPermissionError] when RLS refuses.
  Future<void> save(String id, Map<String, dynamic> patch, DateTime expectedUpdatedAt) async {
    final pub = {for (final e in patch.entries) if (!privateKeys.contains(e.key)) e.key: e.value};
    final priv = {for (final e in patch.entries) if (privateKeys.contains(e.key)) e.key: e.value};
    // A private-only change still goes through the athletes row, so the stale check and updated_at cover it
    // (the row trigger sets updated_at to now() whatever is sent).
    if (pub.isEmpty) pub['updated_at'] = _now().toIso8601String();
    final ok = await _src.updateIfUnchanged(id, pub, expectedUpdatedAt);
    if (!ok) {
      final current = await _src.athlete(id);
      if (current != null && !DateTime.parse(current['updated_at'] as String).isAtSameMomentAs(expectedUpdatedAt)) {
        throw const StaleRecordError();
      }
      throw const NoPermissionError();
    }
    if (priv.isNotEmpty) await _src.upsertPrivate(id, priv);
  }

  /// `group_for_age(age_in_season(dob, current Lisbon year))`; null when no group's age rule covers it.
  Future<String?> proposeGroup(DateTime dateOfBirth) => _src.groupForAge(toLisbon(_now()).year - dateOfBirth.year);

  Future<String> create(NewAthlete n) async {
    var group = n.groupId;
    if (n.inSchool && group == null && n.dateOfBirth != null) group = await proposeGroup(n.dateOfBirth!);
    if (n.inSchool && group == null) throw ArgumentError('Indique o grupo ou a data de nascimento.');
    String? t(String? s) => (s == null || s.trim().isEmpty) ? null : s.trim();
    return _src.insertAthlete({
      'first_name': n.firstName.trim(),
      'last_name': n.lastName.trim(),
      'date_of_birth': n.dateOfBirth == null ? null : dbDate(n.dateOfBirth!),
      'sex': n.sex,
      'phone': t(n.phone),
      'group_id': n.inSchool ? group : null,
      'in_school': n.inSchool,
      'is_member': n.isMember,
      'ftp_licence': t(n.ftpLicence),
      'guardian_name': t(n.guardianName),
      'guardian_phone': t(n.guardianPhone),
      'emergency_name': t(n.emergencyName),
      'emergency_phone': t(n.emergencyPhone),
    });
  }

  /// The athlete's attendance marks, newest first; marks on cancelled sessions are left out.
  Future<AttendanceHistory> attendance(String athleteId) async {
    final out = <AttendanceEntry>[];
    for (final r in await _src.attendance(athleteId)) {
      final s = r['sessions'] as Map<String, dynamic>?;
      if (s == null || s['cancelled'] == true) continue;
      final starts = DateTime.parse(s['starts_at'] as String).toUtc();
      final slot = s['slot_date'] as String?;
      final l = toLisbon(starts);
      out.add(AttendanceEntry(
        day: slot != null ? DateTime.parse(slot) : DateTime(l.year, l.month, l.day),
        startsAt: starts,
        groupName: (s['groups'] as Map?)?['name'] as String? ?? '',
        segment: s['segment'] as String?,
        status: AttendanceStatus.fromDb(r['status'] as String),
      ));
    }
    out.sort((a, b) {
      final c = b.day.compareTo(a.day);
      return c != 0 ? c : b.startsAt.compareTo(a.startsAt);
    });
    return AttendanceHistory(out);
  }
}

class SupabaseAthletesSource implements AthletesSource {
  SupabaseAthletesSource(this._sb);
  final SupabaseClient _sb;

  @override
  Future<List<Map<String, dynamic>>> athletes() async =>
      List<Map<String, dynamic>>.from(await _sb.from('athletes').select('*, groups(name)'));

  @override
  Future<Map<String, dynamic>?> athlete(String id) => _sb.from('athletes').select('*, groups(name)').eq('id', id).maybeSingle();

  @override
  Future<Map<String, dynamic>?> privateRow(String id) => _sb
      .from('athlete_private')
      .select('nif, address, postal_code, locality, email, guardian_email')
      .eq('athlete_id', id)
      .maybeSingle();

  @override
  Future<List<Map<String, dynamic>>> alerts() async =>
      List<Map<String, dynamic>>.from(await _sb.from('v_expiry_alerts').select('athlete_id, kind, expiry_date, state'));

  @override
  Future<List<AthleteGroup>> groups() async {
    final rows = await _sb.from('groups').select('id, name').eq('active', true).order('sort_order');
    return [for (final r in rows) AthleteGroup(r['id'] as String, r['name'] as String)];
  }

  @override
  Future<String?> medicalNotes(String id) async => await _sb.rpc('get_medical_notes', params: {'p_athlete': id}) as String?;

  @override
  Future<String> groupMode() async => await _sb.rpc('group_mode') as String;

  @override
  Future<bool> isAdmin() async => await _sb.rpc('is_admin') == true;

  @override
  Future<Set<String>> myGroupIds() async {
    final uid = _sb.auth.currentUser?.id;
    if (uid == null) return {};
    final rows = await _sb.from('coach_groups').select('group_id').eq('coach_id', uid);
    return {for (final r in rows) r['group_id'] as String};
  }

  @override
  Future<bool> updateIfUnchanged(String id, Map<String, dynamic> patch, DateTime expected) async {
    final rows = await _sb.from('athletes').update(patch).eq('id', id).eq('updated_at', expected.toUtc().toIso8601String()).select('id');
    return rows.isNotEmpty;
  }

  @override
  Future<void> upsertPrivate(String id, Map<String, dynamic> patch) =>
      _sb.from('athlete_private').upsert({'athlete_id': id, ...patch}, onConflict: 'athlete_id');

  @override
  Future<String> insertAthlete(Map<String, dynamic> row) async =>
      (await _sb.from('athletes').insert(row).select('id').single())['id'] as String;

  @override
  Future<String?> groupForAge(int age) async => await _sb.rpc('group_for_age', params: {'p_age': age}) as String?;

  @override
  Future<List<Map<String, dynamic>>> attendance(String athleteId) async => List<Map<String, dynamic>>.from(await _sb
      .from('attendance')
      .select('status, sessions(starts_at, slot_date, segment, cancelled, groups(name))')
      .eq('athlete_id', athleteId));
}
