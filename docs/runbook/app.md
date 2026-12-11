# Runbook: coach app (iPhone and Android)

Flutter app in `app/`. One build serves every club: at first run the coach enters the **club code** from the web panel
(Definições do clube), `GA1.` + base64url JSON `{u, k, n}` with the project URL, the publishable key and the club name.
Nothing club-specific is compiled in. Plain `http://` is accepted only for a local stack (127.0.0.1, localhost, and
10.0.2.2 for the Android emulator).

## Toolchain

- Flutter **3.50.3** stable (Dart 3.14.3). Download from
  `storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_3.50.3-stable.tar.xz` and check
  SHA-256 `2e33e549e2dc61593bad95296ca55da2bae072c2d84e9c010d80a982037364ce`.
- Android SDK: command-line tools, `platform-tools`, `platforms;android-36`, `build-tools;36.0.0`
  (`flutter config --android-sdk <path>`).
- iOS builds need a Mac with Xcode and the club's Apple Developer account (sprint A13).

## Everyday commands (from `app/`)

```bash
flutter pub get
flutter analyze          # must report "No issues found!"
flutter test             # unit and widget tests
flutter build apk --debug
flutter run              # on a connected phone or emulator
```

For a local backend, make a club code with the local URL and anon key:
`python3 -c "import base64,json;print('GA1.'+base64.urlsafe_b64encode(json.dumps({'u':'http://10.0.2.2:54321','k':'<anon key>','n':'Local'}).encode()).decode().rstrip('='))"`.

Sign-in integration test against the local stack (skipped when the variables are missing, as in app CI):

```bash
eval "$(npx supabase status -o env | sed 's/^/export /')"
SUPABASE_URL=$API_URL SUPABASE_ANON_KEY=$ANON_KEY SUPABASE_SERVICE_KEY=$SERVICE_ROLE_KEY flutter test test/integration
```

The export part of `alerts_export_flow_test.dart` needs the Edge Functions served
(`npx supabase functions serve`, see `backend.md`); without them it marks itself skipped.

## New version banner (Android)

After sharing a new APK, set both rows of `app_config` (as admin, or in the SQL editor):

```sql
update app_config set value = '1.2.0' where key = 'latest_app_version';       -- pubspec version, without +build
update app_config set value = 'https://…/gestor-atletas-1.2.0.apk' where key = 'apk_url';  -- http(s) link
```

Phones running an older version (numeric comparison, so 1.10.0 > 1.9.0) show "Nova versão disponível" with a
"Descarregar" link. The banner stays hidden while `latest_app_version` is `0.0.0`, when `apk_url` is not an http(s)
link, when the read fails, and on iPhones (they update through TestFlight / App Store).

## Sign-in and the biometric lock

- First sign-in uses email and the temporary password from the admin, then forces a new one (10 characters or more).
- The refresh token is the only thing kept on the phone, in `flutter_secure_storage`; Supabase's own session storage is switched off.
  - **Strong** phones (Android Class 3, Face ID / Touch ID): the token is encrypted with a key that only a strong biometric opens, once per app process. The device PIN is refused.
  - **Weak** phones (Android Class 2): encrypted storage, with the biometric prompt as the gate.
  - No biometric enrolled: the app will not keep a session ("Ative a impressão digital ou o rosto no telemóvel…").
- The app locks on every cold start and after 5 minutes in the background. 5 failed attempts send the coach back to email and password.
- A session revoked from the panel sends the app to sign-in with "A sua sessão terminou. Entre de novo."
- Android needs version 9 (API 28) or later; backups of app data are off.
- To reset a phone: sign out from the app, or clear the app's data in Android settings.

## Time

All dates and times are shown in Europe/Lisbon (`lib/util/lisbon_time.dart`, EU summer-time rule), so "Hoje" is the
club's day even on a phone set to another timezone.
