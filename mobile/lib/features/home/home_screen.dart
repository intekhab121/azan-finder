import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/app_localizations.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/domain_models.dart';
import '../../core/utils/time_utils.dart';
import '../../core/widgets/mosque_artwork.dart';
import '../masjid/prayer_times_screen.dart';

class HomeScreen extends ConsumerWidget {
  final VoidCallback onOpenExplore;
  final VoidCallback onOpenMyMasjids;
  final VoidCallback onOpenCommunity;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenAiAssistant;

  const HomeScreen({
    super.key,
    required this.onOpenExplore,
    required this.onOpenMyMasjids,
    required this.onOpenCommunity,
    required this.onOpenProfile,
    required this.onOpenAiAssistant,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(appSessionProvider);
    final l10n = AppLocalizations.of(context);
    final repo = ref.watch(repositoryProvider);
    final activeMasjid = session.activeMasjid;
    final timings = activeMasjid?.timings;

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          MosqueSkylineHeader(
            height: 258,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      IconButton.filledTonal(
                        tooltip: l10n.t('askAi'),
                        onPressed: onOpenAiAssistant,
                        icon: const Icon(
                          Icons.auto_awesome_outlined,
                          color: AppColors.primarySage,
                        ),
                      ),
                    ],
                  ),
                  const Icon(
                    Icons.mosque_rounded,
                    size: 40,
                    color: AppColors.primarySage,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.t('appTitle'),
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontSize: 22,
                        ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Find • Verify • Connect',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primarySage,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Text(
                      'Verified Jamaat timings, nearby mosque discovery, and peaceful community updates.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: onOpenExplore,
                    borderRadius: BorderRadius.circular(24),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 13,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: AppColors.softBorder),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.search_rounded,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              l10n.t('searchHint'),
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 14,
                              ),
                            ),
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
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 4-shortcut grid matching Image 1
                Row(
                  children: [
                    _ShortcutTile(
                      icon: Icons.location_on_outlined,
                      label: 'Nearby\nMosques',
                      onTap: onOpenExplore,
                    ),
                    const SizedBox(width: 10),
                    _ShortcutTile(
                      icon: Icons.mosque_outlined,
                      label: 'My\nMasjids',
                      onTap: onOpenMyMasjids,
                    ),
                    const SizedBox(width: 10),
                    _ShortcutTile(
                      icon: Icons.groups_outlined,
                      label: 'Community',
                      onTap: onOpenCommunity,
                    ),
                    const SizedBox(width: 10),
                    _ShortcutTile(
                      icon: Icons.person_outline,
                      label: 'Profile',
                      onTap: onOpenProfile,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Upcoming Prayer Card (tapping opens full Prayer Times screen)
                _UpcomingPrayerSummaryCard(
                  activeMasjid: activeMasjid,
                  timings: timings,
                  use24Hour: session.use24Hour,
                  onTap: activeMasjid == null
                      ? onOpenMyMasjids
                      : () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  PrayerTimesScreen(masjid: activeMasjid),
                            ),
                          ),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Quick Access',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    TextButton(
                      onPressed: onOpenCommunity,
                      child: const Text('See All ->'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                FutureBuilder<List<Announcement>>(
                  future: repo.getAnnouncementsFeed(),
                  builder: (context, snap) {
                    final list =
                        (snap.data ?? const <Announcement>[]).take(2).toList();
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: CircularProgressIndicator(),
                        ),
                      );
                    }
                    if (list.isEmpty) {
                      return const Card(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: Text('No recent notices.'),
                        ),
                      );
                    }
                    return Row(
                      children: [
                        for (var i = 0; i < list.length; i++) ...[
                          if (i > 0) const SizedBox(width: 10),
                          Expanded(
                            child: Card(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(18),
                                onTap: onOpenCommunity,
                                child: Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: AppColors.softContainer,
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Icon(
                                          i == 0
                                              ? Icons.calendar_today_outlined
                                              : Icons.groups_outlined,
                                          size: 20,
                                          color: AppColors.primarySage,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          list[i].title,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ShortcutTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ShortcutTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: AppColors.softContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: AppColors.primarySage, size: 22),
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _UpcomingPrayerSummaryCard extends StatelessWidget {
  final Masjid? activeMasjid;
  final PrayerTimings? timings;
  final bool use24Hour;
  final VoidCallback onTap;

  const _UpcomingPrayerSummaryCard({
    required this.activeMasjid,
    required this.timings,
    required this.use24Hour,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    if (activeMasjid == null || timings == null) {
      return Card(
        child: ListTile(
          onTap: onTap,
          leading: const CircleAvatar(
            backgroundColor: AppColors.softContainer,
            child: Icon(Icons.mosque, color: AppColors.primarySage),
          ),
          title: const Text(
            'Select Your Prayer Mosque',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: const Text('Tap to choose a verified mosque'),
          trailing: const Icon(Icons.chevron_right),
        ),
      );
    }

    final next = TimeUtils.computeNextJamaat(timings!);
    final rows = timings!.rows;
    final nextIdx = rows.indexWhere((r) => r.key == next.prayerKey);
    final following = rows[(nextIdx + 1) % rows.length];

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: AppColors.softContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.wb_twilight_rounded,
                  color: AppColors.primarySage,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Upcoming Prayer • ${activeMasjid!.name}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${next.prayerName}  ${TimeUtils.formatTime(next.jamaat24h, use24Hour: use24Hour)}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'Next: ${following.label}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  Text(
                    TimeUtils.formatTime(following.jamaat, use24Hour: use24Hour),
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primarySage,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right, color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
