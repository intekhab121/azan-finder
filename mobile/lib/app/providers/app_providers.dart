import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/models/domain_models.dart';
import '../../core/repositories/local_test_repository.dart';
import '../../core/repositories/smart_masjid_repository.dart';
import '../../core/repositories/supabase_smart_masjid_repository.dart';
import '../../core/services/prayer_notification_scheduler.dart';

bool _isSupabaseReady() {
  try {
    Supabase.instance.client;
    return true;
  } catch (_) {
    return false;
  }
}

final repositoryProvider = Provider<SmartMasjidRepository>((ref) {
  if (_isSupabaseReady()) {
    return SupabaseSmartMasjidRepository();
  }
  return LocalSmartMasjidRepository();
});

final notificationSchedulerProvider =
    Provider<PrayerNotificationScheduler>((ref) {
  return PrayerNotificationScheduler(FlutterLocalNotificationDriver());
});

class AppSessionState {
  final AppUser? user;
  final bool isGuestBrowsing;
  final Locale locale;
  final bool use24Hour;
  final double latitude;
  final double longitude;
  final bool gpsPermissionDenied;
  final bool isLoading;
  final List<Masjid> followedMasjids;
  final ActivePrayerSettings activePrayerSettings;
  final Masjid? activeMasjid;
  final NotificationPreferences notificationPreferences;

  const AppSessionState({
    this.user,
    this.isGuestBrowsing = true,
    this.locale = const Locale('en'),
    this.use24Hour = false,
    this.latitude = 25.6110,
    this.longitude = 85.1570,
    this.gpsPermissionDenied = false,
    this.isLoading = false,
    this.followedMasjids = const [],
    this.activePrayerSettings = const ActivePrayerSettings(uid: ''),
    this.activeMasjid,
    this.notificationPreferences = const NotificationPreferences(),
  });

  AppSessionState copyWith({
    AppUser? user,
    bool clearUser = false,
    bool? isGuestBrowsing,
    Locale? locale,
    bool? use24Hour,
    double? latitude,
    double? longitude,
    bool? gpsPermissionDenied,
    bool? isLoading,
    List<Masjid>? followedMasjids,
    ActivePrayerSettings? activePrayerSettings,
    Masjid? activeMasjid,
    bool clearActiveMasjid = false,
    NotificationPreferences? notificationPreferences,
  }) {
    return AppSessionState(
      user: clearUser ? null : (user ?? this.user),
      isGuestBrowsing: isGuestBrowsing ?? this.isGuestBrowsing,
      locale: locale ?? this.locale,
      use24Hour: use24Hour ?? this.use24Hour,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      gpsPermissionDenied: gpsPermissionDenied ?? this.gpsPermissionDenied,
      isLoading: isLoading ?? this.isLoading,
      followedMasjids: followedMasjids ?? this.followedMasjids,
      activePrayerSettings: activePrayerSettings ?? this.activePrayerSettings,
      activeMasjid:
          clearActiveMasjid ? null : (activeMasjid ?? this.activeMasjid),
      notificationPreferences:
          notificationPreferences ?? this.notificationPreferences,
    );
  }
}

class AppSessionNotifier extends StateNotifier<AppSessionState> {
  final SmartMasjidRepository _repo;
  final PrayerNotificationScheduler _scheduler;

  AppSessionNotifier(this._repo, this._scheduler)
      : super(const AppSessionState(isLoading: false)) {
    refresh();
  }

  Future<void> refresh({bool showFullScreenLoader = false}) async {
    if (showFullScreenLoader) {
      state = state.copyWith(isLoading: true);
    }
    try {
      final user = await _repo
          .getCurrentUser()
          .timeout(const Duration(seconds: 6), onTimeout: () => state.user);
      if (user == null) {
        Masjid? previewMasjid = state.activeMasjid;
        if (previewMasjid == null) {
          try {
            previewMasjid = await _repo
                .getMasjidById('m_lal_1')
                .timeout(const Duration(seconds: 5));
          } catch (_) {}
        }
        state = state.copyWith(
          clearUser: true,
          isLoading: false,
          followedMasjids: const [],
          activeMasjid: previewMasjid,
          clearActiveMasjid: previewMasjid == null,
        );
        return;
      }

      List<Masjid> followed = state.followedMasjids;
      ActivePrayerSettings activeSettings = state.activePrayerSettings;
      NotificationPreferences prefs = state.notificationPreferences;

      try {
        followed = await _repo
            .getFollowedMasjids(user.uid)
            .timeout(const Duration(seconds: 6));
      } catch (_) {}

      try {
        activeSettings = await _repo
            .getActivePrayerSettings(user.uid)
            .timeout(const Duration(seconds: 6));
      } catch (_) {}

      try {
        prefs = await _repo
            .getNotificationPreferences(user.uid)
            .timeout(const Duration(seconds: 6));
      } catch (_) {}

      Masjid? activeMasjid = state.activeMasjid;
      if (activeSettings.activeMasjidId != null) {
        try {
          activeMasjid = await _repo
              .getMasjidById(activeSettings.activeMasjidId!)
              .timeout(const Duration(seconds: 6));
        } catch (_) {}
      } else {
        activeMasjid = null;
      }

      try {
        await _scheduler
            .syncActiveMosqueSchedule(
              activeMasjid: activeMasjid,
              settings: activeSettings,
              notificationPrefs: prefs,
            )
            .timeout(const Duration(seconds: 4));
      } catch (_) {
        // Never block app UI if device notification plugin/timezone fails
      }

      state = state.copyWith(
        user: user,
        isGuestBrowsing: false,
        locale: Locale(user.preferredLanguage),
        use24Hour: user.timeFormat == '24h',
        followedMasjids: followed,
        activePrayerSettings: activeSettings,
        activeMasjid: activeMasjid,
        clearActiveMasjid: activeMasjid == null,
        notificationPreferences: prefs,
        isLoading: false,
      );
    } catch (_) {
      state = state.copyWith(isLoading: false);
    } finally {
      if (state.isLoading) {
        state = state.copyWith(isLoading: false);
      }
    }
  }

  void enterGuestMode() {
    state = state.copyWith(isGuestBrowsing: true);
  }

  void exitGuestMode() {
    state = state.copyWith(isGuestBrowsing: false);
  }

  Future<void> setLocale(Locale locale) async {
    state = state.copyWith(locale: locale);
    await _repo.updateUserPreferences(preferredLanguage: locale.languageCode);
  }

  Future<void> setTimeFormat(bool use24h) async {
    state = state.copyWith(use24Hour: use24h);
    await _repo.updateUserPreferences(timeFormat: use24h ? '24h' : '12h');
  }

  void setManualLocation(double lat, double lng, {bool gpsDenied = false}) {
    state = state.copyWith(
      latitude: lat,
      longitude: lng,
      gpsPermissionDenied: gpsDenied,
    );
  }

  Future<void> toggleFollowMasjid(String masjidId) async {
    final uid = state.user?.uid;
    if (uid == null) {
      throw StateError('Please sign in to follow mosques.');
    }
    final isFollowed = state.followedMasjids.any((m) => m.masjidId == masjidId);
    if (isFollowed) {
      await _repo.unfollowMasjid(uid, masjidId);
    } else {
      await _repo.followMasjid(uid, masjidId);
    }
    await refresh();
  }

  Future<void> switchActivePrayerMasjid({
    required String? masjidId,
    required bool alertsEnabled,
    List<int>? reminderOffsets,
    List<String>? enabledPrayers,
  }) async {
    final uid = state.user?.uid;
    if (uid == null) {
      throw StateError('Please sign in to configure prayer alerts.');
    }
    await _repo.setActivePrayerMosque(
      uid: uid,
      masjidId: masjidId,
      alertsEnabled: alertsEnabled,
      reminderOffsetsMinutes:
          reminderOffsets ?? state.activePrayerSettings.reminderOffsetsMinutes,
      enabledPrayers:
          enabledPrayers ?? state.activePrayerSettings.enabledPrayers,
    );
    await refresh();
  }

  Future<void> updateNotificationPrefs(NotificationPreferences prefs) async {
    final uid = state.user?.uid;
    if (uid == null) return;
    await _repo.updateNotificationPreferences(uid, prefs);
    await refresh();
  }

  Future<void> signIn(String email, String password) async {
    await _repo.signInWithEmail(email, password);
    await refresh();
  }

  Future<void> register(String name, String email, String password) async {
    await _repo.registerWithEmail(name, email, password);
    await refresh();
  }

  Future<void> resendConfirmationEmail(String email) =>
      _repo.resendConfirmationEmail(email);

  Future<void> signOut() async {
    await _repo.signOut();
    await _scheduler.syncActiveMosqueSchedule(
      activeMasjid: null,
      settings: const ActivePrayerSettings(uid: ''),
      notificationPrefs: const NotificationPreferences(
        prayerRemindersEnabled: false,
      ),
    );
    state = state.copyWith(isGuestBrowsing: true);
    await refresh();
  }
}

final appSessionProvider =
    StateNotifierProvider<AppSessionNotifier, AppSessionState>((ref) {
  return AppSessionNotifier(
    ref.watch(repositoryProvider),
    ref.watch(notificationSchedulerProvider),
  );
});
