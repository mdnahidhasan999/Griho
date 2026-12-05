// noinspection SpellCheckingInspection
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../design_system/griho_colors.dart';

/// Top-level background handler required by Firebase Messaging.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (kDebugMode) {
    debugPrint(
      '[FCM Background] ${message.messageId}: ${message.notification?.title}',
    );
  }
}

class FcmNotificationService {
  FcmNotificationService._();

  static final FcmNotificationService instance = FcmNotificationService._();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _foregroundSub;
  StreamSubscription<RemoteMessage>? _openedAppSub;

  void Function(String route)? _onNavigate;
  bool _initialized = false;
  bool _initializing = false;

  String? _lastSyncedUid;
  String? _lastSyncedToken;

  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'griho_high_importance',
    'Griho Important Alerts',
    description: 'Notifications for bills, payments, invitations, and notices.',
    importance: Importance.high,
  );

  /// Initialize push notifications & register current user's FCM token.
  Future<void> initialize({void Function(String route)? onNavigate}) async {
    if (onNavigate != null) {
      _onNavigate = onNavigate;
    }

    if (_initialized) {
      await syncTokenForCurrentUser();
      return;
    }

    if (_initializing) {
      return;
    }
    _initializing = true;

    try {
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );

      if (!kIsWeb) {
        const androidInit = AndroidInitializationSettings(
          '@mipmap/ic_launcher',
        );
        const darwinInit = DarwinInitializationSettings();
        const initSettings = InitializationSettings(
          android: androidInit,
          iOS: darwinInit,
          macOS: darwinInit,
        );

        await _localNotifications.initialize(
          settings: initSettings,
          onDidReceiveNotificationResponse: (details) {
            final route = details.payload?.trim();
            if (route != null && route.isNotEmpty) {
              _onNavigate?.call(route);
            }
          },
        );

        await _localNotifications
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.createNotificationChannel(_channel);

        await _messaging.setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: true,
        );
      }

      _foregroundSub = FirebaseMessaging.onMessage.listen(
        _showForegroundBanner,
      );

      _openedAppSub = FirebaseMessaging.onMessageOpenedApp.listen((message) {
        final route = (message.data['route'] ?? '').toString().trim();
        if (route.isNotEmpty) {
          _onNavigate?.call(route);
        }
      });

      final initialMessage = await _messaging.getInitialMessage();
      if (initialMessage != null) {
        final route = (initialMessage.data['route'] ?? '').toString().trim();
        if (route.isNotEmpty) {
          _onNavigate?.call(route);
        }
      }

      await syncTokenForCurrentUser();
      _tokenRefreshSub = _messaging.onTokenRefresh.listen(
        _saveTokenToFirestore,
      );

      _initialized = true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[FCM] Initialization error: $e');
      }
    } finally {
      _initializing = false;
    }
  }

  /// Sync current device token to users/{uid}.fcmTokens
  Future<void> syncTokenForCurrentUser() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        return;
      }

      final token = (await _messaging.getToken())?.trim();
      if (token != null && token.isNotEmpty) {
        await _saveTokenToFirestore(token);
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[FCM] Could not sync token: $e');
      }
    }
  }

  /// Remove current device token on logout so user stops receiving alerts
  Future<void> removeTokenOnLogout() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      final token = (await _messaging.getToken())?.trim();
      if (user != null && token != null && token.isNotEmpty) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .update({
              'fcmTokens': FieldValue.arrayRemove([token]),
              'updatedAt': FieldValue.serverTimestamp(),
            });
      }
    } catch (_) {
    } finally {
      _lastSyncedUid = null;
      _lastSyncedToken = null;
    }
  }

  Future<void> _saveTokenToFirestore(String token) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      final normalizedToken = token.trim();
      if (user == null || normalizedToken.isEmpty) {
        return;
      }

      // Avoid redundant Firestore reads if this user + token was already synced this session.
      if (_lastSyncedUid == user.uid && _lastSyncedToken == normalizedToken) {
        return;
      }

      final userRef = FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid);
      final snap = await userRef.get();
      if (!snap.exists) {
        return;
      }

      final rawTokens = snap.data()?['fcmTokens'];
      final existing = rawTokens is List
          ? rawTokens.whereType<String>().toList()
          : <String>[];

      if (!existing.contains(normalizedToken)) {
        if (existing.length >= 10) {
          final trimmed = [
            ...existing.skip(existing.length - 9),
            normalizedToken,
          ];
          await userRef.update({
            'fcmTokens': trimmed,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        } else {
          await userRef.update({
            'fcmTokens': FieldValue.arrayUnion([normalizedToken]),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      }

      _lastSyncedUid = user.uid;
      _lastSyncedToken = normalizedToken;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[FCM] Failed to save token: $e');
      }
    }
  }

  Future<void> _showForegroundBanner(RemoteMessage message) async {
    // On iOS/macOS, APNs already displays the foreground alert via setForegroundNotificationPresentationOptions.
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    final notification = message.notification;
    if (notification == null) {
      return;
    }

    final route = (message.data['route'] ?? '').toString().trim();
    final notificationId = message.messageId?.hashCode ?? notification.hashCode;

    await _localNotifications.show(
      id: notificationId,
      title: notification.title ?? 'Griho',
      body: notification.body ?? '',
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
          color: GrihoColors.emerald,
        ),
      ),
      payload: route,
    );
  }

  Future<void> dispose() async {
    await _tokenRefreshSub?.cancel();
    await _foregroundSub?.cancel();
    await _openedAppSub?.cancel();
    _tokenRefreshSub = null;
    _foregroundSub = null;
    _openedAppSub = null;
    _onNavigate = null;
    _lastSyncedUid = null;
    _lastSyncedToken = null;
    _initialized = false;
    _initializing = false;
  }
}
