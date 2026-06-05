import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class FirebaseConfig {
  static FirebaseOptions get firebaseOptions {
    return FirebaseOptions(
      apiKey: dotenv.env['FIREBASE_API_KEY']!,
      appId: dotenv.env['FIREBASE_APP_ID']!,
      messagingSenderId: dotenv.env['FIREBASE_MESSAGING_SENDER_ID']!,
      projectId: dotenv.env['FIREBASE_PROJECT_ID']!,
      storageBucket: dotenv.env['FIREBASE_STORAGE_BUCKET']!,
      // Android specific
      androidClientId: dotenv.env['FIREBASE_ANDROID_CLIENT_ID'],
      // iOS specific  
      iosClientId: dotenv.env['FIREBASE_IOS_CLIENT_ID'],
      iosBundleId: dotenv.env['FIREBASE_IOS_BUNDLE_ID'],
    );
  }

  static Future<void> initialize() async {
    await Firebase.initializeApp(
      options: firebaseOptions,
    );
  }
}
