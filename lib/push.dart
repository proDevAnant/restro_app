import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'api.dart';
import 'config.dart';

/// Firebase Cloud Messaging: gets this phone's push token and sends it to the server.
/// Notifications shown while the app is closed are created by Android from the push itself.
class PushService {
  static bool _ready = false;
  static String? token;

  /// Called for pushes that arrive while the app is open: (title, body, data)
  static void Function(String title, String body, Map<String, dynamic> data)? onForeground;

  /// Called when the user taps a notification
  static void Function(Map<String, dynamic> data)? onOpen;

  static Map<String, dynamic>? _initialData;

  static Future<void> init() async {
    if (_ready || !AppConfig.pushConfigured) return;
    try {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: AppConfig.firebaseApiKey,
          appId: AppConfig.firebaseAppId,
          messagingSenderId: AppConfig.firebaseSenderId,
          projectId: AppConfig.firebaseProjectId,
        ),
      );
      final fm = FirebaseMessaging.instance;
      await fm.requestPermission(alert: true, badge: true, sound: true);
      token = await fm.getToken();
      fm.onTokenRefresh.listen((t) {
        token = t;
        register();
      });
      FirebaseMessaging.onMessage.listen((m) {
        final n = m.notification;
        final data = Map<String, dynamic>.from(m.data);
        onForeground?.call(n?.title ?? (data['title'] ?? '').toString(), n?.body ?? (data['body'] ?? '').toString(), data);
      });
      FirebaseMessaging.onMessageOpenedApp.listen((m) => onOpen?.call(Map<String, dynamic>.from(m.data)));
      final first = await fm.getInitialMessage();
      if (first != null) _initialData = Map<String, dynamic>.from(first.data);
      _ready = true;
    } catch (e) {
      // Push is optional – the app keeps working without it.
      _ready = false;
    }
  }

  /// Notification that opened the app from a closed state (read once)
  static Map<String, dynamic>? takeInitial() {
    final d = _initialData;
    _initialData = null;
    return d;
  }

  /// Send the token to the server for the logged-in user
  static Future<void> register() async {
    final t = token;
    if (t == null || Api.instance.token == null) return;
    try {
      await Api.instance.post('push/register', {'token': t, 'platform': 'android'});
    } catch (_) {}
  }
}
