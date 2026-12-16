import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_atletas/ui/home.dart';

class _Src implements VersionSource {
  _Src(this.config, this.current, {this.fail = false});
  final Map<String, String> config;
  final String current;
  final bool fail;

  @override
  Future<Map<String, String>> appConfig() async {
    if (fail) throw Exception('offline');
    return config;
  }

  @override
  Future<String> currentVersion() async => current;
}

void main() {
  test('numeric comparison, not text: 1.10.0 is newer than 1.9.9', () {
    expect(compareVersions('1.10.0', '1.9.9'), greaterThan(0));
    expect(compareVersions('1.9.9', '1.10.0'), lessThan(0));
    expect(compareVersions('2.0.0', '1.99.99'), greaterThan(0));
    expect(compareVersions('1.2', '1.2.0'), 0);
    expect(compareVersions('1.2.3+7', '1.2.3'), 0, reason: 'build number ignored');
    expect(compareVersions('v1.2.3', '1.2.3'), 0);
    expect(compareVersions('abc', '1.0.0'), isNull);
    expect(compareVersions('', '1.0.0'), isNull);
  });

  test('isNewerVersion: only strictly newer, never 0.0.0 or garbage', () {
    expect(isNewerVersion('1.0.1', '1.0.0'), isTrue);
    expect(isNewerVersion('1.0.0', '1.0.0'), isFalse);
    expect(isNewerVersion('0.9.0', '1.0.0'), isFalse);
    expect(isNewerVersion('0.0.0', '0.0.0-dev'), isFalse);
    expect(isNewerVersion('0.0.0', '0.0.0'), isFalse);
    expect(isNewerVersion('x', '1.0.0'), isFalse);
  });

  test('checkForUpdate returns the link only for a newer version with an http(s) link', () async {
    const url = 'https://example.org/gestor.apk';
    expect((await checkForUpdate(_Src({'latest_app_version': '1.1.0', 'apk_url': url}, '1.0.0')))?.url, Uri.parse(url));
    expect((await checkForUpdate(_Src({'latest_app_version': '1.1.0', 'apk_url': url}, '1.0.0')))?.latest, '1.1.0');
    expect(await checkForUpdate(_Src({'latest_app_version': '1.0.0', 'apk_url': url}, '1.0.0')), isNull);
    expect(await checkForUpdate(_Src({'latest_app_version': '0.0.0', 'apk_url': ''}, '0.1.0')), isNull);
    expect(await checkForUpdate(_Src({'latest_app_version': '1.1.0', 'apk_url': ''}, '1.0.0')), isNull);
    expect(await checkForUpdate(_Src({'latest_app_version': '1.1.0', 'apk_url': 'javascript:x'}, '1.0.0')), isNull);
    expect(await checkForUpdate(_Src({}, '1.0.0')), isNull);
    expect(await checkForUpdate(_Src({}, '1.0.0', fail: true)), isNull);
  });
}
