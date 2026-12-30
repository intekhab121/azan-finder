import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../../app/l10n/app_localizations.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/domain_models.dart';
import '../../core/utils/error_formatter.dart';
import '../../core/widgets/mosque_artwork.dart';
import '../masjid/create_masjid_screen.dart';
import '../masjid/mosque_admin_dashboard.dart';
import '../organizations/organization_admin_dashboard.dart';
import '../super_admin/alert_assets_screen.dart';
import '../super_admin/super_admin_dashboard.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  String _roleBadgeLabel(AppUser? user) {
    if (user == null) return 'Guest Visitor';
    return switch (user.role) {
      UserRole.superAdmin => 'Verified Super Admin',
      UserRole.mosqueAdmin => 'Verified Mosque Admin',
      UserRole.organizationAdmin => 'Verified Org Admin',
      UserRole.user => 'Verified User',
    };
  }

  Future<void> _showEditProfileDialog(
    BuildContext context,
    WidgetRef ref,
    AppUser user,
  ) async {
    final nameCtrl = TextEditingController(text: user.displayName);
    var saving = false;
    var uploadingPhoto = false;
    Uint8List? previewBytes;
    String? currentAvatarUrl = user.avatarUrl;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: const Text(
            'Edit Profile',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: GestureDetector(
                    onTap: (saving || uploadingPhoto)
                        ? null
                        : () async {
                            final picked = await ImagePicker().pickImage(
                              source: ImageSource.gallery,
                              maxWidth: 720,
                              imageQuality: 85,
                            );
                            if (picked == null) return;
                            final bytes = await picked.readAsBytes();
                            setLocal(() {
                              previewBytes = bytes;
                              uploadingPhoto = true;
                            });
                            try {
                              final repo = ref.read(repositoryProvider);
                              final url = await repo.uploadMediaBytes(
                                bucket: 'masjid-media',
                                path:
                                    'avatars/${user.uid}_${DateTime.now().millisecondsSinceEpoch}.jpg',
                                bytes: bytes,
                              );
                              await repo.updateUserProfile(avatarUrl: url);
                              await ref
                                  .read(appSessionProvider.notifier)
                                  .refresh();
                              currentAvatarUrl = url;
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Profile photo updated!'),
                                  ),
                                );
                              }
                            } catch (e) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    backgroundColor: AppColors.unlistedRed,
                                    content: Text(ErrorFormatter.friendly(e)),
                                  ),
                                );
                              }
                            } finally {
                              if (ctx.mounted) {
                                setLocal(() => uploadingPhoto = false);
                              }
                            }
                          },
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.accentGold,
                              width: 2,
                            ),
                          ),
                          child: CircleAvatar(
                            radius: 46,
                            backgroundColor: AppColors.softContainer,
                            backgroundImage: previewBytes != null
                                ? MemoryImage(previewBytes!)
                                : (currentAvatarUrl != null &&
                                        currentAvatarUrl!.isNotEmpty)
                                    ? NetworkImage(currentAvatarUrl!)
                                        as ImageProvider
                                    : null,
                            child: (previewBytes == null &&
                                    (currentAvatarUrl == null ||
                                        currentAvatarUrl!.isEmpty))
                                ? const Icon(
                                    Icons.person_rounded,
                                    size: 46,
                                    color: AppColors.primarySage,
                                  )
                                : null,
                          ),
                        ),
                        if (uploadingPhoto)
                          const Positioned.fill(
                            child: CircleAvatar(
                              backgroundColor: Colors.black38,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2.5,
                              ),
                            ),
                          ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: AppColors.primarySage,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.2),
                                  blurRadius: 6,
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.edit_rounded,
                              color: Color(0xFFF5D587),
                              size: 16,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Tap circle to change photo',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Full Name',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    hintText: 'Enter your full name',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.softBorder),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: AppColors.primarySage,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: (saving || uploadingPhoto)
                  ? null
                  : () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: (saving || uploadingPhoto)
                  ? null
                  : () async {
                      final trimmed = nameCtrl.text.trim();
                      if (trimmed.isEmpty) return;
                      setLocal(() => saving = true);
                      try {
                        await ref
                            .read(repositoryProvider)
                            .updateUserProfile(displayName: trimmed);
                        await ref.read(appSessionProvider.notifier).refresh();
                        if (ctx.mounted) Navigator.pop(ctx);
                      } catch (e) {
                        setLocal(() => saving = false);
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
              child: saving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final session = ref.watch(appSessionProvider);
    final user = session.user;
    final prefs = session.notificationPreferences;
    final activeAlertsCount = session.activePrayerSettings.alertsEnabled ? 1 : 0;
    final hasAvatar = user?.avatarUrl != null && user!.avatarUrl!.isNotEmpty;

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          EmeraldMosqueHeader(
            minHeight: 225,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'My Profile',
                        style: GoogleFonts.playfairDisplay(
                          color: const Color(0xFFFCF7E8),
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      if (user == null)
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.accentGold,
                            foregroundColor: AppColors.primaryDeep,
                          ),
                          onPressed: () => ref
                              .read(appSessionProvider.notifier)
                              .exitGuestMode(),
                          child: const Text('Sign In'),
                        )
                      else
                        IconButton(
                          tooltip: 'Edit Profile',
                          icon: const Icon(
                            Icons.edit_outlined,
                            color: Color(0xFFF5D587),
                          ),
                          onPressed: () =>
                              _showEditProfileDialog(context, ref, user),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(2.5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xFFF5D587),
                            width: 1.8,
                          ),
                        ),
                        child: CircleAvatar(
                          radius: 32,
                          backgroundColor: const Color(0xFF145C40),
                          backgroundImage: hasAvatar
                              ? NetworkImage(user.avatarUrl!)
                              : null,
                          child: hasAvatar
                              ? null
                              : const Icon(
                                  Icons.person,
                                  size: 34,
                                  color: Color(0xFFF7E0A3),
                                ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user?.displayName ?? 'Guest Visitor',
                              style: const TextStyle(
                                color: Color(0xFFFCF9F0),
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (user?.email != null)
                              Text(
                                user!.email!,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: Color(0xFFD5E5DA),
                                ),
                              ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF5D587)
                                    .withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: const Color(0xFFF5D587)
                                      .withValues(alpha: 0.55),
                                ),
                              ),
                              child: Text(
                                _roleBadgeLabel(user),
                                style: const TextStyle(
                                  color: Color(0xFFF7E0A3),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: const Color(0xFFF5D587).withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      children: [
                        _StatCell(
                          icon: Icons.mosque_outlined,
                          value: '${session.followedMasjids.length}',
                          label: 'Followed Masjids',
                        ),
                        _divider(),
                        _StatCell(
                          icon: Icons.notifications_active_outlined,
                          value: '$activeAlertsCount',
                          label: 'Active Alert',
                        ),
                        _divider(),
                        const _StatCell(
                          icon: Icons.groups_outlined,
                          value: 'Live',
                          label: 'Ummah',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (user != null) ...[
                  Text(
                    user.role == UserRole.user
                        ? 'Owner & Community Profiles'
                        : 'Administration Console',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Column(
                      children: [
                        if (user.role == UserRole.superAdmin) ...[
                          ListTile(
                            leading: const Icon(
                              Icons.verified_user_outlined,
                              color: AppColors.primarySage,
                            ),
                            title: Text(l10n.t('superAdminDashboard')),
                            subtitle: const Text(
                              'Verify/delete mosques, orgs, reports & Hadiths',
                              style: TextStyle(fontSize: 12),
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const SuperAdminDashboard(),
                              ),
                            ),
                          ),
                          const Divider(height: 1),
                        ],
                        ListTile(
                          leading: const Icon(
                            Icons.admin_panel_settings_outlined,
                            color: AppColors.primarySage,
                          ),
                          title: Text(l10n.t('mosqueAdminDashboard')),
                          subtitle: const Text(
                            'Update prayer timings, Masjid DP & photos',
                            style: TextStyle(fontSize: 12),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const MosqueAdminDashboard(),
                            ),
                          ),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(
                            Icons.account_balance_outlined,
                            color: AppColors.primarySage,
                          ),
                          title: Text(l10n.t('orgAdminDashboard')),
                          subtitle: const Text(
                            'Manage organization logo, bio & official notices',
                            style: TextStyle(fontSize: 12),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  const OrganizationAdminDashboard(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                Text(
                  'Account Settings',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Card(
                  child: Column(
                    children: [
                      if (user != null) ...[
                        ListTile(
                          leading: const Icon(Icons.person_outline),
                          title: const Text('Edit Name & Profile Photo'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () =>
                              _showEditProfileDialog(context, ref, user),
                        ),
                        const Divider(height: 1),
                      ],
                      ListTile(
                        leading: const Icon(Icons.translate),
                        title: Text(l10n.t('language')),
                        trailing: DropdownButton<String>(
                          value: session.locale.languageCode,
                          underline: const SizedBox.shrink(),
                          items: const [
                            DropdownMenuItem(
                              value: 'en',
                              child: Text('English'),
                            ),
                            DropdownMenuItem(value: 'hi', child: Text('हिन्दी')),
                            DropdownMenuItem(value: 'ur', child: Text('اردو')),
                          ],
                          onChanged: (code) {
                            if (code != null) {
                              ref
                                  .read(appSessionProvider.notifier)
                                  .setLocale(Locale(code));
                            }
                          },
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.access_time),
                        title: Text(l10n.t('timeFormat')),
                        trailing: DropdownButton<String>(
                          value: session.timeFormatMode,
                          underline: const SizedBox.shrink(),
                          items: const [
                            DropdownMenuItem(
                              value: 'system',
                              child: Text('System'),
                            ),
                            DropdownMenuItem(
                              value: '12h',
                              child: Text('12-hour'),
                            ),
                            DropdownMenuItem(
                              value: '24h',
                              child: Text('24-hour'),
                            ),
                          ],
                          onChanged: (mode) {
                            if (mode != null) {
                              ref
                                  .read(appSessionProvider.notifier)
                                  .setTimeFormatMode(mode);
                            }
                          },
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.add_business_outlined),
                        title: Text(l10n.t('createMasjid')),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const CreateMasjidScreen(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Notifications Preferences',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Card(
                  child: Column(
                    children: [
                      SwitchListTile(
                        title: const Text('Prayer Reminders (Active Mosque)'),
                        value: prefs.prayerRemindersEnabled,
                        onChanged: (v) => ref
                            .read(appSessionProvider.notifier)
                            .updateNotificationPrefs(
                              prefs.copyWith(prayerRemindersEnabled: v),
                            ),
                      ),
                      const Divider(height: 1),
                      SwitchListTile(
                        title: const Text('Mosque Announcements'),
                        value: prefs.mosqueAnnouncementsEnabled,
                        onChanged: (v) => ref
                            .read(appSessionProvider.notifier)
                            .updateNotificationPrefs(
                              prefs.copyWith(mosqueAnnouncementsEnabled: v),
                            ),
                      ),
                      const Divider(height: 1),
                      SwitchListTile(
                        title: const Text('Foundation Announcements'),
                        value: prefs.foundationAnnouncementsEnabled,
                        onChanged: (v) => ref
                            .read(appSessionProvider.notifier)
                            .updateNotificationPrefs(
                              prefs.copyWith(
                                foundationAnnouncementsEnabled: v,
                              ),
                            ),
                      ),
                      const Divider(height: 1),
                      SwitchListTile(
                        title: const Text('General Notifications'),
                        value: prefs.generalNotificationsEnabled,
                        onChanged: (v) => ref
                            .read(appSessionProvider.notifier)
                            .updateNotificationPrefs(
                              prefs.copyWith(generalNotificationsEnabled: v),
                            ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.music_note_rounded,
                            color: AppColors.primarySage),
                        title: const Text('Prayer Alert Tone & Screen'),
                        subtitle: const Text(
                          'Choose Azan audio tone & full-screen alert image',
                          style: TextStyle(fontSize: 12),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const AlertAssetsScreen(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Privacy & App Info',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Card(
                  child: Column(
                    children: [
                      const ListTile(
                        leading: Icon(
                          Icons.mosque_outlined,
                          color: AppColors.primarySage,
                        ),
                        title: Text(
                          'Majlis',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text('Find • Follow • Stay Connected'),
                        trailing: Text(
                          'v1.0.0',
                          style: TextStyle(
                            color: AppColors.primarySage,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(
                          Icons.privacy_tip_outlined,
                          color: AppColors.primarySage,
                        ),
                        title: const Text('Privacy Policy & DPDP Rights'),
                        subtitle: const Text(
                          'Data purpose, retention & grievance contact',
                          style: TextStyle(fontSize: 12),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => showDialog<void>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Privacy & DPDP Notice'),
                            content: const SingleChildScrollView(
                              child: Text(
                                'Data Collected:\n'
                                '• Account: Name, Email & optional Profile Photo.\n'
                                '• Location: City/GPS coordinates only to find nearby Masjids & Qibla.\n'
                                '• Admin Contact: Mosque applicant phone numbers are hidden from public users.\n\n'
                                'Retention & Security:\n'
                                '• Community notices & media auto-delete after 15 days.\n'
                                '• Reports auto-expire after 7 days.\n\n'
                                'Your Rights (India DPDP Act 2023):\n'
                                '• Right to access/correct your profile anytime.\n'
                                '• Right to withdraw consent & erase your account permanently from Profile.\n'
                                '• Privacy Web URL: https://intekhab121.github.io/azan-finder/privacy.html\n'
                                '• Deletion Web URL: https://intekhab121.github.io/azan-finder/delete-account.html\n'
                                '• Grievance Officer: intekhabkhan111996@gmail.com',
                                style: TextStyle(fontSize: 13, height: 1.45),
                              ),
                            ),
                            actions: [
                              FilledButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: const Text('Close'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (user != null) ...[
                        const Divider(height: 1),
                        ListTile(
                          leading: const Icon(
                            Icons.delete_forever_outlined,
                            color: AppColors.unlistedRed,
                          ),
                          title: const Text(
                            'Delete My Account',
                            style: TextStyle(
                              color: AppColors.unlistedRed,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: const Text(
                            'Permanently erase your profile, bookmarks & login',
                            style: TextStyle(fontSize: 12),
                          ),
                          onTap: () async {
                            final confirmed = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Delete Account Permanently?'),
                                content: const Text(
                                  'This will permanently erase your account, profile photo, followed mosques, likes, comments, and Quran bookmarks. This cannot be undone.',
                                ),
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
                                    child: const Text('Delete Permanently'),
                                  ),
                                ],
                              ),
                            );
                            if (confirmed == true && context.mounted) {
                              try {
                                await ref
                                    .read(appSessionProvider.notifier)
                                    .deleteAccount();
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
                            }
                          },
                        ),
                      ],
                    ],
                  ),
                ),
                if (user != null) ...[
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        backgroundColor: AppColors.softContainer,
                        foregroundColor: AppColors.primarySage,
                      ),
                      onPressed: () =>
                          ref.read(appSessionProvider.notifier).signOut(),
                      icon: const Icon(Icons.logout),
                      label: Text(l10n.t('signOut')),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider() => Container(
        width: 1,
        height: 36,
        color: Colors.white.withValues(alpha: 0.25),
      );
}

class _StatCell extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;

  const _StatCell({
    required this.icon,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: Colors.white, size: 20),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 11),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
