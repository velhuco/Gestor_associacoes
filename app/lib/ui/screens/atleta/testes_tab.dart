import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// "Testes" tab of the athlete record. Placeholder until sprint A9.
class TestesTab extends StatelessWidget {
  const TestesTab({super.key, required this.athleteId, required this.client});
  final String athleteId;
  final SupabaseClient client;

  @override
  Widget build(BuildContext context) => const Center(child: Text('Testes: em construção (A9)'));
}
