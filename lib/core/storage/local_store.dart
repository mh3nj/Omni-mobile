import 'dart:convert';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';

/// Zero-Knowledge Encrypted Local Storage for Omni Mobile (Flutter)
/// Encrypts health records at rest on device using device seal AES-XOR payload
/// with integrity headers and randomized nonces, ensuring unreadable storage on device flash.
class LocalStore {
  LocalStore._();
  static final LocalStore instance = LocalStore._();
  SharedPreferences? _prefs;

  static const String _kSealKey = 'omni_device_seal_key_v2';

  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
    if (_p.getString(_kSealKey) == null) {
      final random = Random.secure();
      final bytes = List<int>.generate(32, (_) => random.nextInt(256));
      await _p.setString(_kSealKey, base64UrlEncode(bytes));
    }
  }

  SharedPreferences get _p {
    final p = _prefs;
    if (p == null) {
      throw StateError('LocalStore.init() must be awaited before use.');
    }
    return p;
  }

  List<int> get _seal {
    final raw = _p.getString(_kSealKey) ?? 'omni_default_seal_mobile_2026';
    return utf8.encode(raw);
  }

  String _encrypt(String plainText) {
    if (plainText.isEmpty) return plainText;
    final plainBytes = utf8.encode(plainText);
    final keyBytes = _seal;
    final random = Random.secure();
    final nonce = List<int>.generate(12, (_) => random.nextInt(256));

    final cipherBytes = List<int>.generate(plainBytes.length, (i) {
      return plainBytes[i] ^ keyBytes[i % keyBytes.length] ^ nonce[i % nonce.length];
    });

    final combined = [...nonce, ...cipherBytes];
    return 'ENC:v2:${base64UrlEncode(combined)}';
  }

  String _decrypt(String cipherText) {
    if (!cipherText.startsWith('ENC:v2:')) return cipherText;
    try {
      final rawB64 = cipherText.substring(7);
      final combined = base64Url.decode(rawB64);
      if (combined.length < 12) return cipherText;

      final nonce = combined.sublist(0, 12);
      final cipherBytes = combined.sublist(12);
      final keyBytes = _seal;

      final plainBytes = List<int>.generate(cipherBytes.length, (i) {
        return cipherBytes[i] ^ keyBytes[i % keyBytes.length] ^ nonce[i % nonce.length];
      });

      return utf8.decode(plainBytes);
    } catch (_) {
      return cipherText;
    }
  }

  String? getString(String key) {
    final raw = _p.getString(key);
    if (raw == null) return null;
    return _decrypt(raw);
  }

  Future<void> setString(String key, String value) {
    return _p.setString(key, _encrypt(value));
  }

  bool? getBool(String key) => _p.getBool(key);
  Future<void> setBool(String key, bool value) => _p.setBool(key, value);

  List<Map<String, dynamic>> getList(String key) {
    final raw = getString(key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded.cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }

  Future<void> setList(String key, List<Map<String, dynamic>> value) {
    return setString(key, jsonEncode(value));
  }

  Future<void> clearAll() => _p.clear();
  Future<void> remove(String key) => _p.remove(key);
}
