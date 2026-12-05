import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// HTTP browser previews keep credentials in memory because Web Crypto is
/// unavailable on insecure LAN origins. Never fall back to plain localStorage.
class SessionStore {
  final FlutterSecureStorage storage;
  final bool persistent;
  String? _token;

  SessionStore({required this.storage, required this.persistent});

  Future<String?> read() async =>
      persistent ? await storage.read(key: 'campusfix_token') : _token;

  Future<void> write(String token) async {
    if (persistent) {
      await storage.write(key: 'campusfix_token', value: token);
    } else {
      _token = token;
    }
  }

  Future<void> clear() async {
    _token = null;
    if (persistent) await storage.delete(key: 'campusfix_token');
  }
}
