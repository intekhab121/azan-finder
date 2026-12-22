import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/domain_models.dart';
import '../../core/utils/error_formatter.dart';
import '../../core/utils/time_utils.dart';
import '../../core/widgets/mosque_artwork.dart';

/// Dedicated Mosque Owner Studio designed for fast daily timing updates
/// with -5m/-1m/+1m/+5m steppers, Regular/Ramadan/Temporary presets, and quick notices.
class MosqueAdminDashboard extends ConsumerStatefulWidget {
  const MosqueAdminDashboard({super.key});

  @override
  ConsumerState<MosqueAdminDashboard> createState() =>
      _MosqueAdminDashboardState();
}

class _MosqueAdminDashboardState extends ConsumerState<MosqueAdminDashboard> {
  String? _selectedMasjidId;
  PrayerTimings? _draftTimings;
  bool _saving = false;

  void _initDraftFor(Masjid m) {
    if (_selectedMasjidId == m.masjidId && _draftTimings != null) return;
    _selectedMasjidId = m.masjidId;
    _draftTimings = m.timings ??
        PrayerTimings(
          masjidId: m.masjidId,
          fajrAdhan: '04:45',
          fajrJamaat: '05:15',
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
  }

  String _shiftHHmm(String hhmm, int deltaMinutes) {
    final parsed = TimeUtils.parseHHmm(hhmm);
    final total = (parsed.hour * 60 + parsed.minute + deltaMinutes + 1440) % 1440;
    final h = (total ~/ 60).toString().padLeft(2, '0');
    final m = (total % 60).toString().padLeft(2, '0');
    return '$h:$m';
  }

  void _setExactTime(String key, {required bool isAdhan, required String hhmm}) {
    final d = _draftTimings;
    if (d == null) return;
    setState(() {
      _draftTimings = PrayerTimings(
        masjidId: d.masjidId,
        timezone: d.timezone,
        fajrAdhan: key == 'fajr' && isAdhan ? hhmm : d.fajrAdhan,
        fajrJamaat: key == 'fajr' && !isAdhan ? hhmm : d.fajrJamaat,
        dhuhrAdhan: key == 'dhuhr' && isAdhan ? hhmm : d.dhuhrAdhan,
        dhuhrJamaat: key == 'dhuhr' && !isAdhan ? hhmm : d.dhuhrJamaat,
        asrAdhan: key == 'asr' && isAdhan ? hhmm : d.asrAdhan,
        asrJamaat: key == 'asr' && !isAdhan ? hhmm : d.asrJamaat,
        maghribAdhan: key == 'maghrib' && isAdhan ? hhmm : d.maghribAdhan,
        maghribJamaat: key == 'maghrib' && !isAdhan ? hhmm : d.maghribJamaat,
        ishaAdhan: key == 'isha' && isAdhan ? hhmm : d.ishaAdhan,
        ishaJamaat: key == 'isha' && !isAdhan ? hhmm : d.ishaJamaat,
        jumuahAdhan: key == 'jumuah' && isAdhan ? hhmm : d.jumuahAdhan,
        jumuahJamaat: key == 'jumuah' && !isAdhan ? hhmm : d.jumuahJamaat,
        scheduleType: d.scheduleType,
        version: d.version,
      );
    });
  }

  Future<void> _editTimeDialog({
    required String prayerKey,
    required String prayerLabel,
    required bool isAdhan,
    required String currentHHmm,
  }) async {
    final parsed = TimeUtils.parseHHmm(currentHHmm);
    var isPm = parsed.hour >= 12;
    final h12 = parsed.hour % 12 == 0 ? 12 : parsed.hour % 12;
    final hourCtrl = TextEditingController(text: h12.toString().padLeft(2, '0'));
    final minCtrl =
        TextEditingController(text: parsed.minute.toString().padLeft(2, '0'));
    String? err;

    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('Edit $prayerLabel ${isAdhan ? "Adhan" : "Jamaat"}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: hourCtrl,
                      keyboardType: TextInputType.number,
                      maxLength: 2,
                      decoration: const InputDecoration(
                        labelText: 'Hour (1-12)',
                        counterText: '',
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6),
                    child: Text(':',
                        style: TextStyle(
                            fontSize: 22, fontWeight: FontWeight.w800)),
                  ),
                  Expanded(
                    child: TextField(
                      controller: minCtrl,
                      keyboardType: TextInputType.number,
                      maxLength: 2,
                      decoration: const InputDecoration(
                        labelText: 'Min (00-59)',
                        counterText: '',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('AM')),
                  ButtonSegment(value: true, label: Text('PM')),
                ],
                selected: {isPm},
                onSelectionChanged: (s) => setLocal(() => isPm = s.first),
              ),
              if (err != null) ...[
                const SizedBox(height: 8),
                Text(
                  err!,
                  style: const TextStyle(
                    color: AppColors.unlistedRed,
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final h = int.tryParse(hourCtrl.text.trim());
                final m = int.tryParse(minCtrl.text.trim());
                if (h == null || h < 1 || h > 12 || m == null || m < 0 || m > 59) {
                  setLocal(() =>
                      err = 'Enter hour between 1-12 and minute between 00-59.');
                  return;
                }
                final hour24 = isPm ? (h == 12 ? 12 : h + 12) : (h == 12 ? 0 : h);
                final hhmm =
                    '${hour24.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
                Navigator.pop(ctx, hhmm);
              },
              child: const Text('Set Time'),
            ),
          ],
        ),
      ),
    );
    if (result != null) {
      _setExactTime(prayerKey, isAdhan: isAdhan, hhmm: result);
    }
  }

  void _adjustPrayerTime(String key, {required bool isAdhan, required int delta}) {
    final d = _draftTimings;
    if (d == null) return;
    setState(() {
      _draftTimings = PrayerTimings(
        masjidId: d.masjidId,
        timezone: d.timezone,
        fajrAdhan: key == 'fajr' && isAdhan ? _shiftHHmm(d.fajrAdhan, delta) : d.fajrAdhan,
        fajrJamaat: key == 'fajr' && !isAdhan ? _shiftHHmm(d.fajrJamaat, delta) : d.fajrJamaat,
        dhuhrAdhan: key == 'dhuhr' && isAdhan ? _shiftHHmm(d.dhuhrAdhan, delta) : d.dhuhrAdhan,
        dhuhrJamaat: key == 'dhuhr' && !isAdhan ? _shiftHHmm(d.dhuhrJamaat, delta) : d.dhuhrJamaat,
        asrAdhan: key == 'asr' && isAdhan ? _shiftHHmm(d.asrAdhan, delta) : d.asrAdhan,
        asrJamaat: key == 'asr' && !isAdhan ? _shiftHHmm(d.asrJamaat, delta) : d.asrJamaat,
        maghribAdhan: key == 'maghrib' && isAdhan ? _shiftHHmm(d.maghribAdhan, delta) : d.maghribAdhan,
        maghribJamaat: key == 'maghrib' && !isAdhan ? _shiftHHmm(d.maghribJamaat, delta) : d.maghribJamaat,
        ishaAdhan: key == 'isha' && isAdhan ? _shiftHHmm(d.ishaAdhan, delta) : d.ishaAdhan,
        ishaJamaat: key == 'isha' && !isAdhan ? _shiftHHmm(d.ishaJamaat, delta) : d.ishaJamaat,
        jumuahAdhan: key == 'jumuah' && isAdhan ? _shiftHHmm(d.jumuahAdhan, delta) : d.jumuahAdhan,
        jumuahJamaat: key == 'jumuah' && !isAdhan ? _shiftHHmm(d.jumuahJamaat, delta) : d.jumuahJamaat,
        scheduleType: d.scheduleType,
        version: d.version,
      );
    });
  }

  void _setScheduleType(ScheduleType type) {
    final d = _draftTimings;
    if (d == null) return;
    setState(() {
      _draftTimings = PrayerTimings(
        masjidId: d.masjidId,
        timezone: d.timezone,
        fajrAdhan: d.fajrAdhan,
        fajrJamaat: d.fajrJamaat,
        dhuhrAdhan: d.dhuhrAdhan,
        dhuhrJamaat: d.dhuhrJamaat,
        asrAdhan: d.asrAdhan,
        asrJamaat: d.asrJamaat,
        maghribAdhan: d.maghribAdhan,
        maghribJamaat: d.maghribJamaat,
        ishaAdhan: d.ishaAdhan,
        ishaJamaat: d.ishaJamaat,
        jumuahAdhan: d.jumuahAdhan,
        jumuahJamaat: d.jumuahJamaat,
        scheduleType: type,
        version: d.version,
      );
    });
  }

  Future<void> _updateMasjidDp(Masjid m) async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1080,
      imageQuality: 85,
    );
    if (picked == null) return;
    setState(() => _saving = true);
    try {
      final bytes = await picked.readAsBytes();
      final repo = ref.read(repositoryProvider);
      final url = await repo.uploadMediaBytes(
        bucket: 'masjid-media',
        path:
            'masjid_dp/${m.masjidId}_${DateTime.now().millisecondsSinceEpoch}.jpg',
        bytes: bytes,
      );
      await repo.updateMasjidMedia(
        masjidId: m.masjidId,
        photoUrl: url,
      );
      await ref.read(appSessionProvider.notifier).refresh();
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${m.name} display photo updated!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.unlistedRed,
            content: Text(ErrorFormatter.friendly(e)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _addGalleryPhoto(Masjid m) async {
    final pickedList = await ImagePicker().pickMultiImage(
      maxWidth: 1200,
      imageQuality: 82,
    );
    if (pickedList.isEmpty) return;
    setState(() => _saving = true);
    try {
      final repo = ref.read(repositoryProvider);
      final uploadedUrls = <String>[];
      for (var i = 0; i < pickedList.length; i++) {
        final bytes = await pickedList[i].readAsBytes();
        final url = await repo.uploadMediaBytes(
          bucket: 'masjid-media',
          path:
              'masjid_gallery/${m.masjidId}_${DateTime.now().millisecondsSinceEpoch}_$i.jpg',
          bytes: bytes,
        );
        uploadedUrls.add(url);
      }
      final nextGallery = [...m.galleryUrls, ...uploadedUrls];
      await repo.updateMasjidMedia(
        masjidId: m.masjidId,
        galleryUrls: nextGallery,
      );
      await ref.read(appSessionProvider.notifier).refresh();
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Added ${uploadedUrls.length} photo(s) to mosque gallery!',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.unlistedRed,
            content: Text(ErrorFormatter.friendly(e)),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _publishTimings(Masjid m, {bool confirmUnusual = false}) async {
    final draft = _draftTimings;
    if (draft == null) return;
    setState(() => _saving = true);
    try {
      final updated = await ref.read(repositoryProvider).updateTimetable(
            masjidId: m.masjidId,
            timings: draft,
            confirmUnusualChange: confirmUnusual,
            changeSummary:
                'Daily studio publish (${draft.scheduleType.name})',
          );
      _draftTimings = updated;
      await ref.read(appSessionProvider.notifier).refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Published ${m.name} timetable v${updated.version}!',
            ),
          ),
        );
      }
    } catch (e) {
      final msg = e.toString();
      if (!confirmUnusual &&
          msg.toLowerCase().contains('unusual') &&
          mounted) {
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Confirm Unusual Timing Change'),
            content: Text(msg.replaceFirst('Bad state: ', '')),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Confirm & Publish'),
              ),
            ],
          ),
        );
        if (ok == true) {
          await _publishTimings(m, confirmUnusual: true);
        }
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg.replaceFirst('Bad state: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(appSessionProvider);
    final repo = ref.watch(repositoryProvider);
    final uid = session.user?.uid ?? '';

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Column(
        children: [
          EmeraldMosqueHeader(
            minHeight: 112,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 12, 16),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_rounded,
                        color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Mosque Owner Studio',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Quick daily Jamaat & Adhan adjustments',
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Masjid>>(
              future: repo.getManagedMasjids(uid),
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting &&
                    _draftTimings == null) {
                  return const Center(child: CircularProgressIndicator());
                }
                final masjids = snap.data ?? const [];
                if (masjids.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'No authorized mosques found for this account yet.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }

                final selected = masjids
                        .where((m) => m.masjidId == _selectedMasjidId)
                        .firstOrNull ??
                    masjids.first;
                _initDraftFor(selected);
                final draft = _draftTimings!;

                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                  children: [
                    if (masjids.length > 1)
                      DropdownButtonFormField<String>(
                        initialValue: selected.masjidId,
                        decoration: const InputDecoration(
                          labelText: 'Select Managed Masjid',
                        ),
                        items: [
                          for (final m in masjids)
                            DropdownMenuItem(
                              value: m.masjidId,
                              child: Text(m.name),
                            ),
                        ],
                        onChanged: (id) {
                          final picked = masjids
                              .where((m) => m.masjidId == id)
                              .firstOrNull;
                          if (picked != null) {
                            setState(() {
                              _selectedMasjidId = null;
                              _draftTimings = null;
                              _initDraftFor(picked);
                            });
                          }
                        },
                      ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.softMintTint,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.softBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  selected.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                              Text(
                                'v${draft.version}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primarySage,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Status: ${selected.verificationStatus.name.toUpperCase()} • ${selected.followerCount} followers',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          SegmentedButton<ScheduleType>(
                            segments: const [
                              ButtonSegment(
                                  value: ScheduleType.regular,
                                  label: Text('Regular')),
                              ButtonSegment(
                                  value: ScheduleType.ramadan,
                                  label: Text('Ramadan')),
                              ButtonSegment(
                                  value: ScheduleType.temporary,
                                  label: Text('Temp')),
                            ],
                            selected: {draft.scheduleType},
                            onSelectionChanged: (s) =>
                                _setScheduleType(s.first),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    for (final row in draft.rows)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: AppColors.softBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              row.label,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primaryDeep,
                              ),
                            ),
                            const SizedBox(height: 8),
                            _StepperTimeRow(
                              label: 'Adhan',
                              time24h: row.adhan,
                              use24Hour: session.resolveUse24Hour(context),
                              onEditTap: () => _editTimeDialog(
                                prayerKey: row.key,
                                prayerLabel: row.label,
                                isAdhan: true,
                                currentHHmm: row.adhan,
                              ),
                              onDelta: (d) => _adjustPrayerTime(
                                row.key,
                                isAdhan: true,
                                delta: d,
                              ),
                            ),
                            const SizedBox(height: 8),
                            _StepperTimeRow(
                              label: 'Jamaat',
                              time24h: row.jamaat,
                              use24Hour: session.resolveUse24Hour(context),
                              highlight: true,
                              onEditTap: () => _editTimeDialog(
                                prayerKey: row.key,
                                prayerLabel: row.label,
                                isAdhan: false,
                                currentHHmm: row.jamaat,
                              ),
                              onDelta: (d) => _adjustPrayerTime(
                                row.key,
                                isAdhan: false,
                                delta: d,
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      onPressed:
                          _saving ? null : () => _publishTimings(selected),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primarySage,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28),
                        ),
                      ),
                      icon: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.publish_rounded),
                      label: const Text(
                        "Publish Today's Timings",
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _publishPostDialog(selected),
                            icon: const Icon(Icons.campaign_outlined),
                            label: const Text('Quick Notice'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                _viewHistoryDialog(selected.masjidId),
                            icon: const Icon(Icons.history_rounded),
                            label: const Text('History'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed:
                                _saving ? null : () => _updateMasjidDp(selected),
                            icon: const Icon(Icons.photo_camera_outlined),
                            label: const Text('Change DP'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _saving
                                ? null
                                : () => _addGalleryPhoto(selected),
                            icon: const Icon(Icons.add_photo_alternate_outlined),
                            label: Text(
                              'Add Photos (${selected.galleryUrls.length})',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ],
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
          title: Text('Quick Notice — ${m.name}'),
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
                    const SnackBar(content: Text('Notice published.')),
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

class _StepperTimeRow extends StatelessWidget {
  final String label;
  final String time24h;
  final bool use24Hour;
  final bool highlight;
  final VoidCallback onEditTap;
  final ValueChanged<int> onDelta;

  const _StepperTimeRow({
    required this.label,
    required this.time24h,
    required this.use24Hour,
    this.highlight = false,
    required this.onEditTap,
    required this.onDelta,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 54,
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: highlight ? AppColors.primarySage : AppColors.textSecondary,
            ),
          ),
        ),
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onEditTap,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    TimeUtils.formatTime(time24h, use24Hour: use24Hour),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: highlight
                          ? AppColors.primaryDeep
                          : AppColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.edit_outlined,
                  size: 15,
                  color: AppColors.primarySage,
                ),
              ],
            ),
          ),
        ),
        for (final step in [-5, -1, 1, 5])
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => onDelta(step),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
                decoration: BoxDecoration(
                  color: highlight
                      ? AppColors.softContainer
                      : AppColors.softMintTint,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  step > 0 ? '+$step' : '$step',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryDeep,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
