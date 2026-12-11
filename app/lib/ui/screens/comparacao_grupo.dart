import 'package:material_ui/material_ui.dart';

import '../../data/tests_repository.dart';
import '../../util/pt_format.dart';
import '../../util/test_value.dart';
import '../theme.dart';

/// Group comparison: every athlete of a group with their latest and best on one test, best first.
class ComparacaoGrupoScreen extends StatefulWidget {
  const ComparacaoGrupoScreen({super.key, required this.repo, required this.test, this.groupId});
  final TestsRepository repo;
  final TestDef test;

  /// The group shown first (usually the athlete's); null shows the first group.
  final String? groupId;

  @override
  State<ComparacaoGrupoScreen> createState() => _ComparacaoGrupoScreenState();
}

class _ComparacaoGrupoScreenState extends State<ComparacaoGrupoScreen> {
  List<GroupRef>? _groups;
  String? _groupId;
  List<ComparisonRow>? _rows;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _groupId = widget.groupId;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _failed = false;
      _rows = null;
    });
    try {
      final groups = _groups ?? await widget.repo.groups();
      final gid = _groupId ?? (groups.isEmpty ? null : groups.first.id);
      final rows = gid == null ? <ComparisonRow>[] : await widget.repo.groupComparison(widget.test.id, gid);
      if (!mounted) return;
      setState(() {
        _groups = groups;
        _groupId = gid;
        _rows = rows;
      });
    } on Exception {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.test;
    final groups = _groups ?? const <GroupRef>[];
    final rows = _rows;
    final known = groups.any((g) => g.id == _groupId);
    return Scaffold(
      appBar: AppBar(title: const Text('Comparação no grupo')),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(12), children: [
          Text(t.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
          Text(t.better == BetterDir.lower ? 'menor é melhor' : 'maior é melhor', style: const TextStyle(color: Brand.mid)),
          const SizedBox(height: 10),
          DropdownButton<String>(
            key: const Key('group-picker'),
            isExpanded: true,
            itemHeight: 48,
            value: known ? _groupId : null,
            hint: const Text('Grupo'),
            items: [for (final g in groups) DropdownMenuItem(value: g.id, child: Text(g.name))],
            onChanged: (v) {
              if (v == null || v == _groupId) return;
              _groupId = v;
              _load();
            },
          ),
          const SizedBox(height: 8),
          if (_failed)
            Row(children: [
              const Expanded(child: Text('Não foi possível carregar a comparação.')),
              TextButton(onPressed: _load, child: const Text('Tentar de novo')),
            ])
          else if (rows == null)
            const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))
          else if (rows.isEmpty)
            const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('Este grupo não tem atletas.'))
          else
            for (final (i, r) in rows.indexed) _Row(key: Key('row-${r.athlete.id}'), place: r.best == null ? null : i + 1, row: r, test: t),
        ]),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({super.key, required this.place, required this.row, required this.test});
  final int? place;
  final ComparisonRow row;
  final TestDef test;

  @override
  Widget build(BuildContext context) {
    final r = row;
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Brand.line))),
      child: Row(children: [
        SizedBox(width: 40, child: Text(place == null ? '' : ptOrdinal(place!), style: const TextStyle(color: Brand.mid))),
        Expanded(child: Text(r.athlete.name, maxLines: 2, overflow: TextOverflow.ellipsis)),
        const SizedBox(width: 8),
        if (r.best == null)
          const Text('Sem resultados', style: TextStyle(color: Brand.mid))
        else
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('Melhor ${test.format(r.best!)}', style: const TextStyle(fontWeight: FontWeight.w700)),
            Text('Último ${test.format(r.latest!)}', style: const TextStyle(color: Brand.mid, fontSize: 12)),
            if (r.latestDate != null) Text(ptDate(r.latestDate!), style: const TextStyle(color: Brand.mid, fontSize: 12)),
          ]),
      ]),
    );
  }
}
