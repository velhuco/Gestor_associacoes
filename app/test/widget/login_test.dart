import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gestor_atletas/auth/auth_repository.dart';
import 'package:gestor_atletas/ui/screens/login.dart';

void main() {
  testWidgets('shows the message it was given and a wrong-password error', (t) async {
    await t.pumpWidget(MaterialApp(
      home: LoginScreen(
        clubName: 'Triatlo Viseu',
        message: 'A sua sessão terminou. Entre de novo.',
        onSignIn: (e, p) async => throw const WrongCredentials(),
      ),
    ));
    expect(find.text('A sua sessão terminou. Entre de novo.'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, 'Email'), 'a@b.pt');
    await t.enterText(find.widgetWithText(TextField, 'Palavra-passe'), 'x');
    await t.tap(find.text('Entrar'));
    await t.pumpAndSettle();
    expect(find.text('Email ou palavra-passe errados'), findsOneWidget);
  });
}
