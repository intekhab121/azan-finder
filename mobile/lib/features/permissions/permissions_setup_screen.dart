import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/services/prayer_notification_scheduler.dart';
import '../../core/widgets/mosque_artwork.dart';

/// Clean startup onboarding screen requesting Location & Prayer Notification
/// permissions right after login so users never miss Jamaat alerts or nearby mosques.
class PermissionsSetupScreen extends ConsumerStatefulWidget {
  const PermissionsSetupScreen({super.key});

  @override
  ConsumerState<PermissionsSetupScreen> createState() =>
      _PermissionsSetupScreenState();
}

class _PermissionsSetupScreenState
    extends ConsumerState<PermissionsSetupScreen> {
  bool _locationGranted = false;
  bool _notificationsGranted = false;
  bool _busyLocation = false;
  bool _busyNotif = false;

  Future<void> _grantLocation() async {
    setState(() => _busyLocation = true);
    final ok = await ref.read(appSessionProvider.notifier).requestDeviceLocation();
    if (!mounted) return;
    setState(() {
      _busyLocation = false;
      _locationGranted = ok;
    });
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Location permission denied. You can still pick your city manually anytime.',
          ),
        ),
      );
    }
  }

  Future<void> _grantNotifications() async {
    setState(() => _busyNotif = true);
    final ok = await requestDeviceNotificationPermissions();
    if (!mounted) return;
    setState(() {
      _busyNotif = false;
      _notificationsGranted = ok;
    });
  }

  Future<void> _continue() async {
    await ref.read(appSessionProvider.notifier).completePermissionsPrompt();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Column(
        children: [
          MosqueSkylineHeader(
            height: 210,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
              child: Column(
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      color: AppColors.primarySage,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primarySage.withValues(alpha: 0.22),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.mosque_rounded,
                      color: Colors.white,
                      size: 36,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Enable Essential Permissions',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          color: AppColors.primaryDeep,
                          fontWeight: FontWeight.w800,
                        ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Allow location for nearby mosques and notifications for Jamaat reminders.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
              children: [
                _PermissionTile(
                  icon: Icons.location_on_rounded,
                  title: 'Nearby Mosque & Qibla Location',
                  subtitle:
                      'Finds verified & unlisted mosques around you and calculates accurate Kaaba direction.',
                  granted: _locationGranted,
                  busy: _busyLocation,
                  buttonLabel: _locationGranted ? 'Allowed' : 'Allow Location',
                  onTap: _grantLocation,
                ),
                const SizedBox(height: 14),
                _PermissionTile(
                  icon: Icons.notifications_active_rounded,
                  title: 'Prayer & Jamaat Reminders',
                  subtitle:
                      'Delivers timely offline alerts before Jamaat for your single active prayer mosque.',
                  granted: _notificationsGranted,
                  busy: _busyNotif,
                  buttonLabel:
                      _notificationsGranted ? 'Allowed' : 'Allow Alerts',
                  onTap: _grantNotifications,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => openAndroidAlarmSettings('battery'),
                        icon: const Icon(Icons.battery_saver_rounded, size: 17),
                        label: const Text('Battery Saver Off'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: () => triggerTestPrayerAlarm(
                          masjidName: 'Azan Finder Preview',
                          prayerLabel: 'Fajr',
                          jamaatDisplay: '05:15 AM',
                        ),
                        icon: const Icon(Icons.alarm_on_rounded, size: 17),
                        label: const Text('Test Alarm'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.softMintTint,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.softBorder),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        color: AppColors.primarySage,
                        size: 20,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Privacy-first: Your location stays private and you can follow multiple mosques while keeping alerts active for only 1 mosque.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton(
                    onPressed: _continue,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      backgroundColor: AppColors.primarySage,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      (_locationGranted && _notificationsGranted)
                          ? 'Continue to Azan Finder'
                          : 'Continue to Home',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _continue,
                    child: const Text('Set up later in Settings'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PermissionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool granted;
  final bool busy;
  final String buttonLabel;
  final VoidCallback onTap;

  const _PermissionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.granted,
    required this.busy,
    required this.buttonLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: granted ? AppColors.verifiedGreen : AppColors.softBorder,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: granted ? AppColors.verifiedBg : AppColors.softMintTint,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              granted ? Icons.check_circle_rounded : icon,
              color: AppColors.primarySage,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 36,
                  child: granted
                      ? OutlinedButton.icon(
                          onPressed: null,
                          icon: const Icon(Icons.check, size: 16),
                          label: Text(buttonLabel),
                        )
                      : FilledButton.tonal(
                          onPressed: busy ? null : onTap,
                          child: busy
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : Text(buttonLabel),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
