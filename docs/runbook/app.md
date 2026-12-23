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

## Releasing (Android)

A release is a git tag. CI (`.github/workflows/release-app.yml`) builds the signed APK, checks it was signed with
the club's key, uploads it to the public Storage bucket `releases` and points `app_config` at it, which shows
"Nova versão disponível" on older phones.

**One-time set-up (the club's upload key)**

1. On your own computer, create the keystore and keep two copies somewhere safe (password manager plus an offline
   copy). If it is lost, installed phones cannot update and every coach must uninstall and reinstall.
   ```bash
   keytool -genkeypair -keystore gestor-atletas-upload.jks -storetype PKCS12 -alias upload \
     -keyalg RSA -keysize 4096 -validity 10000 -dname "CN=Gestor de Atletas, O=<club>, C=PT"
   keytool -list -v -keystore gestor-atletas-upload.jks | grep SHA256   # certificate fingerprint
   base64 -w0 gestor-atletas-upload.jks > keystore.b64                   # macOS: base64 -i … -o keystore.b64
   ```
2. In GitHub → Settings → Environments, create the environment `release` (optionally with "Required reviewers"
   so every release waits for your approval) and add:
   - secrets `ANDROID_KEYSTORE_BASE64` (contents of `keystore.b64`), `ANDROID_KEYSTORE_PASSWORD`,
     `ANDROID_KEY_ALIAS` (`upload`), `ANDROID_KEY_PASSWORD`;
   - secrets `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` of the project the phones use. This is the only
     place the service-role key is kept; it never goes into the app or the web panel;
   - variable `ANDROID_CERT_SHA256` = the fingerprint from step 1 (the workflow refuses any other certificate).
3. Delete `keystore.b64`. Never commit the keystore or `app/android/key.properties` (both are git-ignored).

The release APK is built for **arm64 only** (`--target-platform android-arm64`): a universal APK is over the
50 MB upload limit of the Supabase free plan. 32-bit-only phones (rare, very cheap Android Go models) cannot install it.

**Each release**

1. Raise `version:` in `app/pubspec.yaml` (e.g. `0.2.0+2`: the number after `+` must go up every time).
2. Commit, then tag and push: `git tag app-v0.2.0 && git push origin app-v0.2.0`. The tag must equal the version.
3. The workflow summary shows the download link. Phones on an older version see the banner.
   An existing version is never overwritten: to fix a bad build, release the next version.

To build a signed APK locally, put `storeFile`, `storePassword`, `keyAlias` and `keyPassword` in
`app/android/key.properties`. Without that file `flutter build apk --release` signs with the debug key (local use
only); with `REQUIRE_RELEASE_SIGNING=true` it fails instead, which is what CI uses.

`tool/publish_apk_test.sh` tests the publishing step against the local stack (from the repo root, after
`eval "$(npx supabase status -o env | sed 's/^/export /')"`).

**New version banner.** Phones running an older version (numeric comparison, so 1.10.0 > 1.9.0) show
"Nova versão disponível" with a "Descarregar" link. The banner stays hidden while `latest_app_version` is `0.0.0`,
when `apk_url` is not an http(s) link, when the read fails, and on iPhones (they update through TestFlight /
App Store). To point phones at a build by hand, set both rows of `app_config` as admin:

```sql
update app_config set value = '1.2.0' where key = 'latest_app_version';       -- pubspec version, without +build
update app_config set value = 'https://…/gestor-atletas-1.2.0.apk' where key = 'apk_url';  -- http(s) link
```

## iPhone (TestFlight)

Not automated yet: it needs a Mac with Xcode and the club's Apple Developer Program membership (99 USD/year).
Bundle id `pt.gestoratletas.gestorAtletas`, display name "Gestor de Atletas", Face ID text
"Para desbloquear a aplicação com o seu rosto.".

1. On the Mac: `cd app && flutter build ipa --release` (Xcode signs with the team chosen in Runner → Signing).
2. Upload the `.ipa` from `build/ios/ipa/` with Apple's Transporter app (or Xcode → Organizer → Distribute).
3. In App Store Connect → TestFlight, add the coaches as testers; they install through the TestFlight app.

Once the account exists, the same steps can move to a `macos` job in `release-app.yml` with an App Store Connect
API key in the `release` environment.

## Real-device check (before the coaches use it)

Run on two Android phones (one fingerprint, one face) and one iPhone, with the release build. Write the date,
phone model, OS version and result next to each line.

| # | Check | Expected |
|---|---|---|
| 1 | Install from the release link / TestFlight, open, tap **Ler código QR** and scan the QR in Definições do clube (also try pasting the text code, and denying the camera) | Club name shown, sign-in screen; with the camera denied, a message to allow it or type the code |
| 2 | First sign-in with the temporary password | Forced new password (≥ 10 characters), then the biometric prompt |
| 3 | Close the app fully and reopen | Biometric prompt before anything is shown; device PIN alone does not unlock |
| 4 | Leave the app in the background for 4 minutes, return | Still unlocked |
| 5 | Leave it for 6 minutes, return | Locked, biometric prompt |
| 6 | Fail the biometric 5 times | Back to email + password |
| 7 | Remove all enrolled fingerprints/faces on the phone, reopen | "Sign in again" path, no access; signing in again asks for a pattern |
| 7a | On a phone with no fingerprint or face: sign in | Draw a pattern of 5+ dots twice; then add the app to the authenticator ("Abrir na app autenticadora" or copy the key) and type its code; the app opens; the panel shows "padrão" under Biometria. A coach who already uses the panel skips the authenticator step |
| 7b | Same phone, online: close and reopen | Asks for the authenticator code, no pattern, no biometric prompt; the right code opens the app |
| 7c | Same phone, airplane mode: close and reopen | Asks for the pattern; the right pattern opens the app |
| 7d | Same phone: 5 wrong codes or patterns in total, closing the app between tries | Back to email + password after the fifth, not later |
| 8 | Admin revokes the coach's sessions in the panel (Treinadores → Repor palavra-passe or Desativar) | "A sua sessão terminou. Entre de novo." at the next action |
| 9 | Airplane mode at the pool: mark attendance, save | "Por enviar (sem rede)"; marks kept after closing the app |
| 10 | Back online, open Semana | Marks sent; the panel shows them |
| 11 | Incoming call while the biometric prompt is open, then return | Lock shown again; nothing visible behind it |
| 12 | Phone set to another time zone | "Hoje" and the sessions still follow Lisbon |
| 13 | Exportar → share the .xlsx; Relatório → share the PDF | Files open in Excel / a PDF viewer; the PDF has no NIF, address, email or medical notes |
| 14 | A newer release published | "Nova versão disponível" with a working download link (Android) |

## Sign-in and the biometric lock

- First sign-in uses email and the temporary password from the admin, then forces a new one (10 characters or more).
- The refresh token is the only thing kept on the phone, in `flutter_secure_storage`; Supabase's own session storage is switched off.
  - **Strong** phones (Android Class 3, Face ID / Touch ID): the token is encrypted with a key that only a strong biometric opens, once per app process. The device PIN is refused.
  - **Weak** phones (Android Class 2): encrypted storage, with the biometric prompt as the gate.
  - **Phones without fingerprint or face** (mode `pattern`): after sign-in the coach draws a pattern of 5 or more dots, just for this app, twice, then adds the app to their authenticator app (the same Supabase TOTP factor the web panel uses; a coach who already has one skips this). To unlock, the app first checks that the backend answers (`/auth/v1/health`, 3 s): if it does, it asks for the authenticator code, which Supabase checks; if not, it asks for the pattern. The token is in encrypted storage with the code or pattern as the gate; only a salted PBKDF2 hash of the pattern is kept. Wrong codes and patterns count together, on the phone, so closing the app does not reset the count. "Esqueci-me do padrão" goes back to email and password.
  - Biometrics removed from a biometric phone: signed out ("A impressão digital ou o rosto deixou de estar ativo…"); the next sign-in picks the pattern.
- The app locks on every cold start and after 5 minutes in the background. 5 failed attempts send the coach back to email and password.
- A session revoked from the panel sends the app to sign-in with "A sua sessão terminou. Entre de novo."
- Android needs version 9 (API 28) or later; backups of app data are off.
- To reset a phone: sign out from the app, or clear the app's data in Android settings.

## Time

All dates and times are shown in Europe/Lisbon (`lib/util/lisbon_time.dart`, EU summer-time rule), so "Hoje" is the
club's day even on a phone set to another timezone.
