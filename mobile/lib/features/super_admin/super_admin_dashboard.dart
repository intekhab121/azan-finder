import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/domain_models.dart';
import '../../core/utils/error_formatter.dart';
import '../hadith/hadith_books_screen.dart';
import '../masjid/masjid_detail_screen.dart';
import 'alert_assets_screen.dart';

enum _AdminSection {
  pendingMosques,
  pendingOrgs,
  openReports,
  duplicates,
  liveVerified,
  booksAndAlerts,
}

class SuperAdminDashboard extends ConsumerStatefulWidget {
  const SuperAdminDashboard({super.key});

  @override
  ConsumerState<SuperAdminDashboard> createState() =>
      _SuperAdminDashboardState();
}

class _SuperAdminDashboardState extends ConsumerState<SuperAdminDashboard> {
  bool _busy = false;
  _AdminSection _section = _AdminSection.pendingMosques;
  int _reloadSeed = 0;

  Future<void> _runAction(
    Future<void> Function() action,
    String successMsg,
  ) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      await ref.read(appSessionProvider.notifier).refresh();
      if (mounted) {
        setState(() => _reloadSeed++);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(successMsg)));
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
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirmDelete(String title, String body) async {
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.unlistedRed,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return res == true;
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(appSessionProvider).user;
    if (user?.role != UserRole.superAdmin) {
      return Scaffold(
        backgroundColor: AppColors.canvas,
        appBar: AppBar(title: const Text('Super Admin Console')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Super Admin privileges are required to view this console.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }
    final repo = ref.watch(repositoryProvider);

    return Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(title: const Text('Super Admin Console')),
      body: FutureBuilder<(
        List<Masjid>,
        List<Organization>,
        List<DuplicateCandidateItem>,
        List<ReportTicket>,
        List<Masjid>,
      )>(
        key: ValueKey('super_admin_$_reloadSeed'),
        future: Future.wait([
          repo.getPendingMasjids(),
          repo.getPendingOrganizations(),
          repo.getDuplicateCandidates(),
          repo.getOpenReports(),
          repo.getAllVerifiedMasjids(),
        ]).then(
          (res) => (
            res[0] as List<Masjid>,
            res[1] as List<Organization>,
            res[2] as List<DuplicateCandidateItem>,
            res[3] as List<ReportTicket>,
            res[4] as List<Masjid>,
          ),
        ),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  ErrorFormatter.friendly(snap.error!),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final pendingMasjids = snap.data?.$1 ?? const [];
          final pendingOrgs = snap.data?.$2 ?? const [];
          final duplicates = snap.data?.$3 ?? const [];
          final reports = snap.data?.$4 ?? const [];
          final verifiedMasjids = snap.data?.$5 ?? const [];

          return Column(
            children: [
              if (_busy) const LinearProgressIndicator(),
              // Organized Icon Grid for instant section switching
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                child: GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 3,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 1.35,
                  children: [
                    _AdminSectionTile(
                      icon: Icons.mosque_outlined,
                      label: 'Pending Mosques',
                      count: pendingMasjids.length,
                      selected: _section == _AdminSection.pendingMosques,
                      onTap: () => setState(
                        () => _section = _AdminSection.pendingMosques,
                      ),
                    ),
                    _AdminSectionTile(
                      icon: Icons.account_balance_outlined,
                      label: 'Pending Orgs',
                      count: pendingOrgs.length,
                      selected: _section == _AdminSection.pendingOrgs,
                      onTap: () => setState(
                        () => _section = _AdminSection.pendingOrgs,
                      ),
                    ),
                    _AdminSectionTile(
                      icon: Icons.flag_outlined,
                      label: 'Open Reports',
                      count: reports.length,
                      selected: _section == _AdminSection.openReports,
                      onTap: () => setState(
                        () => _section = _AdminSection.openReports,
                      ),
                    ),
                    _AdminSectionTile(
                      icon: Icons.content_copy_rounded,
                      label: 'Duplicates',
                      count: duplicates.length,
                      selected: _section == _AdminSection.duplicates,
                      onTap: () => setState(
                        () => _section = _AdminSection.duplicates,
                      ),
                    ),
                    _AdminSectionTile(
                      icon: Icons.verified_rounded,
                      label: 'Live Verified',
                      count: verifiedMasjids.length,
                      selected: _section == _AdminSection.liveVerified,
                      onTap: () => setState(
                        () => _section = _AdminSection.liveVerified,
                      ),
                    ),
                    _AdminSectionTile(
                      icon: Icons.tune_rounded,
                      label: 'Books & Alerts',
                      count: null,
                      selected: _section == _AdminSection.booksAndAlerts,
                      onTap: () => setState(
                        () => _section = _AdminSection.booksAndAlerts,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: _buildSelectedSection(
                    repo: repo,
                    pendingMasjids: pendingMasjids,
                    pendingOrgs: pendingOrgs,
                    reports: reports,
                    duplicates: duplicates,
                    verifiedMasjids: verifiedMasjids,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _buildSelectedSection({
    required dynamic repo,
    required List<Masjid> pendingMasjids,
    required List<Organization> pendingOrgs,
    required List<ReportTicket> reports,
    required List<DuplicateCandidateItem> duplicates,
    required List<Masjid> verifiedMasjids,
  }) {
    switch (_section) {
      case _AdminSection.pendingMosques:
        return [
          _sectionTitle('Pending Mosque Verifications (${pendingMasjids.length})'),
          if (pendingMasjids.isEmpty)
            const Card(
              child: ListTile(title: Text('No pending mosque applications.')),
            )
          else
            for (final m in pendingMasjids)
              Card(
                child: ListTile(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => MasjidDetailScreen(masjidId: m.masjidId),
                    ),
                  ),
                  title: Text(m.name),
                  subtitle: Text('${m.address} • ${m.contactName}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Verify Mosque',
                        icon: const Icon(
                          Icons.check_circle,
                          color: AppColors.verifiedGreen,
                        ),
                        onPressed: () => _runAction(
                          () => repo.verifyMasjid(
                            m.masjidId,
                            VerificationStatus.verified,
                          ),
                          'Verified ${m.name}',
                        ),
                      ),
                      IconButton(
                        tooltip: 'Reject Application',
                        icon: const Icon(
                          Icons.cancel,
                          color: Colors.orange,
                        ),
                        onPressed: () => _runAction(
                          () => repo.verifyMasjid(
                            m.masjidId,
                            VerificationStatus.rejected,
                          ),
                          'Rejected ${m.name}',
                        ),
                      ),
                      IconButton(
                        tooltip: 'Delete Mosque',
                        icon: const Icon(
                          Icons.delete_outline,
                          color: AppColors.unlistedRed,
                        ),
                        onPressed: () async {
                          if (await _confirmDelete(
                            'Delete ${m.name}?',
                            'Permanently delete this mosque submission?',
                          )) {
                            await _runAction(
                              () => repo.deleteMasjid(m.masjidId),
                              'Deleted ${m.name}',
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
        ];

      case _AdminSection.pendingOrgs:
        return [
          _sectionTitle('Pending Organizations (${pendingOrgs.length})'),
          if (pendingOrgs.isEmpty)
            const Card(
              child: ListTile(title: Text('No pending organizations.')),
            )
          else
            for (final o in pendingOrgs)
              Card(
                child: ListTile(
                  title: Text(o.name),
                  subtitle: Text(
                    '${o.city}${o.state.isNotEmpty ? ", ${o.state}" : ""}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FilledButton.tonal(
                        onPressed: () => _runAction(
                          () => repo.verifyOrganization(
                            o.organizationId,
                            VerificationStatus.verified,
                          ),
                          'Verified ${o.name}',
                        ),
                        child: const Text('Verify'),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'Decline Organization',
                        icon: const Icon(
                          Icons.cancel_outlined,
                          color: AppColors.unlistedRed,
                        ),
                        onPressed: () => _runAction(
                          () => repo.verifyOrganization(
                            o.organizationId,
                            VerificationStatus.rejected,
                          ),
                          'Declined ${o.name}',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        ];

      case _AdminSection.openReports:
        return [
          _sectionTitle('Open Reports • Auto-Expire 7 Days (${reports.length})'),
          if (reports.isEmpty)
            const Card(child: ListTile(title: Text('No open reports.')))
          else
            for (final r in reports)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${r.targetType.toUpperCase()}: ${r.reason}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        r.details,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          if (r.targetType == 'masjid')
                            OutlinedButton.icon(
                              icon: const Icon(
                                Icons.visibility_outlined,
                                size: 16,
                              ),
                              label: const Text('Inspect'),
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      MasjidDetailScreen(masjidId: r.targetId),
                                ),
                              ),
                            ),
                          OutlinedButton(
                            onPressed: () => _runAction(
                              () => repo.resolveReport(r.reportId, 'dismiss'),
                              'Report dismissed',
                            ),
                            child: const Text('Dismiss'),
                          ),
                          if (r.targetType == 'masjid') ...[
                            OutlinedButton(
                              onPressed: () => _runAction(
                                () => repo.resolveReport(
                                  r.reportId,
                                  'suspend_masjid',
                                ),
                                'Masjid suspended',
                              ),
                              child: const Text('Suspend Masjid'),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.unlistedRed,
                              ),
                              onPressed: () async {
                                if (await _confirmDelete(
                                  'Delete Reported Masjid?',
                                  'This removes the masjid permanently.',
                                )) {
                                  await _runAction(
                                    () => repo.resolveReport(
                                      r.reportId,
                                      'delete_masjid',
                                    ),
                                    'Reported masjid deleted',
                                  );
                                }
                              },
                              child: const Text('Delete Masjid'),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
        ];

      case _AdminSection.duplicates:
        return [
          _sectionTitle('Duplicate Candidates (${duplicates.length})'),
          if (duplicates.isEmpty)
            const Card(
              child: ListTile(title: Text('No unresolved duplicate candidates.')),
            )
          else
            for (final d in duplicates)
              Card(
                child: ListTile(
                  title: Text(d.candidateName),
                  subtitle: Text(
                    '${d.distanceMeters.round()} m away • similarity ${(d.nameSimilarity * 100).round()}%',
                  ),
                  trailing: OutlinedButton(
                    onPressed: () => _runAction(
                      () => repo.resolveDuplicate(d.candidateId, 'merged'),
                      'Duplicate marked resolved',
                    ),
                    child: const Text('Merge'),
                  ),
                ),
              ),
        ];

      case _AdminSection.liveVerified:
        return [
          _sectionTitle('Live Verified Mosques (${verifiedMasjids.length})'),
          if (verifiedMasjids.isEmpty)
            const Card(
              child: ListTile(title: Text('No verified mosques listed yet.')),
            )
          else
            for (final m in verifiedMasjids)
              Card(
                child: ListTile(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => MasjidDetailScreen(masjidId: m.masjidId),
                    ),
                  ),
                  title: Text(m.name),
                  subtitle: Text(
                    '${m.city} • ${m.address}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: IconButton(
                    tooltip: 'Delete Masjid',
                    icon: const Icon(
                      Icons.delete_outline,
                      color: AppColors.unlistedRed,
                    ),
                    onPressed: () async {
                      if (await _confirmDelete(
                        'Delete ${m.name}?',
                        'Remove this verified masjid from Smart Masjid Network?',
                      )) {
                        await _runAction(
                          () => repo.deleteMasjid(m.masjidId),
                          'Deleted ${m.name}',
                        );
                      }
                    },
                  ),
                ),
              ),
        ];

      case _AdminSection.booksAndAlerts:
        return [
          _sectionTitle('Library & Prayer Alert Studios'),
          Card(
            color: AppColors.softMintTint,
            child: ListTile(
              leading: const CircleAvatar(
                backgroundColor: AppColors.primarySage,
                child: Icon(Icons.auto_stories_rounded, color: Colors.white),
              ),
              title: const Text(
                'Manage Books (PDF & Covers)',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: const Text(
                'Upload or delete Hadith Books & Islamic Books.',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const HadithBooksScreen()),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Card(
            color: AppColors.softMintTint,
            child: ListTile(
              leading: const CircleAvatar(
                backgroundColor: AppColors.primarySage,
                child: Icon(
                  Icons.notifications_active_rounded,
                  color: Colors.white,
                ),
              ),
              title: const Text(
                'Manage Alert Tones & Screen Images',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: const Text(
                'Upload Azan audio tones & full-screen alert wallpapers for users.',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const AlertAssetsScreen(adminMode: true),
                ),
              ),
            ),
          ),
        ];
    }
  }

  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      );
}

class _AdminSectionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final int? count;
  final bool selected;
  final VoidCallback onTap;

  const _AdminSectionTile({
    required this.icon,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primarySage : AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppColors.primarySage : AppColors.softBorder,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: selected ? Colors.white : AppColors.primarySage,
                ),
                if (count != null) ...[
                  const SizedBox(width: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? Colors.white.withValues(alpha: 0.22)
                          : AppColors.softContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$count',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: selected ? Colors.white : AppColors.primaryDeep,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
