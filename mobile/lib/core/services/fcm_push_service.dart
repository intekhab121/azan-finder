import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../repositories/smart_masjid_repository.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (_) {}
}

class FcmPushService {
  FcmPushService._();
  static final FcmPushService instance = FcmPushService._();

  final FlutterLocalNotificationsPlugin _localPlugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  SmartMasjidRepository? _activeRepo;
  void Function(String routeTarget, String announcementId)? _onNavigate;
  ({String routeTarget, String announcementId})? _pendingNav;

  Future<void> initialize() async {
    if (_initialized || Firebase.apps.isEmpty) return;
    _initialized = true;
    try {
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      await _localPlugin.initialize(
        const InitializationSettings(android: androidInit),
        onDidReceiveNotificationResponse: (resp) {
          final raw = (resp.payload ?? '').trim();
          if (raw.isEmpty) return;
          if (raw.startsWith('academic:')) {
            _dispatchNavigation('academic', '');
          } else {
            _dispatchNavigation('ummah', raw);
          }
        },
      );

      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();

      FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
      FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationTap);
      messaging.onRegistered.listen((newToken) {
        final clean = newToken.trim();
        if (clean.isEmpty) return;
        _latestPushTarget = clean;
        final repo = _activeRepo;
        if (repo != null) {
          unawaited(
            repo
                .registerPushToken(
                  clean,
                  platform: defaultTargetPlatform.name,
                )
                .catchError((_) {}),
          );
        }
      });
      await messaging.register();

      final initialMsg = await messaging.getInitialMessage();
      if (initialMsg != null) {
        _handleNotificationTap(initialMsg);
      }
    } catch (_) {
      // Safe fallback when FCM is unavailable in headless/test environments
    }
  }

  String? _latestPushTarget;

  Future<void> syncToken(SmartMasjidRepository repo) async {
    _activeRepo = repo;
    if (Firebase.apps.isEmpty) return;
    try {
      await initialize();
      if (_latestPushTarget == null || _latestPushTarget!.isEmpty) {
        await FirebaseMessaging.instance.register();
      }
      final token = _latestPushTarget;
      if (token != null && token.isNotEmpty) {
        await repo.registerPushToken(
          token,
          platform: defaultTargetPlatform.name,
        );
      }
    } catch (_) {}
  }

  void bindNavigation(
    void Function(String routeTarget, String announcementId) onNavigate,
  ) {
    _onNavigate = onNavigate;
    final pending = _pendingNav;
    if (pending != null) {
      _pendingNav = null;
      onNavigate(pending.routeTarget, pending.announcementId);
    }
  }

  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    final title =
        message.notification?.title ?? message.data['title']?.toString() ?? 'Majlis Notice';
    final body =
        message.notification?.body ?? message.data['body']?.toString() ?? '';
    final routeTarget = (message.data['routeTarget'] ?? 'ummah').toString().trim();
    final announcementId = (message.data['announcementId'] ?? '').toString().trim();
    if (body.isEmpty) return;

    final payload = routeTarget == 'academic' ? 'academic:' : announcementId;

    try {
      await _localPlugin.show(
        message.hashCode & 0x7FFFFFFF,
        title,
        body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'smart_masjid_alerts',
            'Community & Urgent Masjid Notices',
            channelDescription:
                'Push alerts when a Masjid or Organization you follow posts an important notice.',
            importance: Importance.high,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
          ),
        ),
        payload: payload,
      );
    } catch (_) {}
  }

  void _handleNotificationTap(RemoteMessage message) {
    final routeTarget = (message.data['routeTarget'] ?? 'ummah').toString().trim();
    final id = (message.data['announcementId'] ?? '').toString().trim();
    if (routeTarget != 'academic' && id.isEmpty) return;
    _dispatchNavigation(routeTarget, id);
  }

  void _dispatchNavigation(String routeTarget, String announcementId) {
    final cb = _onNavigate;
    if (cb != null) {
      cb(routeTarget, announcementId);
    } else {
      _pendingNav = (routeTarget: routeTarget, announcementId: announcementId);
    }
  }
}
