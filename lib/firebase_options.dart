import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

/// Firebase client configuration for the isolated `ruella-prod` project.
/// Public project identifiers only — never contains admin credentials or keys.
class DefaultFirebaseOptions {
  static const String googleServerClientId =
      '48930937076-elll1fp3hpq9p4ibbpvshgr1tqokuc06.apps.googleusercontent.com';
  static const String webMeasurementId =
      String.fromEnvironment('GA4_MEASUREMENT_ID');

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        return ios;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not configured for $defaultTargetPlatform.',
        );
    }
  }

  static final FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyAFtHlL2DaXKyxB7H65G9GsjDaLf5h2MNM',
    appId: '1:48930937076:web:eaaa0d9054c6007b2766a1',
    messagingSenderId: '48930937076',
    projectId: 'ruella-prod',
    authDomain: 'ruella-prod.firebaseapp.com',
    storageBucket: 'ruella-prod.firebasestorage.app',
    measurementId: webMeasurementId.isNotEmpty ? webMeasurementId : null,
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyA9vXGYJOsbfu53604gOPCFqw_3qseWNJk',
    appId: '1:48930937076:android:e2b9bdc2182a0aaf2766a1',
    messagingSenderId: '48930937076',
    projectId: 'ruella-prod',
    storageBucket: 'ruella-prod.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyDDb35Ym7p0ZmhZdMn4XBsF1eq5_n3kz3c',
    appId: '1:48930937076:ios:1f96943a4ce1c4812766a1',
    messagingSenderId: '48930937076',
    projectId: 'ruella-prod',
    storageBucket: 'ruella-prod.firebasestorage.app',
    iosClientId:
        '48930937076-u40gpjrusr3o2u08l2dkkphsknmpqtve.apps.googleusercontent.com',
    iosBundleId: 'app.ruella.mobile',
  );
}
