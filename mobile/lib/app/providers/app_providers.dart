import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/models/domain_models.dart';
import '../../core/repositories/local_test_repository.dart';
import '../../core/repositories/smart_masjid_repository.dart';
import '../../core/repositories/supabase_smart_masjid_repository.dart';
import '../../core/services/fcm_push_service.dart';
import '../../core/services/media_compression_service.dart';
import '../../core/services/prayer_notification_scheduler.dart';
import '../../core/utils/error_formatter.dart';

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
  final bool hasLoggedInOnce;
  final bool permissionsPrompted;
  final String cityName;
  final Locale locale;
  final String timeFormatMode; // 'system' | '12h' | '24h'
  final bool use24Hour;
  final Map<String, PrayerAlertSoundMode> prayerModes;
  final double latitude;
  final double longitude;
  final bool gpsPermissionDenied;
  final bool isLoading;
  final List<Masjid> followedMasjids;
  final ActivePrayerSettings activePrayerSettings;
  final Masjid? activeMasjid;
  final NotificationPreferences notificationPreferences;
  final String? selectedToneId;
  final String? selectedAlertImageId;

  const AppSessionState({
    this.user,
    this.isGuestBrowsing = false,
    this.hasLoggedInOnce = false,
    this.permissionsPrompted = false,
    this.cityName = 'Darbhanga',
    this.locale = const Locale('en'),
    this.timeFormatMode = 'system',
    this.use24Hour = false,
    this.prayerModes = const {},
    this.latitude = 26.1542,
    this.longitude = 85.8918,
    this.gpsPermissionDenied = false,
    this.isLoading = false,
    this.followedMasjids = const [],
    this.activePrayerSettings = const ActivePrayerSettings(uid: ''),
    this.activeMasjid,
    this.notificationPreferences = const NotificationPreferences(),
    this.selectedToneId,
    this.selectedAlertImageId,
  });

  bool resolveUse24Hour(BuildContext context) {
    if (timeFormatMode == '24h') return true;
    if (timeFormatMode == '12h') return false;
    return MediaQuery.alwaysUse24HourFormatOf(context);
  }

  AppSessionState copyWith({
    AppUser? user,
    bool clearUser = false,
    bool? isGuestBrowsing,
    bool? hasLoggedInOnce,
    bool? permissionsPrompted,
    String? cityName,
    Locale? locale,
    String? timeFormatMode,
    bool? use24Hour,
    Map<String, PrayerAlertSoundMode>? prayerModes,
    double? latitude,
    double? longitude,
    bool? gpsPermissionDenied,
    bool? isLoading,
    List<Masjid>? followedMasjids,
    ActivePrayerSettings? activePrayerSettings,
    Masjid? activeMasjid,
    bool clearActiveMasjid = false,
    NotificationPreferences? notificationPreferences,
    String? selectedToneId,
    bool clearSelectedTone = false,
    String? selectedAlertImageId,
    bool clearSelectedAlertImage = false,
  }) {
    return AppSessionState(
      user: clearUser ? null : (user ?? this.user),
      isGuestBrowsing: isGuestBrowsing ?? this.isGuestBrowsing,
      hasLoggedInOnce: hasLoggedInOnce ?? this.hasLoggedInOnce,
      permissionsPrompted: permissionsPrompted ?? this.permissionsPrompted,
      cityName: cityName ?? this.cityName,
      locale: locale ?? this.locale,
      timeFormatMode: timeFormatMode ?? this.timeFormatMode,
      use24Hour: use24Hour ?? this.use24Hour,
      prayerModes: prayerModes ?? this.prayerModes,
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
      selectedToneId:
          clearSelectedTone ? null : (selectedToneId ?? this.selectedToneId),
      selectedAlertImageId: clearSelectedAlertImage
          ? null
          : (selectedAlertImageId ?? this.selectedAlertImageId),
    );
  }
}

class AppSessionNotifier extends StateNotifier<AppSessionState> {
  final SmartMasjidRepository _repo;
  final PrayerNotificationScheduler _scheduler;

  AppSessionNotifier(this._repo, this._scheduler)
      : super(const AppSessionState(isLoading: false)) {
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final loggedOnce = prefs.getBool('has_logged_in_once') ?? false;
      final permPrompted = prefs.getBool('permissions_prompted') ?? false;
      final savedCity = prefs.getString('selected_city');
      final savedLat = prefs.getDouble('selected_lat');
      final savedLng = prefs.getDouble('selected_lng');
      final loadedModes = <String, PrayerAlertSoundMode>{};
      for (final key in ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha', 'jumuah']) {
        final raw = prefs.getString('prayer_mode_$key');
        if (raw == 'vibrate') loadedModes[key] = PrayerAlertSoundMode.vibrate;
        if (raw == 'silent') loadedModes[key] = PrayerAlertSoundMode.silent;
      }
      final savedToneId = prefs.getString('selected_alert_tone_id');
      final savedImageId = prefs.getString('selected_alert_image_id');
      final cachedState = _loadOfflineSnapshot(prefs);
      state = state.copyWith(
        hasLoggedInOnce: loggedOnce,
        permissionsPrompted: permPrompted,
        cityName: savedCity ?? state.cityName,
        latitude: savedLat ?? state.latitude,
        longitude: savedLng ?? state.longitude,
        prayerModes: loadedModes,
        isGuestBrowsing: loggedOnce,
        selectedToneId: savedToneId,
        selectedAlertImageId: savedImageId,
        user: cachedState.user,
        followedMasjids: cachedState.followed,
        activeMasjid: cachedState.activeMasjid,
        activePrayerSettings: cachedState.settings,
        notificationPreferences: cachedState.notifPrefs,
        locale: cachedState.user != null
            ? Locale(cachedState.user!.preferredLanguage)
            : state.locale,
        timeFormatMode: cachedState.user?.timeFormat ?? state.timeFormatMode,
      );
    } catch (_) {}
    await refresh();
    unawaited(_syncAlertAssetsOffline());
  }

  ({
    AppUser? user,
    List<Masjid> followed,
    Masjid? activeMasjid,
    ActivePrayerSettings settings,
    NotificationPreferences notifPrefs,
  }) _loadOfflineSnapshot(SharedPreferences prefs) {
    AppUser? user;
    List<Masjid> followed = const [];
    Masjid? activeMasjid;
    ActivePrayerSettings settings = const ActivePrayerSettings(uid: '');
    NotificationPreferences notifPrefs = const NotificationPreferences();

    try {
      final rawUser = prefs.getString('offline_user_json');
      if (rawUser != null && rawUser.isNotEmpty) {
        user = AppUser.fromMap(
          Map<String, dynamic>.from(jsonDecode(rawUser) as Map),
        );
      }
    } catch (_) {}

    try {
      final rawFollowed = prefs.getString('offline_followed_masjids_json');
      if (rawFollowed != null && rawFollowed.isNotEmpty) {
        final list = jsonDecode(rawFollowed) as List;
        followed = list
            .map((e) => _masjidWithTimingsFromCache(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
    } catch (_) {}

    try {
      final rawActive = prefs.getString('offline_active_masjid_json');
      if (rawActive != null && rawActive.isNotEmpty) {
        activeMasjid = _masjidWithTimingsFromCache(
          Map<String, dynamic>.from(jsonDecode(rawActive) as Map),
        );
      }
    } catch (_) {}

    try {
      final rawSettings = prefs.getString('offline_active_settings_json');
      if (rawSettings != null && rawSettings.isNotEmpty) {
        final m = Map<String, dynamic>.from(jsonDecode(rawSettings) as Map);
        settings = ActivePrayerSettings(
          uid: (m['uid'] ?? '') as String,
          activeMasjidId: m['activeMasjidId'] as String?,
          alertsEnabled: m['alertsEnabled'] as bool? ?? false,
          reminderOffsetsMinutes:
              (m['reminderOffsetsMinutes'] as List?)?.cast<int>() ?? const [15],
          enabledPrayers: (m['enabledPrayers'] as List?)?.cast<String>() ??
              const ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha', 'jumuah'],
        );
      }
    } catch (_) {}

    try {
      final rawPrefs = prefs.getString('offline_notif_prefs_json');
      if (rawPrefs != null && rawPrefs.isNotEmpty) {
        final m = Map<String, dynamic>.from(jsonDecode(rawPrefs) as Map);
        notifPrefs = NotificationPreferences(
          prayerRemindersEnabled: m['prayerRemindersEnabled'] as bool? ?? true,
          mosqueAnnouncementsEnabled:
              m['mosqueAnnouncementsEnabled'] as bool? ?? true,
          foundationAnnouncementsEnabled:
              m['foundationAnnouncementsEnabled'] as bool? ?? true,
          generalNotificationsEnabled:
              m['generalNotificationsEnabled'] as bool? ?? true,
        );
      }
    } catch (_) {}

    return (
      user: user,
      followed: followed,
      activeMasjid: activeMasjid,
      settings: settings,
      notifPrefs: notifPrefs,
    );
  }

  static Masjid _masjidWithTimingsFromCache(Map<String, dynamic> map) {
    final tRaw = map['timings'];
    final timings = tRaw is Map
        ? PrayerTimings.fromMap(Map<String, dynamic>.from(tRaw))
        : null;
    return Masjid.fromMap(map, timings: timings);
  }

  static Map<String, dynamic> _masjidToCacheMap(Masjid m) => {
        ...m.toMap(),
        'galleryUrls': m.galleryUrls,
        if (m.timings != null) 'timings': m.timings!.toMap(),
      };

  Future<void> _persistOfflineSnapshot() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (state.user != null) {
        await prefs.setString(
          'offline_user_json',
          jsonEncode(state.user!.toMap()),
        );
      } else {
        await prefs.remove('offline_user_json');
      }
      await prefs.setString(
        'offline_followed_masjids_json',
        jsonEncode([for (final m in state.followedMasjids) _masjidToCacheMap(m)]),
      );
      if (state.activeMasjid != null) {
        await prefs.setString(
          'offline_active_masjid_json',
          jsonEncode(_masjidToCacheMap(state.activeMasjid!)),
        );
      } else {
        await prefs.remove('offline_active_masjid_json');
      }
      await prefs.setString(
        'offline_active_settings_json',
        jsonEncode({
          'uid': state.activePrayerSettings.uid,
          'activeMasjidId': state.activePrayerSettings.activeMasjidId,
          'alertsEnabled': state.activePrayerSettings.alertsEnabled,
          'reminderOffsetsMinutes':
              state.activePrayerSettings.reminderOffsetsMinutes,
          'enabledPrayers': state.activePrayerSettings.enabledPrayers,
        }),
      );
      await prefs.setString(
        'offline_notif_prefs_json',
        jsonEncode({
          'prayerRemindersEnabled':
              state.notificationPreferences.prayerRemindersEnabled,
          'mosqueAnnouncementsEnabled':
              state.notificationPreferences.mosqueAnnouncementsEnabled,
          'foundationAnnouncementsEnabled':
              state.notificationPreferences.foundationAnnouncementsEnabled,
          'generalNotificationsEnabled':
              state.notificationPreferences.generalNotificationsEnabled,
        }),
      );
    } catch (_) {}
  }

  Future<void> selectAlertTone(AlertAsset? tone) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (tone == null) {
        await prefs.remove('selected_alert_tone_id');
        state = state.copyWith(clearSelectedTone: true);
      } else {
        await prefs.setString('selected_alert_tone_id', tone.assetId);
        state = state.copyWith(selectedToneId: tone.assetId);
      }
    } catch (_) {}
    await _syncAlertAssetsOffline();
  }

  Future<void> selectAlertImage(AlertAsset? image) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (image == null) {
        await prefs.remove('selected_alert_image_id');
        state = state.copyWith(clearSelectedAlertImage: true);
      } else {
        await prefs.setString('selected_alert_image_id', image.assetId);
        state = state.copyWith(selectedAlertImageId: image.assetId);
      }
    } catch (_) {}
    await _syncAlertAssetsOffline();
  }

  Future<void> _syncAlertAssetsOffline() async {
    try {
      final assets = await _repo
          .getAlertAssets()
          .timeout(const Duration(seconds: 6));
      final tones = assets.where((a) => a.assetType == 'tone').toList();
      final images = assets.where((a) => a.assetType == 'image').toList();

      final chosenTone = tones
              .where((t) => t.assetId == state.selectedToneId)
              .firstOrNull ??
          tones.where((t) => t.isDefault).firstOrNull;
      final chosenImg = images
              .where((i) => i.assetId == state.selectedAlertImageId)
              .firstOrNull ??
          images.where((i) => i.isDefault).firstOrNull;

      final dir = await getApplicationDocumentsDirectory();
      String tonePath = '';
      if (chosenTone != null && chosenTone.fileUrl.startsWith('http')) {
        final f = File('${dir.path}/alert_tone_${chosenTone.assetId}.audio');
        if (!await f.exists() || await f.length() < 512) {
          final res = await http
              .get(Uri.parse(chosenTone.fileUrl))
              .timeout(const Duration(seconds: 20));
          if (res.statusCode == 200 && res.bodyBytes.length > 512) {
            await f.writeAsBytes(res.bodyBytes, flush: true);
          }
        }
        if (await f.exists() && await f.length() > 512) tonePath = f.path;
      }

      String imagePath = '';
      if (chosenImg != null && chosenImg.fileUrl.startsWith('http')) {
        final f = File('${dir.path}/alert_image_${chosenImg.assetId}.img');
        if (!await f.exists() || await f.length() < 512) {
          final res = await http
              .get(Uri.parse(chosenImg.fileUrl))
              .timeout(const Duration(seconds: 20));
          if (res.statusCode == 200 && res.bodyBytes.length > 512) {
            await f.writeAsBytes(res.bodyBytes, flush: true);
          }
        }
        if (await f.exists() && await f.length() > 512) imagePath = f.path;
      }

      await updateNativeAlertAssetsConfig(
        tonePath: tonePath,
        imagePath: imagePath,
      );
    } catch (_) {}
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
        // Only clear cached user/timings when genuinely signed out, NOT when offline.
        final signedInOffline = _isSupabaseReady() &&
            Supabase.instance.client.auth.currentUser != null;
        if (signedInOffline) {
          state = state.copyWith(isLoading: false);
          return;
        }
        state = state.copyWith(
          clearUser: true,
          isLoading: false,
          followedMasjids: const [],
          clearActiveMasjid: true,
        );
        unawaited(_persistOfflineSnapshot());
        return;
      }

      List<Masjid> followed = state.followedMasjids;
      ActivePrayerSettings activeSettings = state.activePrayerSettings;
      NotificationPreferences prefs = state.notificationPreferences;

      unawaited(FcmPushService.instance.syncToken(_repo));

      await Future.wait([
        _repo
            .getFollowedMasjids(user.uid)
            .timeout(const Duration(seconds: 6))
            .then((v) => followed = v)
            .catchError((_) => followed),
        _repo
            .getActivePrayerSettings(user.uid)
            .timeout(const Duration(seconds: 6))
            .then((v) => activeSettings = v)
            .catchError((_) => activeSettings),
        _repo
            .getNotificationPreferences(user.uid)
            .timeout(const Duration(seconds: 6))
            .then((v) => prefs = v)
            .catchError((_) => prefs),
      ]);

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
              prayerModes: state.prayerModes,
            )
            .timeout(const Duration(seconds: 4));
      } catch (_) {}

      final tfMode = (user.timeFormat == '24h' || user.timeFormat == '12h')
          ? user.timeFormat
          : 'system';

      state = state.copyWith(
        user: user,
        isGuestBrowsing: false,
        locale: Locale(user.preferredLanguage),
        timeFormatMode: tfMode,
        use24Hour: tfMode == '24h',
        followedMasjids: followed,
        activePrayerSettings: activeSettings,
        activeMasjid: activeMasjid,
        clearActiveMasjid: activeMasjid == null,
        notificationPreferences: prefs,
        isLoading: false,
      );
      unawaited(_persistOfflineSnapshot());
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

  Future<void> setTimeFormatMode(String mode) async {
    state = state.copyWith(
      timeFormatMode: mode,
      use24Hour: mode == '24h',
    );
    await _repo.updateUserPreferences(timeFormat: mode);
  }

  Future<void> cyclePrayerSoundMode(String prayerKey) async {
    final current = state.prayerModes[prayerKey] ?? PrayerAlertSoundMode.sound;
    final next = switch (current) {
      PrayerAlertSoundMode.sound => PrayerAlertSoundMode.vibrate,
      PrayerAlertSoundMode.vibrate => PrayerAlertSoundMode.silent,
      PrayerAlertSoundMode.silent => PrayerAlertSoundMode.sound,
    };
    final updated = Map<String, PrayerAlertSoundMode>.from(state.prayerModes)
      ..[prayerKey] = next;
    state = state.copyWith(prayerModes: updated);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('prayer_mode_$prayerKey', next.name);
    } catch (_) {}
    try {
      await _scheduler.syncActiveMosqueSchedule(
        activeMasjid: state.activeMasjid,
        settings: state.activePrayerSettings,
        notificationPrefs: state.notificationPreferences,
        prayerModes: updated,
      );
    } catch (_) {}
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
    final prev = state.followedMasjids;
    if (isFollowed) {
      state = state.copyWith(
        followedMasjids:
            prev.where((m) => m.masjidId != masjidId).toList(),
      );
      try {
        await _repo.unfollowMasjid(uid, masjidId);
      } catch (e) {
        state = state.copyWith(followedMasjids: prev);
        rethrow;
      }
    } else {
      final fetched = await _repo.getMasjidById(masjidId);
      if (fetched != null) {
        state = state.copyWith(followedMasjids: [fetched, ...prev]);
      }
      try {
        await _repo.followMasjid(uid, masjidId);
      } catch (e) {
        state = state.copyWith(followedMasjids: prev);
        rethrow;
      }
    }
    unawaited(refresh());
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
    final prevSettings = state.activePrayerSettings;
    final prevMasjid = state.activeMasjid;
    final nextSettings = ActivePrayerSettings(
      uid: uid,
      activeMasjidId: masjidId,
      alertsEnabled: alertsEnabled,
      reminderOffsetsMinutes:
          reminderOffsets ?? prevSettings.reminderOffsetsMinutes,
      enabledPrayers: enabledPrayers ?? prevSettings.enabledPrayers,
    );
    final localMatch = masjidId == null
        ? null
        : (state.followedMasjids
                .where((m) => m.masjidId == masjidId)
                .firstOrNull ??
            (prevMasjid?.masjidId == masjidId ? prevMasjid : null));

    // Optimistic update so button/toggle responds instantaneously without blank/lag
    state = state.copyWith(
      activePrayerSettings: nextSettings,
      activeMasjid: localMatch,
      clearActiveMasjid: masjidId == null,
    );

    try {
      await _repo.setActivePrayerMosque(
        uid: uid,
        masjidId: masjidId,
        alertsEnabled: alertsEnabled,
        reminderOffsetsMinutes: nextSettings.reminderOffsetsMinutes,
        enabledPrayers: nextSettings.enabledPrayers,
      );
      final resolvedMasjid = localMatch ??
          (masjidId != null ? await _repo.getMasjidById(masjidId) : null);
      if (resolvedMasjid != null) {
        state = state.copyWith(activeMasjid: resolvedMasjid);
      }
      await _scheduler.syncActiveMosqueSchedule(
        activeMasjid: resolvedMasjid,
        settings: nextSettings,
        notificationPrefs: state.notificationPreferences,
        prayerModes: state.prayerModes,
      );
      unawaited(_persistOfflineSnapshot());
    } catch (e) {
      state = state.copyWith(
        activePrayerSettings: prevSettings,
        activeMasjid: prevMasjid,
        clearActiveMasjid: prevMasjid == null,
      );
      rethrow;
    }
  }

  Future<void> updateNotificationPrefs(NotificationPreferences prefs) async {
    final uid = state.user?.uid;
    if (uid == null) return;
    final prev = state.notificationPreferences;
    // Instant optimistic switch update
    state = state.copyWith(notificationPreferences: prefs);
    try {
      await _repo.updateNotificationPreferences(uid, prefs);
      await _scheduler.syncActiveMosqueSchedule(
        activeMasjid: state.activeMasjid,
        settings: state.activePrayerSettings,
        notificationPrefs: prefs,
        prayerModes: state.prayerModes,
      );
      unawaited(_persistOfflineSnapshot());
    } catch (e) {
      state = state.copyWith(notificationPreferences: prev);
      rethrow;
    }
  }

  Future<void> signIn(String email, String password) async {
    await _repo.signInWithEmail(email, password);
    await markLoggedInOnce();
    await refresh();
  }

  Future<void> register(String name, String email, String password) async {
    await _repo.registerWithEmail(name, email, password);
    await markLoggedInOnce();
    await refresh();
  }

  Future<void> resendConfirmationEmail(String email) =>
      _repo.resendConfirmationEmail(email);

  Future<void> markLoggedInOnce() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('has_logged_in_once', true);
    } catch (_) {}
    state = state.copyWith(hasLoggedInOnce: true);
  }

  Future<void> completePermissionsPrompt() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('permissions_prompted', true);
    } catch (_) {}
    state = state.copyWith(permissionsPrompted: true);
  }

  Future<bool> requestDeviceLocation() async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.deniedForever ||
          perm == LocationPermission.denied) {
        state = state.copyWith(gpsPermissionDenied: true);
        return false;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 6),
        ),
      );
      await setCityLocation(state.cityName, pos.latitude, pos.longitude);
      state = state.copyWith(gpsPermissionDenied: false);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> setCityLocation(String cityName, double lat, double lng) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('selected_city', cityName);
      await prefs.setDouble('selected_lat', lat);
      await prefs.setDouble('selected_lng', lng);
    } catch (_) {}
    state = state.copyWith(
      cityName: cityName,
      latitude: lat,
      longitude: lng,
    );
  }

  Future<void> signOut() async {
    await _persistOfflineSnapshot();
    await _repo.signOut();
    await _scheduler.syncActiveMosqueSchedule(
      activeMasjid: null,
      settings: const ActivePrayerSettings(uid: ''),
      notificationPrefs: const NotificationPreferences(
        prayerRemindersEnabled: false,
      ),
    );
    state = state.copyWith(clearUser: true, isGuestBrowsing: false);
    await refresh();
  }

  Future<void> deleteAccount() async {
    await _repo.deleteAccount();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('offline_user_json');
      await prefs.remove('offline_followed_masjids_json');
      await prefs.remove('offline_active_masjid_json');
      await prefs.remove('offline_active_settings_json');
    } catch (_) {}
    await _scheduler.syncActiveMosqueSchedule(
      activeMasjid: null,
      settings: const ActivePrayerSettings(uid: ''),
      notificationPrefs: const NotificationPreferences(
        prayerRemindersEnabled: false,
      ),
    );
    state = state.copyWith(
      clearUser: true,
      clearActiveMasjid: true,
      followedMasjids: const [],
      isGuestBrowsing: false,
    );
    await refresh();
  }
}

final homeHadithProvider = FutureProvider<Hadith?>((ref) async {
  return ref.watch(repositoryProvider).getHomeHadith();
});

final tasbihDuasProvider = FutureProvider<List<TasbihDua>>((ref) async {
  return ref.watch(repositoryProvider).getTasbihDuas();
});

final hadithBooksProvider = FutureProvider<List<HadithBook>>((ref) async {
  return ref.watch(repositoryProvider).getHadithBooks();
});

final alertAssetsProvider = FutureProvider<List<AlertAsset>>((ref) async {
  return ref.watch(repositoryProvider).getAlertAssets();
});

final appSessionProvider =
    StateNotifierProvider<AppSessionNotifier, AppSessionState>((ref) {
  return AppSessionNotifier(
    ref.watch(repositoryProvider),
    ref.watch(notificationSchedulerProvider),
  );
});

class NoticeUploadState {
  final bool isUploading;
  final double progress;
  final String label;
  final String? error;
  final int completedVersion;

  const NoticeUploadState({
    this.isUploading = false,
    this.progress = 0.0,
    this.label = '',
    this.error,
    this.completedVersion = 0,
  });

  NoticeUploadState copyWith({
    bool? isUploading,
    double? progress,
    String? label,
    String? error,
    bool clearError = false,
    int? completedVersion,
  }) {
    return NoticeUploadState(
      isUploading: isUploading ?? this.isUploading,
      progress: progress ?? this.progress,
      label: label ?? this.label,
      error: clearError ? null : (error ?? this.error),
      completedVersion: completedVersion ?? this.completedVersion,
    );
  }
}

class NoticeUploadNotifier extends StateNotifier<NoticeUploadState> {
  final SmartMasjidRepository _repo;

  NoticeUploadNotifier(this._repo) : super(const NoticeUploadState());

  Future<void> publishNoticeInBackground({
    required String sourceType,
    required String sourceId,
    required String category,
    required String message,
    required List<XFile> photos,
    XFile? video,
    required bool isImportantPush,
  }) async {
    state = NoticeUploadState(
      isUploading: true,
      progress: 0.05,
      label: 'Preparing notice...',
      completedVersion: state.completedVersion,
    );
    try {
      final mediaUrls = <String>[];
      final ts = DateTime.now().millisecondsSinceEpoch;
      final totalItems = photos.length + (video != null ? 1 : 0);
      var finishedItems = 0;

      for (var i = 0; i < photos.length; i++) {
        final bytes = await photos[i].readAsBytes();
        final url = await _repo.uploadMediaBytes(
          bucket: 'masjid-media',
          path: 'notices/${sourceId}_${ts}_$i.jpg',
          bytes: bytes,
          contentType: 'image/jpeg',
          onProgress: (p) {
            final overall = totalItems == 0
                ? 0.8
                : (finishedItems + p) / totalItems * 0.90;
            state = state.copyWith(
              progress: overall.clamp(0.05, 0.92),
              label: 'Uploading photo ${i + 1} of ${photos.length}...',
            );
          },
        );
        mediaUrls.add(url);
        finishedItems++;
      }

      if (video != null) {
        state = state.copyWith(
          progress: 0.12,
          label: 'Optimizing video for fast upload...',
        );
        final bytes = await MediaCompressionService.compressVideoFile(
          video.path,
        );
        final url = await _repo.uploadMediaBytes(
          bucket: 'masjid-media',
          path: 'notices/${sourceId}_${ts}_video.mp4',
          bytes: bytes,
          contentType: 'video/mp4',
          onProgress: (p) {
            final overall =
                totalItems == 0 ? p : (finishedItems + p) / totalItems * 0.90;
            state = state.copyWith(
              progress: overall.clamp(0.15, 0.94),
              label: 'Uploading video...',
            );
          },
        );
        mediaUrls.add(url);
      }

      state = state.copyWith(
        progress: 0.95,
        label: 'Publishing notice...',
      );
      await _repo.publishAnnouncement(
        sourceType: sourceType,
        sourceId: sourceId,
        category: category,
        title: '',
        description: message,
        mediaUrls: mediaUrls,
        isImportantPush: isImportantPush,
      );
      state = NoticeUploadState(
        isUploading: false,
        progress: 1.0,
        label: 'Notice published!',
        completedVersion: state.completedVersion + 1,
      );
    } catch (e) {
      state = state.copyWith(
        isUploading: false,
        error: ErrorFormatter.friendly(e),
      );
    }
  }

  void dismissError() => state = state.copyWith(clearError: true);
}

final noticeUploadProvider =
    StateNotifierProvider<NoticeUploadNotifier, NoticeUploadState>((ref) {
  return NoticeUploadNotifier(ref.watch(repositoryProvider));
});
