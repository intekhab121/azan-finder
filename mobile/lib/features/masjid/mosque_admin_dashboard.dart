import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/domain_models.dart';

class MosqueAdminDashboard extends ConsumerStatefulWidget {
  const MosqueAdminDashboard({super.key});

  @override
  ConsumerState<MosqueAdminDashboard> createState() =>
      _MosqueAdminDashboardState();
}

class _MosqueAdminDashboardState extends ConsumerState<MosqueAdminDashboard> {
  @override
  Widget build(BuildContext context) {
    final session = ref.watch(appSessionProvider);
    final repo = ref.watch(repositoryProvider);
    final uid = session.user?.uid ?? '';

    return Scaffold(
      appBar: AppBar(title: const Text('Mosque Admin Dashboard')),
      body: FutureBuilder<List<Masjid>>(
        future: repo.getManagedMasjids(uid),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final masjids = snap.data ?? const [];
          if (masjids.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No authorized mosques found for this account.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: masjids.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final m = masjids[index];
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        m.name,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Status: ${m.verificationStatus.name.toUpperCase()} • Followers: ${m.followerCount}',
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: () => _editTimetableDialog(m),
                            icon: const Icon(Icons.schedule),
                            label: const Text('Update Timetable'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _publishPostDialog(m),
                            icon: const Icon(Icons.campaign_outlined),
                            label: const Text('Publish Announcement'),
                          ),
                          TextButton.icon(
                            onPressed: () => _viewHistoryDialog(m.masjidId),
                            icon: const Icon(Icons.history),
                            label: const Text('History'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _editTimetableDialog(Masjid m) {
    final t = m.timings ??
        PrayerTimings(
          masjidId: m.masjidId,
          fajrAdhan: '04:30',
          fajrJamaat: '05:00',
          dhuhrAdhan: '12:30',
          dhuhrJamaat: '13:00',
          asrAdhan: '16:15',
          asrJamaat: '16:45',
          maghribAdhan: '18:10',
          maghribJamaat: '18:15',
          ishaAdhan: '19:45',
          ishaJamaat: '20:15',
          jumuahAdhan: '12:30',
          jumuahJamaat: '13:15',
        );
    final asrCtrl = TextEditingController(text: t.asrJamaat);
    final ishaCtrl = TextEditingController(text: t.ishaJamaat);
    var scheduleType = t.scheduleType;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('Edit Timetable — ${m.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<ScheduleType>(
                initialValue: scheduleType,
                items: ScheduleType.values
                    .map(
                      (s) => DropdownMenuItem(
                        value: s,
                        child: Text(s.name.toUpperCase()),
                      ),
                    )
                    .toList(),
                onChanged: (v) =>
                    setLocal(() => scheduleType = v ?? scheduleType),
                decoration: const InputDecoration(labelText: 'Schedule Type'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: asrCtrl,
                decoration:
                    const InputDecoration(labelText: 'Asr Jamaat (HH:mm)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: ishaCtrl,
                decoration:
                    const InputDecoration(labelText: 'Isha Jamaat (HH:mm)'),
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
                final updated = PrayerTimings(
                  masjidId: m.masjidId,
                  timezone: t.timezone,
                  fajrAdhan: t.fajrAdhan,
                  fajrJamaat: t.fajrJamaat,
                  dhuhrAdhan: t.dhuhrAdhan,
                  dhuhrJamaat: t.dhuhrJamaat,
                  asrAdhan: t.asrAdhan,
                  asrJamaat: asrCtrl.text.trim(),
                  maghribAdhan: t.maghribAdhan,
                  maghribJamaat: t.maghribJamaat,
                  ishaAdhan: t.ishaAdhan,
                  ishaJamaat: ishaCtrl.text.trim(),
                  jumuahAdhan: t.jumuahAdhan,
                  jumuahJamaat: t.jumuahJamaat,
                  scheduleType: scheduleType,
                );
                try {
                  await ref.read(repositoryProvider).updateTimetable(
                        masjidId: m.masjidId,
                        timings: updated,
                      );
                  await ref.read(appSessionProvider.notifier).refresh();
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) setState(() {});
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: AppColors.unlistedRed,
                        content: Text(e.toString()),
                      ),
                    );
                  }
                }
              },
              child: const Text('Publish'),
            ),
          ],
        ),
      ),
    );
  }

  void _publishPostDialog(Masjid m) {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    var important = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('Announcement — ${m.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Title'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Description'),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Send Important Push Notification'),
                value: important,
                onChanged: (v) => setLocal(() => important = v ?? false),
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
                await ref.read(repositoryProvider).publishAnnouncement(
                      sourceType: 'masjid',
                      sourceId: m.masjidId,
                      category: important ? 'important' : 'community',
                      title: titleCtrl.text,
                      description: descCtrl.text,
                      isImportantPush: important,
                    );
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Announcement published.')),
                  );
                }
              },
              child: const Text('Post'),
            ),
          ],
        ),
      ),
    );
  }

  void _viewHistoryDialog(String masjidId) async {
    final history =
        await ref.read(repositoryProvider).getTimetableHistory(masjidId);
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Timetable History'),
        content: SizedBox(
          width: 320,
          child: history.isEmpty
              ? const Text('No timetable revisions recorded yet.')
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: history.length,
                  itemBuilder: (_, i) => ListTile(
                    title: Text('v${history[i]['version']}'),
                    subtitle: Text('${history[i]['changeSummary']}'),
                  ),
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}
