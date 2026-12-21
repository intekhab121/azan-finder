import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/app_localizations.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/domain_models.dart';
import '../../core/utils/time_utils.dart';
import '../../core/widgets/mosque_artwork.dart';
import '../../core/widgets/status_badges.dart';
import '../discovery/directions_screen.dart';
import 'prayer_times_screen.dart';

class MasjidDetailScreen extends ConsumerWidget {
  final String masjidId;

  const MasjidDetailScreen({super.key, required this.masjidId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final session = ref.watch(appSessionProvider);
    final repo = ref.watch(repositoryProvider);

    return Scaffold(
      body: FutureBuilder<Masjid?>(
        future: repo.getMasjidById(masjidId),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final masjid = snap.data;
          if (masjid == null) {
            return const Center(child: Text('Masjid not found.'));
          }

          final isFollowed = session.followedMasjids
              .any((m) => m.masjidId == masjid.masjidId);
          final next = masjid.timings != null
              ? TimeUtils.computeNextJamaat(masjid.timings!)
              : null;

          return CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 200,
                pinned: true,
                leading: Padding(
                  padding: const EdgeInsets.all(8),
                  child: CircleAvatar(
                    backgroundColor: AppColors.surface,
                    child: IconButton(
                      icon: const Icon(
                        Icons.arrow_back,
                        color: AppColors.textPrimary,
                      ),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                ),
                actions: [
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: CircleAvatar(
                      backgroundColor: AppColors.surface,
                      child: IconButton(
                        tooltip: 'Report Incorrect Info / Duplicate',
                        icon: const Icon(
                          Icons.flag_outlined,
                          color: AppColors.unlistedRed,
                        ),
                        onPressed: () =>
                            _showReportDialog(context, ref, masjid.masjidId),
                      ),
                    ),
                  ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  background: MosqueSkylineHeader(
                    height: 220,
                    child: Center(
                      child: MosqueThumbnail(
                        photoUrl: masjid.photoUrl,
                        size: 96,
                        isVerified: masjid.isVerified,
                      ),
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.all(16),
                sliver: SliverList.list(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            masjid.name,
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                        ),
                        VerificationDotBadge(isVerified: masjid.isVerified),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 16,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '${masjid.address}, ${masjid.city}',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (next != null) ...[
                      const SizedBox(height: 16),
                      InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => PrayerTimesScreen(masjid: masjid),
                          ),
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.softContainer,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: AppColors.softBorder),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.access_time,
                                color: AppColors.primarySage,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Jamaat Timings',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    Text(
                                      '${next.prayerName} – ${TimeUtils.formatTime(next.jamaat24h, use24Hour: session.resolveUse24Hour(context))}',
                                      style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right),
                            ],
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: masjid.isVerified
                                ? () async {
                                    try {
                                      await ref
                                          .read(appSessionProvider.notifier)
                                          .toggleFollowMasjid(masjid.masjidId);
                                    } catch (_) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Sign in from Profile to follow mosques.',
                                            ),
                                          ),
                                        );
                                      }
                                    }
                                  }
                                : null,
                            icon: Icon(
                              isFollowed
                                  ? Icons.check_circle_rounded
                                  : Icons.favorite_border_rounded,
                              size: 18,
                            ),
                            label: Text(
                              isFollowed ? l10n.t('following') : l10n.t('follow'),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => DirectionsScreen(
                                  name: masjid.name,
                                  address: '${masjid.address}, ${masjid.city}',
                                  latitude: masjid.latitude,
                                  longitude: masjid.longitude,
                                  photoUrl: masjid.photoUrl,
                                  isVerified: masjid.isVerified,
                                ),
                              ),
                            ),
                            icon: const Icon(Icons.near_me_outlined, size: 18),
                            label: Text(l10n.t('directions')),
                          ),
                        ),
                      ],
                    ),
                    if (masjid.isVerified) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.tonalIcon(
                          onPressed: () async {
                            final isCurrentlyActive =
                                session.activePrayerSettings.activeMasjidId ==
                                        masjid.masjidId &&
                                    session.activePrayerSettings.alertsEnabled;
                            await ref
                                .read(appSessionProvider.notifier)
                                .switchActivePrayerMasjid(
                                  masjidId:
                                      isCurrentlyActive ? null : masjid.masjidId,
                                  alertsEnabled: !isCurrentlyActive,
                                );
                          },
                          icon: Icon(
                            (session.activePrayerSettings.activeMasjidId ==
                                        masjid.masjidId &&
                                    session.activePrayerSettings.alertsEnabled)
                                ? Icons.notifications_active_rounded
                                : Icons.notifications_none_rounded,
                          ),
                          label: Text(
                            (session.activePrayerSettings.activeMasjidId ==
                                        masjid.masjidId &&
                                    session.activePrayerSettings.alertsEnabled)
                                ? 'Active Prayer Alert On (Tap to Mute)'
                                : l10n.t('setActiveAlert'),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    Text(
                      'About This Masjid',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'A peaceful verified mosque in ${masjid.city}, ${masjid.state} with regular Jamaat timings and community updates.',
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                    if (masjid.galleryUrls.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      Text(
                        'Masjid Photos',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 140,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: masjid.galleryUrls.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 10),
                          itemBuilder: (_, idx) => ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.network(
                              masjid.galleryUrls[idx],
                              width: 180,
                              height: 140,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                width: 180,
                                height: 140,
                                color: AppColors.softMintTint,
                                child: const Icon(Icons.mosque_outlined),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showReportDialog(BuildContext context, WidgetRef ref, String masjidId) {
    final detailsCtrl = TextEditingController();
    var reason = 'Incorrect Prayer Timing';
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Report Information'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: reason,
                items: const [
                  DropdownMenuItem(
                    value: 'Incorrect Prayer Timing',
                    child: Text('Incorrect Prayer Timing'),
                  ),
                  DropdownMenuItem(
                    value: 'Duplicate Mosque Listing',
                    child: Text('Duplicate Mosque Listing'),
                  ),
                  DropdownMenuItem(
                    value: 'Wrong Location / Address',
                    child: Text('Wrong Location / Address'),
                  ),
                ],
                onChanged: (v) => setLocal(() => reason = v ?? reason),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: detailsCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Details',
                  hintText: 'Share accurate details for review...',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                try {
                  await ref.read(repositoryProvider).submitReport(
                        targetType: reason.contains('Duplicate')
                            ? 'duplicate_masjid'
                            : 'masjid',
                        targetId: masjidId,
                        reason: reason,
                        details: detailsCtrl.text.trim(),
                      );
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Report submitted for review.'),
                      ),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(e.toString())),
                    );
                  }
                }
              },
              child: const Text('Submit'),
            ),
          ],
        ),
      ),
    );
  }
}
