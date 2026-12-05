import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:google_sign_in_web/web_only.dart' as web;

import '../data/api.dart';
import 'common.dart';

class GoogleWebButton extends StatefulWidget {
  final CampusApi api;
  const GoogleWebButton({super.key, required this.api});
  @override
  State<GoogleWebButton> createState() => _GoogleWebButtonState();
}

class _GoogleWebButtonState extends State<GoogleWebButton> {
  late final GoogleSignIn google;
  late final StreamSubscription<GoogleSignInAccount?> subscription;
  late final Future<void> ready;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    google = GoogleSignIn(
      clientId: const String.fromEnvironment('GOOGLE_CLIENT_ID'),
    );
    subscription = google.onCurrentUserChanged.listen(
      (account) async {
        if (account == null || busy) return;
        setState(() => busy = true);
        try {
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
      },
      onError: (Object e) {
        if (mounted) showError(context, e);
      },
    );
    // Clear only this app's Google session and disable GIS automatic selection.
    // This does not sign the user out of Gmail or other Google websites.
    ready = google.signOut();
  }

  @override
  void dispose() {
    subscription.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: ready,
    builder: (context, s) {
      if (s.hasError) {
        return const Text(
          'Google sign-in unavailable. Use email and password.',
          style: TextStyle(color: muted, fontSize: 12),
        );
      }
      if (s.connectionState != ConnectionState.done || busy) {
        return const Center(child: CircularProgressIndicator());
      }
      return Center(
        child: web.renderButton(
          configuration: web.GSIButtonConfiguration(
            // Medium buttons do not show a preselected "Sign in as …" account.
            size: web.GSIButtonSize.medium,
            text: web.GSIButtonText.signinWith,
            minimumWidth: 240,
          ),
        ),
      );
    },
  );
}
