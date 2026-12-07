// Public Web OAuth client ID. Never put a client secret in the app.
// A build can override this with --dart-define=GOOGLE_CLIENT_ID=...
const googleClientId = String.fromEnvironment(
  'GOOGLE_CLIENT_ID',
  defaultValue: '494228574104-bse2jducjgdr1ue0sh7i44vavt6lblvc.apps.googleusercontent.com',
);
