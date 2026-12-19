export type UserRole = 'user' | 'mosque_admin' | 'organization_admin' | 'super_admin';
export type VerificationStatus = 'pending' | 'verified' | 'rejected' | 'suspended';
export type ScheduleType = 'regular' | 'ramadan' | 'temporary';

export interface UserRecord {
  uid: string;
  displayName: string;
  email?: string | null;
  phoneNumber?: string | null;
  role: UserRole;
  preferredLanguage: 'en' | 'hi' | 'ur';
  timeFormat: '12h' | '24h';
  isSuspended: boolean;
}

export interface MasjidRecord {
  masjidId: string;
  name: string;
  nameNormalized: string;
  localName?: string | null;
  photoUrl?: string | null;
  address: string;
  state: string;
  district: string;
  city: string;
  locality: string;
  latitude: number;
  longitude: number;
  geohash: string;
  timezone: string;
  verificationStatus: VerificationStatus;
  googlePlaceId?: string | null;
  primaryAdminUid: string;
  contactName: string;
  contactPhone: string;
  followerCount: number;
  searchTokens: string[];
}

export interface ExternalPlaceRecord {
  googlePlaceId: string;
  name: string;
  address: string;
  latitude: number;
  longitude: number;
}

export interface DuplicateCandidate {
  candidateId: string;
  existingMasjidId: string;
  candidateMasjidId?: string | null;
  googlePlaceId?: string | null;
  candidateName: string;
  distanceMeters: number;
  nameSimilarity: number;
  status: 'open' | 'merged' | 'kept_separate' | 'dismissed';
}

export interface PrayerTimings {
  masjidId: string;
  timezone: string;
  fajrAdhan: string;
  fajrJamaat: string;
  dhuhrAdhan: string;
  dhuhrJamaat: string;
  asrAdhan: string;
  asrJamaat: string;
  maghribAdhan: string;
  maghribJamaat: string;
  ishaAdhan: string;
  ishaJamaat: string;
  jumuahAdhan: string;
  jumuahJamaat: string;
  scheduleType: ScheduleType;
  version: number;
  updatedByUid: string;
  updatedAtIso: string;
}

export interface OrganizationRecord {
  organizationId: string;
  name: string;
  category: 'foundation' | 'religious_org' | 'educational' | 'charitable' | 'community';
  description: string;
  address: string;
  city: string;
  state: string;
  contactEmail: string;
  contactPhone: string;
  verificationStatus: VerificationStatus;
  followerCount: number;
}

export interface AnnouncementRecord {
  announcementId: string;
  sourceType: 'masjid' | 'organization';
  sourceId: string;
  sourceName: string;
  authorUid: string;
  category:
    | 'important'
    | 'ramadan'
    | 'eid'
    | 'funeral'
    | 'jumuah'
    | 'event'
    | 'educational'
    | 'community';
  title: string;
  description: string;
  mediaUrls: string[];
  isImportantPush: boolean;
  status: 'active' | 'hidden' | 'removed';
  createdAtMs: number;
}

export interface AuditLogEntry {
  logId: string;
  actorUid: string;
  actorRole: UserRole;
  action: string;
  targetType: string;
  targetId: string;
  metadata: Record<string, unknown>;
  createdAtIso: string;
}
