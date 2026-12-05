import 'dart:async';

import 'package:campusfix/data/api.dart';
import 'package:campusfix/ui/report_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('repeated QR frames cannot pop the report page after success', (
    tester,
  ) async {
    var requests = 0;
    final api = CampusApi(
      client: MockClient((_) async {
        requests++;
        return http.Response('{"id":"a101","name":"Block A, Room A101"}', 200);
      }),
    );
    addTearDown(api.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => ScanLocation(api: api)),
              ),
              child: const Text('Report form'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Report form'));
    await tester.pumpAndSettle();
    final dynamic scanner = tester.state(find.byType(ScanLocation));
    await scanner.resolve('CAMPUSFIX:A101');
    await scanner.resolve('CAMPUSFIX:A101');
    await tester.pumpAndSettle();
    expect(requests, 1);
    expect(find.text('Report form'), findsOneWidget);
    expect(find.byType(ScanLocation), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'leaving scan page before lookup completes does not pop the parent',
    (tester) async {
      final pending = Completer<http.Response>();
      final api = CampusApi(client: MockClient((_) => pending.future));
      addTearDown(api.dispose);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          home: const Scaffold(body: Text('Report form')),
        ),
      );
      unawaited(
        navigator.currentState!.push(
          MaterialPageRoute<void>(builder: (_) => ScanLocation(api: api)),
        ),
      );
      await tester.pumpAndSettle();
      final dynamic scanner = tester.state(find.byType(ScanLocation));
      final Future<void> lookup = scanner.resolve('CAMPUSFIX:A101');
      navigator.currentState!.pop();
      pending.complete(http.Response('{"id":"a101"}', 200));
      await lookup;
      await tester.pumpAndSettle();
      expect(find.text('Report form'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
