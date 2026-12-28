import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/domain_models.dart';
import '../../core/services/prayer_notification_scheduler.dart';
import '../../core/utils/time_utils.dart';
import '../../core/widgets/mosque_artwork.dart';
import '../../core/widgets/status_badges.dart';
import '../discovery/explore_screen.dart';
import '../follow/my_masjids_screen.dart';
import '../hadith/hadith_books_screen.dart';
import '../masjid/create_masjid_screen.dart';
import '../masjid/mosque_admin_dashboard.dart';
import '../masjid/prayer_times_screen.dart';
import '../quran/quran_hub_screen.dart';
import '../skills/skills_screen.dart';
import '../super_admin/super_admin_dashboard.dart';
import '../tools/hijri_calendar_screen.dart';
import '../tools/names_of_allah_screen.dart';
import '../tools/qibla_screen.dart';
import '../tools/tasbih_screen.dart';

class HomeScreen extends ConsumerWidget {
  final VoidCallback? onOpenAcademic;
  final VoidCallback onOpenCommunity;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenSettings;

  const HomeScreen({
    super.key,
    this.onOpenAcademic,
    required this.onOpenCommunity,
    required this.onOpenProfile,
    required this.onOpenSettings,
  });

  static const PrayerTimings _fallbackTimings = PrayerTimings(
    masjidId: 'default_ref',
    fajrAdhan: '04:45',
    fajrJamaat: '05:06',
    dhuhrAdhan: '12:15',
    dhuhrJamaat: '12:45',
    asrAdhan: '16:15',
    asrJamaat: '16:45',
    maghribAdhan: '18:10',
    maghribJamaat: '18:15',
    ishaAdhan: '19:45',
    ishaJamaat: '20:15',
    jumuahAdhan: '12:30',
    jumuahJamaat: '13:15',
  );

  void _showCityPicker(BuildContext context, WidgetRef ref) {
    final cities = [
      ('Darbhanga', 26.1542, 85.8918),
      ('Patna', 25.6110, 85.1570),
      ('New Delhi', 28.6507, 77.2334),
      ('Mumbai', 19.0760, 72.8777),
      ('Lucknow', 26.8467, 80.9462),
      ('Hyderabad', 17.3850, 78.4867),
      ('Kolkata', 22.5726, 88.3639),
    ];

    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Select City or GPS',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(Icons.my_location_rounded,
                    color: AppColors.primarySage),
                title: const Text('Use Live GPS Location'),
                onTap: () async {
                  Navigator.pop(ctx);
                  final ok = await ref
                      .read(appSessionProvider.notifier)
                      .requestDeviceLocation();
                  if (ok && context.mounted) {
                    await ref
                        .read(appSessionProvider.notifier)
                        .setCityLocation(
                          'Near Me',
                          ref.read(appSessionProvider).latitude,
                          ref.read(appSessionProvider).longitude,
                        );
                  }
                },
              ),
              const Divider(height: 8),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final c in cities)
                      ListTile(
                        leading: const Icon(Icons.location_city_rounded),
                        title: Text(c.$1),
                        onTap: () async {
                          Navigator.pop(ctx);
                          await ref
                              .read(appSessionProvider.notifier)
                              .setCityLocation(c.$1, c.$2, c.$3);
                        },
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(appSessionProvider);
    final activeMasjid = session.activeMasjid;
    final activeSettings = session.activePrayerSettings;
    final timings = activeMasjid?.timings ?? _fallbackTimings;
    final next = TimeUtils.computeNextJamaat(timings);
    final use24h = session.resolveUse24Hour(context);
    final nextMode =
        session.prayerModes[next.prayerKey] ?? PrayerAlertSoundMode.sound;
    final todayRows = timings.rowsForDate(DateTime.now());
    final selectedOffset = activeSettings.reminderOffsetsMinutes.isNotEmpty
        ? activeSettings.reminderOffsetsMinutes.first
        : 15;

    final gridItems = [
      (
        icon: Icons.location_on_rounded,
        label: 'Near Me',
        onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const ExploreScreen(initialMapMode: false),
              ),
            ),
      ),
      (
        icon: Icons.map_rounded,
        label: 'Masjid Map',
        onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const ExploreScreen(initialMapMode: true),
              ),
            ),
      ),
      (
        icon: Icons.explore_rounded,
        label: 'Qibla',
        onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const QiblaScreen()),
            ),
      ),
      (
        icon: Icons.grain_rounded,
        label: 'Tasbih',
        onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const TasbihScreen()),
            ),
      ),
      (
        icon: Icons.calendar_month_rounded,
        label: 'Hijri Calendar',
        onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const HijriCalendarScreen()),
            ),
      ),
      (
        icon: Icons.add_home_work_rounded,
        label: 'Add Masjid',
        onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CreateMasjidScreen()),
            ),
      ),
      (
        icon: Icons.menu_book_rounded,
        label: 'Quran',
        onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const QuranHubScreen()),
            ),
      ),
      (
        icon: Icons.auto_stories_rounded,
        label: 'Books',
        onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const HadithBooksScreen()),
            ),
      ),
      (
        icon: Icons.stars_rounded,
        label: '99 Names of Allah',
        onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NamesOfAllahScreen()),
            ),
      ),
    ];

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          EmeraldMosqueHeader(
            minHeight: 162,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 12, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => _showCityPicker(context, ref),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.location_on_rounded,
                                  color: Colors.white, size: 16),
                              const SizedBox(width: 5),
                              Text(
                                session.cityName,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                              const SizedBox(width: 2),
                              const Icon(Icons.keyboard_arrow_down_rounded,
                                  color: Colors.white, size: 18),
                            ],
                          ),
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Settings',
                        onPressed: onOpenSettings,
                        icon: const Icon(Icons.settings_outlined,
                            color: Colors.white),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => activeMasjid != null
                            ? PrayerTimesScreen(masjid: activeMasjid)
                            : const MyMasjidsScreen(),
                      ),
                    ),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.11),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color:
                                const Color(0xFFF3D48B).withValues(alpha: 0.28),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF3D48B)
                                        .withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        next.prayerName,
                                        style: const TextStyle(
                                          color: Color(0xFFF6DF9E),
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(width: 5),
                                      const Icon(
                                        Icons.nightlight_round,
                                        color: Color(0xFFF6DF9E),
                                        size: 14,
                                      ),
                                    ],
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  'in ${TimeUtils.formatCountdown(next.timeRemaining)}',
                                  style: const TextStyle(
                                    color: Color(0xFFF3D48B),
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              TimeUtils.formatTime(
                                next.jamaat24h,
                                use24Hour: use24h,
                              ),
                              style: const TextStyle(
                                color: Color(0xFFFCF9F0),
                                fontSize: 34,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    activeMasjid?.name ??
                                        'Local Reference Schedule',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Color(0xFFDDEAE2),
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                InkWell(
                                  borderRadius: BorderRadius.circular(18),
                                  onTap: () => ref
                                      .read(appSessionProvider.notifier)
                                      .cyclePrayerSoundMode(next.prayerKey),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          switch (nextMode) {
                                            PrayerAlertSoundMode.sound =>
                                              Icons.volume_up_rounded,
                                            PrayerAlertSoundMode.vibrate =>
                                              Icons.vibration_rounded,
                                            PrayerAlertSoundMode.silent =>
                                              Icons.volume_off_rounded,
                                          },
                                          size: 16,
                                          color: const Color(0xFFFCF9F0),
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          switch (nextMode) {
                                            PrayerAlertSoundMode.sound =>
                                              'Sound',
                                            PrayerAlertSoundMode.vibrate =>
                                              'Vibrate',
                                            PrayerAlertSoundMode.silent =>
                                              'Muted',
                                          },
                                          style: const TextStyle(
                                            color: Color(0xFFFCF9F0),
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Active Mosque 5-Prayer Timetable, Per-Prayer Sound/Mute & Reminder Dropdown
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            MosqueThumbnail(
                              photoUrl: activeMasjid?.displayPhotoUrl,
                              size: 48,
                              isVerified: activeMasjid?.isVerified ?? false,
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
                                          activeMasjid?.name ??
                                              'Local Reference Timings',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      if (activeMasjid != null)
                                        const VerificationDotBadge(
                                          isVerified: true,
                                        ),
                                    ],
                                  ),
                                  Text(
                                    activeMasjid?.address ??
                                        'Pick an active mosque in My Masjids for alerts',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.softMintTint,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.softBorder),
                          ),
                          child: Column(
                            children: [
                              for (final row in todayRows)
                                Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 5),
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 78,
                                        child: Text(
                                          row.label,
                                          style: TextStyle(
                                            fontWeight: row.key == next.prayerKey
                                                ? FontWeight.w800
                                                : FontWeight.w700,
                                            fontSize: 13.5,
                                            color: row.key == next.prayerKey
                                                ? AppColors.primarySage
                                                : AppColors.textPrimary,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: Text(
                                          'Adhan ${TimeUtils.formatTime(row.adhan, use24Hour: use24h)}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        TimeUtils.formatTime(
                                          row.jamaat,
                                          use24Hour: use24h,
                                        ),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13.5,
                                          color: AppColors.primaryDeep,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      InkWell(
                                        borderRadius: BorderRadius.circular(12),
                                        onTap: () => ref
                                            .read(appSessionProvider.notifier)
                                            .cyclePrayerSoundMode(row.key),
                                        child: Padding(
                                          padding: const EdgeInsets.all(4),
                                          child: Icon(
                                            switch (session
                                                    .prayerModes[row.key] ??
                                                PrayerAlertSoundMode.sound) {
                                              PrayerAlertSoundMode.sound =>
                                                Icons.volume_up_rounded,
                                              PrayerAlertSoundMode.vibrate =>
                                                Icons.vibration_rounded,
                                              PrayerAlertSoundMode.silent =>
                                                Icons
                                                    .notifications_off_outlined,
                                            },
                                            size: 19,
                                            color: (session
                                                        .prayerModes[row.key] ==
                                                    PrayerAlertSoundMode.silent)
                                                ? AppColors.unlistedRed
                                                : AppColors.primarySage,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => activeMasjid != null
                                    ? PrayerTimesScreen(masjid: activeMasjid)
                                    : const MyMasjidsScreen(),
                              ),
                            ),
                            child: Text(
                              activeMasjid != null
                                  ? 'Full Schedule & Calendar ->'
                                  : 'Select Active Prayer Mosque ->',
                            ),
                          ),
                        ),
                        if (activeMasjid != null) ...[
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
                                    'Reminder',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ),
                                DropdownButton<int>(
                                  value: const [30, 20, 15, 10, 0]
                                          .contains(selectedOffset)
                                      ? selectedOffset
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
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              TextButton.icon(
                                onPressed: () => triggerTestPrayerAlarm(
                                  masjidName: activeMasjid.name,
                                  prayerLabel: next.prayerName,
                                  jamaatDisplay: TimeUtils.formatTime(
                                    next.jamaat24h,
                                    use24Hour: use24h,
                                  ),
                                  soundMode: nextMode.name,
                                ),
                                icon: const Icon(
                                  Icons.notifications_active_outlined,
                                  size: 16,
                                ),
                                label: const Text('Test Alarm'),
                              ),
                              TextButton(
                                onPressed: () => ref
                                    .read(appSessionProvider.notifier)
                                    .switchActivePrayerMasjid(
                                      masjidId: activeSettings.alertsEnabled
                                          ? null
                                          : activeMasjid.masjidId,
                                      alertsEnabled:
                                          !activeSettings.alertsEnabled,
                                    ),
                                child: Text(
                                  activeSettings.alertsEnabled
                                      ? 'Turn Off Alerts'
                                      : 'Enable Alerts',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // 3x3 Feature Icon Grid matching approved UI Sheet
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: gridItems.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 0.98,
                  ),
                  itemBuilder: (_, idx) {
                    final item = gridItems[idx];
                    final isEmeraldHero = idx == 0;
                    final isGoldHero = idx == 2;
                    final tileBg = isEmeraldHero
                        ? AppColors.primarySage
                        : isGoldHero
                            ? AppColors.accentGold
                            : AppColors.surface;
                    final titleColor = isEmeraldHero
                        ? Colors.white
                        : isGoldHero
                            ? AppColors.primaryDeep
                            : AppColors.textPrimary;
                    final iconBoxBg = isEmeraldHero
                        ? Colors.white.withValues(alpha: 0.16)
                        : isGoldHero
                            ? Colors.white.withValues(alpha: 0.25)
                            : AppColors.softMintTint;
                    final iconColor = isEmeraldHero
                        ? const Color(0xFFF7E0A3)
                        : isGoldHero
                            ? AppColors.primaryDeep
                            : AppColors.primarySage;

                    return InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: item.onTap,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: tileBg,
                          borderRadius: BorderRadius.circular(18),
                          border: isEmeraldHero || isGoldHero
                              ? null
                              : Border.all(
                                  color: AppColors.softBorder
                                      .withValues(alpha: 0.85),
                                ),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.primaryDeep
                                  .withValues(alpha: 0.08),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: iconBoxBg,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: item.label == 'Tasbih'
                                  ? const Center(
                                      child: TasbihBeadLoopIcon(size: 26),
                                    )
                                  : Icon(
                                      item.icon,
                                      color: iconColor,
                                      size: 24,
                                    ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              item.label,
                              maxLines: 2,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: titleColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 16),

                // Academic & Skills Learning Banner matching the Ilmora UI layout
                InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () {
                    if (onOpenAcademic != null) {
                      onOpenAcademic!();
                    } else {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const SkillsScreen(),
                        ),
                      );
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF0B3F2C), Color(0xFF166144)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF3D48B)
                                .withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.school_rounded,
                            color: Color(0xFFF3D48B),
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Skills & Live Classes',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  color: Color(0xFFFCF9F0),
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Python, Web, AI, Design & Career Courses',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFFDCEADF),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.accentGold,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            'Explore',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primaryDeep,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (session.user?.role == UserRole.mosqueAdmin ||
                    session.user?.role == UserRole.superAdmin) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const MosqueAdminDashboard(),
                            ),
                          ),
                          icon: const Icon(Icons.tune_rounded, size: 18),
                          label: const Text('Mosque Studio'),
                        ),
                      ),
                      if (session.user?.role == UserRole.superAdmin) ...[
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const SuperAdminDashboard(),
                              ),
                            ),
                            icon: const Icon(
                              Icons.admin_panel_settings_outlined,
                              size: 18,
                            ),
                            label: const Text('Admin Console'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
