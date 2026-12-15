import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gestor_atletas/ui/theme.dart';

double _lum(Color c) {
  double ch(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double contrast(Color a, Color b) {
  final (x, y) = (_lum(a), _lum(b));
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

Color labelColor(WidgetTester t, String text) {
  final rich = t.widget<RichText>(find.descendant(of: find.widgetWithText(Tab, text), matching: find.byType(RichText)));
  return rich.text.style!.color!;
}

void main() {
  // A coach could not find "Biométricos": the unselected tabs were dark green on the dark green bar.
  testWidgets('athlete tabs are readable on the app bar, selected or not', (t) async {
    await t.pumpWidget(MaterialApp(
      theme: appTheme(),
      home: DefaultTabController(length: 3, child: Scaffold(appBar: AppBar(
        title: const Text('Atleta'),
        bottom: const TabBar(tabs: [Tab(text: 'Ficha'), Tab(text: 'Assiduidade'), Tab(text: 'Biométricos')]),
      ))),
    ));
    final bar = appTheme().appBarTheme.backgroundColor!;
    expect(contrast(labelColor(t, 'Ficha'), bar), greaterThanOrEqualTo(4.5), reason: 'selected tab');
    expect(contrast(labelColor(t, 'Biométricos'), bar), greaterThanOrEqualTo(4.5), reason: 'unselected tab');
  });
}
