import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/domain_models.dart';
import '../../core/utils/error_formatter.dart';

class OrganizationAdminDashboard extends ConsumerStatefulWidget {
  const OrganizationAdminDashboard({super.key});

  @override
  ConsumerState<OrganizationAdminDashboard> createState() =>
      _OrganizationAdminDashboardState();
}

class _OrganizationAdminDashboardState
    extends ConsumerState<OrganizationAdminDashboard> {
  bool _uploadingLogo = false;

  Future<void> _pickAndUpdateLogo(Organization org) async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 900,
      imageQuality: 85,
    );
    if (picked == null) return;
    setState(() => _uploadingLogo = true);
    try {
      final bytes = await picked.readAsBytes();
      final repo = ref.read(repositoryProvider);
      final url = await repo.uploadMediaBytes(
        bucket: 'masjid-media',
        path:
            'org_logos/${org.organizationId}_${DateTime.now().millisecondsSinceEpoch}.jpg',
        bytes: bytes,
      );
      await repo.updateOrganizationProfile(
        organizationId: org.organizationId,
        logoUrl: url,
      );
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${org.name} logo updated!')),
        );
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
      if (mounted) setState(() => _uploadingLogo = false);
    }
  }

  void _editOrgDetails(BuildContext context, Organization org) {
    final descCtrl = TextEditingController(text: org.description);
    final phoneCtrl = TextEditingController(text: org.contactPhone);
    var saving = false;
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('Edit ${org.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Description'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneCtrl,
                decoration: const InputDecoration(labelText: 'Contact Phone'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      setLocal(() => saving = true);
                      try {
                        await ref
                            .read(repositoryProvider)
                            .updateOrganizationProfile(
                              organizationId: org.organizationId,
                              description: descCtrl.text.trim(),
                              contactPhone: phoneCtrl.text.trim(),
                            );
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (mounted) setState(() {});
                      } catch (e) {
                        setLocal(() => saving = false);
                        if (mounted) {
                          ScaffoldMessenger.of(this.context).showSnackBar(
                            SnackBar(
                              backgroundColor: AppColors.unlistedRed,
                              content: Text(ErrorFormatter.friendly(e)),
                            ),
                          );
                        }
                      }
                    },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(repositoryProvider);
    final user = ref.watch(appSessionProvider).user;

    return Scaffold(
      appBar: AppBar(title: const Text('Organization Admin Dashboard')),
      body: FutureBuilder<List<Organization>>(
        future: user != null && user.role == UserRole.superAdmin
            ? repo.getOrganizations()
            : repo.getManagedOrganizations(user?.uid ?? ''),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final orgs = snap.data ?? const [];
          if (orgs.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No managed organizations found yet. Submit an organization in Community to manage it.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: orgs.length + (_uploadingLogo ? 1 : 0),
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              if (_uploadingLogo && index == 0) {
                return const LinearProgressIndicator();
              }
              final o = orgs[_uploadingLogo ? index - 1 : index];
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          radius: 24,
                          backgroundColor: AppColors.softContainer,
                          backgroundImage: o.logoUrl != null &&
                                  o.logoUrl!.isNotEmpty
                              ? NetworkImage(o.logoUrl!)
                              : null,
                          child: o.logoUrl == null || o.logoUrl!.isEmpty
                              ? const Icon(Icons.account_balance,
                                  color: AppColors.primarySage)
                              : null,
                        ),
                        title: Text(
                          o.name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${o.city} • ${o.verificationStatus.name.toUpperCase()} • ${o.followerCount} followers',
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          OutlinedButton.icon(
                            icon: const Icon(Icons.photo_camera_outlined,
                                size: 16),
                            label: const Text('Change Logo'),
                            onPressed: _uploadingLogo
                                ? null
                                : () => _pickAndUpdateLogo(o),
                          ),
                          OutlinedButton.icon(
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            label: const Text('Edit Info'),
                            onPressed: () => _editOrgDetails(context, o),
                          ),
                          FilledButton.tonal(
                            onPressed:
                                o.verificationStatus == VerificationStatus.verified
                                    ? () => _publishOrgPost(context, o)
                                    : null,
                            child: const Text('Publish Notice'),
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
      ),
    );
  }

  void _publishOrgPost(BuildContext context, Organization org) {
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
                        content: Text(ErrorFormatter.friendly(e)),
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
