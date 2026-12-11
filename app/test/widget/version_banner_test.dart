import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_atletas/ui/home.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Widget app(Future<AppUpdate?> Function() check, {Future<bool> Function(Uri)? launcher}) => MaterialApp(
        home: Scaffold(body: Column(children: [VersionBanner(key: UniqueKey(), check: check, launcher: launcher), const Expanded(child: Text('corpo'))])),
      );

  testWidgets('a newer latest_app_version shows "Nova versão disponível" with the link', (t) async {
    Uri? opened;
    final src = _Src({'latest_app_version': '1.2.0', 'apk_url': 'https://example.org/gestor-1.2.0.apk'}, '1.0.0');
    await t.pumpWidget(app(() => checkForUpdate(src), launcher: (u) async {
      opened = u;
      return true;
    }));
    await t.pumpAndSettle();
    expect(find.text('Nova versão disponível'), findsOneWidget);
    expect(find.text('Versão 1.2.0 (tem a 1.0.0)'), findsOneWidget);
    await t.tap(find.text('Descarregar'));
    await t.pumpAndSettle();
    expect(opened, Uri.parse('https://example.org/gestor-1.2.0.apk'));
  });

  testWidgets('hidden when the same version, and can be dismissed', (t) async {
    await t.pumpWidget(app(() => checkForUpdate(_Src({'latest_app_version': '1.0.0', 'apk_url': 'https://x.org/a.apk'}, '1.0.0'))));
    await t.pumpAndSettle();
    expect(find.text('Nova versão disponível'), findsNothing);

    await t.pumpWidget(app(() => checkForUpdate(_Src({'latest_app_version': '2.0.0', 'apk_url': 'https://x.org/a.apk'}, '1.0.0'))));
    await t.pumpAndSettle();
    await t.tap(find.text('Agora não'));
    await t.pumpAndSettle();
    expect(find.text('Nova versão disponível'), findsNothing);
  });
}

class _Src implements VersionSource {
  _Src(this.config, this.current);
  final Map<String, String> config;
  final String current;
  @override
  Future<Map<String, String>> appConfig() async => config;
  @override
  Future<String> currentVersion() async => current;
}
