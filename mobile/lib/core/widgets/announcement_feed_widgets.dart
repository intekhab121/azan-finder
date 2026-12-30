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

String _noticeDisplayText(Announcement post) {
  final desc = post.description.trim();
  final title = post.title.trim();
  if (desc.isNotEmpty) {
    if (title.isEmpty || title == desc || desc.startsWith(title)) {
      return desc;
    }
    return '$title\n$desc';
  }
  return title;
}

/// Reusable YouTube / WeMuslim / Nusuk inspired announcement card keeping the
/// soft emerald & white Smart Masjid Network palette.
class RichAnnouncementCard extends StatelessWidget {
  final Announcement post;
  final VoidCallback? onOpenSource;
  final VoidCallback onReadMore;
  final VoidCallback onReport;
  final VoidCallback? onDelete;
  final VoidCallback? onLike;
  final VoidCallback? onComment;

  const RichAnnouncementCard({
    super.key,
    required this.post,
    this.onOpenSource,
    required this.onReadMore,
    required this.onReport,
    this.onDelete,
    this.onLike,
    this.onComment,
  });

  @override
  Widget build(BuildContext context) {
    final dateText = DateFormat('d MMM yyyy • h:mm a').format(post.createdAt);
    final hasAvatar =
        post.sourceAvatarUrl != null && post.sourceAvatarUrl!.trim().isNotEmpty;
    final isOrg = post.sourceType == 'organization';
    final isPlatform = post.sourceType == 'platform';
    final displayText = _noticeDisplayText(post);

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 6, 10),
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
                              isPlatform
                                  ? Icons.campaign_rounded
                                  : isOrg
                                      ? Icons.account_balance_rounded
                                      : Icons.mosque_rounded,
                              color: AppColors.primarySage,
                              size: 22,
                            ),
                          )
                        : Icon(
                            isPlatform
                                ? Icons.campaign_rounded
                                : isOrg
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
                if (onDelete != null)
                  IconButton(
                    tooltip: 'Delete notice',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: 19,
                      color: AppColors.unlistedRed,
                    ),
                    onPressed: onDelete,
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
                if (displayText.isNotEmpty)
                  Text(
                    displayText,
                    maxLines: 6,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      height: 1.42,
                      color: AppColors.textPrimary,
                    ),
                  ),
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
                const SizedBox(height: 8),
                const Divider(height: 1),
                const SizedBox(height: 4),
                Row(
                  children: [
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        foregroundColor: post.isLikedByMe
                            ? AppColors.unlistedRed
                            : AppColors.textSecondary,
                      ),
                      onPressed: onLike,
                      icon: Icon(
                        post.isLikedByMe
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: 18,
                      ),
                      label: Text(
                        post.likeCount > 0 ? '${post.likeCount}' : 'Like',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        foregroundColor: AppColors.textSecondary,
                      ),
                      onPressed: onComment,
                      icon: const Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 17,
                      ),
                      label: Text(
                        post.commentCount > 0
                            ? '${post.commentCount}'
                            : 'Comment',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        foregroundColor: AppColors.primarySage,
                      ),
                      onPressed: () async {
                        final shareUrl =
                            'https://oyiynwldxbtvjvrddpuo.supabase.co/functions/v1/share-post?id=${Uri.encodeComponent(post.announcementId)}';
                        final shareText =
                            '${post.sourceName}\n\n$displayText\n\nOpen in Majlis:\n$shareUrl';
                        try {
                          const channel = MethodChannel('com.smartmasjid/share');
                          await channel.invokeMethod('shareText', {
                            'subject': '${post.sourceName} — Majlis',
                            'text': shareText,
                          });
                        } catch (_) {
                          await Clipboard.setData(ClipboardData(text: shareText));
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Share link copied to clipboard.'),
                              ),
                            );
                          }
                        }
                      },
                      icon: const Icon(Icons.share_outlined, size: 17),
                      label: const Text(
                        'Share',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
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

Future<void> showAnnouncementCommentsSheet({
  required BuildContext context,
  required WidgetRef ref,
  required Announcement post,
  VoidCallback? onCommentAdded,
}) async {
  final commentCtrl = TextEditingController();
  var reload = 0;
  var sending = false;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModal) => Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          MediaQuery.of(ctx).viewInsets.bottom + 16,
        ),
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.56,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.forum_outlined,
                    color: AppColors.primarySage,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Comments • ${post.sourceName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const Divider(height: 12),
              Expanded(
                child: FutureBuilder<List<AnnouncementComment>>(
                  key: ValueKey('comments_$reload'),
                  future: ref
                      .read(repositoryProvider)
                      .getAnnouncementComments(post.announcementId),
                  builder: (_, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final items = snap.data ?? const [];
                    if (items.isEmpty) {
                      return const Center(
                        child: Text(
                          'No comments yet. Be the first to reply.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      );
                    }
                    return ListView.separated(
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, idx) {
                        final c = items[idx];
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              radius: 16,
                              backgroundColor: AppColors.softContainer,
                              backgroundImage: (c.authorAvatarUrl != null &&
                                      c.authorAvatarUrl!.isNotEmpty)
                                  ? NetworkImage(c.authorAvatarUrl!)
                                  : null,
                              child: (c.authorAvatarUrl == null ||
                                      c.authorAvatarUrl!.isEmpty)
                                  ? const Icon(
                                      Icons.person,
                                      size: 16,
                                      color: AppColors.primarySage,
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppColors.softMintTint,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      c.authorName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      c.body,
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: commentCtrl,
                      decoration: const InputDecoration(
                        hintText: 'Write a respectful comment...',
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.primarySage,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: sending
                        ? null
                        : () async {
                            final text = commentCtrl.text.trim();
                            if (text.isEmpty) return;
                            setModal(() => sending = true);
                            try {
                              await ref
                                  .read(repositoryProvider)
                                  .addAnnouncementComment(
                                    announcementId: post.announcementId,
                                    body: text,
                                  );
                              commentCtrl.clear();
                              onCommentAdded?.call();
                              setModal(() {
                                sending = false;
                                reload++;
                              });
                            } catch (e) {
                              setModal(() => sending = false);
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
                    icon: const Icon(Icons.send_rounded, size: 18),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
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

  Widget _buildImagePreview(BuildContext context, String url) {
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
      child: Container(
        width: double.infinity,
        color: AppColors.softMintTint,
        child: Image.network(
          url,
          width: double.infinity,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => Container(
            height: 180,
            color: AppColors.softMintTint,
            alignment: Alignment.center,
            child: const Icon(
              Icons.broken_image_outlined,
              color: AppColors.primarySage,
              size: 36,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final urls = widget.mediaUrls.where((u) => u.trim().isNotEmpty).toList();
    if (urls.isEmpty) return const SizedBox.shrink();

    // Show single photos in their natural un-cropped aspect ratio right on the outer card
    if (urls.length == 1 && !isVideoMediaUrl(urls.first)) {
      return ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 290),
        child: _buildImagePreview(context, urls.first),
      );
    }

    return Column(
      children: [
        SizedBox(
          height: 240,
          width: double.infinity,
          child: PageView.builder(
            itemCount: urls.length,
            onPageChanged: (i) => setState(() => _pageIndex = i),
            itemBuilder: (_, i) {
              final url = urls[i];
              if (isVideoMediaUrl(url)) {
                return InlineNetworkVideoPlayer(videoUrl: url);
              }
              return _buildImagePreview(context, url);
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
  final displayText = _noticeDisplayText(post);
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(post.sourceName),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const VerificationDotBadge(
              isVerified: true,
              customLabel: 'Verified Official',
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
              displayText,
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                height: 1.45,
                color: AppColors.textPrimary,
              ),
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

Future<bool> confirmAndDeleteAnnouncement({
  required BuildContext context,
  required WidgetRef ref,
  required Announcement post,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Delete Notice?'),
      content: const Text(
        'This announcement will be permanently removed for all followers.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.unlistedRed),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (confirmed != true) return false;
  try {
    await ref.read(repositoryProvider).deleteAnnouncement(post.announcementId);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Notice deleted.')),
      );
    }
    return true;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.unlistedRed,
          content: Text(ErrorFormatter.friendly(e)),
        ),
      );
    }
    return false;
  }
}

/// Shared Photo + Video + Notice composer for Masjid Admins and Organization Admins.
/// Uses a single prominent Notice field (removed separate small Title/Details split).
Future<bool> showPublishNoticeSheet({
  required BuildContext context,
  required WidgetRef ref,
  required String sourceType,
  required String sourceId,
  required String sourceName,
}) async {
  final noticeCtrl = TextEditingController();
  var category = sourceType == 'masjid' ? 'community' : 'educational';
  var important = sourceType == 'organization' || sourceType == 'platform';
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
                controller: noticeCtrl,
                maxLines: 5,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                ),
                decoration: const InputDecoration(
                  labelText: 'Notice Details *',
                  hintText: 'Write your announcement message here...',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final picks = await ImagePicker().pickMultiImage(
                          maxWidth: 1080,
                          imageQuality: 78,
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
                      onPressed: () async {
                        final vid = await ImagePicker().pickVideo(
                          source: ImageSource.gallery,
                          maxDuration: const Duration(minutes: 2),
                        );
                        if (vid != null) {
                          final len = await vid.length();
                          if (len > 45 * 1024 * 1024) {
                            setLocal(
                              () => errorMsg =
                                  'Video is larger than 45 MB. Please select a shorter clip for faster upload.',
                            );
                            return;
                          }
                          setLocal(() {
                            attachedVideo = vid;
                            errorMsg = null;
                          });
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
                          onDeleted: () => setLocal(() => attachedVideo = null),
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
                onPressed: () {
                  final msg = noticeCtrl.text.trim();
                        if (msg.isEmpty) {
                          setLocal(
                            () => errorMsg = 'Please enter notice details.',
                          );
                          return;
                        }
                        ref
                            .read(noticeUploadProvider.notifier)
                            .publishNoticeInBackground(
                              sourceType: sourceType,
                              sourceId: sourceId,
                              category: category,
                              message: msg,
                              photos: List<XFile>.from(attachedPhotos),
                              video: attachedVideo,
                              isImportantPush: important,
                            );
                        Navigator.pop(ctx, true);
                      },
                child: const Text('Publish Notice'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  return published == true;
}
