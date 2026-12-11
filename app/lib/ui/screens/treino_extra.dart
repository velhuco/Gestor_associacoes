import 'package:material_ui/material_ui.dart';

import '../../data/attendance_repository.dart';
import '../../data/sessions_repository.dart';
import '../../util/lisbon_time.dart';
import '../../util/pt_format.dart';

/// [hour]:[minute] on [day] in Lisbon, as a UTC instant.
DateTime lisbonWallToUtc(DateTime day, int hour, int minute) {
  final guess = DateTime.utc(day.year, day.month, day.day, hour, minute);
  return guess.subtract(lisbonOffset(guess));
}

const _segments = ['natacao', 'ciclismo', 'corrida', 'transicoes', 'outro'];

/// A session outside the timetable (extra training, a race-day warm-up …).
class TreinoExtraScreen extends StatefulWidget {
  const TreinoExtraScreen({
    super.key,
    required this.day,
    required this.groups,
    required this.onCreate,
    this.initialTime = const TimeOfDay(hour: 18, minute: 0),
  });
  final DateTime day;
  final List<(String, String)> groups; // id, name
  final TimeOfDay initialTime;
  final Future<void> Function(NewSession s) onCreate;

  @override
  State<TreinoExtraScreen> createState() => _TreinoExtraScreenState();
}

class _TreinoExtraScreenState extends State<TreinoExtraScreen> {
  final _form = GlobalKey<FormState>();
  String? _group;
  String _segment = 'natacao';
  late TimeOfDay _time = widget.initialTime;
  final _duration = TextEditingController(text: '60');
  final _location = TextEditingController();
  bool _busy = false;
  String? _error;

  Future<void> _create() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onCreate(NewSession(
        groupId: _group!,
        startsAt: lisbonWallToUtc(widget.day, _time.hour, _time.minute),
        segment: _segment,
        durationMinutes: int.parse(_duration.text.trim()),
        location: _location.text.trim().isEmpty ? null : _location.text.trim(),
      ));
      if (mounted) Navigator.of(context).maybePop(true);
    } on Exception {
      if (mounted) setState(() => _error = 'Não foi possível criar o treino. Tente quando tiver rede.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _duration.dispose();
    _location.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String two(int n) => n.toString().padLeft(2, '0');
    return Scaffold(
      appBar: AppBar(title: const Text('Treino extra')),
      body: SafeArea(
        child: Form(
          key: _form,
          child: Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.all(16), children: [
                Text('${_dayName(widget.day)} ${ptDate(widget.day)}', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _group,
                  decoration: const InputDecoration(labelText: 'Grupo'),
                  items: [for (final g in widget.groups) DropdownMenuItem(value: g.$1, child: Text(g.$2))],
                  onChanged: (v) => setState(() => _group = v),
                  validator: (v) => v == null ? 'Escolha o grupo' : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _segment,
                  decoration: const InputDecoration(labelText: 'Modalidade'),
                  items: [for (final s in _segments) DropdownMenuItem(value: s, child: Text(segmentLabel(s)))],
                  onChanged: (v) => setState(() => _segment = v ?? _segment),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.schedule),
                      label: Text('Início ${two(_time.hour)}:${two(_time.minute)}'),
                      onPressed: () async {
                        final t = await showTimePicker(context: context, initialTime: _time);
                        if (t != null) setState(() => _time = t);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _duration,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Duração (min)'),
                      validator: (v) {
                        final n = int.tryParse(v?.trim() ?? '');
                        return n == null || n <= 0 || n > 600 ? 'Entre 1 e 600' : null;
                      },
                    ),
                  ),
                ]),
                const SizedBox(height: 12),
                TextField(controller: _location, decoration: const InputDecoration(labelText: 'Local')),
                if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: const TextStyle(color: Colors.red))),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(onPressed: _busy ? null : _create, child: const Text('Criar treino')),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

const _days = ['Segunda', 'Terça', 'Quarta', 'Quinta', 'Sexta', 'Sábado', 'Domingo'];
String _dayName(DateTime d) => _days[d.weekday - 1];
