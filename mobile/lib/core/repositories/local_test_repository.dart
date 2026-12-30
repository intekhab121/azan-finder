import 'dart:async';
import 'dart:typed_data';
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
  final List<Hadith> _hadiths = [];
  final List<HadithBook> _hadithBooks = [];
  final List<TasbihDua> _tasbihDuas = [];
  final List<AlertAsset> _alertAssets = [];
  final List<SkillCategory> _skillCategories = [
    const SkillCategory(
      categoryId: 'skill_python',
      title: 'Python & Data Science',
      subtitle: 'Coding, Pandas & Automation',
      iconKey: 'python',
      sortOrder: 1,
    ),
    const SkillCategory(
      categoryId: 'skill_web',
      title: 'Web Development (HTML, CSS, JS)',
      subtitle: 'Frontend & Backend Sites',
      iconKey: 'web',
      sortOrder: 2,
    ),
    const SkillCategory(
      categoryId: 'skill_ai',
      title: 'AI / ML',
      subtitle: 'Prompting, Agents & Models',
      iconKey: 'ai',
      sortOrder: 3,
    ),
    const SkillCategory(
      categoryId: 'skill_excel',
      title: 'Excel & Data Analysis',
      subtitle: 'Sheets, Formulas & Dashboards',
      iconKey: 'excel',
      sortOrder: 4,
    ),
    const SkillCategory(
      categoryId: 'skill_design',
      title: 'Graphic Design & Video Editing',
      subtitle: 'Canva, Posters & Reels',
      iconKey: 'design',
      sortOrder: 5,
    ),
    const SkillCategory(
      categoryId: 'skill_comm',
      title: 'Communication & English',
      subtitle: 'Spoken English & Career Prep',
      iconKey: 'comm',
      sortOrder: 6,
    ),
  ];
  final List<SkillVideo> _skillVideos = [];
  final Map<String, List<QuranBookmark>> _quranBookmarks = {};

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

    _hadiths.addAll(const [
      Hadith(
        hadithId: 'hadith-bukhari-001',
        bookName: 'General',
        chapter: 'Book of Revelation',
        arabicText: 'إِنَّمَا الأَعْمَالُ بِالنِّيَّاتِ، وَإِنَّمَا لِكُلِّ امْرِئٍ مَا نَوَى',
        englishText:
            'Actions are judged by intentions, and every person will get what they intended.',
        urduText:
            'اعمال کا دارومدار نیتوں پر ہے اور ہر شخص کو وہی ملے گا جس کی اس نے نیت کی۔',
        hindiText:
            'कर्मों का दारोमदार नीयतों पर है और हर व्यक्ति को वही मिलेगा जिसकी उसने नीयत की।',
        narrator: 'Umar ibn al-Khattab (RA)',
        referenceCode: 'Sahih al-Bukhari 1',
        showOnHome: true,
      ),
      Hadith(
        hadithId: 'hadith-muslim-001',
        bookName: 'General',
        chapter: 'Book of Purification',
        arabicText: 'الطُّهُورُ شَطْرُ الإِيمَانِ وَالْحَمْدُ لِلَّهِ تَمْلأُ الْمِيزَانَ',
        englishText:
            'Cleanliness is half of faith, and Alhamdulillah fills the scale.',
        urduText: 'پاکیزگی آدھا ایمان ہے اور الحمدللہ میزان کو بھر دیتا ہے۔',
        hindiText: 'पवित्रता आधा ईमान है और अल्हम्दुलिल्लाह तराजू को भर देता है।',
        narrator: 'Abu Malik al-Ashari (RA)',
        referenceCode: 'Sahih Muslim 223',
      ),
    ]);

    _hadithBooks.add(
      const HadithBook(
        bookId: 'book_status_of_women',
        title: 'The Status of Women in Islaam',
        description:
            'Islamic book detailing honour, rights, and responsibilities of women in Islam.',
        coverUrl:
            'https://raw.githubusercontent.com/intekhab121/azan-finder/main/book_pages/status_of_women_cover.jpg',
        pdfUrl:
            'https://raw.githubusercontent.com/intekhab121/azan-finder/main/book_pages/status_of_women_in_islam.pdf',
        totalPages: 65,
      ),
    );

    _tasbihDuas.addAll(const [
      TasbihDua(
        duaId: 'dua_subhanallah',
        arabicText: 'سُبْحَانَ اللَّهِ',
        transliteration: 'Subḥān Allāh',
        meaning: 'Glory be to Allah',
        referenceCode: 'Tasbih',
        sortOrder: 1,
      ),
      TasbihDua(
        duaId: 'dua_alhamdulillah',
        arabicText: 'الْحَمْدُ لِلَّهِ',
        transliteration: 'Al-ḥamdu lillāh',
        meaning: 'All praise belongs to Allah',
        referenceCode: 'Tasbih',
        sortOrder: 2,
      ),
      TasbihDua(
        duaId: 'dua_allahuakbar',
        arabicText: 'اللَّهُ أَكْبَرُ',
        transliteration: 'Allāhu Akbar',
        meaning: 'Allah is the Greatest',
        referenceCode: 'Tasbih',
        sortOrder: 3,
      ),
      TasbihDua(
        duaId: 'dua_ajirni',
        arabicText: 'أَللَّهُمَّ أَجِرْنِي مِنَ النَّارِ',
        transliteration: 'Allāhuma Ajirni minan nār',
        meaning: 'O Allah, save me from the fire (Jahannam).',
        referenceCode: 'Sunan Abi Dawud 5079',
        sortOrder: 4,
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
  Future<void> deleteAccount() async {
    final uid = _currentUser?.uid;
    if (uid != null) {
      _users.remove(uid);
      _followedMasjids.remove(uid);
      _activePrayer.remove(uid);
      _notifPrefs.remove(uid);
    }
    await signOut();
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
    int limit = 60,
    int offset = 0,
  }) async {
    final qLower = query.trim().toLowerCase();
    bool matchesQuery(String text) {
      if (qLower.isEmpty) return true;
      if (text.toLowerCase().contains(qLower)) return true;
      return DedupEngine.fuzzySearchScore(qLower, text) >= 0.56;
    }

    final filteredInternal = _masjids.values.where((m) {
      if (!m.isVerified) return false;
      if (qLower.isEmpty) return true;
      return matchesQuery('${m.name} ${m.locality} ${m.city} ${m.address}');
    }).toList();

    final filteredExternal = simulatePlacesUnavailable
        ? const <ExternalPlace>[]
        : _externalPlaces.where((p) {
            if (qLower.isEmpty) return true;
            return matchesQuery('${p.name} ${p.address}');
          }).toList();

    final dedup = DedupEngine.mergeAndDeduplicate(
      internalMasjids: filteredInternal,
      externalPlaces: filteredExternal,
      externalPlaceMapping: _externalPlaceMap,
      userLat: latitude,
      userLng: longitude,
    );

    final suggestions = <String>[];
    if (qLower.isNotEmpty) {
      final hasExact = dedup.items
          .any((i) => i.name.toLowerCase().contains(qLower));
      if (!hasExact) {
        final scored = _masjids.values
            .where((m) => m.isVerified)
            .map((m) => (
                  name: m.name,
                  score: DedupEngine.fuzzySearchScore(qLower, m.name),
                ))
            .where((e) => e.score >= 0.40)
            .toList()
          ..sort((a, b) => b.score.compareTo(a.score));
        for (final entry in scored.take(3)) {
          if (!suggestions.contains(entry.name)) {
            suggestions.add(entry.name);
          }
        }
      }
    }

    return DedupOutput(
      items: dedup.items,
      uncertainCandidates: dedup.uncertainCandidates,
      suggestions: suggestions,
    );
  }

  @override
  Future<void> updateUserProfile({
    String? displayName,
    String? avatarUrl,
  }) async {
    if (_currentUser == null) return;
    final updated = AppUser(
      uid: _currentUser!.uid,
      displayName: displayName?.trim().isNotEmpty == true
          ? displayName!.trim()
          : _currentUser!.displayName,
      email: _currentUser!.email,
      avatarUrl: avatarUrl ?? _currentUser!.avatarUrl,
      role: _currentUser!.role,
      preferredLanguage: _currentUser!.preferredLanguage,
      timeFormat: _currentUser!.timeFormat,
    );
    _users[updated.uid] = updated;
    _currentUser = updated;
    _userController.add(updated);
  }

  @override
  Future<String> uploadMediaBytes({
    required String bucket,
    required String path,
    required Uint8List bytes,
    String contentType = 'image/jpeg',
    void Function(double progress)? onProgress,
  }) async {
    onProgress?.call(1.0);
    return 'https://local.mock/$bucket/$path';
  }

  @override
  Future<List<GeoPlaceMatch>> autocompletePlaces(
    String query, {
    double? nearLat,
    double? nearLng,
  }) async {
    final m = await geocodePlaceQuery(query);
    return m == null ? const [] : [m];
  }

  @override
  Future<GeoPlaceMatch?> geocodePlaceQuery(String query) async {
    final lower = query.trim().toLowerCase();
    if (lower.contains('darbhanga')) {
      return const GeoPlaceMatch(
        latitude: 26.1542,
        longitude: 85.8918,
        displayName: 'Darbhanga, Bihar',
      );
    }
    if (lower.contains('patna')) {
      return const GeoPlaceMatch(
        latitude: 25.6110,
        longitude: 85.1570,
        displayName: 'Patna, Bihar',
      );
    }
    if (lower.contains('delhi')) {
      return const GeoPlaceMatch(
        latitude: 28.6507,
        longitude: 77.2334,
        displayName: 'Old Delhi, Delhi',
      );
    }
    return null;
  }

  @override
  Future<Masjid?> getMasjidById(String masjidId) async => _masjids[masjidId];

  @override
  Future<Masjid> registerMasjid({
    required String name,
    String? localName,
    String? photoUrl,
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
      photoUrl: photoUrl,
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
  Future<Masjid> updateMasjidMedia({
    required String masjidId,
    String? photoUrl,
    List<String>? galleryUrls,
  }) async {
    final m = _masjids[masjidId];
    if (m == null) throw StateError('Masjid not found.');
    final updated = m.copyWith(photoUrl: photoUrl, galleryUrls: galleryUrls);
    _masjids[masjidId] = updated;
    return updated;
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
  Future<void> registerPushToken(
    String token, {
    String platform = 'android',
  }) async {}

  @override
  Future<List<Announcement>> getAnnouncementsFeed({
    String? sourceType,
    String? sourceId,
    int limit = 40,
    int offset = 0,
  }) async {
    final uid = _currentUser?.uid;
    return _announcements
        .where((a) {
          if (sourceType != null && a.sourceType != sourceType) return false;
          if (sourceId != null && a.sourceId != sourceId) return false;
          return true;
        })
        .skip(offset)
        .take(limit)
        .map((a) {
          final likedSet = _likes[a.announcementId] ?? const <String>{};
          return a.copyWith(
            likeCount: likedSet.length,
            commentCount: (_comments[a.announcementId] ?? const []).length,
            isLikedByMe: uid != null && likedSet.contains(uid),
          );
        })
        .toList();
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
    if (sourceType == 'platform') {
      if (user.role != UserRole.superAdmin) {
        throw StateError('Only Super Admin can publish global broadcasts.');
      }
      sourceName = 'Majlis Official';
    } else if (sourceType == 'masjid') {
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
  Future<void> deleteAnnouncement(String announcementId) async {
    final user = _currentUser;
    if (user == null) throw StateError('Authentication required.');
    final idx =
        _announcements.indexWhere((a) => a.announcementId == announcementId);
    if (idx < 0) return;
    final post = _announcements[idx];
    final canDelete = user.role == UserRole.superAdmin ||
        post.authorUid == user.uid ||
        (_masjidAdmins[post.sourceId]?.contains(user.uid) ?? false) ||
        (_orgAdmins[post.sourceId]?.contains(user.uid) ?? false);
    if (!canDelete) {
      throw StateError('Permission denied.');
    }
    _announcements.removeAt(idx);
  }

  final Map<String, Set<String>> _likes = {};
  final Map<String, List<AnnouncementComment>> _comments = {};

  @override
  Future<bool> toggleAnnouncementLike(String announcementId) async {
    final uid = _currentUser?.uid ?? 'guest';
    final set = _likes.putIfAbsent(announcementId, () => <String>{});
    final liked = set.add(uid);
    if (!liked) set.remove(uid);
    return liked;
  }

  @override
  Future<List<AnnouncementComment>> getAnnouncementComments(
    String announcementId,
  ) async =>
      List.unmodifiable(_comments[announcementId] ?? const []);

  @override
  Future<AnnouncementComment> addAnnouncementComment({
    required String announcementId,
    required String body,
  }) async {
    final user = _currentUser;
    if (user == null) throw StateError('Sign in required to comment.');
    final item = AnnouncementComment(
      commentId: 'c_${DateTime.now().millisecondsSinceEpoch}',
      announcementId: announcementId,
      uid: user.uid,
      authorName: user.displayName,
      authorAvatarUrl: user.avatarUrl,
      body: body.trim(),
      createdAt: DateTime.now(),
    );
    _comments.putIfAbsent(announcementId, () => []).add(item);
    return item;
  }

  @override
  Future<List<Organization>> getOrganizations({
    int limit = 40,
    int offset = 0,
  }) async =>
      _orgs.values
          .where((o) => o.isVerified)
          .skip(offset)
          .take(limit)
          .toList();

  @override
  Future<List<Organization>> getManagedOrganizations(String uid) async {
    return _orgs.values
        .where((o) =>
            _orgOwners[o.organizationId] == uid ||
            (_orgAdmins[o.organizationId]?.contains(uid) ?? false))
        .toList();
  }

  @override
  Future<Organization> registerOrganization({
    required String name,
    required String category,
    required String description,
    String? logoUrl,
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
      logoUrl: logoUrl,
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
  Future<Organization> updateOrganizationProfile({
    required String organizationId,
    String? logoUrl,
    String? description,
    String? contactPhone,
  }) async {
    final o = _orgs[organizationId];
    if (o == null) throw StateError('Organization not found.');
    final updated = Organization(
      organizationId: o.organizationId,
      name: o.name,
      category: o.category,
      description: description ?? o.description,
      logoUrl: logoUrl ?? o.logoUrl,
      address: o.address,
      city: o.city,
      state: o.state,
      contactEmail: o.contactEmail,
      contactPhone: contactPhone ?? o.contactPhone,
      verificationStatus: o.verificationStatus,
      followerCount: o.followerCount,
    );
    _orgs[organizationId] = updated;
    return updated;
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
  Future<List<Masjid>> getAllVerifiedMasjids() async => _masjids.values
      .where((m) => m.verificationStatus == VerificationStatus.verified)
      .toList();

  @override
  Future<List<Organization>> getPendingOrganizations() async => _orgs.values
      .where((o) => o.verificationStatus == VerificationStatus.pending)
      .toList();

  @override
  Future<List<DuplicateCandidateItem>> getDuplicateCandidates() async =>
      _duplicates.where((d) => d.status == 'open').toList();

  @override
  Future<List<ReportTicket>> getOpenReports() async {
    final cutoff = DateTime.now().subtract(const Duration(days: 7));
    _reports.removeWhere((r) => r.createdAt.isBefore(cutoff));
    return _reports.where((r) => r.status == 'open').toList();
  }

  @override
  Future<void> deleteMasjid(String masjidId) async {
    if (_currentUser?.role != UserRole.superAdmin) {
      throw StateError('Super Admin role required.');
    }
    _masjids.remove(masjidId);
  }

  @override
  Future<void> resolveReport(String reportId, String action) async {
    if (_currentUser?.role != UserRole.superAdmin) {
      throw StateError('Super Admin role required.');
    }
    final rep = _reports.where((r) => r.reportId == reportId).firstOrNull;
    if (rep == null) return;
    if (action == 'delete_masjid') _masjids.remove(rep.targetId);
    if (action == 'suspend_masjid') {
      setMasjidStatusForTesting(rep.targetId, VerificationStatus.suspended);
    }
    _reports.removeWhere((r) => r.reportId == reportId);
  }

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
  Future<List<Hadith>> getHadiths({String? bookName}) async {
    if (bookName == null || bookName.isEmpty || bookName == 'All') {
      return List.unmodifiable(_hadiths);
    }
    return _hadiths.where((h) => h.bookName == bookName).toList();
  }

  @override
  Future<Hadith?> getHomeHadith() async {
    final featured = _hadiths.where((h) => h.showOnHome).firstOrNull;
    return featured ?? _hadiths.firstOrNull;
  }

  @override
  Future<Hadith> upsertHadith(Hadith hadith) async {
    if (_currentUser?.role != UserRole.superAdmin) {
      throw StateError('Only Super Administrators can add or edit Hadiths.');
    }
    if (hadith.showOnHome) {
      for (var i = 0; i < _hadiths.length; i++) {
        _hadiths[i] = _hadiths[i].copyWith(showOnHome: false);
      }
    }
    final idx = _hadiths.indexWhere((h) => h.hadithId == hadith.hadithId);
    if (idx >= 0) {
      _hadiths[idx] = hadith;
    } else {
      _hadiths.insert(0, hadith);
    }
    return hadith;
  }

  @override
  Future<void> setHomeHadith(String hadithId) async {
    if (_currentUser?.role != UserRole.superAdmin) {
      throw StateError('Only Super Administrators can feature Home Hadith.');
    }
    for (var i = 0; i < _hadiths.length; i++) {
      _hadiths[i] =
          _hadiths[i].copyWith(showOnHome: _hadiths[i].hadithId == hadithId);
    }
  }

  @override
  Future<void> deleteHadith(String hadithId) async {
    if (_currentUser?.role != UserRole.superAdmin) {
      throw StateError('Only Super Administrators can delete Hadiths.');
    }
    _hadiths.removeWhere((h) => h.hadithId == hadithId);
  }

  @override
  Future<List<QuranBookmark>> getQuranBookmarks(String uid) async {
    return List.unmodifiable(_quranBookmarks[uid] ?? const []);
  }

  @override
  Future<QuranBookmark> addQuranBookmark(QuranBookmark bookmark) async {
    final list = _quranBookmarks.putIfAbsent(bookmark.uid, () => []);
    list.removeWhere((b) => b.mushafPage == bookmark.mushafPage);
    list.insert(0, bookmark);
    return bookmark;
  }

  @override
  Future<void> deleteQuranBookmark(String bookmarkId) async {
    for (final list in _quranBookmarks.values) {
      list.removeWhere((b) => b.bookmarkId == bookmarkId);
    }
  }

  @override
  Future<List<HadithBook>> getHadithBooks({
    int limit = 30,
    int offset = 0,
  }) async =>
      _hadithBooks.skip(offset).take(limit).toList();

  @override
  Future<HadithBook> upsertHadithBook(HadithBook book) async {
    if (_currentUser?.role != UserRole.superAdmin) {
      throw StateError('Only Super Administrators can add Hadith Books.');
    }
    _hadithBooks.removeWhere((b) => b.bookId == book.bookId);
    _hadithBooks.insert(0, book);
    return book;
  }

  @override
  Future<void> deleteHadithBook(String bookId) async {
    if (_currentUser?.role != UserRole.superAdmin) {
      throw StateError('Only Super Administrators can delete Hadith Books.');
    }
    _hadithBooks.removeWhere((b) => b.bookId == bookId);
  }

  @override
  Future<List<TasbihDua>> getTasbihDuas() async =>
      List.unmodifiable(_tasbihDuas);

  @override
  Future<TasbihDua> upsertTasbihDua(TasbihDua dua) async {
    if (_currentUser?.role != UserRole.superAdmin) {
      throw StateError('Only Super Administrators can add Duas.');
    }
    _tasbihDuas.removeWhere((d) => d.duaId == dua.duaId);
    _tasbihDuas.add(dua);
    return dua;
  }

  @override
  Future<void> deleteTasbihDua(String duaId) async {
    if (_currentUser?.role != UserRole.superAdmin) {
      throw StateError('Only Super Administrators can delete Duas.');
    }
    _tasbihDuas.removeWhere((d) => d.duaId == duaId);
  }

  @override
  Future<List<AlertAsset>> getAlertAssets({String? assetType}) async {
    if (assetType == null) return List.unmodifiable(_alertAssets);
    return _alertAssets.where((a) => a.assetType == assetType).toList();
  }

  @override
  Future<AlertAsset> upsertAlertAsset(AlertAsset asset) async {
    if (_currentUser?.role != UserRole.superAdmin) {
      throw StateError('Only Super Administrators can add alert tones or images.');
    }
    if (asset.isDefault) {
      for (var i = 0; i < _alertAssets.length; i++) {
        final cur = _alertAssets[i];
        if (cur.assetType == asset.assetType) {
          _alertAssets[i] = AlertAsset(
            assetId: cur.assetId,
            assetType: cur.assetType,
            title: cur.title,
            fileUrl: cur.fileUrl,
            isDefault: false,
          );
        }
      }
    }
    _alertAssets.removeWhere((a) => a.assetId == asset.assetId);
    _alertAssets.insert(0, asset);
    return asset;
  }

  @override
  Future<void> deleteAlertAsset(String assetId) async {
    if (_currentUser?.role != UserRole.superAdmin) {
      throw StateError('Only Super Administrators can delete alert assets.');
    }
    _alertAssets.removeWhere((a) => a.assetId == assetId);
  }

  @override
  Future<List<SkillCategory>> getSkillCategories() async =>
      List.unmodifiable(_skillCategories);

  @override
  Future<SkillCategory> upsertSkillCategory(SkillCategory category) async {
    if (_currentUser?.role != UserRole.superAdmin) {
      throw StateError('Only Super Administrators can manage skill categories.');
    }
    _skillCategories.removeWhere((c) => c.categoryId == category.categoryId);
    _skillCategories.add(category);
    return category;
  }

  @override
  Future<void> deleteSkillCategory(String categoryId) async {
    if (_currentUser?.role != UserRole.superAdmin) {
      throw StateError('Only Super Administrators can delete skill categories.');
    }
    _skillCategories.removeWhere((c) => c.categoryId == categoryId);
    _skillVideos.removeWhere((v) => v.categoryId == categoryId);
  }

  @override
  Future<List<SkillVideo>> getSkillVideos(String categoryId) async =>
      _skillVideos.where((v) => v.categoryId == categoryId).toList();

  @override
  Future<SkillVideo> upsertSkillVideo(SkillVideo video) async {
    if (_currentUser?.role != UserRole.superAdmin) {
      throw StateError('Only Super Administrators can add skill links.');
    }
    _skillVideos.removeWhere((v) => v.videoId == video.videoId);
    _skillVideos.insert(0, video);
    return video;
  }

  @override
  Future<void> deleteSkillVideo(String videoId) async {
    if (_currentUser?.role != UserRole.superAdmin) {
      throw StateError('Only Super Administrators can delete skill links.');
    }
    _skillVideos.removeWhere((v) => v.videoId == videoId);
  }
}
