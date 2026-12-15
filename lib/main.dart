import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/data/home_cache_store.dart';
import 'core/security/network_security_guard.dart';
import 'core/services/fcm_notification_service.dart';
import 'core/theme/omnime_theme.dart';
import 'core/widgets/liquid_glass.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) {
    HttpOverrides.global = OmnimeSecureHttpOverrides();
    await SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
      DeviceOrientation.portraitUp,
    ]);
  }
  NetworkSecurityService.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(OmnimeTheme.systemOverlayStyle);

  // Inspect VPN/Proxy state BEFORE Firebase starts any Firestore gRPC connections.
  final initialSecurity = await NetworkSecurityService.checkNow();

  await Future.wait<void>([
    Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    ).then((_) async {
      if (!kIsWeb) {
        FirebaseMessaging.onBackgroundMessage(omnimeFcmBackgroundHandler);
        await FcmNotificationService.initialize();
      }
      if (initialSecurity.isBlocked) {
        await NetworkSecurityService.syncFirestoreNetworkState(true);
      }
    }).catchError((Object _) {}),
    HomeCacheStore.preload(),
    LiquidGlassShaderCache.ensureLoaded().then((_) {}),
  ]);

  runApp(
    const ProviderScope(
      child: OmnimeApp(),
    ),
  );
}
