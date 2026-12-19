# SMART MASJID NETWORK — Database Schema & Security Design

## 1. Firestore Collections & Document Schemas

All primary documents carry explicit immutable internal IDs (`masjidId`, `organizationId`, `uid`), server timestamps (`createdAt`, `updatedAt`), and strict role-based access rules.

### 1.1 `users/{uid}`
- `uid`: `string`
- `displayName`: `string`
- `email`: `string | null`
- `phoneNumber`: `string | null`
- `role`: `'user' | 'mosque_admin' | 'organization_admin' | 'super_admin'` (default `'user'`, mutable only by Super Admin / Cloud Function)
- `preferredLanguage`: `'en' | 'hi' | 'ur'`
- `timeFormat`: `'12h' | '24h'`
- `isSuspended`: `boolean`
- `createdAt`: `timestamp`
- `updatedAt`: `timestamp`

### 1.2 `masjids/{masjidId}` (Canonical Mosque Record)
- `masjidId`: `string` (UUID / Firestore doc ID — canonical identifier)
- `name`: `string`
- `nameNormalized`: `string` (lowercase trimmed for search)
- `localName`: `string | null` (e.g., Urdu/Hindi/local name)
- `photoUrl`: `string | null`
- `address`: `string`
- `state`: `string`
- `district`: `string`
- `city`: `string`
- `locality`: `string`
- `latitude`: `number`
- `longitude`: `number`
- `geohash`: `string` (precision 7 for efficient nearby radius queries)
- `timezone`: `string` (e.g., `'Asia/Kolkata'`)
- `verificationStatus`: `'pending' | 'verified' | 'rejected' | 'suspended'`
- `googlePlaceId`: `string | null` (canonical primary Google Place link if matched)
- `primaryAdminUid`: `string`
- `contactName`: `string`
- `contactPhone`: `string`
- `followerCount`: `number`
- `searchTokens`: `string[]` (tokenized words from name, localName, locality, city)
- `createdAt`: `timestamp`
- `updatedAt`: `timestamp`

### 1.3 `masjid_admins/{docId}` (`{masjidId}_{uid}`)
- `masjidId`: `string`
- `uid`: `string`
- `adminRole`: `'owner' | 'co_admin'`
- `addedByUid`: `string`
- `isActive`: `boolean`
- `createdAt`: `timestamp`

### 1.4 `masjid_verifications/{verificationId}`
- `verificationId`: `string`
- `masjidId`: `string`
- `submittedByUid`: `string`
- `applicantName`: `string`
- `applicantPhone`: `string`
- `documentUrls`: `string[]` (stored in restricted Firebase Storage path)
- `status`: `'pending' | 'verified' | 'rejected' | 'suspended'`
- `reviewedByUid`: `string | null`
- `reviewNotes`: `string | null`
- `submittedAt`: `timestamp`
- `reviewedAt`: `timestamp | null`

### 1.5 `masjid_external_places/{placeId}` (External Place -> Canonical Mosque Map)
- `googlePlaceId`: `string` (document ID)
- `masjidId`: `string` (canonical internal mosque ID)
- `confidence`: `number` (0.0 – 1.0)
- `matchMethod`: `'exact_place_id' | 'geo_name_auto' | 'admin_linked'`
- `linkedByUid`: `string | null`
- `createdAt`: `timestamp`

### 1.6 `duplicate_candidates/{candidateId}` (Uncertain Matches for Review)
- `candidateId`: `string`
- `existingMasjidId`: `string`
- `candidateMasjidId`: `string | null`
- `googlePlaceId`: `string | null`
- `candidateName`: `string`
- `distanceMeters`: `number`
- `nameSimilarity`: `number`
- `status`: `'open' | 'merged' | 'kept_separate' | 'dismissed'`
- `reportedByUid`: `string | null`
- `createdAt`: `timestamp`

### 1.7 `prayer_timings/{masjidId}` (Authoritative Timetable per Mosque)
- `masjidId`: `string`
- `timezone`: `string`
- `fajrAdhan`: `string` (`"HH:mm"` 24h internal canonical storage)
- `fajrJamaat`: `string`
- `dhuhrAdhan`: `string`
- `dhuhrJamaat`: `string`
- `asrAdhan`: `string`
- `asrJamaat`: `string`
- `maghribAdhan`: `string`
- `maghribJamaat`: `string`
- `ishaAdhan`: `string`
- `ishaJamaat`: `string`
- `jumuahAdhan`: `string`
- `jumuahJamaat`: `string`
- `scheduleType`: `'regular' | 'ramadan' | 'temporary'`
- `effectiveFrom`: `timestamp`
- `effectiveUntil`: `timestamp | null`
- `scheduledFutureUpdate`: `{ effectiveFrom: timestamp, timings: map } | null`
- `updatedByUid`: `string`
- `version`: `number`
- `updatedAt`: `timestamp`

### 1.8 `timetable_history/{historyId}`
- `historyId`: `string`
- `masjidId`: `string`
- `version`: `number`
- `previousTimings`: `map`
- `newTimings`: `map`
- `changeSummary`: `string`
- `changedByUid`: `string`
- `changedAt`: `timestamp`

### 1.9 `user_followed_masjids/{uid}_{masjidId}`
- `uid`: `string`
- `masjidId`: `string`
- `masjidNameSnapshot`: `string`
- `followedAt`: `timestamp`

### 1.10 `user_active_prayer_masjid/{uid}` (Strict Single Active Mosque Rule)
- `uid`: `string` (document ID guarantees 1 active mosque per user at the database level)
- `activeMasjidId`: `string | null`
- `alertsEnabled`: `boolean`
- `reminderOffsetsMinutes`: `number[]` (e.g., `[30, 15, 10, 0]`)
- `enabledPrayers`: `string[]` (`['fajr','dhuhr','asr','maghrib','isha','jumuah']`)
- `updatedAt`: `timestamp`

### 1.11 `notification_preferences/{uid}`
- `uid`: `string`
- `prayerRemindersEnabled`: `boolean`
- `mosqueAnnouncementsEnabled`: `boolean`
- `foundationAnnouncementsEnabled`: `boolean`
- `generalNotificationsEnabled`: `boolean`
- `fcmTokens`: `string[]`
- `updatedAt`: `timestamp`

### 1.12 `announcements/{announcementId}`
- `announcementId`: `string`
- `sourceType`: `'masjid' | 'organization'`
- `sourceId`: `string` (`masjidId` or `organizationId`)
- `sourceName`: `string`
- `authorUid`: `string`
- `category`: `'important' | 'ramadan' | 'eid' | 'funeral' | 'jumuah' | 'event' | 'educational' | 'community'`
- `title`: `string`
- `description`: `string`
- `mediaUrls`: `string[]`
- `isImportantPush`: `boolean` (controls whether FCM notification triggers)
- `status`: `'active' | 'hidden' | 'removed'`
- `expiresAt`: `timestamp | null`
- `createdAt`: `timestamp`

### 1.13 `announcement_media/{mediaId}`
- `mediaId`: `string`
- `announcementId`: `string`
- `sourceType`: `'masjid' | 'organization'`
- `sourceId`: `string`
- `storagePath`: `string`
- `downloadUrl`: `string`
- `mimeType`: `string`
- `uploadedByUid`: `string`
- `createdAt`: `timestamp`

### 1.14 `organizations/{organizationId}`
- `organizationId`: `string`
- `name`: `string`
- `category`: `'foundation' | 'religious_org' | 'educational' | 'charitable' | 'community'`
- `description`: `string`
- `logoUrl`: `string | null`
- `photoUrls`: `string[]`
- `address`: `string`
- `city`: `string`
- `state`: `string`
- `latitude`: `number | null`
- `longitude`: `number | null`
- `contactEmail`: `string`
- `contactPhone`: `string`
- `verificationStatus`: `'pending' | 'verified' | 'rejected' | 'suspended'`
- `followerCount`: `number`
- `createdAt`: `timestamp`
- `updatedAt`: `timestamp`

### 1.15 `organization_admins/{organizationId}_{uid}`
- `organizationId`: `string`
- `uid`: `string`
- `role`: `'owner' | 'representative'`
- `isActive`: `boolean`
- `addedByUid`: `string`
- `createdAt`: `timestamp`

### 1.16 `organization_verifications/{verificationId}`
- `verificationId`: `string`
- `organizationId`: `string`
- `submittedByUid`: `string`
- `documentUrls`: `string[]`
- `status`: `'pending' | 'verified' | 'rejected' | 'suspended'`
- `reviewedByUid`: `string | null`
- `reviewNotes`: `string | null`
- `submittedAt`: `timestamp`
- `reviewedAt`: `timestamp | null`

### 1.17 `organization_followers/{uid}_{organizationId}`
- `uid`: `string`
- `organizationId`: `string`
- `followedAt`: `timestamp`

### 1.18 `reports/{reportId}`
- `reportId`: `string`
- `targetType`: `'masjid' | 'timetable' | 'announcement' | 'organization' | 'duplicate_masjid' | 'missing_masjid'`
- `targetId`: `string`
- `reason`: `string`
- `details`: `string`
- `suggestedPayload`: `map | null` (e.g., suggested mosque coordinates/address when suggesting missing mosque)
- `reporterUid`: `string`
- `status`: `'open' | 'under_review' | 'resolved' | 'dismissed'`
- `resolvedByUid`: `string | null`
- `resolutionNotes`: `string | null`
- `createdAt`: `timestamp`
- `resolvedAt`: `timestamp | null`

### 1.19 `audit_logs/{logId}` (Append-Only Immutable Server Audit Trail)
- `logId`: `string`
- `actorUid`: `string`
- `actorRole`: `string`
- `action`: `string` (e.g., `'MASJID_VERIFIED'`, `'TIMETABLE_UPDATED'`, `'DUPLICATE_MERGED'`, `'ORG_VERIFIED'`, `'ANNOUNCEMENT_REMOVED'`)
- `targetType`: `string`
- `targetId`: `string`
- `metadata`: `map`
- `createdAt`: `timestamp`

---

## 2. Indexing & Query Optimization
- `masjids`: composite indexes on `(verificationStatus, geohash)`, `(verificationStatus, searchTokens)` (`array-contains`), `(state, district, verificationStatus)`.
- `announcements`: composite indexes on `(sourceType, sourceId, status, createdAt DESC)`, `(status, createdAt DESC)`.
- `reports`: composite index on `(status, createdAt DESC)`.
- `timetable_history`: composite index on `(masjidId, changedAt DESC)`.
- `audit_logs`: composite index on `(targetType, createdAt DESC)`.
