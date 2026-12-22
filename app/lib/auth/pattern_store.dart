import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The fewest dots a pattern may join.
const minPatternDots = 5;

/// The app's own unlock pattern, for phones with no fingerprint or face.
/// Only a salted hash is kept, in the phone's encrypted storage, with the count of wrong tries,
/// so closing the app does not reset that count.
abstract class PatternStore {
  Future<bool> isSet();
  Future<void> save(List<int> dots);

  /// True when [dots] is the saved pattern.
  Future<bool> matches(List<int> dots);

  /// Wrong tries since the last right one.
  Future<int> failures();
  Future<void> setFailures(int n);
  Future<void> clear();
}

class SecurePatternStore implements PatternStore {
  SecurePatternStore([FlutterSecureStorage? storage])
      : _s = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(storageNamespace: 'vault_pattern'),
              iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
            );
  final FlutterSecureStorage _s;

  static const _hashKey = 'pattern_hash', _saltKey = 'pattern_salt', _failKey = 'pattern_failures';

  @override
  Future<bool> isSet() async => await _s.read(key: _hashKey) != null;

  @override
  Future<void> save(List<int> dots) async {
    final rnd = Random.secure();
    final salt = Uint8List.fromList(List.generate(16, (_) => rnd.nextInt(256)));
    await _s.write(key: _saltKey, value: base64Encode(salt));
    await _s.write(key: _hashKey, value: base64Encode(patternHash(dots, salt)));
    await _s.write(key: _failKey, value: '0');
  }

  @override
  Future<bool> matches(List<int> dots) async {
    final hash = await _s.read(key: _hashKey), salt = await _s.read(key: _saltKey);
    if (hash == null || salt == null) return false;
    return _equal(base64Decode(hash), patternHash(dots, base64Decode(salt)));
  }

  @override
  Future<int> failures() async => int.tryParse(await _s.read(key: _failKey) ?? '') ?? 0;

  @override
  Future<void> setFailures(int n) => _s.write(key: _failKey, value: '$n');

  @override
  Future<void> clear() async {
    await _s.delete(key: _hashKey);
    await _s.delete(key: _saltKey);
    await _s.delete(key: _failKey);
  }
}

/// PBKDF2-HMAC-SHA256 of the dot sequence.
List<int> patternHash(List<int> dots, List<int> salt, {int iterations = 20000}) {
  final hmac = Hmac(sha256, dots.map((d) => d + 1).toList());
  var u = hmac.convert([...salt, 0, 0, 0, 1]).bytes;
  final out = List<int>.of(u);
  for (var i = 1; i < iterations; i++) {
    u = hmac.convert(u).bytes;
    for (var j = 0; j < out.length; j++) {
      out[j] ^= u[j];
    }
  }
  return out;
}

bool _equal(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  var diff = 0;
  for (var i = 0; i < a.length; i++) {
    diff |= a[i] ^ b[i];
  }
  return diff == 0;
}

/// Adds the dot that lies halfway between [from] and [to] on the 3×3 grid (numbered 0–8 by row),
/// as Android does when a line passes over a dot it has not joined yet.
int? dotBetween(int from, int to) {
  final r1 = from ~/ 3, c1 = from % 3, r2 = to ~/ 3, c2 = to % 3;
  if ((r1 + r2).isOdd || (c1 + c2).isOdd) return null;
  final mid = (r1 + r2) ~/ 2 * 3 + (c1 + c2) ~/ 2;
  return mid == from || mid == to ? null : mid;
}
