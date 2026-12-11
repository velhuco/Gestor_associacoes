import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_atletas/config/setup_code.dart';

String code(Map<String, dynamic> m, {bool pad = false}) {
  final b = base64Url.encode(utf8.encode(jsonEncode(m)));
  return 'GA1.${pad ? b : b.replaceAll('=', '')}';
}

void main() {
  test('round-trips the web panel example', () {
    final c = decodeSetupCode(code({'u': 'https://x.supabase.co', 'k': 'pk', 'n': 'Clube'}))!;
    expect(c.url, 'https://x.supabase.co');
    expect(c.key, 'pk');
    expect(c.name, 'Clube');
  });
  test('accepts padded base64 and surrounding spaces', () {
    final c = decodeSetupCode('  ${code({'u': 'https://x.supabase.co', 'k': 'pk', 'n': 'Clube'}, pad: true)}\n');
    expect(c?.name, 'Clube');
  });
  test('accepts accented club names', () {
    expect(decodeSetupCode(code({'u': 'https://x.supabase.co', 'k': 'pk', 'n': 'Associação Os Infantes'}))?.name,
        'Associação Os Infantes');
  });
  test('refuses another version prefix', () => expect(decodeSetupCode('GA2.xxx'), isNull));
  test('refuses text that is not base64 JSON', () => expect(decodeSetupCode('GA1.not-base64'), isNull));
  test('refuses plain http to a remote host', () {
    expect(decodeSetupCode(code({'u': 'http://x.supabase.co', 'k': 'pk', 'n': 'Clube'})), isNull);
  });
  test('allows http only for a local development stack', () {
    expect(decodeSetupCode(code({'u': 'http://127.0.0.1:54321', 'k': 'pk', 'n': 'Local'}))?.url, 'http://127.0.0.1:54321');
    expect(decodeSetupCode(code({'u': 'http://10.0.2.2:54321', 'k': 'pk', 'n': 'Emulador'}))?.url, 'http://10.0.2.2:54321');
  });
  test('refuses missing fields', () {
    expect(decodeSetupCode(code({'u': 'https://x.supabase.co', 'n': 'Clube'})), isNull);
    expect(decodeSetupCode(code({'u': 'https://x.supabase.co', 'k': 'pk', 'n': ''})), isNull);
  });
}
