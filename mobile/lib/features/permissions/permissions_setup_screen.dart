import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import '../../app/providers/app_providers.dart';
import '../../app/theme/app_theme.dart';
import '../../core/services/prayer_notification_scheduler.dart';
import '../../core/widgets/mosque_artwork.dart';

/// Mandatory startup permission setup ensuring Location, Notifications,
/// Exact Alarms, Full-Screen Lockscreen Alerts, and Unrestricted Battery are enabled
/// so Jamaat alarms ring even when the app is closed or screen is locked/off.
class PermissionsSetupScreen extends ConsumerStatefulWidget {
  const PermissionsSetupScreen({super.key});

  @override
  ConsumerState<PermissionsSetupScreen> createState() =>
      _PermissionsSetupScreenState();
}

class _PermissionsSetupScreenState extends ConsumerState<PermissionsSetupScreen>
    with WidgetsBindingObserver {
  bool _locationGranted = false;
  bool _notificationsGranted = false;
  bool _exactAlarmGranted = false;
  bool _fullScreenGranted = false;
  bool _batteryUnrestricted = false;
  bool _busyLocation = false;
  bool _busyNotif = false;

  bool get _allRequiredGranted =>
      _locationGranted &&
      _notificationsGranted &&
      _exactAlarmGranted &&
      _fullScreenGranted &&
      _batteryUnrestricted;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkAllStatuses();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkAllStatuses();
    }
  }

  Future<void> _checkAllStatuses() async {
    var locOk = false;
    try {
      final perm = await Geolocator.checkPermission();
      locOk = perm == LocationPermission.whileInUse ||
          perm == LocationPermission.always;
    } catch (_) {}

    ({
      bool notifications,
      bool exactAlarm,
      bool fullScreenIntent,
      bool batteryOptimized,
    }) readiness = (
      notifications: true,
      exactAlarm: true,
      fullScreenIntent: true,
      batteryOptimized: true,
    );
    try {
      readiness = await checkAndroidAlarmReadiness()
          .timeout(const Duration(seconds: 2));
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _locationGranted = locOk;
      _notificationsGranted = readiness.notifications;
      _exactAlarmGranted = readiness.exactAlarm;
      _fullScreenGranted = readiness.fullScreenIntent;
      _batteryUnrestricted = readiness.batteryOptimized;
    });
  }

  Future<void> _grantLocation() async {
    setState(() => _busyLocation = true);
    try {
      final ok =
          await ref.read(appSessionProvider.notifier).requestDeviceLocation();
      if (!ok) {
        await openAndroidAlarmSettings('app_info');
      }
      await _checkAllStatuses();
    } finally {
      if (mounted) setState(() => _busyLocation = false);
    }
  }

  Future<void> _grantNotifications() async {
    setState(() => _busyNotif = true);
    try {
      await requestDeviceNotificationPermissions();
      await _checkAllStatuses();
      if (!_notificationsGranted) {
        await openAndroidAlarmSettings('notifications');
      }
    } finally {
      if (mounted) setState(() => _busyNotif = false);
    }
  }

  Future<void> _continue() async {
    if (!_allRequiredGranted) return;
    await ref.read(appSessionProvider.notifier).completePermissionsPrompt();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Column(
        children: [
          MosqueSkylineHeader(
            height: 190,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              child: Column(
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: AppColors.primarySage,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Icon(
                      Icons.mosque_rounded,
                      color: Colors.white,
                      size: 32,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Enable Essential Permissions',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          color: AppColors.primaryDeep,
                          fontWeight: FontWeight.w800,
                        ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Required so Azan alerts ring & show full-screen even when app is closed or screen is off.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
              children: [
                _PermissionTile(
                  icon: Icons.location_on_rounded,
                  title: '1. Location Access',
                  subtitle:
                      'Finds nearby mosques and calculates accurate Qibla direction.',
                  granted: _locationGranted,
                  busy: _busyLocation,
                  buttonLabel: _locationGranted ? 'Allowed' : 'Allow Location',
                  onTap: _grantLocation,
                ),
                const SizedBox(height: 10),
                _PermissionTile(
                  icon: Icons.notifications_active_rounded,
                  title: '2. Prayer Notifications',
                  subtitle:
                      'Required for Jamaat alerts and mosque announcements.',
                  granted: _notificationsGranted,
                  busy: _busyNotif,
                  buttonLabel:
                      _notificationsGranted ? 'Allowed' : 'Allow Alerts',
                  onTap: _grantNotifications,
                ),
                const SizedBox(height: 10),
                _PermissionTile(
                  icon: Icons.alarm_on_rounded,
                  title: '3. Exact Alarm Timing',
                  subtitle:
                      'Ensures prayer alarms trigger at the exact minute when app is closed.',
                  granted: _exactAlarmGranted,
                  busy: false,
                  buttonLabel:
                      _exactAlarmGranted ? 'Allowed' : 'Allow Exact',
                  onTap: () => openAndroidAlarmSettings('exact'),
                ),
                const SizedBox(height: 10),
                _PermissionTile(
                  icon: Icons.fullscreen_rounded,
                  title: '4. Full-Screen Lockscreen Alert',
                  subtitle:
                      'Wakes the screen and shows WeMuslim-style full-screen Azan card.',
                  granted: _fullScreenGranted,
                  busy: false,
                  buttonLabel:
                      _fullScreenGranted ? 'Allowed' : 'Allow Screen',
                  onTap: () => openAndroidAlarmSettings('fullscreen'),
                ),
                const SizedBox(height: 10),
                _PermissionTile(
                  icon: Icons.battery_saver_rounded,
                  title: '5. Unrestricted Background Battery',
                  subtitle:
                      'Prevents phone battery saver from stopping alarms after screen turns off.',
                  granted: _batteryUnrestricted,
                  busy: false,
                  buttonLabel:
                      _batteryUnrestricted ? 'Allowed' : 'Set Unrestricted',
                  onTap: () => openAndroidAlarmSettings('battery'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => openAndroidAlarmSettings('app_info'),
                        icon: const Icon(Icons.settings_applications_outlined,
                            size: 17),
                        label: const Text('Auto-Start / App Info'),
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
                        icon: const Icon(Icons.play_arrow_rounded, size: 17),
                        label: const Text('Test Alarm'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!_allRequiredGranted)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Please grant all 5 permissions above to unlock Azan Finder.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.unlistedRed,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  FilledButton(
                    onPressed: _allRequiredGranted ? _continue : null,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      backgroundColor: AppColors.primarySage,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Continue to Azan Finder',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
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
      padding: const EdgeInsets.all(14),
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
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: granted ? AppColors.verifiedBg : AppColors.softMintTint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              granted ? Icons.check_circle_rounded : icon,
              color: granted ? AppColors.verifiedGreen : AppColors.primarySage,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton.tonal(
                  onPressed: busy || granted ? null : onTap,
                  style: FilledButton.styleFrom(
                    backgroundColor: granted
                        ? AppColors.verifiedBg
                        : AppColors.softContainer,
                    foregroundColor: granted
                        ? AppColors.verifiedGreen
                        : AppColors.primaryDeep,
                    visualDensity: VisualDensity.compact,
                  ),
                  child: busy
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(buttonLabel),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
