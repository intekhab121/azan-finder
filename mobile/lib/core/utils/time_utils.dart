import '../models/domain_models.dart';

class NextPrayerInfo {
  final String prayerKey;
  final String prayerName;
  final String jamaat24h;
  final Duration timeRemaining;

  const NextPrayerInfo({
    required this.prayerKey,
    required this.prayerName,
    required this.jamaat24h,
    required this.timeRemaining,
  });
}

class TimeUtils {
  TimeUtils._();

  static ({int hour, int minute}) parseHHmm(String hhmm) {
    final parts = hhmm.trim().split(':');
    if (parts.length != 2) return (hour: 0, minute: 0);
    final h = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 0;
    return (hour: h.clamp(0, 23), minute: m.clamp(0, 59));
  }

  static String formatTime(String hhmm, {required bool use24Hour}) {
    final parsed = parseHHmm(hhmm);
    if (use24Hour) {
      return '${parsed.hour.toString().padLeft(2, '0')}:${parsed.minute.toString().padLeft(2, '0')}';
    }
    final period = parsed.hour >= 12 ? 'PM' : 'AM';
    final h12 = parsed.hour % 12 == 0 ? 12 : parsed.hour % 12;
    return '${h12.toString().padLeft(2, '0')}:${parsed.minute.toString().padLeft(2, '0')} $period';
  }

  static NextPrayerInfo computeNextJamaat(
    PrayerTimings timings, {
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final isFriday = ref.weekday == DateTime.friday;
    final daily = [
      (key: 'fajr', name: 'Fajr', time: timings.fajrJamaat),
      (
        key: isFriday ? 'jumuah' : 'dhuhr',
        name: isFriday ? "Jumu'ah" : 'Dhuhr',
        time: isFriday ? timings.jumuahJamaat : timings.dhuhrJamaat,
      ),
      (key: 'asr', name: 'Asr', time: timings.asrJamaat),
      (key: 'maghrib', name: 'Maghrib', time: timings.maghribJamaat),
      (key: 'isha', name: 'Isha', time: timings.ishaJamaat),
    ];

    for (final entry in daily) {
      final t = parseHHmm(entry.time);
      final target = DateTime(ref.year, ref.month, ref.day, t.hour, t.minute);
      if (target.isAfter(ref)) {
        return NextPrayerInfo(
          prayerKey: entry.key,
          prayerName: entry.name,
          jamaat24h: entry.time,
          timeRemaining: target.difference(ref),
        );
      }
    }

    // Wrap to tomorrow's Fajr
    final fajr = parseHHmm(timings.fajrJamaat);
    final tomorrowFajr = DateTime(
      ref.year,
      ref.month,
      ref.day + 1,
      fajr.hour,
      fajr.minute,
    );
    return NextPrayerInfo(
      prayerKey: 'fajr',
      prayerName: 'Fajr',
      jamaat24h: timings.fajrJamaat,
      timeRemaining: tomorrowFajr.difference(ref),
    );
  }

  static String formatCountdown(Duration d) {
    final totalMins = d.inMinutes;
    final hours = totalMins ~/ 60;
    final mins = totalMins % 60;
    if (hours > 0) {
      return '${hours}h ${mins}m';
    }
    return '${mins}m';
  }
}
