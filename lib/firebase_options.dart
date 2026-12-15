import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;

/// Generated from the SatriaPlay Android Firebase client configuration.
abstract final class DefaultFirebaseOptions {
  static const String webClientId = '';

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError('Firebase belum dikonfigurasi untuk Web.');
    }
    if (defaultTargetPlatform == TargetPlatform.android) return android;
    throw UnsupportedError('Firebase hanya dikonfigurasi untuk Android.');
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyC-i8rcmKPh9TUlQvUYx3CO-AmQdhYgWPY',
    appId: '1:707474466567:android:15e5c43cf1540dfa3f87a2',
    messagingSenderId: '707474466567',
    projectId: 'satriaplay-f73c2',
    storageBucket: 'satriaplay-f73c2.firebasestorage.app',
  );
}
