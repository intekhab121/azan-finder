import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:video_player/video_player.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../models/domain_models.dart';
import '../utils/error_formatter.dart';
import 'status_badges.dart';

bool isVideoMediaUrl(String url) {
  final clean = url.split('?').first.toLowerCase();
  return clean.endsWith('.mp4') ||
      clean.endsWith('.mov') ||
      clean.endsWith('.m4v') ||
      clean.endsWith('.webm') ||
      clean.endsWith('.mkv');
}

/// Reusable YouTube / WeMuslim / Nusuk inspired announcement card keeping the
/// soft emerald & white Smart Masjid Network palette.
class RichAnnouncementCard extends StatelessWidget {
  final Announcement post;
  final VoidCallback? onOpenSource;
  final VoidCallback onReadMore;
  final VoidCallback onReport;

  const RichAnnouncementCard({
    super.key,
    required this.post,
    this.onOpenSource,
    required this.onReadMore,
    required this.onReport,
  });

  @override
  Widget build(BuildContext context) {
    final dateText = DateFormat('d MMM yyyy • h:mm a').format(post.createdAt);
    final hasAvatar =
        post.sourceAvatarUrl != null && post.sourceAvatarUrl!.trim().isNotEmpty;
    final isOrg = post.sourceType == 'organization';

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 10, 10),
            child: Row(
              children: [
                GestureDetector(
                  onTap: onOpenSource,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.softContainer,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppColors.primarySage.withValues(alpha: 0.3),
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: hasAvatar
                        ? Image.network(
                            post.sourceAvatarUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Icon(
                              isOrg
                                  ? Icons.account_balance_rounded
                                  : Icons.mosque_rounded,
                              color: AppColors.primarySage,
                              size: 22,
                            ),
                          )
                        : Icon(
                            isOrg
                                ? Icons.account_balance_rounded
                                : Icons.mosque_rounded,
                            color: AppColors.primarySage,
                            size: 22,
                          ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GestureDetector(
                    onTap: onOpenSource,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                post.sourceName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14.5,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.verified_rounded,
                              size: 16,
                              color: AppColors.verifiedGreen,
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${isOrg ? 'Foundation' : 'Masjid'} • $dateText',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (post.isImportantPush)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.softMintTint,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.softBorder),
                    ),
                    child: const Text(
                      'Pinned',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDeep,
                      ),
                    ),
                  ),
                IconButton(
                  tooltip: 'Report post',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.flag_outlined, size: 18),
                  onPressed: onReport,
                ),
              ],
            ),
          ),
          if (post.mediaUrls.isNotEmpty)
            AnnouncementMediaGallery(mediaUrls: post.mediaUrls),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  post.title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (post.description.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    post.description,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 1.4,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.softContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        post.category.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryDeep,
                        ),
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Copy & Share',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.share_outlined, size: 18),
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(
                            text:
                                '${post.sourceName} — ${post.title}\n${post.description}',
                          ),
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Announcement copied to share.'),
                            ),
                          );
                        }
                      },
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        minimumSize: const Size(0, 32),
                        backgroundColor: AppColors.softMintTint,
                      ),
                      onPressed: onReadMore,
                      child: const Text(
                        'View Full',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AnnouncementMediaGallery extends StatefulWidget {
  final List<String> mediaUrls;

  const AnnouncementMediaGallery({super.key, required this.mediaUrls});

  @override
  State<AnnouncementMediaGallery> createState() =>
      _AnnouncementMediaGalleryState();
}

class _AnnouncementMediaGalleryState extends State<AnnouncementMediaGallery> {
  int _pageIndex = 0;

  @override
  Widget build(BuildContext context) {
    final urls = widget.mediaUrls.where((u) => u.trim().isNotEmpty).toList();
    if (urls.isEmpty) return const SizedBox.shrink();

    return Column(
      children: [
        SizedBox(
          height: 220,
          width: double.infinity,
          child: PageView.builder(
            itemCount: urls.length,
            onPageChanged: (i) => setState(() => _pageIndex = i),
            itemBuilder: (_, i) {
              final url = urls[i];
              if (isVideoMediaUrl(url)) {
                return InlineNetworkVideoPlayer(videoUrl: url);
              }
              return GestureDetector(
                onTap: () => showDialog(
                  context: context,
                  builder: (_) => Dialog(
                    backgroundColor: Colors.black,
                    insetPadding: const EdgeInsets.all(12),
                    child: Stack(
                      children: [
                        InteractiveViewer(
                          minScale: 1,
                          maxScale: 4,
                          child: Image.network(url, fit: BoxFit.contain),
                        ),
                        Positioned(
                          top: 8,
                          right: 8,
                          child: IconButton(
                            icon: const Icon(Icons.close, color: Colors.white),
                            onPressed: () => Navigator.pop(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                child: Image.network(
                  url,
                  width: double.infinity,
                  height: 220,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    color: AppColors.softMintTint,
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.broken_image_outlined,
                      color: AppColors.primarySage,
                      size: 36,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (urls.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < urls.length; i++)
                  Container(
                    width: i == _pageIndex ? 16 : 6,
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 2.5),
                    decoration: BoxDecoration(
                      color: i == _pageIndex
                          ? AppColors.primarySage
                          : AppColors.softBorder,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class InlineNetworkVideoPlayer extends StatefulWidget {
  final String videoUrl;

  const InlineNetworkVideoPlayer({super.key, required this.videoUrl});

  @override
  State<InlineNetworkVideoPlayer> createState() =>
      _InlineNetworkVideoPlayerState();
}

class _InlineNetworkVideoPlayerState extends State<InlineNetworkVideoPlayer> {
  VideoPlayerController? _controller;
  bool _initialized = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _initController();
  }

  Future<void> _initController() async {
    try {
      final ctrl =
          VideoPlayerController.networkUrl(Uri.parse(widget.videoUrl));
      await ctrl.initialize();
      ctrl.addListener(() {
        if (mounted) setState(() {});
      });
      if (mounted) {
        setState(() {
          _controller = ctrl;
          _initialized = true;
        });
      } else {
        await ctrl.dispose();
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return Container(
        color: const Color(0xFF102A1E),
        alignment: Alignment.center,
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.videocam_off_outlined, color: Colors.white70, size: 32),
            SizedBox(height: 6),
            Text(
              'Unable to load video',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ],
        ),
      );
    }
    if (!_initialized || _controller == null) {
      return Container(
        color: const Color(0xFF102A1E),
        alignment: Alignment.center,
        child: const CircularProgressIndicator(color: Colors.white),
      );
    }

    final ctrl = _controller!;
    final isPlaying = ctrl.value.isPlaying;
    return GestureDetector(
      onTap: () {
        if (isPlaying) {
          ctrl.pause();
        } else {
          ctrl.play();
        }
      },
      child: Container(
        color: Colors.black,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Center(
              child: AspectRatio(
                aspectRatio: ctrl.value.aspectRatio > 0
                    ? ctrl.value.aspectRatio
                    : 16 / 9,
                child: VideoPlayer(ctrl),
              ),
            ),
            if (!isPlaying)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.primarySage.withValues(alpha: 0.9),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: 32,
                ),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: VideoProgressIndicator(
                ctrl,
                allowScrubbing: true,
                colors: const VideoProgressColors(
                  playedColor: AppColors.primarySage,
                  bufferedColor: Colors.white38,
                  backgroundColor: Colors.white24,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void showAnnouncementDetailDialog(BuildContext context, Announcement post) {
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(post.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            VerificationDotBadge(
              isVerified: true,
              customLabel: '${post.sourceName} • Verified Official',
            ),
            if (post.mediaUrls.isNotEmpty) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: AnnouncementMediaGallery(mediaUrls: post.mediaUrls),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              post.description,
              style: const TextStyle(height: 1.45),
            ),
          ],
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

/// Shared Photo + Video + Notice composer for Masjid Admins and Organization Admins.
Future<bool> showPublishNoticeSheet({
  required BuildContext context,
  required WidgetRef ref,
  required String sourceType,
  required String sourceId,
  required String sourceName,
}) async {
  final titleCtrl = TextEditingController();
  final descCtrl = TextEditingController();
  var category = sourceType == 'masjid' ? 'community' : 'educational';
  var important = sourceType == 'organization';
  var publishing = false;
  String? errorMsg;
  final attachedPhotos = <XFile>[];
  XFile? attachedVideo;

  final published = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => Padding(
        padding: EdgeInsets.fromLTRB(
          18,
          16,
          18,
          MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Publish Notice — $sourceName',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Notice Title *'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: category,
                decoration: const InputDecoration(labelText: 'Category'),
                items: const [
                  DropdownMenuItem(value: 'community', child: Text('Community')),
                  DropdownMenuItem(value: 'jumuah', child: Text("Jumu'ah")),
                  DropdownMenuItem(value: 'ramadan', child: Text('Ramadan')),
                  DropdownMenuItem(value: 'event', child: Text('Event')),
                  DropdownMenuItem(
                    value: 'educational',
                    child: Text('Educational / Bayan'),
                  ),
                  DropdownMenuItem(
                    value: 'important',
                    child: Text('Important Notice'),
                  ),
                ],
                onChanged: (v) => setLocal(() => category = v ?? category),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Details *'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: publishing
                          ? null
                          : () async {
                              final picks = await ImagePicker().pickMultiImage(
                                maxWidth: 1280,
                                imageQuality: 84,
                              );
                              if (picks.isNotEmpty) {
                                setLocal(() => attachedPhotos.addAll(picks));
                              }
                            },
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: Text(
                        attachedPhotos.isEmpty
                            ? 'Add Photos'
                            : '${attachedPhotos.length} Photo(s)',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: publishing
                          ? null
                          : () async {
                              final vid = await ImagePicker().pickVideo(
                                source: ImageSource.gallery,
                                maxDuration: const Duration(minutes: 3),
                              );
                              if (vid != null) {
                                setLocal(() => attachedVideo = vid);
                              }
                            },
                      icon: const Icon(Icons.videocam_outlined, size: 18),
                      label: Text(
                        attachedVideo == null ? 'Add Video' : 'Video Ready',
                      ),
                    ),
                  ),
                ],
              ),
              if (attachedPhotos.isNotEmpty || attachedVideo != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (var i = 0; i < attachedPhotos.length; i++)
                        InputChip(
                          label: Text('Photo ${i + 1}'),
                          onDeleted: () =>
                              setLocal(() => attachedPhotos.removeAt(i)),
                        ),
                      if (attachedVideo != null)
                        InputChip(
                          avatar: const Icon(Icons.videocam_rounded, size: 16),
                          label: Text(attachedVideo!.name),
                          onDeleted: () =>
                              setLocal(() => attachedVideo = null),
                        ),
                    ],
                  ),
                ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Send Important Push Notification'),
                value: important,
                onChanged: (v) => setLocal(() => important = v ?? false),
              ),
              if (errorMsg != null) ...[
                Text(
                  errorMsg!,
                  style: const TextStyle(
                    color: AppColors.unlistedRed,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              FilledButton(
                onPressed: publishing
                    ? null
                    : () async {
                        if (titleCtrl.text.trim().isEmpty ||
                            descCtrl.text.trim().isEmpty) {
                          setLocal(
                            () => errorMsg = 'Enter title and details.',
                          );
                          return;
                        }
                        setLocal(() {
                          publishing = true;
                          errorMsg = null;
                        });
                        try {
                          final repo = ref.read(repositoryProvider);
                          final mediaUrls = <String>[];
                          final ts = DateTime.now().millisecondsSinceEpoch;
                          for (var i = 0; i < attachedPhotos.length; i++) {
                            final bytes = await attachedPhotos[i].readAsBytes();
                            final url = await repo.uploadMediaBytes(
                              bucket: 'masjid-media',
                              path: 'notices/${sourceId}_${ts}_$i.jpg',
                              bytes: bytes,
                              contentType: 'image/jpeg',
                            );
                            mediaUrls.add(url);
                          }
                          if (attachedVideo != null) {
                            final bytes = await attachedVideo!.readAsBytes();
                            final url = await repo.uploadMediaBytes(
                              bucket: 'masjid-media',
                              path: 'notices/${sourceId}_${ts}_video.mp4',
                              bytes: bytes,
                              contentType: 'video/mp4',
                            );
                            mediaUrls.add(url);
                          }

                          await repo.publishAnnouncement(
                            sourceType: sourceType,
                            sourceId: sourceId,
                            category: category,
                            title: titleCtrl.text.trim(),
                            description: descCtrl.text.trim(),
                            mediaUrls: mediaUrls,
                            isImportantPush: important,
                          );
                          if (ctx.mounted) Navigator.pop(ctx, true);
                        } catch (e) {
                          setLocal(() {
                            publishing = false;
                            errorMsg = ErrorFormatter.friendly(e);
                          });
                        }
                      },
                child: publishing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Publish Notice'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  return published == true;
}
