import 'dart:async';
import '../models/domain_models.dart';
import '../utils/dedup_engine.dart';
import '../utils/geo_utils.dart';
import '../utils/time_utils.dart';
import 'smart_masjid_repository.dart';

/// Deterministic repository enforcing all backend RBAC, deduplication,
/// single-active-mosque, timetable validation, and organization verification rules.
/// Used in automated tests and sandbox/preview mode when Firebase is not configured.
class LocalSmartMasjidRepository implements SmartMasjidRepository {
  final _userController = StreamController<AppUser?>.broadcast();

  AppUser? _currentUser;
  final Map<String, AppUser> _users = {};
  final Map<String, Masjid> _masjids = {};
  final Map<String, Set<String>> _masjidAdmins = {};
  final Map<String, List<Map<String, dynamic>>> _timetableHistory = {};
  final Map<String, String> _externalPlaceMap = {};
  final List<ExternalPlace> _externalPlaces = [];
  final Map<String, Set<String>> _followedMasjids = {};
  final Map<String, ActivePrayerSettings> _activePrayer = {};
  final Map<String, NotificationPreferences> _notifPrefs = {};
  final List<Announcement> _announcements = [];
  final Map<String, Organization> _orgs = {};
  final Map<String, Set<String>> _orgAdmins = {};
  final Map<String, String> _orgOwners = {};
  final Map<String, Set<String>> _followedOrgs = {};
  final List<DuplicateCandidateItem> _duplicates = [];
  final List<ReportTicket> _reports = [];

  LocalSmartMasjidRepository({bool seedDemoData = true}) {
    if (seedDemoData) _seed();
  }

  void _seed() {
    const namazi = AppUser(
      uid: 'u_namazi',
      displayName: 'Ahmad Khan',
      email: 'ahmad@smartmasjid.in',
      role: UserRole.user,
    );
    const masjidAdmin = AppUser(
      uid: 'u_mosque_admin',
      displayName: 'Maulana Tariq',
      email: 'tariq@lalmasjid.in',
      role: UserRole.mosqueAdmin,
    );
    const orgAdmin = AppUser(
      uid: 'u_org_admin',
      displayName: 'Dr. Khalid Nadwi',
      email: 'rep@imarat.org',
      role: UserRole.organizationAdmin,
    );
    const superAdmin = AppUser(
      uid: 'u_super_admin',
      displayName: 'Platform Moderator',
      email: 'super@smartmasjid.in',
      role: UserRole.superAdmin,
    );

    for (final u in [namazi, masjidAdmin, orgAdmin, superAdmin]) {
      _users[u.uid] = u;
    }
    _currentUser = namazi;

    const lalTimings = PrayerTimings(
      masjidId: 'm_lal_1',
      fajrAdhan: '04:32',
      fajrJamaat: '05:00',
      dhuhrAdhan: '12:15',
      dhuhrJamaat: '12:45',
      asrAdhan: '16:15',
      asrJamaat: '16:45',
      maghribAdhan: '18:12',
      maghribJamaat: '18:17',
      ishaAdhan: '19:45',
      ishaJamaat: '20:15',
      jumuahAdhan: '12:30',
      jumuahJamaat: '13:15',
    );
    const piliTimings = PrayerTimings(
      masjidId: 'm_pili_1',
      fajrAdhan: '04:35',
      fajrJamaat: '05:10',
      dhuhrAdhan: '12:20',
      dhuhrJamaat: '13:00',
      asrAdhan: '16:20',
      asrJamaat: '16:50',
      maghribAdhan: '18:12',
      maghribJamaat: '18:18',
      ishaAdhan: '19:50',
      ishaJamaat: '20:20',
      jumuahAdhan: '12:45',
      jumuahJamaat: '13:30',
    );
    const lalFarTimings = PrayerTimings(
      masjidId: 'm_lal_2',
      fajrAdhan: '04:40',
      fajrJamaat: '05:15',
      dhuhrAdhan: '12:30',
      dhuhrJamaat: '13:15',
      asrAdhan: '16:30',
      asrJamaat: '17:00',
      maghribAdhan: '18:12',
      maghribJamaat: '18:20',
      ishaAdhan: '20:00',
      ishaJamaat: '20:30',
      jumuahAdhan: '12:45',
      jumuahJamaat: '13:20',
    );

    _masjids['m_lal_1'] = const Masjid(
      masjidId: 'm_lal_1',
      name: 'Lal Masjid',
      localName: 'لال مسجد',
      address: 'Sector 2, Sabzibagh, Patna',
      state: 'Bihar',
      district: 'Patna',
      city: 'Patna',
      locality: 'Sabzibagh',
      latitude: 25.6120,
      longitude: 85.1580,
      geohash: 'tue123a',
      verificationStatus: VerificationStatus.verified,
      googlePlaceId: 'gp_lal_1',
      primaryAdminUid: 'u_mosque_admin',
      contactName: 'Maulana Tariq',
      contactPhone: '+919800000001',
      followerCount: 245,
      timings: lalTimings,
    );
    _masjids['m_pili_1'] = const Masjid(
      masjidId: 'm_pili_1',
      name: 'Pili Masjid',
      address: 'North Block, Dariyapur, Patna',
      state: 'Bihar',
      district: 'Patna',
      city: 'Patna',
      locality: 'Dariyapur',
      latitude: 25.6160,
      longitude: 85.1620,
      geohash: 'tue123b',
      verificationStatus: VerificationStatus.verified,
      primaryAdminUid: 'u_mosque_admin',
      contactName: 'Hafiz Salman',
      contactPhone: '+919800000002',
      followerCount: 164,
      timings: piliTimings,
    );
    // Second distinct physical mosque with the SAME name ("Lal Masjid") 3.8 km away
    _masjids['m_lal_2'] = const Masjid(
      masjidId: 'm_lal_2',
      name: 'Lal Masjid',
      address: 'Kankarbagh Main Road, Patna',
      state: 'Bihar',
      district: 'Patna',
      city: 'Patna',
      locality: 'Kankarbagh',
      latitude: 25.5950,
      longitude: 85.1890,
      geohash: 'tue123c',
      verificationStatus: VerificationStatus.verified,
      primaryAdminUid: 'u_mosque_admin',
      contactName: 'Qari Yusuf',
      contactPhone: '+919800000003',
      followerCount: 98,
      timings: lalFarTimings,
    );
    _masjidAdmins['m_lal_1'] = {'u_mosque_admin'};
    _masjidAdmins['m_pili_1'] = {'u_mosque_admin'};
    _masjidAdmins['m_lal_2'] = {'u_mosque_admin'};

    // Google Places results including a duplicate of m_lal_1 and an unlisted closer masjid
    _externalPlaces.addAll([
      const ExternalPlace(
        googlePlaceId: 'gp_lal_1',
        name: 'Lal Masjid',
        address: 'Sabzibagh, Patna',
        latitude: 25.61205,
        longitude: 85.15805,
      ),
      const ExternalPlace(
        googlePlaceId: 'gp_unlisted_noor',
        name: 'Noorani Masjid (Unlisted)',
        address: 'Ashok Rajpath Lane 4, Patna',
        latitude: 25.6105,
        longitude: 85.1565,
      ),
    ]);
    _externalPlaceMap['gp_lal_1'] = 'm_lal_1';

    _followedMasjids['u_namazi'] = {'m_lal_1', 'm_pili_1'};
    _activePrayer['u_namazi'] = const ActivePrayerSettings(
      uid: 'u_namazi',
      activeMasjidId: 'm_lal_1',
      alertsEnabled: true,
      reminderOffsetsMinutes: [15],
    );

    _orgs['org_imarat'] = const Organization(
      organizationId: 'org_imarat',
      name: 'Imarat-e-Sharia',
      category: 'religious_org',
      description:
          'Community welfare, educational guidance, and religious outreach institution.',
      address: 'Phulwari Sharif, Patna',
      city: 'Patna',
      state: 'Bihar',
      contactEmail: 'info@imarat.org',
      contactPhone: '+916122555000',
      verificationStatus: VerificationStatus.verified,
      followerCount: 1420,
    );
    _orgs['org_alnoor'] = const Organization(
      organizationId: 'org_alnoor',
      name: 'Al-Noor Educational Trust',
      category: 'educational',
      description: 'Empowering youth through scholarships and community schools.',
      address: 'New Delhi',
      city: 'New Delhi',
      state: 'Delhi',
      contactEmail: 'contact@alnoortrust.org',
      contactPhone: '+911122003344',
      verificationStatus: VerificationStatus.verified,
      followerCount: 520,
    );
    _orgAdmins['org_imarat'] = {'u_org_admin'};
    _orgOwners['org_imarat'] = 'u_org_admin';
    _followedOrgs['u_namazi'] = {'org_imarat'};

    _announcements.addAll([
      Announcement(
        announcementId: 'ann_1',
        sourceType: 'masjid',
        sourceId: 'm_lal_1',
        sourceName: 'Lal Masjid',
        authorUid: 'u_mosque_admin',
        category: 'jumuah',
        title: "Jumu'ah Khutbah Schedule",
        description:
            "First Jama'at at 1:15 PM. Please arrive 15 minutes early for Sunnah.",
        isImportantPush: true,
        createdAt: DateTime.now().subtract(const Duration(hours: 2)),
      ),
      Announcement(
        announcementId: 'ann_2',
        sourceType: 'organization',
        sourceId: 'org_imarat',
        sourceName: 'Imarat-e-Sharia',
        authorUid: 'u_org_admin',
        category: 'ramadan',
        title: 'Ramadan Preparation & Hilal Notice',
        description:
            'Official verified announcement regarding moon-sighting coordination across Bihar and Jharkhand.',
        isImportantPush: true,
        createdAt: DateTime.now().subtract(const Duration(hours: 5)),
      ),
    ]);
  }

  /// Helper for tests to switch current signed-in user directly
  void switchActiveUserForTesting(String uid) {
    _currentUser = _users[uid];
    _userController.add(_currentUser);
  }

  void addExternalPlaceForTesting(ExternalPlace place) {
    _externalPlaces.add(place);
  }

  void setMasjidStatusForTesting(String masjidId, VerificationStatus status) {
    final m = _masjids[masjidId];
    if (m != null) {
      _masjids[masjidId] = m.copyWith(verificationStatus: status);
    }
  }

  @override
  Stream<AppUser?> watchCurrentUser() => _userController.stream;

  @override
  Future<AppUser?> getCurrentUser() async => _currentUser;

  @override
  Future<AppUser> signInWithEmail(String email, String password) async {
    final match = _users.values.where((u) => u.email == email.trim()).firstOrNull;
    if (match != null) {
      _currentUser = match;
      _userController.add(match);
      return match;
    }
    return registerWithEmail(email.split('@').first, email, password);
  }

  @override
  Future<AppUser> registerWithEmail(
    String name,
    String email,
    String password,
  ) async {
    final uid = 'u_${_users.length + 1}';
    final user = AppUser(uid: uid, displayName: name.trim(), email: email.trim());
    _users[uid] = user;
    _currentUser = user;
    _userController.add(user);
    return user;
  }

  @override
  Future<void> resendConfirmationEmail(String email) async {}

  @override
  Future<void> signOut() async {
    _currentUser = null;
    _userController.add(null);
  }

  @override
  Future<void> updateUserPreferences({
    String? preferredLanguage,
    String? timeFormat,
  }) async {
    if (_currentUser == null) return;
    final updated = AppUser(
      uid: _currentUser!.uid,
      displayName: _currentUser!.displayName,
      email: _currentUser!.email,
      role: _currentUser!.role,
      preferredLanguage: preferredLanguage ?? _currentUser!.preferredLanguage,
      timeFormat: timeFormat ?? _currentUser!.timeFormat,
    );
    _users[updated.uid] = updated;
    _currentUser = updated;
    _userController.add(updated);
  }

  @override
  Future<DedupOutput> searchMasjids({
    required String query,
    required double latitude,
    required double longitude,
    bool simulatePlacesUnavailable = false,
  }) async {
    final qLower = query.trim().toLowerCase();
    final filteredInternal = _masjids.values.where((m) {
      if (!m.isVerified) return false;
      if (qLower.isEmpty) return true;
      return m.name.toLowerCase().contains(qLower) ||
          m.locality.toLowerCase().contains(qLower) ||
          m.city.toLowerCase().contains(qLower) ||
          m.address.toLowerCase().contains(qLower);
    }).toList();

    final filteredExternal = simulatePlacesUnavailable
        ? const <ExternalPlace>[]
        : _externalPlaces.where((p) {
            if (qLower.isEmpty) return true;
            return p.name.toLowerCase().contains(qLower) ||
                p.address.toLowerCase().contains(qLower);
          }).toList();

    return DedupEngine.mergeAndDeduplicate(
      internalMasjids: filteredInternal,
      externalPlaces: filteredExternal,
      externalPlaceMapping: _externalPlaceMap,
      userLat: latitude,
      userLng: longitude,
    );
  }

  @override
  Future<Masjid?> getMasjidById(String masjidId) async => _masjids[masjidId];

  @override
  Future<Masjid> registerMasjid({
    required String name,
    String? localName,
    required String address,
    required String state,
    required String district,
    required String city,
    required String locality,
    required double latitude,
    required double longitude,
    required String contactName,
    required String contactPhone,
    String? googlePlaceId,
    required PrayerTimings initialTimings,
  }) async {
    final uid = _currentUser?.uid ?? 'u_namazi';

    // Duplicate registration check
    for (final existing in _masjids.values) {
      final dist = GeoUtils.haversineMeters(
        latitude,
        longitude,
        existing.latitude,
        existing.longitude,
      );
      if (dist <= 100 &&
          DedupEngine.nameSimilarity(name, existing.name) >= 0.65) {
        _duplicates.add(
          DuplicateCandidateItem(
            candidateId: 'dup_${_duplicates.length + 1}',
            existingMasjidId: existing.masjidId,
            googlePlaceId: googlePlaceId,
            candidateName: name,
            distanceMeters: dist,
            nameSimilarity: DedupEngine.nameSimilarity(name, existing.name),
          ),
        );
        throw StateError(
          'A similar mosque (${existing.name}) is already registered nearby (${dist.round()} m). Flagged for Super Admin review.',
        );
      }
    }

    final id = 'm_${_masjids.length + 1}';
    final masjid = Masjid(
      masjidId: id,
      name: name.trim(),
      localName: localName?.trim(),
      address: address.trim(),
      state: state.trim(),
      district: district.trim(),
      city: city.trim(),
      locality: locality.trim(),
      latitude: latitude,
      longitude: longitude,
      geohash: GeoUtils.encodeGeohash(latitude, longitude),
      verificationStatus: VerificationStatus.pending,
      googlePlaceId: googlePlaceId,
      primaryAdminUid: uid,
      contactName: contactName.trim(),
      contactPhone: contactPhone.trim(),
      timings: PrayerTimings(
        masjidId: id,
        fajrAdhan: initialTimings.fajrAdhan,
        fajrJamaat: initialTimings.fajrJamaat,
        dhuhrAdhan: initialTimings.dhuhrAdhan,
        dhuhrJamaat: initialTimings.dhuhrJamaat,
        asrAdhan: initialTimings.asrAdhan,
        asrJamaat: initialTimings.asrJamaat,
        maghribAdhan: initialTimings.maghribAdhan,
        maghribJamaat: initialTimings.maghribJamaat,
        ishaAdhan: initialTimings.ishaAdhan,
        ishaJamaat: initialTimings.ishaJamaat,
        jumuahAdhan: initialTimings.jumuahAdhan,
        jumuahJamaat: initialTimings.jumuahJamaat,
      ),
    );
    _masjids[id] = masjid;
    return masjid;
  }

  @override
  Future<List<Masjid>> getManagedMasjids(String uid) async {
    return _masjids.values.where((m) {
      if (_currentUser?.role == UserRole.superAdmin) return true;
      return m.primaryAdminUid == uid ||
          (_masjidAdmins[m.masjidId]?.contains(uid) ?? false);
    }).toList();
  }

  @override
  Future<PrayerTimings> updateTimetable({
    required String masjidId,
    required PrayerTimings timings,
    bool confirmUnusualChange = false,
    String? changeSummary,
  }) async {
    final user = _currentUser;
    if (user == null) throw StateError('Authentication required.');
    final masjid = _masjids[masjidId];
    if (masjid == null) throw StateError('Masjid not found.');
    final isAuthorized = user.role == UserRole.superAdmin ||
        masjid.primaryAdminUid == user.uid ||
        (_masjidAdmins[masjidId]?.contains(user.uid) ?? false);
    if (!isAuthorized) {
      throw StateError('Permission denied: not an authorized mosque admin.');
    }
    if (masjid.verificationStatus == VerificationStatus.suspended) {
      throw StateError('Suspended mosque cannot update timetable.');
    }

    final prev = masjid.timings;
    if (prev != null && !confirmUnusualChange) {
      final prevAsr = TimeUtils.parseHHmm(prev.asrJamaat);
      final nextAsr = TimeUtils.parseHHmm(timings.asrJamaat);
      final delta = ((nextAsr.hour * 60 + nextAsr.minute) -
              (prevAsr.hour * 60 + prevAsr.minute))
          .abs();
      if (delta > 45) {
        throw StateError('Unusual timing shift detected ($delta min). Confirm first.');
      }
    }

    final nextTimings = PrayerTimings(
      masjidId: masjidId,
      timezone: timings.timezone,
      fajrAdhan: timings.fajrAdhan,
      fajrJamaat: timings.fajrJamaat,
      dhuhrAdhan: timings.dhuhrAdhan,
      dhuhrJamaat: timings.dhuhrJamaat,
      asrAdhan: timings.asrAdhan,
      asrJamaat: timings.asrJamaat,
      maghribAdhan: timings.maghribAdhan,
      maghribJamaat: timings.maghribJamaat,
      ishaAdhan: timings.ishaAdhan,
      ishaJamaat: timings.ishaJamaat,
      jumuahAdhan: timings.jumuahAdhan,
      jumuahJamaat: timings.jumuahJamaat,
      scheduleType: timings.scheduleType,
      version: (prev?.version ?? 0) + 1,
    );
    _masjids[masjidId] = masjid.copyWith(timings: nextTimings);
    _timetableHistory.putIfAbsent(masjidId, () => []).insert(0, {
      'version': nextTimings.version,
      'changeSummary': changeSummary ?? 'Updated timetable v${nextTimings.version}',
      'changedByUid': user.uid,
    });
    return nextTimings;
  }

  @override
  Future<List<Map<String, dynamic>>> getTimetableHistory(String masjidId) async =>
      _timetableHistory[masjidId] ?? const [];

  @override
  Future<List<Masjid>> getFollowedMasjids(String uid) async {
    final ids = _followedMasjids[uid] ?? const <String>{};
    return ids.map((id) => _masjids[id]).whereType<Masjid>().toList();
  }

  @override
  Future<void> followMasjid(String uid, String masjidId) async {
    final m = _masjids[masjidId];
    if (m == null || !m.isVerified) {
      throw StateError('Only verified mosques can be followed.');
    }
    _followedMasjids.putIfAbsent(uid, () => <String>{}).add(masjidId);
  }

  @override
  Future<void> unfollowMasjid(String uid, String masjidId) async {
    _followedMasjids[uid]?.remove(masjidId);
    final active = _activePrayer[uid];
    if (active?.activeMasjidId == masjidId) {
      _activePrayer[uid] = ActivePrayerSettings(
        uid: uid,
        activeMasjidId: null,
        alertsEnabled: false,
        reminderOffsetsMinutes: active!.reminderOffsetsMinutes,
        enabledPrayers: active.enabledPrayers,
      );
    }
  }

  @override
  Future<ActivePrayerSettings> getActivePrayerSettings(String uid) async =>
      _activePrayer[uid] ?? ActivePrayerSettings(uid: uid);

  @override
  Future<ActivePrayerSettings> setActivePrayerMosque({
    required String uid,
    required String? masjidId,
    required bool alertsEnabled,
    required List<int> reminderOffsetsMinutes,
    required List<String> enabledPrayers,
  }) async {
    if (masjidId != null) {
      final m = _masjids[masjidId];
      if (m == null || !m.isVerified) {
        throw StateError('Only verified mosques can be active for alerts.');
      }
    }
    final next = ActivePrayerSettings(
      uid: uid,
      activeMasjidId: alertsEnabled ? masjidId : null,
      alertsEnabled: alertsEnabled && masjidId != null,
      reminderOffsetsMinutes: reminderOffsetsMinutes,
      enabledPrayers: enabledPrayers,
    );
    _activePrayer[uid] = next;
    return next;
  }

  @override
  Future<NotificationPreferences> getNotificationPreferences(String uid) async =>
      _notifPrefs[uid] ?? const NotificationPreferences();

  @override
  Future<void> updateNotificationPreferences(
    String uid,
    NotificationPreferences prefs,
  ) async {
    _notifPrefs[uid] = prefs;
  }

  @override
  Future<List<Announcement>> getAnnouncementsFeed({
    String? sourceType,
    String? sourceId,
  }) async {
    return _announcements.where((a) {
      if (sourceType != null && a.sourceType != sourceType) return false;
      if (sourceId != null && a.sourceId != sourceId) return false;
      return true;
    }).toList();
  }

  @override
  Future<Announcement> publishAnnouncement({
    required String sourceType,
    required String sourceId,
    required String category,
    required String title,
    required String description,
    List<String> mediaUrls = const [],
    bool isImportantPush = false,
  }) async {
    final user = _currentUser;
    if (user == null) throw StateError('Authentication required.');

    late String sourceName;
    if (sourceType == 'masjid') {
      final m = _masjids[sourceId];
      if (m == null || !m.isVerified) {
        throw StateError('Only verified mosques can publish announcements.');
      }
      final ok = user.role == UserRole.superAdmin ||
          m.primaryAdminUid == user.uid ||
          (_masjidAdmins[sourceId]?.contains(user.uid) ?? false);
      if (!ok) throw StateError('Permission denied.');
      sourceName = m.name;
    } else {
      final org = _orgs[sourceId];
      if (org == null || !org.isVerified) {
        throw StateError(
          'Unverified organizations cannot publish official announcements.',
        );
      }
      final ok = user.role == UserRole.superAdmin ||
          (_orgAdmins[sourceId]?.contains(user.uid) ?? false);
      if (!ok) throw StateError('Permission denied.');
      sourceName = org.name;
    }

    final ann = Announcement(
      announcementId: 'ann_${_announcements.length + 1}',
      sourceType: sourceType,
      sourceId: sourceId,
      sourceName: sourceName,
      authorUid: user.uid,
      category: category,
      title: title.trim(),
      description: description.trim(),
      mediaUrls: mediaUrls,
      isImportantPush: isImportantPush,
      createdAt: DateTime.now(),
    );
    _announcements.insert(0, ann);
    return ann;
  }

  @override
  Future<List<Organization>> getOrganizations() async =>
      _orgs.values.where((o) => o.isVerified).toList();

  @override
  Future<Organization> registerOrganization({
    required String name,
    required String category,
    required String description,
    required String address,
    required String city,
    required String state,
    required String contactEmail,
    required String contactPhone,
  }) async {
    final uid = _currentUser?.uid ?? 'u_namazi';
    final id = 'org_${_orgs.length + 1}';
    final org = Organization(
      organizationId: id,
      name: name.trim(),
      category: category,
      description: description.trim(),
      address: address.trim(),
      city: city.trim(),
      state: state.trim(),
      contactEmail: contactEmail.trim(),
      contactPhone: contactPhone.trim(),
      verificationStatus: VerificationStatus.pending,
    );
    _orgs[id] = org;
    _orgOwners[id] = uid;
    return org;
  }

  @override
  Future<Set<String>> getFollowedOrganizationIds(String uid) async =>
      _followedOrgs[uid] ?? const <String>{};

  @override
  Future<void> toggleFollowOrganization(
    String uid,
    String organizationId,
  ) async {
    final set = _followedOrgs.putIfAbsent(uid, () => <String>{});
    if (!set.add(organizationId)) {
      set.remove(organizationId);
    }
  }

  @override
  Future<void> submitReport({
    required String targetType,
    required String targetId,
    required String reason,
    required String details,
  }) async {
    _reports.insert(
      0,
      ReportTicket(
        reportId: 'rep_${_reports.length + 1}',
        targetType: targetType,
        targetId: targetId,
        reason: reason,
        details: details,
        reporterUid: _currentUser?.uid ?? 'anonymous',
        createdAt: DateTime.now(),
      ),
    );
  }

  @override
  Future<List<Masjid>> getPendingMasjids() async => _masjids.values
      .where((m) => m.verificationStatus == VerificationStatus.pending)
      .toList();

  @override
  Future<List<Organization>> getPendingOrganizations() async => _orgs.values
      .where((o) => o.verificationStatus == VerificationStatus.pending)
      .toList();

  @override
  Future<List<DuplicateCandidateItem>> getDuplicateCandidates() async =>
      _duplicates.where((d) => d.status == 'open').toList();

  @override
  Future<List<ReportTicket>> getOpenReports() async => _reports;

  @override
  Future<void> verifyMasjid(String masjidId, VerificationStatus decision) async {
    if (_currentUser?.role != UserRole.superAdmin) {
      throw StateError('Super Admin role required.');
    }
    final m = _masjids[masjidId];
    if (m != null) {
      _masjids[masjidId] = m.copyWith(verificationStatus: decision);
      if (decision == VerificationStatus.verified) {
        _masjidAdmins.putIfAbsent(masjidId, () => {}).add(m.primaryAdminUid);
      }
    }
  }

  @override
  Future<void> verifyOrganization(
    String orgId,
    VerificationStatus decision,
  ) async {
    if (_currentUser?.role != UserRole.superAdmin) {
      throw StateError('Super Admin role required.');
    }
    final o = _orgs[orgId];
    if (o != null) {
      _orgs[orgId] = o.copyWith(verificationStatus: decision);
      final owner = _orgOwners[orgId];
      if (decision == VerificationStatus.verified && owner != null) {
        _orgAdmins.putIfAbsent(orgId, () => {}).add(owner);
      }
    }
  }

  @override
  Future<void> resolveDuplicate(String candidateId, String resolution) async {
    if (_currentUser?.role != UserRole.superAdmin) {
      throw StateError('Super Admin role required.');
    }
    _duplicates.removeWhere((d) => d.candidateId == candidateId);
  }

  @override
  Future<AiQueryResult> askAssistant({
    required String query,
    required double latitude,
    required double longitude,
  }) async {
    final trimmed = query.trim();
    final lower = trimmed.toLowerCase();
    final forbidden = RegExp(
      r'(change.*(timing|jamaat|adhan)|verify\s+(masjid|mosque|org)|grant\s+admin|publish\s+announcement)',
      caseSensitive: false,
    );
    if (forbidden.hasMatch(lower)) {
      return const AiQueryResult(
        intent: 'BLOCKED_WRITE_ATTEMPT',
        safeReadOnly: false,
        answer:
            'Security policy: AI Assistant is read-only and cannot modify prayer timings, verification status, or permissions.',
      );
    }

    if (lower.contains('next jamaat') || lower.contains('next prayer')) {
      final uid = _currentUser?.uid ?? 'u_namazi';
      final active = await getActivePrayerSettings(uid);
      final m = active.activeMasjidId != null
          ? _masjids[active.activeMasjidId]
          : null;
      if (m != null && m.timings != null) {
        final next = TimeUtils.computeNextJamaat(m.timings!);
        return AiQueryResult(
          intent: 'NEXT_JAMAAT',
          safeReadOnly: true,
          answer:
              'Next Jamaat at ${m.name} is ${next.prayerName} at ${TimeUtils.formatTime(next.jamaat24h, use24Hour: false)} (in ${TimeUtils.formatCountdown(next.timeRemaining)}).',
        );
      }
      return const AiQueryResult(
        intent: 'NEXT_JAMAAT',
        safeReadOnly: true,
        answer: 'No active prayer mosque selected yet. Open My Masjids to select one.',
      );
    }

    if (lower.contains('active')) {
      final uid = _currentUser?.uid ?? 'u_namazi';
      final active = await getActivePrayerSettings(uid);
      final m = active.activeMasjidId != null
          ? _masjids[active.activeMasjidId]
          : null;
      return AiQueryResult(
        intent: 'ACTIVE_MOSQUE',
        safeReadOnly: true,
        answer: m == null
            ? 'You do not have an active prayer alert mosque right now.'
            : 'Your active prayer alert mosque is ${m.name} (${m.address}).',
      );
    }

    if (lower.contains('followed') || lower.contains('my masjid')) {
      final uid = _currentUser?.uid ?? 'u_namazi';
      final followed = await getFollowedMasjids(uid);
      return AiQueryResult(
        intent: 'MY_FOLLOWED',
        safeReadOnly: true,
        answer: followed.isEmpty
            ? 'You are not following any mosques yet.'
            : 'You follow ${followed.length} mosques: ${followed.map((m) => m.name).join(', ')}.',
      );
    }

    final cleanQuery = lower.contains('nearby') || lower.contains('nearest')
        ? ''
        : trimmed
            .replaceAll(RegExp(r'^(find|search|show)\s+', caseSensitive: false), '')
            .trim();
    final discovery = await searchMasjids(
      query: cleanQuery,
      latitude: latitude,
      longitude: longitude,
    );
    final matches = lower.contains('nearest verified')
        ? discovery.items.where((i) => i.isVerified).take(1).toList()
        : discovery.items.take(5).toList();
    return AiQueryResult(
      intent: lower.contains('nearest verified')
          ? 'NEAREST_VERIFIED'
          : lower.contains('nearby')
              ? 'FIND_NEARBY'
              : 'SEARCH_BY_NAME',
      extractedQuery: cleanQuery,
      safeReadOnly: true,
      answer: matches.isEmpty
          ? 'No matching mosques found near your location.'
          : 'Found ${matches.length} mosque(s), nearest is ${matches.first.name} (${GeoUtils.formatDistance(matches.first.distanceMeters)}).',
      matchingMosques: matches,
    );
  }
}
