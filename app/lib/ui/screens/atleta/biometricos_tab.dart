import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// "Dados biométricos" tab of the athlete record. Placeholder until sprint A8.
class BiometricosTab extends StatelessWidget {
  const BiometricosTab({super.key, required this.athleteId, required this.client});
  final String athleteId;
  final SupabaseClient client;

  @override
  Widget build(BuildContext context) => const Center(child: Text('Dados biométricos: em construção (A8)'));
}
