# DockHub

Docs, Sheets & Slides — unified in one neo-brutalist Flutter app.

Authenticates with Google, lists your Drive files, and provides built-in editors for documents, spreadsheets, and presentations.

## Features

- **Google Drive integration** — browse, search, create, and rename your Docs/Sheets/Slides
- **Built-in rich text editor** — format documents with flutter_quill, backup to Drive
- **Spreadsheet editor** — grid with formulas (`=SUM`, `=AVERAGE`, etc.), cell formatting, sheet tabs
- **Slide editor** — drag-and-drop elements, themes, speaker notes, full-screen present mode
- **Offline drafts** — create and edit documents without internet, sync when connected
- **Receives files from other apps** — open `.docx`, `.txt`, `.rtf`, `.csv`, `.md` from any app
- **Neo-brutalist theme** — bold borders, hard shadows, yellow accents, light & dark modes

## Prerequisites

- Flutter SDK 3.11+ ([install guide](https://docs.flutter.dev/get-started/install))
- A Google Cloud project with Firebase enabled
- Android (API 23+) or iOS (13.0+) device/emulator

## Setup

### 1. Create a Firebase project

Go to the [Firebase Console](https://console.firebase.google.com/) and create a new project (or reuse an existing one).

### 2. Register Android & iOS apps

| Platform | Step |
|----------|------|
| **Android** | Add an Android app with package name `com.dockhub.dockhub` or your own. Download `google-services.json` and place it at `android/app/google-services.json`. |
| **iOS** | Add an iOS app with bundle ID `com.dockhub`. Download `GoogleService-Info.plist` and place it at `ios/Runner/GoogleService-Info.plist`. |

### 3. Enable Auth providers

In Firebase Console → Authentication → Sign-in method, enable:
- **Email/Password**
- **Google** — you'll need the **Web client ID** from the next step

### 4. Enable Google APIs

Go to [Google Cloud Console](https://console.cloud.google.com/apis/library) and enable these APIs:

- Google Drive API
- Google Docs API
- Google Sheets API
- Google Slides API
- Identity Toolkit API (required by Firebase Auth)

### 5. Create OAuth credentials

In Google Cloud Console → APIs & Services → Credentials → Create Credentials → OAuth Client ID:

| Platform | Instructions |
|----------|-------------|
| **Android** | Type: Android App. Use your package name and the **SHA-1 fingerprint** from `keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android`. |
| **iOS** | Type: iOS App. Use your bundle ID. Download the resulting `GoogleService-Info.plist` (this is the same file from step 2). |
| **Web** | Type: Web application. Copy the generated **Client ID** — this is your `WEB_CLIENT_ID`. |

> **Note for iOS:** The OAuth client ID from the iOS credential needs to be set in two places:
> - `ios/Runner/Info.plist` → `CFBundleURLSchemes` array (as `com.googleusercontent.apps.<CLIENT_ID>`)
> - `lib/services/google_auth_service.dart:22` → `_iosClientId` constant

### 6. Configure Firebase options

Run the FlutterFire CLI to auto-generate the config:

```bash
dart pub global activate flutterfire_cli
flutterfire configure --project=YOUR_FIREBASE_PROJECT_ID
```

This creates `lib/config/firebase_options.dart`. **This file contains API keys — it is gitignored.**

If you prefer to write it by hand, use this template populated with values from Firebase Console → Project Settings:

```dart
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) throw UnsupportedError('Web not configured.');
    switch (defaultTargetPlatform) {
      case TargetPlatform.android: return android;
      case TargetPlatform.iOS: return ios;
      default: throw UnsupportedError('Platform not supported.');
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: '...',
    appId: '...',
    messagingSenderId: '...',
    projectId: '...',
    storageBucket: '...',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: '...',
    appId: '...',
    messagingSenderId: '...',
    projectId: '...',
    storageBucket: '...',
    iosBundleId: 'com.dockhub',
    iosClientId: '...', // iOS OAuth client ID
  );
}
```

### 7. (Optional) Configure .env

Copy `.env.example` to `.env` and fill in your values for reference. The app reads Firebase config from `firebase_options.dart`, not from env vars.

## Build & Run

```bash
flutter pub get
flutter run
```

For a release build:

```bash
flutter build apk --release   # Android
flutter build ios --release   # iOS
```

> You must have the Firebase config files (`google-services.json` for Android, `GoogleService-Info.plist` for iOS) in place before building.

## Files you need (gitignored)

These files must exist locally but are NEVER committed:

| File | Where to get it |
|------|----------------|
| `android/app/google-services.json` | Firebase Console → Android app → Download |
| `ios/Runner/GoogleService-Info.plist` | Firebase Console → iOS app → Download |
| `lib/config/firebase_options.dart` | `flutterfire configure` or hand-written (see above) |
| `.env` | Copy `.env.example` — purely for local reference |

## Project Structure

```
lib/
├── config/
│   ├── firebase_options.dart   # Firebase config (gitignored)
│   ├── routes.dart             # GoRouter setup
│   ├── theme.dart              # Neo-brutalist light/dark themes
│   └── constants.dart          # Colors, strings, shared keys
├── models/
│   ├── app_user.dart
│   ├── app_type.dart           # enum: docs, sheets, slides
│   ├── drive_file.dart
│   └── ...
├── providers/                  # Riverpod state & async providers
├── screens/
│   ├── auth/                   # Splash, onboarding, login, register
│   ├── home/                   # Shell with bottom nav, recent tab
│   ├── docs/                   # Document list & editor
│   ├── sheets/                 # Spreadsheet list & grid editor
│   ├── slides/                 # Slide list & presentation editor
│   └── settings/               # Profile, appearance, about
├── services/
│   ├── auth_service.dart       # Firebase email/password auth
│   ├── google_auth_service.dart# Google Sign-In + OAuth tokens
│   ├── drive_service.dart      # Google Drive API (CRUD + export/import)
│   └── incoming_file_handler.dart  # Share intents from other apps
├── widgets/                    # NeoCard, NeoButton, NeoTextField, etc.
└── main.dart                   # App entry point
```

## Dependencies

| Package | Purpose |
|---------|---------|
| `firebase_core` / `firebase_auth` | Firebase setup & email auth |
| `google_sign_in` | Google OAuth |
| `googleapis` | Google Drive API |
| `flutter_quill` | Rich text editor for documents |
| `webview_flutter` | Sheets/Slides WebView fallback |
| `go_router` | Declarative routing |
| `flutter_riverpod` | State management |
| `receive_sharing_intent` | Open files from other apps |
| `flutter_secure_storage` | OAuth token persistence |
| `cloud_firestore` | User profile storage |
| `share_plus` | Share files from the app |

## License

MIT
