import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/domain_models.dart';
import '../../core/utils/error_formatter.dart';
import '../hadith/hadith_books_screen.dart';
import '../masjid/masjid_detail_screen.dart';
import 'alert_assets_screen.dart';

class SuperAdminDashboard extends ConsumerStatefulWidget {
  const SuperAdminDashboard({super.key});

  @override
  ConsumerState<SuperAdminDashboard> createState() =>
      _SuperAdminDashboardState();
}

class _SuperAdminDashboardState extends ConsumerState<SuperAdminDashboard> {
  bool _busy = false;

  Future<void> _runAction(Future<void> Function() action, String successMsg) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      await ref.read(appSessionProvider.notifier).refresh();
      if (mounted) {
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
    final repo = ref.watch(repositoryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Super Admin Console')),
      body: FutureBuilder<(
        List<Masjid>,
        List<Organization>,
        List<DuplicateCandidateItem>,
        List<ReportTicket>,
        List<Masjid>,
      )>(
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

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (_busy) const LinearProgressIndicator(),
              Card(
                color: AppColors.softMintTint,
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.primarySage,
                    child: Icon(Icons.auto_stories_rounded,
                        color: Colors.white),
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
                    MaterialPageRoute(
                        builder: (_) => const HadithBooksScreen()),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Card(
                color: AppColors.softMintTint,
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.primarySage,
                    child: Icon(Icons.notifications_active_rounded,
                        color: Colors.white),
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
                        builder: (_) => const AlertAssetsScreen(adminMode: true)),
                  ),
                ),
              ),
              const SizedBox(height: 12),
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
                                  'Permanently delete this mosque submission?')) {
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
              const SizedBox(height: 18),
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
              const SizedBox(height: 18),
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
                                  icon: const Icon(Icons.visibility_outlined,
                                      size: 16),
                                  label: const Text('Inspect'),
                                  onPressed: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => MasjidDetailScreen(
                                        masjidId: r.targetId,
                                      ),
                                    ),
                                  ),
                                ),
                              OutlinedButton(
                                onPressed: () => _runAction(
                                  () => repo.resolveReport(
                                      r.reportId, 'dismiss'),
                                  'Report dismissed',
                                ),
                                child: const Text('Dismiss'),
                              ),
                              if (r.targetType == 'masjid') ...[
                                OutlinedButton(
                                  onPressed: () => _runAction(
                                    () => repo.resolveReport(
                                        r.reportId, 'suspend_masjid'),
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
                                        'This removes the masjid permanently.')) {
                                      await _runAction(
                                        () => repo.resolveReport(
                                            r.reportId, 'delete_masjid'),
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
              const SizedBox(height: 18),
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
              const SizedBox(height: 18),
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
                      subtitle: Text('${m.city} • ${m.address}',
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: IconButton(
                        tooltip: 'Delete Masjid',
                        icon: const Icon(
                          Icons.delete_outline,
                          color: AppColors.unlistedRed,
                        ),
                        onPressed: () async {
                          if (await _confirmDelete(
                              'Delete ${m.name}?',
                              'Remove this verified masjid from Smart Masjid Network?')) {
                            await _runAction(
                              () => repo.deleteMasjid(m.masjidId),
                              'Deleted ${m.name}',
                            );
                          }
                        },
                      ),
                    ),
                  ),
            ],
          );
        },
      ),
    );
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
