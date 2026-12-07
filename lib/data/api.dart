import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'session_store.dart';

typedef Json = Map<String, dynamic>;

class ApiException implements Exception {
  final String message;
  final int status;
  ApiException(this.message, [this.status = 0]);
  @override
  String toString() => message;
}

class CampusApi extends ChangeNotifier {
  static const configuredUrl = String.fromEnvironment('API_URL');
  static const webConfiguredUrl = String.fromEnvironment('WEB_API_URL');
  final String baseUrl;
  final http.Client client;
  final FlutterSecureStorage storage;
  late final SessionStore _session = SessionStore(
    storage: storage,
    persistent: !kIsWeb || Uri.base.scheme == 'https',
  );
  String? token;
  Json? user;
  bool restoring = true, online = false;
  int revision = 0;
  WebSocketChannel? _socket;
  Timer? _reconnect;
  bool _disposed = false;
  CampusApi({String? url, http.Client? client, FlutterSecureStorage? storage})
      : baseUrl =
      url ??
          (configuredUrl.isNotEmpty
              ? configuredUrl
              : (kIsWeb && Uri.base.path.startsWith('/mobile/')
              ? Uri.base.origin
              : kIsWeb && webConfiguredUrl.isNotEmpty
              ? webConfiguredUrl
              : !kIsWeb && defaultTargetPlatform == TargetPlatform.android
              ? 'http://10.0.2.2:3000'
              : 'http://localhost:3000')),
        client = client ?? http.Client(),
        storage = storage ?? const FlutterSecureStorage();
  bool get isStaff => user?['role'] == 'staff';
  Future<void> restore() async {
    try {
      token = await _session.read();
      if (token != null) {
        user = await get('/me');
        _connect();
      }
    } catch (_) {
      token = null;
      user = null;
    }
    restoring = false;
    notifyListeners();
  }

  Uri uri(String path) => Uri.parse('$baseUrl$path');
  Map<String, String> get headers => {
    // Free ngrok endpoints otherwise return their browser notice for API GETs.
    if (Uri.parse(baseUrl).host.endsWith('.ngrok-free.dev') ||
        Uri.parse(baseUrl).host.endsWith('.ngrok-free.app'))
      'ngrok-skip-browser-warning': '1',
    if (token != null) 'Authorization': 'Bearer $token',
  };
  Future<dynamic> request(String method, String path, [Json? body]) async {
    try {
      final req = http.Request(method, uri(path));
      req.headers.addAll({...headers, 'Content-Type': 'application/json'});
      if (body != null) req.body = jsonEncode(body);
      return _decode(
        await http.Response.fromStream(
          await client.send(req).timeout(const Duration(seconds: 20)),
        ),
      );
    } on TimeoutException {
      throw ApiException('Connection timed out. Please try again.');
    } on http.ClientException {
      throw ApiException(
        'Cannot reach CampusFix. Check your connection and server address.',
      );
    }
  }

  dynamic _decode(http.Response response) {
    dynamic value;
    try {
      value = response.body.isEmpty ? null : jsonDecode(response.body);
    } catch (_) {
      throw ApiException('Unexpected server response.');
    }
    if (response.statusCode >= 400) {
      if (response.statusCode == 401 && user != null) {
        unawaited(clearSession());
      }
      throw ApiException(
        value is Map ? value['error'] ?? 'Request failed.' : 'Request failed.',
        response.statusCode,
      );
    }
    return value;
  }

  Future<dynamic> get(String path) => request('GET', path);
  Future<dynamic> post(String path, Json body) => request('POST', path, body);
  Future<dynamic> patch(String path, Json body) => request('PATCH', path, body);
  Future<dynamic> multipart(
      String method,
      String path,
      Map<String, String> fields,
      Map<String, XFile> photos,
      ) async {
    final req = http.MultipartRequest(method, uri(path))
      ..headers.addAll(headers)
      ..fields.addAll(fields);
    for (final entry in photos.entries) {
      final bytes = await entry.value.readAsBytes();
      if (bytes.length > 5 * 1024 * 1024) {
        throw ApiException('Photos must be 5 MB or smaller.');
      }
      req.files.add(
        http.MultipartFile.fromBytes(
          entry.key,
          bytes,
          // In-memory picks can have an empty name on mobile. The server
          // needs a filename to recognize the multipart field as a file.
          filename: entry.value.name.isEmpty ? entry.key : entry.value.name,
        ),
      );
    }
    try {
      return _decode(
        await http.Response.fromStream(
          await client.send(req).timeout(const Duration(seconds: 45)),
        ),
      );
    } on TimeoutException {
      throw ApiException(
        'Upload timed out. Retry to safely check your submission.',
      );
    } on http.ClientException {
      throw ApiException('Upload failed. Check your connection and retry.');
    }
  }

  Future<Uint8List> photo(int reportId, String kind) async {
    final result = await client
        .get(uri('/reports/$reportId/photos/$kind'), headers: headers)
        .timeout(const Duration(seconds: 20));
    if (result.statusCode != 200) {
      _decode(result);
      throw ApiException('Photo unavailable.');
    }
    return result.bodyBytes;
  }

  Future<void> login(String email, String password, String role) async =>
      _signedIn(
        await post('/auth/login', {
          'email': email,
          'password': password,
          'role': role,
        }),
      );
  Future<void> googleLogin(String idToken, {String role = 'student'}) async =>
      _signedIn(
        await post('/auth/google', {'id_token': idToken, 'role': role}),
      );
  Future<void> _signedIn(Json result) async {
    await _session.write(result['token'] as String);
    token = result['token'];
    user = Json.from(result['user']);
    _connect();
    notifyListeners();
  }

  Future<void> refreshUser() async {
    user = await get('/me');
    notifyListeners();
  }

  Future<void> logout() async {
    try {
      await post('/auth/logout', {});
    } finally {
      await clearSession();
    }
  }

  Future<void> clearSession() async {
    token = null;
    user = null;
    online = false;
    _reconnect?.cancel();
    await _socket?.sink.close();
    _socket = null;
    await _session.clear();
    if (!_disposed) notifyListeners();
  }

  void _connect() {
    _reconnect?.cancel();
    final currentToken = token;
    if (currentToken == null || _disposed) return;
    final url = uri('/events')
        .replace(scheme: baseUrl.startsWith('https') ? 'wss' : 'ws');
    final socket = WebSocketChannel.connect(url);
    _socket = socket;
    void disconnected() {
      if (_disposed || token != currentToken || _socket != socket) return;
      online = false;
      notifyListeners();
      _reconnect?.cancel();
      _reconnect = Timer(const Duration(seconds: 5), _connect);
    }

    socket.ready
        .then((_) {
      if (token == currentToken) {
        socket.sink.add(jsonEncode({'token': currentToken}));
      }
    })
        .catchError((Object _) {
      disconnected();
    });
    socket.stream.listen(
          (data) {
        if (_disposed || token != currentToken) return;
        final message = jsonDecode(data as String);
        if (message['type'] == 'connected' || message['type'] == 'refresh') {
          online = true;
          revision++;
          notifyListeners();
        }
      },
      onDone: disconnected,
      onError: (Object _) => disconnected(),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _reconnect?.cancel();
    _socket?.sink.close();
    client.close();
    super.dispose();
  }
}