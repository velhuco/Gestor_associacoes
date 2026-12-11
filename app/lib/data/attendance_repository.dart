import 'package:supabase_flutter/supabase_flutter.dart';

import 'offline_queue.dart';

enum AttendanceStatus {
  present('P', 'present'),
  absent('F', 'absent'),
  excused('J', 'excused'),
  race('Pr', 'race');

  const AttendanceStatus(this.code, this.db);
  final String code; // as on the attendance screen: P · F · J · Pr
  final String db;

  static AttendanceStatus fromDb(String v) => values.firstWhere((s) => s.db == v);
}

String attendanceSummary(Iterable<AttendanceStatus> marks) {
  int n(AttendanceStatus s) => marks.where((m) => m == s).length;
  String plural(int c, String one, String many) => '$c ${c == 1 ? one : many}';
  final parts = [
    if (n(AttendanceStatus.present) > 0) plural(n(AttendanceStatus.present), 'presente', 'presentes'),
    if (n(AttendanceStatus.absent) > 0) plural(n(AttendanceStatus.absent), 'falta', 'faltas'),
    if (n(AttendanceStatus.excused) > 0) plural(n(AttendanceStatus.excused), 'justificada', 'justificadas'),
    if (n(AttendanceStatus.race) > 0) '${n(AttendanceStatus.race)} em prova',
  ];
  return parts.isEmpty ? 'Nenhuma presença marcada' : parts.join(' · ');
}

class RosterAthlete {
  const RosterAthlete(this.id, this.name);
  final String id, name;
}

class NewSession {
  const NewSession({required this.groupId, required this.startsAt, required this.segment, required this.durationMinutes, this.location});
  final String groupId;
  final DateTime startsAt; // UTC
  final String segment;
  final int durationMinutes;
  final String? location;
}

/// No signal (or the server could not be reached). Server refusals are not this.
class OfflineError implements Exception {
  const OfflineError();
}

enum SaveResult { sent, pending }

abstract class AttendanceSource {
  Future<List<RosterAthlete>> roster(String groupId);
  Future<Map<String, AttendanceStatus>> marks(String sessionId);
  Future<void> upsertAttendance(String sessionId, Map<String, AttendanceStatus> marks);
  Future<void> cancelSession(String id, String reason);
  Future<String> addExtra(NewSession s);
}

class AttendanceRepository {
  AttendanceRepository(this._src, this._queue);
  final AttendanceSource _src;
  final OfflineQueue _queue;

  Set<String> get pendingSessionIds => _queue.pendingSessionIds;

  Future<List<RosterAthlete>> roster(String groupId) => _src.roster(groupId);

  /// Saved marks, with any not-yet-sent ones from this phone on top.
  Future<Map<String, AttendanceStatus>> marks(String sessionId) async {
    final queued = _queue.entries.where((e) => e.key == sessionId).map((e) => e.value).firstOrNull;
    if (queued != null) return queued.map((k, v) => MapEntry(k, AttendanceStatus.fromDb(v)));
    return _src.marks(sessionId);
  }

  /// Sends now when there is signal; otherwise keeps the marks on the phone and returns [SaveResult.pending].
  Future<SaveResult> saveAttendance(String sessionId, Map<String, AttendanceStatus> marks) async {
    await flush();
    if (_queue.pendingSessionIds.isNotEmpty) return _enqueue(sessionId, marks);
    try {
      await _src.upsertAttendance(sessionId, marks);
      return SaveResult.sent;
    } on OfflineError {
      return _enqueue(sessionId, marks);
    }
  }

  /// Sends queued saves, oldest first; stops at the first one that still has no signal. Returns how many were sent.
  Future<int> flush() async {
    var sent = 0;
    for (final e in _queue.entries) {
      try {
        await _src.upsertAttendance(e.key, e.value.map((k, v) => MapEntry(k, AttendanceStatus.fromDb(v))));
      } on OfflineError {
        break;
      }
      await _queue.remove(e.key);
      sent++;
    }
    return sent;
  }

  Future<void> cancel(String id, String reason) => _src.cancelSession(id, reason);
  Future<String> addExtra(NewSession s) => _src.addExtra(s);

  Future<SaveResult> _enqueue(String sessionId, Map<String, AttendanceStatus> marks) async {
    await _queue.put(sessionId, marks.map((k, v) => MapEntry(k, v.db)));
    return SaveResult.pending;
  }
}

class SupabaseAttendanceSource implements AttendanceSource {
  SupabaseAttendanceSource(this._sb);
  final SupabaseClient _sb;

  Future<T> _net<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on PostgrestException {
      rethrow;
    } on AuthException {
      rethrow;
    } on Exception {
      throw const OfflineError(); // socket, timeout, client errors: no usable connection
    }
  }

  @override
  Future<List<RosterAthlete>> roster(String groupId) => _net(() async {
        final rows = await _sb
            .from('athletes')
            .select('id, first_name, last_name')
            .eq('group_id', groupId)
            .eq('in_school', true)
            .neq('status', 'inactive')
            .order('first_name')
            .order('last_name');
        return [for (final r in rows) RosterAthlete(r['id'] as String, '${r['first_name']} ${r['last_name']}')];
      });

  @override
  Future<Map<String, AttendanceStatus>> marks(String sessionId) => _net(() async {
        final rows = await _sb.from('attendance').select('athlete_id, status').eq('session_id', sessionId);
        return {for (final r in rows) r['athlete_id'] as String: AttendanceStatus.fromDb(r['status'] as String)};
      });

  @override
  Future<void> upsertAttendance(String sessionId, Map<String, AttendanceStatus> marks) => _net(() => _sb.from('attendance').upsert(
        [for (final e in marks.entries) {'session_id': sessionId, 'athlete_id': e.key, 'status': e.value.db}],
        onConflict: 'session_id,athlete_id',
      ));

  @override
  Future<void> cancelSession(String id, String reason) =>
      _net(() => _sb.from('sessions').update({'cancelled': true, 'notes': reason}).eq('id', id));

  @override
  Future<String> addExtra(NewSession s) => _net(() async {
        final row = await _sb
            .from('sessions')
            .insert({
              'group_id': s.groupId, 'starts_at': s.startsAt.toIso8601String(), 'segment': s.segment,
              'duration_minutes': s.durationMinutes, 'location': s.location,
            })
            .select('id')
            .single();
        return row['id'] as String;
      });
}
