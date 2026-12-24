import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/exports_repository.dart';
import '../theme.dart';

const _sheets = 'Atletas, Grupos, Treinadores, Exceções, Presenças, Resultados, Testes, Resultados de testes, Avaliações, Medições, Info';

Future<void> _shareFile(File f) async {
  await SharePlus.instance.share(ShareParams(
    files: [XFile(f.path, mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet')],
  ));
}

Future<String> _platformVersion() async => (await PackageInfo.fromPlatform()).version;

/// Excel export through `export-xlsx`, shared with the system share sheet; plus the account details.
class ExportarScreen extends StatefulWidget {
  const ExportarScreen({
    super.key,
    required this.client,
    this.repo,
    this.share = _shareFile,
    this.appVersion = _platformVersion,
    this.onSignOut,
  });
  final SupabaseClient client;
  /// Injected in tests; built from [client] otherwise.
  final ExportsRepository? repo;
  final Future<void> Function(File file) share;
  final Future<String> Function() appVersion;
  final VoidCallback? onSignOut;

  @override
  State<ExportarScreen> createState() => _ExportarScreenState();
}

class _ExportarScreenState extends State<ExportarScreen> {
  late final ExportsRepository _repo = widget.repo ?? ExportsRepository(SupabaseExportsSource(widget.client));
  List<ExportScope>? _scopes;
  ExportScope? _scope;
  bool _loadFailed = false;
  bool _busy = false;
  String? _error;
  ExportAccount? _account;
  String? _version;

  @override
  void initState() {
    super.initState();
    _load();
    _repo.account().then((a) {
      if (mounted) setState(() => _account = a);
    }, onError: (Object _) {});
    widget.appVersion().then((v) {
      if (mounted) setState(() => _version = v);
    }, onError: (Object _) {});
  }

  Future<void> _load() async {
    setState(() => _loadFailed = false);
    try {
      final s = await _repo.scopes();
      if (mounted) {
        setState(() {
          _scopes = s;
          _scope = s.first;
        });
      }
    } on Exception {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  Future<void> _export() async {
    final scope = _scope;
    if (scope == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final f = await _repo.download(scope);
      await widget.share(f);
    } on ExportError catch (e) {
      _error = e.message;
    } on Exception {
      _error = 'Não foi possível gerar o ficheiro. Tente de novo.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scopes = _scopes;
    final title = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
      appBar: AppBar(title: const Text('Exportar')),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(12), children: [
          const Text('Gera um ficheiro Excel com os dados que pode ver.'),
          const SizedBox(height: 12),
          Text('Âmbito', style: title),
          if (_loadFailed)
            Row(children: [
              const Expanded(child: Text('Não foi possível carregar as opções.', style: TextStyle(color: Brand.mid))),
              TextButton(onPressed: _load, child: const Text('Tentar de novo')),
            ])
          else if (scopes == null)
            const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))
          else
            Card(
              child: RadioGroup<ExportScope>(
                groupValue: _scope,
                onChanged: (v) => _busy ? null : setState(() => _scope = v),
                child: Column(children: [
                  for (final s in scopes) RadioListTile<ExportScope>(value: s, title: Text(s.label)),
                ]),
              ),
            ),
          const SizedBox(height: 4),
          const Text('Folhas: $_sheets.', style: TextStyle(color: Brand.mid)),
          const SizedBox(height: 12),
          FilledButton.icon(
            icon: const Icon(Icons.ios_share),
            label: const Text('Gerar e partilhar .xlsx'),
            onPressed: scopes == null || _busy ? null : _export,
          ),
          if (_busy)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('A gerar…', style: TextStyle(fontWeight: FontWeight.w700)),
                  SizedBox(height: 8),
                  LinearProgressIndicator(),
                ]),
              ),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error!, style: const TextStyle(color: Brand.err)),
            ),
          const SizedBox(height: 16),
          Text('Relatórios individuais', style: title),
          const Card(
            child: ListTile(
              leading: Icon(Icons.picture_as_pdf),
              title: Text('Relatório PDF de um atleta'),
              subtitle: Text('abrir a partir da ficha do atleta'),
            ),
          ),
          const SizedBox(height: 16),
          Text('Conta', style: title),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(children: [
                _kv('Sessão', _account?.name ?? '…'),
                _kv('Biometria', switch (_account?.biometricMode) { 'strong' => 'forte', 'weak' => 'fraca', 'pattern' => 'padrão', _ => '—' }),
                _kv('Versão', _version ?? '…'),
              ]),
            ),
          ),
          if (widget.onSignOut != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OutlinedButton(onPressed: widget.onSignOut, child: const Text('Terminar sessão')),
            ),
          const SizedBox(height: 12),
          const Card(
            color: Brand.warnLight,
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Text('O ficheiro contém dados pessoais: guarde-o em local seguro. '
                  'Em modo por grupo o treinador exporta só os seus grupos.'),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(k, style: const TextStyle(color: Brand.mid))),
          Flexible(child: Text(v, textAlign: TextAlign.end)),
        ]),
      );
}
