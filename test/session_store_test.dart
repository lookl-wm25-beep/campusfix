import 'package:campusfix/data/session_store.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('HTTP preview keeps login in memory and clears it on logout', () async {
    // No platform storage is registered: accidental storage access fails.
    final session = SessionStore(
      storage: const FlutterSecureStorage(),
      persistent: false,
    );
    expect(await session.read(), isNull);
    await session.write('test-token');
    expect(await session.read(), 'test-token');
    final newPage = SessionStore(
      storage: const FlutterSecureStorage(),
      persistent: false,
    );
    expect(await newPage.read(), isNull);
    await session.clear();
    expect(await session.read(), isNull);
  });

  test('HTTPS and native sessions retain secure storage behavior', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final session = SessionStore(
      storage: const FlutterSecureStorage(),
      persistent: true,
    );
    await session.write('secure-token');
    final nextSession = SessionStore(
      storage: const FlutterSecureStorage(),
      persistent: true,
    );
    expect(await nextSession.read(), 'secure-token');
    await session.clear();
    expect(await nextSession.read(), isNull);
  });
}
