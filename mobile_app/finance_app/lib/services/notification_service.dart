import 'dart:io';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/foundation.dart';

import 'subscription_service.dart';

class NotificationService {
  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized) return;
    try {
      await _requestPermission();
      await _setupLocalNotifications();

      try {
        if (Platform.isIOS) {
          final apnsToken = await _messaging.getAPNSToken();
          if (apnsToken == null) {
            debugPrint('⚠️ APNs unavailable (Simulator) — Local notifs still work');
          }
        }
        final token = await _messaging.getToken();
        if (token != null) {
          debugPrint('✅ FCM Token: ${token.substring(0, 30)}...');
          await _registerTokenWithBackend(token);
        }
      } catch (e) {
        debugPrint('⚠️ FCM unavailable (probably Simulator)');
      }

      _messaging.onTokenRefresh.listen(_registerTokenWithBackend);
      FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
      FirebaseMessaging.onMessageOpenedApp.listen(_handleMessageTap);

      _initialized = true;
      debugPrint('✅ NotificationService ready');
    } catch (e) {
      debugPrint('❌ Notification init failed: $e');
    }
  }

  static Future<void> _requestPermission() async {
    final settings = await _messaging.requestPermission(
      alert: true, badge: true, sound: true,
    );
    debugPrint(settings.authorizationStatus == AuthorizationStatus.authorized
        ? '✅ Notification permission granted'
        : '⚠️ Notification permission: ${settings.authorizationStatus}');
  }

  static Future<void> _setupLocalNotifications() async {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    await _localNotifications.initialize(
      const InitializationSettings(android: androidInit, iOS: iosInit),
    );

    const channel = AndroidNotificationChannel(
      'ai_finance_channel',
      'AI Finance Notifications',
      description: 'Subscription reminders',
      importance: Importance.high,
    );

    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);
  }

  static Future<void> _registerTokenWithBackend(String token) async {
    try {
      final deviceType = Platform.isIOS ? 'ios' : 'android';
      await SubscriptionService.registerFCMToken(
        fcmToken: token, deviceType: deviceType,
      );
    } catch (e) {
      debugPrint('❌ Token registration failed: $e');
    }
  }

  static void _handleForegroundMessage(RemoteMessage message) {
    _localNotifications.show(
      message.hashCode,
      message.notification?.title ?? 'AI Finance',
      message.notification?.body ?? '',
      _defaultDetails,
    );
  }

  static void _handleMessageTap(RemoteMessage message) {
    debugPrint('👆 Notification tapped: ${message.data}');
  }

  static NotificationDetails get _defaultDetails => const NotificationDetails(
        android: AndroidNotificationDetails(
          'ai_finance_channel',
          'AI Finance Notifications',
          channelDescription: 'Subscription reminders',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      );

  static Future<void> showTestNotification() async {
    debugPrint('🔔 Showing test notification...');
    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch % 100000,
      '🎉 Notifications Working!',
      'You\'ll receive subscription reminders here',
      _defaultDetails,
    );
    debugPrint('✅ Test notification sent!');
  }

  static Future<void> showSubscriptionReminder({
    required String merchant,
    required double amount,
    required int daysAway,
  }) async {
    final displayName = merchant[0].toUpperCase() + merchant.substring(1);
    debugPrint('🔔 Sending reminder: $displayName in $daysAway days');
    await _localNotifications.show(
      merchant.hashCode,
      '💸 $displayName renews soon',
      'You\'ll be charged ₹${amount.toStringAsFixed(0)} in $daysAway ${daysAway == 1 ? 'day' : 'days'}',
      _defaultDetails,
    );
    debugPrint('✅ Reminder shown: $displayName');
  }

  /// Enhanced with debug logs to diagnose issues
  static Future<int> sendAllPendingReminders(List<dynamic> subscriptions) async {
    int sent = 0;
    final now = DateTime.now();
    
    debugPrint('🔍 Checking ${subscriptions.length} subscriptions for reminders...');
    debugPrint('🔍 Today is: ${now.toIso8601String().substring(0, 10)}');

    for (var sub in subscriptions) {
      final merchant = sub.merchant;
      final nextDateStr = sub.nextExpectedDate;
      final isCancelled = sub.isCancelled;
      
      debugPrint('---');
      debugPrint('  Merchant: $merchant');
      debugPrint('  Cancelled: $isCancelled');
      debugPrint('  Next expected date: $nextDateStr');
      
      if (isCancelled) {
        debugPrint('  → SKIP (cancelled)');
        continue;
      }
      
      if (nextDateStr == null || nextDateStr.isEmpty) {
        debugPrint('  → SKIP (no date)');
        continue;
      }

      try {
        final nextDate = DateTime.parse(nextDateStr);
        final today = DateTime(now.year, now.month, now.day);
        final targetDay = DateTime(nextDate.year, nextDate.month, nextDate.day);
        final daysAway = targetDay.difference(today).inDays;

        debugPrint('  Days away: $daysAway');

        // Send reminder if payment is 0-7 days away (widened window)
        if (daysAway >= 0 && daysAway <= 7) {
          await showSubscriptionReminder(
            merchant: merchant,
            amount: sub.estimatedAmount,
            daysAway: daysAway,
          );
          sent++;
          debugPrint('  ✅ Reminder sent!');
        } else {
          debugPrint('  → SKIP (not in 0-7 day window)');
        }
      } catch (e) {
        debugPrint('  ❌ Error: $e');
      }
    }

    debugPrint('---');
    debugPrint('📊 TOTAL SENT: $sent notifications');
    return sent;
  }

  static Future<void> cancelAll() async {
    await _localNotifications.cancelAll();
  }
}

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint('📩 Background message: ${message.notification?.title}');
}
