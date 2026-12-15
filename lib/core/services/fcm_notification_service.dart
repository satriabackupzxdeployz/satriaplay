import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode, kIsWeb;

import 'system_notification_service.dart';

/// Top-level FCM background message handler required by `firebase_messaging`.
/// When messages carry a `notification` payload, Android displays them directly
/// in the system tray even while the app is killed; this handler ensures
/// data-only messages are also handled cleanly without crashing.
@pragma('vm:entry-point')
Future<void> omnimeFcmBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (_) {}
}

/// Manages Firebase Cloud Messaging (FCM) topic subscriptions, foreground
/// rich-notification rendering, and notification-tap deep-link routing.
abstract final class FcmNotificationService {
  static const String releasesTopic = 'satriaplay_news';

  static bool _initialized = false;
  static bool? _lastSubscribedState;
  static void Function(String route)? _openRouteHandler;
  static String? _pendingRoute;
  static StreamSubscription<RemoteMessage>? _onMessageSub;
  static StreamSubscription<RemoteMessage>? _onOpenedAppSub;

  static void setOpenRouteHandler(void Function(String route) handler) {
    _openRouteHandler = handler;
    final pending = _pendingRoute;
    if (pending != null && pending.isNotEmpty) {
      _pendingRoute = null;
      handler(pending);
    }
  }

  /// Initializes FCM listeners and requests/checks permission. Safe to call
  /// multiple times and safe when Firebase is unavailable (e.g. widget tests).
  static Future<void> initialize() async {
    if (_initialized || kIsWeb || Firebase.apps.isEmpty) return;
    _initialized = true;

    try {
      final messaging = FirebaseMessaging.instance;

      // Handle foreground pushes via our rich native notification builder so
      // posters/banners and deduplication stay consistent with app style.
      _onMessageSub = FirebaseMessaging.onMessage.listen((message) {
        unawaited(_handleForegroundMessage(message));
      });

      // Handle taps when the app is resumed from background via an FCM push.
      _onOpenedAppSub = FirebaseMessaging.onMessageOpenedApp.listen((message) {
        _dispatchRouteFromMessage(message);
      });

      // Handle cold-launch tap from a terminated state.
      final initialMessage = await messaging.getInitialMessage();
      if (initialMessage != null) {
        _dispatchRouteFromMessage(initialMessage);
      }

      if (kDebugMode) {
        final token = await messaging.getToken().catchError((_) => null);
        debugPrint('[FCM] initialized (hasToken=${token != null && token.isNotEmpty})');
      }
    } catch (err) {
      if (kDebugMode) {
        debugPrint('[FCM] initialize error: $err');
      }
    }
  }

  /// Keeps the device subscribed to `satriaplay_news` iff episode reminders are enabled.
  static Future<void> syncTopicSubscription({required bool enabled}) async {
    if (kIsWeb || Firebase.apps.isEmpty) return;
    if (_lastSubscribedState == enabled) return;
    try {
      final messaging = FirebaseMessaging.instance;
      if (enabled) {
        await messaging.subscribeToTopic(releasesTopic);
      } else {
        await messaging.unsubscribeFromTopic(releasesTopic);
      }
      _lastSubscribedState = enabled;
      if (kDebugMode) {
        debugPrint('[FCM] topic $releasesTopic ${enabled ? "subscribed" : "unsubscribed"}');
      }
    } catch (err) {
      if (kDebugMode) {
        debugPrint('[FCM] topic sync error: $err');
      }
    }
  }

  static Future<void> _handleForegroundMessage(RemoteMessage message) async {
    final data = message.data;
    final title = (message.notification?.title ?? data['title'] ?? '').toString().trim();
    final body = (message.notification?.body ?? data['body'] ?? '').toString().trim();
    if (title.isEmpty || body.isEmpty) return;

    final stableKey = (data['stable_key'] ?? message.messageId ?? 'fcm:${title.hashCode}')
        .toString()
        .trim();
    final route = _extractRoute(data);
    final posterUrl = (data['poster_url'] ?? message.notification?.android?.imageUrl)
        ?.toString()
        .trim();

    await SystemNotificationService.showNotification(
      stableKey: stableKey,
      title: title,
      body: body,
      subText: 'Rilis Baru',
      posterUrl: posterUrl,
      bannerUrl: posterUrl,
      route: route,
    );
  }

  static void _dispatchRouteFromMessage(RemoteMessage message) {
    final route = _extractRoute(message.data);
    if (route == null || route.isEmpty) return;
    final handler = _openRouteHandler;
    if (handler != null) {
      handler(route);
    } else {
      _pendingRoute = route;
    }
  }

  static String? _extractRoute(Map<String, dynamic> data) {
    final rawRoute = data['route']?.toString().trim();
    if (rawRoute != null && rawRoute.startsWith('/')) {
      return rawRoute;
    }
    final animeId = data['anime_id']?.toString().trim();
    if (animeId != null && animeId.isNotEmpty) {
      return '/anime/${Uri.encodeComponent(animeId)}';
    }
    return null;
  }

  static Future<void> dispose() async {
    await _onMessageSub?.cancel();
    await _onOpenedAppSub?.cancel();
    _onMessageSub = null;
    _onOpenedAppSub = null;
    _initialized = false;
  }
}
