import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Athlete PDF report. Placeholder until sprint A12.
class RelatorioScreen extends StatelessWidget {
  const RelatorioScreen({super.key, required this.athleteId, required this.name, required this.client});
  final String athleteId;
  final String name;
  final SupabaseClient client;

  @override
  Widget build(BuildContext context) =>
      Scaffold(appBar: AppBar(title: const Text('Relatório do atleta')), body: const Center(child: Text('Disponível em breve')));
}
