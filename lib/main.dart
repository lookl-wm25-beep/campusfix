import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'data/api.dart';
import 'ui/common.dart';
import 'ui/login.dart';
import 'ui/shell.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    // Use the same decoder across mobile browsers instead of relying on
    // browser-specific BarcodeDetector implementations.
    MobileScannerPlatform.instance.setWebBarcodeReader(
      WebBarcodeReader.zxingWasm,
    );
  }
  runApp(const CampusFixApp());
}

class CampusFixApp extends StatefulWidget {
  const CampusFixApp({super.key});
  @override
  State<CampusFixApp> createState() => _CampusFixAppState();
}

class _CampusFixAppState extends State<CampusFixApp> {
  late final CampusApi api;
  final navigator = GlobalKey<NavigatorState>();
  bool signedIn = false;
  @override
  void initState() {
    super.initState();
    api = CampusApi();
    api.addListener(() {
      final active = api.user != null;
      if (signedIn && !active) {
        navigator.currentState?.popUntil((route) => route.isFirst);
      }
      signedIn = active;
    });
    api.restore();
  }

  @override
  void dispose() {
    api.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey: navigator,
    title: 'CampusFix',
    debugShowCheckedModeBanner: false,
    theme: campusTheme(),
    builder: (context, child) => ColoredBox(
      color: const Color(0xFFEFF3F9),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: child,
        ),
      ),
    ),
    home: SessionView(api: api),
  );
}

class SessionView extends StatelessWidget {
  final CampusApi api;
  const SessionView({super.key, required this.api});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: api,
    // A new session gets a fresh notification scope. Login errors must not
    // migrate to the authenticated pages when their Scaffold is replaced.
    builder: (context, _) => ScaffoldMessenger(
      key: ValueKey(api.user?['id'] ?? 'signed-out'),
      child: api.restoring
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : api.user == null
          ? LoginPage(api: api)
          : CampusShell(key: ValueKey(api.user!['id']), api: api),
    ),
  );
}
