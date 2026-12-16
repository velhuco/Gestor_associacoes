import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:gestor_atletas/data/athletes_repository.dart';
import 'package:gestor_atletas/ui/screens/atleta/assiduidade_tab.dart';
import 'package:gestor_atletas/ui/screens/atleta/atleta_screen.dart';
import 'package:gestor_atletas/ui/screens/atleta/ficha_tab.dart';
import 'package:gestor_atletas/ui/screens/atletas.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../support/fake_athletes_source.dart';

final client = SupabaseClient('http://127.0.0.1:9', 'test-key', authOptions: const AuthClientOptions(autoRefreshToken: false));
const longFirst = 'Maria do Carmo';
const longLast = 'Albuquerque Figueiredo Sá';

Future<FakeAthletesSource> openList(WidgetTester t, FakeAthletesSource src, {Size size = const Size(400, 900), bool realGlyphWidths = false}) async {
  await t.binding.setSurfaceSize(size);
  addTearDown(() => t.binding.setSurfaceSize(null));
  Widget app = MaterialApp(home: AtletasScreen(client: client, repo: AthletesRepository(src)));
  // The test font draws every glyph 1 em wide, about twice the average of a phone font (Roboto ≈ 0.5 em),
  // so a 40-character name would need three lines here and two on a phone. Half-size text gives the phone's line breaks.
  if (realGlyphWidths) app = MediaQuery(data: const MediaQueryData(size: Size(360, 800), textScaler: TextScaler.linear(0.5)), child: app);
  await t.pumpWidget(app);
  await t.pumpAndSettle();
  return src;
}

Future<void> openFicha(WidgetTester t, FakeAthletesSource src, String id, {List<Uri>? launched}) async {
  await t.binding.setSurfaceSize(const Size(400, 1600));
  addTearDown(() => t.binding.setSurfaceSize(null));
  await t.pumpWidget(MaterialApp(
    home: Scaffold(
      body: FichaTab(
        athleteId: id,
        client: client,
        repo: AthletesRepository(src),
        launcher: (u) async {
          launched?.add(u);
          return true;
        },
      ),
    ),
  ));
  await t.pumpAndSettle();
}

void main() {
  group('Atletas list', () {
    testWidgets('"joao" finds "João"', (t) async {
      await openList(t, FakeAthletesSource(rows: [athleteRow('a1', 'João', 'Simões'), athleteRow('a2', 'Ana', 'Lopes')]));
      expect(find.text('João Simões'), findsOneWidget);
      expect(find.text('Ana Lopes'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'joao');
      await t.pumpAndSettle();
      expect(find.text('João Simões'), findsOneWidget);
      expect(find.text('Ana Lopes'), findsNothing);
    });

    testWidgets('⚠ only on athletes in v_expiry_alerts, with the reason', (t) async {
      await openList(t, FakeAthletesSource(rows: [athleteRow('a1', 'João', 'Simões'), athleteRow('a2', 'Ana', 'Lopes')], alertRows: [
        {'athlete_id': 'a2', 'group_id': 'g1', 'athlete_name': 'Ana Lopes', 'kind': 'medical', 'expiry_date': '2020-01-01', 'state': 'expired'},
      ]));
      expect(find.byKey(const Key('alert-a2')), findsOneWidget);
      expect(find.byKey(const Key('alert-a1')), findsNothing);
      expect(find.text('⚠'), findsOneWidget);
      expect(find.textContaining('exame médico expirado'), findsOneWidget);
    });

    testWidgets('group filter', (t) async {
      await openList(t, FakeAthletesSource(rows: [athleteRow('a1', 'João', 'Simões'), athleteRow('a2', 'Ana', 'Lopes', group: 'g2')]));
      await t.ensureVisible(find.widgetWithText(ChoiceChip, 'Formação Avançada'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(ChoiceChip, 'Formação Avançada'));
      await t.pumpAndSettle();
      expect(find.text('João Simões'), findsNothing);
      expect(find.text('Ana Lopes'), findsOneWidget);
      await t.ensureVisible(find.widgetWithText(ChoiceChip, 'Todos'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(ChoiceChip, 'Todos'));
      await t.pumpAndSettle();
      expect(find.text('João Simões'), findsOneWidget);
    });

    testWidgets('a 40-character name wraps to two lines and the status chip stays visible at 360 width', (t) async {
      expect('$longFirst $longLast'.length, 40);
      await openList(
        t,
        FakeAthletesSource(rows: [athleteRow('a1', longFirst, longLast, status: 'injured'), athleteRow('a2', 'Ana', 'Lopes')], alertRows: [
          {'athlete_id': 'a1', 'group_id': 'g1', 'athlete_name': '', 'kind': 'licence', 'expiry_date': '2020-01-01', 'state': 'expired'},
        ]),
        size: const Size(360, 800),
        realGlyphWidths: true,
      );
      final name = find.text('$longFirst $longLast');
      final oneLine = t.getSize(find.text('Ana Lopes')).height;
      final para = t.renderObject<RenderParagraph>(name);
      expect(para.didExceedMaxLines, isFalse, reason: 'the name must not be clipped');
      expect(t.getSize(name).height, closeTo(oneLine * 2, 1), reason: 'two lines');
      final chip = find.text('Lesionado');
      expect(chip, findsOneWidget);
      final r = t.getRect(chip);
      expect(r.right, lessThanOrEqualTo(360));
      expect(r.left, greaterThan(t.getRect(name).right - 1), reason: 'chip beside the name, not over it');
      expect(t.takeException(), isNull);
    });

    testWidgets('tapping an athlete opens the record', (t) async {
      await openList(t, FakeAthletesSource(rows: [athleteRow('a1', 'João', 'Simões')]));
      await t.tap(find.text('João Simões'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      final screen = t.widget<AtletaScreen>(find.byType(AtletaScreen));
      expect(screen.athleteId, 'a1');
      expect(screen.name, 'João Simões');
    });

    testWidgets('+ Novo atleta proposes the group from the birth date and creates', (t) async {
      final src = await openList(t, FakeAthletesSource(), size: const Size(400, 1200));
      await t.tap(find.text('+ Novo atleta'));
      await t.pumpAndSettle();
      await t.enterText(find.widgetWithText(TextFormField, 'Nome'), 'Inês');
      await t.enterText(find.widgetWithText(TextFormField, 'Apelido'), 'Matos');
      await t.enterText(find.widgetWithText(TextFormField, 'Data de nascimento (dd/mm/aaaa)'), '01/06/${DateTime.now().year - 12}');
      await t.pumpAndSettle();
      expect(find.text('Grupo proposto pela idade: Formação'), findsOneWidget);
      await t.tap(find.text('Criar atleta'));
      await t.pumpAndSettle();
      expect(src.inserted.single['first_name'], 'Inês');
      expect(src.inserted.single['group_id'], 'g1');
    });
  });

  group('Ficha e contactos', () {
    Map<String, dynamic> joao({String group = 'g1'}) => athleteRow('a1', 'João', 'Simões',
        group: group, phone: '912 345 678', guardianName: 'Maria Simões', guardianPhone: '913 000 111', emergencyPhone: '914 222 333', ftp: 'L-4521');

    testWidgets('own group: details, private rows and Editar', (t) async {
      await openFicha(t, FakeAthletesSource(rows: [joao()], private: {'a1': {'nif': '123456789', 'address': 'Rua Direita 1'}}), 'a1');
      expect(find.text('L-4521'), findsOneWidget);
      expect(find.text('Maria Simões'), findsOneWidget);
      expect(find.text('NIF'), findsOneWidget);
      expect(find.text('123456789'), findsOneWidget);
      expect(find.text('Morada'), findsOneWidget);
      expect(find.text('Editar'), findsOneWidget);
    });

    testWidgets('by_group: another group\'s athlete is read-only, without NIF or address', (t) async {
      await openFicha(
        t,
        FakeAthletesSource(mode: 'by_group', mine: {'g1'}, rows: [joao(group: 'g2')], private: {'a1': {'nif': '123456789', 'address': 'Rua Direita 1'}}),
        'a1',
      );
      expect(find.text('Maria Simões'), findsOneWidget, reason: 'guardian contact is safety data, visible to every coach');
      expect(find.text('Editar'), findsNothing);
      expect(find.text('NIF'), findsNothing);
      expect(find.text('Morada'), findsNothing);
      expect(find.text('123456789'), findsNothing);
    });

    testWidgets('tapping the guardian phone calls launchUrl with tel:', (t) async {
      final launched = <Uri>[];
      await openFicha(t, FakeAthletesSource(rows: [joao()]), 'a1', launched: launched);
      await t.tap(find.text('913 000 111'));
      await t.pump();
      expect(launched, [Uri(scheme: 'tel', path: '913000111')]);
    });

    testWidgets('medical notes appear only after "Ver notas médicas"', (t) async {
      final src = FakeAthletesSource(rows: [joao()], medical: {'a1': 'Asma ligeira'});
      await openFicha(t, src, 'a1');
      expect(find.text('Asma ligeira'), findsNothing);
      expect(src.medicalReads, isEmpty);
      await t.tap(find.text('Ver notas médicas'));
      await t.pumpAndSettle();
      expect(find.text('Asma ligeira'), findsOneWidget);
      expect(src.medicalReads, ['a1']);
    });

    testWidgets('Editar saves; a stale record shows the reload message', (t) async {
      final src = FakeAthletesSource(rows: [joao()]);
      await openFicha(t, src, 'a1');
      await t.tap(find.text('Editar'));
      await t.pumpAndSettle();
      await t.enterText(find.widgetWithText(TextFormField, 'Contacto principal'), '919999999');
      // someone else saves in the meantime
      src.rows.single['updated_at'] = '2026-12-11T12:00:00Z';
      await t.tap(find.text('Guardar'));
      await t.pumpAndSettle();
      expect(find.text('Esta ficha foi alterada por outra pessoa. Recarregue.'), findsOneWidget);
      expect(src.rows.single['phone'], '912 345 678');
    });

    testWidgets('Editar saves the change', (t) async {
      final src = FakeAthletesSource(rows: [joao()]);
      await openFicha(t, src, 'a1');
      await t.tap(find.text('Editar'));
      await t.pumpAndSettle();
      await t.enterText(find.widgetWithText(TextFormField, 'Contacto principal'), '919999999');
      await t.tap(find.text('Guardar'));
      await t.pumpAndSettle();
      expect(src.rows.single['phone'], '919999999');
      expect(find.text('919999999'), findsOneWidget, reason: 'back on the record, reloaded');
    });
  });

  testWidgets('Assiduidade lists marks with dd/mm/aaaa, group, sport and code, and the rate', (t) async {
    final src = FakeAthletesSource(attendanceRows: [
      {'athlete_id': 'a1', 'status': 'present', 'sessions': {'starts_at': '2026-12-10T19:00:00Z', 'slot_date': '2026-12-10', 'segment': 'natacao', 'cancelled': false, 'groups': {'name': 'Formação'}}},
      {'athlete_id': 'a1', 'status': 'absent', 'sessions': {'starts_at': '2026-12-07T19:00:00Z', 'slot_date': '2026-12-07', 'segment': 'corrida', 'cancelled': false, 'groups': {'name': 'Formação'}}},
      {'athlete_id': 'a1', 'status': 'race', 'sessions': {'starts_at': '2026-12-06T10:00:00Z', 'slot_date': null, 'segment': null, 'cancelled': false, 'groups': {'name': 'Formação'}}},
      {'athlete_id': 'a1', 'status': 'excused', 'sessions': {'starts_at': '2026-12-03T19:00:00Z', 'slot_date': '2026-12-03', 'segment': 'ciclismo', 'cancelled': false, 'groups': {'name': 'Formação'}}},
    ]);
    await t.pumpWidget(MaterialApp(home: Scaffold(body: AssiduidadeTab(athleteId: 'a1', client: client, repo: AthletesRepository(src)))));
    await t.pumpAndSettle();
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('10/12/2026'), findsOneWidget);
    expect(find.text('Formação · Natação'), findsOneWidget);
    expect(find.text('Pr'), findsWidgets);
    expect(find.text('Presente 1 · Falta 1 · Justificada 1 · Prova 1'), findsOneWidget);
  });
}
