import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'app.dart';
import 'push_notifications.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
    await initializePushNotifications();
  } catch (error, stack) {
    debugPrint('Firebase/FCM initialization failed: $error');
    debugPrintStack(stackTrace: stack);
  }
  runApp(const SatriaPlayApp());
}
