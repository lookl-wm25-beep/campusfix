CampusFix shared development signing

Extract the team-signing folder into CampusFix/.local on each teammate computer.
Expected paths:
.local/team-signing/team-debug.p12
.local/team-signing/signing.properties

These files contain a private development signing key and its password.
Share privately with teammates only. Do not commit or publish this archive.
Do not regenerate the key. Gradle loads it automatically for Android builds.

Register this Android OAuth client once in the project's Google Cloud project:
Package: my.edu.tarc.campusfix
SHA-1: 82:20:BC:77:1C:4D:99:A4:40:63:3E:83:31:02:F3:AA:4C:E5:EA:99

Keep the existing Web GOOGLE_CLIENT_ID configuration. Backend setup is still required.
Run flutter pub get and run main.dart with the shared Android Studio configuration.
If installation reports a signing mismatch, uninstall the previous app manually and
run again. Uninstalling removes local app data, not server records.
This key is for team development. Use a separate production key before publication.
