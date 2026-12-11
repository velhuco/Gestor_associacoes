import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Athletes tab: the list, opening AtletaScreen. Placeholder until sprint A6.
class AtletasScreen extends StatelessWidget {
  const AtletasScreen({super.key, required this.client});
  final SupabaseClient client;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Atletas')),
        body: const Center(child: Text('Atletas: em construção (A6)')),
      );
}
