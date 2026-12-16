import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/athletes_repository.dart';
import '../../util/lisbon_time.dart';
import '../theme.dart';
import 'atleta/atleta_screen.dart';

/// Athletes tab: searchable list with a group filter, ⚠ on expiry alerts, "+ Novo atleta" at the bottom.
class AtletasScreen extends StatefulWidget {
  const AtletasScreen({super.key, required this.client, this.repo});
  final SupabaseClient client;
  /// Injected in tests; built from [client] otherwise.
  final AthletesRepository? repo;

  @override
  State<AtletasScreen> createState() => _AtletasScreenState();
}

const _members = '__socios__';

class _AtletasScreenState extends State<AtletasScreen> {
  late final AthletesRepository _repo = widget.repo ?? AthletesRepository(SupabaseAthletesSource(widget.client));
  final _search = TextEditingController();
  List<Athlete>? _all;
  List<AthleteGroup> _groups = const [];
  String? _filter; // null = Todos, a group id, or [_members]
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final groups = await _repo.groups();
      final all = await _repo.list();
      if (mounted) {
        setState(() {
          _groups = groups;
          _all = all;
        });
      }
    } on Exception {
      if (mounted) setState(() => _failed = true);
    }
  }

  /// Filtering is local: the whole list is loaded once, so typing needs no signal.
  List<Athlete> get _shown => [
        for (final a in _all ?? const <Athlete>[])
          if (athleteMatches(a, groupId: _filter == _members ? null : _filter, query: _search.text, membersOnly: _filter == _members)) a,
      ];

  Future<void> _open(Athlete a) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => AtletaScreen(athleteId: a.id, name: a.name, client: widget.client)));
    if (mounted) _load();
  }

  Future<void> _new() async {
    final id = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => NovoAtletaScreen(repo: _repo)));
    if (id != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Atleta criado')));
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = _all;
    final shown = _shown;
    final today = lisbonToday(DateTime.now().toUtc());
    return Scaffold(
      appBar: AppBar(title: const Text('Atletas')),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Nome, licença FTP ou n.º de sócio',
                isDense: true,
              ),
            ),
          ),
          SizedBox(
            height: 52,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(children: [
                _chip('Todos', null),
                for (final g in _groups) _chip(g.name, g.id),
                _chip('Sócios', _members),
              ]),
            ),
          ),
          Expanded(
            child: _failed
                ? Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Text('Não foi possível carregar os atletas.'),
                      TextButton(onPressed: _load, child: const Text('Tentar de novo')),
                    ]),
                  )
                : all == null
                    ? const Center(child: CircularProgressIndicator())
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: shown.isEmpty
                            ? ListView(children: const [Padding(padding: EdgeInsets.all(24), child: Center(child: Text('Nenhum atleta encontrado.')))])
                            : ListView.builder(
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                itemCount: shown.length,
                                itemBuilder: (_, i) => AthleteRow(athlete: shown[i], today: today, onTap: () => _open(shown[i])),
                              ),
                      ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(onPressed: all == null ? null : _new, child: const Text('+ Novo atleta')),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _chip(String label, String? value) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ChoiceChip(
          label: Text(label),
          selected: _filter == value,
          onSelected: (_) => setState(() => _filter = value),
          selectedColor: Brand.accentLight,
          materialTapTargetSize: MaterialTapTargetSize.padded,
        ),
      );
}

/// One athlete in the list: the name wraps to two lines, the status chip keeps its place on the right.
class AthleteRow extends StatelessWidget {
  const AthleteRow({super.key, required this.athlete, required this.today, required this.onTap});
  final Athlete athlete;
  final DateTime today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final a = athlete;
    final sub = [
      if (a.dateOfBirth != null) '${a.dateOfBirth!.year}',
      a.inSchool ? (a.groupName ?? 'Sem grupo') : 'Sócio',
      for (final x in a.alerts) x.label(today),
    ].join(' · ');
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Flexible(
                      child: Text(a.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                    ),
                    if (a.alerts.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Semantics(
                          label: 'Alerta',
                          child: Text('⚠', key: Key('alert-${a.id}'), style: const TextStyle(color: Brand.warn, fontWeight: FontWeight.w700)),
                        ),
                      ),
                  ]),
                  const SizedBox(height: 2),
                  Text(sub, style: TextStyle(color: a.alerts.isEmpty ? Brand.mid : Brand.err, fontSize: 12)),
                ]),
              ),
              const SizedBox(width: 8),
              StatusChip(a.status),
            ]),
          ),
        ),
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});
  final AthleteStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      AthleteStatus.active => (Brand.accentLight, Brand.accentDeep),
      AthleteStatus.injured => (Brand.warnLight, const Color(0xFF8A5A00)),
      AthleteStatus.inactive => (Brand.line, Brand.mid),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(status.label, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}

/// "+ Novo atleta": the group is proposed from the age in the season (current Lisbon year); the coach may choose another.
class NovoAtletaScreen extends StatefulWidget {
  const NovoAtletaScreen({super.key, required this.repo});
  final AthletesRepository repo;

  @override
  State<NovoAtletaScreen> createState() => _NovoAtletaScreenState();
}

class _NovoAtletaScreenState extends State<NovoAtletaScreen> {
  final _form = GlobalKey<FormState>();
  final _first = TextEditingController(), _last = TextEditingController(), _dob = TextEditingController();
  final _phone = TextEditingController(), _ftp = TextEditingController();
  final _gName = TextEditingController(), _gPhone = TextEditingController();
  final _eName = TextEditingController(), _ePhone = TextEditingController();
  List<AthleteGroup> _groups = const [];
  String? _group, _proposed, _sex;
  bool _groupChosen = false, _inSchool = true, _isMember = false, _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.repo.groups(editableOnly: true).then((g) {
      if (mounted) setState(() => _groups = g);
    }, onError: (Object _) {});
  }

  @override
  void dispose() {
    for (final c in [_first, _last, _dob, _phone, _ftp, _gName, _gPhone, _eName, _ePhone]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _dobChanged(String v) async {
    final d = parsePtDate(v);
    if (d == null) {
      setState(() => _proposed = null);
      return;
    }
    try {
      final g = await widget.repo.proposeGroup(d);
      if (!mounted) return;
      setState(() {
        _proposed = g;
        if (!_groupChosen && _groups.any((x) => x.id == g)) _group = g;
      });
    } on Exception {
      // No signal: the coach picks the group.
    }
  }

  String? _groupName(String? id) => _groups.where((g) => g.id == id).firstOrNull?.name;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final id = await widget.repo.create(NewAthlete(
        firstName: _first.text,
        lastName: _last.text,
        dateOfBirth: parsePtDate(_dob.text),
        sex: _sex,
        phone: _phone.text,
        groupId: _inSchool ? _group : null,
        inSchool: _inSchool,
        isMember: _isMember,
        ftpLicence: _ftp.text,
        guardianName: _gName.text,
        guardianPhone: _gPhone.text,
        emergencyName: _eName.text,
        emergencyPhone: _ePhone.text,
      ));
      if (mounted) Navigator.of(context).pop(id);
    } on ArgumentError catch (e) {
      setState(() => _error = e.message as String?);
    } on Exception {
      setState(() => _error = 'Não foi possível criar o atleta. Verifique a rede e os dados.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    String? required(String? v) => (v == null || v.trim().isEmpty) ? 'Obrigatório' : null;
    final proposedName = _proposed == null ? null : _groupName(_proposed);
    return Scaffold(
      appBar: AppBar(title: const Text('Novo atleta')),
      body: SafeArea(
        child: Form(
          key: _form,
          child: Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.all(12), children: [
                TextFormField(controller: _first, decoration: const InputDecoration(labelText: 'Nome'), validator: required, textCapitalization: TextCapitalization.words),
                const SizedBox(height: 10),
                TextFormField(controller: _last, decoration: const InputDecoration(labelText: 'Apelido'), validator: required, textCapitalization: TextCapitalization.words),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _dob,
                  keyboardType: TextInputType.datetime,
                  decoration: const InputDecoration(labelText: 'Data de nascimento (dd/mm/aaaa)'),
                  onChanged: _dobChanged,
                  validator: (v) => (v == null || v.trim().isEmpty || parsePtDate(v) != null) ? null : 'Data inválida (dd/mm/aaaa)',
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _sex,
                  decoration: const InputDecoration(labelText: 'Sexo'),
                  items: const [
                    DropdownMenuItem(value: 'F', child: Text('Feminino')),
                    DropdownMenuItem(value: 'M', child: Text('Masculino')),
                    DropdownMenuItem(value: 'O', child: Text('Outro')),
                  ],
                  onChanged: (v) => setState(() => _sex = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Atleta da escola (treina num grupo)'),
                  value: _inSchool,
                  onChanged: (v) => setState(() => _inSchool = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Sócio do clube'),
                  value: _isMember,
                  onChanged: (v) => setState(() => _isMember = v),
                ),
                if (_inSchool) ...[
                  if (proposedName != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text('Grupo proposto pela idade: $proposedName', style: const TextStyle(color: Brand.accentDark)),
                    ),
                  DropdownButtonFormField<String>(
                    key: ValueKey(_group),
                    initialValue: _group,
                    decoration: const InputDecoration(labelText: 'Grupo'),
                    items: [for (final g in _groups) DropdownMenuItem(value: g.id, child: Text(g.name))],
                    onChanged: (v) => setState(() {
                      _group = v;
                      _groupChosen = true;
                    }),
                    validator: (v) => v == null ? 'Escolha o grupo' : null,
                  ),
                ],
                const SizedBox(height: 10),
                TextFormField(controller: _phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Contacto principal')),
                const SizedBox(height: 10),
                TextFormField(controller: _ftp, decoration: const InputDecoration(labelText: 'Licença FTP')),
                const SizedBox(height: 10),
                TextFormField(controller: _gName, decoration: const InputDecoration(labelText: 'Encarregado de educação')),
                const SizedBox(height: 10),
                TextFormField(controller: _gPhone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Telefone do encarregado')),
                const SizedBox(height: 10),
                TextFormField(controller: _eName, decoration: const InputDecoration(labelText: 'Contacto de emergência')),
                const SizedBox(height: 10),
                TextFormField(controller: _ePhone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Telefone de emergência')),
              ]),
            ),
            if (_error != null)
              Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text(_error!, style: const TextStyle(color: Brand.err))),
            Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(onPressed: _saving ? null : _save, child: const Text('Criar atleta')),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
