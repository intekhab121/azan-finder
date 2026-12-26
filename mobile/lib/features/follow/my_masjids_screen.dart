import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/app_localizations.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/domain_models.dart';
import '../../core/services/prayer_notification_scheduler.dart';
import '../../core/utils/time_utils.dart';
import '../../core/widgets/mosque_artwork.dart';
import '../../core/widgets/status_badges.dart';
import '../masjid/masjid_detail_screen.dart';
import '../masjid/prayer_times_screen.dart';

class MyMasjidsScreen extends ConsumerStatefulWidget {
  final VoidCallback? onExploreTap;

  const MyMasjidsScreen({super.key, this.onExploreTap});

  @override
  ConsumerState<MyMasjidsScreen> createState() => _MyMasjidsScreenState();
}

class _MyMasjidsScreenState extends ConsumerState<MyMasjidsScreen> {
  bool _showFollowedTab = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final session = ref.watch(appSessionProvider);
    final activeSettings = session.activePrayerSettings;
    final activeMasjid = session.activeMasjid;
    final scheduler = ref.watch(notificationSchedulerProvider);

    if (session.user == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.t('navMyMasjids'))),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.mosque_rounded,
                      size: 46,
                      color: AppColors.primarySage,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Follow Masjids & Set Prayer Alerts',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Sign in for free to follow multiple mosques and choose 1 active mosque for offline Jamaat alarms.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 18),
                    FilledButton(
                      onPressed: () => ref
                          .read(appSessionProvider.notifier)
                          .exitGuestMode(),
                      child: const Text('Sign In / Create Free Account'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final activeCount =
        (activeMasjid != null && activeSettings.alertsEnabled) ? 1 : 0;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.t('navMyMasjids'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: _TabPill(
                  label: 'Active ($activeCount)',
                  selected: !_showFollowedTab,
                  onTap: () => setState(() => _showFollowedTab = false),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _TabPill(
                  label: 'Followed (${session.followedMasjids.length})',
                  selected: _showFollowedTab,
                  onTap: () => setState(() => _showFollowedTab = true),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (!_showFollowedTab) ...[
            if (activeMasjid != null) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          MosqueThumbnail(
                            photoUrl: activeMasjid.displayPhotoUrl,
                            size: 62,
                            isVerified: activeMasjid.isVerified,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        activeMasjid.name,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    const VerificationDotBadge(
                                      isVerified: true,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  activeMasjid.address,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    if (activeMasjid.timings != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.softMintTint,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.softBorder),
                        ),
                        child: Column(
                          children: [
                            for (final row in activeMasjid.timings!
                                .rowsForDate(DateTime.now()))
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 4),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 78,
                                      child: Text(
                                        row.label,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: Text(
                                        'Adhan ${TimeUtils.formatTime(row.adhan, use24Hour: session.resolveUse24Hour(context))}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      TimeUtils.formatTime(
                                        row.jamaat,
                                        use24Hour:
                                            session.resolveUse24Hour(context),
                                      ),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13.5,
                                        color: AppColors.primaryDeep,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    InkWell(
                                      onTap: () => ref
                                          .read(appSessionProvider.notifier)
                                          .cyclePrayerSoundMode(row.key),
                                      child: Icon(
                                        switch (session.prayerModes[row.key] ??
                                            PrayerAlertSoundMode.sound) {
                                          PrayerAlertSoundMode.sound =>
                                            Icons.volume_up_rounded,
                                          PrayerAlertSoundMode.vibrate =>
                                            Icons.vibration_rounded,
                                          PrayerAlertSoundMode.silent =>
                                            Icons.notifications_off_outlined,
                                        },
                                        size: 18,
                                        color: (session.prayerModes[row.key] ==
                                                PrayerAlertSoundMode.silent)
                                            ? AppColors.unlistedRed
                                            : AppColors.primarySage,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.tonal(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                PrayerTimesScreen(masjid: activeMasjid),
                          ),
                        ),
                        child: const Text('Full Schedule & Calendar ->'),
                      ),
                    ),
                      if (activeSettings.alertsEnabled) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.softMintTint,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.softBorder),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.alarm_rounded,
                                size: 18,
                                color: AppColors.primarySage,
                              ),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text(
                                  'Alert Before Jamaat',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ),
                              DropdownButton<int>(
                                value: const [30, 20, 15, 10, 0].contains(
                                  activeSettings.reminderOffsetsMinutes
                                          .isNotEmpty
                                      ? activeSettings
                                          .reminderOffsetsMinutes.first
                                      : 15,
                                )
                                    ? (activeSettings
                                            .reminderOffsetsMinutes.isNotEmpty
                                        ? activeSettings
                                            .reminderOffsetsMinutes.first
                                        : 15)
                                    : 15,
                                underline: const SizedBox.shrink(),
                                icon: const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  color: AppColors.primarySage,
                                ),
                                items: const [
                                  DropdownMenuItem(
                                    value: 30,
                                    child: Text('30 min before'),
                                  ),
                                  DropdownMenuItem(
                                    value: 20,
                                    child: Text('20 min before'),
                                  ),
                                  DropdownMenuItem(
                                    value: 15,
                                    child: Text('15 min before'),
                                  ),
                                  DropdownMenuItem(
                                    value: 10,
                                    child: Text('10 min before'),
                                  ),
                                  DropdownMenuItem(
                                    value: 0,
                                    child: Text('At Jamaat'),
                                  ),
                                ],
                                onChanged: (val) {
                                  if (val == null) return;
                                  ref
                                      .read(appSessionProvider.notifier)
                                      .switchActivePrayerMasjid(
                                        masjidId: activeMasjid.masjidId,
                                        alertsEnabled: true,
                                        reminderOffsets: [val],
                                      );
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Alarms scheduled: ${scheduler.activeSchedule.length}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.primarySage,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () {
                                final next = activeMasjid.timings != null
                                    ? TimeUtils.computeNextJamaat(
                                        activeMasjid.timings!)
                                    : null;
                                triggerTestPrayerAlarm(
                                  masjidName: activeMasjid.name,
                                  prayerLabel: next?.prayerName ?? 'Fajr',
                                  jamaatDisplay: next != null
                                      ? TimeUtils.formatTime(
                                          next.jamaat24h,
                                          use24Hour:
                                              session.resolveUse24Hour(context),
                                        )
                                      : '05:15 AM',
                                  soundMode: (session.prayerModes[
                                              next?.prayerKey ?? 'fajr'] ??
                                          PrayerAlertSoundMode.sound)
                                      .name,
                                );
                              },
                              icon: const Icon(
                                Icons.play_circle_outline_rounded,
                                size: 16,
                              ),
                              label: const Text('Test'),
                            ),
                            TextButton(
                              onPressed: () => ref
                                  .read(appSessionProvider.notifier)
                                  .switchActivePrayerMasjid(
                                    masjidId: null,
                                    alertsEnabled: false,
                                  ),
                              child: const Text('Turn Off'),
                            ),
                          ],
                        ),
                      ] else ...[
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: () => ref
                                .read(appSessionProvider.notifier)
                                .switchActivePrayerMasjid(
                                  masjidId: activeMasjid.masjidId,
                                  alertsEnabled: true,
                                ),
                            child: const Text('Enable Prayer Alerts'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ] else ...[
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'No active prayer mosque selected yet. Pick one from Followed Masjids below.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ],
          Text(
            'Followed Masjids (${session.followedMasjids.length})',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 10),
          if (session.followedMasjids.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const Icon(
                      Icons.favorite_border_rounded,
                      size: 38,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'You have not followed any mosques yet.\nExplore nearby verified mosques to follow them.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: widget.onExploreTap,
                        child: const Text('Explore Mosques'),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            for (final m in session.followedMasjids) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      MosqueThumbnail(
                        photoUrl: m.displayPhotoUrl,
                        size: 56,
                        isVerified: m.isVerified,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: InkWell(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  MasjidDetailScreen(masjidId: m.masjidId),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15.5,
                                ),
                              ),
                              Text(
                                m.address,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.textSecondary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (m.timings != null)
                                Text(
                                  'Next: ${TimeUtils.computeNextJamaat(m.timings!).prayerName} • ${TimeUtils.formatTime(TimeUtils.computeNextJamaat(m.timings!).jamaat24h, use24Hour: session.resolveUse24Hour(context))}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.primarySage,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      Column(
                        children: [
                          if (activeSettings.activeMasjidId == m.masjidId &&
                              activeSettings.alertsEnabled)
                            const Chip(
                              label: Text(
                                'Active',
                                style: TextStyle(fontSize: 11.5),
                              ),
                            )
                          else
                            OutlinedButton(
                              onPressed: () => ref
                                  .read(appSessionProvider.notifier)
                                  .switchActivePrayerMasjid(
                                    masjidId: m.masjidId,
                                    alertsEnabled: true,
                                  ),
                              child: const Text('Set Active'),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

class _TabPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _TabPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: selected ? AppColors.primarySage : AppColors.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: selected ? AppColors.primarySage : AppColors.softBorder,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}
