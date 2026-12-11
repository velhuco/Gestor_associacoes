import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gestor_atletas/config/club_store.dart';
import 'package:gestor_atletas/ui/screens/setup.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('an invalid code shows "Código inválido" and saves nothing', (t) async {
    ClubConfig? saved;
    await t.pumpWidget(MaterialApp(home: SetupScreen(onConfigured: (c) => saved = c)));
    await t.enterText(find.byType(TextField), 'GA1.not-base64');
    await t.tap(find.text('Continuar'));
    await t.pumpAndSettle();
    expect(find.text('Código inválido'), findsOneWidget);
    expect(saved, isNull);
    expect(await ClubStore.load(), isNull);
  });

  testWidgets('a valid code is saved and reported', (t) async {
    ClubConfig? saved;
    await t.pumpWidget(MaterialApp(home: SetupScreen(onConfigured: (c) => saved = c)));
    // {"u":"https://x.supabase.co","k":"pk","n":"Clube"}
    await t.enterText(find.byType(TextField), 'GA1.eyJ1IjoiaHR0cHM6Ly94LnN1cGFiYXNlLmNvIiwiayI6InBrIiwibiI6IkNsdWJlIn0');
    await t.tap(find.text('Continuar'));
    await t.pumpAndSettle();
    expect(saved?.name, 'Clube');
    expect((await ClubStore.load())?.url, 'https://x.supabase.co');
  });
}
