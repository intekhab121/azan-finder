import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/l10n/app_localizations.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/models/domain_models.dart';
import '../../core/widgets/mosque_artwork.dart';
import '../../core/widgets/status_badges.dart';
import '../follow/my_masjids_screen.dart';
import '../masjid/create_masjid_screen.dart';
import '../masjid/mosque_admin_dashboard.dart';
import '../organizations/organization_admin_dashboard.dart';
import '../quran/quran_hub_screen.dart';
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final session = ref.watch(appSessionProvider);
    final user = session.user;
    final prefs = session.notificationPreferences;
    final activeAlertsCount = session.activePrayerSettings.alertsEnabled ? 1 : 0;

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          MosqueSkylineHeader(
            height: 215,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Column(
                children: [
                  Row(
                    children: [
                      const CircleAvatar(
                        radius: 34,
                        backgroundColor: AppColors.softContainer,
                        child: Icon(
                          Icons.person,
                          size: 36,
                          color: AppColors.primarySage,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user?.displayName ?? 'Guest Visitor',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(fontSize: 20),
                            ),
                            if (user?.email != null)
                              Text(
                                user!.email!,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            const SizedBox(height: 6),
                            VerificationDotBadge(
                              isVerified: user != null,
                              customLabel: _roleBadgeLabel(user),
                            ),
                          ],
                        ),
                      ),
                      if (user == null)
                        FilledButton(
                          onPressed: () => ref
                              .read(appSessionProvider.notifier)
                              .exitGuestMode(),
                          child: const Text('Sign In'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: AppColors.primarySage,
                      borderRadius: BorderRadius.circular(18),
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
                          icon: Icons.favorite_outline,
                          value: 'Live',
                          label: 'Community',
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
                if (user != null && user.role != UserRole.user) ...[
                  Text(
                    'Administration Console',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Column(
                      children: [
                        if (user.role == UserRole.superAdmin)
                          ListTile(
                            leading: const Icon(
                              Icons.verified_user_outlined,
                              color: AppColors.primarySage,
                            ),
                            title: Text(l10n.t('superAdminDashboard')),
                            subtitle: const Text(
                              'Verify mosques, foundations & duplicates',
                              style: TextStyle(fontSize: 12),
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const SuperAdminDashboard(),
                              ),
                            ),
                          ),
                        if (user.role == UserRole.mosqueAdmin ||
                            user.role == UserRole.superAdmin) ...[
                          const Divider(height: 1),
                          ListTile(
                            leading: const Icon(
                              Icons.admin_panel_settings_outlined,
                              color: AppColors.primarySage,
                            ),
                            title: Text(l10n.t('mosqueAdminDashboard')),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const MosqueAdminDashboard(),
                              ),
                            ),
                          ),
                        ],
                        if (user.role == UserRole.organizationAdmin ||
                            user.role == UserRole.superAdmin) ...[
                          const Divider(height: 1),
                          ListTile(
                            leading: const Icon(
                              Icons.account_balance_outlined,
                              color: AppColors.primarySage,
                            ),
                            title: Text(l10n.t('orgAdminDashboard')),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    const OrganizationAdminDashboard(),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                Text(
                  'Quick Shortcuts',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.mosque_rounded,
                            color: AppColors.primarySage),
                        title: const Text('My Masjids & Prayer Alarms'),
                        subtitle: const Text(
                            'Follow multiple masjids • 1 active alert mosque',
                            style: TextStyle(fontSize: 12)),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                              builder: (_) => const MyMasjidsScreen()),
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.bookmarks_outlined,
                            color: AppColors.primarySage),
                        title: const Text('Quran & Saved Bookmarks'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                              builder: (_) => const QuranHubScreen()),
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.add_business_outlined,
                            color: AppColors.primarySage),
                        title: Text(l10n.t('createMasjid')),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                              builder: (_) => const CreateMasjidScreen()),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Account Settings',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Card(
                  child: Column(
                    children: [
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
                      SwitchListTile(
                        secondary: const Icon(Icons.access_time),
                        title: Text(l10n.t('timeFormat')),
                        subtitle:
                            Text(session.use24Hour ? '24-hour' : '12-hour'),
                        value: session.use24Hour,
                        onChanged: (v) => ref
                            .read(appSessionProvider.notifier)
                            .setTimeFormat(v),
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
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'About App',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                const Card(
                  child: ListTile(
                    leading: Icon(
                      Icons.mosque_outlined,
                      color: AppColors.primarySage,
                    ),
                    title: Text(
                      'Smart Masjid Network',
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
