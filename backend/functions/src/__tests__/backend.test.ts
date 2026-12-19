import test from 'node:test';
import assert from 'node:assert/strict';

import {
  mergeAndDeduplicateResults,
  detectDuplicateRegistration,
} from '../services/dedupService.ts';
import {
  updateMasjidTimetable,
  ValidationError,
  type TimetableStore,
} from '../services/timetableService.ts';
import {
  reviewMasjidVerification,
  reviewOrganizationVerification,
} from '../services/verificationService.ts';
import { switchActivePrayerMasjid, type ActiveMosqueStore } from '../services/activeMosqueService.ts';
import { publishAnnouncement, type AnnouncementStore } from '../services/announcementService.ts';
import { interpretAssistantQuery } from '../services/aiProxyService.ts';
import { searchPlacesWithTileCache } from '../services/placesProxyService.ts';
import { AuthError } from '../services/rbacService.ts';
import type {
  AnnouncementRecord,
  AuditLogEntry,
  DuplicateCandidate,
  ExternalPlaceRecord,
  MasjidRecord,
  OrganizationRecord,
  PrayerTimings,
  UserRecord,
  VerificationStatus,
} from '../types.ts';

class InMemoryBackendStore
  implements TimetableStore, ActiveMosqueStore, AnnouncementStore
{
  users = new Map<string, UserRecord>();
  masjids = new Map<string, MasjidRecord>();
  masjidAdmins = new Set<string>();
  orgs = new Map<string, OrganizationRecord>();
  orgAdmins = new Set<string>();
  timings = new Map<string, PrayerTimings>();
  history: unknown[] = [];
  audits: AuditLogEntry[] = [];
  externalPlaces = new Map<string, string>();
  candidates = new Map<string, DuplicateCandidate>();
  activeMosques = new Map<string, Awaited<ReturnType<ActiveMosqueStore['getActivePrayerMosque']>>>();
  announcements: AnnouncementRecord[] = [];
  pushSentCount = 0;

  async getUser(uid: string) {
    return this.users.get(uid) ?? null;
  }
  async isMasjidAdmin(masjidId: string, uid: string) {
    return this.masjidAdmins.has(`${masjidId}_${uid}`);
  }
  async isOrgAdmin(organizationId: string, uid: string) {
    return this.orgAdmins.has(`${organizationId}_${uid}`);
  }
  async getMasjid(masjidId: string) {
    return this.masjids.get(masjidId) ?? null;
  }
  async getOrganization(organizationId: string) {
    return this.orgs.get(organizationId) ?? null;
  }
  async getTimings(masjidId: string) {
    return this.timings.get(masjidId) ?? null;
  }
  async saveTimings(t: PrayerTimings) {
    this.timings.set(t.masjidId, t);
  }
  async appendTimetableHistory(entry: unknown) {
    this.history.push(entry);
  }
  async appendAuditLog(entry: AuditLogEntry) {
    this.audits.push(entry);
  }
  async updateMasjidStatus(masjidId: string, status: VerificationStatus) {
    const m = this.masjids.get(masjidId);
    if (m) m.verificationStatus = status;
  }
  async grantMasjidOwner(masjidId: string, uid: string) {
    this.masjidAdmins.add(`${masjidId}_${uid}`);
  }
  async linkExternalPlace(googlePlaceId: string, masjidId: string) {
    this.externalPlaces.set(googlePlaceId, masjidId);
  }
  async updateOrganizationStatus(orgId: string, status: VerificationStatus) {
    const o = this.orgs.get(orgId);
    if (o) o.verificationStatus = status;
  }
  async grantOrganizationOwner(orgId: string, uid: string) {
    this.orgAdmins.add(`${orgId}_${uid}`);
  }
  async getDuplicateCandidate(id: string) {
    return this.candidates.get(id) ?? null;
  }
  async updateDuplicateCandidateStatus(id: string, status: DuplicateCandidate['status']) {
    const c = this.candidates.get(id);
    if (c) c.status = status;
  }
  async getActivePrayerMosque(uid: string) {
    return this.activeMosques.get(uid) ?? null;
  }
  async setActivePrayerMosque(record: NonNullable<Awaited<ReturnType<ActiveMosqueStore['getActivePrayerMosque']>>>) {
    this.activeMosques.set(record.uid, record);
  }
  async countRecentPostsBySource(
    sourceType: 'masjid' | 'organization',
    sourceId: string,
    sinceMs: number
  ) {
    return this.announcements.filter(
      (a) => a.sourceType === sourceType && a.sourceId === sourceId && a.createdAtMs >= sinceMs
    ).length;
  }
  async saveAnnouncement(record: AnnouncementRecord) {
    this.announcements.push(record);
  }
  async getEligibleSubscriberTokens() {
    return ['token_1', 'token_2'];
  }
  async sendPushMulticast(tokens: string[]) {
    this.pushSentCount += tokens.length;
    return tokens.length;
  }
}

function sampleMasjid(overrides: Partial<MasjidRecord> = {}): MasjidRecord {
  return {
    masjidId: 'm_lal_1',
    name: 'Lal Masjid',
    nameNormalized: 'lal masjid',
    address: 'Sector 2, Patna',
    state: 'Bihar',
    district: 'Patna',
    city: 'Patna',
    locality: 'Sector 2',
    latitude: 25.6000,
    longitude: 85.1000,
    geohash: 'tue1234',
    timezone: 'Asia/Kolkata',
    verificationStatus: 'verified',
    googlePlaceId: 'place_lal_1',
    primaryAdminUid: 'admin_1',
    contactName: 'Imam Tariq',
    contactPhone: '+919999999999',
    followerCount: 10,
    searchTokens: ['lal', 'masjid', 'patna'],
    ...overrides,
  };
}

test('Cases 1, 2, 3, 4: Identical mosque names stay separate, Google Place duplicates merge, unverified nearby stays red', () => {
  const lalNear = sampleMasjid({
    masjidId: 'm_lal_near',
    name: 'Lal Masjid',
    latitude: 25.605,
    longitude: 85.105,
    googlePlaceId: 'gp_lal_near',
  });
  const lalFar = sampleMasjid({
    masjidId: 'm_lal_far',
    name: 'Lal Masjid',
    address: 'Kankarbagh, Patna',
    latitude: 25.635,
    longitude: 85.140,
    googlePlaceId: null,
  });

  const googlePlaces: ExternalPlaceRecord[] = [
    // Exact duplicate of m_lal_near -> MUST merge into single green verified card
    {
      googlePlaceId: 'gp_lal_near',
      name: 'Lal Masjid',
      address: 'Sector 2',
      latitude: 25.60501,
      longitude: 85.10501,
    },
    // Proximity + name match for m_lal_far even without googlePlaceId -> MUST merge
    {
      googlePlaceId: 'gp_lal_far_unlinked',
      name: 'Lal Mosque',
      address: 'Kankarbagh, Patna',
      latitude: 25.6352,
      longitude: 85.1402,
    },
    // Very close unverified mosque -> MUST appear as red unlisted first (closest)
    {
      googlePlaceId: 'gp_unlisted_close',
      name: 'Noorani Masjid',
      address: 'Lane 1',
      latitude: 25.601,
      longitude: 85.101,
    },
  ];

  const result = mergeAndDeduplicateResults({
    internalMasjids: [lalFar, lalNear],
    externalPlaces: googlePlaces,
    externalPlaceMap: {},
    userLat: 25.600,
    userLng: 85.100,
  });

  // Should have exactly 3 unique mosques: Noorani (unlisted, closest), Lal Near (verified), Lal Far (verified)
  assert.equal(result.items.length, 3);
  assert.equal(result.items[0].name, 'Noorani Masjid');
  assert.equal(result.items[0].verificationStatus, 'unlisted');
  assert.equal(result.items[1].canonicalMasjidId, 'm_lal_near');
  assert.equal(result.items[1].verificationStatus, 'verified');
  assert.equal(result.items[2].canonicalMasjidId, 'm_lal_far');
  assert.equal(result.items[2].verificationStatus, 'verified');
});

test('Case 14: Duplicate mosque registration is detected and flagged', () => {
  const existing = [sampleMasjid()];
  const dup = detectDuplicateRegistration(
    {
      name: 'Lal Mosque',
      latitude: 25.6002,
      longitude: 85.1002,
      googlePlaceId: null,
    },
    existing
  );
  assert.equal(dup.isLikelyDuplicate, true);
  assert.equal(dup.matchedMasjid?.masjidId, 'm_lal_1');
});

test('Cases 6, 7, 8: Single active prayer mosque enforced & switching cancels previous alarms', async () => {
  const store = new InMemoryBackendStore();
  store.users.set('u1', {
    uid: 'u1',
    displayName: 'Bilal',
    role: 'user',
    preferredLanguage: 'en',
    timeFormat: '12h',
    isSuspended: false,
  });
  store.masjids.set('m1', sampleMasjid({ masjidId: 'm1', name: 'Lal Masjid' }));
  store.masjids.set('m2', sampleMasjid({ masjidId: 'm2', name: 'Pili Masjid' }));

  const first = await switchActivePrayerMasjid(store, {
    uid: 'u1',
    newActiveMasjidId: 'm1',
    alertsEnabled: true,
    reminderOffsetsMinutes: [15],
    enabledPrayers: ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'],
  });
  assert.equal(first.record.activeMasjidId, 'm1');
  assert.equal(first.shouldCancelPreviousAlarms, false);

  const second = await switchActivePrayerMasjid(store, {
    uid: 'u1',
    newActiveMasjidId: 'm2',
    alertsEnabled: true,
    reminderOffsetsMinutes: [10, 0],
    enabledPrayers: ['fajr', 'asr'],
  });
  assert.equal(second.record.activeMasjidId, 'm2');
  assert.equal(second.previousMasjidId, 'm1');
  assert.equal(second.shouldCancelPreviousAlarms, true);
});

test('Cases 9, 13, 19: Unauthorized user cannot change timetable; suspended mosque blocked; unusual jump requires confirmation', async () => {
  const store = new InMemoryBackendStore();
  store.users.set('normal_u', {
    uid: 'normal_u',
    displayName: 'Normal',
    role: 'user',
    preferredLanguage: 'en',
    timeFormat: '12h',
    isSuspended: false,
  });
  store.users.set('admin_1', {
    uid: 'admin_1',
    displayName: 'Admin',
    role: 'mosque_admin',
    preferredLanguage: 'en',
    timeFormat: '12h',
    isSuspended: false,
  });
  store.masjids.set('m1', sampleMasjid({ masjidId: 'm1' }));
  store.masjidAdmins.add('m1_admin_1');

  await assert.rejects(
    () =>
      updateMasjidTimetable(store, {
        masjidId: 'm1',
        actorUid: 'normal_u',
        timezone: 'Asia/Kolkata',
        scheduleType: 'regular',
        fajrAdhan: '04:45',
        fajrJamaat: '05:15',
        dhuhrAdhan: '12:30',
        dhuhrJamaat: '13:00',
        asrAdhan: '16:15',
        asrJamaat: '16:45',
        maghribAdhan: '18:10',
        maghribJamaat: '18:15',
        ishaAdhan: '19:45',
        ishaJamaat: '20:15',
        jumuahAdhan: '12:30',
        jumuahJamaat: '13:15',
      }),
    AuthError
  );

  // Authorized admin publishes valid timetable
  const res = await updateMasjidTimetable(store, {
    masjidId: 'm1',
    actorUid: 'admin_1',
    timezone: 'Asia/Kolkata',
    scheduleType: 'regular',
    fajrAdhan: '04:45',
    fajrJamaat: '05:15',
    dhuhrAdhan: '12:30',
    dhuhrJamaat: '13:00',
    asrAdhan: '16:15',
    asrJamaat: '16:45',
    maghribAdhan: '18:10',
    maghribJamaat: '18:15',
    ishaAdhan: '19:45',
    ishaJamaat: '20:15',
    jumuahAdhan: '12:30',
    jumuahJamaat: '13:15',
  });
  assert.equal(res.timings.version, 1);
  assert.equal(store.history.length, 1);

  // Unusual 60-minute shift requires explicit confirmation
  await assert.rejects(
    () =>
      updateMasjidTimetable(store, {
        masjidId: 'm1',
        actorUid: 'admin_1',
        timezone: 'Asia/Kolkata',
        scheduleType: 'regular',
        fajrAdhan: '04:45',
        fajrJamaat: '05:15',
        dhuhrAdhan: '12:30',
        dhuhrJamaat: '13:00',
        asrAdhan: '16:15',
        asrJamaat: '17:45', // +60m shift
        maghribAdhan: '18:10',
        maghribJamaat: '18:15',
        ishaAdhan: '19:45',
        ishaJamaat: '20:15',
        jumuahAdhan: '12:30',
        jumuahJamaat: '13:15',
      }),
    ValidationError
  );

  // Suspended mosque blocks edits
  store.masjids.get('m1')!.verificationStatus = 'suspended';
  await assert.rejects(
    () =>
      updateMasjidTimetable(store, {
        masjidId: 'm1',
        actorUid: 'admin_1',
        timezone: 'Asia/Kolkata',
        scheduleType: 'regular',
        fajrAdhan: '04:45',
        fajrJamaat: '05:15',
        dhuhrAdhan: '12:30',
        dhuhrJamaat: '13:00',
        asrAdhan: '16:15',
        asrJamaat: '16:45',
        maghribAdhan: '18:10',
        maghribJamaat: '18:15',
        ishaAdhan: '19:45',
        ishaJamaat: '20:15',
        jumuahAdhan: '12:30',
        jumuahJamaat: '13:15',
      }),
    AuthError
  );
});

test('Case 11, 15: Only verified organizations can publish announcements; Super Admin verification grants access', async () => {
  const store = new InMemoryBackendStore();
  store.users.set('org_rep', {
    uid: 'org_rep',
    displayName: 'Org Rep',
    role: 'user',
    preferredLanguage: 'en',
    timeFormat: '12h',
    isSuspended: false,
  });
  store.users.set('super_1', {
    uid: 'super_1',
    displayName: 'Super Admin',
    role: 'super_admin',
    preferredLanguage: 'en',
    timeFormat: '12h',
    isSuspended: false,
  });
  store.orgs.set('org_imarat', {
    organizationId: 'org_imarat',
    name: 'Imarat-e-Sharia',
    category: 'religious_org',
    description: 'Community institution',
    address: 'Phulwari Sharif, Patna',
    city: 'Patna',
    state: 'Bihar',
    contactEmail: 'info@imarat.org',
    contactPhone: '+919000000000',
    verificationStatus: 'pending',
    followerCount: 0,
  });
  store.orgAdmins.add('org_imarat_org_rep');

  // Unverified org MUST be rejected
  await assert.rejects(
    () =>
      publishAnnouncement(store, {
        actorUid: 'org_rep',
        sourceType: 'organization',
        sourceId: 'org_imarat',
        category: 'ramadan',
        title: 'Moon Sighting',
        description: 'Official notice',
        isImportantPush: true,
      }),
    AuthError
  );

  // Normal user cannot verify masjid/org
  await assert.rejects(
    () =>
      reviewMasjidVerification(store, {
        actorUid: 'org_rep',
        hasSuperAdminClaim: false,
        masjidId: 'm1',
        decision: 'verified',
      }),
    AuthError
  );

  // Super admin verifies org
  await reviewOrganizationVerification(store, {
    actorUid: 'super_1',
    hasSuperAdminClaim: true,
    organizationId: 'org_imarat',
    ownerUid: 'org_rep',
    decision: 'verified',
  });

  // Now verified org publishes announcement (ordinary post -> 0 push; important -> sends push)
  const ordinary = await publishAnnouncement(store, {
    actorUid: 'org_rep',
    sourceType: 'organization',
    sourceId: 'org_imarat',
    category: 'educational',
    title: 'Weekly Dars',
    description: 'Every Sunday at 10 AM.',
    isImportantPush: false,
  });
  assert.equal(ordinary.pushSentCount, 0);

  const important = await publishAnnouncement(store, {
    actorUid: 'org_rep',
    sourceType: 'organization',
    sourceId: 'org_imarat',
    category: 'ramadan',
    title: 'Eid Announcement',
    description: 'Official Eid date confirmed.',
    isImportantPush: true,
  });
  assert.equal(important.pushSentCount, 2);
});

test('Cases 16, 17: Google Places unavailability degrades gracefully & AI blocks mutation attempts', async () => {
  const tileCache = new Map<string, ExternalPlaceRecord[]>();
  const cacheStore = {
    async getCachedTile(k: string) {
      return tileCache.get(k) ?? null;
    },
    async saveCachedTile(k: string, p: ExternalPlaceRecord[]) {
      tileCache.set(k, p);
    },
  };

  const placesRes = await searchPlacesWithTileCache({
    cacheStore,
    lat: 25.6,
    lng: 85.1,
    fetcher: async () => {
      throw new Error('Network down');
    },
  });
  assert.equal(placesRes.unavailable, true);
  assert.deepEqual(placesRes.places, []);

  const blockedAi = interpretAssistantQuery('Change Fajr Jamaat timing to 05:30');
  assert.equal(blockedAi.intent, 'BLOCKED_WRITE_ATTEMPT');
  assert.equal(blockedAi.safeReadOnly, false);

  const searchAi = interpretAssistantQuery('Find Lal Masjid');
  assert.equal(searchAi.intent, 'SEARCH_BY_NAME');
  assert.equal(searchAi.extractedQuery, 'Lal Masjid');
});
