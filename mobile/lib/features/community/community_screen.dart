import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/domain_models.dart';
import '../../core/utils/error_formatter.dart';
import '../../core/widgets/announcement_feed_widgets.dart';
import '../../core/widgets/mosque_artwork.dart';
import '../../core/widgets/status_badges.dart';
import '../masjid/masjid_detail_screen.dart';
import '../organizations/organization_detail_screen.dart';

class CommunityScreen extends ConsumerStatefulWidget {
  const CommunityScreen({super.key});

  @override
  ConsumerState<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends ConsumerState<CommunityScreen> {
  String _tab = 'all'; // 'all' | 'masjids' | 'foundations'
  final _searchCtrl = TextEditingController();
  int _reloadSeed = 0;
  String? _checkedUid;
  bool _hasVerifiedSource = false;

  void _ensureVerifiedSourceChecked(String uid, UserRole? role) {
    if (_checkedUid == uid) return;
    _checkedUid = uid;
    if (uid.isEmpty || role == null || role == UserRole.user) {
      _hasVerifiedSource = false;
      return;
    }
    final repo = ref.read(repositoryProvider);
    Future.wait([
      repo.getManagedMasjids(uid),
      repo.getManagedOrganizations(uid),
    ]).then((res) {
      final hasMasjid = (res[0] as List<Masjid>).any((m) => m.isVerified);
      final hasOrg = (res[1] as List<Organization>).any((o) => o.isVerified);
      if (mounted) {
        setState(() => _hasVerifiedSource = hasMasjid || hasOrg);
      }
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openDirectPublishComposer() async {
    final session = ref.read(appSessionProvider);
    final user = session.user;
    if (user == null) return;
    final repo = ref.read(repositoryProvider);

    final results = await Future.wait([
      repo.getManagedMasjids(user.uid),
      repo.getManagedOrganizations(user.uid),
    ]);
    final masjids = (results[0] as List<Masjid>)
        .where((m) => m.isVerified)
        .toList();
    final orgs = (results[1] as List<Organization>)
        .where((o) => o.isVerified)
        .toList();

    final isSuperAdmin = user.role == UserRole.superAdmin;
    final sources = <({String type, String id, String name})>[
      if (isSuperAdmin)
        (
          type: 'platform',
          id: 'majlis_official',
          name: 'Majlis Official (All Users)',
        ),
      for (final m in masjids)
        (type: 'masjid', id: m.masjidId, name: m.name),
      for (final o in orgs)
        (type: 'organization', id: o.organizationId, name: o.name),
    ];

    if (!mounted) return;
    if (sources.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'You do not have a verified Masjid or Organization yet.',
          ),
        ),
      );
      return;
    }

    ({String type, String id, String name}) chosen = sources.first;
    if (sources.length > 1) {
      final picked = await showModalBottomSheet<({String type, String id, String name})>(
        context: context,
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Publish Notice As',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                for (final s in sources)
                  ListTile(
                    leading: Icon(
                      s.type == 'platform'
                          ? Icons.campaign_rounded
                          : s.type == 'organization'
                              ? Icons.account_balance_rounded
                              : Icons.mosque_rounded,
                      color: AppColors.primarySage,
                    ),
                    title: Text(s.name),
                    subtitle: Text(
                      s.type == 'platform'
                          ? 'Global Broadcast (All App Users)'
                          : s.type == 'organization'
                              ? 'Foundation'
                              : 'Masjid',
                    ),
                    onTap: () => Navigator.pop(ctx, s),
                  ),
              ],
            ),
          ),
        ),
      );
      if (picked == null || !mounted) return;
      chosen = picked;
    }

    final ok = await showPublishNoticeSheet(
      context: context,
      ref: ref,
      sourceType: chosen.type,
      sourceId: chosen.id,
      sourceName: chosen.name,
    );
    if (ok && mounted) {
      setState(() => _reloadSeed++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(repositoryProvider);
    final session = ref.watch(appSessionProvider);
    final uploadState = ref.watch(noticeUploadProvider);
    final uid = session.user?.uid ?? '';
    _ensureVerifiedSourceChecked(uid, session.user?.role);

    ref.listen<NoticeUploadState>(noticeUploadProvider, (prev, next) {
      if (prev != null && next.completedVersion > prev.completedVersion) {
        if (mounted) setState(() => _reloadSeed++);
      }
    });

    final isSuperAdmin = session.user?.role == UserRole.superAdmin;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      floatingActionButton: (_hasVerifiedSource || isSuperAdmin)
          ? FloatingActionButton(
              tooltip: 'Publish Notice',
              backgroundColor: AppColors.primarySage,
              foregroundColor: Colors.white,
              onPressed: _openDirectPublishComposer,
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
                      const Icon(Icons.groups_rounded,
                          color: Color(0xFFF5D587)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Ummah',
                              style: GoogleFonts.playfairDisplay(
                                color: const Color(0xFFFCF7E8),
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const Text(
                              'Together for a Better Ummah',
                              style: TextStyle(
                                color: Color(0xFFDCEADF),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (session.user != null)
                        TextButton.icon(
                          onPressed: () => _showRegisterOrgDialog(context),
                          icon: const Icon(Icons.add_business_outlined,
                              color: Colors.white, size: 18),
                          label: const Text(
                            'Add Org',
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
                      hintText: 'Search posts, masjids or foundations...',
                      prefixIcon: Icon(Icons.search_rounded),
                      filled: true,
                      fillColor: AppColors.surface,
                      contentPadding: EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Container(
            margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF073122), Color(0xFF156042)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'A United Ummah',
                        style: TextStyle(
                          color: Color(0xFFFCF7E8),
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'A Stronger Ummah',
                        style: TextStyle(
                          color: Color(0xFFF3D48B),
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.mosque_rounded,
                  color: Color(0xFFF3D48B),
                  size: 32,
                ),
              ],
            ),
          ),
          if (uploadState.isUploading || uploadState.error != null)
            Container(
              margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: uploadState.error != null
                    ? AppColors.unlistedBg
                    : AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: uploadState.error != null
                      ? AppColors.unlistedRed
                      : AppColors.accentGold,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primaryDeep.withValues(alpha: 0.08),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: uploadState.error != null
                  ? Row(
                      children: [
                        const Icon(
                          Icons.error_outline_rounded,
                          color: AppColors.unlistedRed,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            uploadState.error!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.unlistedRed,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () => ref
                              .read(noticeUploadProvider.notifier)
                              .dismissError(),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.primarySage,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                uploadState.label,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryDeep,
                                ),
                              ),
                            ),
                            Text(
                              '${(uploadState.progress * 100).round()}%',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primarySage,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        LinearProgressIndicator(
                          value: uploadState.progress,
                          minHeight: 5,
                          backgroundColor: AppColors.softMintTint,
                          color: AppColors.primarySage,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ],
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
                ? _FoundationsList(
                    key: ValueKey('foundations_$_reloadSeed'),
                    uid: uid,
                    searchQuery: _searchCtrl.text.trim().toLowerCase(),
                    onRegisterOrg: session.user != null
                        ? () => _showRegisterOrgDialog(context)
                        : null,
                  )
                : RefreshIndicator(
                    onRefresh: () async {
                      setState(() => _reloadSeed++);
                    },
                    child: FutureBuilder<(
                      List<Announcement>,
                      List<Organization>,
                      Set<String>,
                    )>(
                      key: ValueKey('feed_${_tab}_$_reloadSeed'),
                      future: Future.wait([
                        repo.getAnnouncementsFeed(
                          sourceType: _tab == 'masjids' ? 'masjid' : null,
                        ),
                        repo.getOrganizations(),
                        uid.isEmpty
                            ? Future.value(<Masjid>[])
                            : repo.getManagedMasjids(uid),
                        uid.isEmpty
                            ? Future.value(<Organization>[])
                            : repo.getManagedOrganizations(uid),
                      ]).then((res) {
                        final managedMasjidIds =
                            (res[2] as List<Masjid>).map((m) => m.masjidId);
                        final managedOrgIds = (res[3] as List<Organization>)
                            .map((o) => o.organizationId);
                        return (
                          res[0] as List<Announcement>,
                          res[1] as List<Organization>,
                          {...managedMasjidIds, ...managedOrgIds},
                        );
                      }),
                      builder: (context, snap) {
                        if (snap.connectionState == ConnectionState.waiting) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        final query = _searchCtrl.text.trim().toLowerCase();
                        final rawPosts = snap.data?.$1 ?? const [];
                        final orgs = snap.data?.$2 ?? const [];
                        final managedSourceIds =
                            snap.data?.$3 ?? const <String>{};
                        final followedMasjidIds = session.followedMasjids
                            .map((m) => m.masjidId)
                            .toSet();

                        final tabFiltered = _tab == 'masjids' &&
                                followedMasjidIds.isNotEmpty
                            ? rawPosts
                                .where(
                                  (p) => followedMasjidIds.contains(p.sourceId),
                                )
                                .toList()
                            : rawPosts;

                        final posts = query.isEmpty
                            ? tabFiltered
                            : tabFiltered
                                .where(
                                  (p) =>
                                      p.title.toLowerCase().contains(query) ||
                                      p.description
                                          .toLowerCase()
                                          .contains(query) ||
                                      p.sourceName
                                          .toLowerCase()
                                          .contains(query),
                                )
                                .toList();

                        return ListView(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                          children: [
                            // Channel Strip: Masjids & Foundations with DPs (YouTube / Nusuk style)
                            if (session.followedMasjids.isNotEmpty ||
                                orgs.isNotEmpty) ...[
                              Text(
                                _tab == 'masjids'
                                    ? 'Followed Masjid Groups'
                                    : 'Verified Channels',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                height: 88,
                                child: ListView(
                                  scrollDirection: Axis.horizontal,
                                  children: [
                                    for (final m in session.followedMasjids)
                                      _ChannelAvatarItem(
                                        name: m.name,
                                        imageUrl: m.displayPhotoUrl,
                                        isOrg: false,
                                        onTap: () => Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => MasjidDetailScreen(
                                              masjidId: m.masjidId,
                                            ),
                                          ),
                                        ),
                                      ),
                                    if (_tab == 'all')
                                      for (final o in orgs)
                                        _ChannelAvatarItem(
                                          name: o.name,
                                          imageUrl: o.logoUrl,
                                          isOrg: true,
                                          onTap: () => Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  OrganizationDetailScreen(
                                                organizationId:
                                                    o.organizationId,
                                                initialOrganization: o,
                                              ),
                                            ),
                                          ),
                                        ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                            ],
                            Text(
                              'Latest Announcements',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 10),
                            if (posts.isEmpty)
                              Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(20),
                                  child: Text(
                                    _tab == 'masjids' &&
                                            session.followedMasjids.isEmpty
                                        ? 'Follow verified masjids to view their community updates here.'
                                        : 'No announcements posted yet.',
                                    style: const TextStyle(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                              )
                            else
                              for (final p in posts) ...[
                                RichAnnouncementCard(
                                  post: p,
                                  onDelete: (session.user != null &&
                                          (session.user!.role ==
                                                  UserRole.superAdmin ||
                                              p.authorUid == uid ||
                                              managedSourceIds
                                                  .contains(p.sourceId)))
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
                                  onOpenSource: () {
                                    if (p.sourceType == 'platform') {
                                      showAnnouncementDetailDialog(context, p);
                                    } else if (p.sourceType == 'organization') {
                                      final matchOrg = orgs
                                          .where(
                                            (o) =>
                                                o.organizationId == p.sourceId,
                                          )
                                          .firstOrNull;
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              OrganizationDetailScreen(
                                            organizationId: p.sourceId,
                                            initialOrganization: matchOrg,
                                          ),
                                        ),
                                      );
                                    } else {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => MasjidDetailScreen(
                                            masjidId: p.sourceId,
                                          ),
                                        ),
                                      );
                                    }
                                  },
                                  onReadMore: () =>
                                      showAnnouncementDetailDialog(context, p),
                                  onLike: () async {
                                    try {
                                      await repo.toggleAnnouncementLike(
                                        p.announcementId,
                                      );
                                      if (mounted) setState(() => _reloadSeed++);
                                    } catch (e) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              ErrorFormatter.friendly(e),
                                            ),
                                          ),
                                        );
                                      }
                                    }
                                  },
                                  onComment: () => showAnnouncementCommentsSheet(
                                    context: context,
                                    ref: ref,
                                    post: p,
                                    onCommentAdded: () {
                                      if (mounted) setState(() => _reloadSeed++);
                                    },
                                  ),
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
                          setState(() => _reloadSeed++);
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
                          errorMsg = ErrorFormatter.friendly(e);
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

class _ChannelAvatarItem extends StatelessWidget {
  final String name;
  final String? imageUrl;
  final bool isOrg;
  final VoidCallback onTap;

  const _ChannelAvatarItem({
    required this.name,
    required this.imageUrl,
    required this.isOrg,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasImage = imageUrl != null && imageUrl!.trim().isNotEmpty;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 74,
        margin: const EdgeInsets.only(right: 10),
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.primarySage, width: 2),
                color: AppColors.surface,
              ),
              child: ClipOval(
                child: hasImage
                    ? Image.network(
                        imageUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Icon(
                          isOrg
                              ? Icons.account_balance_rounded
                              : Icons.mosque_rounded,
                          color: AppColors.primarySage,
                          size: 26,
                        ),
                      )
                    : Icon(
                        isOrg
                            ? Icons.account_balance_rounded
                            : Icons.mosque_rounded,
                        color: AppColors.primarySage,
                        size: 26,
                      ),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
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

class _FoundationsList extends ConsumerStatefulWidget {
  final String uid;
  final String searchQuery;
  final VoidCallback? onRegisterOrg;

  const _FoundationsList({
    super.key,
    required this.uid,
    this.searchQuery = '',
    this.onRegisterOrg,
  });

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
        final allOrgs = snap.data?.$1 ?? const [];
        final orgs = widget.searchQuery.isEmpty
            ? allOrgs
            : allOrgs
                .where(
                  (o) =>
                      o.name.toLowerCase().contains(widget.searchQuery) ||
                      o.city.toLowerCase().contains(widget.searchQuery) ||
                      o.description.toLowerCase().contains(widget.searchQuery),
                )
                .toList();
        final followedIds = snap.data?.$2 ?? const <String>{};

        if (orgs.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.account_balance_outlined,
                    size: 46,
                    color: AppColors.primarySage,
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'No verified foundations listed yet.',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Verified Islamic organizations & trusts appear here once approved by Super Admin.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                  if (widget.onRegisterOrg != null) ...[
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: widget.onRegisterOrg,
                      icon: const Icon(Icons.add_business_outlined),
                      label: const Text('Register Organization'),
                    ),
                  ],
                ],
              ),
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          itemCount: orgs.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, i) {
            final o = orgs[i];
            final isFollowing = followedIds.contains(o.organizationId);
            final hasLogo = o.logoUrl != null && o.logoUrl!.trim().isNotEmpty;

            return Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => OrganizationDetailScreen(
                      organizationId: o.organizationId,
                      initialOrganization: o,
                    ),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: AppColors.softContainer,
                              shape: BoxShape.circle,
                              border: Border.all(color: AppColors.softBorder),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: hasLogo
                                ? Image.network(
                                    o.logoUrl!,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => const Icon(
                                      Icons.account_balance_rounded,
                                      color: AppColors.primarySage,
                                    ),
                                  )
                                : const Icon(
                                    Icons.account_balance_rounded,
                                    color: AppColors.primarySage,
                                  ),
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
                                        o.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    VerificationDotBadge(
                                      isVerified: o.isVerified,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${o.city}, ${o.state} • ${o.followerCount} followers',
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
                      if (o.description.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          o.description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => OrganizationDetailScreen(
                                  organizationId: o.organizationId,
                                  initialOrganization: o,
                                ),
                              ),
                            ),
                            icon: const Icon(Icons.forum_outlined, size: 16),
                            label: const Text('Messages'),
                          ),
                          const Spacer(),
                          FilledButton.tonalIcon(
                            onPressed: widget.uid.isEmpty
                                ? () {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Sign in from Profile to follow organizations.',
                                        ),
                                      ),
                                    );
                                  }
                                : () async {
                                    await repo.toggleFollowOrganization(
                                      widget.uid,
                                      o.organizationId,
                                    );
                                    if (mounted) {
                                      setState(() {});
                                    }
                                    if (context.mounted && !isFollowing) {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              OrganizationDetailScreen(
                                            organizationId: o.organizationId,
                                            initialOrganization: o,
                                          ),
                                        ),
                                      );
                                    }
                                  },
                            icon: Icon(
                              isFollowing
                                  ? Icons.check_rounded
                                  : Icons.add_rounded,
                              size: 16,
                            ),
                            label: Text(isFollowing ? 'Following' : 'Follow'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
