import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../data/athletes_repository.dart';
import '../../../util/lisbon_time.dart';
import '../../../util/pt_format.dart';
import '../../theme.dart';
import '../atletas.dart' show StatusChip;

/// "Ficha e contactos" tab of the athlete record: details, tap-to-call, medical notes on demand, "Editar".
/// In `by_group` mode another group's athlete is read-only and shows no private data (NIF, address, emails).
class FichaTab extends StatefulWidget {
  const FichaTab({super.key, required this.athleteId, required this.client, this.repo, this.launcher});
  final String athleteId;
  final SupabaseClient client;
  /// Injected in tests; built from [client] otherwise.
  final AthletesRepository? repo;
  /// Opens a `tel:` link; `launchUrl` by default.
  final Future<bool> Function(Uri uri)? launcher;

  @override
  State<FichaTab> createState() => _FichaTabState();
}

class _FichaTabState extends State<FichaTab> {
  late final AthletesRepository _repo = widget.repo ?? AthletesRepository(SupabaseAthletesSource(widget.client));
  Athlete? _a;
  bool _failed = false;
  String? _medical;
  bool _medicalShown = false, _medicalLoading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    try {
      final a = await _repo.get(widget.athleteId);
      if (!mounted) return;
      setState(() {
        _a = a;
        _failed = a == null;
      });
    } on Exception {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _call(String number) async {
    final uri = Uri(scheme: 'tel', path: number.replaceAll(RegExp(r'[^0-9+]'), ''));
    final ok = await (widget.launcher ?? launchUrl)(uri);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Não foi possível abrir o telefone.')));
    }
  }

  Future<void> _showMedical() async {
    setState(() => _medicalLoading = true);
    try {
      final n = await _repo.medicalNotes(widget.athleteId);
      if (mounted) {
        setState(() {
          _medical = n;
          _medicalShown = true;
        });
      }
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sem rede. Tente de novo quando tiver ligação.')));
      }
    } finally {
      if (mounted) setState(() => _medicalLoading = false);
    }
  }

  Future<void> _edit(Athlete a) async {
    final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => EditarFichaScreen(athlete: a, repo: _repo)));
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ficha guardada')));
    }
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final a = _a;
    if (_failed) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Não foi possível carregar a ficha.'),
          TextButton(onPressed: _load, child: const Text('Tentar de novo')),
        ]),
      );
    }
    if (a == null) return const Center(child: CircularProgressIndicator());
    final today = lisbonToday(DateTime.now().toUtc());
    final canEdit = _repo.canEdit(a);
    final p = a.private;
    String? d(DateTime? x) => x == null ? null : ptDate(x);
    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.all(12), children: [
          _header(a, today),
          _Section('Contactos', [
            _phone('Contacto principal', a.phone),
            if (a.guardianName != null || a.guardianPhone != null) ...[
              _Row('Encarregado', [a.guardianName, a.guardianRelationship].whereType<String>().join(' · ').ifEmpty('—')),
              _phone('Telefone do encarregado', a.guardianPhone),
            ],
            _Row('Contacto de emergência', a.emergencyName ?? '—'),
            _phone('Telefone de emergência', a.emergencyPhone),
          ]),
          _Section('Notas médicas', [
            if (!_medicalShown)
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                  onPressed: _medicalLoading ? null : _showMedical,
                  icon: const Icon(Icons.medical_information_outlined),
                  label: const Text('Ver notas médicas'),
                ),
              )
            else
              Text((_medical ?? '').trim().isEmpty ? 'Sem notas médicas registadas.' : _medical!),
          ]),
          _Section('Federação e clube', [
            _Row('Licença FTP', a.ftpLicence ?? '—'),
            _Row('Validade da licença', d(a.licenceExpiry) ?? '—'),
            _Row('Exame médico (validade)', d(a.medicalExamExpiry) ?? '—'),
            if (a.membershipNumber != null) _Row('N.º de sócio', a.membershipNumber!),
            if (a.joinDate != null) _Row('Data de entrada', ptDate(a.joinDate!)),
          ]),
          // Only for the athlete's own group (and the admin); RLS returns no row otherwise.
          if (p != null)
            _Section('Dados pessoais', [
              _Row('NIF', p.nif ?? '—'),
              _Row('Morada', p.address ?? '—'),
              _Row('Código postal', [p.postalCode, p.locality].whereType<String>().join(' ').ifEmpty('—')),
              _Row('Email', p.email ?? '—'),
              _Row('Email do encarregado', p.guardianEmail ?? '—'),
            ]),
          if ([a.levelSwim, a.levelBike, a.levelRun, a.equipmentNotes, a.notes].any((x) => x != null))
            _Section('Desporto', [
              if (a.levelSwim != null) _Row('Nível natação', a.levelSwim!),
              if (a.levelBike != null) _Row('Nível ciclismo', a.levelBike!),
              if (a.levelRun != null) _Row('Nível corrida', a.levelRun!),
              if (a.equipmentNotes != null) _Row('Equipamento', a.equipmentNotes!),
              if (a.notes != null) _Row('Notas', a.notes!),
            ]),
          if (!canEdit)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text('Atleta de outro grupo: só de leitura.', style: TextStyle(color: Brand.mid, fontSize: 12)),
            ),
        ]),
      ),
      if (canEdit)
        Padding(
          padding: const EdgeInsets.all(12),
          child: SizedBox(width: double.infinity, height: 48, child: FilledButton(onPressed: () => _edit(a), child: const Text('Editar'))),
        ),
    ]);
  }

  Widget _header(Athlete a, DateTime today) {
    final dob = a.dateOfBirth;
    int? age;
    if (dob != null) {
      age = today.year - dob.year - ((today.month < dob.month || (today.month == dob.month && today.day < dob.day)) ? 1 : 0);
    }
    final line = [
      if (dob != null) '${dob.year}',
      if (a.sex != null) a.sex!,
      if (age != null) '$age anos',
      a.inSchool ? (a.groupName ?? 'Sem grupo') : 'Sócio',
    ].join(' · ');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(line, style: const TextStyle(color: Brand.mid)),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            StatusChip(a.status),
            for (final x in a.alerts) _Tag('⚠ ${x.label(today)}', Brand.errLight, Brand.err),
            if (a.inSchool) const _Tag('Escola', Brand.bg, Brand.ink),
            if (a.isMember) const _Tag('Sócio', Brand.bg, Brand.ink),
          ]),
        ]),
      ),
    );
  }

  Widget _phone(String label, String? number) {
    if (number == null || number.trim().isEmpty) return _Row(label, '—');
    return InkWell(
      onTap: () => _call(number),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(children: [
          Expanded(child: Text(label, style: const TextStyle(color: Brand.mid))),
          const Icon(Icons.phone, size: 18, color: Brand.accentDark),
          const SizedBox(width: 6),
          Text(number, style: const TextStyle(color: Brand.accentDark, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.children);
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            ...children,
          ]),
        ),
      );
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);
  final String label, value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Text(label, style: const TextStyle(color: Brand.mid))),
          const SizedBox(width: 8),
          Flexible(child: Text(value, textAlign: TextAlign.right)),
        ]),
      );
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, this.bg, this.fg);
  final String text;
  final Color bg, fg;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20), border: Border.all(color: Brand.line)),
        child: Text(text, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600)),
      );
}

/// One editable field: column, label and whether it holds a date (typed dd/mm/aaaa).
class _Field {
  const _Field(this.key, this.label, {this.date = false, this.phone = false, this.required = false});
  final String key, label;
  final bool date, phone, required;
}

const _athleteFields = [
  _Field('first_name', 'Nome', required: true),
  _Field('last_name', 'Apelido', required: true),
  _Field('date_of_birth', 'Data de nascimento (dd/mm/aaaa)', date: true),
  _Field('phone', 'Contacto principal', phone: true),
  _Field('guardian_name', 'Encarregado de educação'),
  _Field('guardian_relationship', 'Parentesco'),
  _Field('guardian_phone', 'Telefone do encarregado', phone: true),
  _Field('emergency_name', 'Contacto de emergência'),
  _Field('emergency_phone', 'Telefone de emergência', phone: true),
  _Field('ftp_licence', 'Licença FTP'),
  _Field('licence_expiry', 'Validade da licença (dd/mm/aaaa)', date: true),
  _Field('medical_exam_expiry', 'Validade do exame médico (dd/mm/aaaa)', date: true),
  _Field('membership_number', 'Número de sócio'),
  _Field('join_date', 'Data de entrada (dd/mm/aaaa)', date: true),
  _Field('level_swim', 'Nível natação'),
  _Field('level_bike', 'Nível ciclismo'),
  _Field('level_run', 'Nível corrida'),
  _Field('equipment_notes', 'Equipamento'),
  _Field('notes', 'Notas'),
];

const _privateFields = [
  _Field('nif', 'NIF'),
  _Field('address', 'Morada'),
  _Field('postal_code', 'Código postal'),
  _Field('locality', 'Localidade'),
  _Field('email', 'Email'),
  _Field('guardian_email', 'Email do encarregado'),
];

/// Edit form; saves only the changed fields and refuses to overwrite someone else's newer change.
class EditarFichaScreen extends StatefulWidget {
  const EditarFichaScreen({super.key, required this.athlete, required this.repo});
  final Athlete athlete;
  final AthletesRepository repo;

  @override
  State<EditarFichaScreen> createState() => _EditarFichaScreenState();
}

class _EditarFichaScreenState extends State<EditarFichaScreen> {
  final _form = GlobalKey<FormState>();
  late final Map<String, String> _initial = _values(widget.athlete);
  late final Map<String, TextEditingController> _c = {for (final e in _initial.entries) e.key: TextEditingController(text: e.value)};
  late AthleteStatus _status = widget.athlete.status;
  late String? _group = widget.athlete.groupId;
  List<AthleteGroup> _groups = const [];
  bool _saving = false;
  String? _error;

  /// Admin, or any coach in `open` mode, may move the athlete to another group (RLS trigger rule).
  bool get _canMove => widget.repo.groupMode == 'open' || widget.repo.isAdmin;

  @override
  void initState() {
    super.initState();
    if (_canMove && widget.athlete.inSchool) {
      widget.repo.groups().then((g) {
        if (mounted) setState(() => _groups = g);
      }, onError: (Object _) {});
    }
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  static Map<String, String> _values(Athlete a) {
    String d(DateTime? x) => x == null ? '' : ptDate(x);
    final p = a.private;
    return {
      'first_name': a.firstName, 'last_name': a.lastName, 'date_of_birth': d(a.dateOfBirth), 'phone': a.phone ?? '',
      'guardian_name': a.guardianName ?? '', 'guardian_relationship': a.guardianRelationship ?? '',
      'guardian_phone': a.guardianPhone ?? '', 'emergency_name': a.emergencyName ?? '', 'emergency_phone': a.emergencyPhone ?? '',
      'ftp_licence': a.ftpLicence ?? '', 'licence_expiry': d(a.licenceExpiry), 'medical_exam_expiry': d(a.medicalExamExpiry),
      'membership_number': a.membershipNumber ?? '', 'join_date': d(a.joinDate), 'level_swim': a.levelSwim ?? '',
      'level_bike': a.levelBike ?? '', 'level_run': a.levelRun ?? '', 'equipment_notes': a.equipmentNotes ?? '', 'notes': a.notes ?? '',
      if (p != null) ...{
        'nif': p.nif ?? '', 'address': p.address ?? '', 'postal_code': p.postalCode ?? '', 'locality': p.locality ?? '',
        'email': p.email ?? '', 'guardian_email': p.guardianEmail ?? '',
      },
    };
  }

  Map<String, dynamic> _patch() {
    final out = <String, dynamic>{};
    for (final f in [..._athleteFields, ..._privateFields]) {
      final c = _c[f.key];
      if (c == null) continue;
      final v = c.text.trim();
      if (v == _initial[f.key]!.trim()) continue;
      out[f.key] = v.isEmpty ? null : (f.date ? dbDate(parsePtDate(v)!) : v);
    }
    if (_status != widget.athlete.status) out['status'] = _status.db;
    if (_group != widget.athlete.groupId) out['group_id'] = _group;
    return out;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final patch = _patch();
    if (patch.isEmpty) {
      Navigator.of(context).pop(false);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.repo.save(widget.athlete.id, patch, widget.athlete.updatedAt);
      if (mounted) Navigator.of(context).pop(true);
    } on StaleRecordError catch (e) {
      setState(() => _error = e.message);
    } on NoPermissionError catch (e) {
      setState(() => _error = e.message);
    } on PostgrestException catch (e) {
      setState(() => _error = e.code == '23505' ? 'Essa licença FTP já pertence a outro atleta.' : 'Não foi possível guardar: ${e.message}');
    } on Exception {
      setState(() => _error = 'Não foi possível guardar. Verifique a rede.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _input(_Field f) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextFormField(
          controller: _c[f.key],
          keyboardType: f.date ? TextInputType.datetime : (f.phone ? TextInputType.phone : TextInputType.text),
          decoration: InputDecoration(labelText: f.label),
          validator: (v) {
            final t = (v ?? '').trim();
            if (f.required && t.isEmpty) return 'Obrigatório';
            if (f.date && t.isNotEmpty && parsePtDate(t) == null) return 'Data inválida (dd/mm/aaaa)';
            return null;
          },
        ),
      );

  @override
  Widget build(BuildContext context) {
    final a = widget.athlete;
    return Scaffold(
      appBar: AppBar(title: Text('Editar · ${a.name}', maxLines: 2, overflow: TextOverflow.ellipsis)),
      body: SafeArea(
        child: Form(
          key: _form,
          child: Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.all(12), children: [
                DropdownButtonFormField<AthleteStatus>(
                  initialValue: _status,
                  decoration: const InputDecoration(labelText: 'Estado'),
                  items: [for (final s in AthleteStatus.values) DropdownMenuItem(value: s, child: Text(s.label))],
                  onChanged: (v) => setState(() => _status = v ?? _status),
                ),
                const SizedBox(height: 10),
                if (_groups.isNotEmpty) ...[
                  DropdownButtonFormField<String>(
                    initialValue: _groups.any((g) => g.id == _group) ? _group : null,
                    decoration: const InputDecoration(labelText: 'Grupo'),
                    items: [for (final g in _groups) DropdownMenuItem(value: g.id, child: Text(g.name))],
                    onChanged: (v) => setState(() => _group = v),
                  ),
                  const SizedBox(height: 10),
                ],
                for (final f in _athleteFields) _input(f),
                if (a.private != null) ...[
                  const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('Dados pessoais', style: TextStyle(fontWeight: FontWeight.w700))),
                  for (final f in _privateFields) _input(f),
                ],
              ]),
            ),
            if (_error != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.symmetric(horizontal: 12),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: Brand.errLight, borderRadius: BorderRadius.circular(8)),
                child: Text(_error!, style: const TextStyle(color: Brand.err)),
              ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(onPressed: _saving ? null : _save, child: const Text('Guardar')),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
