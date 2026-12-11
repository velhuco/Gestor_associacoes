import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_atletas/data/alerts_repository.dart';

import '../fakes/fake_alerts_source.dart';

void main() {
  final today = DateTime(2026, 12, 11);

  test('days label: overdue, today, singular and plural', () {
    expect(alertDaysLabel(-11), 'há 11 dias');
    expect(alertDaysLabel(-1), 'há 1 dia');
    expect(alertDaysLabel(0), 'hoje');
    expect(alertDaysLabel(1), '1 dia');
    expect(alertDaysLabel(20), '20 dias');
  });

  test('a row reads kind label, date and days left against the Lisbon date', () {
    final a = AlertItem.fromRow(alertRow('a1', 'Ana Silva', 'licence', '2026-12-31'));
    expect(a.kind, AlertKind.licence);
    expect(a.kind.label, 'Licença FTP');
    expect(AlertKind.medical.label, 'Exame médico');
    expect(a.daysLeft(today), 20);
    expect(a.daysLeft(DateTime(2027, 1, 2)), -2);
  });

  test('grouping: expired then expiring, each by date then name; expiring today is not expired', () {
    final items = [
      for (final r in [
        alertRow('a7', 'Atleta 7', 'licence', '2026-12-31'),
        alertRow('a3', 'Atleta 3', 'medical', '2026-11-30'),
        alertRow('a2', 'Bruno', 'medical', '2027-01-09'),
        alertRow('a1', 'Atleta 11', 'licence', '2026-12-01'),
        alertRow('a9', 'Hoje', 'medical', '2026-12-11'),
        alertRow('a8', 'Ana', 'medical', '2027-01-09'),
      ])
        AlertItem.fromRow(r),
    ];
    final s = groupAlerts(items, today);
    expect(s.expired.map((a) => a.athleteName), ['Atleta 3', 'Atleta 11']);
    expect(s.expiring.map((a) => a.athleteName), ['Hoje', 'Atleta 7', 'Ana', 'Bruno']);
    expect(s.total, 6);
  });

  test('a coach sees only their groups; someone with no groups sees all', () async {
    final rows = [
      alertRow('a1', 'Mine', 'licence', '2026-12-20', groupId: 'g1'),
      alertRow('a2', 'Other', 'licence', '2026-12-20', groupId: 'g2'),
    ];
    final mine = await AlertsRepository(FakeAlertsSource(rows)).load(today);
    expect(mine.expiring.map((a) => a.athleteName), ['Mine']);
    final all = await AlertsRepository(FakeAlertsSource(rows, mine: {})).load(today);
    expect(all.expiring.map((a) => a.athleteName), ['Mine', 'Other']);
  });
}
