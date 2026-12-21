import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/domain_models.dart';
import '../hadith/hadith_books_screen.dart';

class SuperAdminDashboard extends ConsumerStatefulWidget {
  const SuperAdminDashboard({super.key});

  @override
  ConsumerState<SuperAdminDashboard> createState() =>
      _SuperAdminDashboardState();
}

class _SuperAdminDashboardState extends ConsumerState<SuperAdminDashboard> {
  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(repositoryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Super Admin Console')),
      body: FutureBuilder<(
        List<Masjid>,
        List<Organization>,
        List<DuplicateCandidateItem>,
        List<ReportTicket>
      )>(
        future: Future.wait([
          repo.getPendingMasjids(),
          repo.getPendingOrganizations(),
          repo.getDuplicateCandidates(),
          repo.getOpenReports(),
        ]).then(
          (res) => (
            res[0] as List<Masjid>,
            res[1] as List<Organization>,
            res[2] as List<DuplicateCandidateItem>,
            res[3] as List<ReportTicket>,
          ),
        ),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final pendingMasjids = snap.data?.$1 ?? const [];
          final pendingOrgs = snap.data?.$2 ?? const [];
          final duplicates = snap.data?.$3 ?? const [];
          final reports = snap.data?.$4 ?? const [];

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                color: AppColors.softMintTint,
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.primarySage,
                    child: Icon(Icons.auto_stories_rounded,
                        color: Colors.white),
                  ),
                  title: const Text(
                    'Manage Hadith Book & Home Front Page',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: const Text(
                    'Add Hadiths and choose which Hadith appears on Home.',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const HadithBooksScreen()),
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
                      title: Text(m.name),
                      subtitle: Text('${m.address} • ${m.contactName}'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(
                              Icons.check_circle,
                              color: AppColors.verifiedGreen,
                            ),
                            onPressed: () async {
                              await repo.verifyMasjid(
                                m.masjidId,
                                VerificationStatus.verified,
                              );
                              setState(() {});
                            },
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.cancel,
                              color: AppColors.unlistedRed,
                            ),
                            onPressed: () async {
                              await repo.verifyMasjid(
                                m.masjidId,
                                VerificationStatus.rejected,
                              );
                              setState(() {});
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
                      subtitle: Text(o.city),
                      trailing: FilledButton.tonal(
                        onPressed: () async {
                          await repo.verifyOrganization(
                            o.organizationId,
                            VerificationStatus.verified,
                          );
                          setState(() {});
                        },
                        child: const Text('Verify'),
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
                        onPressed: () async {
                          await repo.resolveDuplicate(d.candidateId, 'merged');
                          setState(() {});
                        },
                        child: const Text('Merge'),
                      ),
                    ),
                  ),
              const SizedBox(height: 18),
              _sectionTitle('Open Reports (${reports.length})'),
              if (reports.isEmpty)
                const Card(child: ListTile(title: Text('No open reports.')))
              else
                for (final r in reports)
                  Card(
                    child: ListTile(
                      title: Text('${r.targetType}: ${r.reason}'),
                      subtitle: Text(r.details),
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
