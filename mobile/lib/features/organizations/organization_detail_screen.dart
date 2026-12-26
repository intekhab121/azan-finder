import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/domain_models.dart';
import '../../core/widgets/announcement_feed_widgets.dart';
import '../../core/widgets/mosque_artwork.dart';
import '../../core/widgets/status_badges.dart';

class OrganizationDetailScreen extends ConsumerStatefulWidget {
  final String organizationId;
  final Organization? initialOrganization;

  const OrganizationDetailScreen({
    super.key,
    required this.organizationId,
    this.initialOrganization,
  });

  @override
  ConsumerState<OrganizationDetailScreen> createState() =>
      _OrganizationDetailScreenState();
}

class _OrganizationDetailScreenState
    extends ConsumerState<OrganizationDetailScreen> {
  int _reloadSeed = 0;

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(appSessionProvider);
    final repo = ref.watch(repositoryProvider);
    final uid = session.user?.uid ?? '';

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: FutureBuilder<(Organization?, List<Announcement>, Set<String>, bool)>(
        key: ValueKey('org_detail_${widget.organizationId}_$_reloadSeed'),
        future: Future.wait([
          widget.initialOrganization != null
              ? Future.value(widget.initialOrganization)
              : repo.getOrganizations().then(
                    (list) => list
                        .where(
                          (o) => o.organizationId == widget.organizationId,
                        )
                        .firstOrNull,
                  ),
          repo.getAnnouncementsFeed(
            sourceType: 'organization',
            sourceId: widget.organizationId,
          ),
          uid.isEmpty
              ? Future.value(<String>{})
              : repo.getFollowedOrganizationIds(uid),
          uid.isEmpty
              ? Future.value(false)
              : repo.getManagedOrganizations(uid).then(
                    (managed) => managed.any(
                      (o) => o.organizationId == widget.organizationId,
                    ),
                  ),
        ]).then(
          (res) => (
            res[0] as Organization?,
            res[1] as List<Announcement>,
            res[2] as Set<String>,
            res[3] as bool,
          ),
        ),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting &&
              widget.initialOrganization == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final org = snap.data?.$1 ?? widget.initialOrganization;
          final posts = snap.data?.$2 ?? const <Announcement>[];
          final followedIds = snap.data?.$3 ?? const <String>{};
          final isManaged = snap.data?.$4 ?? false;

          if (org == null) {
            return Scaffold(
              appBar: AppBar(title: const Text('Foundation')),
              body: const Center(child: Text('Organization not found.')),
            );
          }

          final isFollowing = followedIds.contains(org.organizationId);
          final isAdmin = session.user != null &&
              (isManaged || session.user!.role == UserRole.superAdmin);
          final hasLogo = org.logoUrl != null && org.logoUrl!.trim().isNotEmpty;

          return CustomScrollView(
            slivers: [
              SliverAppBar(
                expandedHeight: 205,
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
                flexibleSpace: FlexibleSpaceBar(
                  background: MosqueSkylineHeader(
                    height: 220,
                    child: Center(
                      child: Container(
                        width: 96,
                        height: 96,
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.12),
                              blurRadius: 12,
                            ),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: hasLogo
                            ? Image.network(
                                org.logoUrl!,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const Icon(
                                  Icons.account_balance_rounded,
                                  size: 46,
                                  color: AppColors.primarySage,
                                ),
                              )
                            : const Icon(
                                Icons.account_balance_rounded,
                                size: 46,
                                color: AppColors.primarySage,
                              ),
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
                            org.name,
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                        ),
                        VerificationDotBadge(isVerified: org.isVerified),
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
                            '${org.address.isNotEmpty ? '${org.address}, ' : ''}${org.city}, ${org.state}',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: uid.isEmpty
                                ? () {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Please sign in to follow organizations.',
                                        ),
                                      ),
                                    );
                                  }
                                : () async {
                                    await repo.toggleFollowOrganization(
                                      uid,
                                      org.organizationId,
                                    );
                                    if (mounted) {
                                      setState(() => _reloadSeed++);
                                    }
                                  },
                            icon: Icon(
                              isFollowing
                                  ? Icons.check_circle_rounded
                                  : Icons.add_circle_outline_rounded,
                              size: 18,
                            ),
                            label: Text(
                              isFollowing ? 'Following' : 'Follow Foundation',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.softContainer,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.softBorder),
                          ),
                          child: Text(
                            '${org.followerCount} followers',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.primaryDeep,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.softBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'About Foundation',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            org.description,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        const Icon(
                          Icons.campaign_rounded,
                          color: AppColors.primarySage,
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Official Messages & Updates (${posts.length})',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        if (isAdmin && org.isVerified)
                          FilledButton.tonalIcon(
                            onPressed: () async {
                              final ok = await showPublishNoticeSheet(
                                context: context,
                                ref: ref,
                                sourceType: 'organization',
                                sourceId: org.organizationId,
                                sourceName: org.name,
                              );
                              if (ok && mounted) {
                                setState(() => _reloadSeed++);
                              }
                            },
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text('Post'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (posts.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: AppColors.softMintTint,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.softBorder),
                        ),
                        child: Text(
                          'No official messages from ${org.name} yet.',
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      )
                    else
                      for (final p in posts) ...[
                        RichAnnouncementCard(
                          post: p,
                          onDelete: (isAdmin ||
                                  (uid.isNotEmpty && p.authorUid == uid))
                              ? () async {
                                  final deleted =
                                      await confirmAndDeleteAnnouncement(
                                    context: context,
                                    ref: ref,
                                    post: p,
                                  );
                                  if (deleted && mounted) {
                                    setState(() => _reloadSeed++);
                                  }
                                }
                              : null,
                          onReadMore: () =>
                              showAnnouncementDetailDialog(context, p),
                          onReport: () async {
                            try {
                              await repo.submitReport(
                                targetType: 'announcement',
                                targetId: p.announcementId,
                                reason: 'Inappropriate content',
                                details: 'Reported from Foundation profile',
                              );
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Post reported for review.'),
                                  ),
                                );
                              }
                            } catch (_) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Sign in to report posts.'),
                                  ),
                                );
                              }
                            }
                          },
                        ),
                        const SizedBox(height: 12),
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
}
