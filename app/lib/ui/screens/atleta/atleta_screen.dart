import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../relatorio.dart';
import 'assiduidade_tab.dart';
import 'biometricos_tab.dart';
import 'cronometragem_tab.dart';
import 'ficha_tab.dart';
import 'performance_tab.dart';
import 'testes_tab.dart';

/// Athlete record: one tab per area. Each tab lives in its own file and loads its own data.
class AtletaScreen extends StatelessWidget {
  const AtletaScreen({super.key, required this.athleteId, required this.name, required this.client});
  final String athleteId;
  final String name;
  final SupabaseClient client;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 6,
      child: Scaffold(
        appBar: AppBar(
          title: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis),
          actions: [
            IconButton(
              tooltip: 'Relatório',
              icon: const Icon(Icons.picture_as_pdf),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => RelatorioScreen(athleteId: athleteId, name: name, client: client)),
              ),
            ),
          ],
          bottom: const TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [
            Tab(text: 'Ficha'),
            Tab(text: 'Assiduidade'),
            Tab(text: 'Biométricos'),
            Tab(text: 'Cronometragem'),
            Tab(text: 'Testes'),
            Tab(text: 'Performance'),
          ]),
        ),
        body: TabBarView(children: [
          FichaTab(athleteId: athleteId, client: client),
          AssiduidadeTab(athleteId: athleteId, client: client),
          BiometricosTab(athleteId: athleteId, client: client),
          CronometragemTab(athleteId: athleteId, client: client),
          TestesTab(athleteId: athleteId, client: client),
          PerformanceTab(athleteId: athleteId, name: name, client: client),
        ]),
      ),
    );
  }
}
