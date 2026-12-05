# CampusFix

Flutter student and maintenance app based on the supplied CampusFix presentation, with a Node.js API and PostgreSQL database.

## This workspace

For this computer's Chrome + iPhone preview, select **Chrome (web)** and run **main.dart** in Android Studio. The local run configuration uses TLS certificates in `.local/https`, listens on all interfaces, launches Chrome at `https://localhost:5173` via `--web-launch-url`, also serves phones at `https://192.168.100.30:5173`, and calls the HTTPS API at `https://192.168.100.30:3443` (including WSS events). Both browsers share one Flutter server. Do not also launch a separate web server on port 5173. For iPhone camera scanning, download the public CA from `http://192.168.100.30:3000/local-dev/campusfix-ca.cer`, install the profile in Settings > General > VPN & Device Management, then enable CampusFix Local Development CA in Settings > General > About > Certificate Trust Settings. Open the HTTPS URL and allow camera access. Only the public certificate is served; private keys remain in ignored `.local/https`. Certificates are generated with `scripts/setup-local-https.ps1`; if the LAN IP changes, regenerate the leaf certificate for the new IP and update the IDE hostname, API_URL and CORS allowlist. Windows current-user trust was configured with user approval. The leaf certificate expires after 365 days.

Android Studio is configured locally to run **CampusFix Backend** when this project opens and before **main.dart** runs. It invokes `scripts/start-local.ps1 -Background`, starts PostgreSQL if needed, reuses a healthy API, and otherwise starts the API in a hidden process independent of the IDE terminal. Logs are in `.local/backend.log` and `.local/backend-error.log`. Reopen the project after changing IDE configuration. This starts the backend only; the phone web preview must also be running. After editing `backend/.env`, restart the API to load the new settings.

PostgreSQL 17.12 has been installed under `.local/pgsql`, with persistent data in `.local/pgdata`, listening on `127.0.0.1:5432`. Its archive was checked against the [EDB checksum](https://get.enterprisedb.com/postgresql/postgresql-17.12-2-windows-x64-binaries.zip.sha256). The database is `campusfix`, and the API uses the separate `campusfix_app` role. Private connection details and the demo login password are in `backend/.env`; the local administrator credentials are in `.local/postgres-admin.json`. Both are ignored by Git. This is a project-local server, not an automatically starting Windows service.

After restarting your computer, run from the project root:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\start-local.ps1
```

This starts the database and runs the API in that terminal. For the compiled browser preview, run `npm run preview` in a second terminal inside `backend`, then open `http://localhost:5173`. To stop the database, run `scripts/stop-database.ps1` after stopping the API. The APK at `build/app/outputs/flutter-apk/app-debug.apk` defaults to the Android emulator's host address, `10.0.2.2:3000`; rebuild with `API_URL` set to your computer's LAN IP for a physical phone.

## Run locally

Requirements: Flutter/Dart compatible with `pubspec.yaml`, Node.js 20.11+, and PostgreSQL (or Docker Desktop).

For an existing local PostgreSQL installation on Windows, run this once instead of the Docker/setup steps below:

```powershell
cd backend
npm ci
powershell -ExecutionPolicy Bypass -File .\setup-local.ps1
# Custom server: add -DatabaseHost localhost -DatabasePort 5433 -AdminUser postgres
npm start
```

The script asks for the PostgreSQL administrator password privately, creates a separate `campusfix` database and restricted `campusfix_app` login, then migrates and seeds it. Generated application credentials and the demo `SEED_PASSWORD` stay in the ignored `backend/.env`. It refuses to overwrite an existing database, role or environment file. If you already created the CampusFix database, configure `.env` manually as below.

1. Start the database from the project root:

   ```powershell
   docker compose up -d postgres
   ```

   Alternatively create a PostgreSQL database named `campusfix` using your existing server and update `DATABASE_URL` below.

2. Set up the API:

   ```powershell
   cd backend
   npm ci
   Copy-Item .env.example .env
   ```

   Edit `backend/.env`: set your database URL and a `SEED_PASSWORD` of at least 8 characters. The compose database password is local-development-only. If changing it, set `POSTGRES_PASSWORD` for compose and match the URL.

   ```powershell
   npm run migrate
   npm run seed
   npm start
   ```

3. In another terminal, run Flutter from the project root:

   ```powershell
   flutter pub get
   flutter run --dart-define=API_URL=http://10.0.2.2:3000
   ```

   Android emulator uses `10.0.2.2` to reach the host. For a physical Android phone, use your computer's LAN IP and allow port 3000 on your private network. Debug Android builds permit local HTTP; release builds require HTTPS. For a browser preview:

   ```powershell
   flutter run -d chrome --web-port=5173 --dart-define=API_URL=http://localhost:3000
   ```

   The API CORS allowlist defaults to localhost port 5173. For a deployed app, set `CORS_ORIGINS` and use HTTPS/WSS.

## Seed accounts

| Account | Email | Password |
| --- | --- | --- |
| Student | nur.aina@university.edu | Your configured SEED_PASSWORD |
| Maintenance | daniel@tarc.edu.my | Your configured SEED_PASSWORD |

Switch to **Staff login** on the login page for the maintenance account. Seed creates users, categories, locations and four rewards. Reports start empty so submitted records are real. Re-running seed does not reset existing passwords or points.

## QR location payloads

Print QR codes containing these exact strings:

- `CAMPUSFIX:A101` — Block A, Room A101
- `CAMPUSFIX:B-TOILET` — Block B, Toilet
- `CAMPUSFIX:C202` — Block C, Room C202
- `CAMPUSFIX:B204` — Block B, Room B204

The scanner also accepts the printed code manually. Windows/Linux use manual entry because the scanner package does not support their cameras. Android and iOS support camera scanning. Browser scanning requires localhost or HTTPS and camera permission.

## Google login

Email/password login works independently. Google login needs university-owned OAuth credentials, so no fake keys are included. Set `GOOGLE_CLIENT_ID` in the API environment and pass the same web/server client ID with `--dart-define=GOOGLE_CLIENT_ID=...`. Configure Android package `my.edu.tarc.campusfix` and signing certificate in Google Cloud, and configure the matching iOS client/URL scheme before using iOS. Google accounts must match a provisioned student email. The browser uses the Google-rendered sign-in button; register your web origin (for example http://localhost:5173) in the OAuth client. OAuth needs to be verified with your real university credentials.

## Checks

```powershell
flutter analyze
flutter test
cd backend
npm test
npm run test:postgres
```

See [architecture and API](docs/architecture.md), [SQL schema](backend/sql/001_initial.sql), and [environment settings](backend/.env.example).

## Deployment boundaries

Use a private PostgreSQL database, HTTPS reverse proxy, production secrets and database backups. Configure release signing for Android before distribution. The API currently runs as one process; add shared event delivery before scaling replicas. Google OAuth and merchant-side voucher validation require external configuration/integration. iOS and physical camera workflows need device testing.

## Google student sign-in

Configure the same Web OAuth Client ID in backend/.env (GOOGLE_CLIENT_ID) and the Flutter --dart-define=GOOGLE_CLIENT_ID argument. The current local IDE configuration includes the supplied client ID. Register https://localhost:5173 as an Authorized JavaScript origin in Google Cloud. Raw LAN IP origins are not supported by Google; phone Google login needs a domain-based HTTPS origin registered with Google. The backend verifies Google tokens and requires a verified @student.tarc.edu.my email, the matching Google Workspace hosted domain, and automatically creates a CampusFix student profile on first login. Returning students retain their existing profile and points. Ordinary email/password login retains its existing account policy. No Client Secret is needed for this ID-token flow.

## iPhone preview

Use `https://192.168.100.30:3443/mobile/` for the compiled phone preview. Android Studio keeps Chrome debugging on port 5173; the phone build avoids depending on that debug session. With `LOCAL_WEB_PREVIEW=1` in backend/.env, the backend startup task rebuilds the phone bundle when sources change and serves it over its existing HTTPS listener. Run `powershell -ExecutionPolicy Bypass -File scripts/build-phone-preview.ps1` to rebuild manually. The phone build uses the page origin for API/WSS, bundles CanvasKit locally, and shows startup progress/errors instead of an empty page. Google still requires a registered domain origin for phone sign-in; the LAN IP cannot be authorized with Google.
