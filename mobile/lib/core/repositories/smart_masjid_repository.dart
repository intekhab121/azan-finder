import 'dart:typed_data';
import '../models/domain_models.dart';
import '../utils/dedup_engine.dart';

class GeoPlaceMatch {
  final double latitude;
  final double longitude;
  final String displayName;

  const GeoPlaceMatch({
    required this.latitude,
    required this.longitude,
    required this.displayName,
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
  Future<void> deleteAccount();
  Future<void> updateUserPreferences({
    String? preferredLanguage,
    String? timeFormat,
  });
  Future<void> updateUserProfile({
    String? displayName,
    String? avatarUrl,
  });
  Future<String> uploadMediaBytes({
    required String bucket,
    required String path,
    required Uint8List bytes,
    String contentType = 'image/jpeg',
    void Function(double progress)? onProgress,
  });

  // Discovery & Search (Verified + Map Places Dedup + Fuzzy + Area Geocoding)
  Future<DedupOutput> searchMasjids({
    required String query,
    required double latitude,
    required double longitude,
    bool simulatePlacesUnavailable = false,
    int limit = 60,
    int offset = 0,
  });
  Future<GeoPlaceMatch?> geocodePlaceQuery(String query);
  Future<List<GeoPlaceMatch>> autocompletePlaces(
    String query, {
    double? nearLat,
    double? nearLng,
  });
  Future<Masjid?> getMasjidById(String masjidId);

  // Mosque Registration & Admin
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
  });
  Future<Masjid> updateMasjidMedia({
    required String masjidId,
    String? photoUrl,
    List<String>? galleryUrls,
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
  Future<void> registerPushToken(
    String token, {
    String platform = 'android',
  });

  // Community & Announcements
  Future<List<Announcement>> getAnnouncementsFeed({
    String? sourceType,
    String? sourceId,
    int limit = 40,
    int offset = 0,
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
  Future<void> deleteAnnouncement(String announcementId);
  Future<bool> toggleAnnouncementLike(String announcementId);
  Future<List<AnnouncementComment>> getAnnouncementComments(
    String announcementId,
  );
  Future<AnnouncementComment> addAnnouncementComment({
    required String announcementId,
    required String body,
  });

  // Organizations & Foundations
  Future<List<Organization>> getOrganizations({
    int limit = 40,
    int offset = 0,
  });
  Future<List<Organization>> getManagedOrganizations(String uid);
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
  });
  Future<Organization> updateOrganizationProfile({
    required String organizationId,
    String? logoUrl,
    String? description,
    String? contactPhone,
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
  Future<List<Masjid>> getAllVerifiedMasjids();
  Future<List<Organization>> getPendingOrganizations();
  Future<List<DuplicateCandidateItem>> getDuplicateCandidates();
  Future<List<ReportTicket>> getOpenReports();
  Future<void> verifyMasjid(String masjidId, VerificationStatus decision);
  Future<void> deleteMasjid(String masjidId);
  Future<void> verifyOrganization(String orgId, VerificationStatus decision);
  Future<void> resolveDuplicate(String candidateId, String resolution);
  Future<void> resolveReport(String reportId, String action);

  // Hadith Book (Admin-only write, Public read, Home featured toggle)
  Future<List<Hadith>> getHadiths({String? bookName});
  Future<Hadith?> getHomeHadith();
  Future<Hadith> upsertHadith(Hadith hadith);
  Future<void> setHomeHadith(String hadithId);
  Future<void> deleteHadith(String hadithId);

  // Hadith & Islamic Books (PDF + Cover)
  Future<List<HadithBook>> getHadithBooks({
    int limit = 30,
    int offset = 0,
  });
  Future<HadithBook> upsertHadithBook(HadithBook book);
  Future<void> deleteHadithBook(String bookId);

  // Tasbih Duas (Admin-managed swipeable Dua carousel)
  Future<List<TasbihDua>> getTasbihDuas();
  Future<TasbihDua> upsertTasbihDua(TasbihDua dua);
  Future<void> deleteTasbihDua(String duaId);

  // Quran Reading Bookmarks
  Future<List<QuranBookmark>> getQuranBookmarks(String uid);
  Future<QuranBookmark> addQuranBookmark(QuranBookmark bookmark);
  Future<void> deleteQuranBookmark(String bookmarkId);

  // Alert Tones & Full-Screen Images (Super Admin managed, Users can select)
  Future<List<AlertAsset>> getAlertAssets({String? assetType});
  Future<AlertAsset> upsertAlertAsset(AlertAsset asset);
  Future<void> deleteAlertAsset(String assetId);

  // Skills Learning Categories & YouTube Videos/Live Classes
  Future<List<SkillCategory>> getSkillCategories();
  Future<SkillCategory> upsertSkillCategory(SkillCategory category);
  Future<void> deleteSkillCategory(String categoryId);
  Future<List<SkillVideo>> getSkillVideos(String categoryId);
  Future<SkillVideo> upsertSkillVideo(SkillVideo video);
  Future<void> deleteSkillVideo(String videoId);
}
