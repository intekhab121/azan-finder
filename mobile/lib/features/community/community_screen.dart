import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/domain_models.dart';
import '../../core/widgets/mosque_artwork.dart';
import '../../core/widgets/status_badges.dart';
import '../masjid/mosque_admin_dashboard.dart';
import '../organizations/organization_admin_dashboard.dart';

class CommunityScreen extends ConsumerStatefulWidget {
  const CommunityScreen({super.key});

  @override
  ConsumerState<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends ConsumerState<CommunityScreen> {
  String _tab = 'all'; // 'all' | 'masjids' | 'foundations'
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(repositoryProvider);
    final session = ref.watch(appSessionProvider);
    final uid = session.user?.uid ?? '';
    final canCompose = session.user != null &&
        session.user!.role != UserRole.user;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      floatingActionButton: canCompose
          ? FloatingActionButton(
              tooltip: 'Publish Official Notice',
              backgroundColor: AppColors.primarySage,
              foregroundColor: Colors.white,
              onPressed: () {
                final target = session.user?.role == UserRole.organizationAdmin
                    ? const OrganizationAdminDashboard()
                    : const MosqueAdminDashboard();
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => target),
                );
              },
              child: const Icon(Icons.edit_rounded),
            )
          : null,
      body: Column(
        children: [
          EmeraldMosqueHeader(
            minHeight: 136,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.mosque_rounded, color: Colors.white),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Azan Finder',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'Community & Foundations',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_tab == 'foundations' && session.user != null)
                        TextButton.icon(
                          onPressed: () => _showRegisterOrgDialog(context),
                          icon: const Icon(Icons.add, color: Colors.white),
                          label: const Text(
                            'Register',
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      hintText: 'Search in community...',
                      prefixIcon: Icon(Icons.search_rounded),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                _FilterPill(
                  label: 'All',
                  icon: Icons.public,
                  selected: _tab == 'all',
                  onTap: () => setState(() => _tab = 'all'),
                ),
                const SizedBox(width: 8),
                _FilterPill(
                  label: 'My Masjids',
                  icon: Icons.mosque_outlined,
                  selected: _tab == 'masjids',
                  onTap: () => setState(() => _tab = 'masjids'),
                ),
                const SizedBox(width: 8),
                _FilterPill(
                  label: 'Foundations',
                  icon: Icons.verified_user_outlined,
                  selected: _tab == 'foundations',
                  onTap: () => setState(() => _tab = 'foundations'),
                ),
              ],
            ),
          ),
          Expanded(
            child: _tab == 'foundations'
                ? _FoundationsList(uid: uid)
                : FutureBuilder<List<Announcement>>(
                    future: repo.getAnnouncementsFeed(
                      sourceType: _tab == 'masjids' ? 'masjid' : null,
                    ),
                    builder: (context, snap) {
                      if (snap.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final query = _searchCtrl.text.trim().toLowerCase();
                      final rawPosts = snap.data ?? const [];
                      final posts = query.isEmpty
                          ? rawPosts
                          : rawPosts
                              .where((p) =>
                                  p.title.toLowerCase().contains(query) ||
                                  p.description.toLowerCase().contains(query) ||
                                  p.sourceName.toLowerCase().contains(query))
                              .toList();
                      return ListView(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        children: [
                          Text(
                            'Latest Announcements',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 10),
                          if (posts.isEmpty)
                            const Card(
                              child: Padding(
                                padding: EdgeInsets.all(18),
                                child: Text('No posts yet.'),
                              ),
                            )
                          else
                            for (final p in posts) ...[
                              _AnnouncementCard(
                                post: p,
                                onReadMore: () => _showPostDetail(context, p),
                                onReport: () async {
                                  try {
                                    await repo.submitReport(
                                      targetType: 'announcement',
                                      targetId: p.announcementId,
                                      reason: 'Inappropriate content',
                                      details: 'Reported from Community feed',
                                    );
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Post reported for review.',
                                          ),
                                        ),
                                      );
                                    }
                                  } catch (_) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Sign in to report posts.',
                                          ),
                                        ),
                                      );
                                    }
                                  }
                                },
                              ),
                              const SizedBox(height: 12),
                            ],
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  void _showPostDetail(BuildContext context, Announcement post) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(post.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            VerificationDotBadge(
              isVerified: true,
              customLabel: '${post.sourceName} • Verified Official',
            ),
            const SizedBox(height: 12),
            Text(post.description),
          ],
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

  void _showRegisterOrgDialog(BuildContext context) {
    final user = ref.read(appSessionProvider).user;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please sign in first to register an organization.'),
        ),
      );
      return;
    }
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final addressCtrl = TextEditingController();
    final cityCtrl = TextEditingController();
    final stateCtrl = TextEditingController();
    final emailCtrl = TextEditingController(text: user.email ?? '');
    final phoneCtrl = TextEditingController();
    Uint8List? logoBytes;
    var submitting = false;
    String? errorMsg;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Register Islamic Organization'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: submitting
                      ? null
                      : () async {
                          final picked = await ImagePicker().pickImage(
                            source: ImageSource.gallery,
                            maxWidth: 800,
                            imageQuality: 85,
                          );
                          if (picked != null) {
                            final bytes = await picked.readAsBytes();
                            setLocal(() => logoBytes = bytes);
                          }
                        },
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.softMintTint,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.softBorder),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 22,
                          backgroundColor: AppColors.softContainer,
                          backgroundImage:
                              logoBytes != null ? MemoryImage(logoBytes!) : null,
                          child: logoBytes == null
                              ? const Icon(Icons.add_a_photo_outlined,
                                  color: AppColors.primarySage)
                              : null,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            logoBytes == null
                                ? 'Tap to select Organization Logo (optional)'
                                : 'Logo selected ✓ (tap to change)',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Organization Name *',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: descCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Description *'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: addressCtrl,
                  decoration: const InputDecoration(labelText: 'Full Address'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: cityCtrl,
                        decoration:
                            const InputDecoration(labelText: 'City *'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: stateCtrl,
                        decoration: const InputDecoration(labelText: 'State'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Contact Email'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Contact Phone'),
                ),
                if (errorMsg != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    errorMsg!,
                    style: const TextStyle(
                      color: AppColors.unlistedRed,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: submitting ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: submitting
                  ? null
                  : () async {
                      final name = nameCtrl.text.trim();
                      final city = cityCtrl.text.trim();
                      if (name.isEmpty || city.isEmpty) {
                        setLocal(() => errorMsg =
                            'Please enter organization name and city.');
                        return;
                      }
                      setLocal(() {
                        submitting = true;
                        errorMsg = null;
                      });
                      try {
                        final repo = ref.read(repositoryProvider);
                        String? logoUrl;
                        if (logoBytes != null) {
                          logoUrl = await repo.uploadMediaBytes(
                            bucket: 'masjid-media',
                            path:
                                'org_logos/${user.uid}_${DateTime.now().millisecondsSinceEpoch}.jpg',
                            bytes: logoBytes!,
                          );
                        }
                        await repo.registerOrganization(
                          name: name,
                          category: 'foundation',
                          description: descCtrl.text.trim().isEmpty
                              ? name
                              : descCtrl.text.trim(),
                          logoUrl: logoUrl,
                          address: addressCtrl.text.trim().isEmpty
                              ? city
                              : addressCtrl.text.trim(),
                          city: city,
                          state: stateCtrl.text.trim().isEmpty
                              ? 'India'
                              : stateCtrl.text.trim(),
                          contactEmail: emailCtrl.text.trim().isEmpty
                              ? (user.email ?? 'contact@smartmasjid.app')
                              : emailCtrl.text.trim(),
                          contactPhone: phoneCtrl.text.trim(),
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) {
                          setState(() {});
                          ScaffoldMessenger.of(this.context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Organization submitted for Super Admin verification!',
                              ),
                            ),
                          );
                        }
                      } catch (e) {
                        setLocal(() {
                          submitting = false;
                          errorMsg =
                              e.toString().replaceFirst('Bad state: ', '');
                        });
                      }
                    },
              child: submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Submit'),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _FilterPill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
          decoration: BoxDecoration(
            color: selected ? AppColors.primarySage : AppColors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: selected ? AppColors.primarySage : AppColors.softBorder,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 13,
                color: selected ? Colors.white : AppColors.textPrimary,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: selected ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnnouncementCard extends StatelessWidget {
  final Announcement post;
  final VoidCallback onReadMore;
  final VoidCallback onReport;

  const _AnnouncementCard({
    required this.post,
    required this.onReadMore,
    required this.onReport,
  });

  @override
  Widget build(BuildContext context) {
    final dateText = DateFormat('d MMM yyyy').format(post.createdAt);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Flexible(
                  child: Text(
                    post.sourceName,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.primarySage,
                      fontSize: 13,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                const VerificationDotBadge(
                  isVerified: true,
                  customLabel: 'Verified Official',
                ),
                const Spacer(),
                if (post.isImportantPush)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.softMintTint,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      'Pinned',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primarySage,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: AppColors.softContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.campaign_outlined,
                    color: AppColors.primarySage,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        post.title,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        post.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 13,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 4),
                Text(
                  '$dateText • ${post.category.toUpperCase()}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Report',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.flag_outlined, size: 18),
                  onPressed: onReport,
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
                    'Read More ->',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FoundationsList extends ConsumerStatefulWidget {
  final String uid;
  const _FoundationsList({required this.uid});

  @override
  ConsumerState<_FoundationsList> createState() => _FoundationsListState();
}

class _FoundationsListState extends ConsumerState<_FoundationsList> {
  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(repositoryProvider);
    return FutureBuilder<(List<Organization>, Set<String>)>(
      future: Future.wait([
        repo.getOrganizations(),
        widget.uid.isEmpty
            ? Future.value(<String>{})
            : repo.getFollowedOrganizationIds(widget.uid),
      ]).then((res) => (res[0] as List<Organization>, res[1] as Set<String>)),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final orgs = snap.data?.$1 ?? const [];
        final followedIds = snap.data?.$2 ?? const <String>{};

        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          itemCount: orgs.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, i) {
            final o = orgs[i];
            final isFollowing = followedIds.contains(o.organizationId);
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            o.name,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        VerificationDotBadge(isVerified: o.isVerified),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      o.description,
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Text(
                          '${o.city}, ${o.state}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const Spacer(),
                        FilledButton.tonal(
                          onPressed: widget.uid.isEmpty
                              ? null
                              : () async {
                                  await repo.toggleFollowOrganization(
                                    widget.uid,
                                    o.organizationId,
                                  );
                                  if (mounted) setState(() {});
                                },
                          child: Text(isFollowing ? 'Following' : 'Follow'),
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
    );
  }
}
