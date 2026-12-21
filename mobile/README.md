# vpnexues_partner

A new Flutter project.

## Firebase on Flutter Web

Android reads its Firebase settings from `android/app/google-services.json`.
Web uses the settings for the registered **VPNexues Web** app
(`1:850952355071:web:eeb2e4d588a2093290e0ca`), which are built into
`lib/core/firebase_web_options.dart`, so a plain run works without extra flags:

```powershell
flutter run -d chrome
```

To point the app at a local backend instead of the deployed one:

```powershell
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8080/api
```

The built-in Web config can be overridden with
`--dart-define=FIREBASE_WEB_API_KEY=...`, `FIREBASE_WEB_APP_ID=...` and
`FIREBASE_WEB_AUTH_DOMAIN=...`. Do not use an Android app ID for
`FIREBASE_WEB_APP_ID`. The backend must also have Firebase Admin credentials to
exchange verified phone sign-ins for partner sessions. In Firebase Console,
enable **Phone** under Authentication > Sign-in method and add the local host
(`localhost`, `127.0.0.1`) under Authentication > Settings > Authorized domains.
Web phone authentication uses Firebase's browser reCAPTCHA verifier; allow the
verifier and browser storage to run. Test numbers configured in Firebase
Console (for example `+91 30055 51234` / code `123456`) do not consume SMS quota.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
