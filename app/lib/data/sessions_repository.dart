import 'package:supabase_flutter/supabase_flutter.dart';

import '../util/lisbon_time.dart';
import '../util/pt_format.dart';

/// One training session as the Semana screen shows it.
class SessionView {
  SessionView({
    required this.id,
    required this.groupId,
    required this.groupName,
    required this.startsAt,
    required this.day,
    required this.segment,
    required this.durationMinutes,
    required this.location,
    required this.cancelled,
    required this.notes,
  });

  factory SessionView.fromRow(Map<String, dynamic> r) {
    final starts = DateTime.parse(r['starts_at'] as String).toUtc();
    final slot = r['slot_date'] as String?;
    final l = toLisbon(starts);
    return SessionView(
      id: r['id'] as String,
      groupId: r['group_id'] as String,
      groupName: (r['groups'] as Map?)?['name'] as String? ?? '',
      startsAt: starts,
      // The timetable's date wins, so a coach abroad still sees the club's Thursday.
      day: slot != null ? DateTime.parse(slot) : DateTime(l.year, l.month, l.day),
      segment: r['segment'] as String?,
      durationMinutes: (r['duration_minutes'] as int?) ?? 60,
      location: r['location'] as String?,
      cancelled: r['cancelled'] == true,
      notes: r['notes'] as String?,
    );
  }

  final String id, groupId, groupName;
  final DateTime startsAt; // UTC
  final DateTime day; // Lisbon calendar day, date only
  final String? segment, location, notes;
  final int durationMinutes;
  final bool cancelled;

  DateTime get endsAt => startsAt.add(Duration(minutes: durationMinutes));
  bool isNow(DateTime nowUtc) => !cancelled && !nowUtc.isBefore(startsAt) && nowUtc.isBefore(endsAt);
}

/// Where sessions come from: Supabase in the app, a fake in tests.
abstract class SessionsSource {
  Future<List<Map<String, dynamic>>> sessionsBetween(DateTime fromUtc, DateTime toUtc);
  Future<Set<String>> myGroupIds();
}

class SupabaseSessionsSource implements SessionsSource {
  SupabaseSessionsSource(this._sb);
  final SupabaseClient _sb;

  @override
  Future<List<Map<String, dynamic>>> sessionsBetween(DateTime fromUtc, DateTime toUtc) async {
    final rows = await _sb
        .from('sessions')
        .select('id, group_id, starts_at, slot_date, cancelled, segment, duration_minutes, location, notes, groups(name)')
        .gte('starts_at', fromUtc.toIso8601String())
        .lt('starts_at', toUtc.toIso8601String())
        .order('starts_at');
    return List<Map<String, dynamic>>.from(rows);
  }

  @override
  Future<Set<String>> myGroupIds() async {
    final uid = _sb.auth.currentUser?.id;
    if (uid == null) return {};
    final rows = await _sb.from('coach_groups').select('group_id').eq('coach_id', uid);
    return {for (final r in rows) r['group_id'] as String};
  }
}

class SessionsRepository {
  SessionsRepository(this._src);
  final SessionsSource _src;

  /// Sessions of the Lisbon week starting on [monday], ordered by start; cancelled ones included.
  Future<List<SessionView>> week(DateTime monday, {Set<String>? groupIds}) async {
    final rows = await _src.sessionsBetween(lisbonMidnightUtc(monday), lisbonMidnightUtc(monday.add(const Duration(days: 7))));
    final list = rows.map(SessionView.fromRow).where((s) => groupIds == null || groupIds.contains(s.groupId)).toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    return list;
  }

  /// The coach's own groups first; null (= all groups) for someone with none, such as the admin.
  Future<Set<String>?> defaultGroups() async {
    final mine = await _src.myGroupIds();
    return mine.isEmpty ? null : mine;
  }
}

/// 00:00 in Lisbon on [day], as a UTC instant.
DateTime lisbonMidnightUtc(DateTime day) {
  final u = DateTime.utc(day.year, day.month, day.day);
  return u.subtract(lisbonOffset(u));
}

DateTime mondayOf(DateTime day) {
  final d = DateTime(day.year, day.month, day.day);
  return d.subtract(Duration(days: d.weekday - 1));
}

const _months = ['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro'];
const _dayLong = ['segunda-feira', 'terça-feira', 'quarta-feira', 'quinta-feira', 'sexta-feira', 'sábado', 'domingo'];
const dayShort = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];
const _dayTitle = ['Segunda', 'Terça', 'Quarta', 'Quinta', 'Sexta', 'Sábado', 'Domingo'];

String weekTitle(DateTime monday) {
  final sun = monday.add(const Duration(days: 6));
  if (sun.month == monday.month) return '${monday.day} – ${sun.day} ${_months[sun.month - 1]} ${sun.year}';
  final left = sun.year == monday.year ? '${monday.day} ${_months[monday.month - 1]}' : '${monday.day} ${_months[monday.month - 1]} ${monday.year}';
  return '$left – ${sun.day} ${_months[sun.month - 1]} ${sun.year}';
}

String ptRange(SessionView s) => '${ptTime(s.startsAt)}–${ptTime(s.endsAt)}';

class DaySection {
  DaySection(this.day, this.title, this.sessions);
  final DateTime day;
  final String title;
  final List<SessionView> sessions;
}

bool _same(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// The selected day first (titled "Hoje · …" when it is today), then the later days of the week that have sessions.
List<DaySection> weekSections(List<SessionView> week, {required DateTime selected, required DateTime today}) {
  final sunday = mondayOf(selected).add(const Duration(days: 6));
  final out = <DaySection>[];
  for (var d = DateTime(selected.year, selected.month, selected.day); !d.isAfter(sunday); d = d.add(const Duration(days: 1))) {
    final ss = week.where((s) => _same(s.day, d)).toList();
    if (ss.isEmpty && out.isNotEmpty) continue;
    final title = _same(d, today) ? 'Hoje · ${_dayLong[d.weekday - 1]}' : '${_dayTitle[d.weekday - 1]} ${d.day}';
    out.add(DaySection(d, title, ss));
  }
  return out;
}

String segmentLabel(String? s) => switch (s) {
      'natacao' => 'Natação',
      'ciclismo' => 'Ciclismo',
      'corrida' => 'Corrida',
      'transicoes' => 'Transições',
      _ => 'Treino',
    };
