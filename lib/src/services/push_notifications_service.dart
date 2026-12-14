import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class PushNotificationsService {
  static final instance = PushNotificationsService._();
  PushNotificationsService._();

  final _messaging = FirebaseMessaging.instance;
  final _local = FlutterLocalNotificationsPlugin();
  StreamSubscription<String>? _refresh;
  StreamSubscription<RemoteMessage>? _foreground;
  String? _uid;
  String? _token;

  DocumentReference<Map<String, dynamic>> _ref(String uid, String token) =>
      FirebaseFirestore.instance.collection('Users').doc(uid).collection('PushTokens')
          .doc(base64Url.encode(utf8.encode(token)).replaceAll('=', ''));

  Future<void> start(String uid) async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) return;
    _uid = uid;
    try {
      await _local.initialize(const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
      ));
      const channel = AndroidNotificationChannel('lapareel_activity', 'Lapareel activity',
          description: 'Likes, comments, follows and video updates', importance: Importance.high, playSound: true);
      await _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.createNotificationChannel(channel);
      final permission = await _messaging.requestPermission(alert: true, badge: true, sound: true);
      if (permission.authorizationStatus == AuthorizationStatus.denied || _uid != uid) return;
      await _messaging.setForegroundNotificationPresentationOptions(alert: true, badge: true, sound: true);
      await _refresh?.cancel();
      _refresh = _messaging.onTokenRefresh.listen((token) => _save(uid, token));
      if (!Platform.isIOS || await _messaging.getAPNSToken() != null) {
        final token = await _messaging.getToken();
        if (token != null) await _save(uid, token);
      }
      await _foreground?.cancel();
      _foreground = FirebaseMessaging.onMessage.listen((message) {
        if (!Platform.isAndroid || message.notification == null) return;
        _local.show(message.messageId.hashCode & 0x7fffffff,
          message.notification!.title, message.notification!.body,
          const NotificationDetails(android: AndroidNotificationDetails(
            'lapareel_activity', 'Lapareel activity', channelDescription: 'Likes, comments, follows and video updates',
            importance: Importance.high, priority: Priority.high, playSound: true)));
      });
    } catch (error) {
      debugPrint('Push notification setup failed: $error');
    }
  }

  Future<void> _save(String uid, String token) async {
    if (_uid != uid || FirebaseAuth.instance.currentUser?.uid != uid) return;
    final old = _token;
    await _ref(uid, token).set({'token': token, 'updatedAt': FieldValue.serverTimestamp()});
    if (_uid != uid || FirebaseAuth.instance.currentUser?.uid != uid) {
      await _ref(uid, token).delete();
      return;
    }
    _token = token;
    if (old != null && old != token) await _ref(uid, old).delete();
  }

  Future<void> signOut() async {
    final uid = _uid;
    final token = _token;
    _uid = null;
    _token = null;
    await _refresh?.cancel();
    await _foreground?.cancel();
    if (uid != null && token != null) await _ref(uid, token).delete();
  }
}
