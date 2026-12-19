// Firebase project: dotgo-d9994. Android values come from google-services.json.
// iOS values are filled in once an iOS app is registered (needs a GoogleService-Info.plist).
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError('Dot Go runs on Android, iOS and the web.');
    }
  }

  /// Used when the app runs in a browser (`flutter run -d chrome`). It reuses the
  /// Android app's key; Auth and Firestore accept it from localhost.
  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyAnFk-6dw2R1jPSDf3qw1E1dms65ut9xNc',
    appId: '1:582390385757:android:0b58343ff88c9d9fc551b4',
    messagingSenderId: '582390385757',
    projectId: 'dotgo-d9994',
    authDomain: 'dotgo-d9994.firebaseapp.com',
    storageBucket: 'dotgo-d9994.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAnFk-6dw2R1jPSDf3qw1E1dms65ut9xNc',
    appId: '1:582390385757:android:0b58343ff88c9d9fc551b4',
    messagingSenderId: '582390385757',
    projectId: 'dotgo-d9994',
    storageBucket: 'dotgo-d9994.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'REPLACE_ME',
    appId: 'REPLACE_ME',
    messagingSenderId: '582390385757',
    projectId: 'dotgo-d9994',
    iosBundleId: 'com.dotgo.dotgo',
  );
}
