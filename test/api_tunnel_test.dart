import 'package:campusfix/data/api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'ngrok API GET requests receive JSON instead of the browser notice',
    () async {
      final api = CampusApi(
        url: 'https://campusfix.ngrok-free.dev',
        client: MockClient((request) async {
          if (request.headers['ngrok-skip-browser-warning'] != '1') {
            return http.Response('<html>Visit Site</html>', 200);
          }
          return http.Response('{"reports":[]}', 200);
        }),
      );
      addTearDown(api.dispose);
      expect(await api.get('/reports'), {'reports': []});
    },
  );

  test('ordinary API hosts do not receive the ngrok header', () {
    final api = CampusApi(url: 'https://campusfix.example');
    addTearDown(api.dispose);
    expect(api.headers.containsKey('ngrok-skip-browser-warning'), isFalse);
  });
}
