import 'package:gestor_atletas/data/athletes_repository.dart';

/// In-memory athletes backend for unit and widget tests. Mirrors the RLS rules that matter to the app:
/// `athlete_private` returns no row for another group's athlete in `by_group` mode, and updates
/// only apply when `updated_at` still matches.
class FakeAthletesSource implements AthletesSource {
  FakeAthletesSource({
    this.mode = 'open',
    this.admin = false,
    Set<String>? mine,
    List<Map<String, dynamic>>? rows,
    Map<String, Map<String, dynamic>>? private,
    List<Map<String, dynamic>>? alertRows,
    Map<String, String>? medical,
    List<Map<String, dynamic>>? attendanceRows,
  })  : mine = mine ?? {'g1'},
        rows = rows ?? [],
        private = private ?? {},
        alertRows = alertRows ?? [],
        medical = medical ?? {},
        attendanceRows = attendanceRows ?? [];

  String mode;
  bool admin;
  Set<String> mine;
  final List<Map<String, dynamic>> rows;
  final Map<String, Map<String, dynamic>> private;
  final List<Map<String, dynamic>> alertRows;
  final Map<String, String> medical;
  final List<Map<String, dynamic>> attendanceRows;
  final List<String> medicalReads = [];
  final List<Map<String, dynamic>> inserted = [];
  final Map<String, Map<String, dynamic>> privateUpserts = {};
  Map<String, int> ageRules = {'g1': 12, 'g2': 14};

  static const groupsList = [AthleteGroup('g1', 'Formação'), AthleteGroup('g2', 'Formação Avançada')];

  bool _ownGroup(String? gid) => mode == 'open' || admin || (gid != null && mine.contains(gid));

  Map<String, dynamic> _withGroup(Map<String, dynamic> r) {
    final g = groupsList.where((g) => g.id == r['group_id']).firstOrNull;
    return {...r, 'groups': g == null ? null : {'name': g.name}};
  }

  @override
  Future<List<Map<String, dynamic>>> athletes() async => [for (final r in rows) _withGroup(r)];

  @override
  Future<Map<String, dynamic>?> athlete(String id) async {
    final r = rows.where((r) => r['id'] == id).firstOrNull;
    return r == null ? null : _withGroup(r);
  }

  @override
  Future<Map<String, dynamic>?> privateRow(String id) async {
    final r = rows.where((r) => r['id'] == id).firstOrNull;
    if (r == null || !_ownGroup(r['group_id'] as String?)) return null;
    return private[id];
  }

  @override
  Future<List<Map<String, dynamic>>> alerts() async => alertRows;

  @override
  Future<List<AthleteGroup>> groups() async => groupsList;

  @override
  Future<String?> medicalNotes(String id) async {
    medicalReads.add(id);
    return medical[id];
  }

  @override
  Future<String> groupMode() async => mode;

  @override
  Future<bool> isAdmin() async => admin;

  @override
  Future<Set<String>> myGroupIds() async => mine;

  @override
  Future<bool> updateIfUnchanged(String id, Map<String, dynamic> patch, DateTime expected) async {
    final r = rows.where((r) => r['id'] == id).firstOrNull;
    if (r == null || !_ownGroup(r['group_id'] as String?)) return false;
    if (!DateTime.parse(r['updated_at'] as String).isAtSameMomentAs(expected)) return false;
    r.addAll(patch);
    r['updated_at'] = DateTime.parse(r['updated_at'] as String).add(const Duration(seconds: 1)).toUtc().toIso8601String();
    return true;
  }

  @override
  Future<void> upsertPrivate(String id, Map<String, dynamic> patch) async {
    privateUpserts[id] = patch;
    private[id] = {...?private[id], ...patch};
  }

  @override
  Future<String> insertAthlete(Map<String, dynamic> row) async {
    inserted.add(row);
    final id = 'new${inserted.length}';
    rows.add({...row, 'id': id, 'updated_at': '2026-12-11T10:00:00Z'});
    return id;
  }

  @override
  Future<String?> groupForAge(int age) async {
    for (final e in ageRules.entries) {
      if (age >= e.value && age < e.value + 2) return e.key;
    }
    return null;
  }

  @override
  Future<List<Map<String, dynamic>>> attendance(String athleteId) async =>
      attendanceRows.where((r) => r['athlete_id'] == athleteId).toList();
}

/// One `athletes` row as PostgREST returns it, with defaults for the columns a test does not care about.
Map<String, dynamic> athleteRow(
  String id,
  String first,
  String last, {
  String? group = 'g1',
  String status = 'active',
  String? dob = '2013-05-04',
  String? ftp,
  String? membership,
  String? phone,
  String? guardianName,
  String? guardianPhone,
  String? emergencyPhone,
  bool inSchool = true,
  bool isMember = false,
  String updatedAt = '2026-12-10T09:00:00.123456Z',
}) =>
    {
      'id': id, 'first_name': first, 'last_name': last, 'date_of_birth': dob, 'sex': 'M', 'phone': phone,
      'group_id': group, 'status': status, 'in_school': inSchool, 'is_member': isMember, 'join_date': null,
      'membership_number': membership, 'ftp_licence': ftp, 'licence_expiry': null, 'medical_exam_expiry': null,
      'emergency_name': null, 'emergency_phone': emergencyPhone, 'guardian_name': guardianName,
      'guardian_phone': guardianPhone, 'guardian_relationship': null, 'level_swim': null, 'level_bike': null,
      'level_run': null, 'equipment_notes': null, 'notes': null, 'updated_at': updatedAt,
    };
