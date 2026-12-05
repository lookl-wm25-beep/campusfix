import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:campusfix/data/api.dart';
import 'package:campusfix/ui/common.dart';
import 'package:campusfix/ui/login.dart';
import 'package:campusfix/ui/profile.dart';
import 'package:campusfix/ui/report_form.dart';
import 'package:campusfix/ui/report_detail.dart';
import 'package:campusfix/ui/reports.dart';
import 'package:campusfix/ui/rewards.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('PPT screens fit a phone viewport without layout errors', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const capture = bool.fromEnvironment('CAPTURE_PREVIEWS');
    if (capture && Platform.isWindows) {
      await tester.runAsync(() async {
        final font = FontLoader('Roboto');
        font.addFont(
          File('C:/Windows/Fonts/segoeui.ttf')
              .readAsBytes()
              .then((b) => ByteData.sublistView(b)),
        );
        await font.load();
        final icons = FontLoader('MaterialIcons');
        icons.addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
        await icons.load();
      });
    }
    final reports = [
      {
        'id': 1,
        'title': 'Broken Air Conditioner',
        'location': 'Block A, Room A101',
        'category': 'Air Conditioner',
        'status': 'pending',
        'created_at': '2026-11-25T00:00:00Z',
        'description': 'The air conditioner is not cooling the classroom.',
        'staff_name': 'Daniel Tan',
        'student_name': 'Nur Aina Hassan',
        'photos': [],
        'history': [],
        'progress_notes': '',
        'version': 1,
      },
      {
        'id': 2,
        'title': 'Water Leakage',
        'location': 'Block B, Toilet',
        'category': 'Plumbing',
        'status': 'in_progress',
        'created_at': '2026-11-24T00:00:00Z',
      },
      {
        'id': 3,
        'title': 'Damaged Chair',
        'location': 'Block C, Room C202',
        'category': 'Furniture',
        'status': 'completed',
        'created_at': '2026-11-23T00:00:00Z',
      },
    ];
    final api = CampusApi(
      client: MockClient((req) async {
        final Object data = switch (req.url.path) {
          '/reports' => reports,
          '/reports/1' => reports.first,
          '/catalog' => {
            'categories': [
              {'id': 1, 'name': 'Electrical'},
            ],
            'locations': [
              {'id': 'a101', 'name': 'Block A, Room A101'},
            ],
          },
          '/rewards' => {
            'points': 30,
            'rewards': [
              for (final merchant in ['YumYum Canteen', 'Redbrick'])
                for (final cost in [50, 100])
                  {
                    'id': cost,
                    'merchant': merchant,
                    'title': 'RM${cost ~/ 10} Discount Voucher',
                    'cost': cost,
                  },
            ],
            'vouchers': [],
          },
          _ => {},
        };
        return http.Response(jsonEncode(data), 200);
      }),
    );
    addTearDown(api.dispose);
    api.user = {
      'id': 'student',
      'name': 'Nur Aina Hassan',
      'role': 'student',
      'email': 'tarumt@student.edu.my',
      'phone': '+60 12-345 6789',
      'university_id': 'ST20250123',
      'department': '',
    };
    final boundary = GlobalKey();
    Future<void> check(String name, Widget screen) async {
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            theme: campusTheme(),
            debugShowCheckedModeBanner: false,
            home: Scaffold(body: SafeArea(child: screen)),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: name);
      if (capture) {
        await tester.runAsync(() async {
          final image =
              await (boundary.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary)
                  .toImage();
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final file = File('.reference/previews/$name.png');
          await file.parent.create(recursive: true);
          await file.writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
      await tester.pumpWidget(const SizedBox.shrink());
    }

    await check('login', LoginPage(api: api));
    await check('student-home', ReportsPage(api: api, onReport: () {}));
    await check('report-form', ReportForm(api: api, onSaved: () {}));
    await check('report-detail', ReportDetail(api: api, id: 1));
    await check('rewards', RewardsPage(api: api));
    await check('profile', ProfilePage(api: api));
    api.user = {
      ...api.user!,
      'id': 'staff',
      'role': 'staff',
      'name': 'Daniel Tan',
      'department': 'Plumbing & General Maintenance',
      'university_id': 'MS002',
    };
    await check(
      'staff-dashboard',
      ReportsPage(api: api, dashboard: true, onViewReports: () {}),
    );
    await check('assigned-reports', ReportsPage(api: api));
    await check('repair-form', RepairForm(api: api, report: reports.first));
  });
}
