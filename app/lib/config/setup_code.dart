import 'dart:convert';

/// Where this installation of the app points: one club's Supabase project.
/// Only public values: the project URL and its publishable key.
class ClubConfig {
  const ClubConfig({required this.url, required this.key, required this.name});
  final String url;
  final String key;
  final String name;

  Map<String, String> toJson() => {'u': url, 'k': key, 'n': name};
}

const _prefix = 'GA1.';
const _localHosts = {'127.0.0.1', 'localhost', '10.0.2.2'}; // local stack, Android emulator

/// Decodes the code shown in the web panel (Definições do clube):
/// `GA1.` + base64url(JSON {u, k, n}), padding optional. Returns null for anything else.
ClubConfig? decodeSetupCode(String input) {
  final code = input.trim();
  if (!code.startsWith(_prefix)) return null;
  try {
    final b64 = base64Url.normalize(code.substring(_prefix.length));
    final m = jsonDecode(utf8.decode(base64Url.decode(b64)));
    if (m is! Map) return null;
    final u = m['u'], k = m['k'], n = m['n'];
    if (u is! String || k is! String || n is! String || k.isEmpty || n.trim().isEmpty) return null;
    final uri = Uri.tryParse(u);
    if (uri == null || uri.host.isEmpty) return null;
    final secure = uri.scheme == 'https' || (uri.scheme == 'http' && _localHosts.contains(uri.host));
    if (!secure) return null;
    return ClubConfig(url: u, key: k, name: n.trim());
  } on FormatException {
    return null;
  }
}
