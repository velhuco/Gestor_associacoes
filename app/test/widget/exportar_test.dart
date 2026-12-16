import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_atletas/data/exports_repository.dart';
import 'package:gestor_atletas/ui/screens/exportar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../fakes/fake_exports_source.dart';

final client = SupabaseClient('http://127.0.0.1:9', 'test-key', authOptions: const AuthClientOptions(autoRefreshToken: false));

void main() {
  late Directory dir;
  setUp(() async => dir = await Directory.systemTemp.createTemp('exp'));
  tearDown(() => dir.delete(recursive: true));

  Widget app(FakeExportsSource src, {Future<void> Function(File f)? share, VoidCallback? onSignOut}) => MaterialApp(
        home: ExportarScreen(
          client: client,
          repo: ExportsRepository(src, tempDir: () async => dir),
          share: share ?? (_) async {},
          appVersion: () async => '1.0.0',
          onSignOut: onSignOut,
        ),
      );

  testWidgets('a coach in by_group mode is offered only "Os meus grupos"', (t) async {
    await t.pumpWidget(app(FakeExportsSource()));
    await t.pumpAndSettle();
    expect(find.text('Os meus grupos'), findsOneWidget);
    expect(find.text('Todos os atletas'), findsNothing);
    await t.scrollUntilVisible(find.textContaining('Em modo por grupo'), 200);
    expect(find.textContaining('Em modo por grupo'), findsOneWidget);
  });

  testWidgets('open mode also offers all athletes, and the chosen scope is sent', (t) async {
    final src = FakeExportsSource(mode: 'open');
    File? shared;
    await t.pumpWidget(app(src, share: (f) async => shared = f));
    await t.pumpAndSettle();
    expect(find.text('Os meus grupos'), findsOneWidget);
    await t.tap(find.text('Todos os atletas'));
    await t.pumpAndSettle();
    await t.runAsync(() async {
      await t.tap(find.text('Gerar e partilhar .xlsx'));
      // Wait for the real file write to finish instead of a fixed delay: slow CI runners need longer.
      for (var i = 0; i < 100 && shared == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
    });
    await t.pumpAndSettle();
    expect(src.requested, ['all']);
    expect(shared?.path, '${dir.path}/triatlo-viseu-all-2026-12-11.xlsx');
  });

  testWidgets('a refusal is shown in Portuguese and the button comes back', (t) async {
    final src = FakeExportsSource()..fail = const ExportError('Só pode exportar os seus grupos');
    await t.pumpWidget(app(src));
    await t.pumpAndSettle();
    await t.tap(find.text('Gerar e partilhar .xlsx'));
    await t.pumpAndSettle();
    expect(find.text('Só pode exportar os seus grupos'), findsOneWidget);
    expect(find.text('A gerar…'), findsNothing);
  });

  testWidgets('progress while downloading, and the button is disabled', (t) async {
    final src = FakeExportsSource()..gate = Completer<void>()..fail = const ExportError('x');
    await t.pumpWidget(app(src));
    await t.pumpAndSettle();
    await t.tap(find.text('Gerar e partilhar .xlsx'));
    await t.pump();
    expect(find.text('A gerar…'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    await t.tap(find.text('Gerar e partilhar .xlsx'));
    await t.pump();
    expect(src.requested, ['own']);
    src.gate!.complete();
    await t.pumpAndSettle();
    expect(find.text('A gerar…'), findsNothing);
  });

  testWidgets('offline shows the no-signal message', (t) async {
    final src = FakeExportsSource()..fail = const ExportError.offline();
    await t.pumpWidget(app(src));
    await t.pumpAndSettle();
    await t.tap(find.text('Gerar e partilhar .xlsx'));
    await t.pumpAndSettle();
    expect(find.text('Sem rede. Tente de novo quando tiver ligação.'), findsOneWidget);
  });

  testWidgets('account section shows session, biometrics and version, and signs out', (t) async {
    var out = false;
    await t.pumpWidget(app(FakeExportsSource(), onSignOut: () => out = true));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Treinador A'), 100);
    expect(find.text('Treinador A'), findsOneWidget);
    expect(find.text('forte'), findsOneWidget);
    expect(find.text('1.0.0'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Terminar sessão'), 100);
    await t.ensureVisible(find.text('Terminar sessão'));
    await t.pumpAndSettle();
    await t.tap(find.text('Terminar sessão'));
    expect(out, isTrue);
  });
}
