CampusFix shared DEVELOPMENT signing

These files are intentionally bundled with the project so every developer uses
one certificate without registering a separate computer-specific SHA-1.
Gradle loads signing.properties and team-debug.p12 automatically.
Do not regenerate this key on each computer.

Google Cloud Android OAuth registration (once per project):
Package: my.edu.tarc.campusfix
SHA-1: 82:20:BC:77:1C:4D:99:A4:40:63:3E:83:31:02:F3:AA:4C:E5:EA:99

This key and its password are shared development assets, not production secrets.
Use a separate private production signing key before publishing a production app.
Backend and Google Web client configuration are still required.
