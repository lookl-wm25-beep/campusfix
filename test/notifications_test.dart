import 'package:campusfix/data/api.dart';
import 'package:campusfix/main.dart';
import 'package:campusfix/ui/common.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class TestSession extends CampusApi {
  TestSession()
    : super(client: MockClient((_) async => http.Response('[]', 200))) {
    restoring = false;
  }
  void enter() {
    user = {'id': 'student', 'name': 'Nur Aina', 'role': 'student'};
    notifyListeners();
  }
}

void main() {
  testWidgets('Repeated errors replace the queue, expire and can be closed', (
    tester,
  ) async {
    late BuildContext pageContext;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              pageContext = context;
              return const Text('Page');
            },
          ),
        ),
      ),
    );
    showError(pageContext, 'Old error');
    await tester.pumpAndSettle();
    showError(pageContext, 'Latest error');
    showError(pageContext, 'Latest error');
    await tester.pumpAndSettle();
    expect(find.text('Old error'), findsNothing);
    expect(find.text('Latest error'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    showError(pageContext, 'Dismiss me');
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.text('Dismiss me'), findsNothing);
  });

  testWidgets('Login errors do not follow the user into the app', (
    tester,
  ) async {
    final api = TestSession();
    addTearDown(api.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: campusTheme(),
        home: SessionView(api: api),
      ),
    );
    final google = find.widgetWithText(OutlinedButton, 'Continue with Google');
    expect(tester.widget<OutlinedButton>(google).onPressed, isNull);
    final context = tester.element(find.byType(TextFormField).first);
    showError(context, 'Previous login error');
    await tester.pumpAndSettle();
    expect(find.text('Previous login error'), findsOneWidget);
    api.enter();
    await tester.pumpAndSettle();
    expect(find.text('My Reports'), findsOneWidget);
    expect(find.text('Previous login error'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
  });
}
