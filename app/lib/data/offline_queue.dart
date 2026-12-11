import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Attendance saves waiting for signal, one per session (a newer save replaces the older one).
/// Holds only session and athlete ids with a status code: no names or other personal data.
class OfflineQueue {
  OfflineQueue._(this._prefs, this._items);

  static const _key = 'offline_attendance';
  final SharedPreferences _prefs;
  final Map<String, Map<String, String>> _items; // sessionId → athleteId → status (db value), oldest first

  static Future<OfflineQueue> open() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    final items = <String, Map<String, String>>{};
    if (raw != null) {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      decoded.forEach((k, v) => items[k] = Map<String, String>.from(v as Map));
    }
    return OfflineQueue._(prefs, items);
  }

  Set<String> get pendingSessionIds => _items.keys.toSet();
  Iterable<MapEntry<String, Map<String, String>>> get entries => List.of(_items.entries);

  Future<void> put(String sessionId, Map<String, String> marks) async {
    _items.remove(sessionId);
    _items[sessionId] = marks;
    await _save();
  }

  Future<void> remove(String sessionId) async {
    _items.remove(sessionId);
    await _save();
  }

  Future<void> _save() => _prefs.setString(_key, jsonEncode(_items));
}
