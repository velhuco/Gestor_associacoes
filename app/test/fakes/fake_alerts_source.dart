import 'package:gestor_atletas/data/alerts_repository.dart';

Map<String, dynamic> alertRow(String athleteId, String name, String kind, String expiry, {String groupId = 'g1'}) =>
    {'athlete_id': athleteId, 'group_id': groupId, 'athlete_name': name, 'kind': kind, 'expiry_date': expiry};

/// In-memory [AlertsSource] for unit and widget tests.
class FakeAlertsSource implements AlertsSource {
  FakeAlertsSource(this.rows, {this.mine = const {'g1'}});
  List<Map<String, dynamic>> rows;
  Set<String> mine;
  Exception? fail;
  int calls = 0;

  @override
  Future<List<Map<String, dynamic>>> alerts() async {
    calls++;
    if (fail != null) throw fail!;
    return rows;
  }

  @override
  Future<Set<String>> myGroupIds() async => mine;
}
