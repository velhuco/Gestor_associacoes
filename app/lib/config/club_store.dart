import 'package:shared_preferences/shared_preferences.dart';
import 'setup_code.dart';

export 'setup_code.dart' show ClubConfig;

/// Keeps the club configuration on the device. Not secret (URL and publishable key),
/// so plain preferences are enough; tokens live in the secure vault (Task 2).
class ClubStore {
  static const _url = 'club.url', _key = 'club.key', _name = 'club.name';

  static Future<ClubConfig?> load() async {
    final p = await SharedPreferences.getInstance();
    final url = p.getString(_url), key = p.getString(_key), name = p.getString(_name);
    if (url == null || key == null || name == null) return null;
    return ClubConfig(url: url, key: key, name: name);
  }

  static Future<void> save(ClubConfig c) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_url, c.url);
    await p.setString(_key, c.key);
    await p.setString(_name, c.name);
  }

  static Future<void> clear() async {
    final p = await SharedPreferences.getInstance();
    await Future.wait([p.remove(_url), p.remove(_key), p.remove(_name)]);
  }
}
