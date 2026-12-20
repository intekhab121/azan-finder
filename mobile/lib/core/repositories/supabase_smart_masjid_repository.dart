import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../models/domain_models.dart';
import '../utils/dedup_engine.dart';
import '../utils/geo_utils.dart';
import '../utils/time_utils.dart';
import 'smart_masjid_repository.dart';

class SupabaseSmartMasjidRepository implements SmartMasjidRepository {
  final SupabaseClient _client;
  final _uuid = const Uuid();

  // 15-minute tile cache for free OpenStreetMap Overpass API queries
  final Map<String, ({DateTime fetchedAt, List<ExternalPlace> places})>
      _osmTileCache = {};

  SupabaseSmartMasjidRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  @override
  Stream<AppUser?> watchCurrentUser() {
    return _client.auth.onAuthStateChange.asyncMap((state) async {
      final user = state.session?.user;
      if (user == null) return null;
      return getCurrentUser();
    });
  }

  @override
  Future<AppUser?> getCurrentUser() async {
    final authUser = _client.auth.currentUser;
    if (authUser == null) return null;
    final row = await _client
        .from('users')
        .select()
        .eq('uid', authUser.id)
        .maybeSingle();
    if (row == null) {
      return AppUser(
        uid: authUser.id,
        displayName:
            authUser.userMetadata?['display_name'] as String? ?? 'Namazi',
        email: authUser.email,
      );
    }
    return _userFromRow(row);
  }

  @override
  Future<AppUser> signInWithEmail(String email, String password) async {
    try {
      final res = await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      if (res.user == null) {
        throw StateError('Sign in failed. Please check your email and password.');
      }
      return (await getCurrentUser()) ??
          AppUser(uid: res.user!.id, displayName: 'Namazi', email: email.trim());
    } on AuthException catch (e) {
      if (e.code == 'email_not_confirmed' ||
          e.message.toLowerCase().contains('email not confirmed')) {
        throw EmailConfirmationRequiredException(
          email.trim(),
          'Your email is not confirmed yet. Check your inbox for the verification link, or tap "Resend Confirmation Email" below.',
        );
      }
      throw StateError(e.message);
    }
  }

  @override
  Future<AppUser> registerWithEmail(
    String name,
    String email,
    String password,
  ) async {
    try {
      final res = await _client.auth.signUp(
        email: email.trim(),
        password: password,
        data: {'display_name': name.trim()},
      );
      if (res.user == null) {
        throw StateError('Registration failed.');
      }
      if (res.session == null) {
        throw EmailConfirmationRequiredException(
          email.trim(),
          'Account created! Please check your email inbox (${email.trim()}) and tap the confirmation link before signing in.',
        );
      }
      return (await getCurrentUser()) ??
          AppUser(
            uid: res.user!.id,
            displayName: name.trim(),
            email: email.trim(),
          );
    } on AuthException catch (e) {
      throw StateError(e.message);
    }
  }

  @override
  Future<void> resendConfirmationEmail(String email) async {
    await _client.auth.resend(
      type: OtpType.signup,
      email: email.trim(),
    );
  }

  @override
  Future<void> signOut() => _client.auth.signOut();

  @override
  Future<void> updateUserPreferences({
    String? preferredLanguage,
    String? timeFormat,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return;
    final updates = <String, dynamic>{
      'updated_at': DateTime.now().toIso8601String(),
    };
    if (preferredLanguage != null) {
      updates['preferred_language'] = preferredLanguage;
    }
    if (timeFormat != null) updates['time_format'] = timeFormat;
    await _client.from('users').update(updates).eq('uid', uid);
  }

  @override
  Future<DedupOutput> searchMasjids({
    required String query,
    required double latitude,
    required double longitude,
    bool simulatePlacesUnavailable = false,
  }) async {
    final qLower = query.trim().toLowerCase();
    final rows = await _client
        .from('masjids')
        .select('*, prayer_timings(*)')
        .eq('verification_status', 'verified')
        .limit(100);

    final internalMasjids = <Masjid>[];
    for (final raw in rows) {
      final m = _masjidFromRow(raw);
      if (qLower.isEmpty ||
          m.name.toLowerCase().contains(qLower) ||
          m.locality.toLowerCase().contains(qLower) ||
          m.city.toLowerCase().contains(qLower) ||
          m.address.toLowerCase().contains(qLower)) {
        internalMasjids.add(m);
      }
    }

    final extRows = await _client
        .from('masjid_external_places')
        .select('google_place_id, masjid_id');
    final extMap = <String, String>{
      for (final r in extRows)
        r['google_place_id'] as String: r['masjid_id'] as String,
    };

    final externalPlaces = simulatePlacesUnavailable
        ? const <ExternalPlace>[]
        : await _fetchNearbyOsmMasjids(latitude, longitude, qLower);

    return DedupEngine.mergeAndDeduplicate(
      internalMasjids: internalMasjids,
      externalPlaces: externalPlaces,
      externalPlaceMapping: extMap,
      userLat: latitude,
      userLng: longitude,
    );
  }

  Future<List<ExternalPlace>> _fetchNearbyOsmMasjids(
    double lat,
    double lng,
    String queryLower,
  ) async {
    final tileKey =
        '${(lat * 50).round()}_${(lng * 50).round()}'; // ~2km tile cache
    final cached = _osmTileCache[tileKey];
    List<ExternalPlace> places;
    if (cached != null &&
        DateTime.now().difference(cached.fetchedAt).inMinutes < 15) {
      places = cached.places;
    } else {
      try {
        final overpass =
            '[out:json][timeout:4];(node["amenity"="place_of_worship"]["religion"="muslim"](around:4000,$lat,$lng);way["amenity"="place_of_worship"]["religion"="muslim"](around:4000,$lat,$lng););out center 25;';
        final res = await http
            .post(
              Uri.parse('https://overpass-api.de/api/interpreter'),
              body: {'data': overpass},
            )
            .timeout(const Duration(seconds: 2));
        if (res.statusCode != 200) return const [];
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        final elements = (json['elements'] as List?) ?? const [];
        places = elements
            .map((raw) {
              final el = raw as Map<String, dynamic>;
              final tags =
                  (el['tags'] as Map<String, dynamic>?) ?? const {};
              final center = el['center'] as Map<String, dynamic>?;
              final pLat = (el['lat'] ?? center?['lat'] ?? 0.0) as num;
              final pLng = (el['lon'] ?? center?['lon'] ?? 0.0) as num;
              final name = (tags['name'] ??
                      tags['name:en'] ??
                      'Unlisted Local Masjid')
                  .toString();
              final addr = (tags['addr:full'] ??
                      tags['addr:street'] ??
                      tags['addr:city'] ??
                      'OpenStreetMap Location')
                  .toString();
              return ExternalPlace(
                googlePlaceId: 'osm_${el['type']}_${el['id']}',
                name: name,
                address: addr,
                latitude: pLat.toDouble(),
                longitude: pLng.toDouble(),
              );
            })
            .where((p) => p.latitude != 0.0)
            .toList();
        _osmTileCache[tileKey] = (fetchedAt: DateTime.now(), places: places);
      } catch (_) {
        return const [];
      }
    }

    if (queryLower.isEmpty) return places;
    return places
        .where(
          (p) =>
              p.name.toLowerCase().contains(queryLower) ||
              p.address.toLowerCase().contains(queryLower),
        )
        .toList();
  }

  @override
  Future<Masjid?> getMasjidById(String masjidId) async {
    final row = await _client
        .from('masjids')
        .select('*, prayer_timings(*)')
        .eq('masjid_id', masjidId)
        .maybeSingle();
    if (row == null) return null;
    return _masjidFromRow(row);
  }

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
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw StateError('Sign in required to register a masjid.');
    final masjidId = 'msj_${_uuid.v4().substring(0, 8)}';
    final geohash = GeoUtils.encodeGeohash(latitude, longitude);

    await _client.from('masjids').insert({
      'masjid_id': masjidId,
      'name': name.trim(),
      'name_normalized': name.trim().toLowerCase(),
      'local_name': localName?.trim(),
      'address': address.trim(),
      'state': state.trim(),
      'district': district.trim(),
      'city': city.trim(),
      'locality': locality.trim(),
      'latitude': latitude,
      'longitude': longitude,
      'geohash': geohash,
      'verification_status': 'pending',
      'google_place_id': googlePlaceId,
      'primary_admin_uid': uid,
      'contact_name': contactName.trim(),
      'contact_phone': contactPhone.trim(),
    });

    await _client.from('masjid_verifications').insert({
      'verification_id': 'ver_$masjidId',
      'masjid_id': masjidId,
      'submitted_by_uid': uid,
      'applicant_name': contactName.trim(),
      'applicant_phone': contactPhone.trim(),
      'status': 'pending',
    });

    await _client.from('prayer_timings').insert({
      'masjid_id': masjidId,
      'timezone': initialTimings.timezone,
      'fajr_adhan': initialTimings.fajrAdhan,
      'fajr_jamaat': initialTimings.fajrJamaat,
      'dhuhr_adhan': initialTimings.dhuhrAdhan,
      'dhuhr_jamaat': initialTimings.dhuhrJamaat,
      'asr_adhan': initialTimings.asrAdhan,
      'asr_jamaat': initialTimings.asrJamaat,
      'maghrib_adhan': initialTimings.maghribAdhan,
      'maghrib_jamaat': initialTimings.maghribJamaat,
      'isha_adhan': initialTimings.ishaAdhan,
      'isha_jamaat': initialTimings.ishaJamaat,
      'jumuah_adhan': initialTimings.jumuahAdhan,
      'jumuah_jamaat': initialTimings.jumuahJamaat,
      'schedule_type': initialTimings.scheduleType.name,
      'updated_by_uid': uid,
    });

    return (await getMasjidById(masjidId))!;
  }

  @override
  Future<List<Masjid>> getManagedMasjids(String uid) async {
    final adminRows = await _client
        .from('masjid_admins')
        .select('masjid_id')
        .eq('uid', uid)
        .eq('is_active', true);
    final ownedRows = await _client
        .from('masjids')
        .select('masjid_id')
        .eq('primary_admin_uid', uid);

    final ids = <String>{
      for (final r in adminRows) r['masjid_id'] as String,
      for (final r in ownedRows) r['masjid_id'] as String,
    };
    final result = <Masjid>[];
    for (final id in ids) {
      final m = await getMasjidById(id);
      if (m != null) result.add(m);
    }
    return result;
  }

  @override
  Future<PrayerTimings> updateTimetable({
    required String masjidId,
    required PrayerTimings timings,
    bool confirmUnusualChange = false,
    String? changeSummary,
  }) async {
    final res = await _client.rpc('update_masjid_timetable', params: {
      'p_masjid_id': masjidId,
      'p_timezone': timings.timezone,
      'p_fajr_adhan': timings.fajrAdhan,
      'p_fajr_jamaat': timings.fajrJamaat,
      'p_dhuhr_adhan': timings.dhuhrAdhan,
      'p_dhuhr_jamaat': timings.dhuhrJamaat,
      'p_asr_adhan': timings.asrAdhan,
      'p_asr_jamaat': timings.asrJamaat,
      'p_maghrib_adhan': timings.maghribAdhan,
      'p_maghrib_jamaat': timings.maghribJamaat,
      'p_isha_adhan': timings.ishaAdhan,
      'p_isha_jamaat': timings.ishaJamaat,
      'p_jumuah_adhan': timings.jumuahAdhan,
      'p_jumuah_jamaat': timings.jumuahJamaat,
      'p_schedule_type': timings.scheduleType.name,
      'p_confirm_unusual': confirmUnusualChange,
      'p_change_summary': changeSummary,
    });
    return _timingsFromRow(Map<String, dynamic>.from(res as Map));
  }

  @override
  Future<List<Map<String, dynamic>>> getTimetableHistory(String masjidId) async {
    final rows = await _client
        .from('timetable_history')
        .select('version, change_summary, changed_at')
        .eq('masjid_id', masjidId)
        .order('changed_at', ascending: false)
        .limit(20);
    return rows
        .map((r) => {
              'version': r['version'],
              'changeSummary': r['change_summary'],
            })
        .toList();
  }

  @override
  Future<List<Masjid>> getFollowedMasjids(String uid) async {
    final rows = await _client
        .from('user_followed_masjids')
        .select('masjid_id')
        .eq('uid', uid);
    final result = <Masjid>[];
    for (final r in rows) {
      final m = await getMasjidById(r['masjid_id'] as String);
      if (m != null) result.add(m);
    }
    return result;
  }

  @override
  Future<void> followMasjid(String uid, String masjidId) async {
    await _client.from('user_followed_masjids').upsert({
      'uid': uid,
      'masjid_id': masjidId,
    });
  }

  @override
  Future<void> unfollowMasjid(String uid, String masjidId) async {
    await _client
        .from('user_followed_masjids')
        .delete()
        .eq('uid', uid)
        .eq('masjid_id', masjidId);
    final active = await getActivePrayerSettings(uid);
    if (active.activeMasjidId == masjidId) {
      await setActivePrayerMosque(
        uid: uid,
        masjidId: null,
        alertsEnabled: false,
        reminderOffsetsMinutes: active.reminderOffsetsMinutes,
        enabledPrayers: active.enabledPrayers,
      );
    }
  }

  @override
  Future<ActivePrayerSettings> getActivePrayerSettings(String uid) async {
    final row = await _client
        .from('user_active_prayer_masjid')
        .select()
        .eq('uid', uid)
        .maybeSingle();
    if (row == null) return ActivePrayerSettings(uid: uid);
    return ActivePrayerSettings(
      uid: uid,
      activeMasjidId: row['active_masjid_id'] as String?,
      alertsEnabled: row['alerts_enabled'] as bool? ?? false,
      reminderOffsetsMinutes:
          (row['reminder_offsets_minutes'] as List?)?.cast<int>() ?? const [15],
      enabledPrayers: (row['enabled_prayers'] as List?)?.cast<String>() ??
          const ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha', 'jumuah'],
    );
  }

  @override
  Future<ActivePrayerSettings> setActivePrayerMosque({
    required String uid,
    required String? masjidId,
    required bool alertsEnabled,
    required List<int> reminderOffsetsMinutes,
    required List<String> enabledPrayers,
  }) async {
    final effectiveId = alertsEnabled ? masjidId : null;
    final effectiveEnabled = alertsEnabled && masjidId != null;
    await _client.from('user_active_prayer_masjid').upsert({
      'uid': uid,
      'active_masjid_id': effectiveId,
      'alerts_enabled': effectiveEnabled,
      'reminder_offsets_minutes': reminderOffsetsMinutes,
      'enabled_prayers': enabledPrayers,
      'updated_at': DateTime.now().toIso8601String(),
    });
    return ActivePrayerSettings(
      uid: uid,
      activeMasjidId: effectiveId,
      alertsEnabled: effectiveEnabled,
      reminderOffsetsMinutes: reminderOffsetsMinutes,
      enabledPrayers: enabledPrayers,
    );
  }

  @override
  Future<NotificationPreferences> getNotificationPreferences(String uid) async {
    final row = await _client
        .from('notification_preferences')
        .select()
        .eq('uid', uid)
        .maybeSingle();
    if (row == null) return const NotificationPreferences();
    return NotificationPreferences(
      prayerRemindersEnabled:
          row['prayer_reminders_enabled'] as bool? ?? true,
      mosqueAnnouncementsEnabled:
          row['mosque_announcements_enabled'] as bool? ?? true,
      foundationAnnouncementsEnabled:
          row['foundation_announcements_enabled'] as bool? ?? true,
      generalNotificationsEnabled:
          row['general_notifications_enabled'] as bool? ?? true,
    );
  }

  @override
  Future<void> updateNotificationPreferences(
    String uid,
    NotificationPreferences prefs,
  ) async {
    await _client.from('notification_preferences').upsert({
      'uid': uid,
      'prayer_reminders_enabled': prefs.prayerRemindersEnabled,
      'mosque_announcements_enabled': prefs.mosqueAnnouncementsEnabled,
      'foundation_announcements_enabled': prefs.foundationAnnouncementsEnabled,
      'general_notifications_enabled': prefs.generalNotificationsEnabled,
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  @override
  Future<List<Announcement>> getAnnouncementsFeed({
    String? sourceType,
    String? sourceId,
  }) async {
    var q = _client.from('announcements').select().eq('status', 'active');
    if (sourceType != null) q = q.eq('source_type', sourceType);
    if (sourceId != null) q = q.eq('source_id', sourceId);
    final rows = await q.order('created_at', ascending: false).limit(30);
    return rows.map(_announcementFromRow).toList();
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
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw StateError('Sign in required.');

    String sourceName = sourceId;
    if (sourceType == 'masjid') {
      final m = await _client
          .from('masjids')
          .select('name')
          .eq('masjid_id', sourceId)
          .single();
      sourceName = m['name'] as String;
    } else {
      final o = await _client
          .from('organizations')
          .select('name')
          .eq('organization_id', sourceId)
          .single();
      sourceName = o['name'] as String;
    }

    final id = 'ann_${_uuid.v4().substring(0, 8)}';
    final inserted = await _client
        .from('announcements')
        .insert({
          'announcement_id': id,
          'source_type': sourceType,
          'source_id': sourceId,
          'source_name': sourceName,
          'author_uid': uid,
          'category': category,
          'title': title.trim(),
          'description': description.trim(),
          'media_urls': mediaUrls,
          'is_important_push': isImportantPush,
          'status': 'active',
        })
        .select()
        .single();
    return _announcementFromRow(inserted);
  }

  @override
  Future<List<Organization>> getOrganizations() async {
    final rows = await _client
        .from('organizations')
        .select()
        .eq('verification_status', 'verified')
        .order('follower_count', ascending: false);
    return rows.map(_orgFromRow).toList();
  }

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
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw StateError('Sign in required.');
    final orgId = 'org_${_uuid.v4().substring(0, 8)}';
    final row = await _client
        .from('organizations')
        .insert({
          'organization_id': orgId,
          'name': name.trim(),
          'category': category,
          'description': description.trim(),
          'address': address.trim(),
          'city': city.trim(),
          'state': state.trim(),
          'contact_email': contactEmail.trim(),
          'contact_phone': contactPhone.trim(),
          'verification_status': 'pending',
        })
        .select()
        .single();

    await _client.from('organization_verifications').insert({
      'verification_id': 'ver_$orgId',
      'organization_id': orgId,
      'submitted_by_uid': uid,
      'status': 'pending',
    });

    return _orgFromRow(row);
  }

  @override
  Future<Set<String>> getFollowedOrganizationIds(String uid) async {
    final rows = await _client
        .from('organization_followers')
        .select('organization_id')
        .eq('uid', uid);
    return rows.map((r) => r['organization_id'] as String).toSet();
  }

  @override
  Future<void> toggleFollowOrganization(
    String uid,
    String organizationId,
  ) async {
    final existing = await _client
        .from('organization_followers')
        .select('organization_id')
        .eq('uid', uid)
        .eq('organization_id', organizationId)
        .maybeSingle();
    if (existing != null) {
      await _client
          .from('organization_followers')
          .delete()
          .eq('uid', uid)
          .eq('organization_id', organizationId);
    } else {
      await _client.from('organization_followers').insert({
        'uid': uid,
        'organization_id': organizationId,
      });
    }
  }

  @override
  Future<void> submitReport({
    required String targetType,
    required String targetId,
    required String reason,
    required String details,
  }) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw StateError('Sign in required to submit a report.');
    await _client.from('reports').insert({
      'report_id': 'rep_${_uuid.v4().substring(0, 8)}',
      'target_type': targetType,
      'target_id': targetId,
      'reason': reason,
      'details': details,
      'reporter_uid': uid,
      'status': 'open',
    });
  }

  @override
  Future<List<Masjid>> getPendingMasjids() async {
    final rows = await _client
        .from('masjids')
        .select('*, prayer_timings(*)')
        .eq('verification_status', 'pending');
    return rows.map(_masjidFromRow).toList();
  }

  @override
  Future<List<Organization>> getPendingOrganizations() async {
    final rows = await _client
        .from('organizations')
        .select()
        .eq('verification_status', 'pending');
    return rows.map(_orgFromRow).toList();
  }

  @override
  Future<List<DuplicateCandidateItem>> getDuplicateCandidates() async {
    final rows = await _client
        .from('duplicate_candidates')
        .select()
        .eq('status', 'open');
    return rows
        .map(
          (r) => DuplicateCandidateItem(
            candidateId: r['candidate_id'] as String,
            existingMasjidId: r['existing_masjid_id'] as String,
            googlePlaceId: r['google_place_id'] as String?,
            candidateName: r['candidate_name'] as String,
            distanceMeters: (r['distance_meters'] as num).toDouble(),
            nameSimilarity: (r['name_similarity'] as num).toDouble(),
          ),
        )
        .toList();
  }

  @override
  Future<List<ReportTicket>> getOpenReports() async {
    final rows = await _client
        .from('reports')
        .select()
        .eq('status', 'open')
        .order('created_at', ascending: false);
    return rows
        .map(
          (r) => ReportTicket(
            reportId: r['report_id'] as String,
            targetType: r['target_type'] as String,
            targetId: r['target_id'] as String,
            reason: r['reason'] as String,
            details: r['details'] as String,
            reporterUid: (r['reporter_uid'] ?? '') as String,
            createdAt: DateTime.tryParse((r['created_at'] ?? '').toString()) ??
                DateTime.now(),
          ),
        )
        .toList();
  }

  @override
  Future<void> verifyMasjid(String masjidId, VerificationStatus decision) async {
    await _client.rpc('super_admin_review_entity', params: {
      'p_entity_type': 'masjid',
      'p_target_id': masjidId,
      'p_decision': decision.name,
    });
  }

  @override
  Future<void> verifyOrganization(
    String orgId,
    VerificationStatus decision,
  ) async {
    await _client.rpc('super_admin_review_entity', params: {
      'p_entity_type': 'organization',
      'p_target_id': orgId,
      'p_decision': decision.name,
    });
  }

  @override
  Future<void> resolveDuplicate(String candidateId, String resolution) async {
    await _client.rpc('super_admin_review_entity', params: {
      'p_entity_type': 'duplicate',
      'p_target_id': candidateId,
      'p_decision': resolution,
    });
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

    final uid = _client.auth.currentUser?.id;
    if (lower.contains('next jamaat') || lower.contains('next prayer')) {
      if (uid != null) {
        final active = await getActivePrayerSettings(uid);
        if (active.activeMasjidId != null) {
          final m = await getMasjidById(active.activeMasjidId!);
          if (m?.timings != null) {
            final next = TimeUtils.computeNextJamaat(m!.timings!);
            return AiQueryResult(
              intent: 'NEXT_JAMAAT',
              safeReadOnly: true,
              answer:
                  'Next Jamaat at ${m.name} is ${next.prayerName} at ${TimeUtils.formatTime(next.jamaat24h, use24Hour: false)} (in ${TimeUtils.formatCountdown(next.timeRemaining)}).',
            );
          }
        }
      }
      return const AiQueryResult(
        intent: 'NEXT_JAMAAT',
        safeReadOnly: true,
        answer: 'Sign in and select an active prayer mosque in My Masjids.',
      );
    }

    if (lower.contains('active')) {
      if (uid != null) {
        final active = await getActivePrayerSettings(uid);
        if (active.activeMasjidId != null) {
          final m = await getMasjidById(active.activeMasjidId!);
          if (m != null) {
            return AiQueryResult(
              intent: 'ACTIVE_MOSQUE',
              safeReadOnly: true,
              answer: 'Your active prayer mosque is ${m.name} (${m.address}).',
            );
          }
        }
      }
      return const AiQueryResult(
        intent: 'ACTIVE_MOSQUE',
        safeReadOnly: true,
        answer: 'No active prayer alert mosque selected yet.',
      );
    }

    if (lower.contains('followed') || lower.contains('my masjid')) {
      if (uid != null) {
        final list = await getFollowedMasjids(uid);
        return AiQueryResult(
          intent: 'MY_FOLLOWED',
          safeReadOnly: true,
          answer: list.isEmpty
              ? 'You are not following any mosques yet.'
              : 'You follow ${list.length} mosque(s): ${list.map((m) => m.name).join(', ')}.',
        );
      }
    }

    final cleanQuery = lower.contains('nearby') || lower.contains('nearest')
        ? ''
        : trimmed
            .replaceAll(
                RegExp(r'^(find|search|show)\s+', caseSensitive: false), '')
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
          : 'Found ${matches.length} mosque(s). Nearest is ${matches.first.name} (${GeoUtils.formatDistance(matches.first.distanceMeters)}).',
      matchingMosques: matches,
    );
  }

  AppUser _userFromRow(Map<String, dynamic> r) => AppUser.fromMap({
        'uid': r['uid'],
        'displayName': r['display_name'],
        'email': r['email'],
        'phoneNumber': r['phone_number'],
        'role': r['role'],
        'preferredLanguage': r['preferred_language'],
        'timeFormat': r['time_format'],
        'isSuspended': r['is_suspended'],
      });

  Masjid _masjidFromRow(Map<String, dynamic> r) {
    final ptRaw = r['prayer_timings'];
    PrayerTimings? timings;
    if (ptRaw is Map<String, dynamic>) {
      timings = _timingsFromRow(ptRaw);
    } else if (ptRaw is List && ptRaw.isNotEmpty) {
      timings = _timingsFromRow(Map<String, dynamic>.from(ptRaw.first as Map));
    }
    return Masjid.fromMap({
      'masjidId': r['masjid_id'],
      'name': r['name'],
      'localName': r['local_name'],
      'photoUrl': r['photo_url'],
      'address': r['address'],
      'state': r['state'],
      'district': r['district'],
      'city': r['city'],
      'locality': r['locality'],
      'latitude': r['latitude'],
      'longitude': r['longitude'],
      'geohash': r['geohash'],
      'timezone': r['timezone'],
      'verificationStatus': r['verification_status'],
      'googlePlaceId': r['google_place_id'],
      'primaryAdminUid': r['primary_admin_uid'] ?? '',
      'contactName': r['contact_name'],
      'contactPhone': r['contact_phone'],
      'followerCount': r['follower_count'],
    }, timings: timings);
  }

  PrayerTimings _timingsFromRow(Map<String, dynamic> r) =>
      PrayerTimings.fromMap({
        'masjidId': r['masjid_id'],
        'timezone': r['timezone'],
        'fajrAdhan': r['fajr_adhan'],
        'fajrJamaat': r['fajr_jamaat'],
        'dhuhrAdhan': r['dhuhr_adhan'],
        'dhuhrJamaat': r['dhuhr_jamaat'],
        'asrAdhan': r['asr_adhan'],
        'asrJamaat': r['asr_jamaat'],
        'maghribAdhan': r['maghrib_adhan'],
        'maghribJamaat': r['maghrib_jamaat'],
        'ishaAdhan': r['isha_adhan'],
        'ishaJamaat': r['isha_jamaat'],
        'jumuahAdhan': r['jumuah_adhan'],
        'jumuahJamaat': r['jumuah_jamaat'],
        'scheduleType': r['schedule_type'],
        'version': r['version'],
      });

  Announcement _announcementFromRow(Map<String, dynamic> r) => Announcement(
        announcementId: r['announcement_id'] as String,
        sourceType: r['source_type'] as String,
        sourceId: r['source_id'] as String,
        sourceName: r['source_name'] as String,
        authorUid: (r['author_uid'] ?? '') as String,
        category: r['category'] as String,
        title: r['title'] as String,
        description: r['description'] as String,
        mediaUrls: (r['media_urls'] as List?)?.cast<String>() ?? const [],
        isImportantPush: r['is_important_push'] as bool? ?? false,
        createdAt: DateTime.tryParse((r['created_at'] ?? '').toString()) ??
            DateTime.now(),
      );

  Organization _orgFromRow(Map<String, dynamic> r) => Organization.fromMap({
        'organizationId': r['organization_id'],
        'name': r['name'],
        'category': r['category'],
        'description': r['description'],
        'logoUrl': r['logo_url'],
        'address': r['address'],
        'city': r['city'],
        'state': r['state'],
        'contactEmail': r['contact_email'],
        'contactPhone': r['contact_phone'],
        'verificationStatus': r['verification_status'],
        'followerCount': r['follower_count'],
      });
}
