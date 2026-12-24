import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// What `export-xlsx` exports: the caller's groups, or the whole club.
enum ExportScope {
  own('own', 'Os meus grupos'),
  all('all', 'Todos os atletas');

  const ExportScope(this.db, this.label);
  final String db, label;
}

/// A failed export, with the message to show (pt-PT).
class ExportError implements Exception {
  const ExportError(this.message);
  const ExportError.offline() : message = 'Sem rede. Tente de novo quando tiver ligação.';
  final String message;

  @override
  String toString() => message;
}

/// pt-PT message for a non-2xx answer of `export-xlsx`.
ExportError exportErrorFor(int status, String body) {
  String? server;
  try {
    final j = jsonDecode(body);
    if (j is Map && j['error'] is String) server = j['error'] as String;
  } on FormatException {
    server = null;
  }
  return switch (status) {
    401 => const ExportError('A sua sessão terminou. Entre de novo.'),
    403 => ExportError(server ?? 'Sem permissão para esta exportação.'),
    _ => ExportError('Não foi possível gerar o ficheiro (erro $status). Tente de novo.'),
  };
}

/// The file name from `content-disposition`, reduced to a plain name ending in `.xlsx`.
String exportFileName(String? contentDisposition, ExportScope scope) {
  final m = RegExp(r'''filename\*?=\s*"?([^";]+)"?''').firstMatch(contentDisposition ?? '');
  var name = (m?[1] ?? '').split(RegExp(r'[/\\]')).last.trim();
  name = name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '-');
  if (name.isEmpty || name.startsWith('.')) return 'exportacao-${scope.db}.xlsx';
  return name.toLowerCase().endsWith('.xlsx') ? name : '$name.xlsx';
}

class ExportPayload {
  const ExportPayload({required this.bytes, this.contentDisposition});
  final Uint8List bytes;
  final String? contentDisposition;
}

class ExportAccount {
  const ExportAccount({required this.name, this.biometricMode});
  final String name;
  final String? biometricMode; // 'strong' | 'weak' | 'pattern' | null
}

abstract class ExportsSource {
  Future<String> groupMode();
  Future<bool> isAdmin();
  Future<Set<String>> myGroupIds();
  Future<ExportAccount> account();
  /// Calls `export-xlsx`; throws [ExportError] on any failure.
  Future<ExportPayload> export(String scope);
}

class ExportsRepository {
  ExportsRepository(this._src, {Future<Directory> Function()? tempDir}) : _tempDir = tempDir ?? getTemporaryDirectory;
  final ExportsSource _src;
  final Future<Directory> Function() _tempDir;

  /// Mirrors `export-xlsx`: "all" for an admin or in `open` mode; "own" for anyone with groups.
  Future<List<ExportScope>> scopes() async {
    final fMode = _src.groupMode(), fAdmin = _src.isAdmin(), fMine = _src.myGroupIds();
    await Future.wait([fMode, fAdmin, fMine]);
    final mode = await fMode, admin = await fAdmin, mine = await fMine;
    final all = admin || mode == 'open';
    return [if (mine.isNotEmpty || !all) ExportScope.own, if (all) ExportScope.all];
  }

  Future<ExportAccount> account() => _src.account();

  /// Downloads the workbook into the temp folder under the server's file name.
  Future<File> download(ExportScope scope) async {
    final p = await _src.export(scope.db);
    final dir = await _tempDir();
    final f = File('${dir.path}/${exportFileName(p.contentDisposition, scope)}');
    await f.writeAsBytes(p.bytes, flush: true);
    return f;
  }
}

class SupabaseExportsSource implements ExportsSource {
  SupabaseExportsSource(this._sb, {HttpClient Function()? http}) : _http = http ?? HttpClient.new;
  final SupabaseClient _sb;
  final HttpClient Function() _http;

  @override
  Future<String> groupMode() async => await _sb.rpc('group_mode') as String;

  @override
  Future<bool> isAdmin() async => await _sb.rpc('is_admin') == true;

  @override
  Future<Set<String>> myGroupIds() async {
    final uid = _sb.auth.currentUser?.id;
    if (uid == null) return {};
    final rows = await _sb.from('coach_groups').select('group_id').eq('coach_id', uid);
    return {for (final r in rows) r['group_id'] as String};
  }

  @override
  Future<ExportAccount> account() async {
    final u = _sb.auth.currentUser;
    if (u == null) return const ExportAccount(name: '');
    final p = await _sb.from('profiles').select('full_name, email, biometric_mode').eq('id', u.id).maybeSingle();
    final name = (p?['full_name'] as String?)?.trim();
    return ExportAccount(
      name: name == null || name.isEmpty ? (p?['email'] as String? ?? u.email ?? '') : name,
      biometricMode: p?['biometric_mode'] as String?,
    );
  }

  /// `export-xlsx` answers with raw xlsx bytes, which `functions.invoke` would decode as text, so this posts directly.
  @override
  Future<ExportPayload> export(String scope) async {
    final token = _sb.auth.currentSession?.accessToken;
    if (token == null) throw const ExportError('A sua sessão terminou. Entre de novo.');
    final base = _sb.rest.url.replaceFirst(RegExp(r'/rest/v1/?$'), '');
    final apikey = _sb.rest.headers['apikey'] ?? _sb.functions.headers['apikey'];
    final http = _http();
    try {
      final req = await http.postUrl(Uri.parse('$base/functions/v1/export-xlsx')).timeout(const Duration(seconds: 20));
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      if (apikey != null) req.headers.set('apikey', apikey);
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode({'scope': scope}));
      final res = await req.close().timeout(const Duration(seconds: 120));
      final builder = BytesBuilder(copy: false);
      await res.forEach(builder.add).timeout(const Duration(seconds: 120));
      final bytes = builder.takeBytes();
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw exportErrorFor(res.statusCode, utf8.decode(bytes, allowMalformed: true));
      }
      return ExportPayload(bytes: bytes, contentDisposition: res.headers.value('content-disposition'));
    } on ExportError {
      rethrow;
    } on SocketException {
      throw const ExportError.offline();
    } on TimeoutException {
      throw const ExportError.offline();
    } on HttpException {
      throw const ExportError.offline();
    } on HandshakeException {
      throw const ExportError.offline();
    } finally {
      http.close(force: true);
    }
  }
}
