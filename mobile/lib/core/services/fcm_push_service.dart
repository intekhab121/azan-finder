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
  String? _latestPushTarget;
  void Function(String announcementId)? _onOpenAnnouncement;
  String? _pendingAnnouncementId;

  Future<void> initialize() async {
    if (_initialized || Firebase.apps.isEmpty) return;
    _initialized = true;
    try {
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      await _localPlugin.initialize(
        const InitializationSettings(android: androidInit),
        onDidReceiveNotificationResponse: (resp) {
          final id = (resp.payload ?? '').trim();
          if (id.isNotEmpty) {
            _dispatchAnnouncementOpen(id);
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

  void bindNavigation(void Function(String announcementId) onOpenAnnouncement) {
    _onOpenAnnouncement = onOpenAnnouncement;
    final pending = _pendingAnnouncementId;
    if (pending != null && pending.isNotEmpty) {
      _pendingAnnouncementId = null;
      onOpenAnnouncement(pending);
    }
  }

  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    final title =
        message.notification?.title ?? message.data['title']?.toString() ?? 'Majlis Notice';
    final body =
        message.notification?.body ?? message.data['body']?.toString() ?? '';
    final announcementId = (message.data['announcementId'] ?? '').toString().trim();
    if (body.isEmpty) return;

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
        payload: announcementId,
      );
    } catch (_) {}
  }

  void _handleNotificationTap(RemoteMessage message) {
    final id = (message.data['announcementId'] ?? '').toString().trim();
    if (id.isEmpty) return;
    _dispatchAnnouncementOpen(id);
  }

  void _dispatchAnnouncementOpen(String announcementId) {
    final cb = _onOpenAnnouncement;
    if (cb != null) {
      cb(announcementId);
    } else {
      _pendingAnnouncementId = announcementId;
    }
  }
}
