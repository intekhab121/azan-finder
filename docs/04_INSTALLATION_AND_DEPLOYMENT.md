# SMART MASJID NETWORK — Installation, Configuration & Deployment Guide

## 1. Prerequisites
- **Flutter SDK**: `>= 3.24` (Dart `>= 3.4`)
- **Node.js**: `>= 20.x`
- **Firebase CLI**: `npm install -g firebase-tools`
- **FlutterFire CLI**: `dart pub global activate flutterfire_cli`
- **Android Studio / Xcode** for mobile builds

---

## 2. Backend Setup (Firebase)

1. Create a Firebase project in [Firebase Console](https://console.firebase.google.com).
2. Enable:
   - **Authentication**: Email/Password, Phone OTP, Google Sign-In
   - **Cloud Firestore**: Production mode (Indian region `asia-south1` recommended for low latency)
   - **Firebase Storage**
   - **Firebase Cloud Messaging (FCM)**
3. Deploy Firestore rules, indexes, and Storage rules:
   ```powershell
   cd "e:\azan finder\backend"
   firebase login
   firebase use --add
   firebase deploy --only firestore:rules,firestore:indexes,storage
   ```
4. Install and test Cloud Functions:
   ```powershell
   cd "e:\azan finder\backend\functions"
   npm install
   npm test
   npm run build
   ```
5. Configure server-side secrets (never stored in Flutter code):
   ```powershell
   firebase functions:secrets:set GOOGLE_PLACES_SERVER_KEY
   firebase functions:secrets:set GEMINI_API_KEY
   firebase deploy --only functions
   ```
   *(Note: If `GEMINI_API_KEY` is omitted, the AI assistant still works at \$0 using the built-in deterministic intent router.)*

---

## 3. Flutter Mobile App Setup

1. Configure FlutterFire in `mobile/`:
   ```powershell
   cd "e:\azan finder\mobile"
   flutter pub get
   flutterfire configure
   ```
2. Configure Google Maps SDK key safely (not committed to source):
   - **Android**: Add `MAPS_API_KEY=YOUR_RESTRICTED_ANDROID_KEY` in `mobile/android/local.properties` and reference it in `mobile/android/app/build.gradle`:
     ```groovy
     manifestPlaceholders += [MAPS_API_KEY: project.findProperty("MAPS_API_KEY") ?: ""]
     ```
   - **iOS**: Provide your restricted iOS Maps API key in `AppDelegate.swift` via `GMSServices.provideAPIKey(...)` from a gitignored `Secrets.xcconfig`.
3. Run automated Flutter tests:
   ```powershell
   cd "e:\azan finder\mobile"
   flutter test
   ```
4. Run on device/emulator:
   ```powershell
   flutter run
   ```

---

## 4. Known Limitations & Operational Notes
- **Notifications on OEM Android devices (Xiaomi, Vivo, Oppo, Realme)**: Users may need to allow "Autostart" / disable aggressive battery optimization in Android settings. Do Not Disturb / Silent mode cannot be bypassed programmatically without OS-level user override.
- **Google Places API Quota**: Even with 15-minute geohash tile caching, high search volume requires a Google Cloud billing account (covered initially by Google Cloud free trial / monthly Maps credit).
- **LED / Hardware Displays**: Strictly excluded from scope per project specification.
