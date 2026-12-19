import '../models/domain_models.dart';
import '../utils/dedup_engine.dart';

class AiQueryResult {
  final String intent;
  final String? extractedQuery;
  final bool safeReadOnly;
  final String answer;
  final List<DiscoveryMosqueItem> matchingMosques;

  const AiQueryResult({
    required this.intent,
    this.extractedQuery,
    required this.safeReadOnly,
    required this.answer,
    this.matchingMosques = const [],
  });
}

class EmailConfirmationRequiredException implements Exception {
  final String email;
  final String message;
  const EmailConfirmationRequiredException(this.email, this.message);

  @override
  String toString() => message;
}

abstract class SmartMasjidRepository {
  // Authentication & Profile
  Stream<AppUser?> watchCurrentUser();
  Future<AppUser?> getCurrentUser();
  Future<AppUser> signInWithEmail(String email, String password);
  Future<AppUser> registerWithEmail(String name, String email, String password);
  Future<void> resendConfirmationEmail(String email);
  Future<void> signOut();
  Future<void> updateUserPreferences({
    String? preferredLanguage,
    String? timeFormat,
  });

  // Discovery & Search (Verified + Google Places Dedup)
  Future<DedupOutput> searchMasjids({
    required String query,
    required double latitude,
    required double longitude,
    bool simulatePlacesUnavailable = false,
  });
  Future<Masjid?> getMasjidById(String masjidId);

  // Mosque Registration & Admin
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
  });
  Future<List<Masjid>> getManagedMasjids(String uid);
  Future<PrayerTimings> updateTimetable({
    required String masjidId,
    required PrayerTimings timings,
    bool confirmUnusualChange = false,
    String? changeSummary,
  });
  Future<List<Map<String, dynamic>>> getTimetableHistory(String masjidId);

  // Follow System & Single Active Prayer Alert
  Future<List<Masjid>> getFollowedMasjids(String uid);
  Future<void> followMasjid(String uid, String masjidId);
  Future<void> unfollowMasjid(String uid, String masjidId);
  Future<ActivePrayerSettings> getActivePrayerSettings(String uid);
  Future<ActivePrayerSettings> setActivePrayerMosque({
    required String uid,
    required String? masjidId,
    required bool alertsEnabled,
    required List<int> reminderOffsetsMinutes,
    required List<String> enabledPrayers,
  });
  Future<NotificationPreferences> getNotificationPreferences(String uid);
  Future<void> updateNotificationPreferences(
    String uid,
    NotificationPreferences prefs,
  );

  // Community & Announcements
  Future<List<Announcement>> getAnnouncementsFeed({
    String? sourceType,
    String? sourceId,
  });
  Future<Announcement> publishAnnouncement({
    required String sourceType,
    required String sourceId,
    required String category,
    required String title,
    required String description,
    List<String> mediaUrls = const [],
    bool isImportantPush = false,
  });

  // Organizations & Foundations
  Future<List<Organization>> getOrganizations();
  Future<Organization> registerOrganization({
    required String name,
    required String category,
    required String description,
    required String address,
    required String city,
    required String state,
    required String contactEmail,
    required String contactPhone,
  });
  Future<Set<String>> getFollowedOrganizationIds(String uid);
  Future<void> toggleFollowOrganization(String uid, String organizationId);

  // Reports & Super Admin
  Future<void> submitReport({
    required String targetType,
    required String targetId,
    required String reason,
    required String details,
  });
  Future<List<Masjid>> getPendingMasjids();
  Future<List<Organization>> getPendingOrganizations();
  Future<List<DuplicateCandidateItem>> getDuplicateCandidates();
  Future<List<ReportTicket>> getOpenReports();
  Future<void> verifyMasjid(String masjidId, VerificationStatus decision);
  Future<void> verifyOrganization(String orgId, VerificationStatus decision);
  Future<void> resolveDuplicate(String candidateId, String resolution);

  // Lightweight Read-Only AI Assistant
  Future<AiQueryResult> askAssistant({
    required String query,
    required double latitude,
    required double longitude,
  });
}
