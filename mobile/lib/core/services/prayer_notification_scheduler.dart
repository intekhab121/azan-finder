import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import '../models/domain_models.dart';
import '../utils/time_utils.dart';

class ScheduledAlarmRecord {
  final int notificationId;
  final String masjidId;
  final String prayerKey;
  final int offsetMinutes;
  final DateTime scheduledAt;
  final String title;
  final String body;

  const ScheduledAlarmRecord({
    required this.notificationId,
    required this.masjidId,
    required this.prayerKey,
    required this.offsetMinutes,
    required this.scheduledAt,
    required this.title,
    required this.body,
  });
}

abstract class NotificationDriver {
  Future<void> initialize();
  Future<void> cancelAll();
  Future<void> scheduleZoned({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledTime,
    required String timezoneName,
    String masjidName = 'Active Masjid',
    String prayerLabel = 'Salah',
    String jamaatDisplay = '',
    String soundMode = 'sound',
  });
}

class FlutterLocalNotificationDriver implements NotificationDriver {
  static const MethodChannel _nativeAlarmChannel =
      MethodChannel('com.smartmasjid/prayer_alarm');

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    try {
      tz_data.initializeTimeZones();
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const iosInit = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      await _plugin.initialize(
        const InitializationSettings(android: androidInit, iOS: iosInit),
      );
      _initialized = true;
    } catch (_) {
      // Prevent OEM notification plugin issues from blocking app startup
    }
  }

  @override
  Future<void> cancelAll() async {
    try {
      await initialize();
      await _plugin.cancelAll();
    } catch (_) {}
    try {
      await _nativeAlarmChannel.invokeMethod('cancelAllAlarms');
    } catch (_) {}
  }

  @override
  Future<void> scheduleZoned({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledTime,
    required String timezoneName,
    String masjidName = 'Active Masjid',
    String prayerLabel = 'Salah',
    String jamaatDisplay = '',
    String soundMode = 'sound',
  }) async {
    if (soundMode == 'silent') return;

    // 1. Schedule native AlarmManager.setAlarmClock + full-screen lockscreen PrayerAlarmActivity
    try {
      await _nativeAlarmChannel.invokeMethod('scheduleAlarm', {
        'id': id,
        'triggerAtMs': scheduledTime.millisecondsSinceEpoch,
        'title': title,
        'body': body,
        'masjidName': masjidName,
        'prayerLabel': prayerLabel,
        'jamaatDisplay': jamaatDisplay,
        'soundMode': soundMode,
      });
    } catch (_) {}

    // 2. Also register with flutter_local_notifications (iOS + Android tray backup)
    try {
      await initialize();
      final location = tz.getLocation(timezoneName);
      final zonedTime = tz.TZDateTime.from(scheduledTime, location);

      final isVibrateOnly = soundMode == 'vibrate';
      final androidDetails = AndroidNotificationDetails(
        isVibrateOnly ? 'jamaat_alarm_vibrate_v3' : 'jamaat_alarm_sound_v3',
        isVibrateOnly
            ? 'Prayer Alarms (Vibrate Only)'
            : 'Prayer Azan Alarms (Audio)',
        channelDescription:
            'WeMuslim-style full-screen & Azan audio alerts for your single active mosque.',
        importance: Importance.max,
        priority: Priority.max,
        category: AndroidNotificationCategory.alarm,
        fullScreenIntent: true,
        playSound: !isVibrateOnly,
        sound: isVibrateOnly
            ? null
            : const RawResourceAndroidNotificationSound('azan_alert'),
        audioAttributesUsage: AudioAttributesUsage.alarm,
        enableVibration: true,
      );
      final iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: !isVibrateOnly,
        interruptionLevel: InterruptionLevel.timeSensitive,
      );
      final details =
          NotificationDetails(android: androidDetails, iOS: iosDetails);

      try {
        await _plugin.zonedSchedule(
          id,
          title,
          '$masjidName • $body',
          zonedTime,
          details,
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
      } catch (_) {
        await _plugin.zonedSchedule(
          id,
          title,
          '$masjidName • $body',
          zonedTime,
          details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
      }
    } catch (_) {}
  }
}

/// Manages offline scheduled alarms for strictly ONE active prayer mosque.
class PrayerNotificationScheduler {
  final NotificationDriver _driver;
  final List<ScheduledAlarmRecord> _activeSchedule = [];
  String? _currentlyScheduledMasjidId;

  PrayerNotificationScheduler(this._driver);

  List<ScheduledAlarmRecord> get activeSchedule =>
      List.unmodifiable(_activeSchedule);
  String? get currentlyScheduledMasjidId => _currentlyScheduledMasjidId;

  /// Cancels all previously scheduled alarms and schedules fresh offline reminders
  /// for the single active mosque.
  Future<List<ScheduledAlarmRecord>> syncActiveMosqueSchedule({
    required Masjid? activeMasjid,
    required ActivePrayerSettings settings,
    required NotificationPreferences notificationPrefs,
    Map<String, PrayerAlertSoundMode> prayerModes = const {},
    DateTime? referenceNow,
    int daysAhead = 3,
  }) async {
    await _driver.cancelAll();
    _activeSchedule.clear();
    _currentlyScheduledMasjidId = null;

    if (activeMasjid == null ||
        !activeMasjid.isVerified ||
        !settings.alertsEnabled ||
        !notificationPrefs.prayerRemindersEnabled ||
        activeMasjid.timings == null) {
      return const [];
    }

    final timings = activeMasjid.timings!;
    final now = referenceNow ?? DateTime.now();
    final seenSlotKeys = <String>{};
    var idCounter = 1000;

    for (var dayOffset = 0; dayOffset < daysAhead; dayOffset++) {
      final day = DateTime(now.year, now.month, now.day + dayOffset);
      for (final row in timings.rowsForDate(day)) {
        if (!settings.enabledPrayers.contains(row.key)) continue;
        final mode = prayerModes[row.key] ?? PrayerAlertSoundMode.sound;
        if (mode == PrayerAlertSoundMode.silent) continue;

        final parsed = TimeUtils.parseHHmm(row.jamaat);
        final jamaatTime = DateTime(
          day.year,
          day.month,
          day.day,
          parsed.hour,
          parsed.minute,
        );
        final jamaatDisplay = TimeUtils.formatTime(row.jamaat, use24Hour: false);

        for (final offset in settings.reminderOffsetsMinutes.toSet()) {
          final fireAt = jamaatTime.subtract(Duration(minutes: offset));
          if (!fireAt.isAfter(now)) continue;

          final slotKey =
              '${activeMasjid.masjidId}_${row.key}_${fireAt.millisecondsSinceEpoch}';
          if (!seenSlotKeys.add(slotKey)) continue;

          final title = offset == 0
              ? '${row.label} Jamaat Now — ${activeMasjid.name}'
              : '${row.label} Jamaat in $offset min — ${activeMasjid.name}';
          final body = 'Jamaat at $jamaatDisplay';

          final notifId = idCounter++;
          await _driver.scheduleZoned(
            id: notifId,
            title: title,
            body: body,
            scheduledTime: fireAt,
            timezoneName: timings.timezone,
            masjidName: activeMasjid.name,
            prayerLabel: row.label,
            jamaatDisplay: jamaatDisplay,
            soundMode: mode.name,
          );

          _activeSchedule.add(
            ScheduledAlarmRecord(
              notificationId: notifId,
              masjidId: activeMasjid.masjidId,
              prayerKey: row.key,
              offsetMinutes: offset,
              scheduledAt: fireAt,
              title: title,
              body: body,
            ),
          );
        }
      }
    }

    _currentlyScheduledMasjidId = activeMasjid.masjidId;
    return activeSchedule;
  }
}

/// Immediately opens the WeMuslim-style full-screen Azan alert for live testing.
Future<void> triggerTestPrayerAlarm({
  required String masjidName,
  required String prayerLabel,
  required String jamaatDisplay,
  String soundMode = 'sound',
}) async {
  try {
    await const MethodChannel('com.smartmasjid/prayer_alarm').invokeMethod(
      'triggerTestAlarm',
      {
        'masjidName': masjidName,
        'prayerLabel': prayerLabel,
        'jamaatDisplay': jamaatDisplay,
        'soundMode': soundMode,
      },
    );
  } catch (_) {}
}

Future<void> updateNativeAlertAssetsConfig({
  required String tonePath,
  required String imagePath,
}) async {
  try {
    await const MethodChannel('com.smartmasjid/prayer_alarm').invokeMethod(
      'setAlertAssetsConfig',
      {'tonePath': tonePath, 'imagePath': imagePath},
    );
  } catch (_) {}
}

Future<
    ({
      bool notifications,
      bool exactAlarm,
      bool fullScreenIntent,
      bool batteryOptimized,
    })> checkAndroidAlarmReadiness() async {
  try {
    final map = await const MethodChannel('com.smartmasjid/prayer_alarm')
        .invokeMapMethod<String, dynamic>('checkAlarmReadiness');
    return (
      notifications: map?['notifications'] as bool? ?? true,
      exactAlarm: map?['exactAlarm'] as bool? ?? true,
      fullScreenIntent: map?['fullScreenIntent'] as bool? ?? true,
      batteryOptimized: map?['batteryOptimized'] as bool? ?? true,
    );
  } catch (_) {
    return (
      notifications: true,
      exactAlarm: true,
      fullScreenIntent: true,
      batteryOptimized: true,
    );
  }
}

Future<void> openAndroidAlarmSettings(String type) async {
  try {
    await const MethodChannel('com.smartmasjid/prayer_alarm').invokeMethod(
      'openAlarmSettings',
      {'type': type},
    );
  } catch (_) {}
}

/// Requests OS-level notification & exact-alarm permissions safely.
Future<bool> requestDeviceNotificationPermissions() async {
  try {
    final plugin = FlutterLocalNotificationsPlugin();
    final android = plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      final granted = await android.requestNotificationsPermission();
      await android.requestExactAlarmsPermission();
      await android.requestFullScreenIntentPermission();
      return granted ?? true;
    }
    final ios = plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) {
      final granted = await ios.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      return granted ?? true;
    }
    return true;
  } catch (_) {
    return false;
  }
}
