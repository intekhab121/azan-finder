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
  });
}

class FlutterLocalNotificationDriver implements NotificationDriver {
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
  }

  @override
  Future<void> scheduleZoned({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledTime,
    required String timezoneName,
  }) async {
    try {
      await initialize();
      final location = tz.getLocation(timezoneName);
      final zonedTime = tz.TZDateTime.from(scheduledTime, location);

      const androidDetails = AndroidNotificationDetails(
        'jamaat_reminders',
        'Jamaat Prayer Reminders',
        channelDescription: 'Offline scheduled prayer alerts for your single active mosque.',
        importance: Importance.high,
        priority: Priority.high,
      );
      const iosDetails = DarwinNotificationDetails();
      await _plugin.zonedSchedule(
        id,
        title,
        body,
        zonedTime,
        const NotificationDetails(android: androidDetails, iOS: iosDetails),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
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
    DateTime? referenceNow,
    int daysAhead = 3,
  }) async {
    // Always cancel old alarms first to prevent duplicate or stale reminders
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
      final isFriday = day.weekday == DateTime.friday;

      for (final row in timings.rows) {
        if (row.key == 'jumuah' && !isFriday) continue;
        if (row.key == 'dhuhr' && isFriday) continue;
        if (!settings.enabledPrayers.contains(row.key)) continue;

        final parsed = TimeUtils.parseHHmm(row.jamaat);
        final jamaatTime = DateTime(
          day.year,
          day.month,
          day.day,
          parsed.hour,
          parsed.minute,
        );

        for (final offset in settings.reminderOffsetsMinutes.toSet()) {
          final fireAt = jamaatTime.subtract(Duration(minutes: offset));
          if (!fireAt.isAfter(now)) continue;

          final slotKey =
              '${activeMasjid.masjidId}_${row.key}_${fireAt.millisecondsSinceEpoch}';
          if (!seenSlotKeys.add(slotKey)) continue;

          final title = offset == 0
              ? '${row.label} Jamaat Now — ${activeMasjid.name}'
              : '${row.label} Jamaat in $offset min — ${activeMasjid.name}';
          final body =
              'Jamaat at ${TimeUtils.formatTime(row.jamaat, use24Hour: false)}';

          final notifId = idCounter++;
          await _driver.scheduleZoned(
            id: notifId,
            title: title,
            body: body,
            scheduledTime: fireAt,
            timezoneName: timings.timezone,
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

/// Requests OS-level notification & exact-alarm permissions safely.
Future<bool> requestDeviceNotificationPermissions() async {
  try {
    final plugin = FlutterLocalNotificationsPlugin();
    final android = plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      final granted = await android.requestNotificationsPermission();
      await android.requestExactAlarmsPermission();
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
