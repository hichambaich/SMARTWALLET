
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

class FirebaseService {
  static final FlutterLocalNotificationsPlugin _localNotificationsPlugin = FlutterLocalNotificationsPlugin();

  static Future<void> initialize() async {
    await Firebase.initializeApp();
    
    // 1. إعداد الإشعارات المحلية للعرض والتطبيق مفتوح
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const InitializationSettings initializationSettings =
        InitializationSettings(android: initializationSettingsAndroid);
    await _localNotificationsPlugin.initialize(initializationSettings);

    // 2. طلب الإذن وجلب التوكن
    FirebaseMessaging messaging = FirebaseMessaging.instance;
    await messaging.requestPermission(alert: true, badge: true, sound: true);
    String? token = await messaging.getToken();

    // 3. إرسال التوكن للسيرفر
    if (token != null) {
      try {
        await http.post(
          Uri.parse('https://ubuntu-4gb-hel1-2.tail7f4de4.ts.net:10000/api/update_fcm_token'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'user_id': 556, 'fcm_token': token, 'platform': 'android'}),
        );
        debugPrint("Token sent successfully to server.");
      } catch (e) {
        debugPrint("Error sending token: $e");
      }
    }

    // 4. الاستماع للإشعارات أثناء فتح التطبيق (Foreground)
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      RemoteNotification? notification = message.notification;
      AndroidNotification? android = message.notification?.android;

      if (notification != null) {
        _localNotificationsPlugin.show(
          notification.hashCode,
          notification.title,
          notification.body,
          NotificationDetails(
            android: AndroidNotificationDetails(
              'high_importance_channel',
              'High Importance Notifications',
              importance: Importance.max,
              priority: Priority.high,
              icon: android?.smallIcon ?? '@mipmap/ic_launcher',
            ),
          ),
        );
      }
    });
  }

  // ==========================================
  // WEB: Firebase + FCM
  // ==========================================

  static Future<void> _logToServer(String event, [Map<String, dynamic>? extra]) async {
    try {
      await http.post(
        Uri.parse('https://ubuntu-4gb-hel1-2.tail7f4de4.ts.net:10000/api/fcm/log'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'event': event, 'extra': extra ?? {}, 'ts': DateTime.now().toIso8601String()}),
      ).timeout(const Duration(seconds: 5));
    } catch (_) {}
  }

  static Future<void> initializeWeb() async {
    _logToServer("web_init_start");
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: const FirebaseOptions(
            apiKey: "AIzaSyARq899r_0IXHNzMbK2pZzA2eEsXiqb4xw",
            authDomain: "smartwallet-app1.firebaseapp.com",
            projectId: "smartwallet-app1",
            storageBucket: "smartwallet-app1.firebasestorage.app",
            messagingSenderId: "800283166224",
            appId: "1:800283166224:web:4c72ab786f5c1b12e06c95",
            measurementId: "G-4S5JMB2GFQ",
          ),
        );
        debugPrint('[WEB_FB] Firebase initialized for web');
        _logToServer('fb_initialized');
      }

      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      debugPrint('[WEB_FCM] Permission: ${settings.authorizationStatus}');
      _logToServer('permission_${settings.authorizationStatus}');

      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        debugPrint('[WEB_FCM] Notifications denied by user');
        _logToServer('permission_denied');
        return;
      }

      _logToServer('getToken_attempt');
      final token = await messaging.getToken(
        vapidKey: 'BINxypt7J-a4etaWrzlGlj3wznOW0qhZxdOzuz7nRIM7bYkn2PpfM4VA6HZHFAsIZ8qkDdBulWgKCr37ZRJ9ZR4',
      );

      if (token != null && token.isNotEmpty) {
        debugPrint('[WEB_FCM] Token: ${token.substring(0, 20)}...');
        _logToServer('token_ok', {'len': token.length, 'preview': token.substring(0, 20)});
        await _sendWebTokenToServer(token);
      } else {
        debugPrint('[WEB_FCM] No token obtained');
        _logToServer('token_null');
      }

      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        debugPrint('[WEB_FCM] Foreground: ${message.notification?.title}');
      });
    } catch (e, st) {
      debugPrint('[WEB_FCM] Init failed: $e\n$st');
      _logToServer('init_error', {'error': e.toString()});
    }
  }

  static Future<void> _sendWebTokenToServer(String token) async {
    try {
      _logToServer('register_start', {'token_len': token.length});
      final prefs = await SharedPreferences.getInstance();
      final authToken = prefs.getString('auth_token') ?? '';
      if (authToken.isEmpty) {
        debugPrint('[WEB_FCM] No auth token — skipping');
        return;
      }

      // Extract user_id from JWT
      final parts = authToken.split('.');
      final payload = utf8.decode(base64Url.decode(base64Url.normalize(parts[1])));
      final userId = (jsonDecode(payload)['user_id'] as num?)?.toInt();
      if (userId == null) {
        debugPrint('[WEB_FCM] No userId in JWT');
        return;
      }

      final res = await http.post(
        Uri.parse('https://ubuntu-4gb-hel1-2.tail7f4de4.ts.net:10000/api/update_fcm_token'),
        headers: {
          'Authorization': 'Bearer $authToken',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'user_id': userId, 'fcm_token': token, 'platform': 'web'}),
      );
      debugPrint('[WEB_FCM] Register: ${res.statusCode}');
      _logToServer('register_${res.statusCode}');
    } catch (e) {
      debugPrint('[WEB_FCM] Register failed: $e');
      _logToServer('register_error', {'error': e.toString()});
    }
  }
}

