import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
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
import '../super_admin/alert_assets_screen.dart';
import '../super_admin/super_admin_dashboard.dart';
import '../tools/hijri_calendar_screen.dart';
import '../tools/names_of_allah_screen.dart';
import '../tools/qibla_screen.dart';
import '../tools/tasbih_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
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

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  Timer? _clockTimer;

  @override
  void initState() {
    super.initState();
    // Lightweight local 30-second tick so countdown & horizon arc advance with zero backend load.
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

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
  Widget build(BuildContext context) {
    final session = ref.watch(appSessionProvider);
    final activeMasjid = session.activeMasjid;
    final activeSettings = session.activePrayerSettings;
    final timings = activeMasjid?.timings ?? _fallbackTimings;
    final now = DateTime.now();
    final hijri = HijriDateInfo.fromGregorian(now);
    final next = TimeUtils.computeNextJamaat(timings, now: now);
    final use24h = session.resolveUse24Hour(context);
    final nextMode =
        session.prayerModes[next.prayerKey] ?? PrayerAlertSoundMode.sound;
    final todayRows = timings.rowsForDate(now);
    final selectedOffset = activeSettings.reminderOffsetsMinutes.isNotEmpty
        ? activeSettings.reminderOffsetsMinutes.first
        : 15;

    final tiles3D = [
      (
        icon: Icons.location_on_rounded,
        customIcon: null as Widget?,
        label: 'Near Me',
        finish: TileFinish3D.emerald,
        onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const ExploreScreen(initialMapMode: false),
              ),
            ),
      ),
      (
        icon: Icons.map_rounded,
        customIcon: null as Widget?,
        label: 'Masjid Map',
        finish: TileFinish3D.gold,
        onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const ExploreScreen(initialMapMode: true),
              ),
            ),
      ),
      (
        icon: Icons.explore_rounded,
        customIcon: null as Widget?,
        label: 'Qibla',
        finish: TileFinish3D.emerald,
        onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const QiblaScreen()),
            ),
      ),
      (
        icon: Icons.grain_rounded,
        customIcon: const TasbihBeadLoopIcon(size: 28) as Widget?,
        label: 'Tasbih',
        finish: TileFinish3D.ivory,
        onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const TasbihScreen()),
            ),
      ),
      (
        icon: Icons.calendar_month_rounded,
        customIcon: null as Widget?,
        label: 'Hijri',
        finish: TileFinish3D.gold,
        onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const HijriCalendarScreen()),
            ),
      ),
      (
        icon: Icons.menu_book_rounded,
        customIcon: null as Widget?,
        label: 'Quran',
        finish: TileFinish3D.emerald,
        onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const QuranHubScreen()),
            ),
      ),
      (
        icon: Icons.auto_stories_rounded,
        customIcon: null as Widget?,
        label: 'Books',
        finish: TileFinish3D.ivory,
        onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const HadithBooksScreen()),
            ),
      ),
      (
        icon: Icons.add_home_work_rounded,
        customIcon: null as Widget?,
        label: 'Add Masjid',
        finish: TileFinish3D.emerald,
        onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CreateMasjidScreen()),
            ),
      ),
    ];

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          AndalusianArchHeader(
            minHeight: 332,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 14, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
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
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: const Color(0xFFE3B761)
                                  .withValues(alpha: 0.35),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.location_on_rounded,
                                  color: Color(0xFFF3D48B), size: 15),
                              const SizedBox(width: 5),
                              Text(
                                session.cityName,
                                style: const TextStyle(
                                  color: Color(0xFFFCF7E8),
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(width: 2),
                              const Icon(Icons.keyboard_arrow_down_rounded,
                                  color: Color(0xFFF3D48B), size: 18),
                            ],
                          ),
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Settings',
                        onPressed: widget.onOpenSettings,
                        icon: const Icon(Icons.settings_outlined,
                            color: Color(0xFFF3D48B)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'Assalamu Alaikum',
                    style: GoogleFonts.playfairDisplay(
                      color: const Color(0xFFFCF7E8),
                      fontSize: 27,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${DateFormat('EEEE').format(now)}, ${hijri.day} ${hijri.monthName} • ${TimeUtils.formatTime(DateFormat('HH:mm').format(now), use24Hour: use24h)}',
                    style: const TextStyle(
                      color: Color(0xFFD5E5DA),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 16),
                  PrayerHorizonClockCard(
                    timings: timings,
                    nextPrayer: next,
                    use24Hour: use24h,
                    masjidName: activeMasjid?.name,
                    soundMode: nextMode,
                    onCycleSoundMode: () => ref
                        .read(appSessionProvider.notifier)
                        .cyclePrayerSoundMode(next.prayerKey),
                    onTapCard: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => activeMasjid != null
                            ? PrayerTimesScreen(masjid: activeMasjid)
                            : const MyMasjidsScreen(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Tactile 3D Glossy Rounded-Square Tiles (Exact Option 1 Layout)
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: tiles3D.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 14,
                    childAspectRatio: 0.78,
                  ),
                  itemBuilder: (_, idx) {
                    final t = tiles3D[idx];
                    return TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: Duration(milliseconds: 280 + idx * 45),
                      curve: Curves.easeOutCubic,
                      builder: (_, val, child) => Opacity(
                        opacity: val,
                        child: Transform.translate(
                          offset: Offset(0, (1 - val) * 14),
                          child: child,
                        ),
                      ),
                      child: GlossyTile3D(
                        finish: t.finish,
                        icon: t.icon,
                        customIcon: t.customIcon,
                        label: t.label,
                        onTap: t.onTap,
                      ),
                    );
                  },
                ),
                const SizedBox(height: 14),
                InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const NamesOfAllahScreen(),
                    ),
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: AppColors.accentGold.withValues(alpha: 0.45),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primaryDeep.withValues(alpha: 0.06),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFF0D48C), Color(0xFFCB963D)],
                            ),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: const Icon(
                            Icons.stars_rounded,
                            color: AppColors.primaryDeep,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '99 Names of Allah',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              Text(
                                'Asma ul-Husna with meanings & audio focus',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: AppColors.primarySage,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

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
                const SizedBox(height: 10),
                InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AlertAssetsScreen(
                        adminMode: session.user?.role == UserRole.superAdmin,
                      ),
                    ),
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: AppColors.primarySage.withValues(alpha: 0.3),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primaryDeep.withValues(alpha: 0.06),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF145E41), Color(0xFF062C1E)],
                            ),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: const Icon(
                            Icons.fullscreen_rounded,
                            color: Color(0xFFF5D587),
                            size: 21,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Set Fullscreen Alarm',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              Text(
                                'Choose prayer alert screen & custom Azan tone',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: AppColors.primarySage,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                // Academic & Skills Learning Banner matching the Royal UI layout
                InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () {
                    if (widget.onOpenAcademic != null) {
                      widget.onOpenAcademic!();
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
