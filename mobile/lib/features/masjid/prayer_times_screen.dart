import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/domain_models.dart';
import '../../core/utils/time_utils.dart';

class PrayerTimesScreen extends ConsumerStatefulWidget {
  final Masjid masjid;

  const PrayerTimesScreen({super.key, required this.masjid});

  @override
  ConsumerState<PrayerTimesScreen> createState() => _PrayerTimesScreenState();
}

class _PrayerTimesScreenState extends ConsumerState<PrayerTimesScreen> {
  DateTime _selectedDate = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(appSessionProvider);
    final timings = widget.masjid.timings;
    final dateLabel = DateFormat('EEE, d MMM yyyy').format(_selectedDate);
    final isToday = DateUtils.isSameDay(_selectedDate, DateTime.now());
    final isActiveMosque =
        session.activePrayerSettings.activeMasjidId == widget.masjid.masjidId &&
            session.activePrayerSettings.alertsEnabled;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Prayer Times'),
            Row(
              children: [
                const Icon(
                  Icons.location_on,
                  size: 13,
                  color: AppColors.primarySage,
                ),
                const SizedBox(width: 4),
                Text(
                  '${widget.masjid.name} • ${widget.masjid.city}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      body: timings == null
          ? const Center(child: Text('Timetable unavailable.'))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.chevron_left),
                          onPressed: () => setState(() => _selectedDate =
                              _selectedDate.subtract(const Duration(days: 1))),
                        ),
                        Text(
                          isToday ? 'Today, $dateLabel' : dateLabel,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.chevron_right),
                          onPressed: () => setState(() => _selectedDate =
                              _selectedDate.add(const Duration(days: 1))),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                _buildPrayerRows(
                  timings,
                  session.resolveUse24Hour(context),
                  isToday,
                  session.prayerModes,
                ),
                const SizedBox(height: 16),
                Card(
                  child: SwitchListTile(
                    secondary: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.softContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.notifications_active_outlined,
                        color: AppColors.primarySage,
                      ),
                    ),
                    title: const Text(
                      'Enable Prayer Reminders',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      session.user == null
                          ? 'Sign in to enable offline Jamaat reminders'
                          : (isActiveMosque
                              ? 'Active for ${widget.masjid.name}'
                              : 'Tap to activate alarms for ${widget.masjid.name}'),
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    value: isActiveMosque,
                    onChanged: (val) async {
                      if (session.user == null) {
                        ref.read(appSessionProvider.notifier).exitGuestMode();
                        return;
                      }
                      await ref
                          .read(appSessionProvider.notifier)
                          .switchActivePrayerMasjid(
                            masjidId: val ? widget.masjid.masjidId : null,
                            alertsEnabled: val,
                          );
                    },
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildPrayerRows(
    PrayerTimings timings,
    bool use24h,
    bool isToday,
    Map<String, PrayerAlertSoundMode> soundModes,
  ) {
    final now = DateTime.now();
    final next = TimeUtils.computeNextJamaat(timings, now: now);

    return Column(
      children: [
        for (final row in timings.rowsForDate(_selectedDate))
          Builder(
            builder: (context) {
              final isNext = isToday && row.key == next.prayerKey;
              final parsed = TimeUtils.parseHHmm(row.jamaat);
              final rowTime = DateTime(
                now.year,
                now.month,
                now.day,
                parsed.hour,
                parsed.minute,
              );
              final isDone = isToday &&
                  row.key != 'jumuah' &&
                  rowTime.isBefore(now) &&
                  !isNext;
              final soundMode =
                  soundModes[row.key] ?? PrayerAlertSoundMode.sound;
              final soundIcon = switch (soundMode) {
                PrayerAlertSoundMode.sound => Icons.notifications_active_rounded,
                PrayerAlertSoundMode.vibrate => Icons.vibration_rounded,
                PrayerAlertSoundMode.silent => Icons.notifications_off_outlined,
              };
              final soundColor = soundMode == PrayerAlertSoundMode.silent
                  ? AppColors.textSecondary
                  : AppColors.primarySage;

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                decoration: BoxDecoration(
                  color: isNext ? AppColors.softContainer : AppColors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color:
                        isNext ? AppColors.primarySage : AppColors.softBorder,
                    width: isNext ? 1.4 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: isNext
                            ? AppColors.surface
                            : AppColors.softMintTint,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        row.key == 'isha' || row.key == 'maghrib'
                            ? Icons.nights_stay_outlined
                            : Icons.wb_sunny_outlined,
                        size: 20,
                        color: AppColors.primarySage,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            row.label,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          Text(
                            'Adhan ${TimeUtils.formatTime(row.adhan, use24Hour: use24h)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      TimeUtils.formatTime(row.jamaat, use24Hour: use24h),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15.5,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (isNext)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.softMintTint,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          'Next',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primarySage,
                          ),
                        ),
                      )
                    else if (isDone)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.verifiedBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          'Done',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.verifiedGreen,
                          ),
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.softMintTint,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          'Upcoming',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primarySage,
                          ),
                        ),
                      ),
                    const SizedBox(width: 6),
                    InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () {
                        ref
                            .read(appSessionProvider.notifier)
                            .cyclePrayerSoundMode(row.key);
                      },
                      child: Tooltip(
                        message:
                            'Alert: ${soundMode.name} (tap to change)',
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: AppColors.softMintTint,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(soundIcon, size: 18, color: soundColor),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}
