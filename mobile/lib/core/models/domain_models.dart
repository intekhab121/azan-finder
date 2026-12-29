enum UserRole { user, mosqueAdmin, organizationAdmin, superAdmin }

enum VerificationStatus { pending, verified, rejected, suspended }

enum ScheduleType { regular, ramadan, temporary }

class AppUser {
  final String uid;
  final String displayName;
  final String? email;
  final String? phoneNumber;
  final String? avatarUrl;
  final UserRole role;
  final String preferredLanguage;
  final String timeFormat; // 'system' | '12h' | '24h'
  final bool isSuspended;

  const AppUser({
    required this.uid,
    required this.displayName,
    this.email,
    this.phoneNumber,
    this.avatarUrl,
    this.role = UserRole.user,
    this.preferredLanguage = 'en',
    this.timeFormat = 'system',
    this.isSuspended = false,
  });

  factory AppUser.fromMap(Map<String, dynamic> map) {
    return AppUser(
      uid: map['uid'] as String? ?? '',
      displayName: map['displayName'] as String? ?? 'Namazi',
      email: map['email'] as String?,
      phoneNumber: map['phoneNumber'] as String?,
      avatarUrl: map['avatarUrl'] as String?,
      role: _parseRole(map['role'] as String?),
      preferredLanguage: map['preferredLanguage'] as String? ?? 'en',
      timeFormat: map['timeFormat'] as String? ?? 'system',
      isSuspended: map['isSuspended'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toMap() => {
        'uid': uid,
        'displayName': displayName,
        'email': email,
        'phoneNumber': phoneNumber,
        'avatarUrl': avatarUrl,
        'role': switch (role) {
          UserRole.user => 'user',
          UserRole.mosqueAdmin => 'mosque_admin',
          UserRole.organizationAdmin => 'organization_admin',
          UserRole.superAdmin => 'super_admin',
        },
        'preferredLanguage': preferredLanguage,
        'timeFormat': timeFormat,
        'isSuspended': isSuspended,
      };

  static UserRole _parseRole(String? raw) => switch (raw) {
        'mosque_admin' => UserRole.mosqueAdmin,
        'organization_admin' => UserRole.organizationAdmin,
        'super_admin' => UserRole.superAdmin,
        _ => UserRole.user,
      };
}

class PrayerTimings {
  final String masjidId;
  final String timezone;
  final String fajrAdhan;
  final String fajrJamaat;
  final String dhuhrAdhan;
  final String dhuhrJamaat;
  final String asrAdhan;
  final String asrJamaat;
  final String maghribAdhan;
  final String maghribJamaat;
  final String ishaAdhan;
  final String ishaJamaat;
  final String jumuahAdhan;
  final String jumuahJamaat;
  final ScheduleType scheduleType;
  final int version;

  const PrayerTimings({
    required this.masjidId,
    this.timezone = 'Asia/Kolkata',
    required this.fajrAdhan,
    required this.fajrJamaat,
    required this.dhuhrAdhan,
    required this.dhuhrJamaat,
    required this.asrAdhan,
    required this.asrJamaat,
    required this.maghribAdhan,
    required this.maghribJamaat,
    required this.ishaAdhan,
    required this.ishaJamaat,
    required this.jumuahAdhan,
    required this.jumuahJamaat,
    this.scheduleType = ScheduleType.regular,
    this.version = 1,
  });

  List<({String key, String label, String adhan, String jamaat})> rowsForDate(
    DateTime date,
  ) {
    final isFriday = date.weekday == DateTime.friday;
    return [
      (key: 'fajr', label: 'Fajr', adhan: fajrAdhan, jamaat: fajrJamaat),
      isFriday
          ? (
              key: 'jumuah',
              label: "Jumu'ah",
              adhan: jumuahAdhan,
              jamaat: jumuahJamaat
            )
          : (key: 'dhuhr', label: 'Dhuhr', adhan: dhuhrAdhan, jamaat: dhuhrJamaat),
      (key: 'asr', label: 'Asr', adhan: asrAdhan, jamaat: asrJamaat),
      (
        key: 'maghrib',
        label: 'Maghrib',
        adhan: maghribAdhan,
        jamaat: maghribJamaat
      ),
      (key: 'isha', label: 'Isha', adhan: ishaAdhan, jamaat: ishaJamaat),
    ];
  }

  List<({String key, String label, String adhan, String jamaat})> get rows => [
        (key: 'fajr', label: 'Fajr', adhan: fajrAdhan, jamaat: fajrJamaat),
        (key: 'dhuhr', label: 'Dhuhr', adhan: dhuhrAdhan, jamaat: dhuhrJamaat),
        (key: 'asr', label: 'Asr', adhan: asrAdhan, jamaat: asrJamaat),
        (
          key: 'maghrib',
          label: 'Maghrib',
          adhan: maghribAdhan,
          jamaat: maghribJamaat
        ),
        (key: 'isha', label: 'Isha', adhan: ishaAdhan, jamaat: ishaJamaat),
        (
          key: 'jumuah',
          label: "Jumu'ah",
          adhan: jumuahAdhan,
          jamaat: jumuahJamaat
        ),
      ];

  factory PrayerTimings.fromMap(Map<String, dynamic> map) {
    return PrayerTimings(
      masjidId: map['masjidId'] as String? ?? '',
      timezone: map['timezone'] as String? ?? 'Asia/Kolkata',
      fajrAdhan: map['fajrAdhan'] as String? ?? '04:45',
      fajrJamaat: map['fajrJamaat'] as String? ?? '05:15',
      dhuhrAdhan: map['dhuhrAdhan'] as String? ?? '12:30',
      dhuhrJamaat: map['dhuhrJamaat'] as String? ?? '13:00',
      asrAdhan: map['asrAdhan'] as String? ?? '16:15',
      asrJamaat: map['asrJamaat'] as String? ?? '16:45',
      maghribAdhan: map['maghribAdhan'] as String? ?? '18:10',
      maghribJamaat: map['maghribJamaat'] as String? ?? '18:15',
      ishaAdhan: map['ishaAdhan'] as String? ?? '19:45',
      ishaJamaat: map['ishaJamaat'] as String? ?? '20:15',
      jumuahAdhan: map['jumuahAdhan'] as String? ?? '12:30',
      jumuahJamaat: map['jumuahJamaat'] as String? ?? '13:15',
      scheduleType: switch (map['scheduleType']) {
        'ramadan' => ScheduleType.ramadan,
        'temporary' => ScheduleType.temporary,
        _ => ScheduleType.regular,
      },
      version: (map['version'] as num?)?.toInt() ?? 1,
    );
  }

  Map<String, dynamic> toMap() => {
        'masjidId': masjidId,
        'timezone': timezone,
        'fajrAdhan': fajrAdhan,
        'fajrJamaat': fajrJamaat,
        'dhuhrAdhan': dhuhrAdhan,
        'dhuhrJamaat': dhuhrJamaat,
        'asrAdhan': asrAdhan,
        'asrJamaat': asrJamaat,
        'maghribAdhan': maghribAdhan,
        'maghribJamaat': maghribJamaat,
        'ishaAdhan': ishaAdhan,
        'ishaJamaat': ishaJamaat,
        'jumuahAdhan': jumuahAdhan,
        'jumuahJamaat': jumuahJamaat,
        'scheduleType': scheduleType.name,
        'version': version,
      };
}

class Masjid {
  final String masjidId;
  final String name;
  final String? localName;
  final String? photoUrl;
  final List<String> galleryUrls;
  final String address;
  final String state;
  final String district;
  final String city;
  final String locality;
  final double latitude;
  final double longitude;
  final String geohash;
  final String timezone;
  final VerificationStatus verificationStatus;
  final String? googlePlaceId;
  final String primaryAdminUid;
  final String contactName;
  final String contactPhone;
  final int followerCount;
  final PrayerTimings? timings;

  const Masjid({
    required this.masjidId,
    required this.name,
    this.localName,
    this.photoUrl,
    this.galleryUrls = const [],
    required this.address,
    required this.state,
    required this.district,
    required this.city,
    required this.locality,
    required this.latitude,
    required this.longitude,
    required this.geohash,
    this.timezone = 'Asia/Kolkata',
    required this.verificationStatus,
    this.googlePlaceId,
    required this.primaryAdminUid,
    required this.contactName,
    required this.contactPhone,
    this.followerCount = 0,
    this.timings,
  });

  bool get isVerified => verificationStatus == VerificationStatus.verified;

  String? get displayPhotoUrl {
    if (photoUrl != null && photoUrl!.trim().isNotEmpty) {
      return photoUrl!.trim();
    }
    for (final g in galleryUrls) {
      if (g.trim().isNotEmpty) return g.trim();
    }
    return null;
  }

  Masjid copyWith({
    VerificationStatus? verificationStatus,
    PrayerTimings? timings,
    String? name,
    String? address,
    String? photoUrl,
    List<String>? galleryUrls,
    String? googlePlaceId,
  }) {
    return Masjid(
      masjidId: masjidId,
      name: name ?? this.name,
      localName: localName,
      photoUrl: photoUrl ?? this.photoUrl,
      galleryUrls: galleryUrls ?? this.galleryUrls,
      address: address ?? this.address,
      state: state,
      district: district,
      city: city,
      locality: locality,
      latitude: latitude,
      longitude: longitude,
      geohash: geohash,
      timezone: timezone,
      verificationStatus: verificationStatus ?? this.verificationStatus,
      googlePlaceId: googlePlaceId ?? this.googlePlaceId,
      primaryAdminUid: primaryAdminUid,
      contactName: contactName,
      contactPhone: contactPhone,
      followerCount: followerCount,
      timings: timings ?? this.timings,
    );
  }

  factory Masjid.fromMap(Map<String, dynamic> map, {PrayerTimings? timings}) {
    return Masjid(
      masjidId: map['masjidId'] as String? ?? '',
      name: map['name'] as String? ?? '',
      localName: map['localName'] as String?,
      photoUrl: map['photoUrl'] as String?,
      galleryUrls: (map['galleryUrls'] as List?)?.cast<String>() ?? const [],
      address: map['address'] as String? ?? '',
      state: map['state'] as String? ?? '',
      district: map['district'] as String? ?? '',
      city: map['city'] as String? ?? '',
      locality: map['locality'] as String? ?? '',
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0.0,
      geohash: map['geohash'] as String? ?? '',
      timezone: map['timezone'] as String? ?? 'Asia/Kolkata',
      verificationStatus: _parseStatus(map['verificationStatus'] as String?),
      googlePlaceId: map['googlePlaceId'] as String?,
      primaryAdminUid: map['primaryAdminUid'] as String? ?? '',
      contactName: map['contactName'] as String? ?? '',
      contactPhone: map['contactPhone'] as String? ?? '',
      followerCount: (map['followerCount'] as num?)?.toInt() ?? 0,
      timings: timings,
    );
  }

  Map<String, dynamic> toMap() => {
        'masjidId': masjidId,
        'name': name,
        'nameNormalized': name.toLowerCase().trim(),
        'localName': localName,
        'photoUrl': photoUrl,
        'address': address,
        'state': state,
        'district': district,
        'city': city,
        'locality': locality,
        'latitude': latitude,
        'longitude': longitude,
        'geohash': geohash,
        'timezone': timezone,
        'verificationStatus': verificationStatus.name,
        'googlePlaceId': googlePlaceId,
        'primaryAdminUid': primaryAdminUid,
        'contactName': contactName,
        'contactPhone': contactPhone,
        'followerCount': followerCount,
        'searchTokens': {
          ...name.toLowerCase().split(RegExp(r'\s+')),
          ...locality.toLowerCase().split(RegExp(r'\s+')),
          ...city.toLowerCase().split(RegExp(r'\s+')),
        }.where((e) => e.isNotEmpty).toList(),
      };

  static VerificationStatus _parseStatus(String? raw) => switch (raw) {
        'verified' => VerificationStatus.verified,
        'rejected' => VerificationStatus.rejected,
        'suspended' => VerificationStatus.suspended,
        _ => VerificationStatus.pending,
      };
}

class ExternalPlace {
  final String googlePlaceId;
  final String name;
  final String address;
  final double latitude;
  final double longitude;

  const ExternalPlace({
    required this.googlePlaceId,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
  });

  factory ExternalPlace.fromMap(Map<String, dynamic> map) {
    return ExternalPlace(
      googlePlaceId: map['googlePlaceId'] as String? ?? '',
      name: map['name'] as String? ?? '',
      address: map['address'] as String? ?? '',
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class DiscoveryMosqueItem {
  final String id;
  final bool isVerified;
  final String? canonicalMasjidId;
  final String? googlePlaceId;
  final String name;
  final String address;
  final double latitude;
  final double longitude;
  final double distanceMeters;
  final Masjid? masjid;

  const DiscoveryMosqueItem({
    required this.id,
    required this.isVerified,
    this.canonicalMasjidId,
    this.googlePlaceId,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.distanceMeters,
    this.masjid,
  });
}

class DuplicateCandidateItem {
  final String candidateId;
  final String existingMasjidId;
  final String? googlePlaceId;
  final String candidateName;
  final double distanceMeters;
  final double nameSimilarity;
  final String status;

  const DuplicateCandidateItem({
    required this.candidateId,
    required this.existingMasjidId,
    this.googlePlaceId,
    required this.candidateName,
    required this.distanceMeters,
    required this.nameSimilarity,
    this.status = 'open',
  });
}

class ActivePrayerSettings {
  final String uid;
  final String? activeMasjidId;
  final bool alertsEnabled;
  final List<int> reminderOffsetsMinutes;
  final List<String> enabledPrayers;

  const ActivePrayerSettings({
    required this.uid,
    this.activeMasjidId,
    this.alertsEnabled = false,
    this.reminderOffsetsMinutes = const [15],
    this.enabledPrayers = const [
      'fajr',
      'dhuhr',
      'asr',
      'maghrib',
      'isha',
      'jumuah',
    ],
  });
}

class NotificationPreferences {
  final bool prayerRemindersEnabled;
  final bool mosqueAnnouncementsEnabled;
  final bool foundationAnnouncementsEnabled;
  final bool generalNotificationsEnabled;

  const NotificationPreferences({
    this.prayerRemindersEnabled = true,
    this.mosqueAnnouncementsEnabled = true,
    this.foundationAnnouncementsEnabled = true,
    this.generalNotificationsEnabled = true,
  });

  NotificationPreferences copyWith({
    bool? prayerRemindersEnabled,
    bool? mosqueAnnouncementsEnabled,
    bool? foundationAnnouncementsEnabled,
    bool? generalNotificationsEnabled,
  }) {
    return NotificationPreferences(
      prayerRemindersEnabled:
          prayerRemindersEnabled ?? this.prayerRemindersEnabled,
      mosqueAnnouncementsEnabled:
          mosqueAnnouncementsEnabled ?? this.mosqueAnnouncementsEnabled,
      foundationAnnouncementsEnabled:
          foundationAnnouncementsEnabled ?? this.foundationAnnouncementsEnabled,
      generalNotificationsEnabled:
          generalNotificationsEnabled ?? this.generalNotificationsEnabled,
    );
  }
}

class Announcement {
  final String announcementId;
  final String sourceType; // 'masjid' | 'organization'
  final String sourceId;
  final String sourceName;
  final String? sourceAvatarUrl;
  final String authorUid;
  final String category;
  final String title;
  final String description;
  final List<String> mediaUrls;
  final bool isImportantPush;
  final DateTime createdAt;
  final int likeCount;
  final int commentCount;
  final bool isLikedByMe;

  const Announcement({
    required this.announcementId,
    required this.sourceType,
    required this.sourceId,
    required this.sourceName,
    this.sourceAvatarUrl,
    required this.authorUid,
    required this.category,
    required this.title,
    required this.description,
    this.mediaUrls = const [],
    this.isImportantPush = false,
    required this.createdAt,
    this.likeCount = 0,
    this.commentCount = 0,
    this.isLikedByMe = false,
  });

  Announcement copyWith({
    int? likeCount,
    int? commentCount,
    bool? isLikedByMe,
  }) {
    return Announcement(
      announcementId: announcementId,
      sourceType: sourceType,
      sourceId: sourceId,
      sourceName: sourceName,
      sourceAvatarUrl: sourceAvatarUrl,
      authorUid: authorUid,
      category: category,
      title: title,
      description: description,
      mediaUrls: mediaUrls,
      isImportantPush: isImportantPush,
      createdAt: createdAt,
      likeCount: likeCount ?? this.likeCount,
      commentCount: commentCount ?? this.commentCount,
      isLikedByMe: isLikedByMe ?? this.isLikedByMe,
    );
  }

  factory Announcement.fromMap(Map<String, dynamic> map) {
    final createdMs = (map['createdAtMs'] as num?)?.toInt() ??
        DateTime.now().millisecondsSinceEpoch;
    return Announcement(
      announcementId: map['announcementId'] as String? ?? '',
      sourceType: map['sourceType'] as String? ?? 'masjid',
      sourceId: map['sourceId'] as String? ?? '',
      sourceName: map['sourceName'] as String? ?? '',
      sourceAvatarUrl: map['sourceAvatarUrl'] as String?,
      authorUid: map['authorUid'] as String? ?? '',
      category: map['category'] as String? ?? 'community',
      title: map['title'] as String? ?? '',
      description: map['description'] as String? ?? '',
      mediaUrls: (map['mediaUrls'] as List?)?.cast<String>() ?? const [],
      isImportantPush: map['isImportantPush'] as bool? ?? false,
      createdAt: DateTime.fromMillisecondsSinceEpoch(createdMs),
      likeCount: (map['likeCount'] as num?)?.toInt() ?? 0,
      commentCount: (map['commentCount'] as num?)?.toInt() ?? 0,
      isLikedByMe: map['isLikedByMe'] as bool? ?? false,
    );
  }
}

class AnnouncementComment {
  final String commentId;
  final String announcementId;
  final String uid;
  final String authorName;
  final String? authorAvatarUrl;
  final String body;
  final DateTime createdAt;

  const AnnouncementComment({
    required this.commentId,
    required this.announcementId,
    required this.uid,
    required this.authorName,
    this.authorAvatarUrl,
    required this.body,
    required this.createdAt,
  });

  factory AnnouncementComment.fromMap(Map<String, dynamic> map) {
    final createdRaw = map['created_at'] ?? map['createdAt'];
    final dt = createdRaw is int
        ? DateTime.fromMillisecondsSinceEpoch(createdRaw)
        : DateTime.tryParse(createdRaw?.toString() ?? '') ?? DateTime.now();
    return AnnouncementComment(
      commentId: (map['comment_id'] ?? map['commentId'] ?? '') as String,
      announcementId:
          (map['announcement_id'] ?? map['announcementId'] ?? '') as String,
      uid: (map['uid'] ?? '') as String,
      authorName: (map['author_name'] ?? map['authorName'] ?? 'Member') as String,
      authorAvatarUrl:
          (map['author_avatar_url'] ?? map['authorAvatarUrl']) as String?,
      body: (map['body'] ?? '') as String,
      createdAt: dt,
    );
  }
}

class Organization {
  final String organizationId;
  final String name;
  final String category;
  final String description;
  final String? logoUrl;
  final String address;
  final String city;
  final String state;
  final String contactEmail;
  final String contactPhone;
  final VerificationStatus verificationStatus;
  final int followerCount;

  const Organization({
    required this.organizationId,
    required this.name,
    required this.category,
    required this.description,
    this.logoUrl,
    required this.address,
    required this.city,
    required this.state,
    required this.contactEmail,
    required this.contactPhone,
    required this.verificationStatus,
    this.followerCount = 0,
  });

  bool get isVerified => verificationStatus == VerificationStatus.verified;

  Organization copyWith({VerificationStatus? verificationStatus}) {
    return Organization(
      organizationId: organizationId,
      name: name,
      category: category,
      description: description,
      logoUrl: logoUrl,
      address: address,
      city: city,
      state: state,
      contactEmail: contactEmail,
      contactPhone: contactPhone,
      verificationStatus: verificationStatus ?? this.verificationStatus,
      followerCount: followerCount,
    );
  }

  factory Organization.fromMap(Map<String, dynamic> map) {
    return Organization(
      organizationId: map['organizationId'] as String? ?? '',
      name: map['name'] as String? ?? '',
      category: map['category'] as String? ?? 'foundation',
      description: map['description'] as String? ?? '',
      logoUrl: map['logoUrl'] as String?,
      address: map['address'] as String? ?? '',
      city: map['city'] as String? ?? '',
      state: map['state'] as String? ?? '',
      contactEmail: map['contactEmail'] as String? ?? '',
      contactPhone: map['contactPhone'] as String? ?? '',
      verificationStatus: Masjid._parseStatus(map['verificationStatus'] as String?),
      followerCount: (map['followerCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class ReportTicket {
  final String reportId;
  final String targetType;
  final String targetId;
  final String reason;
  final String details;
  final String reporterUid;
  final String status;
  final DateTime createdAt;

  const ReportTicket({
    required this.reportId,
    required this.targetType,
    required this.targetId,
    required this.reason,
    required this.details,
    required this.reporterUid,
    this.status = 'open',
    required this.createdAt,
  });
}

class Hadith {
  final String hadithId;
  final String bookName;
  final String chapter;
  final String arabicText;
  final String englishText;
  final String urduText;
  final String hindiText;
  final String narrator;
  final String referenceCode;
  final bool showOnHome;
  final DateTime? createdAt;

  const Hadith({
    required this.hadithId,
    required this.bookName,
    required this.chapter,
    required this.arabicText,
    required this.englishText,
    this.urduText = '',
    this.hindiText = '',
    required this.narrator,
    required this.referenceCode,
    this.showOnHome = false,
    this.createdAt,
  });

  Hadith copyWith({
    String? bookName,
    String? chapter,
    String? arabicText,
    String? englishText,
    String? urduText,
    String? hindiText,
    String? narrator,
    String? referenceCode,
    bool? showOnHome,
  }) {
    return Hadith(
      hadithId: hadithId,
      bookName: bookName ?? this.bookName,
      chapter: chapter ?? this.chapter,
      arabicText: arabicText ?? this.arabicText,
      englishText: englishText ?? this.englishText,
      urduText: urduText ?? this.urduText,
      hindiText: hindiText ?? this.hindiText,
      narrator: narrator ?? this.narrator,
      referenceCode: referenceCode ?? this.referenceCode,
      showOnHome: showOnHome ?? this.showOnHome,
      createdAt: createdAt,
    );
  }

  factory Hadith.fromMap(Map<String, dynamic> map) {
    return Hadith(
      hadithId: (map['hadith_id'] ?? map['hadithId'] ?? '') as String,
      bookName: (map['book_name'] ?? map['bookName'] ?? 'Sahih Bukhari') as String,
      chapter: (map['chapter'] ?? '') as String,
      arabicText: (map['arabic_text'] ?? map['arabicText'] ?? '') as String,
      englishText: (map['english_text'] ?? map['englishText'] ?? '') as String,
      urduText: (map['urdu_text'] ?? map['urduText'] ?? '') as String,
      hindiText: (map['hindi_text'] ?? map['hindiText'] ?? '') as String,
      narrator: (map['narrator'] ?? '') as String,
      referenceCode: (map['reference_code'] ?? map['referenceCode'] ?? '') as String,
      showOnHome: (map['show_on_home'] ?? map['showOnHome']) as bool? ?? false,
      createdAt: DateTime.tryParse((map['created_at'] ?? '').toString()),
    );
  }

  Map<String, dynamic> toMap() => {
        'hadith_id': hadithId,
        'book_name': bookName,
        'chapter': chapter,
        'arabic_text': arabicText,
        'english_text': englishText,
        'urdu_text': urduText,
        'hindi_text': hindiText,
        'narrator': narrator,
        'reference_code': referenceCode,
        'show_on_home': showOnHome,
      };
}

class QuranBookmark {
  final String bookmarkId;
  final String uid;
  final int mushafPage;
  final int surahNumber;
  final String surahName;
  final String? note;
  final DateTime createdAt;

  const QuranBookmark({
    required this.bookmarkId,
    required this.uid,
    required this.mushafPage,
    required this.surahNumber,
    required this.surahName,
    this.note,
    required this.createdAt,
  });

  factory QuranBookmark.fromMap(Map<String, dynamic> map) {
    return QuranBookmark(
      bookmarkId: (map['bookmark_id'] ?? map['bookmarkId'] ?? '') as String,
      uid: (map['uid'] ?? '') as String,
      mushafPage: (map['mushaf_page'] ?? map['mushafPage'] ?? 2) as int,
      surahNumber: (map['surah_number'] ?? map['surahNumber'] ?? 1) as int,
      surahName: (map['surah_name'] ?? map['surahName'] ?? 'Al-Fatihah') as String,
      note: map['note'] as String?,
      createdAt: DateTime.tryParse((map['created_at'] ?? '').toString()) ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
        'bookmark_id': bookmarkId,
        'uid': uid,
        'mushaf_page': mushafPage,
        'surah_number': surahNumber,
        'surah_name': surahName,
        'note': note,
      };
}

enum PrayerAlertSoundMode { sound, vibrate, silent }

class TasbihDua {
  final String duaId;
  final String arabicText;
  final String transliteration;
  final String meaning;
  final String referenceCode;
  final int sortOrder;

  const TasbihDua({
    required this.duaId,
    required this.arabicText,
    this.transliteration = '',
    required this.meaning,
    this.referenceCode = '',
    this.sortOrder = 0,
  });

  factory TasbihDua.fromMap(Map<String, dynamic> map) {
    return TasbihDua(
      duaId: (map['dua_id'] ?? map['duaId'] ?? '') as String,
      arabicText: (map['arabic_text'] ?? map['arabicText'] ?? '') as String,
      transliteration:
          (map['transliteration'] ?? '') as String,
      meaning: (map['meaning'] ?? '') as String,
      referenceCode:
          (map['reference_code'] ?? map['referenceCode'] ?? '') as String,
      sortOrder: (map['sort_order'] ?? map['sortOrder'] ?? 0) as int,
    );
  }

  Map<String, dynamic> toMap() => {
        'dua_id': duaId,
        'arabic_text': arabicText,
        'transliteration': transliteration,
        'meaning': meaning,
        'reference_code': referenceCode,
        'sort_order': sortOrder,
      };
}

class HadithBook {
  final String bookId;
  final String title;
  final String description;
  final String category; // 'hadith_book' | 'book'
  final String? coverUrl;
  final String pdfUrl;
  final int totalPages;

  const HadithBook({
    required this.bookId,
    required this.title,
    this.description = '',
    this.category = 'hadith_book',
    this.coverUrl,
    required this.pdfUrl,
    this.totalPages = 0,
  });

  factory HadithBook.fromMap(Map<String, dynamic> map) {
    return HadithBook(
      bookId: (map['book_id'] ?? map['bookId'] ?? '') as String,
      title: (map['title'] ?? '') as String,
      description: (map['description'] ?? '') as String,
      category: (map['category'] ?? 'hadith_book') as String,
      coverUrl: (map['cover_url'] ?? map['coverUrl']) as String?,
      pdfUrl: (map['pdf_url'] ?? map['pdfUrl'] ?? '') as String,
      totalPages: (map['total_pages'] ?? map['totalPages'] ?? 0) as int,
    );
  }

  Map<String, dynamic> toMap() => {
        'book_id': bookId,
        'title': title,
        'description': description,
        'category': category,
        'cover_url': coverUrl,
        'pdf_url': pdfUrl,
        'total_pages': totalPages,
      };
}

class AlertAsset {
  final String assetId;
  final String assetType; // 'tone' | 'image'
  final String title;
  final String fileUrl;
  final bool isDefault;

  const AlertAsset({
    required this.assetId,
    required this.assetType,
    required this.title,
    required this.fileUrl,
    this.isDefault = false,
  });

  factory AlertAsset.fromMap(Map<String, dynamic> map) {
    return AlertAsset(
      assetId: (map['asset_id'] ?? map['assetId'] ?? '') as String,
      assetType: (map['asset_type'] ?? map['assetType'] ?? 'tone') as String,
      title: (map['title'] ?? '') as String,
      fileUrl: (map['file_url'] ?? map['fileUrl'] ?? '') as String,
      isDefault: (map['is_default'] ?? map['isDefault'] ?? false) as bool,
    );
  }

  Map<String, dynamic> toMap() => {
        'asset_id': assetId,
        'asset_type': assetType,
        'title': title,
        'file_url': fileUrl,
        'is_default': isDefault,
      };
}

class SkillCategory {
  final String categoryId;
  final String title;
  final String subtitle;
  final String iconKey;
  final String? iconUrl;
  final int sortOrder;

  const SkillCategory({
    required this.categoryId,
    required this.title,
    this.subtitle = '',
    this.iconKey = 'code',
    this.iconUrl,
    this.sortOrder = 0,
  });

  factory SkillCategory.fromMap(Map<String, dynamic> map) {
    return SkillCategory(
      categoryId: (map['category_id'] ?? map['categoryId'] ?? '') as String,
      title: (map['title'] ?? '') as String,
      subtitle: (map['subtitle'] ?? '') as String,
      iconKey: (map['icon_key'] ?? map['iconKey'] ?? 'code') as String,
      iconUrl: (map['icon_url'] ?? map['iconUrl']) as String?,
      sortOrder: (map['sort_order'] ?? map['sortOrder'] ?? 0) as int,
    );
  }

  Map<String, dynamic> toMap() => {
        'category_id': categoryId,
        'title': title,
        'subtitle': subtitle,
        'icon_key': iconKey,
        'icon_url': iconUrl,
        'sort_order': sortOrder,
      };
}

class SkillVideo {
  final String videoId;
  final String categoryId;
  final String title;
  final String youtubeUrl;
  final String youtubeId;
  final String durationLabel;
  final bool isLive;
  final DateTime createdAt;

  const SkillVideo({
    required this.videoId,
    required this.categoryId,
    required this.title,
    required this.youtubeUrl,
    required this.youtubeId,
    this.durationLabel = '',
    this.isLive = false,
    required this.createdAt,
  });

  String get thumbnailUrl =>
      youtubeId.isNotEmpty ? 'https://img.youtube.com/vi/$youtubeId/hqdefault.jpg' : '';

  static String extractYoutubeId(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return '';
    if (RegExp(r'^[A-Za-z0-9_-]{11}$').hasMatch(trimmed)) {
      return trimmed;
    }
    final uri = Uri.tryParse(trimmed);
    if (uri != null) {
      if (uri.host.contains('youtu.be') && uri.pathSegments.isNotEmpty) {
        return uri.pathSegments.first.trim();
      }
      final vParam = uri.queryParameters['v'];
      if (vParam != null && vParam.trim().isNotEmpty) {
        return vParam.trim();
      }
      for (final segKey in ['live', 'shorts', 'embed', 'v']) {
        final idx = uri.pathSegments.indexOf(segKey);
        if (idx >= 0 && idx + 1 < uri.pathSegments.length) {
          return uri.pathSegments[idx + 1].trim();
        }
      }
    }
    final m = RegExp(r'(?:v=|\/)([0-9A-Za-z_-]{11})(?:[?&\/]|$)').firstMatch(trimmed);
    return m?.group(1) ?? '';
  }

  factory SkillVideo.fromMap(Map<String, dynamic> map) {
    final rawUrl = (map['youtube_url'] ?? map['youtubeUrl'] ?? '') as String;
    final rawId = (map['youtube_id'] ?? map['youtubeId'] ?? '') as String;
    return SkillVideo(
      videoId: (map['video_id'] ?? map['videoId'] ?? '') as String,
      categoryId: (map['category_id'] ?? map['categoryId'] ?? '') as String,
      title: (map['title'] ?? '') as String,
      youtubeUrl: rawUrl,
      youtubeId: rawId.isNotEmpty ? rawId : extractYoutubeId(rawUrl),
      durationLabel:
          (map['duration_label'] ?? map['durationLabel'] ?? '') as String,
      isLive: (map['is_live'] ?? map['isLive'] ?? false) as bool,
      createdAt: DateTime.tryParse((map['created_at'] ?? '').toString()) ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
        'video_id': videoId,
        'category_id': categoryId,
        'title': title,
        'youtube_url': youtubeUrl,
        'youtube_id': youtubeId,
        'duration_label': durationLabel,
        'is_live': isLive,
      };
}
