import 'package:campusfix/data/api.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('Android ignores the shared Chrome API setting', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final api = CampusApi();
    addTearDown(api.dispose);
    expect(CampusApi.webConfiguredUrl, 'https://localhost:3443');
    expect(api.baseUrl, 'http://10.0.2.2:3000');
  }, skip: CampusApi.webConfiguredUrl.isEmpty);

  test('explicit API URL still overrides platform defaults', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final api = CampusApi(url: 'https://example.test');
    addTearDown(api.dispose);
    expect(api.baseUrl, 'https://example.test');
  });
}
