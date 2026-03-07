import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Default [FirebaseOptions] for use with your Firebase apps.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    // Return same options for all platforms since we extracted it from web env
    // and it usually works generically for realtime DB, auth, and firestore
    // across apps if strict native restrictions are not enabled.
    return const FirebaseOptions(
      apiKey: 'AIzaSyCl6hKXBYp1yuyjdJaITLASUbr6Y5hqBZM',
      appId: '1:369562084730:web:94e00de30c947cc45522c3',
      messagingSenderId: '369562084730',
      projectId: 'crop-care-10fe6',
      authDomain: 'crop-care-10fe6.firebaseapp.com',
      databaseURL: 'https://crop-care-10fe6-default-rtdb.firebaseio.com',
      storageBucket: 'crop-care-10fe6.firebasestorage.app',
    );
  }
}
