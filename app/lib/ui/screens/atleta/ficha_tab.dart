import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// "Ficha e contactos" tab of the athlete record. Placeholder until sprint A7.
class FichaTab extends StatelessWidget {
  const FichaTab({super.key, required this.athleteId, required this.client});
  final String athleteId;
  final SupabaseClient client;

  @override
  Widget build(BuildContext context) => const Center(child: Text('Ficha e contactos: em construção (A7)'));
}
