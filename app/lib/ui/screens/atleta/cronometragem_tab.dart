import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// "Cronometragem" tab of the athlete record. Placeholder until sprint A9.
class CronometragemTab extends StatelessWidget {
  const CronometragemTab({super.key, required this.athleteId, required this.client});
  final String athleteId;
  final SupabaseClient client;

  @override
  Widget build(BuildContext context) => const Center(child: Text('Cronometragem: em construção (A9)'));
}
