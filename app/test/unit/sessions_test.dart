import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_atletas/data/sessions_repository.dart';

Map<String, dynamic> raw(String id, String group, String startsAtUtc, {String? slotDate, bool cancelled = false, String seg = 'corrida'}) => {
      'id': id, 'group_id': group, 'starts_at': startsAtUtc, 'slot_date': slotDate, 'cancelled': cancelled,
      'segment': seg, 'duration_minutes': 45, 'location': 'Pista', 'notes': cancelled ? 'piscina fechada' : null,
      'groups': {'name': group == 'g1' ? 'Iniciação 1' : 'Formação'},
    };

class FakeSource implements SessionsSource {
  FakeSource(this.rows, {this.mine = const {'g1'}});
  final List<Map<String, dynamic>> rows;
  final Set<String> mine;
  DateTime? from, to;
  @override
  Future<List<Map<String, dynamic>>> sessionsBetween(DateTime fromUtc, DateTime toUtc) async {
    from = fromUtc;
    to = toUtc;
    return rows;
  }
  @override
  Future<Set<String>> myGroupIds() async => mine;
}

void main() {
  final monday = DateTime(2026, 12, 7);
  final rows = [
    raw('b', 'g2', '2026-12-10T19:15:00Z'),
    raw('a', 'g1', '2026-12-10T18:15:00Z'),
    raw('c', 'g1', '2026-12-10T20:10:00Z', cancelled: true),
    raw('d', 'g1', '2026-12-12T08:10:00Z'),
  ];

  test('week() orders by start, keeps cancelled sessions and asks for the Lisbon week', () async {
    final src = FakeSource(rows);
    final list = await SessionsRepository(src).week(monday);
    expect(list.map((s) => s.id), ['a', 'b', 'c', 'd']);
    expect(list[2].cancelled, isTrue);
    expect(list[2].notes, 'piscina fechada');
    expect(list[0].groupName, 'Iniciação 1');
    expect(src.from, DateTime.utc(2026, 12, 7)); // Lisbon midnight in winter = 00:00 UTC
    expect(src.to, DateTime.utc(2026, 12, 14));
  });

  test('the group filter keeps only the chosen groups', () async {
    final list = await SessionsRepository(FakeSource(rows)).week(monday, groupIds: {'g1'});
    expect(list.map((s) => s.id), ['a', 'c', 'd']);
  });

  test('defaultGroups() is the coach\'s own groups, or all when the coach has none', () async {
    expect(await SessionsRepository(FakeSource(rows)).defaultGroups(), {'g1'});
    expect(await SessionsRepository(FakeSource(rows, mine: {})).defaultGroups(), isNull);
  });

  test('a session belongs to its slot_date, else to its Lisbon date', () {
    // 23:30 UTC in summer is already the next day in Lisbon.
    final s = SessionView.fromRow(raw('x', 'g1', '2027-07-06T23:30:00Z'));
    expect(s.day, DateTime(2027, 7, 7));
    final t = SessionView.fromRow(raw('y', 'g1', '2027-07-06T23:30:00Z', slotDate: '2027-07-06'));
    expect(t.day, DateTime(2027, 7, 6));
    expect(ptRange(s), '00:30–01:15');
  });

  test('sections start with "Hoje" on the selected day, then the later days of the week', () async {
    final list = await SessionsRepository(FakeSource(rows)).week(monday);
    final today = DateTime(2026, 12, 10);
    final secs = weekSections(list, selected: today, today: today);
    expect(secs.map((s) => s.title), ['Hoje · quinta-feira', 'Sábado 12']);
    expect(secs.first.sessions.map((s) => s.id), ['a', 'b', 'c']);
    final fromTue = weekSections(list, selected: DateTime(2026, 12, 8), today: today);
    expect(fromTue.first.title, 'Terça 8');
    expect(fromTue.first.sessions, isEmpty);
  });

  test('mondayOf and weekTitle in Portuguese', () {
    expect(mondayOf(DateTime(2026, 12, 13)), DateTime(2026, 12, 7));
    expect(mondayOf(DateTime(2026, 12, 7)), DateTime(2026, 12, 7));
    expect(weekTitle(DateTime(2026, 12, 7)), '7 – 13 dezembro 2026');
    expect(weekTitle(DateTime(2026, 12, 28)), '28 dezembro 2026 – 3 janeiro 2027');
  });

  test('isNow is true only while the session runs', () {
    final s = SessionView.fromRow(raw('a', 'g1', '2026-12-10T18:15:00Z'));
    expect(s.isNow(DateTime.utc(2026, 12, 10, 18, 30)), isTrue);
    expect(s.isNow(DateTime.utc(2026, 12, 10, 19, 0)), isFalse);
  });
}
