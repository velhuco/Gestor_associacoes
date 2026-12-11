import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// "Assiduidade" tab of the athlete record. Placeholder until sprint A7.
class AssiduidadeTab extends StatelessWidget {
  const AssiduidadeTab({super.key, required this.athleteId, required this.client});
  final String athleteId;
  final SupabaseClient client;

  @override
  Widget build(BuildContext context) => const Center(child: Text('Assiduidade: em construção (A7)'));
}
