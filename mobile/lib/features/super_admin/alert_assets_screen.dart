import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/domain_models.dart';
import '../../core/services/prayer_notification_scheduler.dart';
import '../../core/utils/error_formatter.dart';
import '../../core/widgets/mosque_artwork.dart';

/// Shared screen for both:
/// - Super Admins: upload/delete Alert Tones & Full-Screen Alert Images
/// - Users: choose preferred Alert Tone & Full-Screen Alert Image with live preview
class AlertAssetsScreen extends ConsumerStatefulWidget {
  final bool adminMode;

  const AlertAssetsScreen({super.key, this.adminMode = false});

  @override
  ConsumerState<AlertAssetsScreen> createState() => _AlertAssetsScreenState();
}

class _AlertAssetsScreenState extends ConsumerState<AlertAssetsScreen> {
  int _tab = 0; // 0 = Alert Tones, 1 = Full-Screen Alert Images
  bool _busy = false;

  Future<void> _addToneDialog() async {
    final titleCtrl = TextEditingController();
    File? audioFile;
    String ext = 'mp3';
    var isDefault = true;
    var uploading = false;

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            18,
            18,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Add Alert Tone (Audio)',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Tone Name * (e.g., Makkah Azan)',
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: uploading
                    ? null
                    : () async {
                        final picked = await FilePicker.pickFile(
                          type: FileType.custom,
                          allowedExtensions: ['mp3', 'wav', 'm4a', 'ogg', 'aac'],
                        );
                        if (picked?.path != null) {
                          setModal(() {
                            audioFile = File(picked!.path!);
                            ext = (picked.extension ?? 'mp3').toLowerCase();
                            if (titleCtrl.text.trim().isEmpty) {
                              titleCtrl.text = picked.name
                                  .replaceAll(RegExp(r'\.[^.]+$'), '');
                            }
                          });
                        }
                      },
                icon: Icon(
                  audioFile != null
                      ? Icons.check_circle_rounded
                      : Icons.audiotrack_rounded,
                ),
                label: Text(
                  audioFile != null
                      ? 'Audio Ready (${ext.toUpperCase()})'
                      : 'Select Audio File (MP3 / WAV / M4A) *',
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: isDefault,
                onChanged: uploading
                    ? null
                    : (v) => setModal(() => isDefault = v),
                title: const Text('Set as Default Alert Tone'),
              ),
              const SizedBox(height: 10),
              FilledButton(
                onPressed: uploading
                    ? null
                    : () async {
                        if (titleCtrl.text.trim().isEmpty || audioFile == null) {
                          return;
                        }
                        setModal(() => uploading = true);
                        try {
                          final repo = ref.read(repositoryProvider);
                          final id =
                              'tone_${const Uuid().v4().substring(0, 8)}';
                          final bytes = await audioFile!.readAsBytes();
                          final url = await repo.uploadMediaBytes(
                            bucket: 'alert-media',
                            path: 'tones/$id.$ext',
                            bytes: bytes,
                            contentType: 'audio/$ext',
                          );
                          await repo.upsertAlertAsset(
                            AlertAsset(
                              assetId: id,
                              assetType: 'tone',
                              title: titleCtrl.text.trim(),
                              fileUrl: url,
                              isDefault: isDefault,
                            ),
                          );
                          if (ctx.mounted) Navigator.pop(ctx, true);
                        } catch (e) {
                          setModal(() => uploading = false);
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(
                                backgroundColor: AppColors.unlistedRed,
                                content: Text(ErrorFormatter.friendly(e)),
                              ),
                            );
                          }
                        }
                      },
                child: uploading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Upload Alert Tone'),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok == true) {
      ref.invalidate(alertAssetsProvider);
    }
  }

  Future<void> _addImageDialog() async {
    final titleCtrl = TextEditingController();
    Uint8List? imageBytes;
    var isDefault = true;
    var uploading = false;

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.fromLTRB(
            18,
            18,
            18,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Add Full-Screen Alert Image',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Wallpaper Title * (e.g., Masjid Nabawi Night)',
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: uploading
                    ? null
                    : () async {
                        final pick = await ImagePicker().pickImage(
                          source: ImageSource.gallery,
                          maxWidth: 1440,
                          imageQuality: 85,
                        );
                        if (pick != null) {
                          final b = await pick.readAsBytes();
                          setModal(() => imageBytes = b);
                        }
                      },
                icon: Icon(
                  imageBytes != null
                      ? Icons.check_circle_rounded
                      : Icons.image_outlined,
                ),
                label: Text(
                  imageBytes != null
                      ? 'Image Selected ✓'
                      : 'Choose Full-Screen Image *',
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: isDefault,
                onChanged: uploading
                    ? null
                    : (v) => setModal(() => isDefault = v),
                title: const Text('Set as Default Full-Screen Image'),
              ),
              const SizedBox(height: 10),
              FilledButton(
                onPressed: uploading
                    ? null
                    : () async {
                        if (titleCtrl.text.trim().isEmpty || imageBytes == null) {
                          return;
                        }
                        setModal(() => uploading = true);
                        try {
                          final repo = ref.read(repositoryProvider);
                          final id =
                              'img_${const Uuid().v4().substring(0, 8)}';
                          final url = await repo.uploadMediaBytes(
                            bucket: 'alert-media',
                            path: 'images/$id.jpg',
                            bytes: imageBytes!,
                          );
                          await repo.upsertAlertAsset(
                            AlertAsset(
                              assetId: id,
                              assetType: 'image',
                              title: titleCtrl.text.trim(),
                              fileUrl: url,
                              isDefault: isDefault,
                            ),
                          );
                          if (ctx.mounted) Navigator.pop(ctx, true);
                        } catch (e) {
                          setModal(() => uploading = false);
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(
                                backgroundColor: AppColors.unlistedRed,
                                content: Text(ErrorFormatter.friendly(e)),
                              ),
                            );
                          }
                        }
                      },
                child: uploading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Upload Alert Image'),
              ),
            ],
          ),
        ),
      ),
    );
    if (ok == true) {
      ref.invalidate(alertAssetsProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(appSessionProvider);
    final isAdmin = widget.adminMode &&
        session.user?.role == UserRole.superAdmin;
    final assetsAsync = ref.watch(alertAssetsProvider);

    return Scaffold(
      backgroundColor: AppColors.canvas,
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              onPressed: _tab == 0 ? _addToneDialog : _addImageDialog,
              backgroundColor: AppColors.primarySage,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: Text(_tab == 0 ? 'Add Tone' : 'Add Alert Image'),
            )
          : null,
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
                    child: Text(
                      'Prayer Alert Tone & Screen',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Test Full-Screen Alarm',
                    icon: const Icon(Icons.play_circle_outline_rounded,
                        color: Colors.white),
                    onPressed: () => triggerTestPrayerAlarm(
                      masjidName:
                          session.activeMasjid?.name ?? 'Azan Finder Preview',
                      prayerLabel: 'Fajr',
                      jamaatDisplay: '05:15 AM',
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(
                  value: 0,
                  icon: Icon(Icons.music_note_rounded, size: 18),
                  label: Text('Alert Tones'),
                ),
                ButtonSegment(
                  value: 1,
                  icon: Icon(Icons.wallpaper_rounded, size: 18),
                  label: Text('Alert Screen Image'),
                ),
              ],
              selected: {_tab},
              onSelectionChanged: (s) => setState(() => _tab = s.first),
            ),
          ),
          if (_busy) const LinearProgressIndicator(),
          Expanded(
            child: assetsAsync.when(
              data: (all) {
                final tones =
                    all.where((a) => a.assetType == 'tone').toList();
                final images =
                    all.where((a) => a.assetType == 'image').toList();

                if (_tab == 0) {
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 90),
                    children: [
                      _ToneCard(
                        title: 'Built-in Azan Chime (Default)',
                        subtitle: 'Works 100% offline anytime',
                        selected: session.selectedToneId == null,
                        onSelect: () async {
                          setState(() => _busy = true);
                          await ref
                              .read(appSessionProvider.notifier)
                              .selectAlertTone(null);
                          if (mounted) setState(() => _busy = false);
                        },
                      ),
                      for (final t in tones)
                        _ToneCard(
                          title: t.title,
                          subtitle: t.isDefault
                              ? 'Admin Default • Custom Azan Audio'
                              : 'Custom Alert Tone',
                          selected: session.selectedToneId == t.assetId,
                          onSelect: () async {
                            setState(() => _busy = true);
                            await ref
                                .read(appSessionProvider.notifier)
                                .selectAlertTone(t);
                            if (mounted) setState(() => _busy = false);
                          },
                          onDelete: isAdmin
                              ? () async {
                                  await ref
                                      .read(repositoryProvider)
                                      .deleteAlertAsset(t.assetId);
                                  ref.invalidate(alertAssetsProvider);
                                }
                              : null,
                        ),
                    ],
                  );
                }

                return GridView.count(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 90),
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.72,
                  children: [
                    _ImageCard(
                      title: 'Emerald Theme (Default)',
                      imageUrl: null,
                      selected: session.selectedAlertImageId == null,
                      onSelect: () async {
                        setState(() => _busy = true);
                        await ref
                            .read(appSessionProvider.notifier)
                            .selectAlertImage(null);
                        if (mounted) setState(() => _busy = false);
                      },
                    ),
                    for (final img in images)
                      _ImageCard(
                        title: img.title,
                        imageUrl: img.fileUrl,
                        selected: session.selectedAlertImageId == img.assetId,
                        onSelect: () async {
                          setState(() => _busy = true);
                          await ref
                              .read(appSessionProvider.notifier)
                              .selectAlertImage(img);
                          if (mounted) setState(() => _busy = false);
                        },
                        onDelete: isAdmin
                            ? () async {
                                await ref
                                    .read(repositoryProvider)
                                    .deleteAlertAsset(img.assetId);
                                ref.invalidate(alertAssetsProvider);
                              }
                            : null,
                      ),
                  ],
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Text(ErrorFormatter.friendly(e)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ToneCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onSelect;
  final VoidCallback? onDelete;

  const _ToneCard({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onSelect,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected ? AppColors.primarySage : AppColors.softBorder,
          width: selected ? 1.6 : 1,
        ),
      ),
      child: ListTile(
        onTap: onSelect,
        leading: CircleAvatar(
          backgroundColor:
              selected ? AppColors.primarySage : AppColors.softMintTint,
          child: Icon(
            selected ? Icons.check_rounded : Icons.music_note_rounded,
            color: selected ? Colors.white : AppColors.primarySage,
          ),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
        trailing: onDelete != null
            ? IconButton(
                icon: const Icon(Icons.delete_outline,
                    color: AppColors.unlistedRed),
                onPressed: onDelete,
              )
            : null,
      ),
    );
  }
}

class _ImageCard extends StatelessWidget {
  final String title;
  final String? imageUrl;
  final bool selected;
  final VoidCallback onSelect;
  final VoidCallback? onDelete;

  const _ImageCard({
    required this.title,
    required this.imageUrl,
    required this.selected,
    required this.onSelect,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onSelect,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? AppColors.primarySage : AppColors.softBorder,
            width: selected ? 2.4 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (imageUrl != null && imageUrl!.isNotEmpty)
              Image.network(
                imageUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: AppColors.primaryDeep,
                  child: const Icon(Icons.mosque_rounded,
                      color: Colors.white54, size: 42),
                ),
              )
            else
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [AppColors.primaryDeep, AppColors.primarySage],
                  ),
                ),
                child: const Icon(Icons.mosque_rounded,
                    color: Colors.white54, size: 48),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: const EdgeInsets.all(10),
                color: Colors.black54,
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ),
            if (selected)
              const Positioned(
                top: 8,
                left: 8,
                child: CircleAvatar(
                  radius: 14,
                  backgroundColor: AppColors.primarySage,
                  child: Icon(Icons.check, color: Colors.white, size: 16),
                ),
              ),
            if (onDelete != null)
              Positioned(
                top: 4,
                right: 4,
                child: IconButton(
                  style: IconButton.styleFrom(backgroundColor: Colors.black45),
                  icon: const Icon(Icons.delete_outline,
                      color: Colors.white, size: 18),
                  onPressed: onDelete,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
