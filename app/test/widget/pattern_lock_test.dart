import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gestor_atletas/ui/screens/lock.dart';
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
}
