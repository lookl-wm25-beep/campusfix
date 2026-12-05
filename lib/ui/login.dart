import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../data/api.dart';
import 'common.dart';
import 'google_web_stub.dart' if (dart.library.js_interop) 'google_web.dart';

class LoginPage extends StatefulWidget {
  final CampusApi api;
  const LoginPage({super.key, required this.api});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  static const googleConfigured =
      String.fromEnvironment('GOOGLE_CLIENT_ID') != '';
  final email = TextEditingController(), password = TextEditingController();
  final form = GlobalKey<FormState>();
  bool staff = false, busy = false, hidden = true;
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> login() async {
    if (!form.currentState!.validate()) return;
    setState(() => busy = true);
    try {
      await widget.api.login(
        email.text.trim(),
        password.text,
        staff ? 'staff' : 'student',
      );
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> google() async {
    const clientId = String.fromEnvironment('GOOGLE_CLIENT_ID');
    if (clientId.isEmpty) {
      showError(
        context,
        'Google sign-in requires the university OAuth configuration. Please use email and password.',
      );
      return;
    }
    setState(() => busy = true);
    try {
      final googleSignIn = GoogleSignIn(
        serverClientId: clientId,
        hostedDomain: 'student.tarc.edu.my',
        scopes: ['email'],
      );
      await googleSignIn.signOut();
      final account = await googleSignIn.signIn();
      if (account == null) return;
      final auth = await account.authentication;
      if (auth.idToken == null) {
        throw ApiException('Google did not return an identity token.');
      }
      await widget.api.googleLogin(auth.idToken!, role: 'student');
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(28, 8, 28, 20),
        child: Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: busy ? null : () => setState(() => staff = !staff),
                  child: Text(staff ? 'Student login' : 'Staff login'),
                ),
              ),
              gap(12),
              Center(
                child: Column(
                  children: [
                    const BrandIcon(size: 66),
                    gap(),
                    Text(
                      staff ? 'Welcome, Maintenance Team' : 'CampusFix',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    gap(4),
                    Text(
                      staff
                          ? 'Sign in with your registered staff account'
                          : 'University Facilities Maintenance',
                      style: const TextStyle(fontSize: 12, color: muted),
                    ),
                  ],
                ),
              ),
              gap(28),
              Text(
                staff ? 'MAINTENANCE STAFF PORTAL' : 'WELCOME BACK',
                style: const TextStyle(
                  color: brand,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                ),
              ),
              gap(10),
              Text(
                'Log in to your account',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              gap(24),
              labeled(
                staff ? 'Staff Email Address' : 'Email address',
                TextFormField(
                  controller: email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.username],
                  decoration: InputDecoration(
                    hintText: staff
                        ? 'name@tarc.edu.my'
                        : 'name@university.edu',
                    prefixIcon: const Icon(Icons.mail_outline, size: 19),
                  ),
                  validator: (v) =>
                      v != null &&
                          RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                              .hasMatch(v.trim())
                      ? null
                      : 'Enter a valid email address',
                ),
              ),
              labeled(
                'Password',
                TextFormField(
                  controller: password,
                  obscureText: hidden,
                  autofillHints: const [AutofillHints.password],
                  onFieldSubmitted: (_) => busy ? null : login(),
                  decoration: InputDecoration(
                    hintText: 'Enter your password',
                    prefixIcon: const Icon(Icons.lock_outline, size: 19),
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => hidden = !hidden),
                      icon: Icon(
                        hidden
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 19,
                      ),
                    ),
                  ),
                  validator: (v) =>
                      v == null || v.isEmpty ? 'Enter your password' : null,
                ),
              ),
              busyButton(busy, 'Login', login),
              gap(12),
              if (!staff &&
                  kIsWeb &&
                  const String.fromEnvironment('GOOGLE_CLIENT_ID') != '')
                GoogleWebButton(api: widget.api)
              else if (!staff)
                OutlinedButton.icon(
                  onPressed: busy || !googleConfigured ? null : google,
                  icon: const Text(
                    'G',
                    style: TextStyle(
                      color: brand,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  label: const Text('Continue with Google'),
                ),
              if (!staff && !googleConfigured) ...[
                gap(8),
                const Text(
                  'Google sign-in is currently unavailable. Please use email and password.',
                  style: TextStyle(fontSize: 11, color: muted),
                  textAlign: TextAlign.center,
                ),
              ],
              if (!staff) ...[
                gap(8),
                const Text(
                  'Google sign-in: @student.tarc.edu.my accounts only.',
                  style: TextStyle(fontSize: 11, color: muted),
                  textAlign: TextAlign.center,
                ),
              ],
              const Divider(),
              const Center(
                child: Text(
                  'Use your university-issued CampusFix account.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: muted),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
