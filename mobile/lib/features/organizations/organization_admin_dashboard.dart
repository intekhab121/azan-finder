import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/domain_models.dart';

class OrganizationAdminDashboard extends ConsumerWidget {
  const OrganizationAdminDashboard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(repositoryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Organization Admin Dashboard')),
      body: FutureBuilder<List<Organization>>(
        future: repo.getOrganizations(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final orgs = snap.data ?? const [];
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: orgs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final o = orgs[index];
              return Card(
                child: ListTile(
                  title: Text(
                    o.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text('${o.city} • Followers: ${o.followerCount}'),
                  trailing: FilledButton.tonal(
                    onPressed: () => _publishOrgPost(context, ref, o),
                    child: const Text('Publish'),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _publishOrgPost(
    BuildContext context,
    WidgetRef ref,
    Organization org,
  ) {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    var important = true;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('Official Notice — ${org.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Notice Title'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Details'),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Important Push Notification'),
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
                try {
                  await ref.read(repositoryProvider).publishAnnouncement(
                        sourceType: 'organization',
                        sourceId: org.organizationId,
                        category: 'educational',
                        title: titleCtrl.text,
                        description: descCtrl.text,
                        isImportantPush: important,
                      );
                  if (ctx.mounted) Navigator.pop(ctx);
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        backgroundColor: AppColors.unlistedRed,
                        content: Text(e.toString()),
                      ),
                    );
                  }
                }
              },
              child: const Text('Publish'),
            ),
          ],
        ),
      ),
    );
  }
}
