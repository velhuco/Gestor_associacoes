import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gestor_atletas/auth/auth_repository.dart';
import 'package:gestor_atletas/auth/lock_controller.dart';
import 'package:gestor_atletas/ui/screens/lock.dart';
import 'package:gestor_atletas/ui/screens/totp_setup.dart';
import 'package:gestor_atletas/ui/screens/pattern_setup.dart';

/// Draws through the dots (0–8 by row) of the pattern grid.
Future<void> draw(WidgetTester t, List<int> dots) async {
  final pad = find.byKey(const Key('pattern-pad'));
  final box = t.getRect(pad);
  Offset at(int d) => box.topLeft + Offset((d % 3 + 0.5) * box.width / 3, (d ~/ 3 + 0.5) * box.height / 3);
  final g = await t.startGesture(at(dots.first));
  for (final d in dots.skip(1)) {
    await g.moveTo(at(d));
    await t.pump();
  }
  await g.up();
  await t.pumpAndSettle();
}

void main() {
  testWidgets('setup asks twice, refuses a short pattern and a mismatch, then saves', (t) async {
    List<int>? saved;
    await t.pumpWidget(MaterialApp(home: PatternSetupScreen(onSave: (d) async => saved = d, onCancel: () {})));
    await draw(t, [0, 1, 2]);
    expect(find.text('Ligue pelo menos 5 pontos.'), findsOneWidget);
    await draw(t, [0, 1, 2, 5, 8]);
    expect(find.text('Desenhe o mesmo padrão outra vez'), findsOneWidget);
    await draw(t, [0, 3, 6, 7, 8]);
    expect(find.text('Os padrões não coincidem. Desenhe de novo.'), findsOneWidget);
    expect(saved, isNull);
    await draw(t, [6, 4, 2, 5, 8]); // the line from 6 to 2 passes over 4, already joined
    await draw(t, [6, 4, 2, 5, 8]);
    expect(saved, [6, 4, 2, 5, 8]);
  });

  testWidgets('a line across a dot joins it', (t) async {
    List<int>? saved;
    await t.pumpWidget(MaterialApp(home: PatternSetupScreen(onSave: (d) async => saved = d, onCancel: () {})));
    await draw(t, [0, 2, 8, 6]);
    await draw(t, [0, 2, 8, 6]);
    expect(saved, [0, 1, 2, 5, 8, 7, 6]);
  });

  testWidgets('lock screen on a pattern phone: no biometric prompt, wrong pattern shows tries left', (t) async {
    var prompts = 0;
    final tried = <List<int>>[];
    await t.pumpWidget(MaterialApp(
      home: LockScreen(
        clubName: 'Triatlo Viseu',
        onUnlock: () async => prompts++,
        onSignOut: () {},
        onPattern: (d) async {
          tried.add(d);
          return false;
        },
        patternTriesLeft: () async => 3,
      ),
    ));
    await t.pumpAndSettle();
    expect(prompts, 0);
    expect(find.text('Desbloquear'), findsNothing);
    await draw(t, [0, 1, 2, 5]);
    expect(tried, [[0, 1, 2, 5]]);
    expect(find.text('Padrão errado. Restam 3 tentativas.'), findsOneWidget);
    expect(find.text('Esqueci-me do padrão: entrar com email e palavra-passe'), findsOneWidget);
  });

  testWidgets('lock screen on a biometric phone opens the prompt by itself', (t) async {
    var prompts = 0;
    await t.pumpWidget(MaterialApp(home: LockScreen(clubName: 'Triatlo Viseu', onUnlock: () async => prompts++, onSignOut: () {})));
    await t.pumpAndSettle();
    expect(prompts, 1);
    expect(find.byKey(const Key('pattern-pad')), findsNothing);
  });

  testWidgets('online with an Authenticator entry: asks for the code, not the pattern', (t) async {
    final codes = <String>[];
    var outcome = CodeOutcome.wrong;
    await t.pumpWidget(MaterialApp(
      home: LockScreen(
        clubName: 'Triatlo Viseu',
        onUnlock: () async {},
        onSignOut: () {},
        onPattern: (d) async => false,
        patternTriesLeft: () async => 4,
        useCode: () async => true,
        onCode: (c) async {
          codes.add(c);
          return outcome;
        },
      ),
    ));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('pattern-pad')), findsNothing);
    expect(find.text('Escreva o código de 6 dígitos da app autenticadora.'), findsOneWidget);
    await t.enterText(find.byKey(const Key('unlock-code')), '123 456');
    await t.tap(find.text('Confirmar'));
    await t.pumpAndSettle();
    expect(codes, ['123456']);
    expect(find.text('Código errado. Restam 4 tentativas.'), findsOneWidget);

    // The connection drops while checking: the pattern takes over.
    outcome = CodeOutcome.offline;
    await t.enterText(find.byKey(const Key('unlock-code')), '654321');
    await t.tap(find.text('Confirmar'));
    await t.pumpAndSettle();
    expect(find.text('Sem ligação: use o padrão.'), findsOneWidget);
    expect(find.byKey(const Key('pattern-pad')), findsOneWidget);
  });

  testWidgets('offline: the pattern, not the code', (t) async {
    await t.pumpWidget(MaterialApp(
      home: LockScreen(
        clubName: 'Triatlo Viseu',
        onUnlock: () async {},
        onSignOut: () {},
        onPattern: (d) async => false,
        useCode: () async => false,
        onCode: (c) async => CodeOutcome.ok,
      ),
    ));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('unlock-code')), findsNothing);
    expect(find.byKey(const Key('pattern-pad')), findsOneWidget);
    expect(find.text('Sem internet: desenhe o padrão para desbloquear.'), findsOneWidget);
  });

  testWidgets('Authenticator setup shows the key and checks a code', (t) async {
    final verified = <String>[];
    var right = false;
    await t.pumpWidget(MaterialApp(
      home: TotpSetupScreen(
        enrol: () async => const TotpEnrolment(factorId: 'f1', secret: 'ABCDEF', uri: 'otpauth://totp/x?secret=ABCDEF'),
        verify: (id, code) async {
          verified.add('$id:$code');
          return right;
        },
        openLink: (u) async => false,
        onCancel: () {},
      ),
    ));
    await t.pumpAndSettle();
    expect(find.text('ABCDEF'), findsOneWidget);
    await t.tap(find.text('Abrir na app autenticadora'));
    await t.pumpAndSettle();
    expect(find.textContaining('Não foi encontrada uma app autenticadora'), findsOneWidget);
    await t.enterText(find.byType(TextField), '111111');
    await t.tap(find.text('Confirmar'));
    await t.pumpAndSettle();
    expect(find.text('Código errado. Confirme a hora do telemóvel e tente de novo.'), findsOneWidget);
    right = true;
    await t.enterText(find.byType(TextField), '222222');
    await t.tap(find.text('Confirmar'));
    await t.pumpAndSettle();
    expect(verified, ['f1:111111', 'f1:222222']);
  });
}
