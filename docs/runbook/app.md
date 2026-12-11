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

## Time

All dates and times are shown in Europe/Lisbon (`lib/util/lisbon_time.dart`, EU summer-time rule), so "Hoje" is the
club's day even on a phone set to another timezone.
