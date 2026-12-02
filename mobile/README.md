# vpnexues_partner

A new Flutter project.

## Firebase on Flutter Web

Android reads its Firebase settings from `android/app/google-services.json`.
Web requires the settings for a registered Web app in the Firebase Console.
Copy that app's `apiKey`, `appId`, and `authDomain`, then provide them at run
time:

```powershell
flutter run -d chrome `
  --dart-define=FIREBASE_WEB_API_KEY=<web-api-key> `
  --dart-define=FIREBASE_WEB_APP_ID=<web-app-id> `
  --dart-define=FIREBASE_WEB_AUTH_DOMAIN=<web-auth-domain> `
  --dart-define=API_BASE_URL=http://localhost:8080
```

For a release build, pass the same defines to `flutter build web`. Do not use an
Android app ID for `FIREBASE_WEB_APP_ID`. The backend must also have Firebase
Admin credentials and `APP_FIREBASE_ENABLED=true` to exchange verified phone
sign-ins for partner sessions. In Firebase Console, enable **Phone** under
Authentication > Sign-in method and add the local host (`localhost`) under
Authentication > Settings > Authorized domains. Web phone authentication uses
Firebase's browser reCAPTCHA verifier; allow the verifier and browser storage
to run. Production must use the deployed HTTPS domain added to the same list.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
