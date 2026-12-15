import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

final rootScaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

@pragma('vm:entry-point')
Future<void> firebaseBackgroundHandler(RemoteMessage _message) async {
  await Firebase.initializeApp();
}

Future<void> initializePushNotifications() async {
  FirebaseMessaging.onBackgroundMessage(firebaseBackgroundHandler);
  final messaging = FirebaseMessaging.instance;
  await messaging.requestPermission(alert: true, badge: true, sound: true);
  await messaging.subscribeToTopic('satriaplay_news');
  FirebaseMessaging.onMessage.listen((message) {
    final notification = message.notification;
    final title = notification?.title ?? message.data['title']?.toString();
    final body = notification?.body ?? message.data['body']?.toString();
    if (title == null && body == null) return;
    rootScaffoldMessengerKey.currentState?.showSnackBar(
      SnackBar(
        content: Text([title, body].whereType<String>().where((x) => x.isNotEmpty).join('\n')),
        duration: const Duration(seconds: 5),
      ),
    );
  });
}
