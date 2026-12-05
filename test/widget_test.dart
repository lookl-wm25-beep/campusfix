import 'dart:convert';

import 'package:campusfix/data/api.dart';
import 'package:campusfix/ui/common.dart';
import 'package:campusfix/ui/login.dart';
import 'package:campusfix/ui/reports.dart';
import 'package:campusfix/ui/rewards.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('Login validates fields and allows switching to staff', (
    tester,
  ) async {
    final api = CampusApi(
      client: MockClient((_) async => http.Response('{}', 200)),
    );
    addTearDown(api.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: campusTheme(),
        home: LoginPage(api: api),
      ),
    );
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Login'));
    await tester.tap(find.widgetWithText(FilledButton, 'Login'));
    await tester.pump();
    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(
      tester.widget<TextFormField>(find.byType(TextFormField).last).validator!(
        '',
      ),
      'Enter your password',
    );
    await tester.ensureVisible(find.text('Staff login'));
    await tester.tap(find.text('Staff login'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome, Maintenance Team'), findsOneWidget);
    expect(find.text('Continue with Google'), findsNothing);
  });

  testWidgets('Reports show server data and empty search results', (
    tester,
  ) async {
    final api = CampusApi(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode([
            {
              'id': 1,
              'title': 'Broken classroom light',
              'location': 'Block A',
              'category': 'Electrical',
              'status': 'pending',
              'created_at': '2026-11-25T00:00:00Z',
            },
          ]),
          200,
        ),
      ),
    );
    api.user = {'id': 'staff', 'name': 'Daniel Tan', 'role': 'staff'};
    addTearDown(api.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: campusTheme(),
        home: Scaffold(body: ReportsPage(api: api)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Broken classroom light'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'nonexistent');
    await tester.pumpAndSettle();
    expect(find.text('No matching reports'), findsOneWidget);
    expect(find.text('Broken classroom light'), findsNothing);
  });

  testWidgets('Rewards disable redemption when points are insufficient', (
    tester,
  ) async {
    final api = CampusApi(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'points': 30,
            'rewards': [
              {
                'id': 1,
                'merchant': 'YumYum Canteen',
                'title': 'RM5 Discount Voucher',
                'cost': 50,
              },
            ],
            'vouchers': [],
          }),
          200,
        ),
      ),
    );
    api.user = {'id': 'student', 'name': 'Nur Aina', 'role': 'student'};
    addTearDown(api.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: campusTheme(),
        home: Scaffold(body: RewardsPage(api: api)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('30 points'), findsOneWidget);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Redeem'))
          .onPressed,
      isNull,
    );
  });

  test('API exposes useful server errors', () async {
    final api = CampusApi(
      client: MockClient(
        (_) async => http.Response('{"error":"Access denied."}', 403),
      ),
    );
    addTearDown(api.dispose);
    await expectLater(
      api.get('/reports'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          'Access denied.',
        ),
      ),
    );
  });
}
