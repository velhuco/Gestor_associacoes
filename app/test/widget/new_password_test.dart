import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gestor_atletas/ui/screens/new_password.dart';

void main() {
  Future<List<String>> pump(WidgetTester t, String a, String b) async {
    final saved = <String>[];
    await t.pumpWidget(MaterialApp(home: NewPasswordScreen(onSave: (p) async => saved.add(p))));
    await t.enterText(find.widgetWithText(TextField, 'Nova palavra-passe'), a);
    await t.enterText(find.widgetWithText(TextField, 'Repetir palavra-passe'), b);
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();
    return saved;
  }

  testWidgets('fewer than 10 characters shows "Mínimo 10 caracteres"', (t) async {
    expect(await pump(t, 'curta123', 'curta123'), isEmpty);
    expect(find.text('Mínimo 10 caracteres'), findsOneWidget);
  });

  testWidgets('a different repeat shows "As palavras-passe não coincidem"', (t) async {
    expect(await pump(t, 'umaboapalavra1', 'umaboapalavra2'), isEmpty);
    expect(find.text('As palavras-passe não coincidem'), findsOneWidget);
  });

  testWidgets('a valid new password is saved', (t) async {
    expect(await pump(t, 'umaboapalavra1', 'umaboapalavra1'), ['umaboapalavra1']);
  });
}
