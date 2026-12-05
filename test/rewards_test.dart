import 'dart:convert';

import 'package:campusfix/data/api.dart';
import 'package:campusfix/ui/rewards.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:barcode_widget/barcode_widget.dart';

void main() {
  testWidgets('redemption refreshes points and shows the issued voucher', (
    tester,
  ) async {
    var redeemed = false;
    var posts = 0;
    final api = CampusApi(
      client: MockClient((request) async {
        if (request.method == 'POST') {
          expect(request.url.path, '/rewards/1/redeem');
          expect(jsonDecode(request.body)['request_key'], isNotEmpty);
          posts++;
          redeemed = true;
          return http.Response('{}', 200);
        }
        return http.Response(
          jsonEncode({
            'points': redeemed ? 0 : 50,
            'rewards': [
              {
                'id': 1,
                'merchant': 'Redbrick',
                'title': 'RM5 Discount Voucher',
                'cost': 50,
              },
            ],
            'vouchers': [
              if (redeemed)
                {
                  'merchant': 'Redbrick',
                  'title': 'RM5 Discount Voucher',
                  'code': 'TEST-VOUCHER',
                },
            ],
          }),
          200,
        );
      }),
    );
    addTearDown(api.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: RewardsPage(api: api)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('50 points'), findsNWidgets(2));
    await tester.tap(find.text('Redeem'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Redeem'),
      ),
    );
    await tester.pumpAndSettle();
    expect(posts, 1);
    expect(tester.takeException(), isNull);
    expect(find.text('0 points'), findsOneWidget);
    await tester.ensureVisible(find.text('TEST-VOUCHER'));
    expect(find.text('TEST-VOUCHER'), findsOneWidget);
    expect(find.textContaining('setState() callback'), findsNothing);
    await tester.ensureVisible(find.text('Show voucher'));
    await tester.tap(find.text('Show voucher'));
    await tester.pumpAndSettle();
    expect(find.byType(VoucherPage), findsOneWidget);
    expect(
      tester.widget<BarcodeWidget>(find.byType(BarcodeWidget)).data,
      utf8.encode('TEST-VOUCHER'),
    );
    expect(find.text('Issued'), findsOneWidget);
    expect(find.text('Not specified'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
