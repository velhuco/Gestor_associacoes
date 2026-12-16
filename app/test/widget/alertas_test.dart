import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_atletas/data/alerts_repository.dart';
import 'package:gestor_atletas/ui/screens/alertas.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../fakes/fake_alerts_source.dart';

final client = SupabaseClient('http://127.0.0.1:9', 'test-key', authOptions: const AuthClientOptions(autoRefreshToken: false));
DateTime _now() => DateTime.utc(2026, 12, 11, 10);

void main() {
  final rows = [
    alertRow('a7', 'Atleta Exemplo 7', 'licence', '2026-12-31'),
    alertRow('a3', 'Atleta Exemplo 3', 'medical', '2026-11-30'),
    alertRow('a2', 'Atleta Exemplo 2', 'medical', '2027-01-09'),
    alertRow('a11', 'Atleta Exemplo 11', 'licence', '2026-12-01'),
    alertRow('x', 'Outro Grupo', 'licence', '2026-12-01', groupId: 'g2'),
  ];

  Widget app(FakeAlertsSource src, {void Function(String id, String name)? onOpen}) => MaterialApp(
        home: AlertasScreen(client: client, repo: AlertsRepository(src), now: _now, onOpenAthlete: onOpen),
      );

  double y(WidgetTester t, String text) => t.getTopLeft(find.text(text)).dy;

  testWidgets('grouped "Expirados" then "A expirar (30 dias)", oldest first, with dates and days', (t) async {
    await t.pumpWidget(app(FakeAlertsSource(rows)));
    await t.pumpAndSettle();

    expect(find.text('Expirados'), findsOneWidget);
    expect(find.text('A expirar (30 dias)'), findsOneWidget);
    expect(y(t, 'Expirados'), lessThan(y(t, 'Atleta Exemplo 3')));
    expect(y(t, 'Atleta Exemplo 3'), lessThan(y(t, 'Atleta Exemplo 11')));
    expect(y(t, 'Atleta Exemplo 11'), lessThan(y(t, 'A expirar (30 dias)')));
    expect(y(t, 'A expirar (30 dias)'), lessThan(y(t, 'Atleta Exemplo 7')));
    expect(y(t, 'Atleta Exemplo 7'), lessThan(y(t, 'Atleta Exemplo 2')));
    expect(find.text('Exame médico · 30/11/2026'), findsOneWidget);
    expect(find.text('há 11 dias'), findsOneWidget);
    expect(find.text('Licença FTP · 31/12/2026'), findsOneWidget);
    expect(find.text('20 dias'), findsOneWidget);
    expect(find.text('Outro Grupo'), findsNothing, reason: 'only my groups');
    expect(find.text('Todos (4)'), findsOneWidget);
  });

  testWidgets('filter chips show only expired or only expiring', (t) async {
    await t.pumpWidget(app(FakeAlertsSource(rows)));
    await t.pumpAndSettle();
    await t.tap(find.text('≤30 dias (2)'));
    await t.pumpAndSettle();
    expect(find.text('Atleta Exemplo 3'), findsNothing);
    expect(find.text('Atleta Exemplo 7'), findsOneWidget);
    await t.tap(find.text('Expirados (2)'));
    await t.pumpAndSettle();
    expect(find.text('Atleta Exemplo 3'), findsOneWidget);
    expect(find.text('Atleta Exemplo 7'), findsNothing);
  });

  testWidgets('tapping a row opens that athlete', (t) async {
    String? opened;
    await t.pumpWidget(app(FakeAlertsSource(rows), onOpen: (id, name) => opened = '$id $name'));
    await t.pumpAndSettle();
    await t.tap(find.text('Atleta Exemplo 7'));
    await t.pumpAndSettle();
    expect(opened, 'a7 Atleta Exemplo 7');
  });

  testWidgets('empty state', (t) async {
    await t.pumpWidget(app(FakeAlertsSource([])));
    await t.pumpAndSettle();
    expect(find.text('Sem licenças nem exames médicos a expirar nos próximos 30 dias.'), findsOneWidget);
  });

  testWidgets('error with retry', (t) async {
    final src = FakeAlertsSource(rows)..fail = Exception('offline');
    await t.pumpWidget(app(src));
    await t.pumpAndSettle();
    expect(find.text('Não foi possível carregar os alertas.'), findsOneWidget);
    src.fail = null;
    await t.tap(find.text('Tentar de novo'));
    await t.pumpAndSettle();
    expect(find.text('Atleta Exemplo 7'), findsOneWidget);
  });
}
